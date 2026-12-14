extends RefCounted
## Resolve contacts in world space. Laps and forks share the same space but
## never share a lane number. Compare the footprints of the two oriented karts.
const HW:=.934
const HL:=1.19
const COUNT:=12
const H:=1./60.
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

func _init():
	for j in COUNT:
		for a in [center,fw,rt,fore,axle]:a.append(Vector3.ZERO)
		mass_inv.append(1.)
	cooldown.resize(COUNT*COUNT)

func _test(a:int,b:int)->bool:
	var delta:=center[b]-center[a]
	if delta.length_squared()>9.36 or absf(delta.dot(rt[a].cross(fw[a])))>1.18:return false
	depth=10.
	for axis:Vector3 in [axle[a],axle[b],fore[a],fore[b]]:
		var offset:=delta.dot(axis)
		var overlap:=HW*(absf(axle[a].dot(axis))+absf(axle[b].dot(axis)))+HL*(absf(fore[a].dot(axis))+absf(fore[b].dot(axis)))-absf(offset)
		if overlap<=0.:return false
		if overlap<depth:
			depth=overlap
			normal=axis if offset>0. else -axis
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
	r.impact_side[i]=side_sign if side_sign else signf(twist)
	if i==0:
		r.contact=.17
		r.shock=clampf(r.shock+amount,0.,1.)
		if mag>1.24 and r.time-r.last_thud>.144:
			r.events.append("bump")
			r.last_thud=r.time

func _solve(r:RefCounted,a:int,b:int)->void:
	if not _test(a,b):return
	var n:=normal
	var ia:=mass_inv[a]
	var ib:=mass_inv[b]
	if n.dot(rt[a])*r.lane[a]<-r.bound[a]+.07:ia*=.08
	if n.dot(rt[b])*r.lane[b]>r.bound[b]-.07:ib*=.08
	var inv:=1./(ia+ib)
	# Remove overlap separately, so resting bodies cannot generate energy.
	var correction:=n*maxf(.0,depth-.002)*.96*inv
	_move_body(r,a,-correction*ia)
	_move_body(r,b,correction*ib)
	var relative:Vector3=fw[b]*r.speed[b]+rt[b]*r.lateral[b]-fw[a]*r.speed[a]-rt[a]*r.lateral[a]
	var closing:float=-relative.dot(n)
	if closing<=.0:return
	var id:=a*COUNT+b
	var new_hit:bool=r.time>=cooldown[id] and closing>.72
	var rest:=.0
	if new_hit:
		rest=.32 if absf(n.dot(rt[a]))>.62 else .21
		impacts+=1
		hardest=maxf(hardest,closing)
		cooldown[id]=r.time+.225
	var tangent:=relative+n*closing
	var impulse:Vector3=(n*closing*(1.+rest)-tangent.limit_length(.154*closing))*inv
	var da:=-impulse*ia
	var db:=impulse*ib
	r.speed[a]=maxf(.0,r.speed[a]+da.dot(fw[a]))
	r.speed[b]=maxf(.0,r.speed[b]+db.dot(fw[b]))
	r.lateral[a]+=da.dot(rt[a])
	r.lateral[b]+=db.dot(rt[b])
	if new_hit:
		_kick(r,a,da,b,closing)
		_kick(r,b,db,a,closing)

func resolve(r:RefCounted)->void:
	r.draft=false
	r.near_left=0.
	r.near_right=0.
	var closest:=0.
	var approaching:=0.
	for i in COUNT:
		var surf:Basis=r.route.facing(r.meters[i],r.branch[i])
		rt[i]=surf.x
		fw[i]=-surf.z
		center[i]=r.route.axis(r.meters[i],r.branch[i])+rt[i]*r.lane[i]+Vector3.UP*r.hop_height[i]
		var heading:=surf*Basis(Vector3.UP,-r.slip[i])
		fore[i]=-heading.z
		axle[i]=heading.x
		mass_inv[i]=.27 if r.items.canopy[i]>r.time else 1./(1.+.054*cos(i*2.014))
		if i:
			var v:=center[i]-center[0]
			var x:=v.dot(fw[0])
			var y:=v.dot(rt[0])
			var distance:=v.length()
			if distance>16.:continue
			var strength:float=1.-smoothstep(2.,15.5,distance)
			var balance:=smoothstep(-2.,2.,y)
			r.near_left=maxf(r.near_left,strength*sqrt(1.-balance))
			r.near_right=maxf(r.near_right,strength*sqrt(balance))
			if closest<strength:
				closest=strength
				approaching=(r.speed[0]-r.speed[i])*clampf(x*.33,-1.,1.)+(r.lateral[0]-r.lateral[i])*clampf(y*.26,-1.,1.)
			if x>2.27 and x<10.9 and absf(y)<1.3 and absf(surf.y.dot(v))<1.2:
				r.draft=true

	r.items.drafting[0]=int(r.draft)
	for i in range(1,COUNT):
		r.items.drafting[i]=0
		for j in COUNT:
			if i==j:continue
			var v:=center[j]-center[i]
			if v.length_squared()>124.:continue
			var x:=v.dot(fw[i])
			if x>2.27 and x<10.9 and absf(v.dot(rt[i]))<1.3 and absf(v.dot(rt[i].cross(fw[i])))<1.2:
				r.items.drafting[i]=1
				break
	r.closing=lerpf(r.closing,clampf(approaching,-20.,20.),.21)
	var pairs:=PackedInt32Array()
	for a in COUNT:
		for b in range(a+1,COUNT):
			if center[a].distance_squared_to(center[b])<12.75:
				pairs.append(a)
				pairs.append(b)
	for _iteration in 8:
		for k in range(0,pairs.size(),2):
			_solve(r,pairs[k],pairs[k+1])

func worst_overlap()->float:
	var max_depth:=.0
	for a in COUNT:
		for b in range(a+1,COUNT):
			if _test(a,b):max_depth=maxf(max_depth,depth)
	return max_depth
