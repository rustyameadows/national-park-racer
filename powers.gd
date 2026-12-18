extends Node3D
## Race effects are sampled from gameplay, never from the previous render.
## Every wake segment and ricochet has the same location in a still or replay.

const Carvings := preload("power_carvings.gd")
const Paint := preload("power_paints.gd")
const GREEN := Color(.16,1.,.45)
const CITRON := Color(.69,1.,.084)
const GOLD := Color(1.,.62,.034)
const SKY := Color(.24,.78,1.)
const EMBER := Color(1.,.137,.037)
const STRAW := Color(1.,.41,.071)
const VIOLET := Color(.48,.22,1.)
const PEARL := Color(1.,.86,.53)
const AQUA := Color(.07,1.,.84)
const PALETTE := [GREEN,GOLD,SKY,EMBER,STRAW,VIOLET,STRAW]

# One draw per kind of geometry across all 12 karts. No node creation in pose.
class Layer:
	var batch := MultiMesh.new()
	var mat := ShaderMaterial.new()
	var used := 0

	func setup(holder: Node3D, shape: Mesh, shader: Shader, capacity: int) -> void:
		mat.shader = shader
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.use_colors = true
		batch.use_custom_data = true
		batch.mesh = shape
		batch.instance_count = capacity
		batch.visible_instance_count = 0
		batch.custom_aabb = AABB(Vector3(-3000.,-600.,-3000.),Vector3(6000.,1200.,6000.))
		var node := MultiMeshInstance3D.new()
		node.multimesh = batch
		node.material_override = mat
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(node)

	func add(at: Vector3, axes: Basis, col: Color, amount: float, info := Color(0.,0.,0.,0.)) -> void:
		if used >= batch.instance_count or amount <= .001:
			return
		batch.set_instance_transform(used, Transform3D(axes,at))
		batch.set_instance_color(used, Color(col,amount))
		batch.set_instance_custom_data(used,info)
		used += 1

var course: Node3D
# -1 keeps the default camera for solo races and visual studies.
var view_slot:=-1
var tread: RefCounted
var eye := Vector3.ZERO
var view := Basis.IDENTITY
var now := .0
var lamps: Array[OmniLight3D] = []
var priorities := PackedFloat32Array()
var layers: Array[Layer] = []
var cards := Layer.new()
var shadows := Layer.new()
var strokes := Layer.new()
var shield := Layer.new()
var stream := Layer.new()
var flames := Layer.new()
var rocks := Layer.new()
var tumble := Layer.new()
var leaves := Layer.new()
var bugs := Layer.new()

func _grid(cols: int, rows: int, copies: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in copies:
		for j in rows+1:
			for i in cols+1:
				var uv := Vector2(float(i)/cols,float(j)/rows)
				st.set_uv(uv)
				st.add_vertex(Vector3(uv.x,uv.y,float(k)))
	var stride := cols+1
	for k in copies:
		for j in rows:
			for i in cols:
				var n := (k*(rows+1)+j)*stride+i
				for idx: int in [n,n+1,n+stride+1,n+stride+1,n+stride,n]:
					st.add_index(idx)
	return st.commit()

func _batch(layer: Layer, shape: Mesh, code: String, size: int) -> void:
	var shader := rocks.mat.shader if code==Paint.SOLID else null
	if shader==null:
		shader = Shader.new()
		shader.code = code
	layer.setup(self,shape,shader,size)
	layers.append(layer)

func build() -> void:
	course = get_parent().get_parent()
	var wood := Carvings.new()
	_batch(cards,QuadMesh.new(),Paint.LIGHT,1900)
	_batch(shadows,QuadMesh.new(),Paint.SHADE,52)
	_batch(strokes,_grid(1,36,1),Paint.STROKE,384)
	_batch(shield,_grid(8,23,12),Paint.CANOPY,12)
	_batch(stream,_grid(1,42,6),Paint.AURORA,12)
	_batch(flames,_grid(10,18,4),Paint.JETS,12)
	_batch(rocks,wood.skipper(),Paint.SOLID,32)
	_batch(tumble,wood.tumbleweed(),Paint.SOLID,32)
	_batch(leaves,wood.leaf(),Paint.SOLID,176)
	_batch(bugs,wood.firefly(),Paint.SOLID,184)
	for j in 5:
		var light := OmniLight3D.new()
		light.light_specular = .31
		light.omni_attenuation = 1.21
		light.visible = false
		add_child(light)
		lamps.append(light)
		priorities.append(.0)

func _lamp(p: Vector3, color: String, energy: float, radius := 3.) -> void:
	var range_sq := p.distance_squared_to(eye)
	if range_sq > 1400. or energy < .04: return
	var rank := energy/(6.+range_sq)
	var n := 0
	for i in range(1,priorities.size()):
		if priorities[i]<priorities[n]: n=i
	if rank <= priorities[n]: return
	priorities[n] = rank
	var spot := lamps[n]
	spot.position = p
	spot.omni_range = radius
	spot.light_color = Color(color)
	spot.light_energy = energy
	spot.visible = true

func _plane(b: Basis) -> Basis:
	return Basis(b.x,-b.z,b.y)

func _flat(p: Vector3, dir: Vector3, y: float) -> Basis:
	var z := Vector3(-dir.x,0.,-dir.z)
	if z.length_squared()<.001: z=Vector3.BACK
	z=z.normalized()
	var x := Vector3.UP.cross(z)
	x.y=(tread.surface(p+x*y)-tread.surface(p-x*y))/(2.*y)
	z.y=(tread.surface(p+z*y)-tread.surface(p-z*y))/(2.*y)
	return Basis(x,z.cross(x),z).orthonormalized()

func _star(p: Vector3, r: float, c: Color, a: float, spin := .0) -> void:
	if r < .003: return
	var axes := view*Basis(Vector3.BACK,spin)
	cards.add(p,axes.scaled(Vector3.ONE*(3.9*r)),c,a)

func _halo(p: Vector3, r: float, c: Color, a: float) -> void:
	cards.add(p,view.scaled(Vector3.ONE*(r*2.)),c,a,Color(1.,0.,0.,0.))

func _arc(at: Vector3, plane: Basis, r: float, a: float, spread: float, thickness: float, col: Color, weight: float, spiral := .0) -> void:
	if r<.03: return
	strokes.add(at,plane.scaled(Vector3.ONE*r),col,weight,Color(a,spread,thickness/r,spiral))

func _blink(car: Node3D, u: float, col: Color, power: float, start := .85) -> void:
	if u<0. or u>=1.: return
	var pos := car.position+car.basis.y*(.105+.19*u)
	var axes := _plane(car.basis)
	var weight := power*(1.-smoothstep(.15,.98,u))
	for j in 3:
		_arc(pos,axes,start+1.2*u,j*TAU/3.-u*.47,1.78,.29,col,.83*weight)
		_arc(pos,axes,start+.77*u,j*TAU/3.-u*.47+.078,1.41,.082,PEARL,.62*weight)

func _leaf(p: Vector3, size: float, angle: float, roll: float) -> void:
	size*=smoothstep(1.56,3.59,(eye-p).dot(view.z))
	if size < .008: return
	var b := view*Basis.from_euler(Vector3(.64*sin(roll),roll*.75,angle))
	leaves.add(p,b.scaled(Vector3.ONE*size),Color.WHITE,1.,Color(2.,0.,0.,0.))

func pose(t: float, field: Array[Node3D], camera: Camera3D) -> void:
	var kit: RefCounted = course.race.get("items")
	if kit == null:
		visible=false
		return
	visible=true
	now=t
	eye=camera.global_position
	view=camera.global_basis
	tread=course.route_props.tread
	priorities.fill(.0)
	for l in layers: l.used=0
	var hero:=maxi(0,view_slot)
	for i in field.size():
		if view_slot>=0 and is_finite(course.race.finish_at[i]):continue
		var car := field[i]
		if not car.visible: continue
		var dist := eye.distance_to(car.position)
		if dist>104.: continue
		var depth := (eye-car.position).dot(view.z)
		var level := 1. if i==hero else .67*smoothstep(1.64,4.58,depth)*(1.-smoothstep(59.,104.,dist))
		if level<.02: continue
		var detail := i==hero or dist<24.
		var age: float = t-kit.used[i]
		var until: float = kit.canopy[i]-t
		var broken: float = t-kit.blocked[i]
		if until>0.:
			_canopy(car,kit.CANOPY_TIME-until,until,level,detail)
		if broken>=0. and broken<.64:
			_shatter(car,broken/.64,level,detail)
		until=kit.firefly[i]-t
		if until>0.: _swarm(car,kit.FIREFLY_TIME-until,until,level,detail)
		until=kit.wake_until[i]-t
		if until>0.: _catch_wake(car,minf(until*4.,1.)*level)
		until=kit.aurora[i]-t
		if until>0.: _aurora(car,t-kit.run_start[i],until,level,detail)
		if age>=0.:
			match kit.kind[i]:
				2:
					if age<kit.GUST_TIME: _gust(car,age/kit.GUST_TIME,level,detail)
				3,4:
					if age<.36: _release(car,age/.36,level,kit.kind[i]==3,detail)
				6:
					if age<.72: _sunburst(car,age/.72,level,detail)
		if kit.drift_level[i]>0 and course.race.air_height[i]<.02:
			_tire_sparks(car,kit.drift_level[i],.0,level,detail)
		elif kit.kick_until[i]>t:
			_tire_sparks(car,kit.kick_level[i],t-kit.kicked[i]+.001,level,detail)
		until=kit.boost_until[i]-t
		if until>0.: _boost(car,t-kit.spent[i],until,level,detail,course.race.slip[i])
		var hit: float = t-kit.tagged[i]
		if hit>=0. and hit<.55: _impact(car,hit/.55,level)
		until=kit.protected_until[i]-t
		if until>0. and kit.aurora[i]<=t: _protection(car,until,level)
	_rolls(kit.rolls)
	_track(kit.trails,field.size())
	for pop: Dictionary in kit.pops: _burst(pop)
	for l in layers:
		l.batch.visible_instance_count=l.used
	for l: Layer in [cards,bugs]: l.mat.set_shader_parameter("seconds",t)
	for j in lamps.size(): lamps[j].visible=priorities[j]>0.

func _canopy(car: Node3D, age: float, left: float, level: float, detail: bool) -> void:
	var ease := smoothstep(.0,.24,age)*smoothstep(.0,.41,left)
	var strength := level*ease
	shield.add(car.position,car.basis,Color.WHITE,level,Color(age,1.-smoothstep(.0,.43,left),0.,0.))
	_blink(car,age/.43,GREEN,level)
	_lamp(car.transform*Vector3(.52,1.52,.73),"6eff82",strength*1.36)
	var base := car.position+car.basis.y*.19
	for k in 3:
		_arc(base,_plane(car.basis),1.34,age*1.6+k*TAU/3.,1.59,.17,GREEN,strength)
	for j in (28 if detail else 12):
		var f := fposmod(j*.372+age*.553,1.)
		var a := TAU*j*.618+age*.95
		var r := 1.77*sin(f*2.13+.88)
		var p := car.transform*Vector3(cos(a)*r,1.04-1.42*cos(f*2.13+.88),r*sin(a))
		var size := sin(PI*f)*ease
		if j%4==0: _leaf(p,.149*size,-a+.61,age*3.+j)
		else: _star(p,.067*size,PEARL if j%2 else CITRON,strength*(.69+.31*sin(10.*age+j)),a)

func _shatter(car: Node3D, u: float, level: float, detail: bool) -> void:
	var power := level*(1.-u*u)
	_blink(car,u,GREEN,power)
	_lamp(car.position+Vector3.UP,"b0ff69",power*2.1)
	for k in (24 if detail else 12):
		var a := 2.39996*k
		var r := 1.18+u*(.95+.47*sin(k*4.7))
		var p := car.transform*Vector3(r*cos(a),.96+.76*sin(k*2.)+2.61*u-2.76*u*u,r*sin(a)+4.86*u)
		if k%2: _leaf(p,.197*power,a+u*6.,u*8.+k)
		else: _star(p,.095*power,CITRON,power,a+u*3.)

func _swarm(car: Node3D, age: float, left: float, level: float, detail: bool) -> void:
	var ease := smoothstep(.0,.2,age)*smoothstep(.0,.23,left)
	var power := level*ease
	_blink(car,age/.38,GOLD,level)
	_lamp(car.transform*Vector3(.0,.61,1.84),"ffde58",power*.81)
	for k in (6 if detail else 2):
		var s := 1. if k%2 else -1.
		var j := floorf(k*.5)
		var x := s*(1.04+.128*j+.173*sin(5.7*age+k*2.5))
		var y := .39+.236*j+sin(age*7.45+k*2.4)*.124
		var z := .49+j*.17+cos(age*5.+k)*.26
		var p := car.transform*Vector3(x,y,z)
		var flutter := car.basis*Basis.from_euler(Vector3(.18*sin(k+age*7.),.22*cos(age*6.+k),.28*s*cos(age*6.4+k)))
		var size := (.109+.023*sin(9.*age+k))*ease*smoothstep(1.55,3.46,(eye-p).dot(view.z))
		if size>.003:
			bugs.add(p,flutter.scaled(Vector3.ONE*size),Color.WHITE,power,Color(3.,k*3.23,0.,0.))
		_halo(p,.31,GOLD,.56*power)
		var path := Basis(car.basis.x,car.basis.y,car.basis.z*1.94+car.basis.x*s*.36)
		strokes.add(p,path,CITRON if k%3 else GOLD,power*.87,Color(k*1.7-age*6.1,s*4.71,.53,-2.))
		for n in (5 if detail else 2):
			var u := fposmod(n*.398+k*.173+age*2.06,1.)
			var v := Vector3(s*(.172*u+.13*sin(7.*u+k)),.29*u+.13*sin(4.*u+n),u*2.18)
			_star(p+car.basis*v,.066*sin(PI*u),CITRON if n%2 else PEARL,power,k+u)

func _catch_wake(car: Node3D, power: float) -> void:
	for side: float in [-1.,1.]:
		var p := car.transform*Vector3(side*.84,.32,.94)
		_halo(p,.52,CITRON,power*.59)
		for i in 6:
			var u := fposmod(now*2.77+i*.618,1.)
			var v := Vector3(side*(.22+u*.33),u*.72+.13*sin(i*2.9+now),u*1.94)
			_star(p+car.basis*v,.093*sin(u*PI),GOLD,power,side*u*4.)

func _aurora(car: Node3D, age: float, left: float, level: float, detail: bool) -> void:
	var power := level*smoothstep(.0,.154,age)*smoothstep(.0,.27,left)
	stream.add(car.position,car.basis,Color.WHITE,power,Color(age,0.,0.,0.))
	_blink(car,age/.41,VIOLET,level)
	_lamp(car.transform*Vector3(.24,.78,1.77),"c394ff",1.09*power)
	for k in 3:
		var b := car.basis*Basis(Vector3.RIGHT,.14*sin(age*4.+k*2.))
		var p := car.position+b.y*(.39+.36*k)
		_arc(p,_plane(b),1.24+.22*sin(k),k*TAU/3.+age*2.2,2.97,.11,AQUA if k%2 else VIOLET,power*.71,-.26)
	for j in (22 if detail else 9):
		var u := fposmod(.617*j+age*1.65,1.)
		var s := 1. if j%2 else -1.
		var p := car.transform*Vector3(s*(.91+.26*sin(j*1.8)+.48*u),.31+.59*u+.97*absf(sin(j*1.82)),u*3.18-.67)
		_star(p,.081*sin(u*PI),AQUA if j%3 else VIOLET,power,j*.17+u)

# Short bursts at the two rear contact patches. Charge sparks arc
# sideways. On release they fan out into longer, straight streaks.
const SPARKS:=[SKY,GOLD,Color(1.,.185,.061)]
func _tire_sparks(car: Node3D, stage: int, age: float, level: float, detail: bool) -> void:
	var c: Color=SPARKS[stage-1]
	var exit:=age>.0
	var strength:=level*(.56+.14*stage)
	var spread:=.57 if not exit else 1.12+stage*.37
	if exit:
		strength*=1.-smoothstep(.09,course.race.items.KICK_TIME[stage-1],age)
		_blink(car,age/.28,c,strength*.66)
	for side: float in [-1.,1.]:
		var origin:=car.transform*Vector3(.92*side,.13,1.01)
		var phase:=now*4.2+side*.23
		_halo(origin,.3+.08*stage,c,strength*(.57+.1*cos(phase*9.)))
		for j in (5+stage*2 if detail else 3):
			var u:=fposmod(phase*(1.+.03*j)+j*.618,1.)
			var height:=4.*u*(1.-u)*(.10+.18*fposmod(j*.724,1.))
			var p:=origin+car.basis*Vector3(side*u*(.18+.41*absf(sin(j*3.51))),height,u*spread)
			var alpha:=strength*sin(u*PI)
			if exit and j%2==0:
				var axes:=Basis(car.basis.x,car.basis.z,-car.basis.y)
				axes=axes*Basis(Vector3.BACK,-side*.19)
				cards.add(p,Basis(axes.x*.15,axes.y*.76,axes.z),c,alpha,Color(4.,0.,0.,0.))
			else:_star(p,.039+.022*(1.-u),PEARL if j%4==0 else c,alpha,phase+j)

func _boost(car: Node3D, age: float, left: float, level: float, detail: bool, slip: float) -> void:
	var body: Transform3D = car._body.global_transform
	var pulse := 1.-smoothstep(.028,.24,age)
	# A second charge extends the injection without extinguishing either jet.
	var strength := smoothstep(.0,.09,left)*(1. if left+age>1.001 else smoothstep(.0,.043,age))
	var power := level*strength
	var deflection := clampf(slip,-.55,.55)*.26
	var span := (1.04+.34*pulse+.087*sin(31.*now))*strength
	flames.add(body.origin,body.basis,Color.WHITE,power,Color(now,deflection,span,0.))
	var port := body*Vector3(-.233,.268,1.231)
	_halo(port,.32+.13*pulse,SKY,.48*power)
	_lamp(port+body.basis.z*.61,"ff9037",power*(.57+pulse*.58),2.4)
	_blink(car,age/.31,STRAW,level)
	for k in (17 if detail else 6):
		var u := fposmod(k*.618+now*(3.09+.51*cos(k)),1.)
		var s := -1. if k%2 else 1.
		var p := port+body.basis*Vector3(s*(.067+u*(.19+.147*sin(k*4.91)))+u*u*deflection,.31*u+.174*sin(k*2.8)*u,u*1.82)
		var r := (.032+.023*sin(k*5.41))*sin(u*PI)
		_star(p,r,PEARL if k%3 else STRAW,power,k+u)
	for side: float in [-1.,1.]:
		var axis := Basis(car.basis.x,car.basis.z,-car.basis.y)
		var point := car.transform*Vector3(side*.91,.27,1.22)
		# Warm draft lines at the rear corners. A brief fan on ignition.
		for j in (3 if detail else 1):
			var u := fposmod(.37*j+age*2.64,1.)
			var pos := point+car.basis*Vector3(side*(.113+.31*u+.18*pulse),.08*j+.16*u,u*1.39)
			var b := axis*Basis(Vector3.BACK,-side*(.17+.19*pulse))
			var line := Basis(b.x*.15,b.y*(.57+.74*u),b.z)
			cards.add(pos,line,STRAW if j else PEARL,power*.69*sin(PI*u),Color(4.,0.,0.,0.))

func _gust(car: Node3D, u: float, level: float, detail: bool) -> void:
	# Five successive curls fill the cone, narrow at the nose and spreading
	# across the road ahead. The leading edge samples the bank for clearance.
	var power := smoothstep(.0,.12,u)*(1.-smoothstep(.59,1.,u))*level
	_blink(car,u,SKY,level)
	for k in 5:
		var f := clampf((u*.42+.036-.031*k)/.26,0.,1.)
		if f<=0.: continue
		var radius := 1.5+3.8*f
		var p := car.transform*Vector3(.0,.0,-13.5*f)
		p.y = tread.surface(p)
		var point := p+car.basis.y*(.22+.22*k)
		var roll := Basis(car.basis.x*radius,-car.basis.z*1.24,car.basis.y)
		_arc(point,roll,1.,.17,PI-.34,.27,SKY if k%2 else Color(.71,1.,1.),power*.88)
		if k%2==0:
			for s: float in [-1.,1.]:
				var curl := point+car.basis.x*(s*radius*.77)+car.basis.y*.49
				var plane := car.basis*Basis(Vector3.UP,s*.53)
				_arc(curl,plane,.78+.39*f,-1.58,s*6.97,.255,SKY,power,.84)
				_arc(curl,plane,.77+.39*f,-1.29,s*5.14,.093,Color.WHITE,power*.71,.65)
		if k==1: _lamp(point,"7aeaff",2.71*power,4.8)
	for k in (34 if detail else 16):
		var f := clampf((u-.26*fposmod(k*.38,1.))*1.34,0.,1.)
		var side := sin(k*7.12)
		var p := car.transform*Vector3(side*(1.5+3.74*f),.33+(1.16+.84*sin(k*3.7))*sin(f*2.61),-1.11-11.96*f)
		if k%4==0: _leaf(p,power*.19,k*1.44+u*8.,k+u*6.)
		else: _star(p,.113*power,SKY,power,u*4.+k)

func _sunburst(car: Node3D, u: float, level: float, detail: bool) -> void:
	_blink(car,u*1.8,GOLD,level)
	var power := level*smoothstep(.0,.12,u)*(1.-smoothstep(.47,1.,u))
	var angle := .32*sin(PI*u)
	var radius := .74+1.01*(1.-pow(1.-u,4.))
	var p := car.position+car.basis.y*.98
	_lamp(p+car.basis.z*1.48,"ffb238",1.42*power,3.84)
	# A stylized sun with two concentric, broken rims and tapered rays. Leave
	# the centre clear so that even its brightest phase frames the driver.
	for j in 6:
		_arc(p,view,radius*.89,j*TAU/6.+angle,.91,.106,PEARL,power)
		_arc(p,view,radius*.95,j*TAU/6.-angle,.89,.19,STRAW,.75*power)
	for j in (18 if detail else 10):
		var a := j*TAU/(18. if detail else 10.)+angle
		var axes := view*Basis(Vector3.BACK,a)
		var tip := p+axes.y*radius*1.04
		var b := Basis(axes.x*.32,axes.y*(.69 if j%2 else 1.32),axes.z)
		cards.add(tip,b,GOLD,power*1.2,Color(4.,0.,0.,0.))
		_star(tip+axes.y*(.33 if j%2 else .62),.114,PEARL,power,a)
		_halo(tip,.42,STRAW,.29*power)
	for s: float in [-1.,1.]:
		var at := car.transform*Vector3(s*(1.59-1.17*u),.29+1.67*sin(PI*u),1.05)
		_star(at,.28,PEARL,power,4.*u)
		_halo(at,.55,GOLD,.74*power)

func _impact(car: Node3D, u: float, level: float) -> void:
	var power := level*(1.-smoothstep(.24,1.,u))
	_blink(car,u*1.5,EMBER,power)
	_lamp(car.position+car.basis.y*1.11,"ff664f",power*1.63)
	for j in 11:
		var a := TAU*j/11.+.3*u
		var outward := Vector3(cos(a),0.,sin(a))
		var p := car.transform*(outward*(1.13+.72*u)+Vector3(.0,.61+1.25*sin(PI*u)+.31*sin(j*7.27),u*.53))
		_star(p,.162*power,GOLD if j%2 else EMBER,power,a+u)
		_halo(p,.314,EMBER,.34*power)

func _protection(car: Node3D, left: float, level: float) -> void:
	var power := level*smoothstep(.0,.38,left)
	var axes := _plane(car.basis)
	for j in 3:
		var a := j*TAU/3.+now*3.86
		var p := car.position+car.basis.y*(.74+.116*sin(now*6.+j*2.1))
		var tip := p+(axes.x*cos(a)+axes.y*sin(a))*1.32
		_arc(p,axes,1.32,a-1.19,1.21,.101,PEARL,.66*power)
		_star(tip,.096,PEARL,power,a)

func _release(car: Node3D, u: float, level: float, stone: bool, detail: bool) -> void:
	# Sweep forward from both front wheels for the Skipper. When dropping a
	# trap, the escaping chaff flicks up behind the two rear tires instead.
	var col := EMBER if stone else STRAW
	var sign_z := -1. if stone else 1.
	var power := sin(u*PI)*level
	_blink(car,u*1.29,col,level)
	for s: float in [-1.,1.]:
		var point := car.transform*Vector3(.25*s,.31,.64*sign_z)
		var arc := _plane(car.basis)
		var start := (.0 if s>0. else PI)+s*sign_z*(.58-u*1.21)
		_arc(point,arc,1.04,start,-s*sign_z*.97,.204,col,power*1.04)
		for j in (8 if detail else 4):
			var x := .79+.53*u+.27*sin(j*1.716)*u
			var y := .24+(.57+.42*sin(j*2.1))*sin(PI*u)
			var z := .49+u*(1.69+.71*cos(j*2.9))
			var p := car.transform*Vector3(x*s,y,z*sign_z)
			if j%2:
				_star(p,.096*power,col if j%3 else PEARL,power,.45*j+u)
			else:
				var radius := .087*power*smoothstep(1.4,3.55,(eye-p).dot(view.z))
				if radius<.004: continue
				var b := view*Basis.from_euler(Vector3(j+u*2.,.78*sin(4.*u+j),s*(u*3.71+j)))
				var axes := b*Basis.from_scale(Vector3(.88 if stone else .49,1.,1.)*radius)
				leaves.add(p,axes,Color.WHITE,1.,Color(2.23 if stone else 2.44,0.,0.,0.))

func _rolls(rolls: Array) -> void:
	for roll: Dictionary in rolls:
		var p: Vector3 = roll.pos
		var dist := p.distance_to(eye)
		var depth := (eye-p).dot(view.z)
		if dist>119. or depth<.94: continue
		p.y=tread.surface(p)
		var stone: bool = roll.kind==3
		var age: float = now-roll.born
		var t: float = roll.travel
		var r := .62 if stone else .78
		# A dropped trap rolls below the low chase camera. Ease it out by
		# depth so it can't sweep across the lens and hide the driver.
		var scale := lerpf(.72,1.,smoothstep(.0,.106,age))*smoothstep(.92,2.91,depth)
		var level := smoothstep(.97,3.1,depth)*(1.-smoothstep(71.,119.,dist))
		var tint := EMBER if stone else STRAW
		var b := _flat(p,roll.dir,.48)
		var plane := _plane(b)
		var local := b*Basis(Vector3.RIGHT,-t/r)
		var lift := .018 if stone else .056*absf(sin(3.83*t))
		if not stone:
			local = local*Basis(Vector3.FORWARD,roll.id*2.17+.26*sin(t*2.3))
		var center := p+b.y*(r*scale+lift)
		var geom := rocks if stone else tumble
		geom.add(center,local.scaled(Vector3.ONE*r*scale),Color.WHITE,1.,Color(.0 if stone else 1.,0.,0.,0.))
		var floor_point := p+b.y*.073
		shadows.add(floor_point,plane.scaled(Vector3.ONE*3.16*r),Color.WHITE,.64*level)
		shadows.add(p+b.y*.048,plane.scaled(Vector3.ONE*1.89*r),Color.WHITE,.86*level)
		cards.add(floor_point+b.y*.026,plane.scaled(Vector3.ONE*3.79*r),tint,.95*level,Color(2.,-now*1.67,0.,0.))
		_lamp(p+b.y*.41,tint.to_html(false),level*(.9 if stone else .61),2.43)
		if dist>53.: continue
		_halo(center,.98,tint,.16*level)
		for j in (12 if stone else 6):
			var side := 1. if j%2 else -1.
			var u := fposmod(2.7*age+j*.618,1.)
			var x := side*(.31+.58*u)
			var z := .21+u*(1.6 if stone else .74)
			var pos := p+b*Vector3(x,.16+(.29+.18*sin(j*3.7))*sin(PI*u),z)
			_star(pos,.079*sin(PI*u),GOLD if j%3 else tint,level,u*4.+j)
		if stone:
			for s: float in [-1.,1.]:
				var axis := Basis(b.x,b.z,-b.y)
				var line := Basis(axis.x*.19,axis.y*2.12,axis.z)
				cards.add(p+b*Vector3(s*.36,.249,1.31),line,EMBER,.88*level,Color(4.,0.,0.,0.))

func _track(trails: Array, field_size: int) -> void:
	# The stamped track stays where the rear tires passed, independent of
	# subsequent steering or speed. Never bridge a gap or join two racers.
	var prior: Array = []
	prior.resize(field_size)
	var points := PackedVector3Array()
	points.resize(field_size)
	for q: Dictionary in trails:
		var owner: int = q.owner
		var p: Vector3 = q.pos
		var age: float = now-q.born
		var distance := eye.distance_to(p)
		var power := smoothstep(1.66,3.37,distance)*(1.-smoothstep(51.,84.,distance))*(1.-smoothstep(.76,1.15,age))
		if power<.016: continue
		p.y=tread.surface(p)
		var side: Vector3 = q.side
		if prior[owner]!=null:
			var a: Dictionary = prior[owner]
			var delta := p-points[owner]
			var gap: float = q.born-a.born
			var length := delta.length()
			if length>.067 and length<4.72 and absf(gap)<.17:
				var across := side.lerp(a.side,.5).normalized()
				var forward := delta.normalized()*signf(gap)
				var up := across.cross(forward).normalized()
				if up.y>.38:
					var mid := p-delta*.5+up*.098
					var seam := .031+absf(side.cross(a.side).y)
					var strip := Basis(across*2.42,forward*(length+seam),up)
					cards.add(mid,strip,GOLD,power*.95,Color(3.,(q.born+a.born)*2.3-now*.87,absf(gap)*2.3,0.))
		prior[owner] = q
		points[owner] = p
		if distance>42.: continue
		var f: float = q.born*75.81+owner*2.71
		var x := .91*sin(f)
		var hovering := p+side*(x+.17*sin(f+age*8.))+Vector3.UP*(.22+age*.46+.14*cos(f+age*6.))
		_star(hovering,.071+.024*sin(age*9.1+f),CITRON if x<0. else PEARL,power,age+f)
		_halo(hovering,.33,GOLD,power*.39)
		var size := .069*power*smoothstep(1.71,3.37,(eye-hovering).dot(view.z))
		if cos(f)>.64 and size>.003:
			var axes := Basis.looking_at(Vector3.UP.cross(side),Vector3.UP)
			bugs.add(hovering,axes.scaled(Vector3.ONE*size),Color.WHITE,power,Color(3.,f,0.,0.))
		if cos(f)<-.79: _lamp(hovering,"ffce43",power*.34,1.89)

func _burst(pop: Dictionary) -> void:
	var p: Vector3 = pop.pos
	var u: float = (now-pop.born)/.55
	if u<.0 or u>=1. or p.distance_squared_to(eye)>5600.: return
	var c: Color = PALETTE[pop.kind]
	var power := (1.-smoothstep(.24,1.,u))
	_lamp(p+Vector3.UP*.36,c.to_html(false),1.77*power)
	_halo(p,.97+u*.61,c,.38*power)
	for j in 19:
		var a := j*2.39996
		var r := (.41+1.53*(1.-pow(1.-u,2.)))*(.81+.27*sin(j*5.36))
		var h := .19+(1.+.54*sin(j*2.14))*u*3.76-3.09*u*u
		var q := p+Vector3(cos(a)*r,h,sin(a)*r)
		if pop.kind==0 and j%3==0: _leaf(q,.19*power,a+u*6.,a+u*7.)
		else: _star(q,power*(.103+.036*cos(j)),c if j%3 else PEARL,power,a+u*3.)
