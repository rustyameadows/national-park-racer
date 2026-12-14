extends RefCounted
## Rally trim, camping gear, jackets and tails. All decorations sit above the
## sprung frame. The footprint, wheel probes and steering axle stay identical.
const Cast := preload("trail_racers.gd")
const ENAMEL:=0
const LEATHER:=1
const METAL:=2
const CLOTH:=3
const FUR:=5
const GLASS:=6
const BRASS:="ecad51"
const SILVER:="d4e3de"
const OAK:="9f562f"
const BELT:="66321f"
const IVORY:="fff0c7"
const INK:="27212b"
const TRIMS:=["ffc257","fff0ce","faebbb","ecb66d","c5e3fb","142a45","f8d7aa","d39b4f","f7df9d","f0e9d0","dfc9af","e8521c"]
var c:Node3D
var id:int
var body:String
var trim:String
var jacket:String
var fur:String
var tail:Node3D

func _init(car:Node3D,number:int)->void:
	c=car
	id=number
	body=c._red
	trim=TRIMS[id]
	jacket=c._coat
	fur=c._fur

func rod(a:Vector3,b:Vector3,r:float,col:String=BRASS,m:=METAL)->void:
	c._tube(a,b,r,col,m)

func bead(p:Vector3,r:float,col:String=BRASS,m:=METAL)->void:
	c._ball(p,Vector3.ONE*r,col,m)

func ring(p:Vector3,r:float,w:float,col:String,m:=METAL,b:=Basis.IDENTITY)->void:
	c._rim(p,Vector3(r,0.,r),w,col,m,b)

func box(p:Vector3,span:Vector3,col:String,m:=ENAMEL,b:=Basis.IDENTITY,rounding:=.32)->void:
	# A hand-rounded block, with soft corners that catch the studio key light.
	var n:=12 if c._distant else 20
	c._grid(n,n/2,func(u,v):
		var arc:float=(v-.5)*(PI-.0002)
		var a:float=TAU*u
		var x:=sin(a)
		var z:=cos(a)
		var r:=pow(cos(arc),rounding)
		var local:=Vector3(r*signf(x)*pow(absf(x),rounding),signf(arc)*pow(absf(sin(arc)),rounding),r*signf(z)*pow(absf(z),rounding))
		return p+b*(span*local),col,m)

func _strap(p:Vector3,hx:float,hy:float,hz:float,metal:=BRASS)->void:
	box(p,Vector3(hx,hy+.009,hz+.007),BELT,LEATHER)
	var latch:=p+Vector3(0.,.004,hz+.012)
	box(latch,Vector3(hx*1.26,.028,.009),metal,METAL)
	box(latch+Vector3.BACK*.008,Vector3(hx*.79,.015,.008),BELT,LEATHER)

func _case(p:Vector3,extent:Vector3,col:String,metal:=BRASS)->void:
	box(p,extent,col,LEATHER)
	box(p+Vector3.UP*.024,extent*Vector3(1.012,.107,1.022),"603621",LEATHER)
	for s:float in [-1.,1.]:
		_strap(p+Vector3.RIGHT*(s*extent.x*.612),.022,extent.y,extent.z,metal)
		box(p+Vector3(s*(extent.x-.032),extent.y-.018,extent.z-.017),Vector3(.039,.026,.028),metal,METAL)
		rod(p+Vector3(.068*s,0.,extent.z),p+Vector3(.068*s,0.,extent.z+.044),.012,metal)
	rod(p+Vector3(-.071,0.,extent.z+.044),p+Vector3(.071,.0,extent.z+.044),.013,BELT,LEATHER)

func _blanket(p:Vector3,color:String)->void:
	for s:float in [-1.,1.]:
		rod(p,p+Vector3.RIGHT*.328*s,.104,color,CLOTH)
		var q:=p+Vector3.RIGHT*.328*s
		var orient:=Basis(Vector3.BACK,PI*.5)
		ring(q,.079,.012,"976443",CLOTH,orient)
		ring(q,.045,.01,"ae7a4e",CLOTH,orient)
		bead(q,.031,color,CLOTH)
		rod(p+Vector3.RIGHT*.161*s,p+Vector3.RIGHT*.221*s,.116,BELT,LEATHER)
		var pin:=p+Vector3(.191*s,.018,.116)
		box(pin,Vector3(.043,.034,.009),BRASS,METAL)
		box(pin+Vector3.BACK*.006,Vector3(.024,.019,.009),BELT,LEATHER)
		rod(pin,pin+Vector3.DOWN*.132,.016,BELT,LEATHER)
		bead(pin+Vector3(0.,-.094,.015),.009,BRASS)

func _basket()->void:
	for s:float in [-1.,1.]:
		rod(Vector3(.277*s,.55,.473),Vector3(.277*s,.747,.527),.017)
		rod(Vector3(.278*s,.629,.838),Vector3(.278*s,.727,.898),.019)
		rod(Vector3(.279*s,.738,.532),Vector3(.279*s,.738,.909),.022,BELT)
	for j in 4:
		var z:=.54+.122*j
		box(Vector3(0.,.737,z),Vector3(.382,.019,.052),OAK,LEATHER)

func build_fenders()->void:
	if id not in [Cast.JUNE,Cast.GUS,Cast.FERN,Cast.KIP,Cast.MICA]:return
	for k in 4:
		var front:=k>=2
		if front and id in [Cast.JUNE,Cast.FERN]:continue
		var paint:=body if id==Cast.FERN else trim
		var s:=1. if k%2 else -1.
		var radius:=.384 if front else .421
		var half:=.176 if front else .204
		var n:=14 if c._distant else 22
		# Bolted to the upright. Both the leading and trailing edges move
		# with steering and suspension, even with one tire up on the berm.
		c._begin()
		for layer in 2:
			c._grid(6,n,func(u,v):
				var side:float=1.-u*2.
				var theta:float=(v-.5)*2.52
				var r:=radius+.033*(1.-side*side)
				if layer:
					side=s*.755+.08*(.5-u)
					r=radius+.033*(1.-side*side)+.005
				return Vector3(side*half,r*cos(theta),r*sin(theta)),paint if not layer else BRASS,ENAMEL,false)
		c._grid(6,n,func(u,v):
			var theta:float=(v-.5)*2.52
			return Vector3((2.*u-1.)*half,(radius-.039)*cos(theta),(radius-.039)*sin(theta)),"6b4334",LEATHER,false)
		for strip:float in [-1.,1.]:
			c._grid(4,n,func(u,v):
				var theta:float=(v-.5)*2.52
				var r:float=radius-.042*(.5+(.5-u)*strip)
				return Vector3(strip*(half+.004*sin(PI*u)),r*cos(theta),r*sin(theta)),paint,ENAMEL,false)
			c._grid(6,n,func(u,v):
				var theta:float=(v-.5)*2.52
				var w:float=TAU*u
				var r:float=radius-.037+.014*sin(w)
				return Vector3(strip*half+.014*cos(w),r*cos(theta),r*sin(theta)),OAK if id!=Cast.FERN else trim,METAL)
			var anchor:=Vector3(.0,(radius-.017)*cos(1.26),(radius-.017)*sin(1.26)*strip)
			rod(anchor-Vector3.RIGHT*half,anchor+Vector3.RIGHT*half,.024,paint,ENAMEL)
			var pivot:=Vector3(-s*(half+.026),.0,.0)
			var bolt:=Vector3(-s*(half+.013),.263,.23*strip)
			rod(pivot,bolt,.021,"705f56",METAL)
			bead(bolt,.029,SILVER)
			rod(bolt,bolt+Vector3(s*.06,.035,.032*strip),.024,"705f56",METAL)
		c._commit(c._wheels[k])

func _hood_stripe(x:float,width:float,col:String)->void:
	c._grid(4,22,func(u,v):
		var a:float=.137+1.39*v
		var w:=.48-.055*smoothstep(.248,.47,.425+.823*sin(a))
		# Positive U keeps the strip's normal on the outside of the hood.
		var angle:float=TAU*(x+(u-.5)*width)
		return Vector3((w+.007)*sin(angle)*sin(a),.416+(.257*cos(a)),.0-.425-.828*cos(angle)*sin(a)),col,ENAMEL,false)

func _truck()->void:
	# Both hood layers stop at the bulkhead behind the instrument bezels.
	box(Vector3(0.,.473,-.900),Vector3(.428,.226,.319),body)
	box(Vector3(0.,.678,-.888),Vector3(.423,.045,.307),trim)
	rod(Vector3(0.,.723,-.64),Vector3(0.,.723,-1.147),.012,SILVER)
	rod(Vector3(0.,.717,-1.105),Vector3(0.,.733,-1.105),.038,BRASS)
	rod(Vector3(0.,.73,-1.105),Vector3(0.,.739,-1.105),.026,body,ENAMEL)
	box(Vector3(0.,.482,-1.207),Vector3(.235,.157,.064),trim)
	box(Vector3(0.,.488,-1.239),Vector3(.213,.129,.053),INK,METAL)
	for j in range(-4,5):
		rod(Vector3(.041*j,.368,-1.293),Vector3(.041*j,.595,-1.293),.009,SILVER)
	box(Vector3(0.,.287,-1.237),Vector3(.496,.046,.059),SILVER,METAL)
	for s:float in [-1.,1.]:
		# The headlight bowls and folded lips are shared with the roadsters.
		box(Vector3(.299*s,.518,.641),Vector3(.154,.163,.258),body)
		box(Vector3(.411*s,.689,.704),Vector3(.052,.069,.231),OAK,LEATHER)
		for j in 3:
			var p:=Vector3(.462*s,.704,.544+j*.148)
			bead(p,.014,BRASS)

func _buggy()->void:
	for s:float in [-1.,1.]:
		var col:="c48049" if id==Cast.SCOUT else "8e9eac"
		var side:=Vector3(.43*s,.628,.051)
		var up:=Vector3(.423*s,.906,.399)
		var rear:=Vector3(.406*s,.61,.919)
		rod(side,up,.028,col)
		rod(up,rear,.028,col)
		rod(side,rear,.021,col)
		bead(up,.034,BRASS)
		var low:=Vector3(.455*s,.357,.087)
		rod(low,up,.021,col)
		rod(low,Vector3(.411*s,.276,.422),.029,col)
		var fog:=Vector3(.147*s,.593,-1.064)
		rod(fog,fog+Vector3.FORWARD*.05,.084,col)
		c._ball(fog+Vector3.FORWARD*.05,Vector3(.072,.072,.028),"ffb848",GLASS)
		for j in [-1.,1.]:
			rod(fog+Vector3(.035*j,-.064,-.074),fog+Vector3(.035*j,.064,-.074),.007,col)
	rod(Vector3(-.42,.903,.398),Vector3(.42,.903,.398),.024,SILVER)

func _streamliner()->void:
	for s:float in [-1.,1.]:
		c._ball(Vector3(.338*s,.694,.73),Vector3(.061,.212,.355),body,ENAMEL,Basis(Vector3.RIGHT,-.16))
		rod(Vector3(.342*s,.864,.598),Vector3(.342*s,.921,.937),.018,SILVER)
		rod(Vector3(.342*s,.924,.937),Vector3(.342*s,.821,1.036),.017,SILVER)
		rod(Vector3(.422*s,.377,-.668),Vector3(.44*s,.442,.717),.029,SILVER)
		c._ball(Vector3(.422*s,.377,-.568),Vector3(.08,.078,.346),SILVER,METAL)
	_hood_stripe(0.,.045,trim)

func _spoiler()->void:
	for s:float in [-1.,1.]:
		rod(Vector3(.243*s,.652,.779),Vector3(.273*s,.894,1.012),.026,"505768")
		rod(Vector3(.249*s,.568,.964),Vector3(.273*s,.878,.99),.018,BRASS)
		box(Vector3(.576*s,.874,.992),Vector3(.026,.074,.151),trim,ENAMEL,Basis(Vector3.RIGHT,-.25))
	box(Vector3(0.,.892,.992),Vector3(.563,.035,.117),body,ENAMEL,Basis(Vector3.RIGHT,-.25))
	rod(Vector3(-.558,.917,1.103),Vector3(.558,.917,1.103),.014,IVORY,ENAMEL)

func _boat()->void:
	for s:float in [-1.,1.]:
		var axis:=Basis(Vector3.RIGHT,-.029)
		c._ball(Vector3(.458*s,.409,-.108),Vector3(.079,.126,.937),OAK,LEATHER,axis)
		c._ball(Vector3(.469*s,.463,-.108),Vector3(.071,.089,.918),"e0b568",FUR,axis)
		rod(Vector3(.425*s,.579,-.835),Vector3(.503*s,.579,.667),.025,IVORY,FUR)
		rod(Vector3(.491*s,.588,-.357),Vector3(.508*s,.628,.691),.017,"aa6234",FUR)
		c._ball(Vector3(.499*s,.579,-.515),Vector3(.019,.099,.21),"e58f38",FUR)
	_hood_stripe(.0,.073,IVORY)

func _nose(x:float,y:float,h:=.0)->Vector3:
	var b:=.84+y*1.56
	var d:=sqrt(maxf(.001,1.-pow(x/(.425*cos(b)),2.)))
	return Vector3(-x,.412+(.259+h)*sin(b),-.425-(.827+h)*d*cos(b))

func _plate()->void:
	c._grid(60,6,func(u,v):
		var r:=.004*cos(TAU*v)
		return _nose((.157+r)*sin(TAU*u),(.154+r)*cos(TAU*u),.001-.002*sin(TAU*v)),BRASS,METAL)
	c._grid(60,13,func(u,v):
		return _nose(.157*sin(TAU*u)*v,.154*cos(TAU*u)*v),IVORY,ENAMEL)
	c._grid(44,6,func(u,v):
		var y:float=cos(TAU*u)*(.043+.026*v)
		return _nose(-.055+.21*y+sin(TAU*u)*(.025+.025*v),y,.0013),INK,ENAMEL)
	c._grid(6,2,func(u,v):return _nose(.013+.091*u+.007*v,.047+.033*v,.0013),INK,ENAMEL,false)
	c._grid(4,7,func(u,v):return _nose(.001+.024*u+.072*v,-.069+.132*v,.0013),INK,ENAMEL,false)

func vehicle()->void:
	match id:
		Cast.MAPLE:
			_plate()
		Cast.JUNE:
			_basket()
			_case(Vector3(0.,.854,.729),Vector3(.361,.09,.193),"955636")
			_case(Vector3(.048,1.011,.705),Vector3(.264,.065,.149),"d79042")
			_hood_stripe(.0,.116,trim)
		Cast.GUS:
			_truck()
			_basket()
			_case(Vector3(0.,.864,.738),Vector3(.369,.104,.172),"bb4826",SILVER)
		Cast.PIP:
			_boat()
		Cast.VEGA:
			_streamliner()
		Cast.DASH:
			_spoiler()
			_hood_stripe(-.048,.048,trim)
			_hood_stripe(.048,.048,trim)
		Cast.FERN:
			_hood_stripe(.0,.087,IVORY)
			_hood_stripe(.072,.014,trim)
		Cast.RIFF:
			_buggy()
			_hood_stripe(-.052,.036,trim)
		Cast.MICA:
			_basket()
			_blanket(Vector3(0.,.86,.74),"e8753a")
		Cast.KIP:
			_truck()
			_basket()
			for j in 4:
				ring(Vector3(-.041,.792+j*.036,.756),.155,.023,"d86f2f",CLOTH)
			for s:float in [-1.,1.]:
				box(Vector3(-.041+s*.151,.849,.756),Vector3(.041,.087,.026),BELT,LEATHER)
		Cast.SCOUT:
			_buggy()
			var p:=Vector3(0.,.806,.721)
			ring(p,.152,.071,INK,LEATHER)
			rod(p-Vector3.UP*.119,p+Vector3.UP*.055,.104,trim)
			bead(p+Vector3.UP*.055,.033,BRASS)
		Cast.RIO:
			_hood_stripe(-.068,.051,trim)
			_hood_stripe(.041,.016,trim)
			for s:float in [-1.,1.]:
				c._ball(Vector3(.341*s,.653,.721),Vector3(.044,.103,.331),trim,ENAMEL,Basis(Vector3.RIGHT,-.292))

func sleeve(side:float)->void:
	if id in [Cast.VEGA,Cast.RIO]:
		for j in 6:
			var root:=Vector3(side*.272,.223,-.293+.022*j)
			var point:=Vector3(side*(.463-.009*j),.198+.064*cos(j*.66),.077-.011*j)
			c._artist.tuft(root,point,.063,fur if j%2 else Cast.TINTS[id][5],.72)
	if id==Cast.RIFF:
		box(Vector3(.424*side,.25,-.182),Vector3(.012,.061,.077),"a97831",CLOTH)
		for j in 3:
			var p:=Vector3(.438*side,.21,-.224+.038*j)
			rod(p,p+Vector3(.0,.085,.032),.005,IVORY,CLOTH)

func coat()->void:
	for s:float in [-1.,1.]:
		var tint:=Color(jacket).lightened(.091).to_html(false)
		var panel:=Vector3(.112*s,.287,-.21)
		var orient:=Basis(Vector3.UP,-s*.38)
		box(panel,Vector3(.074,.062,.019),tint,CLOTH,orient)
		box(panel+Vector3(.0,.039,-.022),Vector3(.074,.026,.018),jacket,CLOTH,orient)
		bead(panel+Vector3(.0,.036,-.042),.013,BRASS)
		var p:=Vector3(.123*s,.369,-.139)
		c._artist.tuft(p,p+Vector3(.125*s,-.071,-.032),.076,tint,.47,CLOTH)
		rod(Vector3(.009*s,.151,-.247),Vector3(.009*s,.353,-.213),.008,BELT,CLOTH)
	for y:float in [.175,.241,.305]:
		bead(Vector3(.0,y,-.254+.149*(y-.175)),.017,BRASS)

	if id in [Cast.GUS,Cast.KIP,Cast.RIFF,Cast.JUNE]:
		var straps:="ddad58" if id==Cast.GUS else "8b4627"
		for s:float in [-1.,1.]:
			var p:=Vector3(.141*s,.426,.056)
			var q:=Vector3(.174*s,.187,.242)
			var before:=p
			for j in 7:
				var f:=float(j+1)/7.
				var here:=p.lerp(q,f)+Vector3(.006*s,.047,.047)*sin(PI*f)
				rod(before,here,.023,straps,CLOTH)
				before=here
			rod(q,q-Vector3.UP*.066,.026,straps,CLOTH)
			box(q+Vector3.BACK*.033,Vector3(.03,.03,.015),BRASS,METAL)
	match id:
		Cast.GUS:
			box(Vector3(0.,.203,.216),Vector3(.158,.087,.051),jacket,CLOTH)
			box(Vector3(0.,.243,.265),Vector3(.149,.018,.021),"d1a45f",CLOTH)
		Cast.MICA:
			c._ball(Vector3(0.,.239,.177),Vector3(.323,.198,.186),"74502f",FUR)
			c._ball(Vector3(0.,.247,.253),Vector3(.15,.143,.132),"998039",FUR)
			for j in 6:
				var p:=Vector3(.188*cos(TAU*j/6.),.247+.107*sin(TAU*j/6.),.279)
				c._ball(p,Vector3(.101,.072,.061),"b09048",FUR)
		Cast.RIFF:
			box(Vector3(.023,.184,.258),Vector3(.126,.097,.039),"7b3c20",LEATHER)
			box(Vector3(.023,.241,.277),Vector3(.136,.044,.032),"ac5f28",LEATHER)
			bead(Vector3(.023,.228,.314),.019,BRASS)
		Cast.FERN:
			var p:=Vector3(.195,.218,.252)
			rod(Vector3(.127,.364,.145),p,.013,INK,LEATHER)
			box(p,Vector3(.108,.076,.053),INK,LEATHER)
			box(p+Vector3.UP*.046,Vector3(.108,.031,.055),SILVER,METAL)
			box(p+Vector3.UP*.083,Vector3(.037,.014,.018),INK,LEATHER)
			rod(p,p+Vector3.BACK*.066,.067,SILVER)
			rod(p,p+Vector3.BACK*.085,.052,INK)
			rod(p,p+Vector3.BACK*.088,.031,"35739a",GLASS)
		Cast.JUNE:
			box(Vector3(0.,.207,.263),Vector3(.139,.112,.027),"efdb99",CLOTH)
			rod(Vector3(-.074,.133,.295),Vector3(-.008,.262,.295),.012,"68ac96",CLOTH)
			rod(Vector3(-.008,.262,.295),Vector3(.111,.244,.295),.011,"68ac96",CLOTH)
			bead(Vector3(.11,.242,.294),.021,"d23d24",CLOTH)
			box(Vector3(0.,.16,.273),Vector3(.151,.053,.041),"9e552b",LEATHER)
			bead(Vector3(.0,.179,.318),.017,BRASS)
		Cast.DASH,Cast.PIP,Cast.RIO:
			for j in 2:
				var y:=.19+j*.053
				for k in 8:
					var a:=float(k)*.27-1.08
					rod(c._jacket_back(a,y),c._jacket_back(a+.27,y),.011,IVORY if j else trim,CLOTH)

func _path(t:float)->Vector3:
	var end:=Vector3(.496,.231,.734)
	if id==Cast.FERN:end=Vector3(.493,.365,.713)
	if id==Cast.RIFF:end=Vector3(.439,.251,.851)
	if id==Cast.PIP:end=Vector3(.224,.022,.867)
	var u:=1.-t
	var path:=Vector3(.239,.095,.169)*(3.*u*u*t)+Vector3(.582,.229,.404)*(3.*u*t*t)+end*t*t*t
	if id==Cast.PIP:path.y+=.094*sin(TAU*t)*t
	if id==Cast.FERN:path.y+=.054*sin(TAU*t)*t
	return path

func _tail_point(t:float,a:float)->Vector3:
	var d:=(_path(t+.001)-_path(t-.001)).normalized()
	var x:=Vector3.UP.cross(d).normalized()
	var y:=d.cross(x)
	var radius:=.179*pow(maxf(.001,sin(PI*pow(t,1.48))),.641)
	if id==Cast.RIFF:radius=.109*pow(maxf(.001,sin(PI*t)),.361)
	if id==Cast.PIP:radius=.116*pow(1.-t*.959,.631)
	return _path(t)+(y*cos(a)-x*sin(a))*radius

func build_tail()->void:
	if not id in [Cast.JUNE,Cast.PIP,Cast.VEGA,Cast.FERN,Cast.RIFF,Cast.KIP,Cast.SCOUT,Cast.RIO]: return
	tail=c._part(c._driver,"Tail",Vector3(.076,.188,.133))
	c._begin()
	match id:
		Cast.PIP,Cast.FERN,Cast.RIFF:
			var n:=8 if id==Cast.RIFF else 5
			for j in n:
				var col:=fur
				if id==Cast.RIFF and j%2:col="25212b"
				if id==Cast.FERN and j==4:col=IVORY
				c._grid(11 if c._distant else 18,4,func(u,v):return _tail_point((v+j)/n,u*TAU),col,FUR)
		Cast.VEGA,Cast.RIO:
			for k in range(-2,3):
				var end:=Vector3(.208+.122*k,.281-.031*abs(k),.873-.051*abs(k))
				if id==Cast.VEGA:end*=.64
				c._artist.tuft(Vector3.ZERO,end,.091,Cast.TINTS[id][5] if k%2 else fur,.62)
				if id==Cast.RIO:c._artist.tuft(end*.827,end*1.07,.054,IVORY,.56)
		Cast.JUNE,Cast.KIP,Cast.SCOUT:
			var p:=Vector3(.126,.065,.126)
			bead(p,.098,IVORY if id!=Cast.SCOUT else fur,FUR)
			if id==Cast.SCOUT:bead(p+Vector3(.047,.039,.042),.067,INK,FUR)
	c._commit(tail)

func react(t:float,steer:float,pace:float,brake:float,load:float,air:float,hit:float)->void:
	if tail:
		var wag:=sin(t*(5.2 if id==Cast.PIP else 3.52)+id*2.)
		tail.rotation.x=-.193+.083*pace-.074*load-.085*air+.04*wag
		tail.rotation.y=.091*wag-.144*steer+.082*hit
		tail.rotation.z=-.047*pace+.088*brake+.04*wag
