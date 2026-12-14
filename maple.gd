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
const FINISHES:=10
const GRIP:=Vector3(0,.246,-.511)
const DRIVER_SEAT:=Vector3(0,.611,.10)
const STEERING_AXIS:=Vector3(0,.5553,.8317)
const TIRE_FRONT:=.297/.334

static var _finish:Shader
static var _headlight:Shader
var _lens:ShaderMaterial
static var _nap:ImageTexture
static var _loom:ImageTexture

# Shared linear detail maps. A carries independent data, never opacity.
static func _detail_map(name:String)->ImageTexture:
	var path:="res://materials/"+name+".dat"
	var bytes:=FileAccess.get_file_as_bytes(path).decompress(4194304,FileAccess.COMPRESSION_DEFLATE)
	if bytes.size()!=4194304:
		push_error("Invalid 1024-square material map "+path)
		return null
	var image:=Image.create_from_data(1024,1024,false,Image.FORMAT_RGBA8,bytes)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)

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
var _artist: Cast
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

func build(crafted: bool = true, rival: int = 0) -> void:
	_cut = crafted
	_rival = rival
	# Any racer can occupy the front seat. Standalone previews also receive
	# the detailed treatment regardless of which driver was selected.
	var course:Node=get_parent().get_parent() if get_parent() else null
	var cars:Variant=course.get("field") if course else null
	_hero = not cars is Array or cars.is_empty()
	_distant = not _hero
	_n = 16 if _distant else 26
	_artist = Cast.new(self,rival)
	var palette:Array=Cast.TINTS[rival]
	_red = palette[0]
	_fur = palette[1]
	_coat = palette[2]
	_silk = palette[3]
	_glove = palette[6]
	_travel = Outfits.new(self,rival)
	if _finish == null:
		_nap=_detail_map("nap")
		_loom=_detail_map("loom")
		_finish = Shader.new()
		_finish.code = """
shader_type spatial;
#include "res://lighting/basin.gdshaderinc"
uniform float racer_wet = 0.;
varying vec3 racer_world;
uniform int surface;
uniform bool carved;
uniform float clock;
uniform float turn;
uniform float hide;
uniform float shorter;
uniform float scarf_rise = 0.;
uniform float stream;
uniform float lift;
uniform float brake;
uniform sampler2D nap : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D loom : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float dust;
instance uniform float lug_span=0.;
varying vec3 pos;
varying vec3 nrm;
varying vec3 paint;
varying float bottom;
float noise3(vec3 p) {
	vec3 cell = floor(p);
	vec3 f = smoothstep(vec3(0.0),vec3(1.0),fract(p));
	vec4 h = dot(cell, vec3(1.0,57.0,113.0)) + vec4(0.,1.,57.,58.);
	vec4 res = mix(fract(sin(h)*43758.545),fract(sin(h+113.)*43758.545),f.z);
	vec2 xy = mix(res.xy,res.zw,f.y);
	return mix(xy.x,xy.y,f.x);
}

// Exact box integral of periodic raised blocks. Phase is expressed in
// lug pitches so this also works when several blocks cross the shutter.
float coverage(float phase,float width){
	return floor(phase)*width+min(fract(phase),width);
}
float filter_lug(float phase,float width,float span){
	return (coverage(phase+span*.5,width)-coverage(phase-span*.5,width))/span;
}
vec3 tail_curve(float s){
	float wave=clock-8.9*s+shorter*1.85;
	float wind=.17+.83*stream;
	float curl=sin(wave+.94)+.24*sin(wave*1.83-.76);
	float billow=cos(wave-.27)+.23*sin(wave*2.1+.53);
	vec3 q=vec3(-.163,.410,.184);
	q.x+=s*(-.44-.215*stream-.118*turn+shorter*.092+.046*curl*wind);
	q.y+=s*(.163-.355*(1.-stream)-shorter*(.123+.058*stream)+.095*lift);
	q.y+=s*.082*billow*wind+.024*wind*sin(4.5*s);
	// The two buggies carry a crossbar behind the seat. Lift both tails
	// over it while the knot stays fixed. At speed, airflow adds its own lift.
	q.y+=scarf_rise*s*(2.-s)*(1.-.38*stream);
	q.z+=s*(.546+.199*stream-shorter*.12+.038*wind*sin(wave+.87));
	return q;
}

void vertex(){
	pos=VERTEX;
	nrm=NORMAL;
	paint=COLOR.rgb;
	bottom=0.;
	if(surface==4){
		// Parallel transport of the cross section along the rippling cloth.
		float s=VERTEX.z;
		float twist=sin(clock-s*6.8+shorter*1.68)*(.15+.47*stream)*s;
		vec3 forward=normalize(tail_curve(s+.008)-tail_curve(s-.008));
		vec3 across=normalize(cross(vec3(0,1,0),forward));
		vec3 upright=cross(forward,across);
		vec3 twisted=across*cos(twist)+upright*sin(twist);
		mat3 frame=mat3(twisted,cross(forward,twisted),forward);
		VERTEX=tail_curve(s)+frame*vec3(pos.xy,0.);
		NORMAL=normalize(frame*NORMAL);
	} else if(surface==7){
		// A moving contact crown has much less apparent depth between
		// blocks. Preserve groove spacing, tire width and loaded radius.
		float radius=length(pos.yz);
		float x=abs(pos.x);
		float ramp=smoothstep(.08,.72,lug_span);
		float lift_root=.946*ramp*smoothstep(.284,.302,radius)*(1.-smoothstep(.158,.172,x));
		float side=clamp(x/.160,0.,1.1);
		float target=.334-.023*pow(side,4.75);
		vec3 rounded=normalize(vec3(.683*sign(pos.x)*pow(side,3.75),pos.yz/radius));
		NORMAL=normalize(mix(NORMAL,rounded,lift_root));
		VERTEX.yz*=mix(1.,target/radius,lift_root);
		// Local up in the spinning rim plane keeps dirt and sidewall
		// deflection at the road contact, independent of angular travel.
		vec3 up=normalize(vec3(0.,MODEL_MATRIX[1].y,MODEL_MATRIX[2].y));
		float y=-dot(up,VERTEX);
		bottom=smoothstep(.015,.329,y);
		float squash=smoothstep(.269,.33,y)*(1.-lift);
		VERTEX.x*=1.+squash*.044;
		VERTEX-=up*clamp(.334-y,0.,.005)*squash;
	}
	racer_world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

// Relief follows the carving, including the deformed wool. Recover a local
// height gradient in the view plane without UV seams on curved pieces.
vec3 emboss(vec3 normal,vec3 p,float height){
	vec3 a=dFdx(p);
	vec3 b=dFdy(p);
	vec3 u=cross(b,normal);
	vec3 v=cross(normal,a);
	float det=dot(a,u);
	vec3 slope=(dFdx(height)*u+dFdy(height)*v)*sign(det)/max(1e-8,abs(det));
	return normalize(normal-slope*inversesqrt(1.+12.*dot(slope,slope)));
}

// Object coordinates keep the nap attached to the moving model. Axial
// blends avoid polar stretching. Scarf coordinates are in the bind pose.
vec4 weave(sampler2D field,vec3 p,vec3 normal){
	vec3 w=normal*normal;
	w*=w;
	w/=max(.0001,w.x+w.y+w.z);
	return texture(field,p.zy)*w.x+texture(field,p.xz)*w.y+texture(field,p.xy)*w.z;
}

void fragment(){
	if(hide>0.0 && fract(52.982*fract(dot(FRAGCOORD.xy,vec2(.06711056,.00583715))))<hide)discard;
	vec3 c=paint;
	float rough=.42;
	float metal=0.;
	float glint=.36;
	float fres=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),3.);
	float footprint=length(fwidth(pos));
	float detail=1.-smoothstep(.003,.018,footprint);
	float broad=noise3(pos*8.);
	float mid=mix(.5,noise3(pos*31.),detail);
	float height=0.;
	float tooth=1.-smoothstep(.003,.012,footprint);
	float damp=racer_wet*(.78+.22*broad);
	if(surface==7){
		// Integrate the actual angular travel, accounting for the
		// different widths and swept pitch of all three banks.
		float x=abs(pos.x);
		float radius=length(pos.yz);
		float crest=smoothstep(.301,.332,radius);
		float moving=smoothstep(.08,.72,lug_span)*smoothstep(.284,.302,radius);
		float blur=moving*(1.-smoothstep(.155,.172,x));
		float axle=clamp((pos.x+.0415)/.083,0.,1.);
		float skew=x<.044?-.36-.078*cos(6.283185*axle):.37*x/.16-.115;
		float width=x<.044?.76:.824;
		float p=atan(-pos.y,pos.z)*2.54647909-skew;
		float sweep=max(.015,lug_span);
		// The center of the exposure carries a little extra weight so the
		// chevrons remain legible even at multiples of the rotation rate.
		float lug=mix(filter_lug(p,width,sweep),filter_lug(p,width,clamp(.15*sweep,.016,.34)),.33);
		// Longitudinal cuts stay readable even at racing speed. Polished
		// shoulders darken first in the rain, with ochre left in the grooves.
		float seam=1.-smoothstep(.002,.011,abs(x-.044));
		float lip=1.-smoothstep(.001,.007,abs(x-.133));
		float shoulder=smoothstep(.108,.16,x);
		float relief=.67+.43*lug-.22*seam-.12*lip-.073*shoulder;
		c=mix(c,vec3(.31,.294,.285)*relief,blur);
		c*=1.+(.06*(broad-.5)+.038*(mid-.5))*(1.-.8*blur);
		float exposed=mix(max(crest,.58*smoothstep(.135,.176,x)),.86-.33*seam,blur);
		float sand=(.069+.31*dust)*(.38+.62*bottom)*(.43+.57*exposed);
		float film=sand*(1.+.28*(broad-.5)*(1.-blur))*(1.-.68*damp);
		c=mix(c,vec3(.78,.58,.41),film);
		c*=1.-.263*damp;
		c+=vec3(.088,.085,.082)*fres;
		rough=.696-.138*mix(crest,.86,blur)+.069*dust-damp*(.083+.19*exposed);
		glint=.31+.075*damp;
		height=blur*detail*(-.002*seam-.0015*lip+.0009*lug);
	} else if(surface==8){
		// Red glass around a filament. A darker edge stays visible
		// around the hot center even under hard braking.
		float core=smoothstep(.71,.94,paint.r);
		float fluting=sin(312.*pos.y)*sin(206.*pos.x)*tooth;
		c=mix(c,vec3(1.,.25,.086),brake*.41);
		EMISSION=vec3(1.,.027+.048*core,.008)*(.093+brake*2.38)*(.52+core*1.16+.18*fluting);
		if(pos.z<-.82){
			c=paint;
			EMISSION=vec3(1.,.737,.314)*.89;
		}
		height=.00024*fluting;
		rough=.173;
		glint=.55;
		CLEARCOAT=.55;
		CLEARCOAT_ROUGHNESS=.21;
	} else {
		float ao=smoothstep(-1.,.8,nrm.y);
		c*=mix(vec3(.72,.64,.59),vec3(1.09,1.07,1.03),ao);
		float grain=length(pos*vec3(8.,65.,20.)+vec3(.7,17.,.2))+broad*4.9+mid*.68;
		float grain_detail=(sin(grain)+.18*sin(grain*2.9))*detail;
		if(surface==0){
			float tail=smoothstep(.57,.91,pos.z);
			float edge=.45*abs(nrm.x)+.32*(1.-nrm.y)+.29*tail;
			float mask=.58*mid+.42*noise3(pos*13.)+.091*edge;
			float chip=smoothstep(.721,.829,mask)*detail;
			float brush=sin(112.*(pos.z+.39*pos.y)+4.7*broad+2.41*mid);
			c*=1.+.046*brush*detail;
			float score=noise3(pos*vec3(16.,61.,18.));
			float scuff=smoothstep(.714,.815,.43*score+.57*mask)*detail;
			float rim=(1.-smoothstep(.012,.067,abs(pos.y-.29)))*tail;
			float edgecuts=noise3(pos*vec3(72.,142.,59.));
			// Chipped lacquer shows a thin line of primer, then darker
			// stained maple. Concentrate it at creases and low corners.
			float abrasion=.39*edgecuts+.23*mid+.23*score+.15*edge+.081*rim;
			float chips=smoothstep(.681,.776,abrasion);
			float wear=clamp(chip*.47+scuff*.47+rim*.15*mid+chips*detail,0.,1.);
			// On cream paint only the deepest cuts expose the darker wood.
			wear*=mix(.875,.48,smoothstep(.56,.9,paint.b));
			vec3 wood=mix(vec3(.99,.816,.559),vec3(.44,.224,.103),
				smoothstep(.681,.769,max(abrasion,mask-.02)));
			c=mix(c,wood,wear);
			float fines=tail*(1.-smoothstep(.247,.439,pos.y))*(.048+.54*dust);
			c=mix(c,vec3(.783,.596,.403)*(1.-.39*damp),fines*(.22+.78*edgecuts));
			c*=.999+.035*grain_detail+.058*(mid-.5);
			float beads=damp*tooth*smoothstep(.69,.86,edgecuts);
			height=.00029*grain_detail+.00032*mid-.00132*wear+.0018*beads;
			rough=.307+wear*.33+(mid-.5)*.084-.087*damp;
			glint=.477;
			CLEARCOAT=(.55+.4*damp)*(1.-wear*.89);
			CLEARCOAT_ROUGHNESS=.238-.106*damp;
		} else if(surface==1){
			c*=.992+.068*grain_detail+.076*(mid-.5);
			rough=.69;
			if(paint.r<.065){
				// Recessed soot-black bore inside the exhaust.
				c=vec3(.021,.015,.017);
				rough=1.;
				glint=.0;
				fres=.0;
			}
		} else if(surface==2){
			float polished=smoothstep(.56,.92,max(paint.g,paint.b));
			float brushed=sin(420.*(pos.y+.36*pos.z)+mid*2.6)*tooth;
			c*=.999+.117*(broad-.5)+.033*brushed;
			height=.000084*brushed;
			rough=.31+.067*mid-.115*polished+.036*brushed-.048*damp;
			metal=.53+.156*polished;
			glint=.45+.082*polished;
			c+=fres*polished*.115;
		} else if(surface==3||surface==4){
			vec2 f=surface==3?vec2(pos.x+pos.z,pos.y)*189.:vec2(pos.y,pos.z*.72)*176.;
			float knit=cos(f.y+.8*sin(f.x*2.))*sin(f.x*2.);
			float twill=sin((pos.y+pos.x*.433)*386.+sin(pos.z*173.)*2.3);
			c*=1.023+(.11*knit+.041*twill)*(1.-smoothstep(.002,.008,footprint))+.144*(mid-.5);
			if(surface==4){
				float band=1.-smoothstep(.009,.015,abs(abs(pos.z-.827)-.026));
				c=mix(c,vec3(1.,.934,.731),band*.53);
				// Reversed rows of loops read as V-shaped stitches. Taper
				// the relief before a loop spans less than two pixels.
				float course=cos(pos.y*271.);
				float stitch=sin(pos.z*192.+2.*course);
				float yarn=(.55*stitch+.45*course)*detail;
				c*=.991+.201*yarn;
				height=.0025*yarn;
			} else {
				height=.00045*knit*tooth;
			}
			c*=1.-.119*damp;
			rough=.82-.113*damp;
		} else if(surface==5){
			// Short channels and warm raised edges on the painted carvings.
			float carving=noise3(pos*vec3(63.,18.,57.)+broad*.81);
			float grooves=smoothstep(.44,.8,carving);
			float chisel=sin((pos.x+pos.z*.78)*212.+broad*16.+mid*2.);
			c*=1.008+.039*chisel*detail+.086*(mid-.5)+(.067-.134*grooves)*detail;
			// Soft carved fur catches a narrow halo under low backlighting.
			RIM=.196;
			RIM_TINT=.84;
			height=detail*(.00026*chisel-.00115*grooves);
			rough=.731;
		} else if(surface==9) {
			// Sclera, iris ridges, pupil and pin lights are separate shapes.
			c=paint;
			EMISSION+=smoothstep(.89,.93,paint.b)*vec3(.32,.30,.26);
			rough=.209;
			glint=.39;
			CLEARCOAT=.42;
			CLEARCOAT_ROUGHNESS=.138;
		} else {
			rough=.24;
		}
		c=mix(c,vec3(1.,.85,.68),fres*(surface==5?.07:.10));
	}
	// Scale the stock by what it is made of, not the size of the object.
	// nap contains laid fur, felt, rubber and hide. loom contains knit,
	// twill, abrasive finishing marks and the irregular edge of chipped paint.
	float near_material=1.-smoothstep(.0025,.010,footprint);
	if(surface!=9 && surface!=6 && surface!=8 && near_material>.001){
		vec4 grain=vec4(.5);
		if(surface==5 || surface==1 || surface==7){
			vec3 coord=pos*(surface==5?vec3(3.5,2.15,3.5):vec3(3.62));
			grain=weave(nap,coord,nrm);
		} else if(surface==4){
			grain=texture(loom,vec2(pos.y+pos.x*.28,pos.z*.74)*2.34);
		} else {
			grain=weave(loom,pos*(surface==3?2.46:1.73),nrm);
		}
		grain=(grain-vec4(.5))*near_material;
		float relief=0.;
		if(surface==1) {
			relief=grain.a;
			rough=.55-relief*.28;
			height+=relief*.00195;
		} else if(surface==5) {
			relief=grain.r;
			height+=relief*.00265;
			rough=.77-.18*relief;
			RIM=.29;
		} else if(surface==3 || surface==4) {
			relief=(surface==4?grain.r:grain.g)*1.29;
			height+=relief*(surface==4?.0031:.0015);
			RIM=.24;
			RIM_TINT=.69;
		} else if(surface==7) {
			relief=grain.b*(.75-.5*smoothstep(.05,.6,lug_span));
			height+=.00122*relief;
			rough+=.31*relief;
		} else {
			rough-=grain.b*.186;
			relief=grain.b*(surface==2?.37:.12);
			height+=.00041*grain.b;
			if(surface==0){
				float abrasion=(1.-smoothstep(.071,.23,grain.a+.5))*near_material;
				c=mix(c,vec3(.56,.32,.19),.83*abrasion);
				rough+=abrasion*.32;
				height-=.00091*abrasion;
			}
		}
		c*=1.+.63*relief;
	}
	if(!OUTPUT_IS_SRGB)c=pow(clamp(c,vec3(0.),vec3(1.24)),vec3(2.2));
	// Soften the transition between the planed faces without erasing
	// their silhouette. Filter those planes into the carved surface as
	// the driver retreats, to keep the lit edges from crawling.
	if(carved && (surface==3 || surface==4 || surface==5)){
		vec3 plane=cross(dFdx(VERTEX),dFdy(VERTEX));
		plane*=inversesqrt(max(1e-20,dot(plane,plane)));
		vec3 cut=plane*sign(dot(plane,NORMAL));
		NORMAL=normalize(mix(NORMAL,cut,(surface==5?.34:.18)*detail));
	}
	NORMAL=emboss(normalize(NORMAL),VERTEX,height);
	vec4 skyfield=basin_sample(racer_world.xz);
	vec3 outer=mat3(INV_VIEW_MATRIX)*NORMAL;
	c*=.70+.30*skyfield.a;
	EMISSION+=c*basin_fill(skyfield,outer)*(1.08-.59*metal);
	// Soften the sky reflection under overhanging branches.
	glint*=.48+.52*skyfield.a;
	ALBEDO=c;
	ROUGHNESS=rough;
	SPECULAR=glint;
	METALLIC=metal;
}
"""

		_headlight=Shader.new()
		_headlight.code="""
shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;
uniform int surface=6;
uniform float hide=0.;
void fragment(){
	float edge=pow(1.-clamp(abs(dot(NORMAL,VIEW)),0.,1.),3.);
	ALBEDO=vec3(.92,.748,.47);
	ROUGHNESS=.163;
	SPECULAR=.76;
	METALLIC=.235;
	CLEARCOAT=.72;
	CLEARCOAT_ROUGHNESS=.11;
	ALPHA=(.325+.438*edge)*(1.-hide);
}
"""
	_lens=ShaderMaterial.new()
	_lens.shader=_headlight
	_lens.set_shader_parameter("surface",6)
	for k in FINISHES:
		var m := ShaderMaterial.new()
		m.shader = _finish
		m.set_shader_parameter("surface",k)
		m.set_shader_parameter("nap",_nap)
		m.set_shader_parameter("loom",_loom)
		m.set_shader_parameter("carved",_cut)
		_mats.append(m)
	_body = _part(self, "Roadster", Vector3.ZERO)
	_driver = _part(_body, "Driver", DRIVER_SEAT)
	_head = _part(_driver, "Cap", Vector3(0, 0.736, -0.095))
	_begin()
	_shell()
	_travel.vehicle()
	_gear()
	_commit(_body)
	_begin()
	_jacket()
	_commit(_driver)
	_begin()
	_artist.head()
	_commit(_head)
	_artist.features()
	_travel.build_tail()
	for rear in [true,false]:
		for sign_x in [-1,1]:
			var center:=Vector3((.728 if rear else .663)*sign_x,.334 if rear else .297,.748 if rear else -.78)
			var wheel:=_part(self,"Hub",center)
			var tire:=_part(wheel,"Tire",Vector3.ZERO)
			if rear:
				_begin()
				_wheel(sign_x)
				_commit(tire)
			else:
				# Both axles share the same pair of handed wheel meshes.
				var copy:=MeshInstance3D.new()
				copy.mesh=_rollers[_wheels.size()-2].get_child(0).mesh
				tire.add_child(copy)
				tire.scale=Vector3(.832,TIRE_FRONT,TIRE_FRONT)
			_wheels.append(wheel)
			_rollers.append(tire)
			_tire_meshes.append(tire.get_child(0))
			_rest.append(center)
			_linkage(_wheels.size()-1)

	_travel.build_fenders()
	for i in (1 if _distant else 2):
		_scarf(i)
	_geo.clear()
	pose(0,0,0)


func fade(amount:float)->void:
	_lens.set_shader_parameter("hide",amount)
	for material in _mats:material.set_shader_parameter("hide",amount)
	for material in _ribbons:material.set_shader_parameter("hide",amount)
	for child in get_children():
		if child is MeshInstance3D:child.transparency=amount

func pose(t:float,meters:float,steer:float)->void:
	var bob:=.007*sin(meters*1.77)+.004*sin(meters*3.98)
	ride(t,meters,steer,-bob,.051*steer,0.,0.,0.,0.,22.*smoothstep(2.85,4.45,t),.22,PackedFloat32Array(),PackedFloat32Array())


func ride(t:float,odometer:float,steer:float,compression:float,roll:float,pitch:float,air:float,hit:float,brake:float,speed:float,dust:float,offsets:PackedFloat32Array,spins:PackedFloat32Array)->void:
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
	_head.position=Vector3(0,.736+.006*sin(odometer*1.52)*pace-.021*load+.015*air,-.095-.021*brake)
	_head.rotation=_neck
	_steer(steer)
	_artist.react(t,steer,pace,brake,load,air,hit)
	_travel.react(t,steer,pace,brake,load,air,hit)
	for k in 4:
		var center:=_rest[k]
		if offsets.size()==4:center.y+=offsets[k]
		var side:=signf(center.x)
		var yaw:=-steer*(.328+.026*side*steer) if k>=2 else 0.
		_wheels[k].position=center
		_wheels[k].rotation.y=yaw
		var radius:=.334 if k<2 else .297
		var angle:=spins[k] if spins.size()==4 else -odometer/radius
		_rollers[k].rotation.x=angle
		if dt>0. or reset:
			# Exposure spans 1/120 second, half a frame at 60 Hz. Wheel
			# velocity includes the local inside/outside path and any slip.
			var omega:=absf(speed)/radius
			if not reset and dt<=.025:
				omega=absf(wrapf(angle-_spin_angles[k],-PI,PI))/dt
			_tire_meshes[k].set_instance_shader_parameter("lug_span",omega*16./(TAU*120.))
		_spin_angles[k]=angle
		# Both ends of every arm stay pinned. Shear the spring and links
		# between the sprung inner pivot and the actual axle bearing.
		var inner:=_body.transform*Vector3(side*.302,_rest[k].y,center.z)
		var along:=(center-inner)/(center.x-side*.302)
		_links[k].transform=Transform3D(Basis(along,Vector3.UP,Vector3.BACK),inner)
	var wind:=smoothstep(.3,19.,absf(speed))
	for m in _ribbons:
		m.set_shader_parameter("clock",cycle*3.65+odometer*.316)
		m.set_shader_parameter("stream",wind)
		m.set_shader_parameter("turn",steer*.85+hit*.4)
		m.set_shader_parameter("lift",air+.5*brake+.47*load)
	_mats[RUBBER].set_shader_parameter("dust",dust)
	_mats[PAINT].set_shader_parameter("dust",dust)
	_mats[RUBBER].set_shader_parameter("lift",air)
	_mats[BRAKE_GLASS].set_shader_parameter("brake",brake)


func _steer(steer:float)->void:
	# Wheel and gloves turn about the actual inclined steering shaft.
	var spin:=Basis(STEERING_AXIS.normalized(),-.53*steer)
	_tiller.transform=Transform3D(spin,DRIVER_SEAT+GRIP-spin*GRIP)
	for k in 2:
		var side:float=-1. if k==0 else 1.
		var shoulder:=Vector3(.246*side,.249,-.026)
		var glove:=Vector3(.235*side,.255,-.504)
		var a:=_driver.transform*shoulder
		var b:=_tiller.transform*glove
		if _rival==Cast.RIO:
			b.y+=.019*maxf(.0,sin(_last_time*18.85+k*PI))
		var before:=glove-shoulder
		var after:=b-a
		# Stretch only the sleeve axis, leaving the cuff thickness intact.
		var basis:=Basis(Quaternion(before.normalized(),after.normalized()))
		var d:=before.normalized()
		var extra:=after.normalized()*(after.length()/before.length()-1.)
		basis.x+=extra*d.x
		basis.y+=extra*d.y
		basis.z+=extra*d.z
		_arms[k].transform=Transform3D(basis,a-basis*shoulder)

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


func _begin() -> void:
	_geo.clear()
	for i in FINISHES:
		_geo.append([PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedInt32Array()])


func _commit(parent: Node3D) -> void:
	var mi := MeshInstance3D.new()
	var mesh := ArrayMesh.new()
	if _geo[4][0].size() > 0:
		# Shader-animated wool extends beyond the bind pose.
		mi.extra_cull_margin = 1.3
	for i in FINISHES:
		var g: Array = _geo[i]
		if g[0].size() == 0:
			continue
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = g[0]
		a[Mesh.ARRAY_NORMAL] = g[1]
		a[Mesh.ARRAY_COLOR] = g[2]
		a[Mesh.ARRAY_INDEX] = g[3]
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		# Only the pressed headlamps cover a reflector. Small enamel
		# details and the eyes use separate, opaque finishes.
		var glass:=_hero and parent==_body and i==6
		mesh.surface_set_material(mesh.get_surface_count() - 1, _lens if glass else _mats[i])
	mi.mesh = mesh
	parent.add_child(mi)


# Cross of increasing U with increasing V points out of the surface.
func _grid(nx: int, ny: int, at: Callable, tint: String, finish: int, wrap := true) -> void:
	var pts := PackedVector3Array()
	var g: Array = _geo[finish]
	var origin: int = g[0].size()
	var w := nx + 1
	for j in ny + 1:
		for i in nx + 1:
			pts.append(at.call(float(i) / nx, float(j) / ny))
	var base := Color(tint)
	# The two poles of a radial cap need a fan, not two triangles per quad.
	var start_pole:=pts[0]==pts[1] and pts[0]==pts[nx]
	var end_pole:=pts[-1]==pts[-2] and pts[-1]==pts[-w]
	# On wood and cloth the shader blends between the planed faces and
	# these shared normals. Smooth leather up close to preserve the pores.
	var faceted:=_cut and finish==SOFT and _distant
	if not faceted:
		for j in ny + 1:
			for i in nx + 1:
				var k := i + j * w
				var a := i - 1 if i > 0 else (nx - 1 if wrap else 0)
				var b := i + 1 if i < nx else (1 if wrap else nx)
				var dx := pts[j*w + b] - pts[j*w + a]
				var dy := pts[k+w if j < ny else k] - pts[k-w if j else k]
				if dx.is_zero_approx():
					# At the center of a radial cap use the next ring.
					var row:=j+1 if j<ny else j-1
					dx=pts[row*w+b]-pts[row*w+a]
				g[0].append(pts[k])
				g[1].append(dx.cross(dy).normalized())
				g[2].append(base)
	for j in ny:
		for i in nx:
			var a := i + j*w
			var at_start:=start_pole and j==0
			var at_end:=end_pole and j==ny-1
			if faceted:
				var normal := (pts[a+w+1]-pts[a]).cross(pts[a+w]-pts[a+1]).normalized()
				var c := base.darkened(0.027*(1.0+sin(a*916.41)))
				var s: int = g[0].size()
				for p in [a, a+1, a+w, a+w+1]:
					g[0].append(pts[p])
					g[1].append(normal)
					g[2].append(c)
				if not at_start:g[3].append_array(PackedInt32Array([s,s+2,s+1]))
				if not at_end:g[3].append_array(PackedInt32Array([s+1,s+2,s+3]))
			else:
				var s := origin + a
				if not at_start:g[3].append_array(PackedInt32Array([s,s+w,s+1]))
				if not at_end:g[3].append_array(PackedInt32Array([s+1,s+w,s+w+1]))


func _ball(p: Vector3, r: Vector3, c: String, m := SOFT, rot := Basis.IDENTITY) -> void:
	var detail:=8 if _distant else (9 if r.length()<.046 else 13)
	var n := maxi(detail, int(_n * minf(1.0,r.length()*2.6)))
	if _hero and r.length()>.065:
		n=maxi(n,clampi(roundi(86.*r.length()),18,44))
	_grid(n, maxi(5, int(n*0.5)), func(u,v):
		var b: float = (v-0.5)*(PI-0.002)
		return p+rot*(r*Vector3(sin(TAU*u)*cos(b),sin(b),cos(TAU*u)*cos(b))), c, m)


# Closed fan ends keep seams planar without the zero-area triangles
# that a collapsed row of a surface grid would leave at each center.
func _cap(p:Vector3,x:Vector3,z:Vector3,axis:Vector3,r:float,c:String,m:int,n:int,reverse:bool)->void:
	var g:Array=_geo[m]
	var offset:int=g[0].size()
	var normal:=axis*(-1. if reverse else 1.)
	var color:=Color(c)
	g[0].append(p)
	g[1].append(normal)
	g[2].append(color)
	for i in n:
		var a:=TAU*i/n
		g[0].append(p+(x*sin(a)+z*cos(a))*r)
		g[1].append(normal)
		g[2].append(color)
		var u:=offset+1+i
		var v:=offset+1+(i+1)%n
		g[3].append(offset)
		g[3].append(u if reverse else v)
		g[3].append(v if reverse else u)


func _tube(p: Vector3, q: Vector3, r: float, c: String, m := ALLOY, end_r := -1.0) -> void:
	var axis := (q-p).normalized()
	var z := axis.cross(Vector3.RIGHT if absf(axis.x) < 0.95 else Vector3.UP).normalized()
	var x := axis.cross(z)
	var rad := r if end_r < 0 else end_r
	var n := mini(_n, (5 if _distant or r<0.008 else 8) if r<0.042 else (10 if _distant and r<.092 else 22))
	_grid(n,1,func(u,v):
		return p.lerp(q,v) + (x*sin(TAU*u)+z*cos(TAU*u))*lerpf(r,rad,v), c, m)
	_cap(p,x,z,axis,r,c,m,n,true)
	_cap(q,x,z,axis,rad,c,m,n,false)


func _rim(p: Vector3, r: Vector3, size: float, c: String, m := ALLOY, axis := Basis.IDENTITY) -> void:
	_grid(_n*2,10 if _hero and size>.009 else 6,func(u,v):
		var d := Vector3(sin(TAU*u),0,cos(TAU*u))
		return p+axis*(r*d+size*(cos(TAU*v)*d+sin(TAU*v)*Vector3.UP)), c, m)



func _cover(u: float, v: float) -> Vector3:
	var b := (v-0.5)*3.1402
	var h := sin(b)
	var width := pow(cos(b),0.65)
	return Vector3(0.502*sin(u*TAU)*width,0.433+0.322*h+.076*pow(maxf(-h,0.),4.),0.403-0.094*h+0.80*cos(u*TAU)*width)


func _badge(x: float,y: float, depth := 0.0) -> Vector3:
	var b := asin(y/0.322)
	var u := asin(x/(0.502*pow(cos(b),0.65)))/TAU
	return _cover(u,b/3.1402+0.5)+Vector3.BACK*(0.006+depth)


# Rounded, forward-slanted racing numerals formed on the curved plate.
# Stroke coordinates are millimetres relative to the number's center.
func _race_digit(digit:int,offset:float,span:float)->void:
	var strokes:Array
	match digit:
		0:strokes=[[-49,0,-46,53,-31,78,0,85,31,78,46,53,49,0,46,-53,31,-78,0,-85,-31,-78,-46,-53,-49,0]]
		1:strokes=[[-46,52,9,88],[9,96,9,-98],[-45,-84,55,-84]]
		2:strokes=[[-52,49,-38,73,-16,84,12,84,37,74,48,55,48,33,37,13,-39,-58,-49,-83],[-63,-85,63,-85]]
		3:strokes=[[-52,61,-27,81,8,85,34,75,46,55,43,28,26,10,5,3,-17,3],[2,3,30,-3,47,-23,49,-49,36,-74,6,-85,-28,-80,-55,-58]]
		4:strokes=[[24,99,24,-98],[22,93,-54,-36],[-67,-32,66,-32]]
		5:strokes=[[57,84,-54,84],[-40,88,-44,-5],[-47,8,-16,17,15,17,40,4,51,-21,49,-53,29,-79,0,-85,-26,-81,-52,-62]]
		6:strokes=[[43,75,17,85,-13,80,-36,58,-49,20,-49,-39,-36,-68,-14,-83,15,-83,39,-69,49,-47,47,-15,30,8,5,15,-24,11,-49,-8]]
		8:strokes=[[0,0,-35,15,-44,37,-40,65,-18,83,13,84,37,70,46,43,35,16,0,0,-34,-12,-50,-34,-45,-64,-22,-82,9,-85,39,-73,49,-51,45,-26,31,-12,-7,3]]
		9:strokes=[[-45,-70,-18,-85,15,-80,35,-61,48,-24,49,39,36,68,14,83,-15,83,-39,69,-49,47,-47,15,-30,-8,-5,-15,24,-11,49,8]]
	var depth:=.009
	for stroke in strokes:
		depth+=.0007
		var path:=PackedVector2Array()
		for j in range(0,stroke.size(),2):
			var p:=Vector2(stroke[j],stroke[j+1])
			if path.size():
				var a:=path[-1]
				var count:=ceili(a.distance_to(p)/29.)
				for k in range(1,count):
					path.append(a.lerp(p,float(k)/count))
			path.append(p)
		_grid(1,path.size()-1,func(u,v):
			var k:=roundi(v*(path.size()-1))
			var t:Vector2=(path[mini(k+1,path.size()-1)]-path[maxi(k-1,0)]).normalized()
			var q:Vector2=.001*(path[k]+Vector2(t.y,-t.x)*(u-.5)*35.)
			return _badge(offset+span*q.x+.185*q.y,.009+q.y,depth),DARK,SOFT,false)


func _recess(p:Vector3)->Vector3:
	# Shape both hull sections around a common cockpit opening. Keep the
	# outer shoulders clear of the moving arms, and the floor below the seat.
	var r:=Vector2(p.x/.414,(p.z+.056)/.466).length()
	p.y-=maxf(0.,p.y-.198)*.634*(1.-smoothstep(.85,1.16,r))
	return p


func _cockpit()->void:
	# A leather bucket and rolled coaming nested in the hollowed shell.
	_grid(_n*2,5,func(u,v):
		var a:float=TAU*u
		var size:float=1.-.185*pow(1.-v,2)
		return Vector3(.45*sin(a)*size,.42+.24*v,-.056+.51*cos(a)*size),"6f3225",SOFT)
	_grid(_n*2,7,func(u,v):
		var a:float=TAU*u
		var size:float=1.-v*v*v
		return Vector3(.435*sin(a)*size,.65-.211*sin(PI*v*.5),-.056+.49*cos(a)*size),"3d1c0f",SOFT)
	_rim(Vector3(0,.614,-.056),Vector3(.449,0,.509),.022,"cb8041",ALLOY)
	_rim(Vector3(0,.652,-.056),Vector3(.425,0,.484),.036,"794020",SOFT)
	_ball(Vector3(0,.467,.07),Vector3(.323,.056,.324),"8e4628",SOFT)
	# The instruments bolt through a single pressed, rolled-edge binnacle.
	# Its rear plane is parallel to the dials and ends below the coaming.
	var plane:=Vector3(0,.478,.878).normalized()
	var top:=Vector3(0,plane.z,-plane.y)
	var centerline:=Vector3(0,.704,-.49)
	var dash:=func(a:float,t:float,h:float):
		var width:=sin(a)
		var crown:=cos(a)
		return centerline+Vector3.RIGHT*.256*t*width+top*.147*t*crown+plane*h
	_grid(48 if _hero else 20,10 if _hero else 4,func(u,v):
		var a:float=PI*.5*v
		return dash.call(-u*TAU,sin(a),-.248*cos(a)),_red,PAINT)
	_grid(48 if _hero else 20,2,func(u,v):
		return dash.call(u*TAU,v,.0),"50281c",SOFT)
	if _hero:
		_grid(48,7,func(u,v):
			return dash.call(u*TAU,1.+.046*cos(TAU*v),-.008-.008*sin(TAU*v)),GOLD,ALLOY)
		_grid(44,6,func(u,v):
			return dash.call(u*TAU,.938+.044*cos(TAU*v),-.085-.006*sin(TAU*v)),"ac582b",ALLOY)
		# Upholstered ribs sit below the jacket and stop short of the column.
		for i in range(-3,4):
			_ball(Vector3(.076*i,.496,.079),Vector3(.047,.034,.261-.011*i*i),"ad5d33",SOFT)
		for s:float in [-1.,1.]:
			var dial:=centerline+top*.025+plane*.009+Vector3.RIGHT*.117*s
			var front:=Vector3(0,.478,.878).normalized()
			var mount:=Basis(Quaternion(Vector3.UP,front))
			_tube(dial-front*.027,dial,.063,"633c30",ALLOY,.071)
			_tube(dial,dial+front*.006,.059,"182632",SOFT)
			_rim(dial+front*.004,Vector3(.061,0,.061),.008,GOLD,ALLOY,mount)
			# Brass divisions and two redline marks, each nested inside the bezel.
			for k in 15:
				var a:=lerpf(-2.32,2.32,k/14.)
				var unit:=mount*Vector3(sin(a),0.,-cos(a))
				var mark:=dial+front*.008
				_tube(mark+unit*(.038 if k%2==0 else .044),mark+unit*.052,.00174,"ee673b" if k>=13 else CREAM,ALLOY)
			var center:=dial+front*.011
			_tube(center,center+mount*Vector3(s*.03,0,-.024),.005,"ec6b35",PAINT)
			_ball(center,Vector3.ONE*.009,CREAM,ALLOY)
			var fastener:=centerline+Vector3.RIGHT*(.202*s)+top*.011
			_tube(fastener,fastener+plane*.006,.0073,"eac075")
			var switch:=centerline+Vector3.RIGHT*(.079*s)-top*.062
			_tube(switch,switch+plane*.009,.022,"92532e",ALLOY,.018)
			_tube(switch+plane*.009,switch+plane*.014,.017,STEEL,ALLOY,.015)
			_tube(switch+plane*.01,switch+plane*.032+top*.008,.0062,"674134")
			_ball(switch+plane*.033+top*.008,Vector3.ONE*.009,"f59933" if s>0 else "057c83",PAINT)
		# Piping follows the inner seat ellipse. Fixed studs stay on the lip.
		for k in 46:
			var a:=TAU*(k+.22)/46.
			var b:=TAU*(k+.75)/46.
			var seat:=Vector3(0,.687,-.056)
			_tube(seat+Vector3(.426*sin(a),0,.484*cos(a)),seat+Vector3(.426*sin(b),0,.484*cos(b)),.0027,"ffcd90",3)
	# Column ferrule sits on the dashboard, mounted to the sprung shell.
	var grip:=DRIVER_SEAT+GRIP
	_tube(grip-STEERING_AXIS*.226,grip-STEERING_AXIS*.125,.045,"532b1d",SOFT,.039)
	_tube(grip-STEERING_AXIS*.159,grip-STEERING_AXIS*.141,.047,GOLD,ALLOY,.046)


func _shell() -> void:
	# Cross sections for the spun-metal lamp shells, radiator surround and
	# rolled tailpipe lips. Each point is (radius, depth) in millimeters.
	# Trace from the center of the face outward, then toward the body.
	var press:=func(p:Vector3,section:Array,c:String,m:int=ALLOY,y_scale:float=1.,size:float=1.,rear:bool=false):
		var direction:=1. if rear else -1.
		_grid(40 if _hero else 16,section.size()-1,func(u,v):
			var q:Array=section[roundi(v*(section.size()-1))]
			return p+.001*size*Vector3(direction*q[0]*sin(TAU*u),y_scale*q[0]*cos(TAU*u),direction*q[1]),c,m)
	var screw:=func(p:Vector3,side:float,r:float,c:String):
		var normal:=Vector3.BACK*side
		_tube(p-normal*.004,p+normal*.003,r,c,ALLOY,r*.87)
		var tangent:=Vector3(.61,.79,0.)*r*.63
		_tube(p+normal*.003-tangent,p+normal*.003+tangent,.00114,"281b18",SOFT)
	var truck:=_rival in [Cast.GUS,Cast.KIP]
	_grid(88 if _hero else _n*2,44 if _hero else _n,func(u,v):return _recess(_cover(u,v)),_red,PAINT)
	_grid(88 if _hero else _n,44 if _hero else int(_n*.5),func(u,v):
		var a:float=(v-.5)*(PI-.002)
		var z:float=-.425+.823*cos(TAU*u)*cos(a)
		var width:float=.48-.055*smoothstep(.248,.47,-z)
		return _recess(Vector3(width*sin(TAU*u)*cos(a),.412+.255*sin(a),z)),_red,PAINT)
	_cockpit()
	if _hero:
		for k in 11:
			var a := float(k)*.35-1.75
			if absf(a)<.69:continue
			_ball(Vector3(.405*sin(a),.682,-.056-.457*cos(a)),Vector3.ONE*.012,GOLD,ALLOY)
	# Fine ochre edging around the enamel number panel.
	_grid(_n*2,2,func(u,v):
		return _badge((.181+.012*v)*sin(TAU*u),(.145+.011*v)*cos(TAU*u)+.009,.002),"c88542",ALLOY)
	if _hero:
		# A rolled bead around the racing number and twin coach lines,
		# painted along the cowl ahead of the axle.
		_grid(64,6,func(u,v):
			var r:=.006*cos(TAU*v)
			return _badge((.19+r)*sin(TAU*u),(.152+r)*cos(TAU*u)+.009,.005-.006*sin(TAU*v)),GOLD,ALLOY)
		for side in [-1.,1.]:
			for y in [-.118,-.144]:
				_grid(18,2,func(u,v):
					var x:float=side*lerpf(.181,.412,u)
					var h:float=y+.046*u+.012*(v-.5)*side
					return _badge(x,h,.003),GOLD if y<-.13 else CREAM,PAINT,false)
	# Rear painted number.
	_grid(_n*2,6,func(u,v):
		return _badge(.184*sin(TAU*u)*v,.148*cos(TAU*u)*v+.009),CREAM,PAINT)
	if not _rival:
		_grid(36,4,func(u,v):
			var h: float = cos(TAU*u)*(.052+.036*v)
			return _badge(-.067+.183*h+sin(TAU*u)*(.028+.034*v),h+.009,.002),DARK,SOFT)
		_grid(8,2,func(u,v): return _badge(.012+.123*u+.009*v,.063+.034*v,.002),DARK,SOFT,false)
		_grid(4,10,func(u,v): return _badge(.001+.039*u+.093*v,-.079+.149*v,.002),DARK,SOFT,false)
		# Oval radiator and crosshatched louvers.
		_grid(40,4,func(u,v):
			return _badge(.150*sin(TAU*u)*v,.029*cos(TAU*u)*v+.211,.0),"1c1615",SOFT)
		_grid(40,4,func(u,v):
			return _badge((.142+.015*v)*sin(TAU*u),(.025+.009*v)*cos(TAU*u)+.211,.004),"eca363",ALLOY)
		for i in range(-5,6):
			var x := i*.023
			var h := .026*sqrt(1.-pow(x/.134,2))
			for d in [-1.,1.]:
				_tube(_badge(x-.012*d,.211-h,.003),_badge(x+.012*d,.211+h,.003),.0029,"906956")
	else:
		var number:String=["07","2","3","4","5","6","8","9","1","10","11","12"][_rival]
		for k in number.length():
			_race_digit(int(number[k]),(k-.5*(number.length()-1))*.118,.747 if number.length()>1 else 1.)

	for i in [-1.,1.]:
		if _hero:
			for y in [-.074,.077]:
				var stud:=_badge(i*.211,y,.008)
				_ball(stud,Vector3(.023,.023,.018),"6b3519",ALLOY)
				_ball(stud+Vector3(i*.005,.003,.012),Vector3.ONE*.015,"ffcf79",ALLOY)
		var lamp:=_badge(i*.354,-.007,.0)
		var tilt:=Basis(Vector3.UP,i*.60)
		var outward:=tilt.z
		var face:=lamp+outward*.052
		_tube(lamp-outward*.027,face,.084,"7a452e",ALLOY,.075)
		_tube(face-outward*.019,face+outward*.005,.076,"e2a259",ALLOY,.071)
		_ball(face,Vector3(.065,.065,.047),"bc1b12",BRAKE_GLASS,tilt)
		if _hero:
			# Concentric moulded Fresnel steps on the red glass.
			for k in range(1,5):
				var r:=k*.0125
				var d:=.047*sqrt(1.-pow(r/.065,2))
				_grid(28,5,func(u,v):
					var radius:=r+.0025*cos(TAU*v)
					return face+tilt*Vector3(radius*sin(TAU*u),radius*cos(TAU*u),d-.0032*sin(TAU*v)),"f54321",BRAKE_GLASS)
			_rim(face+outward*.005,Vector3(.067,0,.067),.007,"f2c06b",ALLOY,Basis(Quaternion(Vector3.UP,outward)))
			for side in [-1.,1.]:
				var fastener:=face+tilt*Vector3(side*.068,.0,.009)
				_tube(fastener,fastener+outward*.006,.0054,"925532")
		# Paired extractor vents and the ribbed rocker covers just aft
		# of the seat. Brass lips catch the light over the dark slots.
		for j in 3:
			var vent_y:=.09+.043*j
			var mid_x:float=(.299-.013*j)*i
			_grid(6,2,func(u,v):
				return _badge(mid_x+(u-.5)*.113,vent_y+(v-.5)*.024,.009),"4a2921",SOFT,false)
			_grid(12,4,func(u,v):
				var rise:float=sin(PI*u)
				var h:float=vent_y+.013-.012*sin(v*PI*.5)
				return _badge(mid_x+(.126-.013*v)*(.5-u),h,.001+.024*rise*sin(v*PI*.5)),"cb864e",ALLOY,false)
		var cast:=Vector3(.181*i,.684,.711)
		_ball(cast,Vector3(.104,.059,.185),"4e3f38",ALLOY,Basis(Vector3.RIGHT,.23))
		for j in 5:
			var rib:=cast+Vector3(0,.047-.011*(j-2)-.0025*(j-2)*(j-2),.048*(j-2))
			_tube(rib-Vector3.RIGHT*.076,rib+Vector3.RIGHT*.076,.012,"c08a54")

		_tube(Vector3(0,.238,1.131),Vector3(.308*i,.238,1.026),.021,"cc8a4b")
		_tube(Vector3(.308*i,.238,1.026),Vector3(.439*i,.25,.827),.021,"cc8a4b")
		# The lamp foot straddles the bumper stay. The copper bowl has
		# a raised retaining flange, black seal and pressed prismatic lens.
		var scale_lamp:=.81 if truck else 1.
		var bulb:=Vector3(i*.324,.496,-1.224) if truck else Vector3(i*.278,.438,-1.15)
		press.call(bulb,[[106,11],[114,8],[117,1],[118,-32],[114,-62],[97,-104],[71,-129],[35,-145],[0,-147]],"b46d37",ALLOY,1.,scale_lamp)
		press.call(bulb,[[89,17],[92,22],[108,22],[113,18],[114,12],[113,5]],"f0bc74",ALLOY,1.,scale_lamp)
		press.call(bulb,[[0,-26],[52,-14],[84,6],[94,11]],"e0c496",ALLOY,1.,scale_lamp)
		press.call(bulb,[[84,11],[86,17],[89,19],[94,19]],"372a25",SOFT,1.,scale_lamp)
		if _hero:
			_ball(bulb,Vector3(.031,.031,.023)*scale_lamp,"ffdc85",BRAKE_GLASS)
			# Vertical flutes taper into a circular polished perimeter.
			_grid(60,18,func(u,v):
				var angle:float=(u-.5)*3.069
				var x:=sin(angle)
				var y:float=cos(angle)*(1.-2.*v)
				var d:float=1.-x*x-y*y
				var flute:=.0025*cos(PI*11.*x)*smoothstep(.0,.2,d)
				return bulb+scale_lamp*Vector3(.089*x,.089*y,-.015-.027*d-flute),"ffe3a6",6,false)
			for k in 4:
				var a:=k*PI*.5+.785
				screw.call(bulb+Vector3(.101*sin(a),.101*cos(a),-.022)*scale_lamp,-1.,.0064,"9d592a")
			press.call(bulb,[[117,-7],[119,-7],[120,-10],[120,-17],[118,-20],[117,-20]],"7c4428",ALLOY,1.,scale_lamp)
		else:
			_ball(bulb+Vector3.FORWARD*.011,Vector3(.09,.09,.03)*scale_lamp,"ffe3a6",6)
		if not truck:
			var step:=Vector3(.275*i,.254,-1.152)
			_tube(Vector3(0,.254,-1.245),Vector3(.31*i,.254,-1.14),.023,STEEL)
			_tube(step,step+Vector3(0,.098,.044),.024,"976033",ALLOY,.036)
			if _hero:
				_tube(step+Vector3(0,.060,.027),step+Vector3(0,.079,.036),.039,"e9b86c")
				_tube(step+Vector3(.026*i,0,.009),step-Vector3(.026*i,0,.009),.034,"d7a35f")
				screw.call(step+Vector3.FORWARD*.031,-1.,.012,"fff3d4")
		if not _distant:
			_tube(Vector3(.312*i,.254,-1.14),Vector3(.438*i,.257,-.795),.023,STEEL)
			_tube(Vector3(.376*i,.325,-.697),Vector3(.44*i,.313,.596),.035,"b57843",ALLOY,.046)
			# A little twin-peak badge on the flank.
			_ball(Vector3(.459*i,.458,-.174),Vector3(.029,.118,.126),CREAM,PAINT)
			var axis:=Basis(Vector3.FORWARD,i*PI*.5)
			_rim(Vector3(.483*i,.458,-.174),Vector3(.094,0,.095),.007,"90452b",PAINT,axis)
			var logo:=Vector3(.491*i,.458,-.174)
			var ridge:=[Vector3(0,-.038,-.073),Vector3(0,.040,-.024),Vector3(0,-.010,.007),Vector3(0,.019,.034),Vector3(0,-.038,.069)]
			for u in 4:
				_tube(logo+ridge[u],logo+ridge[u+1],.009,"165867",PAINT)
			_ball(logo+Vector3(0,.047,.031),Vector3.ONE*.016,"ef631b",PAINT)
		if _hero:
			# Six stamped side vents, cut to the curvature of the hood.
			if _rival not in [Cast.GUS,Cast.KIP,Cast.PIP]:
				for k in 6:
					var vent:=func(t:float,v:float,lift:float):
						var y:=.429+.117*t
						var z:=(-.819+.051*k)+.034*t+v*.016
						var x:=.425*sqrt(1.-pow((z+.425)/.823,2)-pow((y-.412)/.255,2))
						return Vector3(i*(x+lift),y,z)
					_grid(7,1,func(u,v):
						return vent.call(u,(2.*v-1.)*i,.002),"43211b",SOFT,false)
					_grid(7,4,func(u,v):
						var t:float=v if i>0. else 1.-v
						return vent.call(u,-1.21+1.75*t,.001+.017*sin(PI*u)*sin(t*PI*.5)),"cf925a",ALLOY,false)
			for k in 12:
				var z := -.612+k*.099
				_ball(Vector3(i*(.381+.005*k),.314,z),Vector3.ONE*.014,"dfbf7c",ALLOY)
	if not truck:
		var core:=Vector3(0,.383,-1.257)
		# Tall oval radiator. A lipped shroud captures the shutters and
		# reaches all the way back to the curved nose, including underneath.
		press.call(core,[[0,2],[129,2],[138,5],[142,16],[146,18],[146,-138]],"170f0d",SOFT,1.12)
		press.call(core,[[136,18],[136,25],[140,30],[151,30],[157,25],[159,19],[159,-11],[150,-57],[137,-150]],"b77944",ALLOY,1.12)
		press.call(core,[[135,19],[136,29],[139,33],[147,34],[152,30],[156,24]],"f6cb8e",ALLOY,1.12)
		if _hero:
			for i in range(-8,9):
				var y:=i*.017
				var span:=.139*sqrt(1.-pow(y/.153,2))
				_tube(core+Vector3(-span,y,-.007),core+Vector3(span,y,-.007),.0027,"684e40")
			# Bent sheet metal, folded front and trailing return on every slat.
			for j in range(-6,7):
				var x:=j*.0206
				var h:=.154*sqrt(1.-pow(x/.138,2))
				var section:=[[-7,9],[-7,19],[-6,23],[-4,24],[2,24],[5,22],[6,16],[6,8]]
				_grid(7,6,func(u,v):
					var p:Array=section[roundi(u*7)]
					return core+Vector3(x+p[0]*.001,h*(1.-2.*v),-.001*p[1]-.006*sin(PI*v)),"d5a163" if j else STEEL,ALLOY,false)
			for k in 8:
				var theta:float=(k+.5)*TAU/8.
				screw.call(core+Vector3(.144*sin(theta),.161*cos(theta),-.034),-1.,.0053,"8d532d")
			var crest:=core+Vector3(0,.147,-.035)
			press.call(crest,[[0,4],[27,4],[29,7],[33,7],[36,4],[36,-10]],GOLD,ALLOY,.76)
			press.call(crest,[[0,9],[23,9],[27,5]],"194953",PAINT,.73)
			for j in [-1.,1.]:
				_tube(crest+Vector3(j*.016,-.006,-.010),crest+Vector3(0,.009,-.010),.0035,CREAM,PAINT)
		else:
			for j in range(-4,5):
				var x:=j*.03
				var h:=.155*sqrt(1.-pow(x/.138,2))
				_tube(core+Vector3(x,-h,-.02),core+Vector3(x,h,-.02),.009,"d5a163")
	# A genuine recessed bore, rolled lip and warm brass clamp.
	for x in [-.302,-.164]:
		var tail:=Vector3(x,.268,1.221)
		_tube(Vector3(x,.249,.691),tail-Vector3.BACK*.092,.058,"685149")
		_tube(tail-Vector3.BACK*.234,tail-Vector3.BACK*.099,.062,"a18a71")
		_tube(tail-Vector3.BACK*.132,tail-Vector3.BACK*.103,.065,"d49046")
		_tube(tail-Vector3.BACK*.104,tail-Vector3.BACK*.085,.063,"4b3530")
		press.call(tail,[[48,4],[51,9],[56,10],[61,6],[62,1],[62,-100]],"c9bdae",ALLOY,1.,1.,true)
		press.call(tail,[[0,-79],[45,-79],[48,-57],[48,5]],"0e0908",SOFT,1.,1.,true)
		if _hero:
			press.call(tail,[[61,-37],[64,-38],[65,-42],[65,-61],[64,-65],[61,-66]],"bc793d",ALLOY,1.,1.,true)
			var anchor:=tail+Vector3(.0,-.066,-.052)
			_tube(anchor-Vector3.RIGHT*.021,anchor+Vector3.RIGHT*.021,.013,"8c5732")
			_tube(anchor-Vector3.RIGHT*.027,anchor+Vector3.RIGHT*.027,.009,STEEL)
			_tube(tail+Vector3(0,.02,-.107),Vector3(x,.255,.969),.033,"ae673d")


func _gear() -> void:
	# The differential, frame and spring pickups follow the sprung shell.
	for z in [.748,-.78]:
		var y:=.334 if z>0. else .297
		_tube(Vector3(-.382,y,z),Vector3(.382,y,z),.081,"6e5043")
		for s in [-1.,1.]:
			_tube(Vector3(.352*s,y-.093,z+.096),Vector3(.399*s,y+.117,z+.073),.044,"724939")
			_tube(Vector3(.395*s,y+.12,z+.065),Vector3(.395*s,y+.12,z+.12),.033,GOLD)
	for s in [-1.,1.]:
		_tube(Vector3(.334*s,.24,-.831),Vector3(.339*s,.229,.81),.047,"805136")
		_tube(Vector3(.319*s,.23,.709),Vector3(.239*s,.249,1.058),.039,"8f6951")
	_ball(Vector3(0,.272,.893),Vector3(.271,.084,.183),"614b41",ALLOY)


func _linkage(k:int) -> void:
	# Tubes are built in axle coordinates, from a point in the differential
	# out to the wheel bearing. The X basis follows the suspension stroke.
	var side:float=signf(_rest[k].x)
	var axle:=_part(self,"Wishbone",Vector3.ZERO)
	_links.append(axle)
	_begin()
	var outer:=side*(absf(_rest[k].x)-.302)
	var ball:=Vector3(outer,0,0)
	var mount:=Vector3(.05*side,.145,.099)
	var seat:=Vector3(.76*outer,-.068,.104)
	_tube(Vector3.ZERO,ball,.044,"69594b")
	_tube(ball*.16,ball*.65,.052,"bfa481")
	_tube(ball*.50,ball*.83,.058,"554742")
	for s in [-1.,1.]:
		var anchor:=Vector3(.012*side,-.091,s*.164)
		var knuckle:=Vector3(outer*.87,-.071,s*.025)
		_tube(anchor,knuckle,.022,"d5974b")
		_tube(anchor+Vector3.UP*.187,knuckle+Vector3.UP*.15,.023,"795035")
	_tube(ball*.71,ball,.079,"493930")
	_tube(Vector3(outer*.87,-.091,0.),Vector3(outer*.87,.091,0.),.038,"ac804b")
	_tube(mount,seat,.026,"d8bb95")
	_tube(mount.lerp(seat,.57),seat,.043,"9c623e")
	for start in [.035,.80]:
		_tube(mount.lerp(seat,start),mount.lerp(seat,start+.115),.059,"c58b48")
	var axis:=(seat-mount).normalized()
	var up:=axis.cross(Vector3.BACK).normalized()
	var steps:=18 if _distant else 44
	_grid(5,steps,func(u,v):
		var ring:Vector3=Vector3.BACK*cos(TAU*4.*v)+up*sin(TAU*4.*v)
		return mount.lerp(seat,.105+v*.74)+ring*(.046+.011*cos(TAU*u))-axis*.011*sin(TAU*u),
		"be5e2b" if _distant else "df7732",ALLOY)
	_commit(axle)


func _tire_point(x:float,r:float,a:float)->Vector3:
	return Vector3(x,-sin(a)*r,cos(a)*r)


func _wheel_ring(side:int,x:float,r:float,w:float,outset:float,c:String,m:int=ALLOY)->void:
	# A rolled edge with a raised center on either side of the wheel.
	_grid(22 if _distant else 64,2,func(u,v):
		return _tire_point(side*(x+outset*sin(PI*v)),r+(0.5-v)*w*side,TAU*u),c,m)


# Turn a profile around a wheel's axle. Each point gives outward distance
# and radius. Reverse winding with the wheel, including the return lips.
func _turn_rim(side:int,profile:Array,tint:String,finish:int=ALLOY,segments:int=40,center:=Vector3.ZERO)->void:
	_grid(segments,profile.size()-1,func(u,v):
		var p:Vector2=profile[roundi(v*(profile.size()-1))]
		return center+_tire_point(p.x*side,p.y,TAU*u*side),tint,finish)


# A tread station is a distance along the running surface, not the
# lateral coordinate. Continue the blocks round a 73 mm shoulder down
# to the outside of the casing. Recess the cuts normal to this profile.
func _tread_section(station:float)->Vector4:
	var d:=absf(station)
	var side:=signf(station)
	if d<.11:
		var q:=d/.11
		return Vector4(station,.334-.003*q*q,side*.054545*q,1.)
	var angle:=(d-.11)/.073
	var nx:=side*sin(angle)
	var nr:=cos(angle)
	return Vector4(.110*side+.073*nx,.258+.073*nr,nx,nr)


func _crown()->void:
	# Circumferential profile of one die, with a deep root, a rolled
	# perimeter and a zigzag sipe. The landing on each side stays flat.
	const LONG:=[0.,.026,.046,.082,.30,.447,.482,.518,.553,.70,.918,.954,.974,1.]
	const DEEP:=[.027,.0038,.0009,.0001,0.,0.,.0072,.0072,0.,0.,.0001,.0009,.0038,.027]
	const CENTER:=[0.,.036,.074,.25,.50,.75,.926,.964,1.]
	const OUTER:=[0.,.02,.044,.17,.28,.38,.48,.58,.68,.77,.86,.953,.98,1.]
	var rubber:Array=_geo[RUBBER]
	for row:int in [-1,0,1]:
		var path:Array=CENTER if row==0 else OUTER
		for i in 16:
			var offset:int=rubber[0].size()
			var tall:=1 if (i+(1 if row<0 else 0))%2==0 else -1
			var dye:=Color("454240" if row else "484542").darkened(.018*(1.+cos(i*1.93+row)))
			var sections:Array[Vector4]=[]
			var shade:=PackedColorArray()
			var crown:=PackedFloat32Array()
			var shift:=PackedVector2Array()
			for j in path.size():
				var v:float=path[j] if row>=0 else 1.-float(path[path.size()-1-j])
				var along:=1.-v if row<0 else v
				var station:float=(v-.5)*.082 if row==0 else row*(.047+along*(.160+.007*tall))
				sections.append(_tread_section(station))
				var sweep:float=-.36-.078*cos(TAU*v) if row==0 else -.012+.369*along-.067*maxf(0.,along-.52)
				var zig:float=.044*sin(3.*PI*v) if row==0 else .045*sin(5.*PI*v)*tall
				# A shallow relief cut narrows every shoulder block just
				# before its alternating long/short sidewall return.
				crown.append(0. if row==0 else smoothstep(.47,.86,along))
				shift.append(Vector2(sweep,zig))
			_grid(LONG.size()-1,path.size()-1,func(u,v):
				var j:=roundi(v*(path.size()-1))
				var k:=roundi(u*(LONG.size()-1))
				var f:float=LONG[k]
				var end:=mini(j,path.size()-1-j)
				var edge:float=[.027,.0035,.0006,0.][mini(end,3)]
				var depth:float=maxf(edge,DEEP[k])
				var w:float=[.061,.038,.021,0.][mini(end,3)]
				var q:=sections[j]
				var corner:float=absf(f-.5)*2.
				var heel:float=crown[j]*(.025+.084*corner*corner+.044*tall*(f-.5))
				depth+=.002*crown[j]
				var x:=q.x-depth*q.z
				var radius:=q.y-depth*q.w
				var phase:float=lerpf(w+heel,1.-w-heel,f)*(.824 if row else .76)+shift[j].x
				phase+=shift[j].y*maxf(.0,1.-pow(2.*absf(f-.5),1.4))
				var shade_depth:=minf(.53,depth*(55. if k==6 or k==7 else 22.))
				shade.append(dye.darkened(shade_depth))
				return _tire_point(x,radius,TAU*(i+phase)/16.),"433e3b",RUBBER,false)
			for k in shade.size():
				rubber[2][offset+k]=shade[k]
	# Raised indicators span both drainage channels below the runners.
	for side:float in [-1.,1.]:
		for i in 4:
			_grid(3,1,func(u,v):
				var a:float=(i*4.+.129+.078*u)*TAU/16.
				var r:float=.31+.0078*sin(u*PI)
				return _tire_point(side*.044+.013*(v-.5),r,a),"2b2826",RUBBER,false)


func _mould_mark(side:int,line:Array,offset:float,pitch:float,dye:String,invert:bool)->void:
	for k in range(2,line.size(),2):
		var start:=Vector2(line[k-2],line[k-1])
		var end:=Vector2(line[k],line[k+1])
		var along:=(end-start).normalized()
		var across:=Vector2(along.y,-along.x)
		_grid(4,1,func(u,v):
			var p:Vector2=start.lerp(end,v)+along*(v-.5)*1.31+across*(u-.5)*1.9
			var a:float=-PI*.5-side*(offset+(p.x-3.)*pitch)
			var radius:float=.237+(p.y-4.5)*pitch*.227
			if invert:
				a=-a
				radius=.474-radius
			var relief:float=.0047*minf(1.,sin(PI*u)*1.55)
			var x:float=.183-.12*(radius-.219)+relief
			return _tire_point(side*x,radius,a),dye,RUBBER,false)


func _sidewall(side:int)->void:
	_turn_rim(side,[Vector2(.174,.204),Vector2(.183,.198),Vector2(.181,.189),
			Vector2(.174,.182)],"403b38",RUBBER,64)
	_turn_rim(side,[Vector2(.174,.263),Vector2(.182,.257),Vector2(.185,.24),
		Vector2(.186,.22),Vector2(.182,.211)],"383535",RUBBER,64)
	_turn_rim(side,[Vector2(.18,.209),Vector2(.185,.207),Vector2(.185,.203),
		Vector2(.181,.201)],"2c2927",RUBBER,64)
	_wheel_ring(side,.184,.214,.005,.003,"534e49",RUBBER)
	_wheel_ring(side,.180,.26,.004,.003,"56514d",RUBBER)
	_wheel_ring(-side,.182,.214,.011,.004,"443f3c",RUBBER)
	# Solid raised marks hug the casing. Set the secondary type facing
	# up at the bottom of the unloaded wheel.
	const GLYPHS:=[
		[[0,0,0,9,5,9,6,8,6,6,5,5,0,5]], # P
		[[0,0,3,9,6,0],[1,3,5,3]],
		[[0,0,0,9,5,9,6,8,6,6,5,5,0,5],[3,5,6,0]],
		[[0,0,0,9],[6,9,0,4],[2,6,6,0]],
		[[0,0,0,9,5,9,6,8,6,6,5,5,0,5],[5,5,6,4,6,1,5,0,0,0]],
		[[0,1,0,8,1,9,5,9,6,8,6,1,5,0,1,0,0,1]],
		[[0,9,0,1,1,0,5,0,6,1,6,9]],
		[[0,0,0,9,6,0,6,9]],
		[[0,0,0,9,4,9,6,7,6,2,4,0,0,0]]]
	for j in GLYPHS.size():
		for line in GLYPHS[j]:
			_mould_mark(side,line,(j-4.)*.152,.015,"b1a186",false)
	const RALLY:=[
		[[0,0,0,9,5,9,6,8,6,6,5,5,0,5],[3,5,6,0]],
		[[0,0,3,9,6,0],[1,3,5,3]],
		[[0,9,0,0,6,0]],[[0,9,0,0,6,0]],
		[[0,9,3,5,6,9],[3,5,3,0]]]
	for j in RALLY.size():
		for line in RALLY[j]:
			_mould_mark(side,line,(j-2.)*.131,.011,"807668",true)
	# Two low moulded flashes and tapered grip ribs above the bead.
	for sign_a:float in [-1.,1.]:
		for k in 3:
			var arrow:=[6,0,2,4.5,6,9] if sign_a>0. else [0,0,4,4.5,0,9]
			_mould_mark(side,arrow,sign_a*(.413+k*.093),.01,"756d60",true)
		for j in 29:
			_grid(2,1,func(u,v):
				var a:float=sign_a*1.56-PI*.5-side*((j-14.)*.055+.019*u+.038*v)
				var x:float=.184+.0041*sin(PI*u)-.0036*v
				return _tire_point(side*x,.225+.026*v,a),"4d4843",RUBBER,false)


# A forked pressed-metal spoke has real thickness. The edge rolls down
# into the barrel and both feet tuck under the hub's retaining flange.
func _spoke(side:int,a:float,fork:float)->void:
	const CROSS:=[Vector2(-1.,.44),Vector2(-.94,.79),Vector2(-.63,.99),
		Vector2(.63,.99),Vector2(.94,.79),Vector2(1.,.44),Vector2(.84,0.),Vector2(-.84,0.)]
	_grid(8,5,func(u,v):
		var q:Vector2=CROSS[roundi(8*u)%8]
		var flare:float=.125-.052*sin(PI*v)
		var center:float=.125+.164*pow(1.-v,1.43)
		var depth:float=.165+.026*v-.004*sin(PI*v)-.028*(1.-q.y)
		var angle:float=a+side*(fork*center+q.x*flare)
		return _tire_point(side*depth,.162-.091*v,angle),_red,ALLOY)
	# A pressed lip on the inner edge follows the changing spoke angle.
	_grid(2,5,func(u,v):
		var flare:float=.125-.052*sin(PI*v)
		var center:float=.125+.164*pow(1.-v,1.43)
		var depth:float=.165+.026*v-.004*sin(PI*v)+.0011*sin(PI*u)
		var angle:float=a+side*(fork*(center-.46*flare)+(u-.5)*.038)
		return _tire_point(side*depth,.162-.091*v,angle),"f7ca83",ALLOY,false)


func _machined_hub(side:int)->void:
	var out:=Vector3.RIGHT*side
	# Axle flange and dark inner return. The drum is recessed behind
	# the spokes and the brake rotor catches the light in the gaps.
	_tube(-out*.163,out*.078,.174,"302c2a")
	_turn_rim(-side,[Vector2(.153,.171),Vector2(.179,.165),Vector2(.181,.156),Vector2(.17,.147)],"b7a285",ALLOY,24)
	_tube(-out*.159,-out*.184,.119,"675144")
	_tube(-out*.179,-out*.191,.091,"322a28")
	_wheel_ring(-side,.185,.102,.011,.003,"bf9157")
	_turn_rim(side,[Vector2(.077,.145),Vector2(.108,.145),Vector2(.111,.142),Vector2(.111,.097),
			Vector2(.107,.095),Vector2(.109,.081)],"726860",ALLOY,48)
	_wheel_ring(side,.111,.132,.003,.001,"a39179")
	_wheel_ring(side,.111,.105,.002,.001,"574942")
	_turn_rim(side,[Vector2(.071,.175),Vector2(.164,.172),Vector2(.17,.154),
			Vector2(.158,.149),Vector2(.077,.149)],"74472a",ALLOY,48)
	# Spun and burnished outer lip, with an inset band of enamel.
	_turn_rim(side,[Vector2(.17,.176),Vector2(.186,.174),Vector2(.19,.171),
			Vector2(.191,.167),Vector2(.189,.165),Vector2(.187,.162),
			Vector2(.186,.157),Vector2(.183,.153),Vector2(.176,.152),Vector2(.158,.153)],
			"efc184",ALLOY,64)
	_turn_rim(side,[Vector2(.19,.166),Vector2(.19,.163),Vector2(.188,.16),
			Vector2(.185,.158)],_red,ALLOY,64)
	for k in 6:
		var a:=TAU*k/6.
		_spoke(side,a,-1.)
		_spoke(side,a,1.)
		# Washer, chamfered hex and the end of the steel stud.
		var pin:=_tire_point(0.,.061,a)
		_turn_rim(side,[Vector2(.19,.018),Vector2(.196,.017),Vector2(.197,.013),
				Vector2(.195,.009)],"302a27",ALLOY,12,pin)
		_turn_rim(side,[Vector2(.196,.014),Vector2(.197,.014),Vector2(.198,.01)],"bd995c",ALLOY,10,pin)
		_turn_rim(side,[Vector2(.197,.012),Vector2(.207,.012),
				Vector2(.21,.009),Vector2(.21,.005)],"f7d49d",ALLOY,6,pin)
		_turn_rim(side,[Vector2(.206,.0057),Vector2(.211,.0057),
				Vector2(.212,.004),Vector2(.212,0.)],"514638",ALLOY,8,pin)
		var rear:=_tire_point(0.,.131,a)
		_turn_rim(-side,[Vector2(.161,.012),Vector2(.17,.012),Vector2(.17,0.)],"bc966f",ALLOY,6,rear)
	_turn_rim(side,[Vector2(.078,.079),Vector2(.177,.086),Vector2(.19,.085),
			Vector2(.193,.081),Vector2(.194,.041),Vector2(.197,.035)],_red,ALLOY,48)
	_wheel_ring(side,.194,.081,.004,.0017,"e7b665")
	_turn_rim(side,[Vector2(.191,.044),Vector2(.201,.043),Vector2(.207,.039),
			Vector2(.207,.036),Vector2(.205,.034)],"f6daa2",ALLOY,40)
	_turn_rim(side,[Vector2(.203,.036),Vector2(.208,.032),Vector2(.209,.027),
			Vector2(.209,0.)],"255956",ALLOY,32)
	# The enamel horn-button motif repeats on the central dust cap.
	const MARK:=[Vector2(-.022,-.009),Vector2(-.008,.012),Vector2(.003,.001),
		Vector2(.011,.01),Vector2(.022,-.009)]
	for j in 4:
		var p:Vector2=MARK[j]
		var q:Vector2=MARK[j+1]
		_tube(Vector3(.209*side,p.y,-p.x*side),Vector3(.209*side,q.y,-q.x*side),.0028,"ffe2a4")
	# A valve sits in the clear opening at the mouth of a split spoke.
	var stem:=_tire_point(.163*side,.154,0.)
	var axis:=_tire_point(.8*side,-.6,0.)
	_tube(stem,stem+axis*.024,.013,"2e2623",ALLOY,.008)
	_tube(stem+axis*.022,stem+axis*.036,.006,"c88d4d")
	for j in 3:
		_tube(stem+axis*(.034+.004*j),stem+axis*(.038+.004*j),.009,"473a31",ALLOY,.007)


func _wheel(side:int) -> void:
	var cut_before:=_cut
	_cut=false
	# The recessed casing runs beneath every block, including the tips
	# on the two shoulders. Keep the outer diameter at 668 mm.
	var half:=PackedVector2Array([Vector2(.17,.168),Vector2(.176,.19),Vector2(.182,.207),
		Vector2(.184,.22),Vector2(.182,.243),Vector2(.177,.26),Vector2(.172,.272),
		Vector2(.164,.286),Vector2(.154,.298),Vector2(.14,.307),Vector2(.127,.311),
		Vector2(.11,.312),Vector2(.072,.313)])
	if _distant:
		half=PackedVector2Array([half[0],half[3],half[5],half[7],half[10]])
	_grid(24 if _distant else 64,half.size()*2-1,func(u,v):
		var j:=roundi(v*(half.size()*2-1))
		var p:=half[mini(j,half.size()*2-1-j)]
		return _tire_point(-p.x if j<half.size() else p.x,p.y,TAU*u),"33302f",RUBBER)
	if _hero:
		_crown()
		_sidewall(side)
		_machined_hub(side)
		_cut=cut_before
		return
	# Preserve the sweep and rounded return at racing distance with
	# simplified dies. No narrow sipes on distant rivals.
	for row:int in [-1,0,1]:
		for i in 16:
			_grid(3,4,func(u,v):
				var f:float=.5-.5*cos(PI*u)
				var g:float=.5-.5*cos(PI*v)
				var t:float=1.-g if row<0 else g
				var station:float=(g-.5)*.082 if row==0 else row*(.047+.16*t)
				var q:=_tread_section(station)
				var sweep:float=-.36-.078*cos(TAU*g) if row==0 else -.012+.34*t
				var a:float=TAU*(i+(.824 if row else .76)*f+sweep)/16.
				var depth:float=.026*(1.-minf(1.,minf(sin(PI*u),sin(PI*v))*1.5))
				return _tire_point(q.x-depth*q.z,q.y-depth*q.w,a),"454240" if row else "484542",RUBBER,false)
	# Recessed backplate, colored wheel center, annular beads and dish.
	_tube(Vector3(-.172,0,0),Vector3(.172,0,0),.175,"625047")
	var out:=Vector3.RIGHT*side
	_tube(out*.166,out*.18,.155,"48352e")
	_tube(out*.18,out*.185,.123,_red)
	_wheel_ring(side,.169,.168,.029,.017,"eab370")
	_wheel_ring(side,.183,.228,.019,.003,"4c4441",RUBBER)
	_wheel_ring(side,.173,.270,.014,.004,"5e5147",RUBBER)
	_wheel_ring(-side,.166,.162,.026,.016,"b99a76")
	_wheel_ring(-side,.18,.209,.017,.005,"443f3c",RUBBER)
	_tube(-out*.163,-out*.187,.115,"795d48")
	_tube(-out*.176,-out*.191,.091,"352e2c")
	_cut=cut_before
	for k in 6:
		var pin:=_tire_point(.18*side,.116,TAU*k/6.)
		var bolt:=_tire_point(.194*side,.064,TAU*(k+.5)/6.)
		_tube(pin,pin+out*.009,.025,"352c29")
		_tube(bolt,bolt+out*.014,.012,"f2b75e")
	_tube(out*.181,out*.199,.081,"a17050",ALLOY,.076)
	_tube(out*.196,out*.208,.05,"f5c775",ALLOY,.043)
	_tube(out*.203,out*.219,.031,"774229",ALLOY,.023)

func _jacket_back(theta: float, h: float, margin := .005) -> Vector3:
	var rad := sqrt(1.-pow((h-.19)/.311,2))
	return Vector3(((.341 if _rival==Cast.GUS else .31)*rad+margin)*sin(theta),h,(.253*rad+margin)*cos(theta))


func _jacket() -> void:
	_ball(Vector3(0,.19,0),Vector3(.341 if _rival==Cast.GUS else .31,.311,.253),_coat,3)
	_rim(Vector3(0,.117,0),Vector3(.289,0,.236),.021,"284a47",3)
	# Two saddle-stitched shoulder seams, a back yoke, and a center panel.
	if not _distant:
		var steps := 26
		for i in steps:
			var a := (i*1./steps-.5)*2.7
			var b := a+2.7/steps
			var c := .286+.019*cos(2.4*a)
			var d := .286+.019*cos(2.4*b)
			_tube(_jacket_back(a,c),_jacket_back(b,d),.0075,"274640",3)
			_tube(_jacket_back(a,c,.012),_jacket_back(lerpf(a,b,.64),lerpf(c,d,.64),.012),.0038,"f0bc73",3)
		for a in [-.768,0.,.768]:
			for i in 10:
				var h:=.108+i*.024
				_tube(_jacket_back(a,h),_jacket_back(a,h+.024),.006,"29413c",3)
				_tube(_jacket_back(a,h,.012),_jacket_back(a,h+.014,.012),.0039,"edb470",3)
		for side in [-1.,1.]:
			var offset: float = .47*side
			_tube(_jacket_back(offset,.258),_jacket_back(offset,.325),.014,"ce8c4d",3)
			_ball(_jacket_back(offset,.291,.021),Vector3.ONE*.008,"ffe190",ALLOY)
	if _distant:
		for q in 10:
			var a:float=q*.22-1.1
			_tube(_jacket_back(a,.284,.014),_jacket_back(a+.22,.284,.014),.012,"4e3429",3)
		for side in [-1.,1.]:
			_ball(_jacket_back(.62*side,.277,.021),Vector3.ONE*.021,"ffcd6a",ALLOY)
	_travel.coat()
	_commit(_driver)
	_tiller=_part(_body,"Steering",Vector3.ZERO)
	_begin()
	var wheel_center:=GRIP
	var wheel_basis:=Basis(Vector3.RIGHT,.982)
	_rim(wheel_center,Vector3(.238,0,.238),.029,"482826",SOFT,wheel_basis)
	_tube(wheel_center,wheel_center-STEERING_AXIS*.25,.035,STEEL)
	_tube(wheel_center,wheel_center+Vector3(0,.021,.035),.061,"e29c4e")
	for spoke in 3:
		var a := TAU*float(spoke)/3.
		_tube(wheel_center,wheel_center+wheel_basis*Vector3(.221*sin(a),0,.221*cos(a)),.016,"ad7c48")
	if _hero:
		# Turned horn button, enamel mountain inlay, and a stitched hide grip.
		var center:=wheel_center+STEERING_AXIS*.041
		_tube(center-STEERING_AXIS*.004,center+STEERING_AXIS*.009,.055,"ffce76",ALLOY,.051)
		_tube(center+STEERING_AXIS*.009,center+STEERING_AXIS*.013,.044,"1b5555",PAINT,.042)
		var p:=center+STEERING_AXIS*.013
		var ridge:=[Vector2(-.032,.012),Vector2(-.013,-.013),Vector2(-.003,.001),Vector2(.012,-.02),Vector2(.033,.012)]
		for j in range(1,ridge.size()):
			var a:Vector2=ridge[j-1]
			var b:Vector2=ridge[j]
			_tube(p+wheel_basis*Vector3(a.x,0.,a.y),p+wheel_basis*Vector3(b.x,0.,b.y),.0044,CREAM,ALLOY)
		for k in 44:
			var a:=TAU*(k+.15)/44.
			var b:=TAU*(k+.72)/44.
			var m:=wheel_center+STEERING_AXIS*.027
			_tube(m+wheel_basis*Vector3(.236*sin(a),0.,.236*cos(a)),m+wheel_basis*Vector3(.236*sin(b),0.,.236*cos(b)),.0034,"d48a56",SOFT)
		for k in 3:
			var r:=TAU*k/3.
			var joint:=Vector3(sin(r),0.,cos(r))
			_tube(wheel_center+wheel_basis*(joint*.184),wheel_center+wheel_basis*(joint*.224),.019,GOLD,ALLOY,.022)
	_commit(_tiller)
	for x in [-1.,1.]:
		var sleeve:=_part(_body,"Sleeve",Vector3.ZERO)
		_arms.append(sleeve)
		_begin()
		var glove := Vector3(.235*x,.255,-.504)
		var shoulder := Vector3(.246*x,.249,-.026)
		var elbow := Vector3(.346*x,.175,-.242)
		var sleeve_axis := Basis(Quaternion(Vector3.UP,(glove-elbow).normalized()))
		_ball(shoulder,Vector3(.124,.125,.127),_coat,3)
		_ball(Vector3(.307*x,.225,-.134),Vector3(.119,.124,.194),_coat,3,Basis(Vector3.UP,-x*.45))
		_ball(elbow,Vector3(.122,.123,.121),_coat,3)
		_tube(elbow,glove,.114,_coat,3,.081)
		for i in 3:
			var rolled:=elbow.lerp(glove,.338+i*.12)
			_rim(rolled,Vector3(.089,0,.089),.018,Color(_coat).lightened(.143).to_html(false),3,sleeve_axis)
		if not _distant:
			var start:=shoulder+Vector3(.021*x,.039,.112)
			var end:=elbow+Vector3(.115*x,.028,.021)
			for i in 12:
				var a:=float(i)/12.
				var b:=float(i+1)/12.
				var p:=start.lerp(end,a)+Vector3(sin(PI*a)*.063*x,0,sin(PI*a)*.029)
				var q:=start.lerp(end,b)+Vector3(sin(PI*b)*.063*x,0,sin(PI*b)*.029)
				_tube(p,p.lerp(q,.67),.0048,"ffca7d",3)
			_ball(Vector3(.423*x,.224,-.155),Vector3(.013,.058,.056),"d48e46",3)
			_ball(Vector3(.430*x,.226,-.155),Vector3(.010,.044,.043),"173c3b",3)
			_tube(Vector3(.441*x,.211,-.179),Vector3(.441*x,.249,-.158),.007,"ffecb3",3)
			_tube(Vector3(.441*x,.249,-.158),Vector3(.441*x,.211,-.132),.007,"ffecb3",3)
		_ball(glove,Vector3(.099,.105,.116)*(1.22 if _rival==Cast.GUS else 1.),_glove,5)
		_ball(glove+Vector3(-x*.071,.061,.044),Vector3(.042,.052,.043),_glove,5)
		for k in 3:
			_ball(glove+Vector3((.047-k*.039)*x,.044,-.072),Vector3(.036,.044,.052),_glove,5)
		_travel.sleeve(x)
		_commit(sleeve)
	_begin()
	# A deep loop of wool around the collar, built from several thick yarns.
	_ball(Vector3(0,.404,0),Vector3(.303,.078,.269),_silk,3,Basis(Vector3.FORWARD,.082))
	for i in (3 if _distant else 7):
		var y := (i-1.)/2. if _distant else (i-3.)/6.
		var thickness:=.03 if _distant else .016
		var radius:=.296-.041*y*y
		_rim(Vector3(0,.411+y*.102,0),Vector3(radius,0,radius-.032),thickness,_silk,3,Basis(Vector3.FORWARD,.084*cos(y*4.)))
	_ball(Vector3(-.162,.425,.185),Vector3(.107,.086,.088),_silk,3)


func _knit_point(u:float,s:float)->Vector3:
	# A plump rounded rectangular section. The two faces meet at the
	# rolled edges, so wind can never pull the backing apart into threads.
	var a:=u*TAU
	var hem:=1.-.12*smoothstep(.82,.937,s)
	var x:=signf(sin(a))*pow(absf(sin(a)),.62)*.023
	var y:=-signf(cos(a))*pow(absf(cos(a)),.62)*.074
	return Vector3(x*hem,y,s)


func _scarf(tail:int)->void:
	var material:ShaderMaterial=_mats[4].duplicate()
	material.set_shader_parameter("shorter",float(tail))
	material.set_shader_parameter("scarf_rise",.225 if _rival in [Cast.RIFF,Cast.SCOUT] else 0.)
	_mats[4]=material
	_ribbons.append(material)
	_begin()
	var steps:=26 if _distant else 44
	var sides:=12 if _distant else 16
	var color:=Color(_silk).darkened(.085*tail).to_html(false)
	_grid(sides,steps,func(u,v):return _knit_point(u,v*.925),color,4)
	_grid(sides,2,func(u,v):
		var p:=_knit_point(u,.925)
		return Vector3(p.x*(1.-v),p.y*(1.-v),.925+.011*v),color,4)
	for side in [-1.,1.]:
		_grid(7,steps,func(u,v):
			return Vector3(.013*sin(TAU*u),side*.070-.012*cos(TAU*u),.926*v),color,4)
	# Four broad, scalloped fringe tabs, each tucked into the same hem.
	for k in 4:
		var reach:=.091+.026*cos(4.7*k+tail)
		var y:float=(k-1.5)*.036
		_grid(8,7,func(u,v):
			var r:float=.019*sqrt(maxf(.001,1.-v*v*v))
			return Vector3(sin(TAU*u)*r+.004*v*sin(k+v*5.),y*(1.+v*.113)-cos(TAU*u)*r,.904+reach*v),color,4)
	_commit(_driver)


func _helmet_point(u: float,v: float, extra := 0.) -> Vector3:
	var theta:=u*TAU
	var start: float = -.282+.37*smoothstep(-.33,1.,-cos(theta))
	var b:=lerpf(start,1.5699,v)
	# Tiny uneven cuts in hand-planed wood.
	var chip:=.0007*sin(theta*7.+v*31.)*cos(theta*14.-v*13.)
	var r: float=(.329+extra+chip)*cos(b)
	return Vector3(r*sin(theta),.069+(.272+extra)*sin(b),r*cos(theta)*1.015)


func _strap(u: float,v: float, lift:=0.) -> Vector3:
	return _helmet_point(u,.040+v*.128,.008+lift)


func _pilot() -> void:
	_grid(96 if _hero else _n, 28 if _hero else 9,func(u,v): return _helmet_point(u,v),CREAM,PAINT)
	# Painted vermilion stripe over the crown and fine contrasting edges.
	for end in [0,1]:
		var u0:=float(end)*.50

		_grid(8,_n+2,func(u,v):
			var half_span:=minf(.2499,.0375/maxf(.012,cos(v*PI*.5)))
			var u1:float = u0+(u*2.-1.)*half_span
			return _helmet_point(u1,v,.0055),_red,PAINT,false)
		if _hero:
			for side in [-1.,1.]:
				_grid(2,24,func(u,v):
					var h:float=v*.844
					var angle:float=(.0445+.005*(u-.5)*side)/cos(h*PI*.5)
					return _helmet_point(u0+side*angle,h,.0055),"ad6433",PAINT,false)
	_grid(_n*2,2,func(u,v): return _helmet_point(u,(v-.51)*.028,.0078),"d09a64",PAINT)
	_grid(_n*2,3,func(u,v): return _strap(u,v),"703516",SOFT)
	for edge in [0.,.93]:
		_grid(_n*2,1,func(u,v):return _strap(u,edge+v*.068,.003),"b8793f",SOFT)
	if not _distant:
		for k in (range(-36,36) if _hero else range(-18,19)):
			var u:float=k/72.
			for edge in [.16,.79]:
				_tube(_strap(u,edge,.004),_strap(u+.007,edge,.004),.00184,"f6bb64",3)
		if _hero:
			for side:float in [-1.,1.]:
				for j in 2:
					var stud:=_strap(.5+side*(.093+.019*j),.5,.005)
					_ball(stud,Vector3.ONE*.0084,"edb45d",ALLOY)
		for k in [-3,-2,-1,1,2,3]:
			var u: float=k*.064
			_ball(_strap(u,.51,.005),Vector3.ONE*.0116,"f4b952",ALLOY)
	for side in [-1.,1.]:
		for edge in [0.,1.]:
			_tube(_strap(0,edge,.012),_strap(side*.026,edge,.012),.0086,"eeaf52")
		_tube(_strap(side*.026,-.018,.012),_strap(side*.026,1.018,.012),.0086,"ffcb65")
	_tube(_strap(-.026,.5,.013),_strap(.006,.5,.013),.005,"ffcd6a")
