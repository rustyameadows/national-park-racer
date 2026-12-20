extends RefCounted
## Resolve contacts in world space. Laps and forks share the same space but
## never share a lane number. Compare the footprints of the two oriented karts.
const Transmission:=preload("drivetrain.gd")
# Wheels are widest at the rear axle. Keep the original bumper-to-bumper
# length, with the corners cut back to follow the nose and the tyre arcs.
const HW:=.825
const RADIUS:=.625
const HL:=1.19
const COUNT:=12
const CLEAN_GAP:=.50
const PASS_CREDIT:=.20
const CLEAR:=2.65
var center:=PackedVector3Array()
var fw:=PackedVector3Array()
var rt:=PackedVector3Array()
var fore:=PackedVector3Array()
var axle:=PackedVector3Array()
var mass_inv:=PackedFloat64Array()
var cooldown:=PackedFloat64Array()
var normal:=Vector3.ZERO
var depth:=0.
var impacts:=0
var hardest:=0.
var pass_time:=-10.
var pass_side:=0
var pack_time:=-10.
var pack_size:=0
var _on_track:=PackedByteArray()
var _last_touch:=PackedFloat64Array()
var _phase:=PackedInt32Array()
var _pass_lock:=PackedFloat64Array()
var _neighbors:=PackedInt32Array()

func _init():
	for j in COUNT:
		for a in [center,fw,rt,fore,axle]:a.append(Vector3.ZERO)
		mass_inv.append(1.)
	cooldown.resize(COUNT*COUNT)
	_pass_lock.resize(COUNT*COUNT)
	_phase.resize(COUNT*COUNT)
	for v in [_on_track,_last_touch,_neighbors]:v.resize(COUNT)
	_last_touch.fill(-10.)

func _span(a:int,b:int,axis:Vector3)->float:
	return (HW-RADIUS)*(absf(axle[a].dot(axis))+absf(axle[b].dot(axis)))+(HL-RADIUS)*(absf(fore[a].dot(axis))+absf(fore[b].dot(axis)))+2.*RADIUS

# Project the supporting edge onto the tangent to the most separating face.
# Parallel edges contribute a range. An oblique box contributes one corner.
func _edge(i:int,n:Vector3,t:Vector3)->Vector2:
	var x:=axle[i].dot(n)
	var y:=fore[i].dot(n)
	var w:=HW-RADIUS
	var h:=HL-RADIUS
	var edge:=Vector2.ZERO
	if absf(x)<.0001:edge.y+=w
	else:edge.x+=signf(x)*w*axle[i].dot(t)
	if absf(y)<.0001:edge.y+=h
	else:edge.x+=signf(y)*h*fore[i].dot(t)
	return edge

func _test(a:int,b:int)->bool:
	var delta:=center[b]-center[a]
	if delta.length_squared()>10.7 or absf(delta.dot(rt[a].cross(fw[a])))>1.18:return false
	depth=10.
	for axis:Vector3 in [axle[a],axle[b],fore[a],fore[b]]:
		var offset:=delta.dot(axis)
		var overlap:=_span(a,b,axis)-absf(offset)
		if overlap<=0.:return false
		if overlap<depth:
			depth=overlap
			normal=axis if offset>0. else -axis
	if depth>=2.*RADIUS:return true
	# Outside the face span the closest feature is a rounded corner.
	# Keep jumps vertical: only the road-plane displacement enters the arc.
	var t:=normal.cross(rt[a].cross(fw[a])+rt[b].cross(fw[b])).normalized()
	var edge:=_edge(a,normal,t)+_edge(b,normal,t)
	var along:=delta.dot(t)-edge.x
	var beyond:=along-clampf(along,-edge.y,edge.y)
	if absf(beyond)>.0001:
		var axis:=(normal*(2.*RADIUS-depth)+t*beyond).normalized()
		var overlap:=_span(a,b,axis)-delta.dot(axis)
		if overlap<=0.:return false
		if overlap<depth:
			depth=overlap
			normal=axis
	return true

func _move_body(r:RefCounted,i:int,x:Vector3)->void:
	var lat:float=clampf(r.lane[i]+x.dot(rt[i]),-r.bound[i],r.bound[i])-r.lane[i]
	var long:=x.dot(fw[i])
	r.lane[i]+=lat
	r.meters[i]+=long/r.factor[i]
	center[i]+=fw[i]*long+rt[i]*lat

func _kick(r:RefCounted,i:int,x:Vector3,other:int,mag:float)->void:
	if mag<.7:return
	var side:float=(center[other]-center[i]).dot(rt[i])
	var side_sign:=signf(side)
	var lever:=clampf((center[other]-center[i]).dot(fw[i])*.49,-1.,1.)
	var twist:float=lever*x.dot(rt[i])-clampf(side*.47,-.82,.82)*x.dot(fw[i])
	var amount:=clampf(mag*.113,.13,1.)*minf(1.,mass_inv[i])
	r.yaw_vel[i]=clampf(r.yaw_vel[i]+twist*1.12,-1.51,1.51)
	r.hit[i]=maxf(r.hit[i],amount)
	r.gears[i].knock(mag*minf(1.,mass_inv[i]))
	r.impact_side[i]=side_sign if side_sign else signf(twist)
	if i==0:
		r.contact=.17
		r.shock=maxf(r.shock,amount)
	var seat=r.player(i)
	if seat and mag>1.24 and r.time-seat.last_thud>.144:
		r.cue(i,"bump")
		seat.last_thud=r.time

# Both the position and velocity solve project onto the available road.
# At a rail the pinned kart has no sideways compliance into the wall.
func _pin(r:RefCounted,i:int,direction:Vector3)->bool:
	return absf(r.lane[i])>=r.bound[i]-.01 and direction.dot(rt[i])*r.lane[i]>0.

func _solve(r:RefCounted,a:int,b:int)->float:
	if not _test(a,b):return 0.
	var n:=normal
	_last_touch[a]=r.time
	_last_touch[b]=r.time
	var ia:=mass_inv[a]
	var ib:=mass_inv[b]
	var pin_a:=_pin(r,a,-n)
	var pin_b:=_pin(r,b,n)
	var den:=ia+ib
	if pin_a:den-=ia*n.dot(rt[a])*n.dot(rt[a])
	if pin_b:den-=ib*n.dot(rt[b])*n.dot(rt[b])
	# Never amplify a nearly tangent normal into a large fore-aft kick.
	var inv:=1./maxf(den,.3*(ia+ib))
	# De-penetration is independent from impulse so resting karts don't bounce.
	var correction:=n*minf(.46,maxf(.0,depth-.002)*.98*inv)
	_move_body(r,a,-correction*ia)
	_move_body(r,b,correction*ib)
	var relative:Vector3=fw[b]*r.speed[b]+rt[b]*r.lateral[b]-fw[a]*r.speed[a]-rt[a]*r.lateral[a]
	var closing:float=-relative.dot(n)
	if closing<=.0:return depth
	var id:=a*COUNT+b
	var new_hit:bool=r.time>=cooldown[id] and closing>.72
	var rest:=.0
	if new_hit:
		rest=.29 if absf(n.dot(rt[a]))>.62 else .18
		# Secondary hits inside a crush absorb energy instead of relaunching the line.
		if _neighbors[a] or _neighbors[b]:rest*=.35
		_neighbors[a]|=1<<b
		_neighbors[b]|=1<<a
		impacts+=1
		hardest=maxf(hardest,closing)
		cooldown[id]=r.time+.225
	var tangent:=relative+n*closing
	var impulse:Vector3=(n*closing*(1.+rest)-tangent.limit_length(.125*closing))*inv
	var da:=-impulse*ia
	var db:=impulse*ib
	r.speed[a]=clampf(r.speed[a]+da.dot(fw[a]),0.,Transmission.MAX_SPEED)
	r.speed[b]=clampf(r.speed[b]+db.dot(fw[b]),0.,Transmission.MAX_SPEED)
	r.lateral[a]=clampf(r.lateral[a]+da.dot(rt[a]),-10.,10.)
	r.lateral[b]=clampf(r.lateral[b]+db.dot(rt[b]),-10.,10.)
	if pin_a and r.lateral[a]*r.lane[a]>0.:r.lateral[a]=0.
	if pin_b and r.lateral[b]*r.lane[b]>0.:r.lateral[b]=0.
	if new_hit:
		_kick(r,a,da,b,closing)
		_kick(r,b,db,a,closing)
	return depth

# Actual impulses from the last 225ms define a chain, so a pileup can build
# across ticks. Independent incidents elsewhere never set off the local HUD.
func _chain(r:RefCounted)->void:
	var linked:=1
	for i in COUNT:
		if not _on_track[i]:continue
		for j in range(i+1,COUNT):
			if _on_track[j] and cooldown[i*COUNT+j]>r.time:
				_neighbors[i]|=1<<j
				_neighbors[j]|=1<<i
	var search:=1
	while search:
		var next:=0
		for i in COUNT:
			if search&(1<<i):next|=_neighbors[i]
		search=next&~linked
		linked|=next
	var n:=0
	for i in COUNT:
		if linked&(1<<i):n+=1
	if n>=3:
		pack_size=n
		pack_time=r.time

# Require an approach, a clean side-by-side moment, then a full kart clear.
# Work on unwrapped progress to exclude lapping, cut-throughs and respawns.
func _overtake(r:RefCounted,a:int,b:int)->void:
	var id:=a*COUNT+b
	var x:float=r.meters[b]-r.meters[a]
	if (not _on_track[a] or not _on_track[b] or absf(x)>7. or r.branch[a]!=r.branch[b]
		or r.time-_last_touch[a]<.26 or r.time-_last_touch[b]<.26
		or r.air_height[a]>.02 or r.air_height[b]>.02 or r.hit[a]>.08 or r.hit[b]>.08
		or r.speed[a]<11. or r.speed[b]<7. or r.time<_pass_lock[id] or r.items.boost_until[a]>r.time
		or r.items.aurora[a]>r.time or r.items.aurora[b]>r.time
		or r.items.stagger[a]>r.time or r.items.stagger[b]>r.time):
		_phase[id]=0
		return
	if x>CLEAR:
		_phase[id]=1
		return
	if _phase[id]==0:return
	if _phase[id]==1:
		if absf(x)>.58:return
		var diff:=center[b]-center[a]
		var side:=diff.dot(rt[a])
		var width:=_span(a,b,rt[a])
		if absf(side)>=width and absf(side)-width<=CLEAN_GAP and absf(diff.dot(rt[a].cross(fw[a])))<.65:
			_phase[id]=2 if side>0. else -2
		return
	if x>-CLEAR:return
	var direction:=_phase[id]/2
	_phase[id]=0
	_pass_lock[id]=r.time+5.
	if r.items.bank[a]>3.-PASS_CREDIT:return
	r.items.charge(r,a,PASS_CREDIT)
	if not a:
		pass_time=r.time
		pass_side=direction
	r.cue(a,"clean_pass")

# A gate can narrow from five abreast to three. If the sidewalls are
# still compressed after the full solve, let the trailing kart tuck behind
# the nearest open bumper. No acceleration, teleport or raw position reset.
func _unpin(r:RefCounted,pairs:PackedInt32Array)->void:
	var best:=-1.
	var lead:=-1
	var tail:=-1
	for k in range(0,pairs.size(),2):
		var a:=pairs[k]
		var b:=pairs[k+1]
		if not _test(a,b) or depth<.025 or absf(normal.dot(rt[a]))<.75:continue
		var space:=(center[b]-center[a]).dot(fw[a])
		if absf(space)<=best:continue
		best=absf(space)
		lead=b if space>0. else a
		tail=a if space>0. else b
	if lead<0:return
	var push:=minf(.12,maxf(.0,HL*2.-best)*.5)
	_move_body(r,lead,fw[lead]*push)
	_move_body(r,tail,-fw[tail]*push)
	if r.speed[tail]>r.speed[lead]-3.:
		r.speed[tail]=maxf(.0,r.speed[tail]-.60)

func resolve(r:RefCounted)->void:
	r.draft=false
	r.near_left=0.
	r.near_right=0.
	var closest:=0.
	var approaching:=0.
	var prior:=impacts
	_neighbors.fill(0)
	r.items.drafting.fill(0)
	for i in COUNT:
		_on_track[i]=int(not r.absent(i))
		if not _on_track[i]:continue
		var surf:Basis=r.route.facing(r.meters[i],r.branch[i])
		rt[i]=surf.x
		fw[i]=-surf.z
		center[i]=r.route.axis(r.meters[i],r.branch[i])+rt[i]*r.lane[i]+Vector3.UP*r.hop_height[i]
		var heading:=surf*Basis(Vector3.UP,-r.slip[i]-r.items.spin(i,r.time))
		fore[i]=-heading.z
		axle[i]=heading.x
		mass_inv[i]=.14 if r.items.aurora[i]>r.time else .27 if r.items.canopy[i]>r.time else 1.
		if i and _on_track[0] and center[i].distance_squared_to(center[0])<256.:
			var v:=center[i]-center[0]
			var x:=v.dot(fw[0])
			var y:=v.dot(rt[0])
			var distance:=v.length()
			var strength:float=1.-smoothstep(2.,15.5,distance)
			var balance:=smoothstep(-2.,2.,y)
			r.near_left=maxf(r.near_left,strength*sqrt(1.-balance))
			r.near_right=maxf(r.near_right,strength*sqrt(balance))
			if closest<strength:
				closest=strength
				approaching=(r.speed[0]-r.speed[i])*clampf(x*.33,-1.,1.)+(r.lateral[0]-r.lateral[i])*clampf(y*.26,-1.,1.)
		if r.air_height[i]>.02 or r.speed[i]<5.:continue
		for j in i:
			if not _on_track[j] or r.air_height[j]>.02 or r.speed[j]<5. or r.branch[i]!=r.branch[j]:continue
			var diff:=center[i]-center[j]
			if diff.length_squared()>263. or fw[j].dot(fw[i])<.76 or absf(diff.dot(surf.y))>1.2:continue
			var ahead:=diff.dot(fw[j])
			if ahead>2.27 and ahead<16. and absf(diff.dot(rt[j]))<1.55:r.items.drafting[j]=1
			ahead=-diff.dot(fw[i])
			if ahead>2.27 and ahead<16. and absf(diff.dot(rt[i]))<1.55:r.items.drafting[i]=1

	r.draft=r.items.drafting[0]!=0
	r.closing=lerpf(r.closing,clampf(approaching,-20.,20.),.21)
	var pairs:=PackedInt32Array()
	for a in COUNT:
		if not _on_track[a]:continue
		for b in range(a+1,COUNT):
			if _on_track[b] and center[a].distance_squared_to(center[b])<18.:
				pairs.append(a)
				pairs.append(b)
	# Sweep alternating directions to propagate compression through the entire
	# field. Wide, quiet straights pay for just one sweep.
	for iteration in 24:
		var residual:=0.
		for k in range(0,pairs.size(),2):
			var j:=k if iteration%2==0 else pairs.size()-k-2
			residual=maxf(residual,_solve(r,pairs[j],pairs[j+1]))
		if residual<.006:break
		if iteration==23 and residual>.04:_unpin(r,pairs)
	if impacts!=prior:_chain(r)
	for a in COUNT:
		for b in COUNT:
			if a!=b:_overtake(r,a,b)

func worst_overlap()->float:
	var max_depth:=.0
	for a in COUNT:
		if not _on_track[a]:continue
		for b in range(a+1,COUNT):
			if _on_track[b] and _test(a,b):max_depth=maxf(max_depth,depth)
	return max_depth
