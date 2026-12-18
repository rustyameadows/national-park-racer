extends SceneTree
## One race per route in the selected format, using normal manual controls.
## Run with -- full, -- boosts, or -- driving after the script path.
const Race:=preload("res://race.gd")
const Trip:=preload("res://trip.gd")
var problems:=0

func verify(ok:bool,what:String)->void:
	if not ok:
		print("FAIL ",what)
		problems+=1

func _init()->void:
	var args:=OS.get_cmdline_user_args()
	var mode:=args[0] if not args.is_empty() else "full"
	var races:=0
	var first:=0
	var second:=0
	for n in Trip.STOPS.size():
		var code:String=Trip.STOPS[n].code
		var route:RefCounted
		match code:
			"JOTR":route=preload("res://route.gd").new()
			"BRCA":route=preload("res://bryce/route.gd").new()
			_:route=preload("res://atlas/route.gd").new(code)
		var r:=Race.new(route)
		r.difficulty=n%3
		r.automatic=false
		r.pilots.driver=n%12
		r.items.enabled=mode=="full"
		r.items.seed_draws(8968+n)
		r.set_boosts(mode!="driving")
		if n%2:r.back_row()
		verify(r.add_player((n+1+n%11)%12),code+" pair")
		var j:=r.partner.slot
		var a:=.0
		var b:=.0
		# Opposing steering and a small launch delay to vary which
		# player leads. Keep the main road and seek a pickup lane.
		for tick in 36000:
			if r.finished():break
			if tick%5==0:
				a=steer(r,0,-1.16)
				b=steer(r,j,1.16)
			var left:=r.time>r.countdown+(3. if n%2 else .0)
			var right:=r.time>r.countdown+(.0 if n%2 else 3.)
			r.partner.input(1. if right else .0,b,false,right and tick%74==0 and r.items.boost_until[j]<r.time,tick%69==0)
			r.advance(1. if left else .0,a,false,left and tick%71==0 and r.boost<=.0,tick%65==0)
		for seat in [r.lead,r.partner]:
			var i:int=seat.slot
			verify(seat.completed==3 and seat.laps.size()==3,code+" every lap")
			verify(is_equal_approx(seat.clock,r.finish_at[i]-r.countdown),code+" finish timer")
			verify(seat.rank>0 and seat.rank<=12 and seat.rank==seat.finish_rank,code+" official place")
			verify((r.items.boosts[i]>0)==(mode!="driving"),code+" boost availability")
			verify((r.items.uses[i]>0)==(mode=="full"),code+" items")
			verify(r.pilots._next[i]==.0,code+" no AI driving a human")
		verify(r.rank!=r.partner.rank and ((r.clock<r.partner.clock)==(r.rank<r.partner.rank)),code+" arrival order")
		if r.rank<r.partner.rank:first+=1
		else:second+=1
		print(code,"  ",mode,"  ",r.rank,"/",r.partner.rank,"  ",snappedf(r.clock,.01),"  ",snappedf(r.partner.clock,.01))
		races+=1
	print("Split races   ",races,"   P1 ahead ",first,"   P2 ahead ",second,"   failures ",problems)
	quit(int(problems>0))

func steer(r:Race,i:int,target:float)->float:
	var bend:float=r.route.bend(r.meters[i]+3.,r.branch[i])
	return clampf(.42*bend+.38*(target-r.lane[i])-.076*r.lateral[i],-1.,1.)
