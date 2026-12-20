extends SceneTree
## Offline passing study. Run with -- doors for repeatable two-body approaches
## or -- laps for the 12 Hz input script on three actual courses. The
## normal race controller integrates at 60 Hz. Read the methodology and
## JSON column definitions in tests/Passing.md.
const Race:=preload("res://race.gd")
const Course:=preload("res://route.gd")
const AT:=preload("res://atlas/route.gd")
func _init():
	var args:=OS.get_cmdline_user_args()
	var kind:=args[0] if args.size() else "doors"
	for code in ["JOTR","OLYM","YOSE"]:
		var route:RefCounted=Course.new() if code=="JOTR" else AT.new(code)
		match kind:
			"doors":
				for who in [0,1]:
					for speed in [35.,40.,45.]:
						for gap in [4.,5.5,7.,9.,12.]:
							for pos in [.0,.42,.82,1.13,1.32,1.5,1.61,1.72,1.83,1.96,2.1,2.38]:
								for right in [-1.,1.]:
									test(route,code,who,gap,pos,right,speed)
			"laps":
				for driver in [0,2,5,11]:
					for diff in [0,1,2]:
						for duo in [true,false]:
							for rules in [true,false]:
								run(route,code,driver,diff,duo,rules)
			"mid":
				for driver in [0,2,5,11]:
					for duo in [true,false]:
						for rules in [true,false]:
							run(route,code,driver,1,duo,rules)
	quit()
func test(route:RefCounted,code:String,i:int,gap:float,pos:float,side:float,speed:float):
	var r:=Race.new(route)
	r.automatic=false
	r.pilots.driver=0
	r.add_player(1)
	r.time=21.
	r.set_boosts(false)
	for p in range(2,Race.DRIVERS):r.meters[p]=390.+p*12.
	var j:=1-i
	r.meters[i]=30.
	r.meters[j]=30.+gap
	r.lane[j]=0.
	r.lane[i]=side*pos
	r.intention[i]=r.lane[i]
	r.intention[j]=0.
	r.speed[i]=speed
	r.speed[j]=28.
	for m in 2:r.gears[m].engage(r.speed[m],Race.H,false)
	var first:=-1.
	var contact:=0
	var max_cost:=0.
	var success:=false
	var best:=0.
	var shoulder:=0.
	var taps:=0
	for tick in 124:
		var steer:=clampf((side*2.37-r.lane[i]-.13*r.lateral[i])*.91,-1.,1.)
		if pos==.0:steer=clampf((-r.lane[i]-.11*r.lateral[i])*.83,-1.,1.)
		var other:=clampf((-r.lane[j]-.11*r.lateral[j])*.83,-1.,1.)
		var v:float=r.speed[i]
		var before:=r.dynamics.impacts
		r.time+=Race.H
		r._drive(0,1.,steer if i==0 else other,false)
		r._drive(1,1.,other if j==1 else steer,false)
		r.dynamics.resolve(r)
		if r.dynamics._last_touch[i]==r.time:contact+=1
		if r.dynamics.impacts>before:
			taps+=1
			if first<0.:first=r.time-21.
		max_cost=maxf(max_cost,v-r.speed[i])
		shoulder=maxf(shoulder,absf(r.lane[i]))
		var d:float=r.meters[i]-r.meters[j]
		best=maxf(best,d)
		if d>=2.66:
			success=true
			break
	print("D ",JSON.stringify([code,i,gap,pos,side,speed,int(success),taps,contact,max_cost,first,best,shoulder]))
func run(route:RefCounted,code:String,driver:int,diff:int,duo:bool,full:bool):
	var r:=Race.new(route)
	r.automatic=false
	r.pilots.driver=driver
	r.difficulty=diff
	r.items.seed_draws(2277+17*driver)
	r.back_row()
	if duo:r.add_player((driver+2)%12)
	if not full:r.set_boosts(false)
	var slots:=[0]
	if duo:slots.append(r.partner.slot)
	var metrics:={}
	for i:int in slots:metrics[i]={"seat":i,"passed":0,"hit":0,"miss":0,"clean":0,"rub":0,"impact":0,"lost":.0,"behind":0,"blocked":0,"pack":0,"door":0,"rank":12,"clock":0.,"loose":0,"edge":0,"cases":0,"tries":0}
	var seen:={}
	var controls:={}
	var timers:={}
	for tick in 23500:
		if tick%5==0:
			for i:int in slots:
				var d:float=r.meters[i]
				var x:float=r.lane[i]
				var v:float=r.speed[i]
				var path:int=r.branch[i]
				var bend:float=r.route.bend(d+maxf(3.,v*.24),path)
				var target:=bend*1.47+.33*sin(r.clock*1.82+i*1.79)
				var current:=int(timers.get(str(i),-1))
				var steer:=clampf((target-x)*.38+.294*bend-.086*r.lateral[i],-1.,1.)
				var ahead:=-1
				var nearest:=13.
				if current>tick:
					target=float(timers[-i-1])
					steer=clampf((target-x)*.78+.26*bend-.105*r.lateral[i],-1.,1.)
				elif path==0 and v>15.:
					for j in Race.DRIVERS:
						if j==i or r.branch[j]!=path or r.absent(j):continue
						var gap:float=r.meters[j]-d
						if gap<.45 or gap>nearest or absf(r.lane[j]-x)>1.82 or v<r.speed[j]-.55:continue
						nearest=gap
						ahead=j
					if ahead>=0:
						var s:=signf(x-r.lane[ahead])
						if absf(x-r.lane[ahead])<.35:s=1. if r.lane[ahead]<=0 else -1.
						if absf(r.lane[ahead]+s*2.27)>3.06:s=-s
						target=clampf(r.lane[ahead]+s*2.26,-2.94,2.94)
						timers[str(i)]=tick+49
						timers[-i-1]=target
						metrics[i].tries+=1
						steer=clampf((target-x)*.76+.23*bend-.102*r.lateral[i],-1.,1.)
				var boost:bool=full and r.items.bank[i]>=1. and absf(bend)<.47 and r.items.boost_until[i]<r.time
				var use:bool=full and r.items.held[i]>=0 and r.time-r.items.caught[i]>.68
				controls[i]=[steer,boost,use]
		var prior:=r.speed.duplicate()
		if duo:
			var b:Array=controls[r.partner.slot]
			r.partner.input(1.,b[0],false,b[1],b[2])
		r.advance(1.,controls[0][0],false,controls[0][1],controls[0][2])
		for i:int in slots:
			var stat:Dictionary=metrics[i]
			var seat=r.player(i)
			if seat.finish_rank>0:continue
			stat.rank=seat.rank
			stat.clock=seat.clock
			if r.time<r.countdown or r.absent(i):continue
			var touched:bool=r.dynamics._last_touch[i]==r.time
			if touched:
				stat.rub+=1
				stat.lost+=maxf(.0,prior[i]-r.speed[i])
				if prior[i]>r.speed[i]+1.5:stat.impact+=1
			if absf(r.lane[i])>=3.5:stat.loose+=1
			if absf(r.lane[i])>=4.26:stat.edge+=1
			if r.speed[i]<11.:continue
			var close:=false
			var tail:=false
			var stuck:=false
			var battle:=false
			for j in Race.DRIVERS:
				if j==i or r.absent(j) or r.branch[i]!=r.branch[j]:continue
				var gap:float=r.meters[j]-r.meters[i]
				var dx:float=absf(r.lane[j]-r.lane[i])
				if absf(gap)<8.:close=true
				if absf(gap)<2. and dx<2.56:battle=true
				if gap>=1.84 and gap<5.2 and dx<=1.8:
					tail=true
					if absf(r.speed[j]-r.speed[i])<1.26 and gap<2.8:stuck=true
				var id:=i*16+j
				if gap>3.2 and gap<=9.4 and dx<=2.42 and r.speed[i]>r.speed[j]+.75 and not seen.has(id) and r.air_height[i]<.01:
					stat.cases+=1
					seen[id]=[tick,false]
				if seen.has(id):
					if touched and r.dynamics._last_touch[j]==r.time and absf(gap)<3.6:seen[id][1]=true
					if gap< -2.49:
						if seen[id][1]:stat.hit+=1
						else:stat.clean+=1
						stat.passed+=1
						seen.erase(id)
					elif tick-int(seen[id][0])>153 or gap>15. or r.absent(j):
						stat.miss+=1
						seen.erase(id)
			if tail:stat.behind+=1
			if close:stat.pack+=1
			if stuck:stat.blocked+=1
			if battle:stat.door+=1
		if r.finished():break
	for i:int in slots:
		metrics[i].rank=r.player(i).finish_rank
		print("L ",JSON.stringify([code,driver,diff,duo,full,metrics[i]]))
