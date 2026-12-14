extends RefCounted
## North American rally cast. Geometry is built in head-local coordinates,
## with the nose facing -Z. Moving components use their own hinges.
const NAMES := ["Maple","June","Gus","Pip","Vega","Dash","Fern","Riff","Mica","Kip","Scout","Rio"]
enum { MAPLE, JUNE, GUS, PIP, VEGA, DASH, FERN, RIFF, MICA, KIP, SCOUT, RIO }
# Car, face, jacket, scarf, belly, mane, gloves.
const TINTS := [
	["e93921","513020","226776","ffb924","d58a4a","301e1d","5f3624"],
	["f86558","c97f50","eb6248","ffbe48","fff0c8","81412d","ca7746"],
	["286b52","713920","365c67","d34127","ba7652","40231e","df9742"],
	["12bab3","9f562e","13b8b0","ff762e","ffdc9f","582f1e","713f27"],
	["7746c5","262137","41355e","cc7cdd","635480","141526","392b4c"],
	["ff7622","d88839","f97423","2c5379","fff1c7","402222","462b23"],
	["c82530","e4521b","c9312b","fff0cf","fff1c7","4b211c","371d21"],
	["237fd2","96867e","425783","ffba2f","f9ecd1","272329","5e4a40"],
	["acd55d","829c4d","ad814c","f97728","e6d489","456239","92ad4c"],
	["55c7a3","f6ebd5","36ad93","dd5531","f9e6bd","9b7251","75604d"],
	["99334d","d49353","a4464a","832b45","ffe5b3","402227","ab603a"],
	["ffbc25","53677e","33547f","db3b26","ffeaca","203450","ffb531"]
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
var brow_nodes:Array[Node3D]=[]
var crests:Array[Node3D]=[]
var eyes_at:=Vector3(.153,-.033,-.276)
var brow_base:=PackedVector3Array()
# Arch height, lower lid, outer corner, iris size and personal eye colour.
const EXPRESSIONS:=[
	[.686,.787,.13,.757,"bd7233"],
	[1.019,.78,.054,.734,"bd6927"],
	[.503,.771,-.113,.77,"c5894c"],
	[1.,.685,-.034,.753,"8b5e32"],
	[.504,.686,.24,.69,"e09a3d"],
	[.685,.707,.115,.661,"604028"],
	[.936,.699,.114,.706,"42a693"],
	[.961,.871,.013,.726,"55a4ba"],
	[.586,.634,-.05,.75,"cc8523"],
	[.919,.719,-.057,.731,"4f839b"],
	[.632,.641,.16,.693,"abbb56"],
	[1.045,.706,.018,.702,"824629"]
]

func _init(car:Node3D,number:int)->void:
	c=car
	id=number
	fur=TINTS[id][1]
	cream=TINTS[id][4]
	deep=TINTS[id][5]

func ball(p:Vector3,r:Vector3,col:String,surface:=WOOD,rot:=Basis.IDENTITY)->void:
	if collecting and r.length()>.085:
		forms.append(Transform3D(rot*Basis.from_scale(r),p).affine_inverse())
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
		var shape:=1.-thinning*pow(absf(2.*v-1.),6.)
		return points[j]+frames[j]*Vector3(sin(TAU*u),0.,cos(TAU*u))*r*shape,
		col,material)

func head()->void:
	var size:Vector3=[
		Vector3(.318,.295,.307),Vector3(.312,.318,.305),Vector3(.379,.327,.326),
		Vector3(.345,.277,.321),Vector3(.306,.327,.338),Vector3(.289,.346,.302),
		Vector3(.314,.282,.316),Vector3(.345,.301,.319),Vector3(.339,.279,.323),
		Vector3(.30,.321,.291),Vector3(.336,.296,.314),Vector3(.279,.308,.313)
	][id]
	head_size=size
	collecting=id in [MAPLE,JUNE,RIFF,VEGA]
	ball(Vector3(0.,-.026,0.),size,fur)
	var eye_y:float=[-.019,-.015,-.014,-.012,.015,.027,.005,.001,.006,.028,.007,.037][id]
	eyes_at=Vector3(size.x*(.519 if id==MAPLE else .492),eye_y,-size.z*.881)
	match id:
		GUS: _bison()
		VEGA,RIO: _birds()
		MICA: _tortoise()
		DASH,KIP: _climbers()
		_: _mammals()
	# Seat the moving enamel pieces in the face. The sockets stay fixed
	# when the lids blink, backing the corners even at a side glance.
	var socket:=deep if id in [VEGA,RIFF] else cream if id in [DASH,RIO] else fur
	for side:float in [-1.,1.]:
		var basis:=Basis(Vector3.UP,-side*.425)
		var origin:=eyes_at*Vector3(side,1.,1.)
		ball(origin+basis.z*.051,Vector3(.102,.092,.072),socket,WOOD,basis)
	_carving()
	collecting=false
	match id:
		MAPLE:
			c._pilot()
			_headset(-1.)
			_headset(1.)
			_spectacles()
		JUNE:
			_spectacles()
			for i in range(-1,2):
				tuft(Vector3(i*.041,.175,-.111),Vector3(i*.097,.315-.039*abs(i),-.131),.054,fur)
		VEGA,RIFF: _spectacles()
		FERN,SCOUT:
			for i in range(-1,2):
				tuft(Vector3(i*.042,.158,-.055),Vector3(i*.042+.076,.286-.019*i*i,-.135),.054,fur)
		PIP:
			for k in 3:
				tuft(Vector3(.042-k*.059,.16,-.06),Vector3(.17-k*.065,.338-k*.029,.048),.071,fur)

func _mammals()->void:
	var fox:=id==FERN
	var cat:=id==SCOUT
	var raccoon:=id==RIFF
	var otter:=id==PIP
	var rabbit:=id==JUNE
	var bear:=id==MAPLE
	var z:=.383 if fox else (.313 if rabbit or cat else .344)
	for s:float in [-1.,1.]:
		var turn:=Basis(Vector3.UP,-s*.59)
		if bear:
			ball(Vector3(s*.209,-.132,-.128),Vector3(.116,.112,.141),fur)
			for k in 5:
				var a:=.32*k
				tuft(Vector3(s*.239*sin(a),.004,.238*cos(a)),Vector3(s*.193*sin(a),-.256,.191*cos(a)),.081,fur)
		elif raccoon:
			ball(Vector3(s*.182,.028,-.226),Vector3(.185,.132,.076),cream,WOOD,turn*Basis(Vector3.BACK,s*.33))
			ball(Vector3(s*.173,-.01,-.241),Vector3(.182,.114,.079),deep,WOOD,turn*Basis(Vector3.BACK,-s*.29))
			eyes_at.z=-.318
		elif not (cat or fox):
			ball(Vector3(s*.215,-.114,-.145),Vector3(.121,.113,.123),fur)
		if fox or cat or raccoon:
			for j in 3:
				var y:float=-.102-.052*j
				var start:=Vector3(.114*s,y,-.182)
				var end:=Vector3((.411-.039*j)*s,y+.057-.061*j,-.066+j*.021)
				tuft(start,end,.094,cream if j or fox else deep,.89)
			ball(Vector3(.152*s,-.125,-.226),Vector3(.138,.081,.078),cream,WOOD,turn*Basis(Vector3.BACK,s*.24))
			tuft(Vector3(.123*s,-.122,-.261),Vector3(.394*s,-.099,-.081),.08,cream)
			tuft(Vector3(.126*s,-.187,-.16),Vector3(.352*s,-.26,-.055),.078,cream)
		if cat:
			if s>0.:
				for k in range(-1,2):
					tuft(Vector3(k*.094,.208,-.179),Vector3(k*.067,.12-.046*(1-abs(k)),-.293),.028,deep,.53)
			for j in 2:
				tuft(Vector3(s*.278,.032+j*.064,-.145),Vector3(s*.353,.001+j*.045,-.058),.022,deep)
		if rabbit or otter:
			ball(Vector3(.119*s,-.166,-.185),Vector3(.149,.109,.129),cream,WOOD,turn)
		if not bear and not raccoon:
			ball(Vector3(s*.239,-.089,-.231),Vector3(.047,.021,.019),"ff9879",WOOD,turn)
	if fox or raccoon or cat:
		ball(Vector3(0.,-.076,-.286),Vector3(.126,.124,.161 if fox else .128),fur)
	if rabbit:
		ball(Vector3(0,.022,-.283),Vector3(.048,.16,.038),cream)
	if bear or otter:
		ball(Vector3(0.,-.163,-.274),Vector3(.198,.123,.138),cream)
	var shift:=.019 if bear else 0.
	var spread:=.062 if bear or otter else .048
	for s:float in [-1.,1.]:
		ball(Vector3(s*spread,-.141-shift,-z),Vector3(.102,.088,.101),cream)
		# Place every whisker root on the curved whisker pad. The outer
		# freckles are smaller and closer to the side of the muzzle.
		for k in 3:
			var dx:=.023+.024*k
			var dy:float=[.017,.003,-.012][k] if otter or rabbit else [.011,-.0005,.016][k]
			var dz:=-.101*sqrt(1.-pow(dx/.102,2.)-pow(dy/.088,2.))
			var p:=Vector3((spread+dx)*s,-.141-shift+dy,-z+dz)
			var axis:=Vector3(dx*s/.102,dy/.088,dz/.101).normalized()
			var size:=.0068-.00096*k
			ball(p,Vector3(size,size*.89,.003),"805131",WOOD,Basis(Quaternion(Vector3.BACK,axis)))
			if otter or rabbit:
				var line:=PackedVector3Array()
				for j in 7:
					var f:=j/6.
					line.append(p+Vector3(s*(.202-.02*k)*f,(1-k)*.036*f-.011*f*f,-.033*f))
				_stroke(line,.0039,CREAM,WOOD,.74)
	var nose_size:=Vector3(.067,.045,.044) if bear or otter else Vector3(.05,.035,.034)
	_nose(Vector3(0.,-.082-shift,-z-.090),nose_size,"c45c51" if rabbit or cat else INK)
	if otter:
		ball(Vector3(0.,-.194,-z-.078),Vector3(.077,.037,.022),INK)
		ball(Vector3(0.,-.212,-z-.092),Vector3(.047,.014,.014),"d06b58")
	# The smile hugs the paired pads even at the deep cleft between them.
	var line:=PackedVector3Array()
	for k in range(-16,17):
		var f:=k/16.
		var t:=absf(f)
		var x:=.111*f
		var y:=-.174-shift-(.009 if bear else .017)*sin(t*PI)+.018*t*t
		var dz:=-.101*sqrt(1.-pow((absf(x)-spread)/.102,2.)-pow((y+.141+shift)/.088,2.))
		line.append(Vector3(x,y,-z+dz-.002))
	_stroke(line,.0061,INK,WOOD,.97)
	var seam:=PackedVector3Array()
	for k in 9:
		var f:=k/8.
		var y:=lerpf(-.107-shift,-.175-shift,f)
		var dz:=-.101*sqrt(1.-pow(spread/.102,2.)-pow((y+.141+shift)/.088,2.))
		seam.append(Vector3(0.,y,-z+dz-.003-.007*pow(1.-f,3.)))
	_stroke(seam,.0044,INK,WOOD,.26)
	if rabbit:
		for s:float in [-1.,1.]: ball(Vector3(.016*s,-.207,-z-.084),Vector3(.015,.031,.013),CREAM,GLASS)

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

func _smile(p:Vector3,w:float,d:float)->void:
	var line:=PackedVector3Array()
	var curve:Vector3=Vector3(.245,.149,.155) if id==GUS else Vector3(.315,.183,.272) if id==MICA else Vector3(.157,.109,.097)
	var pad:Vector3=Vector3(.0,-.144,-.315) if id==GUS else Vector3(.0,-.124,-.124) if id==MICA else Vector3(.0,-.165,-.348)
	for j in range(-12,13):
		var f:=j/12.
		var x:=w*f
		var y:=p.y-d*sin(PI*absf(f))+.019*f*f
		var z:=pad.z-curve.z*sqrt(1.-pow(x/curve.x,2.)-pow((y-pad.y)/curve.y,2.))
		if id==MICA:z=minf(z,-.248-.18*sqrt(maxf(0.,1.-pow(x/.27,2.)-pow((y+.06)/.13,2.))))
		line.append(Vector3(x,y,z-.002))
	_stroke(line,.0076,INK,WOOD,.98)

func _bison()->void:
	eyes_at+=Vector3(.009,.014,-.009)
	ball(Vector3(0.,.139,.06),Vector3(.419,.269,.339),deep)
	for j in 13:
		var a:=TAU*j/13.
		var apex:=Vector3(.236*sin(a),.293+.021*cos(j*4.81),.209*cos(a))
		ball(apex,Vector3(.121,.091,.09),fur)
	for j in 13:
		var a:=TAU*j/13.
		var r:=Vector3(.322*sin(a),.181,.263*cos(a))
		ball(r,Vector3(.107,.128+.023*sin(j*3.88),.122),deep)
	for j in 6:
		var x:=.098*(j-2.5)
		ball(Vector3(x,.252-.52*x*x,-.198),Vector3(.095,.106,.11),fur)
	for s:float in [-1.,1.]:
		tuft(Vector3(s*.287,.092,-.047),Vector3(s*.357,-.268,.041),.119,deep)
		tuft(Vector3(s*.264,-.073,-.136),Vector3(s*.256,-.347,-.091),.105,deep)
		tuft(Vector3(s*.366,.049,-.012),Vector3(s*.517,-.063,.058),.088,fur)
		ball(Vector3(s*.087,-.235,-.168),Vector3(.129,.123,.111),deep)
	ball(Vector3(0.,-.144,-.315),Vector3(.245,.149,.155),cream)
	for s:float in [-1.,1.]:
		# A low warm rim sits proud of the snout. The nostril is inset
		# into it instead of resembling another shiny bead.
		var ring:=Basis(Vector3.UP,-.27*s)*Basis(Vector3.BACK,.57*s)
		var at:=Vector3(s*.103,-.11,-.452)
		ball(at-ring.z*.006,Vector3(.033,.024,.008),"462627",WOOD,ring)
		if c._hero:
			c._grid(26,8,func(u,v):
				var r:=.0059*cos(TAU*v)
				return at+ring*Vector3((.033+r)*sin(TAU*u),(.024+r)*cos(TAU*u),-.004-.013*sin(TAU*v)),
				"995a36",WOOD)
	_smile(Vector3(.0,-.214,-.452),.117,.008)

func _climbers()->void:
	var goat:=id==KIP
	eyes_at+=Vector3(.015,.008,-.008 if goat else -.022)
	for s:float in [-1.,1.]:
		var turn:=Basis(Vector3.UP,-s*.641)
		if not goat:
			ball(Vector3(s*.146,.026,-.223),Vector3(.132,.103,.054),cream,WOOD,turn)
			ball(Vector3(s*.196,-.108,-.191),Vector3(.037,.112,.037),deep,WOOD,turn)
		var p:=Vector3(s*.223,.145,.013)
		tuft(p,p+Vector3(s*.232,.145,.066),.09,fur)
		tuft(p+Vector3(.051*s,.026,-.033),p+Vector3(s*.213,.13,.018),.047,"db9076")
		tuft(Vector3(s*.24,-.096,-.032),Vector3(s*.309,-.232,.027),.082,cream)
		if goat: tuft(Vector3(s*.061,-.17,-.296),Vector3(.02*s,-.398,-.243),.077,fur)
	ball(Vector3(0.,-.083,-.279),Vector3(.133,.195,.141),fur)
	ball(Vector3(0.,-.165,-.348),Vector3(.157,.109,.097),cream)
	_nose(Vector3(0.,-.123,-.436),Vector3(.086,.049,.042),deep if goat else INK)
	_smile(Vector3(0.,-.206,-.44),.088,.008)

func _birds()->void:
	var raven:=id==VEGA
	var bill:="514c67" if raven else "f8a128"
	var low:="1c182a" if raven else "ca5223"
	for s:float in [-1.,1.]:
		var axis:=Basis(Vector3.UP,-s*.589)
		ball(Vector3(.166*s,.003,-.226),Vector3(.133,.114,.085),deep if raven else cream,WOOD,axis)
		if not raven: tuft(Vector3(.18*s,-.006,-.204),Vector3(.31*s,.09,.08),.067,"ee4623")
		for k in 3:
			var p:=Vector3(s*(.187+.024*k),-.04+.06*k,-.126)
			tuft(p,p+Vector3(s*.101,-.218,.146+.062*k),.084,cream if not raven and k<2 else fur)
	eyes_at.z=-.326 if raven else -.311
	# Two tapered mandibles, with an air gap and a gently hooked upper tip.
	for top in [true,false]:
		c._grid(16,14,func(u,v):
			var span:float=(.139 if raven else .115)*pow(1.-.988*v,.69)
			var length:=.421 if raven else .446
			var level:float=-.114+.022*sin(PI*v)+.025*v
			var height:float=span*(.406 if top else .286)
			var y:float=level+(.002+height if top else -.002-height)
			return Vector3(span*sin(TAU*u),y+height*cos(TAU*u),-.197-v*(length if top else length*.946)),bill if top else low,WOOD)
	for s:float in [-1.,1.]:
		ball(Vector3(.041*s,-.024,-.389),Vector3(.014,.009,.026),INK,SOFT)
	if not raven: ball(Vector3(0.,-.177,-.137),Vector3(.218,.141,.164),cream)

func _tortoise()->void:
	ball(Vector3(0.,-.124,-.124),Vector3(.315,.183,.272),cream)
	ball(Vector3(0.,-.06,-.248),Vector3(.27,.13,.18),fur)
	eyes_at=Vector3(.185,.047,-.32)
	for s:float in [-1.,1.]:
		ball(Vector3(.192*s,.044,-.232),Vector3(.108,.11,.088),fur)
		ball(Vector3(.044*s,-.06,-.425),Vector3(.009,.012,.004),deep,WOOD)
		for j in 3:
			var x:=.188+.018*j
			var y:=-.081+.021*(j%2)
			var z:=-.248-.18*sqrt(1.-pow(x/.27,2.)-pow((y+.06)/.13,2.))
			ball(Vector3(s*x,y,z),Vector3(.011,.013,.004),cream,WOOD,Basis(Vector3.UP,-.69*s))
	_smile(Vector3(0.,-.152,-.401),.131,.01)
	ball(Vector3(0.,.14,.015),Vector3(.47,.058,.453),"e5ae55",CLOTH)
	ball(Vector3(.0,.227,.023),Vector3(.314,.153,.297),"ecc375",CLOTH)
	c._rim(Vector3(.0,.204,.021),Vector3(.311,0,.294),.042,"ac4924",CLOTH)
	c._rim(Vector3(.0,.17,.021),Vector3(.316,0,.302),.012,"602f19",SOFT)
	if c._hero:
		for j in 48:
			var a:=TAU*j/48.
			var p:=Vector3(.353*sin(a),.203,.021+.336*cos(a))
			var dir:=Vector3(.012*cos(a),.004,-.011*sin(a))
			taper(p-dir,p+dir,.0024,.0024,"f6c881",CLOTH)
		c._rim(Vector3(.0,.136,.015),Vector3(.464,0,.446),.009,"b47135",CLOTH)

# Each eyecup has a rigid optical axis and a flexible back. The center of the
# soft rolled gasket follows the nearest cheek, skull or marking underneath
# the rim. Forms are gathered from the sculpt during construction only.
var forms:Array[Transform3D]=[]
var head_size:=Vector3.ZERO
var lens_parts:Array=[]
var collecting:=false

func _skin(pos:Vector3,axis:Vector3)->float:
	var nearest:=.16
	for transform in forms:
		var ray:Vector3=transform.basis*axis
		var point:Vector3=transform*pos
		var d:=ray.length_squared()
		var b:=point.dot(ray)
		var disc:=b*b-d*(point.length_squared()-1.)
		if disc>=.0:
			var hit:=(-b-sqrt(disc))/d
			if hit>-.16:nearest=minf(nearest,hit)
	return nearest

func _outline(a:float,r:Vector2,side:float,edge:float)->Vector3:
	var dx:=sin(a)
	var dy:=cos(a)
	# A rolled lower edge clears the bear's projecting whisker pads.
	if id==MAPLE:
		dy+=.134*smoothstep(-.04,.65,-side*dx)*smoothstep(.0,.68,-dy)
	return Vector3(dx*(r.x+edge),dy*(r.y+edge),0.)

# Turn the cross sections around the same aperture, keeping a separate
# normal at each rolled, leather or metal edge.
func _turn(p:Vector3,b:Basis,r:Vector2,s:float,profile:PackedVector2Array,tint:String,finish:int,depth:=PackedFloat32Array())->void:
	var steps:=(64 if c._hero else 24)
	c._grid(steps,profile.size()-1,func(u,v):
		var ring:Vector2=profile[roundi(v*(profile.size()-1))]
		var z:float=ring.y
		if not depth.is_empty():z=lerpf(-.054,depth[roundi(u*steps)%steps],z)
		var at:=_outline(-TAU*u,r,s,ring.x)
		return p+b*(at+Vector3.BACK*z),tint,finish)

func _packing(p:Vector3,b:Basis,r:Vector2,s:float,hide:String)->void:
	var steps:=(64 if c._hero else 24)
	var seat:=PackedFloat32Array()
	for j in steps:
		var a:=-TAU*j/steps
		var touch:=_skin(p+b*_outline(a,r,s,.007),b.z)
		seat.append(clampf(touch+.011,-.026,.105))
	# Roll the pad around shallow changes in the cheek contour.
	var raw:=seat.duplicate()
	for i in steps:
		var sides:=.5*(raw[i-1]+raw[(i+1)%steps])
		seat[i]=maxf(raw[i]-.003,lerpf(raw[i],sides,.68))
	var profile:=PackedVector2Array([
		Vector2(-.009,.09),Vector2(-.006,.02),Vector2(.002,.0),
		Vector2(.011,.026),Vector2(.015,.085),Vector2(.016,.182),
		Vector2(.015,.234),Vector2(.011,.332),Vector2(.011,.42),
		Vector2(.016,.54),Vector2(.018,.65),Vector2(.017,.838),
		Vector2(.012,.941),Vector2(.007,1.),Vector2(-.007,1.),
		Vector2(-.009,.82),Vector2(-.009,.09)])
	if c._distant:
		profile=PackedVector2Array([Vector2(-.009,.0),Vector2(.011,.0),Vector2(.016,.17),Vector2(.013,.93),Vector2(-.009,.95),Vector2(-.009,.0)])
	_turn(p,b,r,s,profile,hide,SOFT,seat)
	if c._hero:
		var welt:=PackedVector2Array()
		for j in 7:
			welt.append(Vector2(.0158+.0014*cos(TAU*j/6.),.178+.018*sin(TAU*j/6.)))
		_turn(p,b,r,s,welt,"b96837" if id!=VEGA else "856d76",SOFT,seat)

func _stud(at:Vector3,frame:Basis,r:float,tint:String)->void:
	var center:=at-frame.z*r*.25
	ball(center,Vector3(r,r,r*.487),tint,ALLOY,frame)
	if not c._hero:return
	var line:=PackedVector3Array()
	for j in 7:
		var f:=float(j-3)*.254
		line.append(center+frame*Vector3(f,0.,-.472*sqrt(1.-f*f))*r)
	_stroke(line,r*.103,"492718" if id!=VEGA else INK,SOFT,.37)

func _bezel(p:Vector3,b:Basis,r:Vector2,s:float)->void:
	var rim:="c9e5ed" if id==VEGA else "e6a655"
	var shadow:="4a5363" if id==VEGA else "87431f"
	var seal:="302c3d" if id==VEGA else "492519"
	_packing(p,b,r,s,"302f46" if id==VEGA else "6a3724")
	var profile:=PackedVector2Array([
		Vector2(-.012,-.048),Vector2(-.012,-.063),Vector2(-.010,-.068),
		Vector2(-.006,-.071),Vector2(.003,-.071),Vector2(.008,-.069),
		Vector2(.010,-.065),Vector2(.010,-.060),Vector2(.008,-.058),
		Vector2(.008,-.052),Vector2(.005,-.049),Vector2(-.012,-.048)])
	_turn(p,b,r,s,profile,rim,ALLOY)
	if not c._distant:
		var groove:=PackedVector2Array([Vector2(.008,-.059),Vector2(.009,-.058),
			Vector2(.009,-.056),Vector2(.008,-.055)])
		_turn(p,b,r,s,groove,shadow,ALLOY)
		var gasket:=PackedVector2Array([Vector2(-.015,-.047),Vector2(-.015,-.062),
			Vector2(-.014,-.065),Vector2(-.012,-.066),Vector2(-.01,-.064),Vector2(-.01,-.047)])
		_turn(p,b,r,s,gasket,seal,SOFT)
		for j in [1,3,5,7]:
			var a:float=PI*j*.25
			_stud(p+b*(_outline(a,r,s,-.001)+Vector3.FORWARD*.0709),
				b*Basis(Vector3.BACK,-a+.14),.0044,shadow)
	# Frontal glazed surfaces. The raised binocular on Riff's left ends
	# in a second recessed element, with its own rolled edge and knurls.
	if id!=MAPLE:
		var scope:bool=id==RIFF and s<0.
		var radius:=r.x-.013
		var drop:=.065 if not scope else .12
		if scope:
			taper(p-b.z*.062,p-b.z*.114,radius,radius*.782,shadow,ALLOY)
			c._rim(p-b.z*.114,Vector3(radius*.72,0.,radius*.72),.008,rim,ALLOY,b*Basis(Vector3.RIGHT,PI*.5))
			if c._hero:
				for k in 42:
					var side:=b*Vector3(cos(TAU*k/42.),sin(TAU*k/42.),0.)*radius
					taper(p-b.z*.076+side*.94,p-b.z*.103+side*.825,.0021,.0021,rim,ALLOY)
			radius*=.66
		var index:int=c._geo[GLASS][0].size()
		var tint:="418698" if id==VEGA or scope else "225667"
		c._grid(46 if c._hero else 22,7,func(u,v):
			return p+b*Vector3(-radius*v*sin(TAU*u),radius*v*cos(TAU*u),-drop-.018*(1.-v*v)),tint,GLASS)
		var g:Array=c._geo[GLASS]
		for k in range(index,g[0].size()):
			var q:Vector3=b.inverse()*(g[0][k]-p)
			g[2][k]=Color(tint).lerp(Color("0c172c"),smoothstep(-.88,.61,q.y/radius)*.72)
		if c._hero:
			var ref:=Vector2(radius+.001,radius+.001)
			lens_parts.append([p-b.z*(drop-.064),b,ref,s,.0194])
	elif c._hero:lens_parts.append([p,b,Vector2(r.x-.013,r.y-.013),s,.013])

func _lenses()->void:
	if lens_parts.is_empty():return
	c._begin()
	for glass in lens_parts:
		var p:Vector3=glass[0]
		var b:Basis=glass[1]
		var r:Vector2=glass[2]
		c._grid(64,10,func(u,v):
			var pos:Vector3=_outline(-TAU*u,r,glass[3],0.)*v
			pos.z=-.064-glass[4]*(1.-v*v)
			return p+b*pos,"ffffff",JEWEL)
	_glass(c._head,"Optics")

func _belt_point(t:float,start:Vector3,s:float)->Vector3:
	if id==MAPLE:
		var p:=start.lerp(Vector3(.341*s,.056,-.064),t)
		p.x+=s*.019*sin(PI*t)
		p.y+=.009*sin(PI*t)
		return p
	var angle:=lerpf(atan2(s*start.x/head_size.x,-start.z/head_size.z),PI,t)
	var y:=lerpf(start.y,.103,smoothstep(.0,.39,t))
	var f:=sqrt(1.-pow((y+.026)/head_size.y,2.))
	# The band follows the wearer's actual ellipsoid, relaxing into the
	# buckle at the rear. Extra room across temple markings supports Riff.
	var mark:=.021*sin(PI*clampf(t/.48,0.,1.)) if id==RIFF else .0
	var band:=Vector3(sin(angle)*s*(head_size.x*f+.005+mark),y,-cos(angle)*(head_size.z*f+.005))
	var exit:=start+Vector3(.234*s,-.142,.422)*t
	return exit.lerp(band,smoothstep(.01,.15,t))

func _belt(start:Vector3,s:float)->void:
	var color:="31283c" if id==VEGA else "7b3d24"
	var metal:="d2e1ec" if id==VEGA else "e8a75a"
	var steps:=10 if id==MAPLE else 36
	var positions:=PackedVector3Array()
	var normals:=PackedVector3Array()
	var up:=PackedVector3Array()
	var width:=.027 if id==MAPLE else .031
	for j in steps+1:
		var t:=float(j)/steps
		var tangent:=(_belt_point(t+.001,start,s)-_belt_point(t-.001,start,s)).normalized()
		var n:=Vector3.UP.cross(tangent).normalized()
		positions.append(_belt_point(t,start,s))
		normals.append(n*s)
		up.append(tangent.cross(n).normalized())
	c._grid(16 if c._hero else 8,steps,func(u,v):
		var i:=roundi(v*steps)
		var x:float=-sin(TAU*u)*s
		var y:float=cos(TAU*u)
		return positions[i]+signf(x)*pow(absf(x),.48)*.0098*normals[i]+signf(y)*pow(absf(y),.42)*width*up[i],
		color,SOFT)
	if c._distant:return
	for k:float in [-1.,1.]:
		for j in steps:
			var p:=positions[j]+normals[j]*.0092+up[j]*width*.726*k
			var q:=positions[j+1]+normals[j+1]*.0092+up[j+1]*width*.726*k
			taper(p.lerp(q,.095),p.lerp(q,.643),.0014,.0014,"f2c582",CLOTH)
	var j:=4 if id==MAPLE else 9
	var a:=positions[j]+.012*normals[j]
	var h:=up[j]*(width+.003)
	for k:float in [-1.,1.]:
		var left:=j-1
		var right:=j+1
		var delta:=.012
		var p:=positions[left]+normals[left]*delta
		var q:=positions[right]+normals[right]*delta
		taper(p+h*k,q+h*k,.0042,.0042,metal,ALLOY)
		var at:=p if k<0. else q
		taper(at+h,at-h,.005,.005,metal,ALLOY)
		dot(at+h,.005,metal,ALLOY)
		dot(at-h,.005,metal,ALLOY)
	taper(a+h,a-h,.004,.004,metal,ALLOY)

func _spectacles()->void:
	var pilot:=id==MAPLE
	var metal:="c9e5ed" if id==VEGA else HONEY
	var saved:bool=c._cut
	c._cut=false
	var ends:=PackedVector3Array()
	for s:float in [-1.,1.]:
		var yaw:=.425 if pilot else .508
		var elev:=.0 if pilot else (.682+.076*s if id==RIFF else .70)
		var b:=Basis(Vector3.UP,-s*yaw)*Basis(Vector3.RIGHT,elev)
		var p:Vector3=eyes_at*Vector3(s,1.,1.) if pilot else Vector3(0.,-.026,0.)-b.z*head_size
		var width:=.101 if id!=RIFF else (.115 if s<0. else .088)
		var r:=Vector2(.106,.097) if pilot else Vector2.ONE*width
		_bezel(p,b,r,s)
		var anchor:=p+b*Vector3(s*(r.x+.008),0.,-.039)
		_belt(anchor,s)
		# The tab wraps around a vertical hinge held between two end caps.
		var hinge:=anchor+b.x*.007*s
		taper(hinge-b.y*.032,hinge+b.y*.032,.012,.012,"41271e",SOFT)
		for j:float in [-1.,1.]:
			taper(hinge+b.y*.022*j,hinge+b.y*.032*j,.014,.014,metal,ALLOY)
		var stud:=anchor+b*Vector3(-.009*s,0.,-.025)
		_stud(stud,b,.012,metal)
		var point:=p+b*(_outline(-s*1.376,r,s,-.0)+Vector3.FORWARD*.061)
		ends.append(point)
		ball(point,Vector3(.016,.024,.011),metal,ALLOY,b)
		_stud(point-b.z*.011,b*Basis(Vector3.BACK,.16*s),.006,"7a4022")
	for k in [0,1]:
		var arch:=PackedVector3Array()
		for j in 25:
			var t:=j/24.
			var point:=ends[0].lerp(ends[1],t)
			var crown:=sin(PI*t)
			point.y+=.018*crown-k*.013
			point.z-=.024*crown-k*.003
			arch.append(point)
		_stroke(arch,.009 if k==0 else .008,metal if k==0 else "4a231b",ALLOY if k==0 else SOFT,.12)
	if not pilot:
		var center:=_belt_point(1.,Vector3(.22,.201,-.15),1.)
		var p:=center+Vector3.BACK*.009
		var w:=Vector3.RIGHT*.055
		var h:=Vector3.UP*.036
		for k:float in [-1.,1.]:
			taper(p+w*k-h,p+w*k+h,.006,.006,metal,ALLOY)
			taper(p-w+h*k,p+w+h*k,.006,.006,metal,ALLOY)
			taper(p+w*k,p+w*k+Vector3.BACK*.003,.005,.005,"65402e",ALLOY)
		taper(p-h,p+h,.005,.005,metal,ALLOY)
		taper(p+Vector3.BACK*.003,p-w+Vector3.BACK*.003,.003,.003,metal,ALLOY)
	c._cut=saved


func _carving()->void:
	if id==MICA:
		for j in 19:
			var angle:=j*TAU/19.
			dot(Vector3(.293*sin(angle),-.082+.048*sin(angle*5.),.291*cos(angle)),.028,deep)
		return
	if id in [RIO,VEGA]:
		for s:float in [-1.,1.]:
			for j in 8:
				var base:=Vector3(.155*s,.141-.032*j,.034)
				var end:=Vector3((.267-.025*j)*s,.279-.066*j,.389+.073*sin(.45*j))
				tuft(base,end,.083,deep if j%3==0 else fur,.61)
		return
	for j in (14 if c._distant else 27):
		var n:=14 if c._distant else 27
		var a:float=(j/float(n-1)-.5)*3.49
		var width:=.305 if id in [MAPLE,DASH,KIP] else .323
		var theta:=Vector3(sin(a),0.,cos(a))
		var origin:=theta*(width-.051)+Vector3.UP*(.021+.047*sin(18.*a))
		var end:=theta*(width-.016+.014*sin(14.*a))+Vector3.DOWN*(.202+.027*sin(j*7.78))+Vector3.BACK*.018
		tuft(origin,end,.061,fur)
	if id in [MAPLE,JUNE,FERN,RIFF,SCOUT]:
		for s:float in [-1.,1.]:
			for j in 3:
				var p:=Vector3(.237*s,-.073-.034*j,-.156)
				tuft(p,p+Vector3(.104*s,-.067-.019*j,.105),.041,fur if id not in [FERN,RIFF,SCOUT] else cream)
	if id==SCOUT:
		for s:float in [-1.,1.]:
			for k in 4:
				var a:=s*(.37+.32*k)
				tuft(Vector3(.187*sin(a),.193,.197*cos(a)),Vector3(.342*sin(a),-.016,.341*cos(a)),.041,deep)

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
	ALPHA=.046+.47*rim*rim;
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
	var size:=.543 if id!=SCOUT else .581
	var narrow:=.59 if id==SCOUT else 1.
	# The inner opening in Scout's iris is tall and narrow. All outer
	# limbal rings are circular. Each ring sits on a separate radial bevel.
	var steps:=96 if c._hero else 24
	var bands:=[0.,.51,.88,1.,1.033,1.086,1.31,1.56,.915/size,.95/size,.984/size,1./size]
	var heights:=[.0035,.003,.0026,.0021,.0034,.0039,.0032,.0031,.003,.0034,.0023,.0002]
	var dark:=Color("170e1a")
	var colors:Array[Color]=[dark,Color("130d14"),Color("170b15"),Color("341c19"),
		tint.darkened(.64),tint.lightened(.22),tint,tint.lightened(.07),
		tint.darkened(.17),Color("40201b"),Color("261922"),Color("492f25")]
	var rings:=bands.size()-1
	c._begin()
	c._grid(steps,rings,func(u,v):
		var j:=roundi(v*rings)
		var r:float=bands[j]*size
		var x:float=lerpf(narrow,1.,smoothstep(size,.97,r))
		var a:float=TAU*u
		var cut:=.00042*sin(38.*a+2.*r)*smoothstep(.5,.65,r)*(1.-smoothstep(.88,.93,r))
		return _orb(-sin(a)*r*rad*x,cos(a)*r*rad,heights[j]+cut),
		"ffffff",JEWEL)
	var surface:Array=c._geo[JEWEL]
	for j in rings+1:
		var r:float=bands[j]*size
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
	for patch in [Vector3(.011,.018,.010),Vector3(-.012,-.009,.0044)]:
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
	var tip:float=.072*side*x*card[2]
	var border:float=.071*peak*pow(envelope,1.21)
	var closed:=(-.009+(-.0004 if upper else .0004))*envelope
	var y:=lerpf(closed,border,open)
	var wide:=lerpf(.082,.113,v)
	var py:=lerpf(y,(.108 if upper else -.108)*envelope,v)+tip*(1.-v)
	var depth:=.008+.0037*sin(PI*v)-.007*pow(v,3.)
	return _orb(wide*x,py,depth)

func _eyelid_mesh(side:float,open:float)->Array:
	var steps:=32 if c._hero else 14
	c._begin()
	var tint:=deep if id in [RIFF,VEGA] else cream if id in [DASH,RIO] else fur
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
		if upper and id in [JUNE,FERN]:
			var outer:=_lid_point(.856*side,side,true,open,.0)
			for i in 2:
				var tip:=outer+Vector3((.019+.015*i)*side,.031-.01*i,.007)
				taper(outer,tip,.006,.001,INK,WOOD)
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

func features()->void:
	_lenses()
	for s:float in [-1.,1.]:
		var p:=eyes_at*Vector3(s,1.,1.)
		var basis:=Basis(Vector3.UP,-s*.425)
		var eye:Node3D=c._part(c._head,"Eye",p+basis.z*PIVOT)
		eye.basis=basis
		c._eyes.append(eye)
		c._begin()
		_sclera(eye)
		_jewel(eye)
		_lids(eye,s)
		var peak:float=EXPRESSIONS[id][0]*.071
		var elevation:=peak+.026
		var brow:Node3D=c._part(c._head,"Brow",p+basis*Vector3(0.,elevation,0.))
		brow.basis=basis
		brow_nodes.append(brow)
		brow_base.append(brow.position)
		c._begin()
		var tint:=cream if id in [VEGA,GUS,MICA] else deep
		c._grid(13 if c._hero else 8,20 if c._hero else 9,func(u,v):
			var x:float=v*2.-1.
			var y:float=.008-.014*x*x+.007*s*x
			var radial:=.063*x
			var reach:=_orb(radial,y+elevation,.0105).z+PIVOT+.004
			var shape:=pow(maxf(.0001,1.-x*x),.70)*(1.-s*.22*x)
			var width:=.014 if id==MAPLE else .019
			return Vector3(radial,y-width*shape*sin(TAU*u),reach+.023*shape*cos(TAU*u)),tint,WOOD)
		c._commit(brow)
		_ear(s)
	if id in [VEGA,RIO]:
		for i in (6 if id==VEGA else 5):
			var plume:Node3D=c._part(c._head,"Plume",Vector3(.036*(i-1),.206,-.011))
			crests.append(plume)
			c._begin()
			var high:=.223 if id==VEGA else .302
			var end:=Vector3(.046*(i-2),high*(1.-.256*i),.433+i*.019)
			tuft(Vector3.ZERO,end,.082,deep if i%2==0 else fur)
			c._commit(plume)

# Leather cushion, turned retaining ring and domed enamel insignia. The
# headset overlaps the helmet shell, hiding the end of the temple webbing.
func _cup_ring(center:Vector3,axes:Basis,profile:PackedVector2Array,color:String,material:int)->void:
	c._grid(64 if c._hero else 22,profile.size()-1,func(u,v):
		var ring:Vector2=profile[roundi(v*(profile.size()-1))]
		return center+axes*Vector3(-ring.x*sin(TAU*u),ring.x*cos(TAU*u),-ring.y),color,material)

func _headset(s:float)->void:
	var center:=Vector3(.319*s,.068,-.066)
	var axes:=Basis(Vector3.UP,-s*PI*.5)
	var saved:bool=c._cut
	c._cut=false
	_cup_ring(center,axes,PackedVector2Array([
		Vector2(.068,.024),Vector2(.081,.03),Vector2(.092,.033),
		Vector2(.099,.032),Vector2(.103,.028),Vector2(.106,.021),
		Vector2(.106,.011),Vector2(.102,.004),Vector2(.103,-.004),
		Vector2(.096,-.018),Vector2(.081,-.035),Vector2(.067,-.044)]),"65311d",SOFT)
	_cup_ring(center,axes,PackedVector2Array([
		Vector2(.065,.034),Vector2(.067,.041),Vector2(.071,.045),
		Vector2(.075,.045),Vector2(.078,.043),Vector2(.086,.043),
		Vector2(.09,.045),Vector2(.094,.043),Vector2(.096,.039),
		Vector2(.096,.035),Vector2(.094,.031),Vector2(.091,.029),
		Vector2(.076,.028)]),"db9340",ALLOY)
	_cup_ring(center,axes,PackedVector2Array([
		Vector2(.061,.038),Vector2(.062,.041),Vector2(.064,.043),
		Vector2(.066,.042),Vector2(.068,.04),Vector2(.07,.036)]),"57251c",ALLOY)
	_cup_ring(center,axes,PackedVector2Array([
		Vector2(.0,.05),Vector2(.019,.0491),Vector2(.038,.0464),
		Vector2(.053,.043),Vector2(.061,.04),Vector2(.063,.037)]),"21525b",0)
	if c._hero:
		# The thread sits on the leather shoulder just outside the metal lip.
		for j in 36:
			var line:=PackedVector3Array()
			for k in 3:
				var a:=TAU*(j+.31*k)/36.
				line.append(center+axes*Vector3(.1*cos(a),.1*sin(a),-.0313))
			_stroke(line,.00145,"e5ad6c",CLOTH,.14)
		for j in 4:
			var a:=TAU*(j+.5)/4.
			var spot:=center+axes*Vector3(.082*cos(a),.082*sin(a),-.043)
			_stud(spot,axes*Basis(Vector3.BACK,a),.0052,"80431d")
	# A continuous brass mountain crest follows the curvature of the dome.
	var profile:=[Vector2(-.041,-.014),Vector2(-.013,.021),Vector2(.003,.000),
		Vector2(.015,.009),Vector2(.04,-.014)]
	for k in range(1,profile.size()):
		var path:=PackedVector3Array()
		for j in 7:
			var q:Vector2=profile[k-1].lerp(profile[k],j/6.)
			path.append(center+axes*Vector3(q.x,q.y,-.05+q.length_squared()*2.5))
		_stroke(path,.0047,"fff2cb",ALLOY,.01)
		dot(path[0],.0047,"fff2cb",ALLOY)
		if k==profile.size()-1:dot(path[-1],.0047,"fff2cb",ALLOY)
	ball(center+axes*Vector3(.021,.025,-.047),Vector3(.009,.009,.0035),"ffae3e",ALLOY,axes)
	c._cut=saved

func _round_ear(s:float)->void:
	var radius:=.75 if id==PIP else 1.
	var outer:=cream if id==RIFF else fur
	var inner:=fur if id==RIFF else "c86a47"
	var lip:="713527" if id==MAPLE else deep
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
	for k in 13:
		var a:float=lerpf(-.83,3.18,k/12.)+.036*sin(k*4.)
		var radial:=Vector3(cos(a)*s,sin(a),0.)
		var drift:=Vector3(-sin(a)*s,cos(a),0.)
		var reach:float=.132+.006*cos(4.67*k)
		var p:=radial*.085+Vector3.UP*.009
		var q:=radial*reach+drift*.022+Vector3(.004*s,.009,.007)
		tuft(frame*p*radius,frame*q*radius,.021*radius,outer)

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
		var ridge:=.049*sin(TAU*v*score)*(1.-smoothstep(.09,.71,v)) if c._hero else .0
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
	var span:=.281 if rabbit else .193
	var start:=.249 if rabbit else .067
	var width:=.107 if rabbit else .13
	var depth:=.076 if rabbit else .128
	c._grid(sides,rings,func(u,v):
		var profile:Vector2=rim[roundi(v*rings)]
		var dy:float=profile.x*cos(TAU*u)
		var dx:float=-profile.x*sin(TAU*u)
		var t:=.5+.5*dy
		var reach:float=1.+.136*dy if rabbit else 1.-.526*dy
		var y:=start+span*dy
		var x:=t*s*(.051 if rabbit else .074)+dx*width*reach
		var z:float=-depth*profile.y*(1.-.614*dy*dy)+(.051 if not rabbit else -.051)*t*t+.014*s*dx
		return Vector3(x,y,z),deep,WOOD)
	for j in rings+1:
		var color:Color=tone[mini(j,tone.size()-1)]
		for i in sides+1:
			var y:=cos(TAU*i/sides)
			var tint:Color=color.darkened(.061-.059*y)
			if j>4 and j<=10:
				var tip:=smoothstep(.65,.92,y)
				tint=tint.lerp(Color(deep),tip)
			g[2][index+j*(sides+1)+i]=tint
	if id==SCOUT:
		var base:=Vector3(s*.068,.227,.032)
		tuft(base,base+Vector3(s*.069,.139,.07),.024,INK)
		tuft(base,base+Vector3(s*.009,.149,.067),.017,INK)

func _ear(s:float)->void:
	if id in [VEGA,RIO,MICA]:return
	var ear:Node3D=c._part(c._head,"Ear",Vector3(.245*s,.205,0.))
	c._ears.append(ear)
	c._begin()
	match id:
		MAPLE,PIP,RIFF:
			if id==PIP:ear.position=Vector3(.307*s,.073,-.027)
			if id==RIFF:ear.position=Vector3(.23*s,.199,.023)
			if id==MAPLE:ear.position=Vector3(.273*s,.264,-.023)
			_round_ear(s)
		JUNE:
			ear.position=Vector3(.106*s,.208,.055)
			_long_ear(s,true)
		GUS:
			ear.position=Vector3(.339*s,.116,-.054)
			_horn([Vector3(-.035*s,-.02,.018),Vector3(.152*s,.041,-.01),
				Vector3(.251*s,.152,-.053),Vector3(.199*s,.283,-.097)],
				.111,.006,"e5b26a",CREAM,8)
		DASH,KIP:
			ear.position=Vector3(.134*s,.201,.021)
			var prong:=id==DASH
			var col:="45302a" if prong else "746158"
			var h:=.327 if prong else .218
			_horn([Vector3(0.,-.029,-.008),Vector3(s*.04,h*.55,.011),
				Vector3(.061*s,h*.93,.065),Vector3(s*.013,h,.169)],.056,.005,col,INK,9)
			if prong:
				_horn([Vector3(s*.025,h*.43,.025),Vector3(s*.077,h*.48,.014),
					Vector3(s*.121,h*.61,-.05),Vector3(s*.132,h*.787,-.067)],.036,.004,col,INK,5)
		FERN,SCOUT:
			ear.position=Vector3(.22*s,.179,-.036)
			_long_ear(s,false)
	c._commit(ear)

func react(t:float,steer:float,pace:float,brake:float,load:float,air:float,hit:float)->void:
	var cycle:=t+id*1.37
	for i in c._ears.size():
		var s:= -1. if i==0 else 1.
		var wave:=sin(cycle*8.+i*1.04)
		var ear:Node3D=c._ears[i]
		if id==JUNE:
			var flick:=pow(maxf(.0,sin(4.27*t-s*.89)),12.)
			ear.rotation=Vector3(.16+.54*pace-.24*brake-.21*load+.18*air+.12*wave+.11*flick,0.,-.197*s+.068*wave+.185*steer+.13*hit+s*.086*flick)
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
		var eyebrow:=brow_nodes[i]
		var squint:=.137*brake+.23*absf(hit)+.082*load
		var alert:=.11*air+.063*sin(cycle*3.71)
		var wink:=.0
		if i and id in [PIP,RIFF,SCOUT,DASH] and t<2.:
			wink=.91*(1.-smoothstep(.027,.169,absf(t-.64-.08*(id%4))))
		irises[i].rotation=Vector3(gaze_y*.59-.008,s*.129-focus*.59,0.)
		var shut:=1.-clampf(blink*(1.-squint+alert)*(1.-wink),0.,1.)
		eyelids[i].set_blend_shape_value(0,1.-absf(shut*2.-1.))
		eyelids[i].set_blend_shape_value(1,maxf(0.,shut*2.-1.))
		var rest:float=[-.08,-.27,-.28,-.31,.10,-.08,-.265,-.22,-.27,-.35,.047,-.302][id]
		var attitude:=.171*pace+.119*steer*s+.071*sin(cycle*2.83)+squint*.47
		eyebrow.rotation.z=s*(rest+attitude)*.61
		var lift:=.013*air-.008*brake+.004*cos(cycle*4.1)+(.009*s if id==DASH else .0)
		eyebrow.position=brow_base[i]+Vector3.UP*lift+c._eyes[i].basis.z*lift*.54
