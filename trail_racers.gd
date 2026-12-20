extends RefCounted
## North American rally cast. Geometry is built in head-local coordinates,
## with the nose facing -Z. Moving components use their own hinges.
const NAMES := ["Maple","June","Gus","Pip","Vega","Dash","Fern","Riff","Mica","Kip","Scout","Rio"]
enum { MAPLE, JUNE, GUS, PIP, VEGA, DASH, FERN, RIFF, MICA, KIP, SCOUT, RIO }
# Car, face, jacket, scarf, belly, mane, gloves.
const TINTS := [
	["ba6436","211c1a","211c1a","d0974c","c57a3e","131216","21191a"],
	["ae6236","b86533","b9693b","a86e40","ffebc9","895033","c77b43"],
	["dd9957","765138","765138","af6435","a95430","513421","432521"],
	["cc7839","a96338","d75a29","ff702c","ffe6ba","663922","854726"],
	["23384c","232126","232126","d86029","433c43","151418","201c21"],
	["c94b2c","c77735","c77735","962c19","fff1ce","47241b","523023"],
	["b27740","d36728","d36728","fff0cf","fff1d1","46241e","39201c"],
	["cc4825","9f6540","9f6540","d95128","f6ddb7","2e1f1b","37221f"],
	["9fb765","929652","dbc299","cb6a3a","dacf85","4b4b28","969e56"],
	["cb5335","f5e7cd","f5e7cd","cb572f","fff3dc","bba685","352a25"],
	["8e4b36","bd723c","bd723c","832b45","ffeac7","4d291f","cd8146"],
	["d94b24","c76432","c76432","e96028","ffebc4","823823","f2d3a2"]
]
const SOFT:=1
const ALLOY:=2
const CLOTH:=3
const WOOD:=5
const GLASS:=6
const KERATIN:=15
const SKIN:=16
const INK:="241923"
const CREAM:="fff6cf"
const HONEY:="e6a149"
var c:Node3D
var id:int
var fur:String
var cream:String
var deep:String
const HEAD_Y:=[1.551,1.462,1.662,1.569,1.554,1.516,1.507,1.575,1.452,1.633,1.537,1.755]
const HEAD_SCALE:=[1.178,1.177,1.097,1.245,1.13,1.126,1.142,1.122,1.108,1.002,1.19,1.04]
const EYE_Y:=[1.60048,1.47848,1.69162,1.60137,1.63423,1.55091,1.52070,1.60642,1.48413,1.68510,1.59888,1.79972]
const EYE_Z:=[-.53803,-.35423,-.52457,-.51079,-.38916,-.36710,-.41385,-.39049,-.38637,-.35521,-.45777,-.20192]
var crests:Array[Node3D]=[]
var eyes_at:=Vector3.ZERO
var head_size:Vector3
const Muzzle=preload("trail_muzzle.gd")
const Flex=preload("trail_flex.gd")
var fabric:Array[MeshInstance3D]=[]
var _ear_clock:=-1.
var _bend:=Vector2.ZERO
var _spring:=Vector2.ZERO
var _roll:=Vector2.ZERO
var mouth:Muzzle
var snout:Vector4
var brim:Node3D
const SunHat=preload("trail_brim.gd")
var hat_motion:SunHat
var hat_cloth:MeshInstance3D
const Shade=preload("trail_shade.gd")
var shade:Shade
const Bill=preload("trail_bills.gd")
const Plumes=preload("trail_plumes.gd")
var beak:Bill
var lips:MeshInstance3D
var brows:Array[Node3D]=[]
var soft_ears:Array[Node3D]=[]
var beard:MeshInstance3D
var beard_time:=-1.
var beard_arc:=Vector2.ZERO
var beard_speed:=Vector2.ZERO
var beard_last:=Vector2.ZERO
# Individual resting tilt follows the brow, muzzle and balance of the hat.
const CHIN:=[.119,.078,.043,.118,.141,.061,.075,.084,.114,.124,.079,.087]
const REST_LID:=[.042,.059,.031,.085,.039,.017,.041,.064,.031,.082,.027,.049]
# Each row controls a single continuous head. Snout = width, height, lift
# in depth and vertical center. Eyes are solved on the same curved surface.
const SKULL:=[
	Vector3(.475,.396,.447),Vector3(.369,.304,.336),Vector3(.516,.489,.49),
	Vector3(.447,.338,.403),Vector3(.392,.346,.386),Vector3(.365,.335,.365),
	Vector3(.418,.292,.381),Vector3(.418,.342,.376),Vector3(.354,.289,.357),
	Vector3(.326,.335,.379),Vector3(.425,.355,.419),Vector3(.25,.226,.237)
]
const SNOUT:=[
	Vector4(.215,.201,.152,-.04),Vector4(.179,.165,.093,-.099),Vector4(.218,.19,.101,-.099),
	Vector4(.24,.183,.12,-.06),Vector4(.0,.0,.0,.0),Vector4(.169,.16,.148,-.092),
	Vector4(.163,.154,.151,-.069),Vector4(.179,.151,.141,-.069),Vector4(.301,.201,.092,-.05),
	Vector4(.192,.194,.14,-.057),Vector4(.198,.165,.111,-.103),Vector4(.0,.0,.0,.0)
]
# Eye separation from center, local height, diameter factor, socket angle.
const EYES:=[
	Vector4(.162,.042,.563,.302),Vector4(.18,.014,1.187,.433),Vector4(.167,.027,.68,.367),
	Vector4(.162,.026,.684,.375),Vector4(.159,.071,1.103,.424),Vector4(.171,.031,1.207,.525),
	Vector4(.162,.012,.967,.391),Vector4(.172,.028,1.01,.394),Vector4(.165,.029,.956,.469),
	Vector4(.148,.052,.735,.476),Vector4(.167,.052,1.246,.365),Vector4(.13,.043,1.297,.61)
]
# Lid arch, lower lid, cant, iris, iris dye, pupil.
const EXPRESSIONS:=[
	[1.069,1.06,-.038,.433,"452416",.866],
	[1.137,1.05,-.055,.896,"623019",.884],
	[1.293,1.21,.104,.336,"401e0f",.821],
	[1.097,.926,.012,1.102,"6b2c13",.871],
	[1.129,1.07,-.078,.584,"d07925",.796],
	[1.138,1.068,.055,.835,"a0451e",.836],
	[.971,.864,.048,.863,"783119",.718],
	[1.106,.926,.078,.78,"873d15",.799],
	[1.036,.938,-.028,.842,"49301b",.924],
	[.814,.731,-.122,.404,"983a16",.763],
	[1.096,1.06,.079,.946,"c76720",.784],
	[1.183,1.147,.015,.579,"cf7d12",.758]
]
# Neutral point of attention for each pair of eyes, in socket space.
# Convergence in each socket's rotated frame. The aperture already turns
# with the cheekbone. Add only the small inward bias visible through it.
const CONVERGENCE:=[.295,.109,.097,.081,.213,.142,.101,.109,.127,.119,.085,.243]

func _init(car:Node3D,number:int)->void:
	c=car
	id=number
	if id not in [VEGA,RIO]:mouth=Muzzle.new(id)
	fur=TINTS[id][1]
	cream=TINTS[id][4]
	deep=TINTS[id][5]

func ball(p:Vector3,r:Vector3,col:String,surface:=WOOD,rot:=Basis.IDENTITY)->void:
	if c._hero and r.length()>.143:
		var n:=44 if r.length()>.29 else 32
		c._grid(n,n/2,func(u,v):
			var angle:float=(v-.5)*(PI-.001)
			return p+rot*(r*Vector3(sin(TAU*u)*cos(angle),sin(angle),cos(TAU*u)*cos(angle))),
			col,surface)
	else:
		c._ball(p,r,col,surface,rot)

func taper(p:Vector3,q:Vector3,r:float,end:float,col:String,surface:=WOOD)->void:
	c._tube(p,q,r,col,surface,end)

func dot(p:Vector3,r:float,col:String,surface:=WOOD)->void:
	ball(p,Vector3.ONE*r,col,surface)

func tuft(p:Vector3,q:Vector3,r:float,col:String,ratio:=.79,surface:=WOOD)->void:
	var vec:=q-p
	var axes:=Basis(Quaternion(Vector3.UP,vec.normalized()))
	c._grid(9 if c._distant else 13,6,func(u,v):
		var radius:float=r*pow(maxf(.001,sin(pow(v,.71)*PI)),.653)
		return p+vec*v+axes*Vector3(sin(TAU*u)*radius,0.,cos(TAU*u)*radius*ratio),col,surface)

# Round, continuously tapered strokes for curved eyelids, smiles and
# feather cuts. A single sweep avoids a cap seam at every bend.
func _stroke(points:PackedVector3Array,r:float,col:String,material:int,thinning:=.8,rooted:=false)->void:
	var n:=points.size()-1
	var frames:Array[Basis]=[]
	for j in n+1:
		var tangent:=(points[mini(n,j+1)]-points[maxi(0,j-1)]).normalized()
		var x:=tangent.cross(Vector3.BACK).normalized()
		frames.append(Basis(x,tangent,x.cross(tangent)))
	c._grid(7 if c._hero else 5,n,func(u,v):
		var j:=roundi(n*v)
		var shape:=1.-thinning*pow(v,1.72) if rooted else 1.-thinning*pow(absf(2.*v-1.),5.)
		return points[j]+frames[j]*Vector3(sin(TAU*u),0.,cos(TAU*u))*r*shape,
		col,material)

func _width(t:float)->float:
	var v:=sqrt(maxf(.0,1.-t*t))
	if id==SCOUT:
		v*=.931+.236*exp(-pow((t+.384)*3.27,2.))
	elif id in [RIFF,FERN]:
		v*=.866+(.388 if id==RIFF else .352)*exp(-pow((t+.32)*3.28,2.))
	elif id==VEGA:
		v*=.982+.091*exp(-pow(2.6*(t+.396),2.))
	elif id in [PIP,JUNE,MAPLE,MICA]:
		v*=1.-(.097 if id==MAPLE else .115)*t+(.093 if id in [JUNE,PIP] else .039)*exp(-pow((t+.306)*3.87,2.))
	elif id in [DASH,KIP]:
		v*=1.+minf(0.,t)*.191
	return head_size.x*v

# The muzzle is part of the skull. Use the same falloff for the lip line,
# whisker roots, nose and gaze so a side view can't reveal floating details.
func _snout(x:float,y:float)->float:
	if snout.z==0.:return .0
	var dx:=x/snout.x
	var dy:=(y-snout.w)/snout.y
	var lift:=snout.z*exp(-1.86*(pow(absf(dx),2.42)+pow(absf(dy),2.14)))
	if id==MICA:
		# Twin nares are recessed into the surface, not glued to the snout.
		var dist:=Vector2((absf(x)-.042)/.0094,(y+.0027-.416*(absf(x)-.042))/.011).length()
		lift+=.0048*exp(-pow((dist-1.231)*2.8,2.))-.015*exp(-dist*dist)
	if id in [JUNE,SCOUT,RIFF,FERN,PIP]:
		var pad:=.058 if id==SCOUT else .041 if id==JUNE else .038
		var level:float=-.052 if id==PIP else -.111 if id in [JUNE,SCOUT] else -.089
		lift+=pad*exp(-pow((absf(x)-.059)/.061,2.)-pow((y-level)/.052,2.))
		lift+=.026*exp(-pow(x/.069,2.)-pow((y-level-.025)/.062,2.))
		# The whisker pad swells sideways into the full, low cheek.
		lift+=.038*exp(-pow((absf(x)-.195)/.117,2.)-pow((y+.125)/.073,2.))
	if id in [MAPLE,MICA,SCOUT,PIP,DASH,KIP]:
		lift+=.038*exp(-pow(absf(x)/.164,2.)-pow((y+.202)/.084,2.))
	# The jaw turns back under open mouths. Give the lower lip a padded
	# chin to rest on, particularly in profile and when seen from below.
	if wide_mouth() and y<.055:
		var jaw:Vector4
		match id:
			MAPLE:jaw=Vector4(.169,.117,.094,-.242)
			PIP:jaw=Vector4(.173,.081,.049,-.214)
			JUNE:jaw=Vector4(.136,.068,.044,-.157)
			RIFF:jaw=Vector4(.154,.079,.064,-.195)
		lift+=jaw.z*exp(-pow(x/jaw.x,2.)-pow((y-jaw.w)/jaw.y,2.))*(1.-smoothstep(-.047,.055,y))
	return lift

func _depth(x:float,y:float)->float:
	var t:=y/head_size.y
	var dx:=x/maxf(.001,_width(t))
	var f:=sqrt(maxf(0.,1.-dx*dx))
	return -head_size.z*sqrt(maxf(0.,1.-t*t))*f-_snout(x,y)*f*f

func _point(a:float,y:float)->Vector3:
	var t:=y/head_size.y
	var x:=sin(a)*_width(t)
	var z:=cos(a)
	var p:=Vector3(x,y,head_size.z*z*sqrt(maxf(.0,1.-t*t))-_snout(x,y)*pow(minf(.0,z),2.))
	if id in [GUS,KIP]:
		var face:=smoothstep(.02,-.219,p.z)*(1.-smoothstep(.22,.325,absf(p.x)))*(1.-smoothstep(.104,.237,y))
		var whorl:=.46*sin(31.*p.x+12.*y)+.31*sin(35.*p.z-19.*p.x+29.*y)+.23*cos(46.*y+27.*p.z)
		var crown:=smoothstep(.103,.462,y)
		var padding:=.015+.051*crown+.018*whorl
		if id==KIP:padding*=.59
		p+=p.normalized()*(1.-face)*padding
		if id==GUS:p.y+=.039*crown+.032*whorl*crown
	# Draw a shallow, rounded socket into the skull. Ease it into the
	# brow plane beyond the palpebral margin instead of stacking parts.
	var e:Vector4=EYES[id]
	if p.z>=-.084 or absf(y-e.y)>.16*e.z:return p
	var side:=signf(x)
	var axis:=Basis(Vector3.UP,-side*e.w)
	var center:=Vector3(e.x*side,e.y,eyes_at.z)
	var point:=axis.transposed()*(p-center)/e.z
	var r:=Vector2(point.x,point.y).length()
	if r>.155 or point.z>.107:return p
	var k:=1.-smoothstep(.09,.155,r)
	# The eyelid rolls into this seat. A narrow ledge covers the fold
	# around the socket while the opening stays clear during a blink.
	var cap:=.086 if id in [GUS,SCOUT,MAPLE,KIP] else .08
	var inner:=PIVOT-sqrt(.133*.133-pow(clampf(r,cap,.096),2.))
	var arch:=.009+.005*smoothstep(.0,.074,point.y)
	var outer:=inner-arch*smoothstep(.067,.096,r)
	var opening:=PIVOT-.091
	var crease:=smoothstep(.059,.087,r)
	point.z=lerpf(point.z,lerpf(opening,outer,crease),k)
	return center+axis*point*e.z

func _coat(p:Vector3)->Color:
	var col:=Color(fur)
	var x:=absf(p.x)
	var chin:=p.y
	var a:=x/head_size.x
	var front:=smoothstep(.24,-.08,p.z)
	var mottled:=.004*cos(110.*x+55.*chin)*sin(42.*chin)
	var y:=chin+mottled
	var bib:=Color(cream)
	match id:
		MAPLE:
			var m:=pow(x/.162,2.45)+pow(absf(y+.012)/.108,2.27)
			col=col.lerp(bib,(1.-smoothstep(.76,1.21,m))*front)
		JUNE:
			var blaze:=.037+.022*cos(y*21.)-.266*absf(y-.191)
			var stripe:=smoothstep(.139,.239,y)*(1.-smoothstep(blaze-.011,blaze+.009,x))
			col=col.lerp(bib,maxf(stripe,1.-smoothstep(-.105,-.066,y+.033*a))*front)
		PIP:
			col=col.lerp(bib,(1.-smoothstep(-.046,-.012,y-.034*a))*front)
		GUS:
			var orbit:=Vector2((x-.16)/.138,(y-.03)/.146)
			col=col.lerp(Color("913e24"),(1.-smoothstep(.73,1.11,orbit.length()))*front)
		DASH:
			col=col.lerp(bib,(1.-smoothstep(-.139,-.113,y+.021*a))*front)
			col=col.lerp(Color(deep),(1.-smoothstep(.027,.086,x))*(1.-smoothstep(-.058,.211,y))*smoothstep(-.136,-.072,y)*front)
			# White crown between the horns and a dark saddle curving
			# round the occiput, framed by a sliver of pale throat.
			var nape:=smoothstep(.03,.216,p.z)
			var crown:float=smoothstep(.153,.211,y-.68*x+.014*cos(36.*x))
			col=col.lerp(bib,crown*smoothstep(-.091,.055,p.z))
			col=col.lerp(bib,nape*smoothstep(-.116,-.215,y))
			var stripe:=smoothstep(.059,.012,absf(y+.126-.801*x*x))
			col=col.lerp(Color("53251b"),nape*stripe*.89)
		SCOUT,FERN,RIFF:
			var seam:float=-.101+.078*a-.048*pow(a,5.)
			if id==SCOUT:seam+=.027*pow(1.-minf(1.,a),3.)
			col=col.lerp(bib,front*(1.-smoothstep(seam-.014,seam+.007,y)))
			if id==SCOUT:
				var eyelight:=Vector2((x-.163)/.137,(y-.022)/.126).length()
				col=col.lerp(bib,front*(1.-smoothstep(.9,1.08,eyelight)))
				for k in 3:
					var h:=.212+.029*k
					var d:=x-.046-.081*k-(y-h)*(.112+.241*k)
					var value:=pow((y-h)/.097,2.)+pow(d/.023,2.)
					col=col.lerp(Color(deep),front*(1.-smoothstep(.42,1.08,value))*.77)
				var marks:=absf(y-.025+.336*x+.026*cos(11.*x))
				col=col.lerp(Color(deep),smoothstep(.244,.316,x)*(1.-smoothstep(.031,.06,marks))*front)
				if p.z>0.:
					# The forehead tabby streaks split at the crown and run
					# downhill, loosening into shorter bars on the ruff.
					var down:=smoothstep(.358,-.242,y)
					var nape:=smoothstep(.0,.198,p.z)
					var split:=.046+.093*down
					var curl:float=absf(p.x+.008*sin(17.*y))+.011*sin(y*23.+x*8.)+.003*cos(134.*p.x+19.*p.z)
					var ink:float=smoothstep(.028,.007,curl)*.8
					ink=maxf(ink,smoothstep(.044,.017,absf(curl-split))*(1.-.47*down))
					ink=maxf(ink,smoothstep(.034,.013,absf(curl-2.*split))*(1.-down)*.9)
					var tip:=.105-absf(.08*sin(16.*y))+.037*cos(23.*x)
					var side:=smoothstep(.228,.357,x)
					var line:float=y+.089+.137*absf(x-.251)+.021*cos(17.*x+.016)
					var mask:=side*smoothstep(.16,.09,absf(line-tip*.08))
					col=col.lerp(Color(deep),ink*nape)
					col=col.lerp(bib,.84*mask)
					col=col.lerp(Color("562412"),mask*smoothstep(.026,.006,absf(line+.022*sin(13.*x)))*.91)
			if id==RIFF:
				var band:=y-.071+.348*x
				var fall:=smoothstep(.012,.124,x)
				var brow:=.117*fall+.038
				col=col.lerp(bib,front*(1.-smoothstep(brow+.029,brow+.079,band))*smoothstep(.008,.056,band)*fall)
				var rim:=.109*fall+.026
				col=col.lerp(Color(deep),(1.-smoothstep(rim-.016,rim+.009,absf(band)))*front*smoothstep(.005,.106,x))
		KIP:
			col=col.lerp(Color("d8a38c"),front*(1.-smoothstep(.061,.113,Vector2(x-.157,y-.054).length())))
		MICA:
			var rose:=Vector2((x-.197)/.079,(y+.061)/.038)
			col=col.lerp(Color("e89c6f"),front*(1.-smoothstep(.0,1.6,rose.length()))*.85)
			col=col.lerp(bib,smoothstep(.118,.235,-y)*.42)
			var pore:=Vector2((x-.042)/.0094,(p.y+.0027-.416*(x-.042))/.011).length()
			col=col.lerp(Color("4b3421"),(1.-smoothstep(.58,1.17,pore))*front)
		RIO:
			col=col.lerp(bib,(1.-smoothstep(-.119,-.087,y-.029*a))*front)
			var socket:=Vector2((x-.128)/.139,(y-.031)/.126).length()
			col=col.lerp(Color("933d26"),front*(1.-smoothstep(.9,1.17,socket)))
			col=col.lerp(Color("f2cc90"),front*(1.-smoothstep(.083,.118,socket*.093))*smoothstep(.16,.24,x))
	var value:=.046-.022*sin(p.y*78.+p.z*44.+x*19.)
	if id in [DASH,GUS,SCOUT,JUNE,RIFF,VEGA]:
		value+=.107-.084*smoothstep(.14,.25,col.b)
	if id==SCOUT:value+=.087*smoothstep(-.023,.24,y)
	if id==GUS:value+=.048
	if id in [RIFF,FERN]:value+=.037
	if id==MAPLE and a<.433:value+=.017
	return col.darkened(value)

func head()->void:
	# Distant bodies may use split vertices for faceting. The painted lip
	# and beak grids share vertices at both levels of detail.
	var saved:bool=c._cut
	c._cut=false
	head_size=SKULL[id]
	snout=SNOUT[id]
	var eyes:Vector4=EYES[id]
	eyes_at=Vector3(eyes.x,eyes.y,_depth(eyes.x,eyes.y)+.034*eyes.z)
	var n:=176 if c._hero else 47
	var m:=98 if c._hero else 29
	var finish:=SKIN if id==MICA else WOOD
	var data:Array=c._geo[finish]
	var start:int=data[0].size()
	var faces:int=data[3].size()
	c._grid(n,m,func(u,v):
		var a:float=u*TAU+.205*sin(TAU*u)
		if id==MICA:
			a+=.451*sin(TAU*u)+.051*sin(3.*TAU*u)
		var t:float=sin((v-.5)*(PI-.001))
		if id==MICA:t*=.583+.417*t*t
		return _point(a,head_size.y*t),fur,finish)
	for j in range(start,data[0].size()):
		data[2][j]=_coat(data[0][j])
	if mouth and id!=GUS:mouth.seam(self,data,start,faces)
	match id:
		KIP,DASH:_alpine()
		GUS:_bison()
		VEGA,RIO:pass
		MICA:_tortoise()
		_:_mammals()
	if id in [GUS,KIP]:preload("trail_locks.gd").new(self).mane()
	_fibers()
	c._cut=saved

# Laying out the nap in small whorls gives a cleaner silhouette than a
# uniform fur shell. The long guard hairs share the undercoat's direction.
# Use a separate tangent at the bend, tapered cross sections and a shaded
# root. Color and normal stay attached when the head and ears articulate.
func _fiber(data:Array,p:Vector3,axis:Vector3,length:float,r:float,drift:Vector3,dye:Color,twist:float,heavy:bool)->void:
	var normal:=axis.normalized()
	var tangent:=(drift-normal*normal.dot(drift)).normalized()
	if tangent.is_zero_approx():return
	var width:=tangent.cross(normal)*r
	var base:=p-normal*.002
	var knee:=p+(normal*.318+tangent*.445+twist*width.normalized()*.108)*length
	var tip:=p+(normal*.364+tangent*.817)*length
	var bent:=(width+normal*twist*.592*r).normalized()*r*.726
	var n0:=(normal-.177*tangent).normalized()
	var n1:=(normal+twist*width.normalized()*.102).normalized()
	var n2:=(normal+.13*tangent).normalized()
	var start:int=data[0].size()
	var hint:=dye.lightened(.012)
	var root:=dye.darkened(.07)
	if heavy:
		# A second bend makes a curled fibre for the shaggy alpine coats.
		var center:=p+(normal*.376+tangent*.714+twist*width.normalized()*.036)*length
		var h:=width*.372
		var n3:=(normal-twist*width.normalized()*.169).normalized()
		var tint:=dye.darkened(.077)
		data[0].append_array(PackedVector3Array([base-width,base+width,knee-bent,knee+bent,center-h,center+h,tip]))
		data[1].append_array(PackedVector3Array([n0,n0,n1,n1,n3,n3,n2]))
		data[2].append_array(PackedColorArray([root,root,hint,hint,tint,tint,hint]))
		data[3].append_array(PackedInt32Array([start,start+2,start+1,start+1,start+2,start+3,start+2,start+4,start+3,start+3,start+4,start+5,start+4,start+6,start+5]))
	else:
		data[0].append_array(PackedVector3Array([base-width,base+width,knee-bent,knee+bent,tip]))
		data[1].append_array(PackedVector3Array([n0,n0,n1,n1,n2]))
		data[2].append_array(PackedColorArray([root,root,dye,dye,hint]))
		data[3].append_array(PackedInt32Array([start,start+2,start+1,start+1,start+2,start+3,start+2,start+4,start+3]))

func _fibers()->void:
	if id==MICA:return
	var bird:=id in [VEGA,RIO]
	var heavy:=id in [KIP,GUS]
	var sweep:=id in [FERN,SCOUT,RIFF]
	var rng:=RandomNumberGenerator.new()
	rng.seed=660143+id
	if bird or heavy or sweep:
		# Long side locks follow the cheekbones. Avoid sticking tufts out
		# through the back of the head into the chase camera.
		for side:float in [-1.,1.]:
			var num:=19 if c._hero else 8
			for k in num:
				var a:=side*rng.randf_range(.94,1.776)
				var h:float=head_size.y*rng.randf_range(-.438,.019 if sweep else .182)
				var p:=_point(a,h)
				var normal:=p.normalized()
				var dye:=_coat(p).darkened(rng.randf_range(.0,.057)).to_html(false)
				var root:=p-normal*.076
				var length:=rng.randf_range(.78,1.15)
				var end:=p+normal*.002
				if bird:
					end+=Vector3(.01*side,-.043,.185 if id==VEGA else .074)*length
				elif id==SCOUT:
					end+=Vector3(side*.083,-.036+.017*cos(k*2.419),.074)*length
				elif heavy:
					end+=Vector3(.002*side,-.094,.038)*length
				else:
					end+=Vector3(.017*side,-.041,.029)*length
				tuft(root,end,rng.randf_range(.021,.034),dye,.51)
	if not c._hero:return
	var data:Array=c._geo[WOOD]
	var count:=8200 if heavy else 8630 if sweep or bird else 5810
	for k in count:
		var phi:=rng.randf_range(-PI,PI)
		var y:=head_size.y*rng.randf_range(-.988,.99)
		var p:=_point(phi,y)
		if id in [RIFF,FERN] and y>.092 and p.z<-.01:continue
		if p.z<-.108:
			if absf(p.x)<.202 and y<.045:continue
			var socket:Vector4=EYES[id]
			if Vector2(absf(p.x)-socket.x,y-socket.y).length()<.114*socket.z:continue
		var normal:=(p/head_size/head_size).normalized()
		var tangent:=Vector3(-cos(phi),.0,sin(phi))
		var side:=signf(p.x)
		var fringe:=smoothstep(.02,-.133,p.y)*smoothstep(.37,.93,absf(normal.x))
		var curl:=cos(phi*17.+y*45.)*sin(11.*phi-y*61.)
		var flow:=Vector3(side*.327,-.824,.315)
		var scale:=.041
		if bird:
			flow=Vector3(side*.31,-.243+.305*curl,.996)
			scale=.039+.168*(1.-smoothstep(-.095,.138,p.y)) if id==VEGA else .066
		elif heavy:
			flow=Vector3(side*.52+curl*.428,-.841,.616)
			if y>.164:
				flow.y+=.229
				if id==GUS and p.z<-.15:
					flow=Vector3(-.737,-.811,.11*curl)
			scale=.139 if id==GUS else .102
		elif sweep:
			flow=Vector3(side*.611,-.71+.534*fringe,.57)
			scale=.044+(.117 if id!=SCOUT else .086)*fringe
		elif id in [JUNE,PIP]:
			flow+=Vector3(side*.635,.561,.027)
		flow+=tangent*(rng.randf_range(-.314,.314)+curl*.39)
		if p.z>0. and (bird or sweep or heavy):
			var nape:=smoothstep(.0,.19,p.z)
			scale*=1.+.25*nape
			flow+=nape*Vector3(-.264*sin(y*15.+phi*7.),-.263,.14)
		if p.z<-.109 and absf(p.x)<.307:
			scale*=.46
		var length:=rng.randf_range(.46,1.35)*scale
		var tone:=_coat(p).darkened(rng.randf_range(-.029,.156))
		if heavy:tone=tone.lightened(rng.randf_range(.0,.027))
		var width:=rng.randf_range(.00091,.0032)*(.885 if not heavy else 1.096)
		_fiber(data,p,normal,length,width,flow,tone,rng.randf_range(-1.,1.),heavy)
		if k%3==0 and not heavy:
			_fiber(data,p,normal,length*1.37,width*.465,flow+tangent*.165,tone.lightened(.034),.37,false)
	if id==SCOUT:_tuft_ruff(data,rng)
	if heavy:_fleece(data,rng)
	if bird:
		_hackles(data,rng)
		Plumes.crown(self)
		if id==RIO:Plumes.cheek(self)
	elif id in [SCOUT,JUNE,PIP,FERN,RIFF,MAPLE,DASH,KIP]:_cheek_nap(data,rng)

# Bend the guard coat around the mane to create characteristic curls
# and occasional flyaway locks that break the contour in backlight.
func _fleece(data:Array,rng:RandomNumberGenerator)->void:
	var bison:=id==GUS
	for j in (877 if bison else 612):
		var a:=rng.randf_range(-PI,PI)
		var t:=rng.randf_range(-.844,1.)
		var p:=_point(a,t*head_size.y)
		if p.z<-.115 and p.y<.168 and absf(p.x)<.305:continue
		var normal:=(p/head_size/head_size).normalized()
		var across:=normal.cross(Vector3.UP).normalized()
		if across.is_zero_approx():continue
		var flow:=(normal.cross(across)+across*(sin(p.x*9.+p.y*11.)+.207*cos(p.z*36.))).normalized()
		if absf(p.x)<.205 and p.z<-.07 and t>.32:
			flow=(-across*.572+flow*.739).normalized()
		var side:=flow.cross(normal).normalized()
		var tone:=_coat(p).darkened(rng.randf_range(-.039,.25 if bison else .131))
		var curl:=rng.randf_range(.015,.028)
		var radius:=rng.randf_range(.00098,.0021)
		var phase:=rng.randf_range(.0,PI*2.)
		var start:int=data[0].size()
		var length:=rng.randf_range(.071,.136) if bison else rng.randf_range(.067,.143)
		for k in 10:
			var f:=k/9.
			var rad:=radius*(1.-f*.874)
			var ang:=phase+f*8.8
			var spread:=curl*sin(1.982*f)
			var q:=p+normal*(.064*f-.001)+flow*length*f
			q+=side*spread*sin(ang)+normal*spread*cos(ang)
			var n:=(normal+side*.316*sin(ang)).normalized()
			var dye:=tone.darkened(.11-.151*f)
			data[0].append(q-side*rad)
			data[0].append(q+side*rad)
			data[1].append(n)
			data[1].append(n)
			data[2].append(dye)
			data[2].append(dye)
			if k==0:continue
			var u:=start+2*k-2
			data[3].append_array(PackedInt32Array([u,u+2,u+1,u+1,u+2,u+3]))

func _cheek_nap(data:Array,rng:RandomNumberGenerator)->void:
	# Fine pale whisker pads curve away from the nose. Use only short
	# fibers here so the articulated mouth keeps a clear aperture.
	var kmax:=762 if id in [SCOUT,PIP] else 426
	for j in kmax:
		var side:=1. if j%2 else -1.
		var f:=rng.randf_range(.0,1.)
		var y:=rng.randf_range(-.191,-.029)
		var x:float=side*(.044+f*(.169 if id==SCOUT else .185))
		if id==MAPLE:y+=.039
		if mouth._phase(Vector3(x,y,0.)).length()<.954:continue
		if absf(x)<.193:
			var edge:float=mouth.cut.x
			if absf(x)<edge and y<mouth.upper(x/edge)+.022:continue
		if Vector2(absf(x)-eyes_at.x,y-eyes_at.y).length()<.098*EYES[id].z:continue
		var p:=Vector3(x,y,_depth(x,y))
		var outward:=Vector3(_depth(x+.001,y)-p.z,_depth(x,y+.001)-p.z,-.001).normalized()
		var drift:=Vector3(side,-.076-.194*f,.29)
		var length:=rng.randf_range(.006,.021)*(.656+.829*f)
		var radius:=rng.randf_range(.00041,.00119)
		var hue:=_coat(p).darkened(rng.randf_range(-.081,.13))
		_fiber(data,p,outward,length,radius,drift,hue,.117,false)

func _hackles(data:Array,rng:RandomNumberGenerator)->void:
	# A fan of broad swept contour feathers rather than shaggy hair.
	# The two vanes bend around a central quill. Feathering at the tips
	# gives Vega an uneven silhouette below the cheek and behind the ear.
	var dark:=id==VEGA
	for j in (174 if dark else 52):
		var side:=1. if j%2 else -1.
		var angle:=rng.randf_range(.69,2.096)*side
		var h:=rng.randf_range(-.816,.201)*head_size.y
		var p:=_point(angle,h)
		if p.z<-.091 and Vector2(absf(p.x)-eyes_at.x,p.y-eyes_at.y).length()<.097*EYES[id].z:continue
		var axis:=p.normalized()
		var curl:=rng.randf_range(-.583,.55)
		var length:=rng.randf_range(.093,.218) if dark else rng.randf_range(.047,.106)
		var direction:=(Vector3(.256*side,-.084+curl,.961)+axis*.244).normalized()
		var across:=direction.cross(axis).normalized()
		if across.is_zero_approx():continue
		var hue:=_coat(p).darkened(rng.randf_range(-.18,.224))
		if dark:hue=hue.lerp(Color("122535"),.113)
		var wh:=rng.randf_range(.004,.014) if dark else .009
		for k in 8:
			var t:=float(k)/7.
			var center:=p+axis*(.03*sin(t*PI)-.01)+direction*t*length
			center.y+=.069*t*t*curl
			var w:=wh*pow(maxf(.0001,sin(PI*t)),.87)
			var tint:=hue.darkened(.216*(1.-t))
			for s:float in [-1.,0.,1.]:
				var q:=center+s*w*across+axis*(1.-absf(s))*.18*w
				var n:=(axis+.236*s*across).normalized()
				data[0].append(q)
				data[1].append(n)
				data[2].append(tint.lightened((1.-absf(s))*.028))
				if k==0 or s==-1.:continue
				var m:int=data[0].size()-5
				data[3].append_array(PackedInt32Array([m,m+3,m+1,m+1,m+3,m+4]))

func wide_mouth()->bool:
	return id in [MAPLE,PIP,RIFF,JUNE]

const VOICE_POSES:=[
	Vector2(1.,0.),Vector2(-1.,0.),Vector2(0.,1.),Vector2(0.,-1.),
	Vector2(1.,1.),Vector2(1.,-1.),Vector2(-1.,1.),Vector2(-1.,-1.)]

func _voice()->void:
	# The GPU takes only the transforms and weights from the browser scene.
	# Its high resolution meshes come from the full native model capture.
	var proxy:bool=Engine.get_main_loop().get_meta("webgpu",false)
	var neutral:=mouth.build(self,Vector2.ZERO,c._hero and not proxy)
	var targets:Array[Array]=[]
	for pose:Vector2 in VOICE_POSES:
		targets.append(neutral if proxy else mouth.build(self,pose,c._hero))
	_facial_mesh(neutral,targets,["Open","Press","Grin","Frown","Laugh","Gasp","Smirk","Pout"],"Smile")

func _facial_mesh(neutral:Array,targets:Array[Array],labels:Array,feature:String)->void:
	var mesh:=ArrayMesh.new()
	mesh.blend_shape_mode=Mesh.BLEND_SHAPE_MODE_NORMALIZED
	for label in labels:
		mesh.add_blend_shape(label)
	for material in 2:
		var source:Array=neutral[material]
		var a:=[]
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX]=source[0]
		a[Mesh.ARRAY_NORMAL]=source[1]
		a[Mesh.ARRAY_COLOR]=source[2]
		a[Mesh.ARRAY_INDEX]=source[3]
		var shapes:Array[Array]=[]
		for target in targets:
			var group:Array=target[material]
			assert(group[0].size()==source[0].size() and group[3]==source[3])
			var morph:=[]
			morph.resize(Mesh.ARRAY_MAX)
			morph[Mesh.ARRAY_VERTEX]=group[0]
			morph[Mesh.ARRAY_NORMAL]=group[1]
			shapes.append(morph)
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,shapes)
		mesh.surface_set_material(mesh.get_surface_count()-1,c._mats[SOFT if material==0 else SKIN if id in [GUS,MICA] else KERATIN if beak else WOOD])
	lips=MeshInstance3D.new()
	lips.mesh=mesh
	lips.name=feature
	c._head.add_child(lips)

func flexible(parent:Node3D,flex:RefCounted)->MeshInstance3D:
	var mesh:=ArrayMesh.new()
	mesh.blend_shape_mode=Mesh.BLEND_SHAPE_MODE_NORMALIZED
	var labels:=["Lift","Dip","Left","Right"] if flex is SunHat else ["Fold","Lift","Twist"]
	for label in labels:mesh.add_blend_shape(label)
	for i in c._geo.size():
		var g:Array=c._geo[i]
		if g[0].is_empty():continue
		var a:=[]
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX]=g[0]
		a[Mesh.ARRAY_NORMAL]=g[1]
		a[Mesh.ARRAY_COLOR]=g[2]
		a[Mesh.ARRAY_INDEX]=g[3]
		var shapes:Array[Array]=[]
		for j in labels.size():shapes.append(flex.bake(g[0],g[1],j))
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,shapes)
		mesh.surface_set_material(mesh.get_surface_count()-1,c._mats[i])
	var part:=MeshInstance3D.new()
	part.name="Bend"
	part.mesh=mesh
	part.extra_cull_margin=.47
	parent.add_child(part)
	return part

func _mammals()->void:
	var nose:Vector4=[
		Vector4(.082,.071,.065,.003),Vector4(.037,.023,.027,-.097),Vector4.ZERO,
		Vector4(.055,.038,.044,-.009),Vector4.ZERO,Vector4.ZERO,Vector4(.045,.028,.034,-.069),
		Vector4(.051,.037,.039,-.055),Vector4.ZERO,Vector4.ZERO,Vector4(.055,.036,.041,-.092),Vector4.ZERO][id]
	var pigment:="d87560" if id==SCOUT else "af6b56" if id==JUNE else "251914"
	_nose(Vector3(.0,nose.w,_depth(.0,nose.w)-(.019 if id in [SCOUT,RIFF,JUNE] else .011)),Vector3(nose.x,nose.y,nose.z),pigment)

func _bison()->void:
	# The snout rolls into two dark, recessed nostrils. A quiet horizontal
	# lower lip reads as a deadpan expression even on a small tile.
	var g:Array=c._geo[SKIN]
	var start:int=g[0].size()
	var faces:int=g[3].size()
	var center:=Vector3(.0,-.099,-.511)
	c._grid(74 if c._hero else 32,42 if c._hero else 18,func(u,v):
		var a:float=PI*(v-.5)
		var x:float=cos(a)*sin(u*TAU)
		var y:float=sin(a)
		var z:float=cos(a)*cos(u*TAU)
		var dx:float=signf(x)*pow(absf(x),.65)
		var dy:float=signf(y)*pow(absf(y),.65)
		var dz:float=signf(z)*pow(absf(z),.69)
		var d:float=Vector2((absf(dx)-.534)*4.77,(dy-.151)*2.69).length()
		dz+=smoothstep(-.41,-.7,z)*(.478*exp(-d*d)-.076*exp(-pow((d-1.15)*2.85,2.)))
		var p:=center+Vector3(dx*.183,dy*.101,dz*.129)
		return p,
		"cb7255",SKIN)
	for j in range(start,g[0].size()):
		var p:Vector3=g[0][j]-center
		if p.z>-.063:continue
		var d:=Vector2((absf(p.x)-.098)*26.,(p.y-.016)*24.).length()
		g[2][j]=Color("401a15").lerp(Color("c6745b"),smoothstep(.52,1.22,d))

	mouth.seam(self,g,start,faces)
	# A single swept lock against the forehead. The skull underneath
	# carries the mane as part of its surface on the close and far rigs.
	tuft(Vector3(-.076,.341,-.268),Vector3(.042,.079,-.446),.111,deep,.842)
	if c._hero:
		var roots:RandomNumberGenerator=RandomNumberGenerator.new()
		roots.seed=237
		for j in 194:
			var u:=roots.randf_range(.0,1.)
			var n:=Vector3(roots.randf_range(-.095,.095),u*.143+.183,-.458+u*.066)
			_fiber(c._geo[WOOD],n,Vector3.FORWARD,roots.randf_range(.084,.146),.0035,Vector3(.617,-1.,.0),Color(fur).darkened(roots.randf_range(-.047,.33)),roots.randf_range(-1.,1.),true)

func _alpine()->void:
	var goat:=id==KIP
	_nose(Vector3(0.,-.065 if goat else -.087,_depth(0.,-.07)-.012),Vector3(.061,.029,.037) if goat else Vector3(.062,.033,.042),"49302a" if goat else "211718")
	for s:float in [-1.,1.]:
		if not goat:
			tuft(Vector3(s*.105,-.163,.097),Vector3(s*.139,-.253,.199),.053,deep)

func _tortoise()->void:
	if c._hero and not Engine.get_main_loop().get_meta("webgpu",false):
		preload("trail_scutes.gd").new(c).face_plates(self)

func _birds()->void:
	var proxy:bool=Engine.get_main_loop().get_meta("webgpu",false)
	beak=Bill.new(id==VEGA)
	beak.upper(self,c._hero and not proxy)
	var neutral:=beak.build(self,1.)
	var targets:Array[Array]=[]
	for gap:float in [.0,.5,1.37,1.74]:
		targets.append(neutral if proxy else beak.build(self,gap))
	_facial_mesh(neutral,targets,["Shut","Rest","Chirp","Call"],"Lower bill")

func _nose(p:Vector3,r:Vector3,col:String)->void:
	var saved:bool=c._cut
	c._cut=false
	var around:=68 if c._hero else 20
	var high:=34 if c._hero else 10
	var g:Array=c._geo[SKIN]
	var at:int=g[0].size()
	# One sculpted leather form. The nasal wings curl around the two
	# recessed, pigmented openings with a shallow cleft between them.
	c._grid(around,high,func(u,v):
		var a:float=(v-.5)*PI
		var y:=sin(a)
		var x:=.0 if v==0. or v==1. else sin(TAU*u)*cos(a)
		var z:=.0 if v==0. or v==1. else cos(TAU*u)*cos(a)
		var slit:=Vector2((absf(x)-.5)*5.1,(y+.16-.38*(absf(x)-.5))*5.8)
		var width:=slit.length_squared()
		var nostril:=.239*exp(-width)-.051*exp(-pow((sqrt(width)-1.29)*2.5,2.))
		var cleft:=.072*exp(-x*x*119.)*smoothstep(.2,.8,-y)
		z+=(nostril+cleft)*smoothstep(.15,.62,-z)
		# The bear's nose has a broad flat bridge and a rounded point.
		if id==MAPLE:
			var across:=x*(1.+.439*y)
			var high_y:=y+.23*x*x-.056*exp(-x*x*17.)*maxf(y,0.)
			return p+r*Vector3(across,high_y,z)
		return p+r*Vector3(x*(1.+.29*y),y-.084*exp(-x*x*12.)*maxf(y,0.),z),
		col,SKIN)
	var tint:=Color(col)
	for j in high+1:
		var a:float=(float(j)/high-.5)*PI
		for i in around+1:
			var u:=TAU*i/around
			if cos(u)>-.5:continue
			var x:=absf(sin(u)*cos(a))
			var dist:=Vector2((x-.5)*5.4,(sin(a)+.16-.38*(x-.5))*6.3).length()
			var layer:=tint.darkened(.17*smoothstep(.02,.94,-sin(a)))
			layer=layer.lightened(.091*exp(-pow((dist-1.34)*2.5,2.)))
			g[2][at+j*(around+1)+i]=Color("130c14").lerp(layer,smoothstep(.523,1.18,dist))
	c._cut=saved

# Eye surfaces share a physical pivot. A wet optical cap protects the recessed
# pupil, colored radial lamellae and their raised limbal ring. The lids travel
# over the globe on a pair of morphs. Blink and squash never flatten the iris.
const EYE_R:=.125
const PIVOT:=.082
const JEWEL:=9
var irises:Array[Node3D]=[]
var eyelids:Array[MeshInstance3D]=[]
static var crystal:ShaderMaterial

func _orb(x:float,y:float,depth:float)->Vector3:
	var r:=EYE_R+depth
	return Vector3(x,y,-sqrt(maxf(.000001,r*r-x*x-y*y)))

func _dome(rad:float,lift:float,edge:float,paint:String,count:int,rings:int)->void:
	c._grid(count,rings,func(u,v):
		var a:float=TAU*u
		return _orb(-rad*sin(a)*v,rad*cos(a)*v,lerpf(lift,edge,v*v)),
		paint,JEWEL)

func _glass(parent:Node3D,label:String)->void:
	if crystal==null:
		crystal=ShaderMaterial.new()
		var shader:=Shader.new()
		shader.code="""
shader_type spatial;
render_mode blend_mix, depth_draw_never;
uniform int surface=10;
void fragment(){
	float incidence=1.-clamp(dot(NORMAL,VIEW),0.,1.);
	float rim=incidence*incidence;
	ALBEDO=mix(vec3(.21,.51,.64),vec3(.72,.9,.98),rim);
	METALLIC=.37;
	ROUGHNESS=.118;
	SPECULAR=.64;
	ALPHA=.012+.266*rim*rim;
}
"""
		crystal.shader=shader
		crystal.set_shader_parameter("surface",10)
	c._commit(parent)
	var piece:MeshInstance3D=parent.get_child(-1)
	piece.name=label
	piece.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	piece.material_override=crystal

func _sclera(eye:Node3D)->void:
	var sides:=48 if c._hero else 22
	_dome(.097,0.,0.,"fff0d1",sides,12 if c._hero else 5)
	var surface:Array=c._geo[JEWEL]
	for i in surface[0].size():
		var p:Vector3=surface[0][i]
		var edge:=smoothstep(.047,.097,Vector2(p.x,p.y).length())
		var tint:=Color("fff6df").lerp(Color("deb080"),edge*.32)
		surface[2][i]=tint.darkened(.22*smoothstep(-.004,.079,p.y))
	c._commit(eye)

func _jewel(eye:Node3D)->void:
	var pupil:Node3D=c._part(eye,"Iris",Vector3.ZERO)
	irises.append(pupil)
	var rad:float=EXPRESSIONS[id][3]*.076
	var tint:=Color(EXPRESSIONS[id][4])
	var size:float=EXPRESSIONS[id][5]
	var steps:=88 if c._hero else 21
	var bands:=[0.,.51*size,.88*size,size,size+.024,size+.041,lerpf(size,.98,.42),lerpf(size,.98,.68),lerpf(size,.98,.87),.961,.987,1.]
	var heights:=[.0035,.003,.0026,.0021,.0034,.0039,.0032,.0031,.003,.0034,.0023,.0002]
	var dark:=Color("10070a")
	var colors:Array[Color]=[dark,Color("100708"),Color("12070a"),Color("341c19"),
		tint.darkened(.64),tint.lightened(.264),tint,tint.lightened(.102),
		tint.darkened(.073),Color("40201b"),Color("261922"),Color("492f25")]
	var rings:=bands.size()-1
	c._begin()
	c._grid(steps,rings,func(u,v):
		var j:=roundi(v*rings)
		var r:float=bands[j]
		var x:=1.
		var a:float=TAU*u
		var cut:=.00042*sin(38.*a+2.*r)*smoothstep(.5,.65,r)*(1.-smoothstep(.88,.93,r))
		return _orb(-sin(a)*r*rad*x,cos(a)*r*rad,heights[j]+cut),
		"ffffff",JEWEL)
	var surface:Array=c._geo[JEWEL]
	for j in rings+1:
		var r:float=bands[j]
		for i in steps+1:
			var a:=TAU*i/steps
			var hue:=colors[j]
			if j>=4 and j<=8:
				var spokes:=.16*sin(a*39.+r*6.)+.091*cos(a*23.+r*2.6)+.073*sin(a*17.-r*5.)
				hue=hue.lerp(Color("fff3ad"),clampf(spokes-.023,0.,.27))
				hue=hue.darkened(clampf(.208+.295*cos(a)+.12*(.73-r)-spokes,.0,.61))
			surface[2][j*(steps+1)+i]=hue
	# Raised enamel highlights on the clear coat. The edge tapers back
	# into the corneal surface rather than standing up as a white bead.
	for patch in [Vector3(rad*.331,rad*.465,rad*(.101 if id in [MAPLE,SCOUT,JUNE,GUS] else .135)),Vector3(rad*.113,rad*.61,rad*.029)]:
		c._grid(20 if c._hero else 10,3,func(u,v):
			var a:float=TAU*u
			return _orb(patch.x-sin(a)*v*patch.z,patch.y+cos(a)*v*patch.z,
				.0055-.0007*v*v),"fffbee",JEWEL)
	c._commit(pupil)
	pupil.rotation.y=CONVERGENCE[id]*signf(eye.position.x)
	if c._hero or Engine.get_main_loop().get_meta("webgpu",false):
		c._begin()
		_dome(rad*1.036,.0061,.0037,"ffffff",40,8)
		_glass(pupil,"Cornea")

# A resting lid is sculpted around the sphere. The front rim travels on
# the wet cap and the back of the fold disappears into the skull.
const EYE_SPAN:=[.083,.081,.079,.084,.085,.087,.081,.083,.082,.086,.085,.084]
const OUTER_FAN:=[.031,-.066,.094,.04,.006,.053,.07,.03,-.008,-.014,.024,.022]
func _lid_point(x:float,side:float,upper:bool,open:float,v:float)->Vector3:
	var card:Array=EXPRESSIONS[id]
	var envelope:=sqrt(maxf(0.,1.-x*x))
	var sx:=x*side
	var peak:float=card[0]+(.051*side if id==RIFF else .0) if upper else -card[1]
	var tip:float=.06*sx*card[2]
	var border:float=.071*peak*pow(envelope,1.14 if id in [SCOUT,KIP,GUS] else 1.025)
	if upper:
		border*=1.+sx*OUTER_FAN[id]
		if id in [SCOUT,GUS]:
			border-=.0021*(1.-smoothstep(-.87,.104,sx))*envelope
	else:
		# Smile creases lift the pad at the outer corner.
		if id in [PIP,RIFF,JUNE,FERN,DASH]:
			border*=1.-.159*smoothstep(.0,.92,sx)
	var closed:=(-.0051-.008*x*x+(-.00056 if upper else .00056))*envelope
	var y:=lerpf(closed,border,open)
	var wide:=lerpf(EYE_SPAN[id],.115,v)
	var py:=lerpf(y,(.113 if upper else -.109)*envelope,v)+tip*(1.-v)
	var crest:=sin(v*PI)*(.0021 if upper else .00097)
	var fold:=.0009*exp(-pow(12.*(v-.615),2.)) if upper else .0
	var depth:=.0093+(crest-fold)*envelope-.0152*pow(v,3.4)
	return _orb(wide*x,py,depth)

func _eyelid_mesh(side:float,open:float)->Array:
	var steps:=44 if c._hero else 16
	var rows:=10 if c._hero else 4
	c._begin()
	var tint:String=["30231e","b76933","88361e","9e5431","1c1719","ba703d","c85a22","35231d","89944b","eab398","e2a267","cb7434"][id]
	for upper in [true,false]:
		var sign_y:=1. if upper else -1.
		var data:Array=c._geo[WOOD]
		var start:int=data[0].size()
		c._grid(steps,rows,func(u,v):
			return _lid_point(cos(PI*u)*sign_y,side,upper,open,v),
			tint,WOOD,false)
		var edge_tint:=Color("6a3321" if id in [KIP,GUS,PIP] else "281517")
		for j in rows+1:
			var v:=float(j)/rows
			for i in steps+1:
				var x:=sign_y*cos(PI*i/steps)
				var col:=Color(tint)
				if id==SCOUT:
					col=col.lerp(Color("f3e0bc"),smoothstep(-.61,.45,x*side)*.47+(.35 if not upper else .04))
				if not upper and id in [PIP,KIP,JUNE,FERN,DASH]:
					col=col.lerp(Color(cream),.53*smoothstep(.18,.96,v))
				var value:=smoothstep(.0,.39 if upper else .16,v)
				var crease:=.043*exp(-pow(9.*(v-.61),2.)) if upper else .0
				data[2][start+j*(steps+1)+i]=edge_tint.lerp(col,value).darkened(crease)
		var lash:=PackedVector3Array()
		for i in steps+1:
			var x:=cos(PI*i/steps)
			var p:=_lid_point(x,side,upper,open,0.)
			lash.append(p.normalized()*(p.length()+.00047))
		var thickness:=.0049 if id in [JUNE,SCOUT,RIFF,FERN,DASH] else .0027
		var lining:="965030" if id==KIP else "572116" if id==GUS else "241514"
		_stroke(lash,thickness if upper else thickness*.253,lining,WOOD,.955)
		if upper and id in [SCOUT,DASH]:
			for i in 3:
				var p:=_lid_point((.734+.083*i)*side,side,true,open,.0)
				var tip:=p+Vector3((.012+.005*i)*side,(.019-.004*i)*open,.001)
				_stroke(PackedVector3Array([p,p.lerp(tip,.47)+Vector3(.001,-.002,-.002),tip]),.0047-i*.00087,INK,WOOD,.995,true)
	return c._geo[WOOD]

func _lids(eye:Node3D,side:float)->void:
	var wide:=_eyelid_mesh(side,1.)
	var a:=[]
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX]=wide[0]
	a[Mesh.ARRAY_NORMAL]=wide[1]
	a[Mesh.ARRAY_COLOR]=wide[2]
	a[Mesh.ARRAY_INDEX]=wide[3]
	var mesh:=ArrayMesh.new()
	mesh.blend_shape_mode=Mesh.BLEND_SHAPE_MODE_NORMALIZED
	mesh.add_blend_shape("Squint")
	mesh.add_blend_shape("Blink")
	var shapes:Array[Array]=[]
	for openness:float in [.5,0.]:
		var shape:=_eyelid_mesh(side,openness)
		var morph:=[]
		morph.resize(Mesh.ARRAY_MAX)
		morph[Mesh.ARRAY_VERTEX]=shape[0]
		morph[Mesh.ARRAY_NORMAL]=shape[1]
		shapes.append(morph)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,shapes)
	mesh.surface_set_material(0,c._mats[WOOD])
	var lid:=MeshInstance3D.new()
	lid.mesh=mesh
	lid.name="Lids"
	eye.add_child(lid)
	eyelids.append(lid)

# A low wedge of fur follows the upper rim. The roots of the hair
# clumps are buried, so an eyebrow can pivot without floating in profile.
func _brow(side:float,open:float)->void:
	var count:=38 if c._hero else 16
	var roll:float=[.012,.008,.024,.01,.012,.009,.011,.016,.009,.017,.019,.013][id]
	var paint:String=["211919","ad6b33","88391d","9a5634","141316","9e562b","af4e21","ebcaa0","85924e","f1dfc2","a26843","bf5722"][id]
	var arc:=PackedVector3Array()
	var broad:=id in [GUS,KIP,SCOUT,RIFF]
	var guide:=PackedVector3Array()
	for k in count+1:
		var t:=float(k)/count
		var x:=side*(t*1.854-.923)
		var p:=_lid_point(x,side,true,.96+open*.04,.423)
		p.y+=.004+.003*(1.-x*x)
		if id==RIFF:p.y+=.009*side*x+.003
		if id==KIP:p.y-=.005*side*x
		if id==GUS:p.y+=.006-.004*side*x
		if id==SCOUT:p.y-=.004*side*x-.004
		p.z+=.0026
		arc.append(p)
		guide.append(p.normalized())
	var around:=14 if c._hero else 8
	var layer:Array=c._geo[WOOD]
	var start:int=layer[0].size()
	c._grid(around,count,func(u,v):
		var j:=roundi(count*v)
		var n:=guide[j]
		var along:Vector3=(arc[mini(count,j+1)]-arc[maxi(0,j-1)]).normalized()
		var across:=along.cross(n).normalized()
		var w:float=roll*pow(maxf(.001,sin(PI*pow(v,.82))),.761)
		return arc[j]+(n*cos(u*TAU)*.81+across*sin(u*TAU))*w,
		paint,WOOD)
	for j in range(start,layer[0].size()):
		var p:Vector3=layer[0][j]
		var streak:=.043*sin(360.*p.x+187.*p.y)
		layer[2][j]=Color(paint).darkened(streak+.047*side*p.x/.098)
	if c._hero and id!=MICA:
		var count_fur:=119 if broad else 65
		var rng:=RandomNumberGenerator.new()
		rng.seed=(id+1)*463+(3 if side>0. else 6)
		for j in count_fur:
			var t:=rng.randf_range(.03,.93)
			var k:=roundi(count*t)
			var amount:=sin(t*PI)
			var root:=arc[k]+roll*amount*(guide[k]*.57+Vector3.UP*rng.randf_range(-.49,.62))
			var dye:=Color(paint).lerp(Color(fur),rng.randf_range(.0,.52))
			var length:=rng.randf_range(.004,.021)*amount+.002
			_fiber(layer,root,guide[k],length,.0011,Vector3(side,.72-.95*t,.295),dye,.11,false)

func features()->void:
	var saved:bool=c._cut
	c._cut=false
	if id in [VEGA,RIO]:
		c._begin()
		_birds()
	else:
		_voice()
	c._cut=saved
	for s:float in [-1.,1.]:
		var p:=eyes_at*Vector3(s,1.,1.)
		var def:Vector4=EYES[id]
		var basis:=Basis(Vector3.UP,-s*def.w).scaled(Vector3.ONE*def.z)
		var eye:Node3D=c._part(c._head,"Eye",p+basis.z*PIVOT)
		eye.basis=basis
		c._eyes.append(eye)
		c._begin()
		_sclera(eye)
		_jewel(eye)
		_lids(eye,s)
		c._begin()
		var brow:Node3D=c._part(eye,"Brow",Vector3.ZERO)
		_brow(s,1.)
		c._commit(brow)
		brows.append(brow)
		_ear(s)
	if id in [MAPLE,PIP,FERN,MICA,RIFF]:
		brim=c._part(c._head,"Hat",Vector3.ZERO)
		shade=Shade.new()
		c._begin()
		_hat()
		if id==MICA:
			hat_motion=SunHat.new()
			hat_cloth=flexible(brim,hat_motion)
		else:
			c._commit(brim)
		shade.pin(hat_motion)
	if id in [KIP,GUS]:
		c._begin()
		preload("trail_locks.gd").new(self).beard()
		var knot:=Vector3(.0,-.295,-.378) if id==GUS else Vector3(.0,-.238,-.321)
		beard=flexible(c._head,Flex.new(knot,Vector3.DOWN,Vector3.RIGHT,.236,.675,-.76,.449))
	if id in [VEGA,RIO]:
		for i in (3 if id==VEGA else 7):
			var plume:Node3D=c._part(c._head,"Plume",Vector3(.018*(i-2),.317 if id==VEGA else .172,-.031))
			crests.append(plume)
			c._begin()
			var raven:=id==VEGA
			var end:=Vector3(.086*(i-1),.127-.034*i,.056+i*.047)
			if not raven:
				var depth:float=[.205,.334,.411,.434,.432,.37,.341][i]
				var rise:float=[.406,.367,.31,.228,.151,.053,-.017][i]
				end=Vector3(.082*sin(2.48*i)-.019,rise,depth)
			var tone:=deep if i%3==0 else fur
			if id==RIO:tone=["b84121","d25a2f","9e341e","e28132","a93b1e","923621","c44223"][i]
			_plume(end,i,tone)
			c._commit(plume)

func _plume(end:Vector3,index:int,tone:String)->void:
	var raven:=id==VEGA
	# A rooster-like comb reads as one continuous wedge from the side.
	# Overlap separate flame shapes on a curve, with a soft split tip.
	var mid:=end*.5+Vector3(.012*cos(index),.042 if raven else .121,-.039 if raven else -.085)
	var up:=Vector3(.694+.219*sin(index*2.76),.144,-.213).normalized()
	if raven:up=Vector3(.446*sin(2.*index),.79,-.72)
	var w:=.016 if raven else .064-.002*index
	Plumes.feather(c,Vector3.ZERO,mid,end,up,w,Color(tone),index,2)
	if c._hero:
		var shift:=mid.normalized().cross(up).normalized()*w
		var tint:=Color(tone).darkened(.111)
		Plumes.feather(c,mid*.436+shift*.183,mid.lerp(end,.326)+shift*.874,end+shift*.483,up,w*.23,tint,index+9,0)
		Plumes.feather(c,mid*.653-shift*.362,mid.lerp(end,.448)-shift*.887,end-shift*.678,up,w*.211,tint.lightened(.065),index+7,0)

func _fan_ear(s:float)->void:
	# A swept pinna on its own root leaves the horns fixed as the ears fold.
	var bison:=id==GUS
	var small:=id==KIP
	var root:=Vector3(.472*s,-.024,-.229) if bison else Vector3(.245*s,.121,-.028 if small else .042)
	var ear:Node3D=c._part(c._head,"Pinna",root)
	soft_ears.append(ear)
	var d:=.238 if bison else .339 if small else .557
	var half:=.089 if bison else .089 if small else .131
	var tint:=Color("9d4934" if bison else "d87954" if small else "fac490")
	var angle:=.047 if bison else .527 if small else .416
	var tilt:=Basis(Vector3.BACK,s*angle)
	var sides:=38 if c._hero else 15
	var rows:=21 if c._hero else 8
	c._begin()
	var g:Array=c._geo[WOOD]
	c._grid(sides,rows,func(u,v):
		var a:float=u*TAU
		var r:float=pow(maxf(.0001,sin(v*PI)),.563 if bison else .884)
		var py:float=sin(a)*half*r+.028*sin(v*PI*1.5)-.021*sin(PI*v)
		var pz:float=cos(a)*half*r*.87
		if pz<0.:pz+=pow(cos(a),4.)*half*r*.463
		var curl:float=.055*v*v if not bison else -.045*v
		return tilt*Vector3((d*v-.038)*s,py,pz*(-s)+curl),fur,WOOD)
	for k in g[0].size():
		var u:=float(k%(sides+1))/sides
		var v:=float(k/(sides+1))/rows
		var edge:=smoothstep(.48,.709,s*cos(TAU*u))*smoothstep(.0,.21,v)*(1.-smoothstep(.699,.918,v))
		g[2][k]=Color(fur).lerp(tint,edge)
	if c._hero:
		var rng:=RandomNumberGenerator.new()
		rng.seed=575+id
		var last_root:int=g[0].size()-1
		for k in 287:
			var j:=rng.randi_range(1,last_root)
			var p:Vector3=g[0][j]
			_fiber(g,p,g[1][j],rng.randf_range(.018,.041),.00189,tilt*Vector3(s,.16,.1),g[2][j],.28,false)
	c._commit(ear)

func _ear(s:float)->void:
	if id in [VEGA,RIO,MICA]:return
	if id in [DASH,KIP,GUS]:_fan_ear(s)
	var ear:Node3D=c._part(c._head,"Ear",Vector3(.245*s,.205,0.))
	c._ears.append(ear)
	c._begin()
	match id:
		MAPLE,PIP:
			if id==PIP:ear.position=Vector3(.416*s,.002,-.061)
			if id==MAPLE:ear.position=Vector3(.331*s,.347-s*.042,-.015)
			_round_ear(s)
		JUNE:
			ear.position=Vector3(.066*s,.219,.037)
			_long_ear(s,true)
		GUS:
			ear.position=Vector3(.365*s,.098,-.249)
			_horn([Vector3(-.035*s,-.02,.018),Vector3(.289*s,-.008,-.026),
				Vector3(.405*s,.194,.003),Vector3(.298*s,.363,.056)],
				.119,.009,"edbd89","663c28",11)
		DASH,KIP:
			ear.position=Vector3(.133*s,.244,-.009)
			var prong:=id==DASH
			var col:="694630" if prong else "967456"
			var h:=.56 if prong else .416
			_horn([Vector3(0.,-.039,-.008),Vector3(s*(.132 if prong else .063),h*.47,.011),
				Vector3((.167 if prong else .128)*s,h*.966,.067),Vector3(-.023*s,h,.169 if prong else .268)],.069 if prong else .052,.004,col,"342419",14)
			if prong:
				_horn([Vector3(s*.068,h*.43,.025),Vector3(s*.123,h*.48,.014),
					Vector3(s*.177,h*.634,-.071),Vector3(s*.213,h*.697,-.087)],.049,.004,col,"342419",5)
		FERN,SCOUT,RIFF:
			ear.position=Vector3(.301*s,.214,.024)
			if id==SCOUT:ear.position=Vector3(.262*s,.249,.029)
			_long_ear(s,false)
	if id==JUNE:
		fabric.append(flexible(ear,Flex.new(Vector3(.0,.073,.0),Vector3.UP,Vector3.RIGHT,.893,.676,-.72,-.907*s)))
	else:
		c._commit(ear)

func _round_ear(s:float)->void:
	var radius:=.609 if id==PIP else .858
	var outer:=cream if id==RIFF else fur
	var inner:="3a2720" if id==MAPLE else "9f5437"
	var lip:="31241d" if id==MAPLE else deep
	# A single profile folds inward at the rim. The concha has a recess,
	# a crescent-shaped inner fold and a darker edge toward the opening.
	var profile:=[Vector2(.0,.056),Vector2(.018,.056),Vector2(.035,.062),
		Vector2(.05,.071),Vector2(.057,.083),Vector2(.061,.092),
		Vector2(.067,.098),Vector2(.073,.1),Vector2(.079,.097),
		Vector2(.085,.091),Vector2(.094,.081),Vector2(.107,.063),
		Vector2(.116,.039),Vector2(.118,.018),Vector2(.115,-.01),
		Vector2(.105,-.038),Vector2(.081,-.065),Vector2(.05,-.084),Vector2(.0,-.092)]
	var colors:=[Color(inner).darkened(.32),Color(inner).darkened(.17),Color(inner),
		Color(inner).lightened(.053),Color(inner),Color(lip).lightened(.071),Color(lip),
		Color(lip),Color(lip).lightened(.08),Color(outer),Color(outer),Color(outer)]
	var rows:=profile.size()-1
	var steps:=46 if c._hero else 19
	var g:Array=c._geo[WOOD]
	var index:int=g[0].size()
	var frame:=Basis(Vector3.UP,-.214*s)
	c._grid(steps,rows,func(u,v):
		var ring:Vector2=profile[roundi(v*rows)]
		var x:float=-sin(TAU*u)
		var y:float=cos(TAU*u)
		var modulation:=.014*ring.x*sin(TAU*u*5.)+.009*ring.x*cos(TAU*u*11.)
		var r:=ring.x+modulation
		return frame*Vector3(x*r*(1.+.06*y),y*r*1.047+.009,-ring.y-.016*s*r*x)*radius,
		outer,WOOD)
	for j in rows+1:
		var tone:Color=colors[mini(j,colors.size()-1)]
		for i in steps+1:g[2][index+j*(steps+1)+i]=tone
	if c._distant:return
	if not c._hero:return
	var rng:=RandomNumberGenerator.new()
	rng.seed=117833+id
	for k in 482:
		var a:float=rng.randf_range(.0,TAU)
		var radial:=Vector3(cos(a)*s,sin(a),0.)
		var drift:=Vector3(-sin(a)*s,cos(a),0.)
		var b:=rng.randf_range(-1.16,.606)
		var z:=.079*sin(b)+.009
		var reach:=.028*cos(b)+.088
		var p:=radial*reach+Vector3(.0,.009,z)
		var unit:=frame*(radial*cos(b)+Vector3.BACK*sin(b))
		var len:=rng.randf_range(.012,.041)
		var tint:=Color(outer).darkened(rng.randf_range(-.068,.11))
		_fiber(g,frame*p*radius,unit,len*radius,rng.randf_range(.0012,.0034),frame*(drift*.32+Vector3.BACK),tint,.3,false)

func _horn(curve:Array,r0:float,r1:float,tint:String,end_tint:String,score:int)->void:
	var station:=PackedVector3Array()
	var frame:Array[Basis]=[]
	var steps:=92 if c._hero else 18
	var rings:=34 if c._hero else 12
	for j in steps+1:
		var t:=float(j)/steps
		var rev:=1.-t
		var p:Vector3=curve[0]*rev*rev*rev+curve[1]*3.*rev*rev*t+curve[2]*3.*rev*t*t+curve[3]*t*t*t
		var axis:Vector3=(curve[1]-curve[0])*rev*rev+(curve[2]-curve[1])*2.*rev*t+(curve[3]-curve[2])*t*t
		axis=axis.normalized()
		# Maintain a coherent cross section as the horn hooks back.
		var x:Vector3=axis.cross(Vector3.BACK).normalized()
		frame.append(Basis(x,axis,x.cross(axis)))
		station.append(p)
	var g:Array=c._geo[KERATIN]
	var index:int=g[0].size()
	c._grid(rings,steps,func(u,v):
		var j:=roundi(v*steps)
		var width:float=lerpf(r0,r1,pow(v,1.21))
		var phase:float=TAU*v*score+.154*sin(TAU*u*4.-v*5.7)+.067*sin(31.*v)
		var base:float=1.-smoothstep(.137,.827,v)
		var ridge:float=(.036*cos(phase)+.017*sin(2.*phase))*base if c._hero else .0
		var flute:=.011*sin(TAU*u*7.+v*1.6)+.007*cos(TAU*u*12.-v*4.3)
		width*=1.+ridge+flute+.082*exp(-pow((v-.134)*23.,2.))
		if j==steps:width=0.
		return station[j]+frame[j]*Vector3(sin(TAU*u),0.,cos(TAU*u))*width,tint,KERATIN)
	for j in steps+1:
		var t:=float(j)/steps
		var ring:=cos(TAU*t*score)*(1.-smoothstep(.01,.74,t))
		var color:=Color(tint).lerp(Color(end_tint),smoothstep(.26,.93,t))
		color=color.darkened(.126*(1.-ring)*(1.-t))
		for i in rings+1:
			var az:=TAU*i/rings
			var stripe:=.054*sin(11.*az+t*5.)+.021*sin(15.*az-12.*t)
			g[2][index+j*(rings+1)+i]=color.darkened(stripe*(1.-t*.67))

func _long_ear(s:float,rabbit:bool)->void:
	# Outer hull, folded rim and recessed pink lining share an unbroken
	# surface. Taper at the base follows the ear as it swivels under load.
	var rim:=[Vector2(.0,.51),Vector2(.26,.53),Vector2(.43,.63),
		Vector2(.55,.76),Vector2(.61,.91),Vector2(.65,1.),
		Vector2(.70,1.022),Vector2(.74,1.),Vector2(.798,.919),
		Vector2(.88,.813),Vector2(.95,.573),Vector2(.99,.264),
		Vector2(1.,.0),Vector2(.968,-.315),Vector2(.88,-.539),
		Vector2(.746,-.648),Vector2(.51,-.739),Vector2(.0,-.824)]
	var lining:=Color("ed9674") if rabbit else Color("f7aa8b")
	var tone:=[lining.darkened(.23),lining.darkened(.125),lining,lining.lightened(.043),
		lining.darkened(.11),Color(fur).darkened(.29),Color(fur).lightened(.06),
		Color(fur),Color(fur),Color(deep),Color(deep)]
	var rings:=rim.size()-1
	var sides:=48 if c._hero else 24
	var g:Array=c._geo[WOOD]
	var index:int=g[0].size()
	var span:=.508 if rabbit else .289 if id==FERN else .203 if id==RIFF else .257
	var start:=.454 if rabbit else .113 if id==FERN else .063 if id==RIFF else .118
	var width:=.149 if rabbit else .176 if id==FERN else .128 if id==RIFF else .139
	var depth:=.091 if rabbit else .114
	var coord:=func(u:float,profile:Vector2)->Vector3:
		var dy:float=profile.x*cos(TAU*u)
		var dx:float=-profile.x*sin(TAU*u)
		var t:=.5+.5*dy
		var reach:float=1.+.245*dy if rabbit else 1.-.526*dy
		var y:=start+span*dy
		var x:=t*s*(.058 if rabbit else .136 if id==FERN else .063)+dx*width*reach
		var z:float=-depth*profile.y*(1.-.614*dy*dy)+(.051 if not rabbit else -.051)*t*t+.014*s*dx
		if rabbit:
			var roll:=-s*(.213+.357*t-.156*dy*dy)
			var sweep:=Vector3(s*.029*t,y,.053*sin(PI*t))
			var lobe:=Vector3(dx*width*reach,.0,z-.052*dy*t)
			return sweep+Basis(Vector3.UP,roll)*lobe
		if id==SCOUT:x-=s*.067*pow(t,5.)
		return Vector3(x,y,z)
	c._grid(sides,rings,func(u,v):
		return coord.call(u,rim[roundi(v*rings)]),deep,WOOD)
	for j in rings+1:
		var color:Color=tone[mini(j,tone.size()-1)]
		if not rabbit and j>=11:
			if id==FERN:color=Color("8d381e")
			elif id==RIFF:color=Color("935533")
		if rabbit:
			if j<5:color=color.lerp(Color("ffe9c9"),.64)
			elif j>=9:color=color.lerp(Color("bd6d39"),.84)
		for i in sides+1:
			var y:=cos(TAU*i/sides)
			var tint:Color=color.darkened(.061-.059*y)
			if not rabbit and j>=11:
				var dark:=smoothstep(.018,.735,rim[j].x*y)
				if id==SCOUT:
					tint=Color("63331e").lerp(Color("211618"),dark)
				else:
					tint=tint.lerp(Color(deep),dark)
				if id==RIFF:tint=tint.lerp(Color("eac698"),smoothstep(.753,1.,rim[j].x))
			if j>4 and j<=10:
				var tip:=smoothstep(.65,.92,y)
				tint=tint.lerp(Color(deep),tip)
			g[2][index+j*(sides+1)+i]=tint
	if c._hero:
		# Short guard hairs trace both sides of the inner fold and crown.
		var rng:=RandomNumberGenerator.new()
		rng.seed=93711+id
		for k in 321:
			var u:=rng.randf()
			var band:=rng.randf_range(3.0,11.96)
			var j:=int(band)
			var line:Vector2=rim[j].lerp(rim[j+1],band-j)
			var p:Vector3=coord.call(u,line)
			var outward:Vector3=coord.call(u+.0001,line)-p
			var ahead:Vector3=coord.call(u,rim[j+1])-p
			var normal:=outward.cross(ahead).normalized()
			var motion:=Vector3(.18*sin(TAU*u),.942,.062)+normal*.081
			var dye:Color=tone[mini(j,tone.size()-1)]
			var v:=cos(TAU*u)
			if j>4 and j<=10:dye=dye.lerp(Color(deep),smoothstep(.65,.92,v))
			var len:=rng.randf_range(.018,.045)*(.89 if j>5 else 1.)
			_fiber(g,p,normal,len,rng.randf_range(.0016,.0037),motion,dye,.54,false)
	if id==SCOUT:
		# A bobcat's ear ends in a short silky brush, tapered to fine hairs.
		for i in (22 if c._hero else 4):
			var a:=i*2.399
			var root:=Vector3(s*(.064+.019*sin(a)),.34+.014*cos(3.*a),.034+.016*cos(a))
			var out:=Vector3(s*(.011+.014*cos(a)),.055,.013)
			root.x-=s*.06
			out.x-=s*.029
			var end:=Vector3(s*(.008+.024*cos(a)),.129+.027*sin(4.*a),.055+.027*cos(a))
			var brush:=PackedVector3Array()
			for k in 8:
				brush.append(root+Vector3.ZERO.bezier_interpolate(out,.66*end,end,k/7.))
			_stroke(brush,.0034 if c._hero else .007,"1f1713",SOFT,.992,true)

# A turned, uneven crown and rolled felt brim with separate welt and hatband.
# The front sweep and side drop set a different silhouette for every hat.
func _hat()->void:
	if id==PIP:
		_cap()
		return
	var bear:=id==MAPLE
	var fox:=id==FERN
	var canvas:=id==RIFF
	var crown:=.343 if bear else .339 if fox else .348 if canvas else .343
	var reach:=.546 if bear else .712 if fox else .475 if canvas else .736
	var height:=.302 if bear else .169 if fox else .146 if canvas else .217
	var top:=.555 if bear else .531 if fox else .437 if canvas else .526
	var cloth:="875436" if bear else "c59e65" if fox else "a57447" if canvas else "cca575"
	var lining:="6d4022" if bear else "a97749" if canvas else "bc8648"
	var tape:="674122" if bear else "954e28" if fox else "8b5027" if canvas else "cd5028"
	var roll:=.011 if bear else .008
	var tilt:=-.276 if bear else .193 if fox else .123 if canvas else -.108
	var curve:=func(a:float,r:float)->Vector3:
		var t:=smoothstep(crown*.79,reach,r)
		var v:float=cos(a)
		var x:float=sin(a)
		var bend:=.018*sin(3.*a+.3)-(.018 if bear else .063 if canvas else .107)*maxf(.0,v+.18)
		if id==MICA:
			bend+=.066*sin(2.*a+.018)-.044*cos(3.*a-.731)-.083-.021*sin(5.*a)
			bend+=.052*maxf(.0,-v)
			r+=t*(.015*cos(3.*a+.167)+.011*sin(5.*a))
		if fox:bend+=.023*sin(a*2.-.34)
		if canvas:bend+=.095*pow(maxf(.0,-v),3.)+.063*sin(2.*a+.35)
		var p:=Vector3(x*r,height+bend*t+tilt*r*x-.023*minf(.0,v)*t,.018+r*v*(1.03 if bear else .94))
		return p
	var width:=96 if c._hero else 32
	for i in 48:
		for r:float in [.0,.34,.69,.931,1.]:
			shade.under.append(curve.call(TAU*i/48.,lerpf(crown*.694,reach,r))+Vector3.DOWN*roll)
	var brim_finish:=PackedVector2Array([Vector2(.0,-roll),Vector2(.34,-roll),Vector2(.69,-roll),
		Vector2(.931,-roll),Vector2(.985,-roll),Vector2(.998,-roll*.73),Vector2(1.,.0),Vector2(.998,roll*.73),
		Vector2(.985,roll),Vector2(.956,roll),Vector2(.927,roll),Vector2(.761,roll),Vector2(.501,roll),
		Vector2(.243,roll),Vector2(.0,roll)])
	c._grid(width,brim_finish.size()-1,func(u,v):
		var row:=brim_finish[roundi(v*(brim_finish.size()-1))]
		return curve.call(u*TAU,lerpf(crown*.694,reach,row.x))+Vector3.UP*row.y,cloth,CLOTH)
	var shape:=PackedVector2Array([Vector2(.999,-.06),Vector2(1.,.0),Vector2(1.,.032),Vector2(.999,.162),
		Vector2(.937,.384),Vector2(.824,.836),Vector2(.788,.912),Vector2(.756,.953),Vector2(.654,.985),
		Vector2(.581,.994),Vector2(.44,.982),Vector2(.37,.96),Vector2(.204,.934),Vector2(.0,.913)])
	var cap:=func(a:float,r:float,level:float)->Vector3:
		var at:=Vector3(sin(a)*crown*r,lerpf(height,top,level),.018+crown*r*.967*cos(a))
		at.y+=tilt*at.x+.014*sin(3.*a)*smoothstep(.25,.84,level)*r
		if id==MICA:
			var crush:=smoothstep(.213,.902,level)*r
			at+=Vector3(sin(a),.26,cos(a))*crush*(.016*sin(a*6.+.83)+.014*sin(a*3.+4.*level))
			at.y+=.018*cos(2.*a+.611)*crush
		return at
	c._grid(width,shape.size()-1,func(u,v):
		var q:=shape[roundi(v*(shape.size()-1))]
		return cap.call(TAU*u,q.x,q.y),cloth,CLOTH)
	var style:=PackedVector2Array([Vector2(.968,.065),Vector2(1.029,.066),Vector2(1.03,.076),Vector2(1.003,.268),
		Vector2(.997,.28),Vector2(.946,.28)])
	c._grid(width,style.size()-1,func(u,v):
		var q:=style[roundi(v*(style.size()-1))]
		return cap.call(TAU*u,q.x,q.y),tape,CLOTH)
	if c._hero:
		if id in [MICA,FERN,MAPLE]:
			var rng:=RandomNumberGenerator.new()
			rng.seed=888
			var data:Array=c._geo[CLOTH]
			for j in (1870 if id==MICA else 511):
				var a:=rng.randf_range(-PI,PI)
				var x:=Vector3(sin(a),.06,cos(a))
				var p:Vector3=curve.call(a,reach-.003)
				var length:=rng.randf_range(.009,.016)
				var r:=.0011
				if id==MICA:
					# Threads pull out unevenly where the turned brim and
					# crown show wear. The loose ends follow the bias.
					length*=1.5+2.8*pow(.5+.5*sin(18.*a+cos(6.*a)),3.)
					r=.0021
					if j%3==0:
						var q:=shape[rng.randi_range(5,10)]
						p=cap.call(a,q.x,q.y)
						x.y=.714
					else:
						p.y+=rng.randf_range(-roll,roll)
				var drift:=Vector3(cos(a),rng.randf_range(-.89,1.2),-sin(a))
				_fiber(data,p,x,length,r,drift,Color(cloth).lightened(rng.randf_range(-.12,.39)),.58,false)
		var seam:=PackedVector3Array()
		for j in width+1:
			var a:=TAU*j/width
			var q:Vector3=curve.call(a,reach-.017)
			seam.append(q+Vector3.UP*roll)
			if not j%2:
				var p:Vector3=curve.call(a-.031,reach-.028)
				var h:Vector3=curve.call(a+.033,reach-.028)
				taper(p+Vector3.UP*roll,h+Vector3.UP*roll,.0019,.0018,"ffe2a6",CLOTH)
		_stroke(seam,.0027,lining,CLOTH,.016)
	if bear:
		for a:float in [PI-1.31,PI-.62,PI+.62,PI+1.31]:
			var at:Vector3=cap.call(a,1.029,.173)
			var out:=Vector3(sin(a),.13,cos(a))
			taper(at-out*.007,at+out*.005,.019,.016,"de9f45",ALLOY)
		var at:Vector3=cap.call(PI,.918,.654)
		taper(at+Vector3.BACK*.021,at+Vector3.FORWARD*.005,.031,.027,"f8be51",ALLOY)
		for s:float in [-1.,1.]:
			dot(at+Vector3(.008*s,.0,-.005),.004,"5c361d",SOFT)
	if fox:
		for s:float in [-1.,1.]:
			var p:=Vector3(.103*s,height+.064+.103*tilt*s,-.289)
			var axis:=Basis(Vector3.UP,-s*.271)*Basis(Vector3.RIGHT,.369)
			taper(p+axis.z*.046,p-axis.z*.031,.097,.096,"5f331d",SOFT)
			taper(p-axis.z*.029,p-axis.z*.041,.096,.096,"b88954",ALLOY)
			ball(p-axis.z*.042,Vector3(.088,.088,.02),"172339",JEWEL,axis)
			if c._hero:
				c._grid(56,12,func(u,v):
					var r:float=.088+.004*cos(TAU*v)
					return p+axis*Vector3(r*sin(TAU*u),r*cos(TAU*u),-.043+.004*sin(TAU*v)),"d69d52",ALLOY)
				taper(p+axis*Vector3(s*.099,.0,.0),p+axis*Vector3(s*.132,.0,.003),.027,.022,"a66539",SOFT)
		taper(Vector3(-.036,height+.079,-.314),Vector3(.036,height+.079,-.314),.012,.012,"906233",ALLOY)

func _cap()->void:
	# The cap sits on a full otter skull. Back panels follow the occiput,
	# with room for guard hairs, a half-round opening and a leather slide.
	var surface:=func(a:float,t:float)->Vector3:
		var side:=sin(a)
		var rear:=cos(a)
		var back:=smoothstep(-.76,.74,rear)
		var open:=sqrt(maxf(.0,1.-pow(side/.359,2.)))*smoothstep(.86,.92,rear)
		var rise:=sin(t*PI*.5)
		var r:=cos(t*PI*.5)
		var y0:=.102-.086*rear+.148*open
		var h:=lerpf(y0,.391,rise)
		var cupping:=pow(absf(cos(3.*a)),.55)
		var bulge:float=(.012*cupping-.003)*(.45+.55*rise)
		var y:=h+bulge*r*rise
		var ellipse:=sqrt(maxf(.0,1.-pow(h/.391,2.)))
		var x:float=lerpf(.456*r,.483*ellipse,back)+bulge*r
		var z:float=lerpf(.4*r,.443*ellipse,back)+bulge*r
		return Vector3(side*x,y,rear*z)
	# A raised paw can meet the low side panels when Pip turns back.
	for i in 48:
		for j in 3:shade.under.append(surface.call(TAU*i/48.,j*.102))
	var panels:=108 if c._hero else 48
	c._grid(panels,23 if c._hero else 12,func(u,v):
		return surface.call(TAU*u,v),"d0492b",CLOTH)
	var border:=PackedVector3Array()
	var topstitch:=PackedVector3Array()
	for j in panels+1:
		var a:=TAU*j/panels
		var p:Vector3=surface.call(a,.0)
		border.append(p)
		topstitch.append(surface.call(a,.025)+Vector3(sin(a),.35,cos(a))*.001)
	_stroke(border,.008,"a63720",CLOTH,.0)
	if c._hero:_stroke(topstitch,.0029,"ee7540",CLOTH,.0)
	var strap:=func(f:float)->Vector3:
		return Vector3(f*.186,.044+.003*sin(3.*f),.446-.036*f*f)
	c._grid(28 if c._hero else 10,4,func(u,v):
		return strap.call(2.*u-1.)+Vector3.UP*(v-.5)*.053,"70361e",SOFT,false)
	for s:float in [-1.,1.]:
		var seam:=PackedVector3Array()
		for j in 23:
			var f:=j/11.-1.
			seam.append(strap.call(f)+Vector3.UP*.026*s)
			if c._hero and j%2:
				var d:=Vector3(.0,.017*s,.002)
				taper(strap.call(f-.045)+d,strap.call(f+.038)+d,.0015,.0015,"dba56c",CLOTH)
		_stroke(seam,.0038,"572718",SOFT,.08)
	var buckle:=PackedVector3Array()
	for p:Vector2 in [Vector2(-.60,-.032),Vector2(-.60,.032),Vector2(-.21,.032),Vector2(-.21,-.032),Vector2(-.60,-.032)]:
		buckle.append(strap.call(p.x)+Vector3(.0,p.y,.007))
	for i in 4:
		taper(buckle[i],buckle[i+1],.006,.006,"e1ac65",ALLOY)
		if c._hero:dot(buckle[i],.006,"e1ac65",ALLOY)
	var pivot:Vector3=strap.call(-.404)+Vector3.BACK*.008
	taper(pivot-Vector3.UP*.03,pivot+Vector3.UP*.03,.005,.005,"da9f48",ALLOY)
	taper(pivot,pivot+Vector3(.031,.0,.004),.005,.004,"966033",ALLOY)
	if c._hero:
		for i in 4:
			var center:Vector3=strap.call(.04+.17*i)
			dot(center+Vector3.BACK*.002,.006,"281917",SOFT)
		var keeper:Vector3=strap.call(-.713)+Vector3.BACK*.002
		taper(keeper-Vector3.UP*.028,keeper+Vector3.UP*.028,.009,.008,"b85b2c",SOFT)
	var edge:=func(x:float,t:float)->Vector3:
		var root:Vector3=surface.call(PI-1.084*x,.0)
		var arch:=1.-x*x
		var tip:=Vector3(root.x+.047*x*arch,root.y+.028*arch-.011*x*x,root.z-.211*arch)
		root+=Vector3(.0,.0,.026)
		return root.lerp(tip,t)+Vector3.UP*.014*sin(t*PI)*arch
	for i in 25:
		for j in 5:shade.under.append(edge.call(i/12.-1.,j*.25)+Vector3.DOWN*.009)
	for s:float in [-1.,1.]:
		c._grid(52 if c._hero else 20,9,func(u,v):
			return edge.call(s*(2.*u-1.),v)+Vector3.UP*s*.009,"d55c2c" if s>0. else "a5341d",CLOTH,false)
	var line:=PackedVector3Array()
	for j in 49:
		var f:=j/24.-1.
		line.append(edge.call(f,1.))
	_stroke(line,.011,"dc602e",CLOTH,.04)
	ball(Vector3(.0,.396,.0),Vector3(.031,.014,.031),"a73a1c",CLOTH)
	if c._hero:
		# Paired rows of topstitching sink into each seam. The inset
		# breathers sit in a plane tangent to each individual panel.
		for i in 6:
			var a:float=TAU*(i+.5)/6.
			for s:float in [-1.,.0,1.]:
				var cord:=PackedVector3Array()
				for j in 24:
					var t:=.972*j/23.
					var angle:=a+.022*s/maxf(.21,cos(t*PI*.5))
					var p:Vector3=surface.call(angle,t)
					cord.append(p+p.normalized()*.001)
				_stroke(cord,.0038 if not s else .002,"8e321c" if not s else "f2995a",CLOTH,.128)
			var spot:Vector3=surface.call(a+.521,.549)
			var z:=spot.normalized()
			var x:=z.cross(Vector3.UP).normalized()
			var y:=z.cross(x)
			var ring:=PackedVector3Array()
			for k in 12:ring.append(spot+.012*(cos(TAU*k/11.)*x+sin(TAU*k/11.)*y))
			_stroke(ring,.0036,"ad311b",CLOTH,.0)
			taper(spot,spot+z*.003,.009,.009,"613224",SOFT)
		for j in 2:
			var line2:=PackedVector3Array()
			for i in 54:line2.append(edge.call(2.*i/53.-1.,.94-.062*j)+Vector3.UP*.01)
			_stroke(line2,.0018,"fe9a63",CLOTH,.35)
	var axis:=Basis(Vector3.RIGHT,.778)
	var center:Vector3=surface.call(PI,.28)
	center+=axis*Vector3.FORWARD*.006
	ball(center,Vector3(.071,.06,.017),"eaaa51",CLOTH,axis)
	# The embroidered pine follows the slope of the front cap panel.
	for j in 3:
		var w:=.023+.007*j
		var h:=.006-j*.021
		c._grid(12 if c._hero else 5,6,func(u,v):
			var y:float=h+.041*v
			var x:float=w*(1.-v)*cos(TAU*u)
			var z:float=-.017-.003*j+.007*sin(TAU*u)*(1.-v)
			return center+axis*Vector3(x,y,z),"254f42",CLOTH)

func _ear_flex(t:float,steer:float,pace:float,brake:float,load:float,air:float,hit:float)->void:
	var dt:=t-_ear_clock
	_ear_clock=t
	for j in 2:
		var s:=1. if j else -1.
		var flick:=pow(maxf(.0,sin(t*2.677-1.171*s)),14.)
		var wind:=.091*pace*sin(11.821*t+s*2.29)+.056*cos(6.775*t-s*1.691)
		var target:float=wind+.232*pace-.39*brake+.83*load-.47*air+.73*hit+.294*steer*s
		target+=.104*c._neck_v.x-.047*c._neck_v.z*s-.226*flick-.045
		target=clampf(target,-.91,.879)
		if dt<.0 or dt>.169 or t<.001:
			_bend[j]=target
			_spring[j]=.0
		elif dt>.0:
			var steps:=ceili(dt*95.)
			var h:=dt/steps
			for i in steps:
				_spring[j]+=((target-_bend[j])*(169.+s*19.)-_spring[j]*10.1)*h
				_bend[j]=clampf(_bend[j]+h*_spring[j],-.98,.98)
		_roll[j]=.249+.14*flick+.29*steer*s+.049*sin(6.1*t+1.969*s)
		Flex.drive(fabric[j],_bend[j],_roll[j])

func _whisk(t:float,steer:float,pace:float,brake:float,load:float,air:float,hit:float)->void:
	var dt:=t-beard_time
	beard_time=t
	var tilt:=Vector2(c._head.rotation.x,c._head.rotation.y)
	var delta:=Vector2.ZERO if dt<=.0 or dt>.139 else (tilt-beard_last)/dt
	beard_last=tilt
	var fold:float=.186-.282*pace+.138*sin(10.11*t)*pace+.52*brake-.327*air+.492*load
	var target:=Vector2(fold-.417*tilt.x+.052*delta.x,.251+.315*steer+.627*hit-.073*delta.y)
	target=target.clamp(Vector2.ONE*-.876,Vector2.ONE*.819)
	if dt<.0 or dt>.139 or t<.001:
		beard_arc=target
		beard_speed=Vector2.ZERO
	elif dt>.0:
		var steps:=ceili(dt*96.)
		var h:=dt/steps
		var pull:=117. if id==GUS else 164.
		for i in steps:
			beard_speed+=((target-beard_arc)*pull-beard_speed*11.4)*h
			beard_arc+=beard_speed*h
	Flex.drive(beard,beard_arc.x,beard_arc.y)

func react(t:float,steer:float,pace:float,brake:float,load:float,air:float,hit:float)->void:
	var cycle:=t+id*1.37
	if beard:_whisk(t,steer,pace,brake,load,air,hit)
	if brim:
		var tip:=.017*sin(cycle*5.7)*pace-.027*load+.04*air
		# Mica tips the floppy sunhat clear of the eyes for the grid glance.
		if id==MICA and c._distant:
			tip+=.196*smoothstep(.41,1.13,absf(c._neck.y))*(1.-smoothstep(2.1,2.65,t))
		brim.rotation=Vector3(tip,0.,-.023*steer)
	if hat_motion:
		hat_motion.update(t,pace,steer,brake,air,load,hit,c._neck_v)
		hat_motion.pose(hat_cloth,.0,.0)
	if id==JUNE:_ear_flex(t,steer,pace,brake,load,air,hit)
	for i in c._ears.size():
		var s:= -1. if i==0 else 1.
		var wave:=sin(cycle*8.+i*1.04)
		var ear:Node3D=c._ears[i]
		if id==JUNE:
			var flick:=pow(maxf(.0,sin(4.27*t-s*.89)),12.)
			ear.rotation=Vector3(1.314+.13*pace-.139*brake-.083*load+.101*air+.044*wave+.093*flick-.139*s,s*.241,-.058*s+.048*wave+.113*steer+.13*hit+s*.078*flick)
		elif id in [DASH,KIP,GUS]:
			ear.rotation=Vector3.ZERO
		else:
			ear.rotation=Vector3(.091*pace-.135*load+.044*wave,0.,-.179*s+.044*wave-.051*c._neck_v.z)
	for j in crests.size():
		var ripple:=.049*sin(cycle*7.744-.877*j)+.016*sin(cycle*15.67-j*.74)
		var fold:=.212*pace+.354*load-.249*brake-.236*air
		var delay:float=.053*(c._neck_v.x+c._neck_v.z*.33)
		crests[j].rotation=Vector3(clampf(fold+delay+ripple,-.469,.493),-.142*steer-.081*ripple,.139*steer-.351*ripple)
	var period:=3.03+fposmod(id*.754,1.31)
	var blink:=smoothstep(.009,.082,absf(fposmod(cycle,period)-2.016))
	c._head.rotation.x+=CHIN[id]
	for j in soft_ears.size():
		var side:float=1. if j else -1.
		var flutter:=.073*sin(t*7.55+side)+.036*sin(t*12.41+side)
		soft_ears[j].rotation=Vector3(.0,side*(.23*pace-.144*brake),side*(flutter*pace-.153*air+.197*load))
	if id==SCOUT and t<1.1:
		c._head.rotation.z+=.109*sin(PI*t/1.1)
	if id==RIO:
		c._head.position.y+=.022*sin(12.566*t+.28)
		c._head.rotation.x+=.037*sin(12.566*t)
	if id in [GUS,MICA]:c._head.rotation.z*=.61

	if id==JUNE:c._head.rotation.z+=.052*sin(cycle*4.16)
	if id==PIP:c._driver.rotation.z+=.044*pace*sin(t*5.36)
	var focus:=.054*sin(cycle*2.71)+steer*.252-hit*.084
	var gaze_y:=-brake*.061+.078*air+.034*cos(cycle*2.38)
	for i in 2:
		var s:= -1. if i==0 else 1.
		var squint:float=REST_LID[id]+.137*brake+.23*absf(hit)+.082*load
		var alert:=.11*air+.063*sin(cycle*3.71)
		var wink:=.0
		if i and id in [PIP,RIFF,SCOUT,DASH] and t<2.:
			wink=.91*(1.-smoothstep(.027,.169,absf(t-.64-.08*(id%4))))
		irises[i].rotation=Vector3(gaze_y*.59+.019,s*CONVERGENCE[id]-focus*.59,0.)
		var shut:=1.-clampf(blink*(1.-squint+alert)*(1.-wink),0.,1.)
		eyelids[i].set_blend_shape_value(0,1.-absf(shut*2.-1.))
		eyelids[i].set_blend_shape_value(1,maxf(0.,shut*2.-1.))

# Layer a reaction over the physical animation. Use signed, bounded
# inputs so a brief anticipation can lead a stronger response.
func emote(lift:float,look:float,open:float,smile:float,blink:float,ears:float)->void:
	lift=clampf(lift,-1.,1.)
	look=clampf(look,-1.,1.)
	ears=clampf(ears,-1.,1.)
	blink=clampf(blink,.0,1.)
	open=clampf(open,-1.,1.)
	smile=clampf(smile,-1.,1.)
	if beak:
		# Sample the arc of the hinge in two steps in each direction.
		# The upper edges of the soft palate stay anchored to the face.
		var gap:=clampf(open+.149*smile,-1.,1.)
		lips.set_blend_shape_value(0,maxf(.0,-2.*gap-1.))
		lips.set_blend_shape_value(1,maxf(.0,1.-absf(2.*gap+1.)))
		lips.set_blend_shape_value(2,maxf(.0,1.-absf(2.*gap-1.)))
		lips.set_blend_shape_value(3,maxf(.0,2.*gap-1.))
	else:
		# Bilinear weights and the residual neutral shape sum to exactly one.
		for j in VOICE_POSES.size():
			var pose:Vector2=VOICE_POSES[j]
			var a:=maxf(.0,open*pose.x) if pose.x!=.0 else 1.-absf(open)
			var b:=maxf(.0,smile*pose.y) if pose.y!=.0 else 1.-absf(smile)
			lips.set_blend_shape_value(j,a*b)
	for i in 2:
		var side:float=1. if i else -1.
		var lid:=eyelids[i]
		var base:=lid.get_blend_shape_value(1)+.5*lid.get_blend_shape_value(0)
		var squeeze:=maxf(.0,-lift)*.417+.059*maxf(.0,smile)-.144*maxf(.0,lift)
		var amount:=clampf(maxf(blink,base+squeeze*(1.-base)),.0,1.)
		lid.set_blend_shape_value(0,1.-absf(amount*2.-1.))
		lid.set_blend_shape_value(1,maxf(.0,amount*2.-1.))
		irises[i].rotation.y-=.249*look
		irises[i].rotation.x+=.112*lift
		var high:=.023*lift-.008*smile+.011*side*look
		brows[i].position=Vector3(.0,high,.88*high)
		brows[i].rotation.z=-side*lift*.246+look*.092
	if id==MICA:
		brim.rotation.x+=.077*ears
		brim.rotation.z+=.037*smile
		hat_motion.pose(hat_cloth,ears,look)
	for j in crests.size():
		crests[j].rotation.x-=ears*(.361+.018*j)
		crests[j].rotation.z+=look*.137
	for i in soft_ears.size():
		var side:float=1. if i else -1.
		soft_ears[i].rotation.z+=side*(.306*ears-.082*smile)-.082*look
		soft_ears[i].rotation.y+=side*.157*ears
	if beard:
		# In the studio the head can turn without any vehicle motion.
		Flex.drive(beard,beard_arc.x-.28*c.acting.neck.x+.227*open,beard_arc.y+.26*look)
	if id in [DASH,KIP,GUS]:return
	for i in c._ears.size():
		var side:float=1. if i else -1.
		var ear:Node3D=c._ears[i]
		if id==JUNE:
			ear.rotation.x-=ears*(.633+side*.108)
			ear.rotation.y+=side*.226*ears
			Flex.drive(fabric[i],_bend[i]-.43*ears+.102*look*side,_roll[i]+.23*absf(ears))
		else:
			ear.rotation.z+=side*.177*ears+.061*look
			ear.rotation.x-=.204*ears

func _tuft_ruff(data:Array,rng:RandomNumberGenerator)->void:
	# A rusty nape and two little fans of cheek fur. The layers cross
	# behind the ears, with creamy vanes peeking through the dark ones.
	for s:float in [-1.,1.]:
		for row in 5:
			var y:=.042-.057*row
			var tint:=Color(["ac5a30","f7dcaa","583220","ffe3b9","e29758"][row])
			var drift:=Vector3(.874*s,.36-.181*row,.511)
			for j in 306:
				var a:float=s*rng.randf_range(.775,1.947)
				var at:=_point(a,y+rng.randf_range(-.043,.022)-.024*cos(6.*a))
				var normal:=at.normalized()
				var d:=drift+Vector3(0.,rng.randf_range(-.21,.23),rng.randf_range(-.26,.22))
				var reach:=smoothstep(.752,1.28,absf(a))
				var length:=rng.randf_range(.058,.116)+reach*(.086+.023*cos(8.*a-9.*y))
				var col:=tint.lerp(_coat(at),rng.randf_range(.05,.63))
				_fiber(data,at,normal,length,.0031,d,col,rng.randf_range(-.94,.92),false)
		for j in 711:
			var a:=s*rng.randf_range(.0,.893)
			var y:=rng.randf_range(-.144,.351)
			var at:=_point(a,y)
			var flow:=Vector3(.292*s-.178*cos(7.*a-8.*y),-1.,.433)
			_fiber(data,at,at.normalized(),rng.randf_range(.054,.14),.0031,flow,_coat(at),-.38,false)
