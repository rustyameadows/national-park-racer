extends RefCounted
## North American rally cast. Geometry is built in head-local coordinates,
## with the nose facing -Z. Moving components use their own hinges.
const NAMES := ["Maple","June","Gus","Pip","Vega","Dash","Fern","Riff","Mica","Kip","Scout","Rio"]
enum { MAPLE, JUNE, GUS, PIP, VEGA, DASH, FERN, RIFF, MICA, KIP, SCOUT, RIO }
# Car, face, jacket, scarf, belly, mane, gloves.
const TINTS := [
	["ba6436","28201e","28201e","d0974c","d58a4b","191515","302122"],
	["ae6236","c77b43","c77b43","a86e40","ffebc9","895033","c77b43"],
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
const INK:="241923"
const CREAM:="fff6cf"
const HONEY:="e6a149"
var c:Node3D
var id:int
var fur:String
var cream:String
var deep:String
const HEAD_Y:=[1.41,1.36,1.48,1.43,1.41,1.44,1.38,1.42,1.37,1.52,1.44,1.55]
const HEAD_SCALE:=[1.12,1.06,1.09,1.09,1.13,1.05,1.1,1.08,1.07,1.08,1.12,1.075]
const EYE_Y:=[1.4604,1.3727,1.5105,1.4594,1.4936,1.4631,1.3822,1.4394,1.4192,1.5729,1.4725,1.5973]
const EYE_Z:=[-.4429,-.3209,-.4822,-.3987,-.3917,-.3089,-.3518,-.3524,-.3289,-.3656,-.3713,-.2280]
var crests:Array[Node3D]=[]
var eyes_at:=Vector3.ZERO
var head_size:Vector3
var snout:Vector4
var brim:Node3D
# Each row controls a single continuous head. Snout = width, height, lift
# in depth and vertical center. Eyes are solved on the same curved surface.
const SKULL:=[
	Vector3(.47,.402,.389),Vector3(.352,.293,.321),Vector3(.531,.468,.443),
	Vector3(.448,.342,.366),Vector3(.413,.382,.373),Vector3(.339,.343,.328),
	Vector3(.419,.296,.335),Vector3(.411,.336,.345),Vector3(.358,.283,.333),
	Vector3(.358,.358,.353),Vector3(.452,.374,.354),Vector3(.255,.245,.25)
]
const SNOUT:=[
	Vector4(.224,.203,.177,-.082),Vector4(.162,.116,.112,-.10),Vector4(.221,.189,.104,-.106),
	Vector4(.253,.162,.126,-.075),Vector4(.0,.0,.0,.0),Vector4(.143,.151,.175,-.097),
	Vector4(.153,.113,.163,-.097),Vector4(.167,.14,.155,-.085),Vector4(.267,.162,.109,-.074),
	Vector4(.182,.195,.204,-.099),Vector4(.178,.132,.125,-.119),Vector4(.0,.0,.0,.0)
]
# Eye separation from center, local height, diameter factor, socket angle.
const EYES:=[
	Vector4(.168,.045,.838,.36),Vector4(.147,.012,1.33,.46),Vector4(.157,.028,.648,.349),
	Vector4(.173,.027,.873,.405),Vector4(.151,.074,1.083,.401),Vector4(.162,.022,1.089,.562),
	Vector4(.157,.002,1.029,.388),Vector4(.166,.018,1.158,.413),Vector4(.171,.046,1.005,.542),
	Vector4(.15,.049,.861,.494),Vector4(.174,.029,1.296,.439),Vector4(.126,.044,1.015,.696)
]
# Lid arch, lower lid, cant, iris, iris dye, pupil. Keep Gus's pin pupils.
const EXPRESSIONS:=[
	[1.046,.95,.0,.891,"844523",.768],
	[1.133,1.025,.042,.941,"773e1e",.834],
	[1.184,1.095,-.06,.436,"4d2719",.852],
	[1.028,.899,.012,1.018,"632c19",.832],
	[1.117,.974,.063,.693,"d0852a",.737],
	[1.053,.948,.126,.923,"90441e",.803],
	[.946,.821,.107,.899,"93491e",.749],
	[1.111,.932,.021,.907,"7e3219",.782],
	[1.067,.94,-.031,.971,"624021",.831],
	[.894,.858,-.039,.623,"994123",.713],
	[1.029,.936,.139,.948,"cc732e",.834],
	[1.149,1.031,.009,.695,"d69031",.724]
]

func _init(car:Node3D,number:int)->void:
	c=car
	id=number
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
func _stroke(points:PackedVector3Array,r:float,col:String,material:int,thinning:=.8)->void:
	var n:=points.size()-1
	var frames:Array[Basis]=[]
	for j in n+1:
		var tangent:=(points[mini(n,j+1)]-points[maxi(0,j-1)]).normalized()
		var x:=tangent.cross(Vector3.BACK).normalized()
		frames.append(Basis(x,tangent,x.cross(tangent)))
	c._grid(7 if c._hero else 5,n,func(u,v):
		var j:=roundi(n*v)
		var shape:=1.-thinning*pow(absf(2.*v-1.),5.)
		return points[j]+frames[j]*Vector3(sin(TAU*u),0.,cos(TAU*u))*r*shape,
		col,material)

func _width(t:float)->float:
	var v:=sqrt(maxf(.0,1.-t*t))
	if id in [SCOUT,RIFF,FERN]:
		v*=.906+.205*exp(-pow((t+.32)*3.5,2.))
	elif id in [PIP,JUNE,MAPLE]:
		v*=1.-.137*t
	elif id in [DASH,KIP]:
		v*=1.+minf(0.,t)*.236
	return head_size.x*v

# The muzzle is part of the skull. Use the same falloff for the lip line,
# whisker roots, nose and gaze so a side view can't reveal floating details.
func _snout(x:float,y:float)->float:
	if snout.z==0.:return .0
	var dx:=x/snout.x
	var dy:=(y-snout.w)/snout.y
	var lift:=snout.z*exp(-1.86*(pow(absf(dx),2.42)+pow(absf(dy),2.14)))
	if id in [JUNE,SCOUT,RIFF,FERN,PIP]:
		lift+=.029*exp(-pow((absf(x)-.072)/.052,2.)-pow((y+.122)/.048,2.))
	# The jaw turns back under open mouths. Give the lower lip a padded
	# chin to rest on, particularly in profile and when seen from below.
	if wide_mouth() and y<-.069:
		var jaw:Vector4
		match id:
			MAPLE:jaw=Vector4(.142,.091,.089,-.262)
			PIP:jaw=Vector4(.128,.077,.081,-.223)
			JUNE:jaw=Vector4(.089,.053,.036,-.184)
			RIFF:jaw=Vector4(.128,.074,.055,-.208)
		lift+=jaw.z*exp(-pow(x/jaw.x,2.)-pow((y-jaw.w)/jaw.y,2.))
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
		var crown:=smoothstep(.003,.448,y)
		var padding:=.012+.054*crown+.033*whorl
		if id==KIP:padding*=.59
		p+=p.normalized()*(1.-face)*padding
		if id==GUS:p.y+=.052*crown+.043*whorl*crown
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
	var inner:=PIVOT-sqrt(.13*.13-pow(clampf(r,.079,.102),2.))
	var arch:float=.004+.009*smoothstep(-.013,.077,point.y)
	point.z=lerpf(point.z,inner-arch*smoothstep(.079,.105,r),k)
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
			var m:=pow(x/.205,2.)+pow((y+.108)/.171,2.)
			col=col.lerp(bib,(1.-smoothstep(.78,1.04,m))*front)
		JUNE:
			var blaze:=.039+.018*cos(y*21.)-.2*absf(y-.186)
			var stripe:=smoothstep(.054,.174,y)*(1.-smoothstep(blaze-.011,blaze+.009,x))
			col=col.lerp(bib,maxf(stripe,1.-smoothstep(-.14,-.105,y+.051*a))*front)
		PIP:
			col=col.lerp(bib,(1.-smoothstep(-.075,-.034,y-.042*a))*front)
		GUS:
			var orbit:=Vector2((x-.16)/.138,(y-.03)/.146)
			col=col.lerp(Color("913e24"),(1.-smoothstep(.73,1.11,orbit.length()))*front)
		DASH:
			col=col.lerp(bib,(1.-smoothstep(-.167,-.139,y+.105*a))*front)
			col=col.lerp(Color(deep),(1.-smoothstep(.027,.086,x))*(1.-smoothstep(-.058,.211,y))*smoothstep(-.136,-.072,y)*front)
		SCOUT,FERN,RIFF:
			var seam:float=-.101+.078*a-.048*pow(a,5.)
			if id==SCOUT:seam+=.065*pow(1.-minf(1.,a),3.)
			col=col.lerp(bib,front*(1.-smoothstep(seam-.014,seam+.007,y)))
			if id==SCOUT:
				var eyelight:=Vector2((x-.163)/.158,(y-.022)/.139).length()
				col=col.lerp(bib,front*(1.-smoothstep(.9,1.08,eyelight)))
				for k in 3:
					var h:=.153+.035*k
					var d:=x-.034-.083*k-(y-h)*(.161+.275*k)
					var value:=pow((y-h)/.114,2.)+pow(d/.027,2.)
					col=col.lerp(Color(deep),front*(1.-smoothstep(.42,1.08,value)))
				var marks:=absf(y-.101+.42*x+.106)
				col=col.lerp(Color(deep),smoothstep(.244,.316,x)*(1.-smoothstep(.018,.037,marks))*front)
				if p.z>0.:
					var spots:=sin(x*46.+7.*y)*cos(42.*y+16.*p.z)
					col=col.lerp(Color(deep),smoothstep(.68,.89,spots)*smoothstep(.02,.15,p.z)*.74)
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
			var rose:=Vector2((x-.214)/.064,(y+.056)/.035)
			col=col.lerp(Color("d59468"),front*(1.-smoothstep(.0,1.6,rose.length()))*.85)
			col=col.lerp(bib,smoothstep(.118,.235,-y)*.42)
		RIO:
			col=col.lerp(bib,(1.-smoothstep(-.119,-.087,y-.029*a))*front)
			var socket:=Vector2((x-.128)/.139,(y-.031)/.126).length()
			col=col.lerp(Color("933d26"),front*(1.-smoothstep(.9,1.17,socket)))
			col=col.lerp(Color("f2cc90"),front*(1.-smoothstep(.083,.118,socket*.093))*smoothstep(.16,.24,x))
	return col.darkened(.04-.039*sin(p.y*78.+p.z*44.+x*19.))

func head()->void:
	# Distant bodies may use split vertices for faceting. The painted lip
	# and beak grids share vertices at both levels of detail.
	var saved:bool=c._cut
	c._cut=false
	head_size=SKULL[id]
	snout=SNOUT[id]
	var eyes:Vector4=EYES[id]
	eyes_at=Vector3(eyes.x,eyes.y,_depth(eyes.x,eyes.y)+.029*eyes.z)
	var n:=148 if c._hero else 44
	var m:=85 if c._hero else 25
	var finish:=SOFT if id==MICA else WOOD
	var data:Array=c._geo[finish]
	var start:int=data[0].size()
	c._grid(n,m,func(u,v):
		var a:float=u*TAU+.205*sin(TAU*u)
		var t:float=sin((v-.5)*(PI-.001))
		return _point(a,head_size.y*t),fur,finish)
	for j in range(start,data[0].size()):
		data[2][j]=_coat(data[0][j])
	match id:
		KIP,DASH:_alpine()
		GUS:_bison()
		VEGA,RIO:_birds()
		MICA:_tortoise()
		_:_mammals()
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
			var num:=14 if c._hero else 6
			for k in num:
				var a:=side*rng.randf_range(.94,1.776)
				var h:float=head_size.y*rng.randf_range(-.438,.019 if sweep else .182)
				var p:=_point(a,h)
				var normal:=p.normalized()
				var dye:=_coat(p).darkened(rng.randf_range(.0,.057)).to_html(false)
				var root:=p-normal*.082
				var length:=rng.randf_range(.78,1.15)
				var end:=p+normal*.002
				if bird:
					end+=Vector3(.009*side,-.051,.091)*length
				elif heavy:
					end+=Vector3(.002*side,-.094,.038)*length
				else:
					end+=Vector3(.017*side,-.041,.029)*length
				tuft(root,end,rng.randf_range(.021,.034),dye,.51)
	if not c._hero:return
	var data:Array=c._geo[WOOD]
	var count:=4310 if heavy else 6120 if sweep or bird else 4870
	for k in count:
		var phi:=rng.randf_range(-PI,PI)
		var y:=head_size.y*rng.randf_range(-.988,.99)
		var p:=_point(phi,y)
		if id in [RIFF,FERN] and y>.092 and p.z<-.01:continue
		if p.z<-.108 and y<.157 and absf(p.x)<EYES[id].x+.119:continue
		var normal:=(p/head_size/head_size).normalized()
		var tangent:=Vector3(-cos(phi),.0,sin(phi))
		var side:=signf(p.x)
		var fringe:=smoothstep(.02,-.133,p.y)*smoothstep(.37,.93,absf(normal.x))
		var curl:=cos(phi*17.+y*45.)*sin(11.*phi-y*61.)
		var flow:=Vector3(side*.241,-.924,.241)
		var scale:=.041
		if bird:
			flow=Vector3(side*.31,-.243+.305*curl,.996)
			scale=.042+.073*(1.-smoothstep(-.056,.181,p.y)) if id==VEGA else .049
		elif heavy:
			flow=Vector3(side*.52+curl*.428,-.841,.616)
			if y>.164:
				flow.y+=.229
				if id==GUS and p.z<-.15:
					flow=Vector3(-.737,-.811,.11*curl)
			scale=.103 if id==GUS else .084
		elif sweep:
			flow=Vector3(side*.611,-.71+.534*fringe,.57)
			scale=.042+.081*fringe
		elif id in [JUNE,PIP]:
			flow+=Vector3(side*.635,.561,.027)
		flow+=tangent*(rng.randf_range(-.314,.314)+curl*.39)
		if p.z>0. and (bird or sweep or heavy):
			var nape:=smoothstep(.0,.19,p.z)
			scale*=1.+.25*nape
			flow+=nape*Vector3(-.264*sin(y*15.+phi*7.),-.263,.14)
		var length:=rng.randf_range(.46,1.35)*scale
		var tone:=_coat(p).darkened(rng.randf_range(-.044,.143))
		if heavy:tone=tone.lightened(rng.randf_range(.0,.054))
		var width:=rng.randf_range(.00137,.00458)*(.898 if not heavy else 1.036)
		_fiber(data,p,normal,length,width,flow,tone,rng.randf_range(-1.,1.),heavy)
		if k%3==0 and not heavy:
			_fiber(data,p,normal,length*1.37,width*.465,flow+tangent*.165,tone.lightened(.034),.37,false)
	if id==GUS:
		for i in 348:
			var x:float=rng.randf_range(-.266,.266)
			var y:float=rng.randf_range(-.3,-.203)
			var p:=Vector3(x,y,-.366+rng.randf_range(-.015,.015))
			var length:=rng.randf_range(.75,1.2)*(.234-.179*absf(x))
			_fiber(data,p,Vector3.FORWARD,length,rng.randf_range(.0034,.007),Vector3(-x,-1.,.0),Color(fur).darkened(rng.randf_range(-.056,.31)),rng.randf_range(-.65,.61),true)
	if id==KIP:
		for i in 369:
			var x:=rng.randf_range(-.13,.13)
			var y:=rng.randf_range(-.242,-.203)
			var p:=Vector3(x,y,_depth(x,y))
			var len:=rng.randf_range(.86,1.25)*(.207-.314*absf(x))
			_fiber(data,p,Vector3.FORWARD,len,rng.randf_range(.0017,.0042),Vector3(-2.3*x,-1.,.0),Color(fur).darkened(rng.randf_range(.0,.18)),rng.randf_range(-.52,.52),true)

func wide_mouth()->bool:
	return id in [MAPLE,PIP,RIFF,JUNE]

func _mouth(x:float,t:float)->Vector3:
	# Width, resting corners, drop of the upper lip, gape at center.
	var profile:Vector4=[
		Vector4(.159,-.085,.014,.153),Vector4(.09,-.146,.006,.024),Vector4.ZERO,
		Vector4(.152,-.079,.021,.109),Vector4.ZERO,Vector4(.134,-.14,.045,.008),
		Vector4(.124,-.105,.036,.008),Vector4(.143,-.102,.019,.061),Vector4(.154,-.083,.039,.014),
		Vector4(.124,-.115,.049,.009),Vector4(.094,-.151,-.004,.005),Vector4.ZERO][id]
	var f:=absf(x)
	var y:float=profile.y-profile.z*(1.-f*f) +(.006*pow(f,3.) if wide_mouth() else .0)
	if id in [SCOUT,JUNE,FERN,RIFF]:y-=.008*sin(f*PI)
	y-=t*profile.w*pow(1.-f*f,.627)
	var px:=x*profile.x
	return Vector3(px,y,_depth(px,y)-.004)

func _smile()->void:
	var wide:=wide_mouth()
	var upper:=PackedVector3Array()
	var lower:=PackedVector3Array()
	var steps:=54 if c._hero else 16
	var g:Array=c._geo[SOFT]
	var start:int=g[0].size()
	c._grid(steps,10 if c._hero else 4,func(u,v):
		return _mouth(2.*u-1.,v),
		"32141b",SOFT,false)
	for j in range(start,g[0].size()):
		var q:Vector3=g[0][j]
		var hue:=Color("1c0b10").lerp(Color("751f24"),smoothstep(-.122,-.284,q.y))
		g[2][j]=hue
	for k in steps+1:
		var t:=k*2./steps-1.
		upper.append(_mouth(t,0.))
		lower.append(_mouth(t,1.))
	_stroke(upper,.0074 if wide else .0043,"331411",WOOD,.72)
	_stroke(lower,.0074 if wide else .0038,"55251e" if wide else "442019",WOOD,.61)
	if not wide:return
	if id!=JUNE:
		c._grid(28 if c._hero else 13,4,func(u,v):
			var f:float=u*2.-1.
			var a:float=(.352+.643*v)
			a=1.-(1.-a)*sqrt(1.-f*f)
			var p:=_mouth(f*.739,a)
			return p-Vector3.BACK*(.001+.015*sin(PI*v)*sqrt(1.-f*f)),
			"ec786d",SOFT,false)
	# Tiny blunt milk teeth peeking out from the lip. Keep the otter and
	# bear's smile broad and soft at race distance.
	if id in [MAPLE,PIP]:
		var radius:=.009 if id==MAPLE else .008
		for side:float in [-1.,1.]:
			var incisor:=_mouth(side*.396,.054)
			incisor.z-=.003
			ball(incisor,Vector3(radius,.009,radius),"fff2cf",SOFT)
		for i in (4 if id==MAPLE else 2):
			var f:float=(i-1.5)*.115 if id==MAPLE else (i-.5)*.497
			var tooth:=_mouth(f,.939)
			tooth.z-=.006
			ball(tooth,Vector3(.008,.007,.008),"fff6dc",SOFT)
		return
	var teeth:=2 if id==JUNE else 4
	for k in teeth:
		var f:float=(k-(teeth-1)*.5)*(.292 if id==JUNE else .326)
		var tip:=_mouth(f,.064)
		tip.z-=.004
		var tooth_height:=.014 if id==JUNE else (.015 if k in [0,3] else .009)
		var r:=.014 if id==JUNE else .009
		var end:=tip+Vector3(.0,-tooth_height,.005)
		end.z=_depth(end.x,end.y)-.012
		taper(tip,end,r,.011 if id==JUNE else .002,"fff6db",SOFT)
		if id==JUNE:ball(end,Vector3(.011,.006,.009),"fff6db",SOFT)

func _mammals()->void:
	var nose:Vector4=[
		Vector4(.073,.052,.048,-.026),Vector4(.037,.022,.026,-.093),Vector4.ZERO,
		Vector4(.052,.036,.037,-.023),Vector4.ZERO,Vector4.ZERO,Vector4(.045,.028,.034,-.069),
		Vector4(.051,.037,.039,-.055),Vector4.ZERO,Vector4.ZERO,Vector4(.056,.034,.041,-.103),Vector4.ZERO][id]
	var pigment:="cc6456" if id in [JUNE,SCOUT] else "251914"
	_nose(Vector3(.0,nose.w,_depth(.0,nose.w)-.011),Vector3(nose.x,nose.y,nose.z),pigment)
	_smile()
	if id==MAPLE:return
	for s:float in [-1.,1.]:
		for j in (7 if id==PIP else 4 if id in [SCOUT,JUNE] else 2):
			var x:float=s*(.063+.028*float(j%3))
			var y:float=nose.w-.018-.033*j/6.
			var z:=_depth(x,y)
			var root:=Vector3(x,y,z)
			if id==SCOUT:
				dot(root+Vector3.BACK*.001,.005,"573021")
				var second:=Vector3(x,y-.011,_depth(x,y-.011)+.001)
				dot(second,.003,"723821")
			var line:=PackedVector3Array()
			var radius:=.438 if id==PIP else .364 if id==SCOUT else .312
			for i in 8:
				var t:=i/7.
				var dy:float=(.054-.031*j)*t-.024*t*t
				var dx:=radius*(1.-.084*(j%3))*s*t
				line.append(root+Vector3(dx,dy,.073*t*t-.036*t))
			_stroke(line,.00171 if id==PIP else .00147,CREAM if id in [SCOUT,PIP,JUNE] else "794c32",WOOD,.976)

func _bison()->void:
	# The snout rolls into two dark, recessed nostrils. A quiet horizontal
	# lower lip reads as a deadpan expression even on a small tile.
	var g:Array=c._geo[SOFT]
	var start:int=g[0].size()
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
		return center+Vector3(dx*.183,dy*.101,dz*.129),
		"cb7255",SOFT)
	for j in range(start,g[0].size()):
		var p:Vector3=g[0][j]-center
		if p.z>-.063:continue
		var d:=Vector2((absf(p.x)-.098)*26.,(p.y-.016)*24.).length()
		g[2][j]=Color("401a15").lerp(Color("c6745b"),smoothstep(.52,1.22,d))
	var lip:=PackedVector3Array()
	for i in 25:
		var x:float=(i-12.)/12.
		var f:=pow(maxf(0.,1.-pow(absf(x*.874),3.08)-pow(.62,3.08)),.345)
		lip.append(center+Vector3(x*.16,-.061+.008*(1.-x*x),-.129*f-.003))
	_stroke(lip,.007,"321810",SOFT,.51)
	for s:float in [-1.,1.]:
		var p:=Vector3(s*.438,-.02,-.085)
		ball(p,Vector3(.139,.069,.082),deep)
		ball(p+Vector3(s*.015,.0,-.043),Vector3(.098,.047,.049),"b2614b")
		for k in 4:
			var ox:=s*(.06+.056*k)
			tuft(Vector3(ox,-.206,-.284),Vector3(ox*1.163,-.47+.017*k,-.345),.083,deep if k%2 else fur)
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
	_nose(Vector3(0.,-.101,_depth(0.,-.101)-.014),Vector3(.078,.041,.046),"49302a" if goat else "211718")
	_smile()
	for s:float in [-1.,1.]:
		var p:=Vector3((.213 if goat else .21)*s,.115,.011)
		var reach:=.269 if goat else .36
		var axis:=Basis(Vector3.BACK,-1.055*s)
		var r:=Vector3(.096,.192,.068) if goat else Vector3(.124,.249,.086)
		var at:=p+Vector3(s*reach*.51,reach*.246,.0)
		ball(at,r,fur,WOOD,axis)
		ball(at-Vector3.BACK*r.z*.53,r*Vector3(.641,.845,.64),"cc8062" if goat else "f6c094",WOOD,axis)
		tuft(at+Vector3.UP*.024,at+Vector3(s*r.y*.999,.14,.005),.081,fur)
		if goat:
			for j in 6:
				var x:float=s*(.021+.024*j)
				var base:=Vector3(x,-.206,_depth(x,-.206)+.041)
				var tip:=base+Vector3(-x*.38,-.186+.012*j,.006*j)
				tuft(base,tip,.049,cream if j%2 else fur)
		else:
			tuft(Vector3(s*.105,-.163,.097),Vector3(s*.139,-.253,.199),.053,deep)

func _tortoise()->void:
	_smile()
	for s:float in [-1.,1.]:
		var x:float=.043*s
		var p:=Vector3(x,-.013,_depth(x,-.013))
		ball(p,Vector3(.009,.013,.006),"352712")
		if c._hero:
			for j in 20:
				var h:=.104+.024*(j%4)
				var px:=s*(.015+.028*(j/4)+.013*(j%2))
				var q:=Vector3(px,h,_depth(px,h))
				var axis:=Basis(Quaternion(Vector3.FORWARD,q.normalized()))
				ball(q,Vector3(.013,.012,.004),"aba969",WOOD,axis)

func _birds()->void:
	var raven:=id==VEGA
	var root:=.278 if raven else .153
	var length:=.414 if raven else .476
	var width:=.174 if raven else .092
	var upper:="272221" if raven else "d7a66b"
	var low:="27211e" if raven else "b07844"
	var profile:=func(u:float,v:float,top:bool)->Vector3:
		var ang:=TAU*u
		var f:=sin(v*PI*.5)
		var r:=width*pow(maxf(.0,1.-f),.731)*(.795+.358*sin(v*PI))
		if not top:r*=.813
		var h:float=.514*r if top else .448*r
		var root_y:=-.109 if raven else -.104
		# Sweep the keratin ridge and the lower mandible independently.
		# Vega has a deep arched hook. Rio has a longer, finer downcurve.
		var y:=bezier_interpolate(root_y,root_y-.057,root_y-.091,root_y-.086,f)
		if top:
			y=bezier_interpolate(root_y,root_y+.02,root_y+(.113 if raven else .097),root_y+.019,f)
		if raven:y+=.051*f
		var section:=cos(ang)
		# Steep outer face and shallow dished inner surface, both meeting
		# the same polished edge. The open mouth joins behind the tongue.
		var exposed:=section>0. if top else section<0.
		var arch:=h*section*(1.63 if exposed else .218)
		return Vector3(sin(ang)*r,y+arch,-root-length*f*(1. if top else .934))
	for top in [true,false]:
		var g:Array=c._geo[SOFT]
		var start:int=g[0].size()
		var steps:=42 if c._hero else 17
		var dye:=upper if top else low
		c._grid(steps,32 if c._hero else 10,func(u,v):
			return profile.call(u,v,top),dye,SOFT)
		for k in range(start,g[0].size()):
			var a:=TAU*((k-start)%(steps+1))/steps
			var exposed:float=cos(a)*(1. if top else -1.)
			g[2][k]=Color("401510").lerp(Color(dye),smoothstep(-.32,-.092,exposed))
		# Follow the mandible with a single fine, lit edge.
		if c._hero:
			for side:float in [.25,.75]:
				var edge:=PackedVector3Array()
				for i in 36:edge.append(profile.call(side,i/35.,top))
				_stroke(edge,.0044,"584330" if raven else "f1b472",SOFT,.776)
	# Back of the throat, curving inwards at the corners.
	var tone:="301412"
	c._grid(28 if c._hero else 12,14,func(u,v):
		var x:float=2.*u-1.
		var y:float=-.063-.103*v
		var z:float=-root-.102+.044*x*x+.008*sin(v*PI)
		return Vector3(x*width*.758,y,z),tone,SOFT,false)
	if c._hero:
		c._grid(28,18,func(u,v):
			var f:float=.181+.448*v
			var r:float=width*.513*pow(maxf(.0001,sin(v*PI)),.716)
			return Vector3(r*sin(TAU*u),-.115-(.036 if raven else .087)*f+r*.167*cos(TAU*u),-root-length*.934*f),
			"cb534c",SOFT)
	for side:float in [-1.,1.]:
		var p:Vector3=profile.call(.083*side,.288,true)
		ball(p,Vector3(.009,.006,.019),"130d0c",SOFT)

func _nose(p:Vector3,r:Vector3,col:String)->void:
	var saved:bool=c._cut
	c._cut=false
	var around:=68 if c._hero else 20
	var high:=34 if c._hero else 10
	var g:Array=c._geo[SOFT]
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
		return p+r*Vector3(x*(1.+.275*y),y-.084*exp(-x*x*12.)*maxf(y,0.),z),
		col,SOFT)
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
		var tint:=Color("fff5df").lerp(Color("dca27d"),edge*.37)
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
	for patch in [Vector3(rad*.331,rad*.465,rad*.146),Vector3(rad*.113,rad*.61,rad*.047)]:
		c._grid(20 if c._hero else 10,3,func(u,v):
			var a:float=TAU*u
			return _orb(patch.x-sin(a)*v*patch.z,patch.y+cos(a)*v*patch.z,
				.0055-.0007*v*v),"fffbee",JEWEL)
	c._commit(pupil)
	if c._hero:
		c._begin()
		_dome(rad*1.036,.0061,.0037,"ffffff",40,8)
		_glass(pupil,"Cornea")

func _lid_point(x:float,side:float,upper:bool,open:float,v:float)->Vector3:
	var card:Array=EXPRESSIONS[id]
	var envelope:=sqrt(maxf(0.,1.-x*x))
	var peak:float=card[0]+(.14*side if id==RIFF else .0) if upper else -card[1]
	var tip:float=.062*side*x*card[2]
	var border:float=.071*peak*pow(envelope,1.027)
	if upper and id==SCOUT:border*=.797+side*x*.219
	var closed:=(-.009+(-.0004 if upper else .0004))*envelope
	var y:=lerpf(closed,border,open)
	var wide:=lerpf(.082,.113,v)
	var py:=lerpf(y,(.108 if upper else -.108)*envelope,v)+tip*(1.-v)
	var depth:=.0092+.0018*sin(PI*v)-.014*pow(v,4.)
	return _orb(wide*x,py,depth)

func _eyelid_mesh(side:float,open:float)->Array:
	var steps:=32 if c._hero else 14
	c._begin()
	var tint:="783327" if id==GUS else deep if id in [RIFF,VEGA] else "e4cead" if id==SCOUT else fur
	for upper in [true,false]:
		var sign_y:=1. if upper else -1.
		c._grid(steps,6 if c._hero else 3,func(u,v):
			return _lid_point(cos(PI*u)*sign_y,side,upper,open,v),
			tint,WOOD,false)
		var lash:=PackedVector3Array()
		var fold:=PackedVector3Array()
		for i in steps+1:
			var x:float=cos(PI*i/steps)
			var edge:=_lid_point(x,side,upper,open,0.)
			lash.append(edge.normalized()*(edge.length()+.0005))
			fold.append(_lid_point(x,side,upper,open,.33))
		_stroke(lash,.0062 if upper else .0036,INK,WOOD,.56)
		if upper and c._hero:
			_stroke(fold,.0029,Color(tint).darkened(.33).to_html(false),WOOD,.995)
		if upper and id in [JUNE,FERN,SCOUT]:
			var outer:=_lid_point(.856*side,side,true,open,.0)
			for i in 2:
				var tip:=outer+Vector3((.019+.015*i)*side,.031-.01*i,.007)
				taper(outer,tip,.006,.001,INK,WOOD)
	_brow(side,open)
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

# Short brow bristles sit on the upper lid. Their cant and width change the
# driver's expression at rest, without masking a blink or a sideways glance.
func _brow(side:float,open:float)->void:
	if not id in [SCOUT,RIFF,GUS,VEGA,DASH,KIP]:return
	var dpi:=22 if c._hero else 9
	var arc:=PackedVector3Array()
	for k in dpi+1:
		var x:=side*(float(k)*1.69/dpi-.911)
		var p:=_lid_point(x,side,true,.94+open*.06,.354)
		var h:=.004+.005*(1.-x*x)
		if id==SCOUT:h+=.013*side*x
		if id==RIFF:h+=.009*side*x+.003
		if id==KIP:h-=.005*side*x
		p.y+=h
		p.z-=.004
		arc.append(p)
	var col:String=["","","752c1e","","251917","8f481e","","ecd09c","","c59779","5c2d1a",""][id]
	var r:=.0094 if id==SCOUT else .012 if id==RIFF else .006
	_stroke(arc,r,col,WOOD,.981)

func features()->void:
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
		_ear(s)
	if id in [MAPLE,PIP,FERN,MICA,RIFF]:
		brim=c._part(c._head,"Hat",Vector3.ZERO)
		c._begin()
		_hat()
		c._commit(brim)
	if id in [VEGA,RIO]:
		for i in (3 if id==VEGA else 7):
			var plume:Node3D=c._part(c._head,"Plume",Vector3(.018*(i-2),.329 if id==VEGA else .172,-.031))
			crests.append(plume)
			c._begin()
			var raven:=id==VEGA
			var high:=.108 if raven else .421
			var end:=Vector3(.022*(i-2),high*(1.-.109*i),.121+i*.039)
			var tone:=deep if i%3==0 else fur
			if id==RIO:tone=["be5422","de7530","b44522","f09d39","b74620","923621","c84c27"][i]
			_plume(end,i,tone)
			c._commit(plume)

func _plume(end:Vector3,i:int,tone:String)->void:
	var raven:=id==VEGA
	var curl:=Vector3(.004*sin(i*1.73),.018,-.038 if raven else -.049)
	var width:=.018 if raven else .063
	var tangent:=func(f:float)->Vector3:
		return Vector3.ZERO.bezier_interpolate(end*.268+curl,end*.827+curl,end,f)
	var frame:=Basis(Quaternion(Vector3.UP,end.normalized()))
	var g:Array=c._geo[WOOD]
	var start:int=g[0].size()
	var sides:=12 if c._hero else 7
	c._grid(sides,19 if c._hero else 8,func(u,v):
		var p:Vector3=tangent.call(v)
		var w:=width*pow(maxf(.0001,sin(PI*pow(v,.877))),.708)
		var x:float=cos(TAU*u)
		var z:float=sin(TAU*u)
		return p+frame*Vector3(-w*x,0.,w*(.33*z+.26*x*x)),tone,WOOD)
	var stain:=Color(tone).darkened(.309)
	for k in range(start,g[0].size()):
		var q:Vector3=g[0][k]
		g[2][k]=stain.lerp(Color(tone),smoothstep(.0,end.y,q.y))
	if not c._hero:return
	var n:=32 if raven else 49
	for k in n:
		var s:=1. if k%2 else -1.
		var f:=.143+.778*float(k)/n
		var p:Vector3=tangent.call(f)
		var w:=width*pow(sin(PI*pow(f,.877)),.708)
		var normal:=frame*Vector3(s,0.,-.38)
		var bow:=frame*Vector3(.85*s,.0,.129)
		_fiber(g,p+bow*w,normal,.048*(1.+.24*sin(k*7.)),.0039,end,Color(tone),.6,false)

func _ear(s:float)->void:
	if id in [VEGA,RIO,MICA]:return
	var ear:Node3D=c._part(c._head,"Ear",Vector3(.245*s,.205,0.))
	c._ears.append(ear)
	c._begin()
	match id:
		MAPLE,PIP:
			if id==PIP:ear.position=Vector3(.416*s,.002,-.061)
			if id==MAPLE:ear.position=Vector3(.349*s,.334-s*.032,-.023)
			_round_ear(s)
		JUNE:
			ear.position=Vector3(.071*s,.214,.055)
			_long_ear(s,true)
		GUS:
			ear.position=Vector3(.273*s,.069,-.284)
			_horn([Vector3(-.035*s,-.02,.018),Vector3(.153*s,.038,-.036),
				Vector3(.196*s,.162,-.073),Vector3(.117*s,.263,-.097)],
				.101,.011,"e1b581","fff3d2",9)
		DASH,KIP:
			ear.position=Vector3(.133*s,.244,-.009)
			var prong:=id==DASH
			var col:="765235" if prong else "8b664b"
			var h:=.491 if prong else .358
			_horn([Vector3(0.,-.039,-.008),Vector3(s*.116,h*.51,.011),
				Vector3(.137*s,h*.965,.065),Vector3(s*.017,h,.169 if prong else .259)],.067,.005,col,"342419",14)
			if prong:
				_horn([Vector3(s*.068,h*.43,.025),Vector3(s*.123,h*.48,.014),
					Vector3(s*.158,h*.61,-.05),Vector3(s*.169,h*.668,-.067)],.049,.004,col,"342419",5)
		FERN,SCOUT,RIFF:
			ear.position=Vector3(.301*s,.214,.024)
			if id==SCOUT:ear.position=Vector3(.263*s,.234,.016)
			_long_ear(s,false)
	c._commit(ear)

func _round_ear(s:float)->void:
	var radius:=.61 if id==PIP else .936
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
	var steps:=32 if c._hero else 12
	var rings:=21 if c._hero else 9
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
	var g:Array=c._geo[WOOD]
	var index:int=g[0].size()
	c._grid(rings,steps,func(u,v):
		var j:=roundi(v*steps)
		var width:float=lerpf(r0,r1,pow(v,1.21))
		var ridge:=.082*sin(TAU*v*score)*(1.-smoothstep(.09,.71,v)) if c._hero else .0
		width*=1.+ridge+.014*sin(TAU*u*7.+v*1.6)
		if j==steps:width=0.
		return station[j]+frame[j]*Vector3(sin(TAU*u),0.,cos(TAU*u))*width,tint,WOOD)
	for j in steps+1:
		var t:=float(j)/steps
		var ring:=sin(TAU*t*score)*(1.-smoothstep(.01,.74,t))
		var color:=Color(tint).lerp(Color(end_tint),smoothstep(.26,.93,t))
		color=color.darkened(.126*(1.-ring)*(1.-t))
		for i in rings+1:g[2][index+j*(rings+1)+i]=color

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
	var span:=.382 if rabbit else .229
	var start:=.333 if rabbit else .079
	var width:=.145 if rabbit else .143
	var depth:=.082 if rabbit else .114
	var coord:=func(u:float,profile:Vector2)->Vector3:
		var dy:float=profile.x*cos(TAU*u)
		var dx:float=-profile.x*sin(TAU*u)
		var t:=.5+.5*dy
		var reach:float=1.+.136*dy if rabbit else 1.-.526*dy
		var y:=start+span*dy
		var x:=t*s*(.051 if rabbit else .074)+dx*width*reach
		var z:float=-depth*profile.y*(1.-.614*dy*dy)+(.051 if not rabbit else -.051)*t*t+.014*s*dx
		return Vector3(x,y,z)
	c._grid(sides,rings,func(u,v):
		return coord.call(u,rim[roundi(v*rings)]),deep,WOOD)
	for j in rings+1:
		var color:Color=tone[mini(j,tone.size()-1)]
		for i in sides+1:
			var y:=cos(TAU*i/sides)
			var tint:Color=color.darkened(.061-.059*y)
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
			var root:=Vector3(s*(.068+.019*sin(a)),.263+.014*cos(3.*a),.034+.016*cos(a))
			var out:=Vector3(s*(.011+.014*cos(a)),.055,.013)
			var end:=Vector3(s*(.043+.026*cos(a)),.109+.027*sin(4.*a),.055+.027*cos(a))
			var brush:=PackedVector3Array()
			for k in 8:
				brush.append(root+Vector3.ZERO.bezier_interpolate(out,.66*end,end,k/7.))
			_stroke(brush,.0034 if c._hero else .007,"1f1713",WOOD,.992)

# A turned, uneven crown and rolled felt brim with separate welt and hatband.
# The front sweep and side drop set a different silhouette for every hat.
func _hat()->void:
	if id==PIP:
		_cap()
		return
	var bear:=id==MAPLE
	var fox:=id==FERN
	var canvas:=id==RIFF
	var crown:=.373 if bear else .323 if fox else .341 if canvas else .327
	var reach:=.588 if bear else .652 if fox else .479 if canvas else .633
	var height:=.257 if bear else .156 if fox else .193 if canvas else .174
	var top:=.543 if bear else .493 if fox else .477 if canvas else .451
	var cloth:="a36b3b" if bear else "d3a95d" if fox else "c89a61" if canvas else "ebbf79"
	var lining:="6d4022" if bear else "a97749" if canvas else "bc8648"
	var tape:="674122" if bear else "954e28" if fox else "8b5027" if canvas else "cd5028"
	var roll:=.014 if bear else .009
	var tilt:=-.146 if bear else .096 if fox else -.064 if canvas else .166
	var curve:=func(a:float,r:float)->Vector3:
		var t:=smoothstep(crown*.79,reach,r)
		var v:float=cos(a)
		var x:float=sin(a)
		var bend:=.018*sin(3.*a+.3)-(.018 if bear else .063 if canvas else .107)*maxf(.0,v+.18)
		if id==MICA:bend+=.073*sin(a*2.+1.)-.035*cos(a*4.)-.034-.016*sin(5.*a)
		if fox:bend+=.023*sin(a*2.-.34)
		if canvas:bend+=.061*pow(maxf(.0,-v),6.)
		var p:=Vector3(x*r,height+bend*t+tilt*r*x-.023*minf(.0,v)*t,.018+r*v*(1.03 if bear else .94))
		return p
	var width:=96 if c._hero else 32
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
		if id==MICA:
			var rng:=RandomNumberGenerator.new()
			rng.seed=888
			var data:Array=c._geo[CLOTH]
			for j in 1010:
				var a:=rng.randf_range(-PI,PI)
				var x:=Vector3(sin(a),.06,cos(a))
				var p:Vector3=curve.call(a,reach-.003)
				_fiber(data,p,x,rng.randf_range(.009,.029),.0013,Vector3(cos(a),rng.randf_range(-.69,.84),-sin(a)),Color("eaba72").darkened(rng.randf_range(-.11,.092)),.061,false)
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
		var at:Vector3=cap.call(PI,.883,.626)
		taper(at+Vector3.BACK*.021,at+Vector3.FORWARD*.005,.031,.027,"f8be51",ALLOY)
		for s:float in [-1.,1.]:
			dot(at+Vector3(.008*s,.0,-.005),.004,"5c361d",SOFT)
	if fox:
		for s:float in [-1.,1.]:
			var p:=Vector3(.102*s,height+.116+.113*tilt*s,-.287)
			var axis:=Basis(Vector3.UP,-s*.271)*Basis(Vector3.RIGHT,.265)
			taper(p+axis.z*.046,p-axis.z*.031,.097,.096,"5f331d",SOFT)
			taper(p-axis.z*.029,p-axis.z*.041,.096,.096,"b88954",ALLOY)
			ball(p-axis.z*.042,Vector3(.088,.088,.02),"172339",JEWEL,axis)
			if c._hero:
				c._grid(56,12,func(u,v):
					var r:float=.088+.004*cos(TAU*v)
					return p+axis*Vector3(r*sin(TAU*u),r*cos(TAU*u),-.043+.004*sin(TAU*v)),"d69d52",ALLOY)
				taper(p+axis*Vector3(s*.099,.0,.0),p+axis*Vector3(s*.132,.0,.003),.027,.022,"a66539",SOFT)
		taper(Vector3(-.036,height+.101,-.314),Vector3(.036,height+.101,-.314),.012,.012,"906233",ALLOY)

func _cap()->void:
	# Six cloth panels, crown vent, arched visor and a tiny sewn tree.
	var surface:=func(a:float,t:float)->Vector3:
		var w:=cos(t*PI*.5)*(.459+.003*sin(6.*a))
		var opening:=sqrt(maxf(.0,1.-pow(sin(a)/.293,2.)))*smoothstep(.9,.97,cos(a))
		var h:=.084+.311*sin(t*PI*.5)-.07*cos(a)*(1.-t)
		return Vector3(w*sin(a),h+.107*opening*pow(1.-t,4.),w*.863*cos(a))
	c._grid(72 if c._hero else 32,19,func(u,v):
		return surface.call(TAU*u,v),"d45129",CLOTH)
	# Rear opening and short slide buckle, visible from the driving view.
	var border:=PackedVector3Array()
	for j in 53:
		border.append(surface.call(TAU*j/52.,.0))
	_stroke(border,.006,"b43d22",CLOTH,.042)
	var strap:=func(f:float)->Vector3:
		var x:=f*.151
		return Vector3(x,.029+.005*f*f,.398-.024*f*f)
	c._grid(26 if c._hero else 10,4,func(u,v):
		return strap.call(2.*u-1.)+Vector3.UP*(v-.5)*.034,"8a4023",CLOTH,false)
	if c._hero:
		var tab:Vector3=strap.call(-.43)
		var buckle:=PackedVector3Array()
		for p:Vector2 in [Vector2(-.026,-.02),Vector2(-.026,.02),Vector2(.026,.02),Vector2(.026,-.02),Vector2(-.026,-.02)]:
			buckle.append(tab+Vector3(p.x,p.y,.004+p.x*.136))
		for i in 4:taper(buckle[i],buckle[i+1],.005,.005,"d49751",ALLOY)
		for i in 4:
			var center:Vector3=strap.call(.037+.166*i)
			dot(center+Vector3.BACK*.002,.005,"39211c",SOFT)
	var edge:=func(x:float,t:float)->Vector3:
		var y:=.173-.105*x*x+.041*t
		var z:=lerpf(-.21+.128*x*x,-.588+.241*pow(absf(x),2.36),t)
		return Vector3(.371*x,y,z)
	for s:float in [-1.,1.]:
		c._grid(52 if c._hero else 20,9,func(u,v):
			return edge.call(s*(2.*u-1.),v)+Vector3.UP*s*.009,"d55c2c" if s>0. else "a5341d",CLOTH,false)
	var line:=PackedVector3Array()
	for j in 49:
		var f:=j/24.-1.
		line.append(edge.call(f,1.))
	_stroke(line,.011,"dc602e",CLOTH,.04)
	ball(Vector3(.0,.398,.0),Vector3(.031,.014,.031),"a73a1c",CLOTH)
	if c._hero:
		for i in 6:
			var cord:=PackedVector3Array()
			var a:float=TAU*(i+.5)/6.
			for j in 20:
				cord.append(surface.call(a,j/19.))
			_stroke(cord,.0026,"eb8650",CLOTH,.1)
			var p:Vector3=surface.call(a+.26,.616)
			dot(p,.007,"65311f",SOFT)
	var axis:=Basis(Vector3.RIGHT,.652)
	var center:=Vector3(0.,.266,-.342)
	ball(center,Vector3(.071,.064,.016),"c98940",CLOTH,axis)
	# The embroidered pine follows the slope of the front cap panel.
	for j in 3:
		var w:=.023+.007*j
		var h:=.006-j*.021
		c._grid(12 if c._hero else 5,6,func(u,v):
			var y:float=h+.041*v
			var x:float=w*(1.-v)*cos(TAU*u)
			var z:float=-.017-.003*j+.007*sin(TAU*u)*(1.-v)
			return center+axis*Vector3(x,y,z),"254f42",CLOTH)

func react(t:float,steer:float,pace:float,brake:float,load:float,air:float,hit:float)->void:
	var cycle:=t+id*1.37
	if brim:
		var tip:=.017*sin(cycle*5.7)*pace-.027*load+.04*air
		# Mica tips the floppy sunhat clear of the eyes for the grid glance.
		if id==MICA and c._distant:
			tip+=.196*smoothstep(.41,1.13,absf(c._neck.y))*(1.-smoothstep(2.1,2.65,t))
		brim.rotation=Vector3(tip,0.,-.023*steer)
	for i in c._ears.size():
		var s:= -1. if i==0 else 1.
		var wave:=sin(cycle*8.+i*1.04)
		var ear:Node3D=c._ears[i]
		if id==JUNE:
			var flick:=pow(maxf(.0,sin(4.27*t-s*.89)),12.)
			ear.rotation=Vector3(1.284+.147*pace-.157*brake-.158*load+.129*air+.052*wave+.107*flick+.117*s,s*.385,-.117*s+.068*wave+.157*steer+.13*hit+s*.086*flick)
		elif id in [DASH,KIP,GUS]:
			ear.rotation=Vector3.ZERO
		else:
			ear.rotation=Vector3(.091*pace-.135*load+.044*wave,0.,-.179*s+.044*wave-.051*c._neck_v.z)
	for j in crests.size():
		crests[j].rotation.x=.14*pace+.088*sin(j*.62+cycle*8.)-.22*air
	var period:=3.03+fposmod(id*.754,1.31)
	var blink:=smoothstep(.009,.082,absf(fposmod(cycle,period)-2.016))
	if id==SCOUT and t<1.1:
		c._head.rotation.z+=.109*sin(PI*t/1.1)
	if id==RIO:
		c._head.position.y+=.022*sin(12.566*t+.28)
		c._head.rotation.x+=.037*sin(12.566*t)
	if id in [GUS,MICA]:c._head.rotation.z*=.61
	if id==DASH:c._head.rotation.x+=.095
	if id==JUNE:c._head.rotation.z+=.052*sin(cycle*4.16)
	if id==PIP:c._driver.rotation.z+=.044*pace*sin(t*5.36)
	var focus:=.054*sin(cycle*2.71)+steer*.252-hit*.084
	var gaze_y:=-brake*.061+.078*air+.034*cos(cycle*2.38)
	for i in 2:
		var s:= -1. if i==0 else 1.
		var squint:=.137*brake+.23*absf(hit)+.082*load
		var alert:=.11*air+.063*sin(cycle*3.71)
		var wink:=.0
		if i and id in [PIP,RIFF,SCOUT,DASH] and t<2.:
			wink=.91*(1.-smoothstep(.027,.169,absf(t-.64-.08*(id%4))))
		irises[i].rotation=Vector3(gaze_y*.59-.008,s*.127-focus*.59,0.)
		var shut:=1.-clampf(blink*(1.-squint+alert)*(1.-wink),0.,1.)
		eyelids[i].set_blend_shape_value(0,1.-absf(shut*2.-1.))
		eyelids[i].set_blend_shape_value(1,maxf(0.,shut*2.-1.))
