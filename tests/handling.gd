extends SceneTree
## Repeatable manual inputs against the playable simulation. Use analytic
## flat pavement to isolate pedal/steering response, real routes for edges.
const Race:=preload("res://race.gd")
const Atlas:=preload("res://atlas/route.gd")
const Desert:=preload("res://route.gd")
var count:=0
var issues:=PackedStringArray()
var joshua:=Desert.new()

class Track extends RefCounted:
	var length:=1000.
	var paths:=[[],[1100.],[1200.]]
	var turn:=.0
	func chain(x:float)->float:return x
	func section(_d:float)->int:return 0
	func limit(_d:float)->float:return 40.
	func ratio(_d:float,_b:int,_x:float)->float:return 1.
	func facing(_d:float,_b:int)->Basis:return Basis.IDENTITY
	func axis(d:float,_b:int)->Vector3:return Vector3(0.,0.,-d)
	func track(d:float,_b:int,x:float,h:=.0)->Vector3:return Vector3(x,h,-d)
	func bend(_d:float,_b:int)->float:return turn

func check(ok:bool,note:String)->void:
	count+=1
	if not ok:issues.append(note)

func fresh(route:RefCounted=null)->Race:
	var r:=Race.new(route if route else Track.new())
	r.time=8.
	r.bell=0
	r.automatic=false
	r.items.enabled=false
	for i in Race.DRIVERS:
		r.lane[i]=.0
		r.meters[i]=150.+i*15.
	r.meters[0]=0.
	return r

func pedal()->void:
	var last:=-INF
	for amount:float in [.1,.25,.5,.75,1.]:
		var r:=fresh()
		for tick in 60:r.advance(amount)
		print("Throttle ",amount,"  v(1s) ",snappedf(r.speed[0],.01))
		check(r.speed[0]>.1,"small input moves the kart")
		check(r.speed[0]>last+.35,"throttle range "+str(amount))
		last=r.speed[0]
	var stops:=[]
	for mode in ["dry","rain","snow","soft","coast"]:
		var r:=fresh()
		r.speed[0]=24.
		if mode=="rain":r.damp=1.
		if mode=="snow":r.frost=.91
		for tick in 300:
			r.advance(-.35 if mode=="soft" else (.0 if mode=="coast" else -1.))
			if r.speed[0]<.01:break
		stops.append(snappedf(r.meters[0],.01))
		check(r.speed[0]<.01 and r.speed[0]>=.0,"stopped "+mode)
	for i in range(1,stops.size()):check(stops[i]>stops[i-1],"braking order "+str(i))
	print("Braking from 24, dry / rain / snow / partial / coast  ",stops)

func slide()->void:
	var turns:=[]
	for mode in ["counter","relax","brake"]:
		var r:=fresh()
		r.route.turn=.75
		r.speed[0]=28.
		for j in 28:r.advance(1.,.41,true)
		var start:=r.lane[0]
		for j in 26:r.advance(-.49 if mode=="brake" else 1.,-.45 if mode=="counter" else .0,true)
		turns.append(snappedf(r.lane[0]-start,.001))
		var running:=r.reserve
		var per_tick:float=Race.H/r.items.ROAD_SECONDS[0]
		check(r.drift>.98 and r.slide_side>0. and r.pending>.0 and running>.0 and running<=54.*per_tick+.00001,mode+" only road charge is spendable during the slide")
		var pending:=r.pending
		r.advance(1.,.0,false)
		var extra:=r.reserve-running-pending
		check(extra>=-.00001 and extra<=per_tick+.00001 and r.pending==.0,mode+" release banks the drift exactly once")
		r.reserve=2.
		r.advance(1.,.0,false,true)
		check(r.boost>.98 and r.reserve==1.,"bank spend")
	check(turns[0]<turns[1]-.2 and turns[1]<turns[2]-.2,"adjustable drift radius")
	print("Lateral travel, counter / relax / trail brake  ",turns)
	var release:=[]
	for snow in [.0,.91]:
		var r:=fresh()
		r.frost=snow
		r.speed[0]=24.
		for tick in 24:r.advance(1.,.77)
		r.advance(1.)
		var x:=r.lane[0]
		for tick in 25:r.advance(1.)
		release.append(snappedf(r.lane[0]-x,.001))
	check(release[1]>release[0],"powder prolongs slide")
	print("Runout after lift, dry / snow  ",release)

func places()->void:
	# Populate actual crossing history, then let a manual player finish.
	for n in 12:
		var r:=fresh()
		for i in Race.DRIVERS:
			r.flags[i]=3
			r.next_mark[i]=24
			r.meters[i]=r.total*3.-Race.NOSE-.15 if i==0 else 2700.+i*6.
			r.speed[i]=25.
			if i and i<=n:
				r.time=6.+i*.1
				r._cross(i,2999.,3000.1)
				r.meters[i]=3010.+i*7.
		r.time=8.
		r.completed=2
		r.advance(1.)
		check(r.completed==3 and r.finish_rank==n+1 and r.rank==n+1,"finish place "+str(n+1))
		var end:=r.clock
		r.advance(1.)
		check(end==r.clock and r.finish_rank==n+1,"result locked")
	for quicker in [true,false]:
		var r:=fresh()
		r.completed=2
		for i in 2:
			r.flags[i]=3
			r.next_mark[i]=24
			r.lane[i]=1.7 if i else -1.7
			var fast:bool=quicker if i==0 else not quicker
			r.meters[i]=3000.-Race.NOSE-(.27 if fast else .07)
			r.speed[i]=38. if fast else 13.
		r.advance(1.)
		check(r.finish_rank==(2 if quicker else 1) and r.photo_gap<.01,"sub-tick finish order")
		check((r.meters[0]>r.meters[1])==quicker,"finish positions actually reversed within tick")

func recovery()->void:
	var r:=fresh(Atlas.new("ROMO"))
	r.meters[0]=143.
	r.speed[0]=21.
	r.lane[0]=-5.69
	r.lateral[0]=-4.
	r.items.enabled=true
	r.reserve=1.7
	r.power=r.items.CANOPY
	r.items.boost_until[0]=9.
	r.items.pending[0]=.5
	r.advance(1.,-1.)
	check(r.out_time[0]>.0 and r.events.count("splash")==1 and r.rescues[0]==1,"water entry")
	var mark:=r.next_mark[0]
	var d:=r.meters[0]
	for tick in 75:r.advance(1.,.0,true,true,true)
	check(r.out_time[0]<.0 and r.meters[0]==d and r.next_mark[0]==mark,"return at point of departure")
	check(r.pending==.0 and r.reserve==1.7 and r.boost==.0 and r.power==r.items.CANOPY,"keep earned, clear active")
	check("return" in r.events and r.speed[0]>5. and r.hop_height[0]==.0,"rolling reset")
	# Leave an opponent exactly inside the kart at the end of the grace period.
	r.out_time[0]=-.007
	r.lane[1]=r.lane[0]
	r.meters[1]=r.meters[0]
	r._rescue(0)
	check(r.absent(0),"do not turn solid under other karts")
	r.meters[1]+=16.
	for j in 12:r._rescue(0)
	check(not r.absent(0),"clear lane becomes solid")
	r.advance(1.,.0,false,true)
	check(r.boost>.9 and r.reserve<1.,"controls restore")
	var t:=fresh(Atlas.new("OLYM"))
	t.meters[0]=626.
	t.speed[0]=27.
	t.lane[0]=4.89
	for j in 7:t._drive(0,.0,.0,false)
	check(t.water[0]>.4 and t.speed[0]<25. and t.rescues[0]==0,"shallow water drag")
	t.lane[0]=.3
	for j in 7:t._drive(0,1.,.0,false)
	check(t.water[0]==.0 and t.wash[0]>.1,"wet tires on dry track")
	for j in 50:t._drive(0,1.,.0,false)
	check(t.wash[0]==.0,"tires dry")
	var a:=fresh(joshua)
	a.lane[0]=-5.18
	a.meters[0]=542.
	a.speed[0]=30.
	for j in 45:
		var x:=a.lane[0]
		a._drive(0,1.,-1.,false)
		check(absf(a.lane[0]-x)<.2,"no shoulder-end jump")
	check(a.meters[0]>559. and absf(a.lane[0])<=4.32,"exit taper")

func _init()->void:
	pedal()
	slide()
	places()
	recovery()
	for issue in issues:printerr("FAIL ",issue)
	print("Handling checks passed ",count-issues.size()," / ",count)
	quit(int(not issues.is_empty()))
