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
var marks:=Image.create(256,256,false,Image.FORMAT_RGF)
var wakes:ImageTexture
# Store a short history at the same 60 Hz as tire contact. Each GPU drop
# samples the wheel that emitted it at birth, independent of render cadence.
const HISTORY:=24
var left:=PackedVector4Array()
var right:=PackedVector4Array()
var axle:=PackedVector4Array()
var latest:=0
var spray_until:=-1.
var blizzard:=false
var wet:=false
var stamped:=false

func connect_surface(surface:ShaderMaterial)->void:
	wakes=ImageTexture.create_from_image(marks)
	surface.set_shader_parameter("wakes",wakes)

func set_wet(active:bool,powder:bool)->void:
	if wet==active and powder==blizzard:return
	blizzard=powder
	_clear_spray()
	wet=active
	marks.fill(Color(0.,0.,0.))
	stamped=true
	mat.set_shader_parameter("soaked",float(wet))

# Rasterize the actual strip between grounded wheel samples. The toroidal
# address keeps the upload size fixed. Tags prevent a stamp in the next
# tile from breaking the reflection under this camera. No readback.
func _displace(p:Vector3,along:Vector3,width:float,birth:float)->void:
	var tail:=Vector2(p.x,p.z)*8.
	var delta:=Vector2(along.x,along.z)*8.
	var head:=tail-delta
	var inner:=width*4.
	var outer:=inner+.94
	var inv:=1./delta.length_squared() if delta.length_squared()>.0001 else .0
	var lo:=head.min(tail)
	var hi:=head.max(tail)
	for z in range(floori(lo.y-outer),ceili(hi.y+outer)):
		for x in range(floori(lo.x-outer),ceili(hi.x+outer)):
			var local:=Vector2(x+.5,z+.5)-head
			var r:=(local-delta*clampf(local.dot(delta)*inv,.0,1.)).length()
			if r>=outer:continue
			var key:=(x>>8)+256*(z>>8)
			var strength:=.95*(1.-smoothstep(inner*.48,outer,r))
			var old:=marks.get_pixel(x&255,z&255)
			if birth-old.r<.12 and floori(old.g)==key:
				strength=maxf(strength,old.g-key)
			marks.set_pixel(x&255,z&255,Color(birth,key+strength,.0))
	stamped=true

func _clear_spray()->void:
	spray_until=-1.
	latest=0
	left.fill(Vector4.ZERO)
	right.fill(Vector4.ZERO)
	axle.fill(Vector4.ZERO)

func _record_spray(r:RefCounted,field:Array[Node3D])->void:
	latest=(latest+1)%HISTORY
	for i in field.size():
		var id:=latest*12+i
		var car:=field[i]
		var speed:float=r.speed[i]
		if (r.partner and is_finite(r.finish_at[i])) or (not wet and not blizzard and r.wash[i]<.015) or not car.visible or speed<.65 or r.air_height[i]>.005 or car.contacts.size()<2:
			axle[id]=Vector4.ZERO
			continue
		var a:Vector3=car.contacts[0]
		var b:Vector3=car.contacts[1]
		var slip:=clampf((r.lateral[i]*cos(r.slip[i])-speed*sin(r.slip[i]))*.09,-.75,.75)
		var scuff:=clampf(.54*absf(slip)+.47*r.skid[i]+.29*r.brake[i]+r.landing[i],0.,1.)
		var v:=car.basis.z
		scuff+=r.bank_depth[i]*.75+r.water[i]*.64
		left[id]=Vector4(a.x,a.y,a.z,(1.+scuff-.28*slip)*float(car.support_mask&1))
		right[id]=Vector4(b.x,b.y,b.z,(1.+scuff+.28*slip)*float((car.support_mask>>1)&1))
		axle[id]=Vector4(v.x,v.y,v.z,speed)

func build(grain:ImageTexture)->void:
	for a in [left,right,axle]:a.resize(HISTORY*12)
	mat.shader=Shader.new()
	mat.shader.code="""
shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never,shadows_disabled,blend_mix;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform float sec;
uniform float soaked;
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
	float fade=mix(1.-smoothstep(3.9,9.5,age),.47*(1.-smoothstep(.31,2.43,age)),soaked);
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
	_clear_spray()
	if wakes!=null:
		marks.fill(Color(0.,0.,0.))
		stamped=true
	cursor=0
	live=0
	last.fill(Vector3.INF)
	multimesh.visible_instance_count=0

func _nearby(r:RefCounted,field:Array[Node3D],p:Vector3,radius_sq:float)->bool:
	if p.distance_squared_to(field[0].position)<radius_sq:return true
	return r.partner!=null and p.distance_squared_to(field[r.partner.slot].position)<radius_sq

func tick(r:RefCounted,field:Array[Node3D],night:bool)->void:
	if not (wet or blizzard):
		for v in r.wash:
			if v>.015:
				spray_until=r.time+.44
				break
	if wet or blizzard or spray_until>r.time:_record_spray(r,field)
	for i in field.size():
		var car:=field[i]
		if not car.visible or (r.partner and is_finite(r.finish_at[i])) or r.air_height[i]>.005 or r.speed[i]<1. or not _nearby(r,field,car.position,3200.):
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
			if (wet or r.wash[i]>.0) and _nearby(r,field,p,625.):
				_displace(p,along,width,r.time)
			if r.water[i]>.14:
				last[id]=p
				continue
			var axis:=car.basis.y.cross(along).normalized()*width
			var mid:=(p+from)*.5
			stripe(mid,axis,along,r.time,strength,rub,night)
			last[id]=p

func stripe(mid:Vector3,axis:Vector3,along:Vector3,birth:float,strength:float,rub:float,night:bool)->void:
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
	tape[n+12]=birth
	tape[n+13]=strength
	tape[n+14]=rub
	tape[n+15]=1. if night else .0
	cursor=(cursor+1)%CAPACITY
	live=mini(CAPACITY,live+1)
	dirty=true

func pose(t:float)->void:
	if stamped and wakes!=null:
		wakes.update(marks)
		stamped=false
	mat.set_shader_parameter("sec",t)
	if dirty:
		multimesh.buffer=tape
		multimesh.visible_instance_count=live
		dirty=false
