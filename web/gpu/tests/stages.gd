extends SceneTree
## Run against the patched Web project, with all three stage archives
## unpacked in its atlas directory. No renderer, clock or network needed.
const Stage:=preload("res://stage_route.gd")
const Race:=preload("res://race.gd")

func _initialize()->void:
	set_meta("webgpu",true)
	var args:=OS.get_cmdline_user_args()
	var codes:=["AMBO","KELS","ARTD"]
	if not args.is_empty():codes=[args[0]]
	for code:String in codes:
		if not await check(code,args):
			quit(1)
			return
	quit()

func check(code:String,args:PackedStringArray)->bool:
	var circuit:=code not in ["AMBO","KELS","ARTD"]
	var route:RefCounted=preload("res://atlas/route.gd").new(code) if circuit else Stage.new(code)
	var r:=Race.new(route)
	r.difficulty=int(args[1]) if args.size()>1 else 1
	r.pilots.driver=int(args[2]) if args.size()>2 else 0
	r.items.seed_draws(126315+r.difficulty*91+r.pilots.driver*37)
	if "plain" in args:r.items.enabled=false
	if "drive" in args:r.set_boosts(false)
	if "rear" in args:r.back_row()
	if not "solo" in args:
		if not r.add_player((r.pilots.driver+5)%12):return false
		r.partner.automatic=true
	print("READY ",code," distance ",r.total," laps ",r.LAPS," level ",r.difficulty)
	if not circuit:
		if r.LAPS!=1 or r.gap(r.total-1.)<1000. or not is_inf(r.ahead_gap(-1.)):return false
		if route.point(-18.).distance_to(route.point(r.total-18.))<100.:return false
		if absf(route.point(.0).distance_to(route.point(-8.))-8.)>.28:return false
		if route.point(r.total).distance_to(route.point(.0))<100.:return false
		if absf(route.remaining(r.total))>.1:return false
		for j in 151:
			var station:float=r.total*j/150.
			var p:Vector3=route.point(station)
			var f:Basis=route.frame(station)
			if absf(route.height(p)-p.y)>.06 or absf(f.determinant()-1.)>.0001:return false
	elif r.LAPS!=3 or absf(r.gap(r.total-1.)+1.)>.01:return false
	var started:=Time.get_ticks_msec()
	var previous:=0.
	var idle:=0
	var peak:=0.
	var peak_gap:=0.
	var clock:=-1.
	for tick in int(60.*(r.total*r.LAPS/11.+90.)):
		if r.partner and "delay" in args and tick<3600:
			r.partner.automatic=false
			r.partner.input(0.,0.)
		elif r.partner:r.partner.automatic=true
		r.advance()
		if not is_finite(r.meters[0]):return false
		peak=maxf(peak,r.speed[0])
		if r.partner:
			peak_gap=maxf(peak_gap,absf(r.meters[0]-r.meters[r.partner.slot]))
			if r.completed==r.LAPS:
				if clock<0.:clock=r.clock
				elif absf(clock-r.clock)>.001:return false
		if r.finished():break
		if tick%600==599:
			if r.completed<r.LAPS and r.meters[0]<previous+9.:idle+=1
			else:idle=0
			previous=r.meters[0]
			if idle>=2:
				print("STUCK ",code," ",r.meters," ",r.speed)
				return false
			if tick%3600==3599:
				print("RUN ",code," ",int(r.time)," s ",int(previous)," m  ",r.rank,"th ",r.items.pickups[0]," collected")
			await process_frame
	print("RESULT ",code," ",r.completed," time ",r.clock," rank ",r.rank," speed ",peak,
		" pickups ",r.items.pickups," tags ",r.items.total_tags," P2 ",r.partner.clock if r.partner else 0.,
		" separation ",peak_gap,"  sim ",Time.get_ticks_msec()-started," ms")
	if not r.finished() or not is_finite(r.finish_at[0]):return false
	if r.partner and not is_finite(r.finish_at[r.partner.slot]):return false
	if r.items.enabled and r.items.pickups[0]<1:return false
	if r.completed!=r.LAPS or r.next_mark[0]!=8*r.LAPS+1 or r.section+1!=route.TITLES.size():return false
	print("PASS ",code)
	return true
