extends Node3D
## All lanes use one mystery face. Only the catch animation and the HUD
## see the drawn item. The race clock controls the pin's return.
const Badges := preload("trail_badges.gd")
const RETURN := preload("items.gd").RETURN
var course: Node3D
var view_slot:=0
var visibility_layer:=1
var holder: RefCounted
var gates: Array[Gate] = []
var faces: Array[ShaderMaterial] = []
var socket: ShaderMaterial
var halo: ShaderMaterial
var pin: ArrayMesh
var glow: QuadMesh
var mark: PlaneMesh
var catches: Array[MeshInstance3D] = []
var sparks := MultiMesh.new()
var used := 0

class Gate:
	var coin: MeshInstance3D
	var pad: MeshInstance3D
	var halo: MeshInstance3D
	var position: Vector3
	var frame: Basis

const FACE := """
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D art : source_color, filter_linear_mipmap_anisotropic;
instance uniform float phase = 0.;
void fragment(){
	vec3 enamel = texture(art,UV).rgb;
	float diagonal = dot(UV,vec2(1.,.42));
	float shine = 1.-smoothstep(.0,.098,abs(diagonal+1.0-3.82*fract(phase*.292)));
	vec3 gold = mix(vec3(.48,.116,.02),vec3(1.,.665,.156),COLOR.g);
	vec3 base = mix(gold,enamel,COLOR.r);
	ALBEDO = base*(.96-.81*COLOR.r);
	EMISSION = base*mix(.61,1.46,COLOR.r)+vec3(.43,.28,.12)*shine*COLOR.r;
	METALLIC = .56*(1.-COLOR.r);
	ROUGHNESS = mix(.31,.74,COLOR.r);
}
"""

const HALO := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec3 tint : source_color;
instance uniform float phase = 0.;
void fragment(){
	vec2 p = (UV-.5)*2.;
	float a = phase*1.26;
	float dist = length(p);
	float rim = pow(max(0.,1.-3.1*abs(dist-.56)),3.0)*.38;
	vec2 q = abs(p-.536*vec2(cos(a),sin(a)));
	float twinkle = 1.-smoothstep(.32,1.,(q.x+q.y+q.x*q.y*98.)*7.);
	twinkle *= smoothstep(-.22,.66,cos(a*3.));
	ALBEDO = tint*1.83 + twinkle*vec3(1.75,1.62,1.35);
	ALPHA = rim + twinkle;
}
"""

const FOOT := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec3 tint : source_color;
instance uniform float phase = 0.;
instance uniform float charge = 1.;
instance uniform float pulse = 1.;
void fragment(){
	vec2 p = (UV-.5)*2.;
	float r = length(p);
	float width = clamp(fwidth(r),.009,.08);
	float angle = atan(p.y,p.x);
	float arc = smoothstep(-.96,-.62,cos(angle*3.+phase*1.86));
	float loop = 1.-smoothstep(.021,.021+width,abs(r-.604));
	float inner = 1.-smoothstep(.008,.008+width,abs(r-.47));
	float shadow = (1.-smoothstep(.0,.64,r))*(.25+.28*charge);
	float lit = loop*arc*(.23+.67*charge) + inner*.29*charge;
	lit += (1.-smoothstep(.025,.025+width,abs(r-.52-.37*pulse)))*(1.-pulse);
	ALBEDO = mix(vec3(.04,.011,.024),tint*1.84+.24,clamp(1.6*lit,.0,1.));
	ALPHA = min(.96,shadow+lit);
}
"""

const SPARK := """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;
void fragment(){
	vec2 p=abs(UV-.5)*2.;
	float a=1.-smoothstep(.52,1.,p.x+p.y+p.x*p.y*5.);
	ALBEDO = COLOR.rgb*2.1;
	ALPHA = a;
}
"""

func _material(shader: Shader, id: int, badge := false) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	if badge:
		mat.set_shader_parameter("art", Badges.texture(id))
	else:
		mat.set_shader_parameter("tint", Badges.ink(id))
	return mat


func build() -> void:
	course = get_parent().get_parent()
	var face := Shader.new()
	var base := Shader.new()
	var rim := Shader.new()
	face.code = FACE
	base.code = FOOT
	rim.code = HALO
	for id in range(Badges.MYSTERY+1):
		faces.append(_material(face, id, true))
	socket = _material(base, Badges.MYSTERY)
	halo = _material(rim, Badges.MYSTERY)
	pin = _coin()
	glow = QuadMesh.new()
	glow.size = Vector2.ONE*2.68
	mark = PlaneMesh.new()
	mark.size = Vector2.ONE*2.12
	var star := QuadMesh.new()
	var material := ShaderMaterial.new()
	material.shader = Shader.new()
	material.shader.code = SPARK
	star.material = material
	sparks.transform_format = MultiMesh.TRANSFORM_3D
	sparks.use_colors = true
	sparks.mesh = star
	sparks.instance_count = 120
	sparks.visible_instance_count = 0
	var flecks := MultiMeshInstance3D.new()
	flecks.multimesh = sparks
	flecks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(flecks)


# Turn a stepped brass blank and stamp a ring of small edge cuts.
# Front and back use a complete illustration, even from a trackside camera.
func _coin() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const N := 48
	var rings := [Vector2(.687,.106), Vector2(.724,.065), Vector2(.724,-.065), Vector2(.687,-.106)]
	for j in N:
		var a := Vector2.from_angle(j*TAU/N)
		var b := Vector2.from_angle((j+1)*TAU/N)
		for side in [-1.,1.]:
			for v: Vector2 in [Vector2.ZERO, a, b]:
				st.set_normal(Vector3.BACK*side)
				st.set_color(Color.RED)
				st.set_uv(Vector2(.5,.5)+v*Vector2(.49*side,-.49))
				st.add_vertex(Vector3(v.x*.687,v.y*.687,side*.106))
		for k in 3:
			for id in [0,1,2,2,1,3]:
				var edge := a if id%2 == 0 else b
				var ring: Vector2 = rings[k+int(id>=2)]
				var n := Vector3(edge.x,edge.y,1.-k).normalized()
				st.set_normal(n)
				st.set_color(Color(0.,.83 if k==0 else .48 if j%2 else .1,0.))
				st.set_uv(Vector2.ZERO)
				st.add_vertex(Vector3(edge.x*ring.x, edge.y*ring.x, ring.y))
	return st.commit()


func _mesh(shape: Mesh) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = shape
	m.layers=visibility_layer
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	return m


func _ground_axis(p: Vector3, axis: Vector3) -> Vector3:
	# Fit the locator ring to the bank and surface relief at each lane.
	var a := p-axis*.64
	var b := p+axis*.64
	a.y = course.route_props.tread.surface(a)
	b.y = course.route_props.tread.surface(b)
	return (b-a).normalized()


func _mount(kit: RefCounted) -> void:
	holder = kit
	while gates.size() < kit.gates.size():
		var gate := Gate.new()
		gate.coin = _mesh(pin)
		gate.halo = _mesh(glow)
		gate.pad = _mesh(mark)
		gates.append(gate)
	for j in gates.size():
		var g := gates[j]
		g.coin.visible = false
		g.pad.visible = false
		g.halo.visible = false
		if j >= kit.gates.size():
			continue
		var item: Dictionary = kit.gates[j]
		var p: Vector3 = course.route.track(item.d,item.path,item.x)
		p.y = course.route_props.tread.surface(p)
		g.position = p
		g.frame = course.route.facing(item.d,item.path)
		var across := _ground_axis(p,g.frame.x)
		var back := _ground_axis(p,g.frame.z)
		var up := back.cross(across).normalized()
		g.pad.transform = Transform3D(Basis(across,up,across.cross(up)),p+Vector3.UP*.026)
		g.coin.material_override = faces[Badges.MYSTERY]
		g.halo.material_override = halo
		g.pad.material_override = socket


func _display(g: Gate, item: Dictionary, d: float, t: float, camera: Camera3D) -> void:
	var remain := float(item.ready)-t
	var active := remain <= .000001 and d > -2.6 and d < 77.
	g.coin.visible = active
	g.halo.visible = active
	g.pad.visible = d > -7. and d < 81.
	if not g.pad.visible:
		return
	var phase: float = t+item.x*.086+item.d*.12
	g.pad.set_instance_shader_parameter("phase", phase)
	g.pad.set_instance_shader_parameter("pulse",clampf((RETURN-remain)/RETURN,0.,1.))
	g.pad.set_instance_shader_parameter("charge",smoothstep(-RETURN,0.,-remain))
	if not active:
		return
	var appear := .68+.32*smoothstep(0.,.095,-remain)
	var size := (appear+.154*sin(PI*appear)) * smoothstep(-.75,1.15,d)*(1.-smoothstep(52.,77.,d))
	var s := Vector3.ONE*maxf(.001,size)
	var p := g.position+g.frame.y*(1.13+.094*sin(phase*3.66)+.22*sin(appear*PI))
	# Low-amplitude rotation keeps a broad, legible face on every approach.
	var turn := Basis.from_euler(Vector3(-.095,.28*sin(phase*2.66)+.74*(1.-appear),.07*sin(phase*2.1)))
	var facing := g.frame.slerp(camera.global_basis,.43)
	g.coin.transform = Transform3D((facing*turn).scaled(s),p)
	g.halo.transform = Transform3D(camera.global_basis.scaled(s),p)
	g.coin.set_instance_shader_parameter("phase",phase)
	g.halo.set_instance_shader_parameter("phase",phase)


func _catch(event: Dictionary, index: int, t: float, car: Node3D, camera: Camera3D) -> void:
	var age := t-float(event.born)
	if age < 0. or age >= .52 or not car.visible:
		return
	var id: int = event.kind
	var face := camera.global_basis
	var u := clampf(age/.30,0.,1.)
	var start: Vector3 = event.pos+Vector3.UP*1.14
	var target := car.position+car.basis*Vector3(0.,1.59,.05)
	if u < 1.:
		while catches.size() <= index:
			catches.append(_mesh(pin))
		var flash := catches[index]
		flash.visible = true
		# Flip on the way up and swap the enamel exactly at the thin edge.
		# The item is usable from contact, even during this flourish.
		var flip := smoothstep(0.,.48,u)
		flash.material_override = faces[Badges.MYSTERY if flip < .5 else id]
		var p := start.lerp(target,1.-pow(1.-u,2.6))+Vector3.UP*(.89*sin(PI*u))
		var turn := face*Basis(Vector3.BACK,.18*sin(PI*u))*Basis(Vector3.UP,PI*flip)
		var size := (.78+.14*sin(PI*u))*(1.-smoothstep(.61,1.,u))
		flash.transform = Transform3D(turn.scaled(Vector3.ONE*maxf(.001,size)),p)
		flash.set_instance_shader_parameter("phase",.965)
	var v := age/.52
	var ink := Badges.ink(id).srgb_to_linear()
	for k in (14 if not event.owner else 8):
		if used >= sparks.instance_count:
			return
		var angle := k*2.399+id*1.3
		var radius := (.69+.32*sin(k*32.1))*(1.-pow(1.-v,4.))
		var ray := Vector3(cos(angle)*radius,sin(angle)*radius+.39*sin(v*PI)-v*v,v*.78)
		var origin := start.lerp(target,minf(1.,v*4.7))
		var power := sin(PI*sqrt(v))*(.132+.049*cos(k*1.21))
		var span := Vector3(power,power*1.8,.01)
		var axes := face*Basis(Vector3.BACK,angle-PI*.5)
		sparks.set_instance_transform(used,Transform3D(axes*Basis.from_scale(span),origin+car.basis*ray))
		sparks.set_instance_color(used,ink if k%3 else Color("fff7cf"))
		used += 1


func pose(t: float, field: Array[Node3D], camera: Camera3D) -> void:
	var r: RefCounted = course.race
	var kit: RefCounted = r.get("items")
	visible = kit != null and kit.enabled
	if not visible:
		return
	if holder != kit or kit.gates.size() > gates.size():
		_mount(kit)
	for j in kit.gates.size():
		var item: Dictionary = kit.gates[j]
		var d: float = fposmod(item.d-r.meters[view_slot]+r.total*.5,r.total)-r.total*.5
		_display(gates[j], item, d, t, camera)
	used = 0
	for flash in catches:
		flash.visible = false
	for j in kit.catches.size():
		var event: Dictionary = kit.catches[j]
		_catch(event,j,t,field[event.owner],camera)
	sparks.visible_instance_count = used
