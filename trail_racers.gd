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

func head()->void:
	var size:Vector3=[
		Vector3(.318,.295,.307),Vector3(.312,.318,.305),Vector3(.379,.327,.326),
		Vector3(.345,.277,.321),Vector3(.306,.327,.338),Vector3(.289,.346,.302),
		Vector3(.314,.282,.316),Vector3(.345,.301,.319),Vector3(.339,.279,.323),
		Vector3(.30,.321,.291),Vector3(.336,.296,.314),Vector3(.279,.308,.313)
	][id]
	ball(Vector3(0.,-.026,0.),size,fur)
	var eye_y:float=[-.035,-.015,-.014,-.012,.015,.027,.005,.001,.006,.028,.007,.037][id]
	eyes_at=Vector3(size.x*.492,eye_y,-size.z*.881)
	match id:
		GUS: _bison()
		VEGA,RIO: _birds()
		MICA: _tortoise()
		DASH,KIP: _climbers()
		_: _mammals()
	_carving()
	match id:
		MAPLE:
			c._pilot()
			_pilots()
		JUNE:
			_goggles()
			for i in range(-1,2):
				tuft(Vector3(i*.041,.175,-.111),Vector3(i*.097,.315-.039*abs(i),-.131),.054,fur)
		VEGA,RIFF: _goggles()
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
		else:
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
			for k in range(-1,2):
				tuft(Vector3(k*.094,.208,-.179),Vector3(k*.067,.12-.046*(1-abs(k)),-.293),.028,deep,.53)
			for j in 2:
				tuft(Vector3(s*.278,.032+j*.064,-.145),Vector3(s*.353,.001+j*.045,-.058),.022,deep)
		if rabbit or otter:
			ball(Vector3(.119*s,-.166,-.185),Vector3(.149,.109,.129),cream,WOOD,turn)
		if otter or rabbit:
			for k in 3:
				var a:=Vector3(.112*s,-.151+.019*k,-z-.079)
				taper(a,a+Vector3(.177*s,.03*(k-1),-.033),.007,.002,CREAM)
		var blush:="bd6544" if bear else "ff9879"
		ball(Vector3(s*.239,-.089,-.231),Vector3(.047,.021,.019),blush,WOOD,turn)
	if fox or raccoon or cat:
		ball(Vector3(0.,-.076,-.286),Vector3(.126,.124,.161 if fox else .128),fur)
	if rabbit:
		ball(Vector3(0,.022,-.283),Vector3(.048,.16,.038),cream)
	if bear or otter:
		ball(Vector3(0.,-.163,-.274),Vector3(.198,.123,.138),cream)
	var spread:=.062 if bear or otter else .048
	for s:float in [-1.,1.]:
		ball(Vector3(s*spread,-.141,-z),Vector3(.102,.088,.101),cream)
		for k in 3:
			var p:=Vector3((spread+.024+.026*k)*s,-.129-.011*(k%2),-z-.099+.011*k)
			dot(p,.0065,"815030")
	var nose_size:=Vector3(.067,.045,.044) if bear or otter else Vector3(.05,.035,.034)
	_nose(Vector3(0.,-.082,-z-.090),nose_size,"c45c51" if rabbit or cat else INK)
	if otter:
		ball(Vector3(0.,-.194,-z-.078),Vector3(.077,.037,.022),INK)
		ball(Vector3(0.,-.212,-z-.092),Vector3(.047,.014,.014),"d06b58")
	_smile(Vector3(0.,-.179,-z-.102),.106,.006 if cat or bear else .019)
	taper(Vector3(0.,-.11,-z-.102),Vector3(0.,-.179,-z-.102),.006,.006,INK)
	if rabbit:
		for s:float in [-1.,1.]: ball(Vector3(.016*s,-.197,-z-.091),Vector3(.015,.031,.013),CREAM,GLASS)

func _nose(p:Vector3,r:Vector3,col:String)->void:
	ball(p,r,col,GLASS)
	ball(p+Vector3(-r.x*.27,r.y*.44,-r.z*.81),r*Vector3(.22,.12,.15),"e6c5a0",GLASS)

func _smile(p:Vector3,w:float,d:float)->void:
	for s:float in [-1.,1.]:
		var prev:=p
		for j in range(1,8):
			var f:=float(j)/7.
			var at:=p+Vector3(w*f*s,-d*sin(PI*f)+.015*f,.015*(2.*f-1.)*(2.*f-1.)-.001)
			taper(prev,at,.0073,.007,INK)
			prev=at

func _bison()->void:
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
		ball(Vector3(s*.103,-.11,-.455),Vector3(.035,.028,.019),INK,SOFT,Basis(Vector3.BACK,.57*s))
	_smile(Vector3(.0,-.214,-.452),.117,.008)

func _climbers()->void:
	var goat:=id==KIP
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
	var bill:="393547" if raven else "f8a128"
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
	eyes_at=Vector3(.185,.037,-.305)
	for s:float in [-1.,1.]:
		ball(Vector3(.192*s,.044,-.232),Vector3(.108,.11,.088),fur)
		dot(Vector3(.044*s,-.06,-.424),.012,deep)
		for j in 3:
			dot(Vector3(s*(.206+.02*j),-.073+.024*(j%2),-.362+.018*j),.013,cream)
	_smile(Vector3(0.,-.152,-.401),.131,.01)
	ball(Vector3(0.,.14,.015),Vector3(.47,.058,.453),"e5ae55",CLOTH)
	ball(Vector3(.0,.227,.023),Vector3(.314,.153,.297),"ecc375",CLOTH)
	c._rim(Vector3(.0,.204,.021),Vector3(.311,0,.294),.042,"ac4924",CLOTH)
	c._rim(Vector3(.0,.17,.021),Vector3(.316,0,.302),.012,"602f19",SOFT)

func _goggles()->void:
	var raven:=id==VEGA
	var rim:="c8e6f9" if raven else HONEY
	var leather:="302f46" if raven else "6d361e"
	var strap_width:=.315 if id==RIFF else .283
	c._rim(Vector3(0.,.117,0.),Vector3(strap_width,0,.278),.029,leather,SOFT)
	c._rim(Vector3(0.,.103,0.),Vector3(strap_width+.021,0.,.299),.006,"a77956",SOFT)
	for k in 9:
		var a:=.33*(k-4)
		dot(Vector3((strap_width+.029)*sin(a),.117,.308*cos(a)),.009,rim,ALLOY)
	var buckle:=Vector3(.0,.116,.303)
	c._travel.box(buckle,Vector3(.061,.037,.017),rim,ALLOY)
	c._travel.box(buckle+Vector3.BACK*.016,Vector3(.047,.022,.009),leather,SOFT)
	taper(Vector3(-.162,.177,-.285),Vector3(.162,.177,-.285),.019,.019,rim,ALLOY)
	for s:float in [-1.,1.]:
		var rad:=.094 if raven or id==JUNE else (.111 if s<0 else .077)
		var p:=Vector3(s*.121,.213+.024*s*(1 if id==RIFF else 0),-.242)
		var b:=Basis(Vector3.UP,-.31*s)*Basis(Vector3.RIGHT,.37)
		taper(p+b.z*.057,p-b.z*.028,rad+.016,rad+.005,leather,SOFT)
		taper(p,p-b.z*.039,rad+.007,rad,rim,ALLOY)
		ball(p-b.z*.044,Vector3(rad*.875,rad*.875,.028),"3e829e" if raven else "36434b",GLASS,b)
		ball(p+b*Vector3(.034,.037,-.069),Vector3(.013,.046,.005),CREAM,GLASS,b*Basis(Vector3.BACK,.47))
		if id==RIFF and s<0:
			taper(p-b.z*.035,p-b.z*.094,rad*.76,rad*.68,HONEY,ALLOY)
			ball(p-b.z*.095,Vector3(.061,.061,.026),"4d90a0",GLASS,b)

func _pilots()->void:
	# A thin brass rim leaves each eye open. The bridge and straps follow
	# the actual shape of Maple's cheeks and brow.
	taper(Vector3(-.074,-.011,-.348),Vector3(.074,-.011,-.348),.016,.016,"b26c31",ALLOY)
	for s:float in [-1.,1.]:
		var frame:=Basis(Vector3.UP,-s*.484)
		var p:=eyes_at*Vector3(s,1.,1.)-frame.z*.051
		var plane:=frame*Basis(Vector3.RIGHT,PI*.5)
		c._rim(p+frame.z*.017,Vector3(.108,0.,.105),.022,"6a3724",SOFT,plane)
		c._rim(p,Vector3(.107,0.,.104),.013,"e4a951",ALLOY,plane)
		c._rim(p-frame.z*.006,Vector3(.092,0.,.09),.006,"975228",ALLOY,plane)
		var tip:=p+frame.x*(.106*s)
		taper(tip,Vector3(.309*s,.018,-.086),.028,.026,"773b22",SOFT)
		dot(tip,.018,HONEY,ALLOY)
		taper(Vector3(.271*s,-.039,-.204),Vector3(.204*s,-.26,-.066),.022,.016,"9d522b",SOFT)
		dot(Vector3(.261*s,-.109,-.168),.014,HONEY,ALLOY)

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

func _lid(x:float, v:float, s:float)->Vector3:
	var card:Array=EXPRESSIONS[id]
	var top:float=card[0]+(.19*s if id==RIFF else .0)
	var low:float=card[1]
	var bend:float=s*x*card[2]
	var arch:=pow(maxf(.0001,1.-x*x),.61)
	var y:=lerpf(top,-low,v)*arch+bend
	var z:float=.041-.029*x*x-.019*y*y
	return Vector3(x*.083,y*.077,-z)

func _sight(eye:Node3D,s:float)->void:
	var original:bool=c._cut
	c._cut=false
	c._grid(14 if c._distant else 24,8,func(u,v):
		return _lid(u*2.-1.,v,s),EXPRESSIONS[id][4],9,false)
	c._cut=original
	for upper in [true,false]:
		var size:=.009 if upper else .005
		var edge:=.0 if upper else 1.
		var prev:=_lid(-1.,edge,s)
		for j in 12:
			var p:=_lid(float(j+1)/6.-1.,edge,s)
			taper(prev,p,size,size,INK,SOFT)
			prev=p
	if id in [JUNE,FERN]:
		for j in 2:
			var lash:=_lid(.82*s,.0,s)
			taper(lash,lash+Vector3((.018+.015*j)*s,.032-.011*j,.0),.007,.001,INK,SOFT)
	c._commit(eye)
	eye.get_child(0).set_instance_shader_parameter("eye_side",s)

func features()->void:
	c._mats[9].set_shader_parameter("iris",Vector2(EXPRESSIONS[id][3],1.43 if id==SCOUT else 1.))
	for s:float in [-1.,1.]:
		var p:=eyes_at*Vector3(s,1.,1.)
		var eye:Node3D=c._part(c._head,"Eye",p)
		eye.rotation.y=-s*.425
		c._eyes.append(eye)
		c._begin()
		_sight(eye,s)
		var brow:Node3D=c._part(c._head,"Brow",p+Vector3(0.,.077 if id!=MAPLE else .071,-.013))
		brow_nodes.append(brow)
		brow_base.append(brow.position)
		c._begin()
		var tint:=cream if id in [VEGA,GUS,MICA] else deep
		tuft(Vector3(-s*.067,-.014,-.036),Vector3(s*.073,.003,.013),.022,tint,.63)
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

func _ear(s:float)->void:
	if id in [VEGA,RIO,MICA]:return
	var ear:Node3D=c._part(c._head,"Ear",Vector3(.245*s,.205,0.))
	c._ears.append(ear)
	c._begin()
	match id:
		MAPLE,PIP,RIFF:
			if id==PIP:ear.position=Vector3(.293*s,.062,.009)
			if id==RIFF:ear.position=Vector3(.226*s,.195,.039)
			if id==MAPLE:
				ear.position.y=.244
				for k in 12:
					var a:=TAU*k/12.
					var radial:=Vector3(cos(a),sin(a),0.)
					tuft(radial*.059,radial*.124+Vector3(.009*s,.019,.03),.029,fur)
			var outer:=cream if id==RIFF else fur
			ball(Vector3.ZERO,Vector3(.113,.119,.089)*( .75 if id==PIP else 1.),outer)
			ball(Vector3(0.,.014,-.052),Vector3(.08,.084,.047)*(.73 if id==PIP else 1.),deep)
			ball(Vector3(0.,.012,-.071),Vector3(.062,.065,.041)*(.75 if id==PIP else 1.),"b65b3a" if id!=RIFF else fur)
		JUNE:
			ear.position=Vector3(.106*s,.208,.055)
			for layer in 4:
				var width:float=[.108,.104,.091,.073][layer]
				var depth:float=[.047,.053,.052,.046][layer]
				var span:float=[.563,.533,.48,.436][layer]
				var bias:float=[0.,-.008,-.026,-.042][layer]
				c._grid(14,14,func(u,v):
					var shape:=pow(maxf(.001,sin(PI*pow(v,1.16))),.747)
					return Vector3(.051*s*v+sin(TAU*u)*width*shape,span*v-.032,bias+cos(TAU*u)*depth*shape-.051*v*v),[deep,fur,"d57a55","f09776"][layer],WOOD)
		GUS:
			ear.position=Vector3(.339*s,.116,-.054)
			var knot:=Vector3(.162*s,.082,-.023)
			taper(Vector3.ZERO,knot,.098,.071,"edcc82")
			dot(knot,.071,"edcc82")
			dot(Vector3(.214*s,.191,-.069),.044,CREAM)
			taper(knot,Vector3(.214*s,.191,-.069),.073,.044,CREAM)
			taper(Vector3(.214*s,.181,-.069),Vector3(.199*s,.283,-.097),.052,.007,CREAM)
		DASH,KIP:
			ear.position=Vector3(.134*s,.201,.021)
			var prong:=id==DASH
			var col:="45302a" if prong else "746158"
			var h:=.327 if prong else .218
			taper(Vector3.ZERO,Vector3(.032*s,h*.71,.049),.058,.036,col)
			dot(Vector3(.032*s,h*.71,.049),.037,col)
			taper(Vector3(s*.028,h*.67,.046),Vector3(.013*s,h,.169),.039,.006,INK)
			if prong:taper(Vector3(s*.025,h*.43,.029),Vector3(.132*s,h*.787,-.067),.037,.006,col)
		FERN,SCOUT:
			ear.position=Vector3(.192*s,.136,.024)
			var tip:=Vector3(.072*s,.269,.019)
			tuft(Vector3(0.,-.127,.0),tip,.136,deep)
			tuft(Vector3(0.,-.116,-.012),tip*.788,.132,fur)
			tuft(Vector3(.012*s,-.053,-.061),tip*.72-Vector3.BACK*.063,.08,"ffae90",.55)
			if id==SCOUT:
				tuft(tip*.674,tip+Vector3(.062*s,.092,.027),.036,INK)
				tuft(tip*.619,tip+Vector3(.017*s,.114,.064),.028,INK)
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
	c._mats[9].set_shader_parameter("gaze",Vector2(focus,-brake*.061+.078*air+.034*cos(cycle*2.38)))
	for i in 2:
		var s:= -1. if i==0 else 1.
		var eyebrow:=brow_nodes[i]
		var squint:=.137*brake+.23*absf(hit)+.082*load
		var alert:=.11*air+.063*sin(cycle*3.71)
		var wink:=.0
		if i and id in [PIP,RIFF,SCOUT,DASH] and t<2.:
			wink=.91*(1.-smoothstep(.027,.169,absf(t-.64-.08*(id%4))))
		c._eyes[i].scale.y=.071+blink*(.929-squint+alert)*(1.-wink)
		var rest:float=[-.08,-.27,-.28,-.31,.10,-.08,-.265,-.22,-.27,-.35,.047,-.302][id]
		var attitude:=.171*pace+.119*steer*s+.071*sin(cycle*2.83)+squint*.47
		eyebrow.rotation.z=s*(rest+attitude)
		var surprise:=.017 if id in [JUNE,RIO,RIFF,KIP,FERN,PIP] else .0
		eyebrow.position=brow_base[i]+Vector3.UP*(surprise+.021*air-.014*brake+.009*cos(cycle*4.1)+(.019*s if id in [DASH,RIFF] else .0))
