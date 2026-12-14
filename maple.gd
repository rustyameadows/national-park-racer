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
uniform float stream;
uniform float lift;
uniform float brake;
uniform vec2 gaze;
uniform vec2 iris;
instance uniform float eye_side = 0.;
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
		float side=clamp(x/.159,0.,1.);
		float target=.334-.020*pow(side,5.);
		vec3 rounded=normalize(vec3(.63*sign(pos.x)*pow(side,4.),pos.yz/radius));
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
			// Pigmented iris set into a convex enamel surface. The gaze moves
			// under the lids, without sliding the eye over the sculpted cheek.
			vec2 local=pos.xy/vec2(.083,.077);
			vec2 q=local-gaze+vec2(.118*eye_side,.016);
			float r=length(q);
			float soft=clamp(fwidth(r),.021,.127);
			float edge=smoothstep(iris.x-.124,iris.x,r);
			float spokes=sin(22.*atan(q.y,q.x+.000001)+9.*r);
			vec3 hue=mix(paint*.59,paint*1.23,clamp(.41-q.y,0.,1.));
			hue+=vec3(.056,.038,.013)*spokes*detail;
			hue=mix(hue,vec3(.142,.079,.068),edge);
			float pupil=length(q*vec2(iris.y,1.));
			hue=mix(vec3(.096,.062,.075),hue,smoothstep(.41-soft,.43+soft,pupil));
			vec3 sclera=mix(vec3(1.,.968,.82),vec3(.71,.58,.46),smoothstep(.04,.77,local.y));
			c=mix(hue,sclera,smoothstep(iris.x-soft,iris.x+soft,r));
			float shine=1.-smoothstep(.108,.158+soft*.38,length(q-vec2(.143,.217)));
			shine+=1.-smoothstep(.037,.082+soft*.25,length(q+vec2(.151,.117)));
			c=mix(c,vec3(1.,.98,.94),shine);
			EMISSION=vec3(.69,.63,.48)*shine;
			rough=.227;
			glint=.37;
			CLEARCOAT=.31;
			CLEARCOAT_ROUGHNESS=.143;
		} else {
			rough=.24;
		}
		c=mix(c,vec3(1.,.85,.68),fres*(surface==5?.07:.10));
	}
	if(!OUTPUT_IS_SRGB)c=pow(max(c,vec3(0.)),vec3(2.2));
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

	for k in FINISHES:
		var m := ShaderMaterial.new()
		m.shader = _finish
		m.set_shader_parameter("surface",k)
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
		mesh.surface_set_material(mesh.get_surface_count() - 1, _mats[i])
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
	# these shared normals. Only the leather edges stay hard-cut.
	var faceted:=_cut and finish==SOFT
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
	_grid(_n*2,6,func(u,v):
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
	if _hero:
		# Upholstered ribs sit below the jacket and stop short of the column.
		for i in range(-3,4):
			_ball(Vector3(.076*i,.496,.079),Vector3(.047,.034,.261-.011*i*i),"ad5d33",SOFT)
		for s:float in [-1.,1.]:
			var dial:=Vector3(.117*s,.719,-.513)
			var front:=Vector3(0,.478,.878).normalized()
			var mount:=Basis(Quaternion(Vector3.UP,front))
			_tube(dial-front*.124,dial,.063,"633c30",ALLOY,.071)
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
		# Piping follows the inner seat ellipse. Fixed studs stay on the lip.
		for k in 46:
			var a:=TAU*(k+.22)/46.
			var b:=TAU*(k+.75)/46.
			var seat:=Vector3(0,.687,-.056)
			_tube(seat+Vector3(.426*sin(a),0,.484*cos(a)),seat+Vector3(.426*sin(b),0,.484*cos(b)),.0027,"ffcd90",3)
	# Column ferrule sits on the dashboard, mounted to the sprung shell.
	var grip:=DRIVER_SEAT+GRIP
	_tube(grip-STEERING_AXIS*.423,grip-STEERING_AXIS*.178,.085,"532b1d",SOFT,.048)
	_tube(grip-STEERING_AXIS*.239,grip-STEERING_AXIS*.214,.065,GOLD,ALLOY,.057)


func _shell() -> void:
	_grid(_n*2,_n,func(u,v):return _recess(_cover(u,v)),_red,PAINT)
	_grid(_n*2 if _hero else _n,_n if _hero else int(_n*.5),func(u,v):
		var a:float=(v-.5)*(PI-.002)
		var z:float=-.425+.823*cos(TAU*u)*cos(a)
		var width:float=.48-.055*smoothstep(.248,.47,-z)
		return _recess(Vector3(width*sin(TAU*u)*cos(a),.412+.255*sin(a),z)),_red,PAINT)
	_cockpit()
	if _hero:
		for k in 11:
			var a := float(k)*.35-1.75
			_ball(Vector3(.414*sin(a),.682,-.056-.457*cos(a)),Vector3.ONE*.012,GOLD,ALLOY)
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
			return _badge(-.067+.183*h+sin(TAU*u)*(.028+.034*v),h+.009,.008),DARK,SOFT)
		_grid(8,2,func(u,v): return _badge(.012+.123*u+.009*v,.063+.034*v,.008),DARK,SOFT,false)
		_grid(4,10,func(u,v): return _badge(.001+.039*u+.093*v,-.079+.149*v,.008),DARK,SOFT,false)
		# Oval radiator and crosshatched louvers.
		_grid(40,4,func(u,v):
			return _badge(.150*sin(TAU*u)*v,.029*cos(TAU*u)*v+.211,.012),"1c1615",SOFT)
		_grid(40,4,func(u,v):
			return _badge((.142+.015*v)*sin(TAU*u),(.025+.009*v)*cos(TAU*u)+.211,.022),"eca363",ALLOY)
		for i in range(-5,6):
			var x := i*.023
			var h := .026*sqrt(1.-pow(x/.134,2))
			for d in [-1.,1.]:
				_tube(_badge(x-.012*d,.211-h,.019),_badge(x+.012*d,.211+h,.019),.0029,"906956")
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
		_ball(face,Vector3(.064,.064,.051),"a11411",BRAKE_GLASS,tilt)
		_ball(face+outward*.042,Vector3(.043,.043,.022),"f93922",BRAKE_GLASS,tilt)
		if _hero:
			_rim(face+outward*.005,Vector3(.067,0,.067),.007,"f2c06b",ALLOY,Basis(Quaternion(Vector3.UP,outward)))
			_ball(face+tilt*Vector3(.014,.028,.057),Vector3(.016,.008,.006),"ffd496",6,tilt)
		# Paired extractor vents and the ribbed rocker covers just aft
		# of the seat. Brass lips catch the light over the dark slots.
		for j in 3:
			var vent_y:=.09+.043*j
			var mid_x:float=(.299-.013*j)*i
			_grid(6,2,func(u,v):
				return _badge(mid_x+(u-.5)*.113,vent_y+(v-.5)*.024,.009),"4a2921",SOFT,false)
			var lip:=_badge(mid_x,vent_y+.014,.014)
			for s in [-1.,1.]:
				_tube(lip,_badge(mid_x+.06*s,vent_y+.013,.014),.009,"c8793f")
		var cast:=Vector3(.181*i,.684,.711)
		_ball(cast,Vector3(.104,.059,.185),"4e3f38",ALLOY,Basis(Vector3.RIGHT,.23))
		for j in 5:
			var rib:=cast+Vector3(0,.051-.011*(j-2),.048*(j-2))
			_tube(rib-Vector3.RIGHT*.076,rib+Vector3.RIGHT*.076,.012,"c08a54")

		_tube(Vector3(0,.238,1.131),Vector3(.308*i,.238,1.026),.021,"cc8a4b")
		_tube(Vector3(.308*i,.238,1.026),Vector3(.439*i,.25,.827),.021,"cc8a4b")
		if _rival not in [Cast.GUS,Cast.KIP]:
			# Recess the fluted glass in the lip instead of balancing
			# another sphere on top of a sphere.
			var front:=Vector3(.267*i,.436,-1.062)
			_ball(front,Vector3(.122,.122,.123),"b97734",ALLOY)
			var lens:=front+Vector3(.011*i,.003,-.094)
			_ball(lens,Vector3(.099,.099,.057),"ffdb89",6)
			_tube(Vector3(0,.254,-1.245),Vector3(.31*i,.254,-1.14),.023,STEEL)
			if _hero:
				_rim(lens+Vector3.FORWARD*.014,Vector3(.098,0,.098),.012,GOLD,ALLOY,Basis(Vector3.RIGHT,PI*.5))
				for j in range(-2,3):
					var x:=.031*j
					var y:=.068*sqrt(1.-x*x/.0081)
					for sign_y in [-1.,1.]:
						var p:=lens+Vector3(x,0.,-.057*sqrt(1.-x*x/.0098))
						var q:=lens+Vector3(x,y*sign_y,-.057*sqrt(1.-(x*x+y*y)/.0098))
						_tube(p,q,.004,"fff2b2",6)
				_rim(lens+Vector3.FORWARD*.025,Vector3(.089,0,.089),.004,"784f31",ALLOY,Basis(Vector3.RIGHT,PI*.5))
				for k in 4:
					var a:=k*PI*.5+.785
					var stud:=lens+Vector3(.098*sin(a),.098*cos(a),-.025)
					_tube(stud,stud+Vector3.FORWARD*.004,.006,"bd7539",ALLOY,.005)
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
			for k in 6:
				var z: float = -.737 + .051*k
				_ball(Vector3(i*(.358+.0087*k),.505,z),Vector3(.026,.067,.014),"4e2824",SOFT,Basis(Vector3.RIGHT,.25))
			for k in 12:
				var z := -.612+k*.099
				_ball(Vector3(i*(.381+.005*k),.314,z),Vector3.ONE*.014,"dfbf7c",ALLOY)
	if _rival not in [Cast.GUS,Cast.KIP]:
		_tube(Vector3(0,.376,-1.17),Vector3(0,.376,-1.255),.144,"281e18",SOFT)
		_rim(Vector3(0,.376,-1.256),Vector3(.143,0,.143),.019,"d8b884",ALLOY,Basis(Vector3.RIGHT,PI*.5))
		if not _distant:
			for i in range(-4,5):
				var x:=i*.029
				var h:=sqrt(.143*.143-x*x)
				_tube(Vector3(x,.376-h,-1.258),Vector3(x,.376+h,-1.258),.01,"ba8248")
	# A genuine recessed bore, rolled lip and warm brass clamp.
	for x in [-.302,-.164]:
		var tail:=Vector3(x,.268,1.221)
		_tube(Vector3(x,.249,.691),tail-Vector3.BACK*.092,.058,"685149")
		_tube(tail-Vector3.BACK*.234,tail-Vector3.BACK*.099,.062,"a18a71")
		_tube(tail-Vector3.BACK*.132,tail-Vector3.BACK*.103,.065,"d49046")
		_tube(tail-Vector3.BACK*.104,tail-Vector3.BACK*.085,.063,"4b3530")
		_grid(14 if _distant else 24,3,func(u,v):
			var p:Vector3=tail+Vector3(sin(TAU*u)*.061,cos(TAU*u)*.061,-.118+.123*v)
			return p,"d6cbbe",ALLOY)
		_grid(14 if _distant else 24,2,func(u,v):
			return tail+Vector3(sin(TAU*u)*.049,cos(TAU*u)*.049,.006-.078*v),"0e0908",SOFT)
		_tube(tail-Vector3.BACK*.079,tail-Vector3.BACK*.068,.051,"060407",SOFT)
		_rim(tail+Vector3.BACK*.005,Vector3(.056,0,.056),.010,"fff4e1",ALLOY,Basis(Vector3.RIGHT,PI*.5))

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
	_grid(22 if _distant else 32,2,func(u,v):
		return _tire_point(side*(x+outset*sin(PI*v)),r+(0.5-v)*w*side,TAU*u),c,m)


# Turn a profile around a wheel's axle. Each point gives outward distance
# and radius. Reverse winding with the wheel, including the return lips.
func _turn_rim(side:int,profile:Array,tint:String,finish:int=ALLOY,segments:int=40,center:=Vector3.ZERO)->void:
	_grid(segments,profile.size()-1,func(u,v):
		var p:Vector2=profile[roundi(v*(profile.size()-1))]
		return center+_tire_point(p.x*side,p.y,TAU*u*side),tint,finish)


func _crown()->void:
	# Rounded dies, with a chamfered shoulder and a slightly lower edge on
	# all four sides. Each top is a fan with its own full-height contact.
	# Same sweep and pitch as the analytic shutter filter in the shader.
	const DIE:=[Vector2(.105,0),Vector2(.895,0),
			Vector2(1,.105),Vector2(1,.5),Vector2(1,.895),
			Vector2(.895,1),Vector2(.105,1),
			Vector2(0,.895),Vector2(0,.5),Vector2(0,.105)]
	var rubber:Array=_geo[RUBBER]
	for row in [-1,0,1]:
		for i in 16:
			var origin:int=rubber[0].size()
			var tint:=Color("514b45" if row else "544e49").darkened(.028*(1.+cos(i*1.93+row)))
			_grid(10,3,func(u,v):
				var layer:=roundi(v*3.)
				var p:Vector2=DIE[roundi(u*10.)%10]
				var uv:=p.lerp(Vector2(.5,.5),[0.,.076,.19,1.][layer])
				var x:float=row*.103+(uv.y-.5)*(.083 if row==0 else .111)
				var sweep:float=.37*absf(x)/.16-.115 if row else -.36-.078*cos(TAU*uv.y)
				var a:float=TAU*(i+(.824 if row else .76)*uv.x+sweep)/16.
				var height:float=.334-.02*pow(absf(x)/.159,5.)-[.031,.0055,.0006,.0][layer]
				return _tire_point(x,height,a),"504944",RUBBER)
			# The recessed edge stays dark even under a bright sky.
			for k in 44:
				rubber[2][origin+k]=tint.darkened([.37,.164,.012,0.][k/11])


func _sidewall(side:int)->void:
	# Reinforced bead, moulding lines, and shoulder lugs. All relief stays
	# well below the contact radius; the casing and marks deform together.
	_turn_rim(side,[Vector2(.174,.204),Vector2(.183,.198),Vector2(.181,.189),Vector2(.174,.182)],"403b38",RUBBER,32)
	_wheel_ring(side,.183,.213,.006,.003,"554e49",RUBBER)
	_wheel_ring(side,.178,.264,.006,.003,"504944",RUBBER)
	_wheel_ring(-side,.182,.214,.011,.004,"443f3c",RUBBER)
	for k in 32:
		_grid(2,1,func(u,v):
			var x:float=.177-.011*v+.004*sin(PI*u)
			var a:float=TAU*k/32.+.068*u+.054*v
			return _tire_point(x*side,.269+.017*v,a*-side),"4a4542",RUBBER,false)
	# Small relief lettering from the mould. Lay every stroke along the
	# curved casing to prevent a decal sliding through it during rotation.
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
			for k in range(2,line.size(),2):
				var start:=Vector2(line[k-2],line[k-1])
				var end:=Vector2(line[k],line[k+1])
				var along:=(end-start).normalized()
				var across:=Vector2(along.y,-along.x)
				_grid(2,1,func(u,v):
					var p:Vector2=start.lerp(end,v)+along*(v-.5)*1.27+across*(u-.5)*1.83
					var a:float=-PI*.5-side*((j-4.)*.152+(p.x-3.)*.015)
					var x:float=minf(.186,.185-.00045*p.y+.002*sin(PI*u))
					return _tire_point(side*x,.222+.0034*p.y,a),"82796a",RUBBER,false)
	# Opposing rim flash and a row of shallow diagonal mould ribs.
	for j in 20:
		_grid(2,1,func(u,v):
			var a:float=PI*.5-side*((j-9.5)*.064+.02*u+.054*v)
			return _tire_point(side*(.184+.002*sin(PI*u)-.004*v),.224+.028*v,a),"514a45",RUBBER,false)


func _machined_hub(side:int)->void:
	# A dished six-spoke center. The drum behind the cutouts and the
	# axle-side plate sit at separate depths so each opening has parallax.
	var out:=Vector3.RIGHT*side
	_tube(-out*.163,out*.145,.172,"352c29")
	_turn_rim(-side,[Vector2(.153,.171),Vector2(.179,.165),Vector2(.181,.156),Vector2(.17,.147)],"b7a285",ALLOY,22)
	_tube(-out*.159,-out*.184,.119,"675144")
	_tube(-out*.179,-out*.191,.091,"322a28")
	_wheel_ring(-side,.185,.102,.011,.003,"bf9157")
	_turn_rim(side,[Vector2(.141,.175),Vector2(.174,.174),Vector2(.187,.17),
			Vector2(.189,.162),Vector2(.181,.155),Vector2(.155,.152),Vector2(.141,.144)],"ebb975",ALLOY,32)
	_wheel_ring(side,.188,.168,.005,.003,"ffdf99")
	_wheel_ring(side,.146,.117,.024,.002,"72645b")
	for k in 6:
		var a:=TAU*k/6.
		_grid(6,3,func(u,v):
			var f:=absf(u-.5)*2.
			var r:float=.161-.099*v
			var angle:float=a+(u-.5)*side*(.392+.354*v+.164*pow(2.*v-1.,2.))
			var x:float=.168+.028*v+.005*sin(PI*v)-.024*pow(f,6.)
			return _tire_point(side*x,r,angle),_red,ALLOY,false)
		_grid(2,3,func(u,v):
			var x:float=.169+.028*v+.005*sin(PI*v)+.003*sin(PI*u)
			return _tire_point(side*x,.155-.086*v,a+side*(u-.5)*.088),"f7bc67",ALLOY,false)
		var pin:=_tire_point(0.,.064,a)
		# Countersunk washer, hex nut, and exposed steel stud.
		_turn_rim(side,[Vector2(.192,.02),Vector2(.199,.019),Vector2(.2,.009)],"44362d",ALLOY,8,pin)
		_turn_rim(side,[Vector2(.197,.014),Vector2(.209,.014),Vector2(.212,.011),Vector2(.212,.005)],"f6c576",ALLOY,6,pin)
		_tube(pin+out*.199,pin+out*.214,.006,"786454")
		var rear:=_tire_point(0.,.131,a)
		_turn_rim(-side,[Vector2(.161,.012),Vector2(.17,.012),Vector2(.17,0.)],"bc966f",ALLOY,6,rear)
	_turn_rim(side,[Vector2(.144,.078),Vector2(.19,.084),Vector2(.197,.078),
			Vector2(.198,.048),Vector2(.203,.042)],"bb8344",ALLOY,24)
	_turn_rim(side,[Vector2(.196,.049),Vector2(.207,.046),Vector2(.211,.037),
			Vector2(.207,.032)],"ffe3a0",ALLOY,20)
	_turn_rim(side,[Vector2(.206,.035),Vector2(.213,.03),Vector2(.217,.015),
			Vector2(.219,0.)],_red,ALLOY,16)
	# Rubber valve boot with a brass stem and knurled dust cover.
	var stem:=_tire_point(.171*side,.154,PI/6.)
	var axis:=_tire_point(.8*side,-.6,PI/6.)
	_tube(stem,stem+axis*.024,.013,"2e2623",ALLOY,.008)
	_tube(stem+axis*.022,stem+axis*.036,.006,"c88d4d")
	for j in 3:
		_tube(stem+axis*(.034+.004*j),stem+axis*(.038+.004*j),.009,"473a31",ALLOY,.007)


func _wheel(side:int) -> void:
	var cut_before:=_cut
	_cut=false
	# Rolled sidewall, cupped shoulders and recessed tread bed. The raised
	# blocks below are real mesh, full tire radius including them is .334.
	var profile:PackedVector2Array=PackedVector2Array([
		Vector2(-.168,.168),Vector2(-.176,.188),Vector2(-.184,.218),Vector2(-.183,.244),
		Vector2(-.174,.273),Vector2(-.16,.295),Vector2(-.146,.304),Vector2(-.118,.31),
		Vector2(-.088,.311),Vector2(.088,.311),Vector2(.118,.31),Vector2(.146,.304),
		Vector2(.16,.295),Vector2(.174,.273),Vector2(.183,.244),Vector2(.184,.218),
		Vector2(.176,.188),Vector2(.168,.168)])
	if _distant:
		profile=PackedVector2Array([profile[0],profile[2],profile[3],profile[5],profile[7],
			profile[10],profile[12],profile[14],profile[15],profile[17]])
	else:
		profile=PackedVector2Array([profile[0],profile[2],profile[3],profile[4],profile[5],profile[6],profile[8],
			profile[9],profile[11],profile[12],profile[13],profile[14],profile[15],profile[17]])
	_grid(24 if _distant else 40,profile.size()-1,func(u,v):
		var f:Vector2=profile[roundi(v*(profile.size()-1))]
		return _tire_point(f.x,f.y,TAU*u),"332f30",RUBBER)
	if _hero:
		_crown()
		_sidewall(side)
		_machined_hub(side)
		_cut=cut_before
		return
	# Three banks of staggered, swept chevrons with a deep groove between
	# them. The center bank bridges the gaps in the two shoulder banks.
	var counts:=16
	var steps:=3
	for row in [-1,0,1]:
		for i in counts:
			_grid(steps,steps,func(u,v):
				var f:float=.5-.5*cos(PI*u)
				var g:float=.5-.5*cos(PI*v)
				var x:float=row*.103+(g-.5)*(.083 if row==0 else .111)
				var sweep:float=(.37*absf(x)/.16-.115 if row else -.36-.078*cos(TAU*g))
				var a:float=TAU*(i+(.824 if row else .76)*f+sweep)/counts
				var bevel:float=minf(sin(PI*u),sin(PI*v))
				var crown:float=.306+.028*minf(1.,bevel*1.27)-.02*pow(absf(x)/.159,5.)
				return _tire_point(x,crown,a),"534b46" if row else "554e48",RUBBER,false)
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
	_tube(wheel_center,wheel_center-STEERING_AXIS*.394,.035,STEEL)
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
	var chip:=.0024*sin(theta*7.+v*31.)*cos(theta*14.-v*13.)
	var r: float=(.329+extra+chip)*cos(b)
	return Vector3(r*sin(theta),.069+(.272+extra)*sin(b),r*cos(theta)*1.015)


func _strap(u: float,v: float, lift:=0.) -> Vector3:
	return _helmet_point(u,.040+v*.128,.008+lift)


func _pilot() -> void:
	_grid(_n*2 if _hero else _n, maxi(6,int(_n*.51)),func(u,v): return _helmet_point(u,v),CREAM,PAINT)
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
		# Brass cap-mounted ear cups, open faces below.
		var center:=Vector3(.319*side,.068,-.066)
		var axis:=Basis(Vector3.FORWARD,PI*.5)
		_tube(center,center+Vector3.RIGHT*.028*side,.102,"704124")
		_rim(center+Vector3.RIGHT*.032*side,Vector3(.091,0,.091),.012,"f7bd5b",ALLOY,axis)
		_tube(center+Vector3.RIGHT*.028*side,center+Vector3.RIGHT*.044*side,.079,"d89744")
		_ball(center+Vector3.RIGHT*.044*side,Vector3(.021,.063,.063),"522b18",SOFT)
		_ball(center+Vector3.RIGHT*.064*side,Vector3(.006,.012,.012),GOLD,ALLOY)
	_tube(_strap(-.026,.5,.013),_strap(.006,.5,.013),.005,"ffcd6a")
