extends Node3D
## PARKBOUND drivers and roadsters. Model in meters. Car points down -Z.
## Parts with shared motion use a single indexed mesh with per-surface finishes.

const Cast := preload("trail_racers.gd")
const NAMES := Cast.NAMES
const Outfits := preload("trail_outfits.gd")
const GOLD := "f1bc68"
const PAINT := 0
const SOFT := 1
const ALLOY := 2
const CREAM := "fff1c9"
const STEEL := "c1ced2"
const DARK := "252531"

const RUBBER:=7
const BRAKE_GLASS:=8
const FINISHES:=12
const Camp:=preload("camp_karts.gd")
const Acting:=preload("racer_acting.gd")
var acting:Acting
var _camp:Camp
const GRIP:=Vector3(0,.217,-.542)
const DRIVER_SEAT:=Vector3(0,.611,.10)
const STEERING_AXIS:=Vector3(0,.5553,.8317)
# Nominal rear radius, front radius and half track are also used by the
# four road probes. Keep handling classes separate from visual changes.
const REAR_SCALE:=[.82,.82,.82,.76,.78,.72,.72,.76,.88,.80,.80,.80]
const FRONT_SCALE:=[.62,.66,.80,.65,.60,.62,.60,.60,.85,.77,.60,.64]
const TRACK_FRONT:=[.590,.60,.663,.579,.578,.547,.587,.591,.663,.563,.568,.585]
const TRACK_REAR:=[.70,.694,.728,.661,.669,.637,.658,.672,.728,.648,.675,.66]

static var _finish:Shader
var contacts:=PackedVector3Array()
var support_mask:=0
var _rest:=PackedVector3Array()
var _rollers:Array[Node3D]=[]
var _tire_meshes:Array[MeshInstance3D]=[]
var _spin_angles:=PackedFloat32Array([0.,0.,0.,0.])
var _links:Array[Node3D]=[]
var _arms:Array[Node3D]=[]
var _tiller:Node3D
var _lean:=Vector3.ZERO
var _lean_v:=Vector3.ZERO
var _neck:=Vector3.ZERO
var _neck_v:=Vector3.ZERO
var _last_time:=-1.

var _cut := false
var _rival := 0
var _hero := false
var _artist:=WebFace.new()
var _travel: Outfits
var _red := "ed4024"
var _fur := "38292b"
var _coat := "1c6569"
var _silk := "ffb92f"
var _n := 40
var _mats := []
var _geo := []
var _body: Node3D
var _driver: Node3D
var _head: Node3D
var _wheels: Array[Node3D] = []
var _ribbons: Array[ShaderMaterial] = []
var _ears: Array[Node3D] = []
var _eyes: Array[Node3D] = []
var _distant := false
var _glove := "553224"


# Batches transfer geometry by motion group. The export bakes the actual
# distant-tier rig into its bind pose with palette and finish per vertex.
class WebFace:
	var material:ShaderMaterial
	func emote(lift:float,look:float,open:float,smile:float,blink:float,ears:float)->void:
		material.set_shader_parameter("blink",clampf(blink+maxf(0.,-lift*.35),0.,1.))

var _proxy:MeshInstance3D
var _visual:Node3D
var _lite:=true
var _mat:ShaderMaterial

func _mesh(file:StreamPeerBuffer)->ArrayMesh:
	var n:=file.get_32()
	var l:=file.get_32()
	var a:=[]
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX]=file.get_data(n*12)[1].to_vector3_array()
	a[Mesh.ARRAY_NORMAL]=file.get_data(n*12)[1].to_vector3_array()
	a[Mesh.ARRAY_COLOR]=file.get_data(n*16)[1].to_color_array()
	a[Mesh.ARRAY_INDEX]=file.get_data(l*4)[1].to_int32_array()
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	mesh.surface_set_material(0,_mat)
	return mesh

func _piece(parent:Node3D,mesh:ArrayMesh)->MeshInstance3D:
	var m:=MeshInstance3D.new()
	m.mesh=mesh
	if _lite or not _hero:m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(m)
	return m


var _contact:ShaderMaterial
func _contact_plane()->void:
	# Race courses already darken the road under the kart. In the free
	# roam terrain there is no permanent road, so follow the four hubs.
	var mesh:=PlaneMesh.new()
	mesh.size=Vector2(2.4,2.9)
	mesh.subdivide_width=4
	mesh.subdivide_depth=5
	var sheet:=MeshInstance3D.new()
	sheet.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sheet.mesh=mesh
	var code:=Shader.new()
	code.code="""
shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled;
varying vec2 plane_pos;
uniform vec4 lifts;
uniform vec2 track;
void vertex(){
	plane_pos=VERTEX.xz;
	float u=clamp(.5+VERTEX.x*.74,0.,1.);
	float v=clamp(.5+VERTEX.z*.655,0.,1.);
	VERTEX.y=.032+mix(mix(lifts.z,lifts.w,u),mix(lifts.x,lifts.y,u),v);
}
void fragment(){
	vec2 p=vec2(abs(plane_pos.x),plane_pos.y);
	float pan=length(max(abs(p)-vec2(.29,.47),vec2(0.)));
	float f=length((p-vec2(track.y,-.78))*vec2(1.07,.91));
	float r=length((p-vec2(track.x,.748))*vec2(1.05,.84));
	ALBEDO=vec3(.06,.031,.025);
	ALPHA=max(.54*(1.-smoothstep(.01,.70,pan)),.72*(1.-smoothstep(.055,.38,min(f,r))));
}
"""
	_contact=ShaderMaterial.new()
	_contact.shader=code
	_contact.set_shader_parameter("track",Vector2(TRACK_REAR[_rival],TRACK_FRONT[_rival]))
	sheet.material_override=_contact
	add_child(sheet)

func build(crafted:bool=true,rival:int=0)->void:
	_cut=crafted
	_rival=rival
	acting=Acting.new(rival)
	var course:Node=get_parent().get_parent() if get_parent() else null
	var cars:Variant=course.get("field") if course else null
	_hero=not cars is Array or cars.is_empty()
	_lite=get_tree().get_meta("lite",true)
	var raw:=FileAccess.get_file_as_bytes("res://cars/%d.dat"%rival)
	var file:=StreamPeerBuffer.new()
	file.data_array=raw.slice(4).decompress(raw.decode_u32(0),FileAccess.COMPRESSION_DEFLATE)
	if _finish==null:
		_finish=Shader.new()
		_finish.code="""
shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;
#include "res://lighting/basin.gdshaderinc"
uniform float blink=0.;
uniform float eye_y=0.;
uniform float brake=0.;
uniform float clock=0.;
uniform float turn=0.;
uniform float stream=0.;
uniform float lift=0.;
uniform float racer_wet=0.;
uniform float dust=0.;
varying vec3 world;
varying vec3 local;
void vertex(){
	int finish=int(COLOR.a*15.+.5);
	if(finish==4){
		float s=VERTEX.z;
		float v=clock-8.9*s;
		float t=.17+.83*stream;
		vec3 q=vec3(.202,.410,.114);
		q.x+=s*(.56+.174*stream-.118*turn+.046*sin(v+.94)*t);
		q.y+=s*(.163-.355*(1.-stream)+.095*lift+.082*cos(v-.27)*t);
		q.z+=s*(.49+.165*stream+.038*t*sin(v+.87));
		VERTEX=vec3(VERTEX.x*.7,VERTEX.y,-VERTEX.x*.7)+q;
	} else if(finish==9) {
		VERTEX.y=mix(VERTEX.y,eye_y,.92*blink);
	}
	local=VERTEX;
	world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment(){
	int finish=int(COLOR.a*15.+.5);
	vec3 c=COLOR.rgb;
	float rough=.75;
	float shiny=.18;
	if(finish==0 || finish==2 || finish==9 || finish==8 || finish==6){
		rough=finish==9?.16:.32;
		shiny=finish==2?.46:.34;
	} else if(finish==7){
		c=mix(c,vec3(.50,.38,.23),dust*.26);
	} else if(finish==5 || finish==3 || finish==1 || finish>=10){
		c*=1.+.024*sin(dot(local,vec3(119.,203.,134.))+3.*sin(39.*local.z+local.x*24.));
	}
	if(!OUTPUT_IS_SRGB)c=pow(c,vec3(2.2));
	vec4 irradiance=basin_sample(world.xz);
	vec3 n=mat3(INV_VIEW_MATRIX)*NORMAL;
	c*=.77+.23*irradiance.a;
	float rim=1.-clamp(dot(NORMAL,VIEW),.0,1.);
	EMISSION=c*(.94*basin_fill(irradiance,n)+vec3(.074+.19*rim*rim));
	if(finish==8) EMISSION+=c*(.23+brake*.81);
	ALBEDO=c;
	ROUGHNESS=rough-racer_wet*.12;
	SPECULAR=shiny;
}
"""
	_mat=ShaderMaterial.new()
	_mat.shader=_finish
	_mats.append(_mat)
	_artist.material=_mat
	_mat.set_shader_parameter("eye_y",(Cast.EYE_Y[rival]-Cast.HEAD_Y[rival])/Cast.HEAD_SCALE[rival])
	_visual=_part(self,"Rig",Vector3.ZERO)
	_body=_part(_visual,"Roadster",Vector3.ZERO)
	_driver=_part(_body,"Driver",DRIVER_SEAT)
	_head=_part(_driver,"Cap",Vector3(0,Cast.HEAD_Y[rival]-DRIVER_SEAT.y,-.095))
	_head.scale=Vector3.ONE*Cast.HEAD_SCALE[rival]
	_piece(_body,_mesh(file))
	_piece(_driver,_mesh(file)).extra_cull_margin=1.2
	_piece(_head,_mesh(file))
	var wheels:=[_mesh(file),_mesh(file)]
	for rear in [true,false]:
		for sign_x in [-1,1]:
			var radius:float=.334*REAR_SCALE[rival] if rear else .297*FRONT_SCALE[rival]
			var center:=Vector3((TRACK_REAR[rival] if rear else TRACK_FRONT[rival])*sign_x,radius,.748 if rear else -.78)
			var wheel:=_part(_visual,"Hub",center)
			var tire:=_part(wheel,"Tire",Vector3.ZERO)
			_piece(tire,wheels[0 if sign_x<0 else 1])
			var width:float=.805 if rear else .616
			if rival in [Cast.MAPLE,Cast.JUNE]:width=.993 if rear else .623
			tire.scale=Vector3(width,radius/.334,radius/.334)
			if rival in [Cast.PIP,Cast.VEGA,Cast.DASH,Cast.FERN,Cast.KIP,Cast.SCOUT,Cast.RIO]:tire.scale.x*=.732
			_wheels.append(wheel)
			_rollers.append(tire)
			_rest.append(center)
	if not _hero:
		_proxy=_piece(self,_mesh(file))
		_proxy.visible=false
	if course and course.get("trail"):
		_contact_plane()
	pose(0,0,0)

func fade(amount:float)->void:
	visible=amount<.8
func pose(t:float,meters:float,steer:float)->void:
	var bob:=.007*sin(meters*1.77)+.004*sin(meters*3.98)
	ride(t,meters,steer,-bob,.051*steer,0.,0.,0.,0.,22.*smoothstep(2.85,4.45,t),.22,PackedFloat32Array(),PackedFloat32Array())


func ride(t:float,odometer:float,steer:float,compression:float,roll:float,pitch:float,air:float,hit:float,brake:float,speed:float,dust:float,offsets:PackedFloat32Array,spins:PackedFloat32Array)->void:
	if _contact and offsets.size()==4:
		_contact.set_shader_parameter("lifts",Vector4(offsets[0],offsets[1],offsets[2],offsets[3]))
	if _proxy:
		var lens:=get_viewport().get_camera_3d()
		var radius:=13. if _lite else 22.
		var distant:=lens!=null and global_position.distance_squared_to(lens.global_position)>radius*radius
		if distant!=_proxy.visible:
			_visual.visible=not distant
			_proxy.visible=distant
		if distant:return
	# Only the sprung mass rolls and pitches. The four wheel centers come
	# straight from contact sampling, including the free stroke in the air.
	var pivot:=Vector3(0,.321,0)
	_body.basis=Basis(Vector3.BACK,roll)*Basis(Vector3.RIGHT,pitch)
	_body.position=pivot-_body.basis*pivot-Vector3.UP*compression
	var pace:=smoothstep(1.,32.,absf(speed))
	var load:=clampf(compression/.085,-.83,1.)
	var cycle:=t+_rival*1.37
	var dt:=t-_last_time
	_last_time=t
	var reset:=dt<0. or dt>.14 or t<=.001
	var breath:=sin(cycle*3.8)
	# At the grid, the adjacent seats exchange short shoulder checks.
	# Turn the shoulders with the heads, then settle before the flag.
	var check:=0.
	if t<2.65 and not _hero:
		var glance_time:=t+.31*float(_rival%4)-.32
		var side:float=-1. if _rival in [1,3,6,8,10] else 1.
		check=side*smoothstep(-.30,.21,glance_time)*(1.-smoothstep(.91,1.74,glance_time))
	var target:=Vector3(-.045-.098*pace-.104*brake-.093*load+.103*air-.47*pitch+.018*breath,
			-.13*steer+.105*hit+.17*check,
			-(.05+.112*pace)*steer-.73*roll+.235*hit+.012*sin(cycle*2.93))
	# Damped shoulder and head response. Integrate smaller substeps when
	# replaying at lower sample rates, and reset on discontinuous seeks.
	if reset:
		_lean=target
		_lean_v=Vector3.ZERO
	var glance:=1.-smoothstep(.35,1.16,t) if _hero else 0.
	var look:=-.49*steer-.18*roll-.31*hit+.062*sin(cycle*3.2)+1.356*check
	var nod:=Vector3(.071*pace-.094*brake-.07*load-.30*pitch+.088*air+.043*cos(cycle*3.9)+glance*.089,
			look-.71*glance,-.096*steer-.41*roll+.195*hit+.049*sin(cycle*3.1)-.073*glance)
	if reset:
		_neck=nod
		_neck_v=Vector3.ZERO
	elif dt>0.:
		var steps:=ceili(dt*60.)
		var h:=dt/steps
		for i in steps:
			_lean_v+=((target-_lean)*350.-_lean_v*24.)*h
			_lean+=_lean_v*h
			_neck_v+=((nod-_neck)*218.-_neck_v*18.-_lean_v*2.7)*h
			_neck+=_neck_v*h
	_driver.position=DRIVER_SEAT+Vector3(.027*hit,.006*breath-.030*load+.034*air,.018*pace-.026*brake)
	_driver.rotation=_lean
	_head.position=Vector3(0,Cast.HEAD_Y[_rival]-DRIVER_SEAT.y+.006*sin(odometer*1.52)*pace-.021*load+.015*air,-.095-.021*brake)
	_head.rotation=_neck
	acting.pose(t)
	_driver.rotation+=acting.spine
	_driver.position+=acting.shift
	_head.rotation+=acting.neck
	var f:=acting.face
	var e:=acting.extras
	_artist.emote(f.x,f.y,f.z,f.w,e.x,e.y)
	for k in 4:
		var center:=_rest[k]
		if offsets.size()==4:center.y+=offsets[k]
		var side:=signf(center.x)
		var yaw:=-steer*(.328+.026*side*steer) if k>=2 else 0.
		_wheels[k].position=center
		_wheels[k].rotation.y=yaw
		var radius:=_rest[k].y
		var angle:=spins[k] if spins.size()==4 else -odometer/radius
		_rollers[k].rotation.x=angle
	_mat.set_shader_parameter("dust",dust)
	_mat.set_shader_parameter("brake",brake)
	if _rival==Cast.VEGA:
		_mat.set_shader_parameter("clock",cycle*3.65+odometer*.316)
		_mat.set_shader_parameter("stream",.46+.54*smoothstep(.3,19.,absf(speed)))
		_mat.set_shader_parameter("turn",steer*.85+hit*.4)
		_mat.set_shader_parameter("lift",air+.5*brake+.47*load)


func suspension(crouch:float, landing:float, air:float) -> void:
	_body.position.y-=.052*crouch+.097*landing-.025*air
	_body.rotation.x=.035*crouch-.103*landing
	_driver.rotation.x-=.17*crouch+.22*landing-.143*air
	_head.rotation.x-=.12*landing
	_head.rotation.y+=.3*air


func _part(parent: Node, label: String, pos: Vector3) -> Node3D:
	var node := Node3D.new()
	node.name = label
	node.position = pos
	parent.add_child(node)
	return node
