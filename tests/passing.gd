extends SceneTree
## Physical pass cases from both seats. All distances are in race units.
## Actual courses and human input loops are exercised by split_courses.
const Race:=preload("res://race.gd")
const Contact:=preload("res://collisions.gd")
const Track:=preload("res://tests/handling.gd").Track
const W:=2.*Contact.HW
const L:=2.*Contact.HL
var failed:=PackedStringArray()
var checks:=0

func _check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failed.append(label)

func _stage(slot:int)->Race:
	var r:=Race.new(Track.new())
	r.automatic=false
	r.add_player(slot)
	r.time=19.
	r.bell=0
	r.set_boosts(false)
	for j in Race.DRIVERS:
		r.meters[j]=430.+j*19.
		r.lane[j]=.0
		r.speed[j]=28.
		r.intention[j]=.0
		r.engine[j]=1.
	return r

func _shape()->void:
	var r:=_stage(1)
	var d:=r.dynamics
	r.meters[0]=30.
	r.meters[1]=39.
	d.resolve(r)
	# Spot-check the Minkowski sum against analytic, axis-aligned arcs.
	for side in [-1.,1.]:
		for angle in [0.,.16,.35,.6,.83,1.19,1.4,PI*.5]:
			for margin in [-.006,.006]:
				var corner:=Vector3((W-2.*Contact.RADIUS)*side,0.,-(L-2.*Contact.RADIUS))
				var axis:=Vector3(side*sin(angle),0.,-cos(angle))
				d.center[1]=d.center[0]+corner+axis*(2.*Contact.RADIUS+margin)
				for order in [0,1]:
					var hit:=d._test(order,1-order)
					_check(hit==(margin<.0),"rounded gap or penetration")
					if hit:
						_check(absf(d.depth+margin)<.001,"arc depth")
						_check(d.normal.dot(axis)*(1.-order*2.)>.999,"stable outward normal")
	# A small rise cannot turn the contact impulse into a vertical shove.
	d.center[1]=d.center[0]+Vector3(1.26,.7,-1.90)
	_check(d._test(0,1) and absf(d.normal.y)<.001,"low hop retains horizontal contact")
	d.center[1].y=d.center[0].y+1.21
	_check(not d._test(0,1),"clear the other driver in the air")
	for a in [-.55,-.29,.03,.19,.49]:
		for b in [-.48,-.11,.0,.34,.57]:
			d.axle[0]=Basis(Vector3.UP,a).x
			d.fore[0]=-Basis(Vector3.UP,a).z
			d.axle[1]=Basis(Vector3.UP,b).x
			d.fore[1]=-Basis(Vector3.UP,b).z
			for k in 32:
				var angle:=TAU*k/32.
				d.center[1]=d.center[0]+Vector3(sin(angle),.0,-cos(angle))*(1.62+.74*(k%5)*.25)
				var hit:=d._test(0,1)
				var n:=d.normal
				var h:=d.depth
				var other:=d._test(1,0)
				_check(other==hit,"seat order never changes detection")
				if hit:
					_check(d.normal.dot(n)<-.999 and absf(h-d.depth)<.0001,"both seats see equal and opposite response")
					d.center[1]+=n*(h+.002)
					_check(not d._test(0,1),"a single correction separates two free karts")

func _pass(i:int,slot:int,side:float,speed:float)->void:
	var j:=slot-i
	var r:=_stage(slot)
	r.meters[i]=36.
	r.meters[j]=40.6
	r.lane[i]=1.28*side
	r.speed[i]=speed
	var peak:=.0
	for tick in 100:
		r.time+=Race.H
		for k in [0,slot]:
			var goal:=1.95*side if k==i else .0
			var steer:=clampf((goal-r.lane[k]-.119*r.lateral[k])*1.62,-1.,1.)
			r._drive(k,1.,steer,false)
		r.dynamics.resolve(r)
		peak=maxf(peak,r.dynamics.worst_overlap())
		if r.meters[i]>r.meters[j]+2.66:break
	var label:="%d against %d at %.1f, side %.0f "%[i,j,speed,side]
	_check(peak<.012,label+"solved contact stays shallow")
	if side==0.:
		_check(r.dynamics.impacts>0,label+"driving straight into the rear still transfers speed")
		_check(r.meters[i]<r.meters[j]-2.32,label+"no drive-through when boxed in")
		_check(absf(r.lane[i])+absf(r.lane[j])<.01,label+"no automatic side choice")
	else:
		_check(r.dynamics.impacts==0,label+"turning out lets the front corner clear")
		_check(r.meters[i]>r.meters[j]+2.65,label+"pass the entire kart")
		_check(absf(r.lane[j])<.001,label+"the other player keeps their lane")

func _merge(i:int,slot:int,side:float)->void:
	var r:=_stage(slot)
	var npc:=3
	r.lane[i]=side*1.82
	r.speed[i]=41.
	r.meters[i]=r.meters[npc]-4.
	r.intention[npc]=side*2.
	r.pilots.line[npc]=side*2.2
	r.turn_in[npc]=side*3.2
	var d:=r.pilots
	d._traffic(r,npc,r.meters[npc],.0,0)
	var cost:float=d._cost(r,npc,.0,28.,2.5*side,2.5*side,INF)
	_check(cost>12.,"pilot does not plan a crossover into a closing lane")
	r._drive(npc,1.,.0,true)
	_check(absf(r.turn_in[npc])<.28,"pilot checks an occupied lane before merging")
	r._drive(i,1.,-side,false)
	_check(r.turn_in[i]*side< -1.,"a human keeps steering authority even in traffic")
	r.meters[i]-=12.
	d._traffic(r,npc,r.meters[npc],.0,0)
	_check(d._cost(r,npc,.0,28.,2.5*side,2.5*side,INF)<3.,"a distant car does not reserve a lane")

func _init()->void:
	_shape()
	for slot in [1,6,11]:
		for i in [0,slot]:
			for side in [-1.,.0,1.]:
				for speed in [37.,42.,45.]:_pass(i,slot,side,speed)
				if side:_merge(i,slot,side)
	for message in failed.slice(0,12):printerr("FAIL ",message)
	print("Passing  ",checks," checks  ",failed.size()," failures")
	quit(int(not failed.is_empty()))
