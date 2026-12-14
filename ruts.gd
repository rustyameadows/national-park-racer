extends MultiMeshInstance3D
## Tire rub is dark compressed dirt, heavier across the tread when sliding.
## Store connected segments at their birth points. No car-space decals.
const CAPACITY:=6400
var tape:=PackedFloat32Array()
var last:=PackedVector3Array()
var prev_width:=PackedVector3Array()
var cursor:=0
var live:=0
var dirty:=false
var mat:=ShaderMaterial.new()

func build(grain:ImageTexture)->void:
	mat.shader=Shader.new()
	mat.shader.code="""
shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,shadows_disabled,blend_mix;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform float sec;
varying vec4 ink;
varying vec3 ground;
void vertex(){
	ink=INSTANCE_CUSTOM;
	ground=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
	float age=sec-ink.x;
	if(age>9.5)discard;
	vec2 q=ground.xz+ground.y*vec2(.72,.27);
	float grit=texture(grain,q*.41).r;
	float wear=texture(grain,q*.072).r;
	float across=abs(UV.x-.5);
	float edges=1.-smoothstep(.245,.498,across+.18*(grit-.5));
	float groove=.64+.36*smoothstep(.025,.11,abs(across-.159));
	float fade=(1.-smoothstep(3.9,9.5,age));
	float tread=mix(groove,1.,ink.z);
	float ripples=.54+.46*smoothstep(.17,.75,grit+.55*wear);
	ALBEDO=mix(vec3(.076,.028,.016),vec3(.019,.011,.015),ink.w);
	ALPHA=ink.y*edges*tread*ripples*fade;
}
"""
	mat.render_priority=-4
	mat.set_shader_parameter("grain",grain)
	var pad:=PlaneMesh.new()
	pad.size=Vector2.ONE
	pad.material=mat
	multimesh=MultiMesh.new()
	multimesh.transform_format=MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data=true
	multimesh.mesh=pad
	multimesh.instance_count=CAPACITY
	multimesh.custom_aabb=AABB(Vector3(-560.,-100.,-550.),Vector3(1200.,510.,1100.))
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tape.resize(CAPACITY*16)
	last.resize(24)
	prev_width.resize(24)
	reset()

func reset()->void:
	cursor=0
	live=0
	last.fill(Vector3.INF)
	multimesh.visible_instance_count=0

func tick(r:RefCounted,field:Array[Node3D],night:bool)->void:
	for i in field.size():
		var car:=field[i]
		if not car.visible or r.air_height[i]>.005 or r.speed[i]<1. or car.position.distance_squared_to(field[0].position)>3200.:
			last[i*2]=Vector3.INF
			last[i*2+1]=Vector3.INF
			continue
		var rub:=clampf(.96*r.skid[i]+.55*r.loose[i]+.33*r.brake[i]+r.landing[i]*.92,.0,1.)
		for j in 2:
			var id:=i*2+j
			if not (car.support_mask & (1<<j)):
				last[id]=Vector3.INF
				continue
			var p:Vector3=car.contacts[j]+Vector3.UP*.009
			var from:=last[id]
			if not from.is_finite() or from.distance_squared_to(p)>2.4:
				last[id]=p
				continue
			var along:=p-from
			if along.length_squared()<.013:continue
			var strength:=.103+.49*rub
			var width:=.322+.168*rub
			var axis:=car.basis.y.cross(along).normalized()*width
			var mid:=(p+from)*.5
			var n:=cursor*16
			tape[n]=axis.x
			tape[n+1]=0.
			tape[n+2]=along.x*1.04
			tape[n+3]=mid.x
			tape[n+4]=axis.y
			tape[n+5]=1.
			tape[n+6]=along.y*1.04
			tape[n+7]=mid.y
			tape[n+8]=axis.z
			tape[n+9]=0.
			tape[n+10]=along.z*1.04
			tape[n+11]=mid.z
			tape[n+12]=r.time
			tape[n+13]=strength
			tape[n+14]=rub
			tape[n+15]=1. if night else .0
			cursor=(cursor+1)%CAPACITY
			live=mini(CAPACITY,live+1)
			last[id]=p
			dirty=true

func pose(t:float)->void:
	mat.set_shader_parameter("sec",t)
	if dirty:
		multimesh.buffer=tape
		multimesh.visible_instance_count=live
		dirty=false
