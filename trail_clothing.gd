extends RefCounted
## Padded canoe vest, camp suspenders and Mica's field shirt.
## Sew the seams and the hardware to the garment profile. A change in
## chest size should not leave a button or a collar hanging in mid-air.
const Cast:=preload("trail_racers.gd")
const ENAMEL:=0
const HIDE:=1
const METAL:=2
const CLOTH:=3
const X:=Vector3.RIGHT
const Y:=Vector3.UP
const Z:=Vector3.BACK
const DARK:="28212a"
const BRASS:="ce9449"
const LIGHT:="ffdb8a"
const SIDES:=[-1.,1.]
# X and Z radii, Y height. The ends roll back into the torso.
const VEST:=[
	Vector3(.312,.121,.242),Vector3(.362,.107,.283),Vector3(.381,.131,.306),
	Vector3(.388,.194,.313),Vector3(.383,.268,.311),Vector3(.391,.341,.315),
	Vector3(.373,.428,.302),Vector3(.34,.497,.284),Vector3(.312,.546,.271),
	Vector3(.267,.586,.25),Vector3(.243,.604,.231),Vector3(.214,.584,.205)]
const SHIRT:=[
	Vector3(.284,.145,.248),Vector3(.321,.144,.26),Vector3(.331,.17,.269),
	Vector3(.343,.194,.277),Vector3(.333,.235,.272),Vector3(.326,.278,.267),
	Vector3(.338,.367,.286),Vector3(.321,.431,.27),Vector3(.293,.49,.248),
	Vector3(.256,.522,.235),Vector3(.213,.538,.211),Vector3(.18,.522,.187)]
var c:Node3D
var rig
var vest:bool
var fine:bool

func _init(outfit)->void:
	c=outfit.c
	rig=outfit
	vest=rig.id==Cast.PIP
	fine=c._hero and not Engine.get_main_loop().get_meta("webgpu",false)

func _area(u:float,t:float,stand:=.0)->Vector3:
	var points:=VEST if vest else SHIRT
	var row:=clampf(t,.0,1.)*float(points.size()-1)
	var i:=mini(floori(row),points.size()-2)
	var a:Vector3=points[i]
	var b:Vector3=points[i+1]
	var r:=a.cubic_interpolate(b,points[maxi(i-1,0)],points[mini(i+2,points.size()-1)],row-i)
	# Slightly bowed front panels part along the button strip.
	var top:=smoothstep(.67,.94,t)
	var v:=sin(u)
	var k:=cos(u)
	var crease:=exp(-absf(v)*29.)*maxf(.0,k)
	var relief:=.004*sin(u*7.+r.y*11.)+.0017*sin(u*14.+t*23.)
	var edge:=.0038*sin(5.*u+t*1.27)+.008*sin(2.*u)
	if vest:
		relief+=.008*pow(absf(sin(3.*u)),2.)-.012*crease
		relief-=.008*exp(-pow((t-.445)*31.,2.))
		edge-=top*.071*pow(maxf(.0,k),5.)
	else:
		relief+=.005*sin(17.*u-12.*t)*(.81-top)+.0045*cos(37.*t+u*4.)
		edge-=top*.046*pow(maxf(.0,k),6.)
	var pad:=stand+relief
	return Vector3(v*(r.x+pad),r.y+edge,-.005-top*.014-k*(r.z+pad))

func _loop(t:float,r:float,hue:String)->void:
	var steps:=58 if fine else 22
	c._grid(steps,7 if fine else 5,func(u,v):
		var a:float=-u*TAU
		return _area(a,t,.0)+Vector3(sin(a)*cos(TAU*v),sin(TAU*v),-cos(a)*cos(TAU*v))*r,hue,CLOTH)

func _path(a:Callable,steps:int,width:float,tint:String,join:=true,m:=CLOTH)->void:
	var prev:Vector3=a.call(.0)
	for i in steps:
		var at:Vector3=a.call((i+1.)/steps)
		rig.rod(prev,at if join else prev.lerp(at,.617),width,tint,m)
		prev=at

func _panel(a:float,b:float,lower:float,upper:float,depth:float,tone:String)->void:
	c._grid(15 if fine else 7,12 if fine else 6,func(u,v):
		var h:float=lerpf(lower,upper,v)
		var w:float=lerpf(b,a,u)
		var bias:float=sin(PI*u)*sin(PI*v)
		return _area(w,h,depth+.005*bias),tone,CLOTH,false)

func _buckle(p:Vector3,frame:Basis,web:String)->void:
	var w:=.051 if vest else .049
	var metal:="302933" if vest else BRASS
	var rim:="46404a" if vest else "fac77b"
	for s:float in SIDES:
		rig.box(p+frame.x*(w*s),Vector3(.008,.044,.012),metal,METAL,frame)
		rig.box(p+frame.y*(.039*s),Vector3(w,.009,.012),rim,METAL,frame)
	rig.box(p+.006*frame.z,Vector3(w,.01,.009),metal,METAL,frame)
	if not fine:return
	rig.box(p-frame.z*.003-frame.y*.006,Vector3(.039,.015,.012),web,CLOTH,frame)
	if not vest:
		rig.rod(p-.017*frame.z,p-.027*frame.z-.035*frame.y,.0057,"fed791",METAL)
	else:
		for d in range(-1,2):
			rig.rod(p-frame.z*.018+frame.x*.014*d-frame.y*.007,p-frame.z*.018+frame.x*.014*d+frame.y*.007,.0037,"16151b",HIDE)

func _fit_band(s:float,t:float)->Vector3:
	var theta:=lerpf(-2.031,1.963,t)
	if not vest:
		# Intersect a shoulder ray with the same tapered shape as the
		# fur substrate. Let the web curve outward over the deltoid.
		var x:=.152+.083*exp(-theta*theta*.834)
		var p:=Vector3(x*s,.0,.0)
		var ray:=Vector3(.0,cos(theta),-sin(theta))
		var lo:=.0
		var hi:=1.107
		var r:Vector3=rig._r
		var v:=x/r.x
		for j in 11:
			var mid:=(lo+hi)*.5
			var q:=ray*mid
			if q.y*q.y+(q.z*q.z+v*v)/(1.-.264*q.y)**2>1.:hi=mid
			else:lo=mid
		var h:=.019+.009*exp(-theta*theta*2.)
		return rig._seat_center+p+ray*r*((lo+hi)*.5)+h*ray
	# From upper back to waist over the padded shoulders.
	var k:=clampf(t*6.,.0,5.99999)
	var i:=floori(k)
	var pts:=[Vector3(.161,.196,.295),Vector3(.165,.394,.278),Vector3(.189,.553,.198),
		Vector3(.214,.606,-.024),Vector3(.196,.547,-.235),Vector3(.163,.397,-.292),Vector3(.154,.215,-.303)]
	var a:Vector3=pts[i]
	return a.cubic_interpolate(pts[i+1],pts[maxi(0,i-1)],pts[mini(6,i+2)],k-i)*Vector3(s,1.,1.)

func _webbing()->void:
	var web:="322c30" if vest else "e85922"
	var thread:="a17759" if vest else "ffb253"
	var w:=.049 if vest else .041
	var width:=.011 if vest else .014
	for s:float in SIDES:
		var axis:=func(t:float)->Vector3:
			var p:=_fit_band(s,t)
			var n:=Vector3(.0,p.y-(.326 if vest else .297),p.z).normalized()
			return n
		c._grid(12 if fine else 8,32 if fine else 17,func(u,t):
			var n:Vector3=axis.call(t)
			var a:float=sin(u*TAU)
			var b:float=cos(u*TAU)
			return _fit_band(s,t)+X*signf(a)*pow(absf(a),.318)*w+n*signf(b)*pow(absf(b),.364)*width,web,CLOTH)
		var t:=.746 if vest else .789
		var main:=_fit_band(s,t)
		var z:Vector3=-axis.call(t)
		var frame:=Basis(X,z.cross(X),z)
		_buckle(main-z*(width+.004),frame,web)
		if fine:
			for side:float in SIDES:
				_path(func(k):return _fit_band(s,k)+X*side*w*.76+axis.call(k)*width,39,.00183,thread,false)
	if vest:
		_loop(.331,.024,"2b2528")
		rig.box(_area(.0,.336,.023),Vector3(.064,.029,.014),"23212b",HIDE)
		rig.box(_area(.0,.336,.037),Vector3(.04,.019,.008),"433735",METAL)
		return
	var end:=_fit_band(1.,1.)
	c._rim(Vector3(0.,end.y,.013),Vector3(.328,0.,.274),.024,web,CLOTH)
	if fine:
		for s:float in SIDES:
			for j in 4:
				var p:=_fit_band(s,.85+.039*j)
				var n:=(p-Vector3(.154*s,.295,.013)).normalized()
				c._tube(p,p+n*.016,.006,"7c341f",HIDE)


func _lapel(s:float)->void:
	var shape:=func(u:float,t:float)->Vector3:
		var low:=.664+.127*absf(u-.242)+.118*pow(maxf(.0,(u-.622)*2.),2.)
		var angle:=s*lerpf(.138,1.25,u)
		var h:=lerpf(low,.938,t)
		return _area(angle,h,.007+.014*(1.-t)+.004*sin(u*PI))
	c._grid(14 if fine else 7,11 if fine else 6,func(u,t):
		return shape.call(1.-u if s>0. else u,t),"dec69b",CLOTH,false)
	var hem:=func(t):return shape.call(t,.0)
	_path(hem,15 if fine else 6,.0053,"f0d9aa")
	for edge in [.0,1.]:_path(func(t):return shape.call(edge,t),8,.006,"e9d2aa")
	if fine:
		_path(func(t):return shape.call(t,.104)+Vector3(sin(s*t),.38,-cos(s*t))*.003,18,.0016,"b6996a",false)

func _patch(p:Vector3,frame:Basis,r:float,s:float)->void:
	var tone:="28624f" if s<.0 else "cb502b"
	c._tube(p,p-frame.z*.009,r,"b9894b",CLOTH)
	c._tube(p-frame.z*.008,p-frame.z*.013,r*.878,tone,CLOTH)
	if not fine:return
	p-=frame.z*.013
	for i in 20:
		var a:=TAU*i/20.
		var b:=TAU*(i+.65)/20.
		rig.rod(p+frame*Vector3(sin(a),cos(a),.002/r)*r*.878,p+frame*Vector3(sin(b),cos(b),.002/r)*r*.879,.0024,LIGHT,CLOTH)
	if s>.0:
		# Sunrise above two ridges.
		c._ball(p+frame*Vector3(.009,.012,.001),Vector3(.009,.009,.003),"ffc35d",CLOTH,frame)
		var mts:=[Vector2(-.027,-.008),Vector2(-.009,.011),Vector2(.002,-.003),Vector2(.011,.002),Vector2(.024,-.008)]
		for i in 4:
			var a:Vector2=mts[i]
			var b:Vector2=mts[i+1]
			rig.rod(p+frame*Vector3(a.x,a.y,.0),p+frame*Vector3(b.x,b.y,.0),.003,"ffe8ac",CLOTH)
		return
	# Single embroidered fir on the far pocket.
	rig.rod(p-frame.y*.019,p+frame.y*.021,.0029,LIGHT,CLOTH)
	for i in 3:
		for k:float in SIDES:
			var a:=p+frame.y*(.017-.01*i)
			rig.rod(a,a+frame.x*k*(.009+.005*i)-frame.y*.012,.0033,"ffedbf",CLOTH)

func _field_shirt()->void:
	c._ball(Vector3(.0,.036,-.042),Vector3(.32,.196,.251),"be8347",HIDE)
	_loop(.184,.009,"b89162")
	_loop(.93,.012,"c7a174")
	_panel(-.079,.079,.123,.857,.006,"dfc592")
	for j in 4:
		var p:=_area(.0,.254+.147*j,.012)
		c._tube(p,p-Z*.012,.014,"a36935",METAL)
		c._ball(p-Z*.012,Vector3(.0135,.0135,.0053),LIGHT,METAL)
	for s:float in SIDES:
		_lapel(s)
		var a:=s*.489
		var from:=a-.247
		var to:=a+.247
		_panel(from,to,.32,.606,.012,"cbb284")
		_panel(from-.013,to+.013,.523,.572,.018,"e7c793")
		var flap:=_area(a,.525,.024)
		var frame:=Basis(Y,-a)*Basis(X,-.127)
		c._ball(flap,Vector3(.011,.011,.005),BRASS,METAL,frame)
		_patch(_area(a,.627,.016),frame,.036,s)
		if not fine:continue
		for theta:float in [from,to]:
			_path(func(k):return _area(theta,.328+.196*k,.013),8,.0019,"ffe4b4",false)
		_path(func(k):return _area(lerpf(from,to,k),.532,.021),9,.0018,"f7deb4",false)
		_path(func(k):return _area(.061*s,.164+.63*k,.009),22,.00187,"b79973",false)

func build()->void:
	if rig.id==Cast.RIFF:
		_webbing()
		return
	var dye:="dd5127" if vest else "d3b784"
	c._grid(64 if fine else 24,39 if fine else 16,func(u,t):return _area(-TAU*u,t),dye,CLOTH)
	if vest:
		_loop(.153,.011,"af3c21")
		_loop(.883,.016,"f27938")
		_panel(-.074,.074,.197,.819,.017,"af351d")
		for j in 4:
			var p:=_area(.0,.346+.141*j,.02)
			c._ball(p-Z*.008,Vector3(.012,.012,.008),DARK,METAL)
		if fine:
			for s:float in SIDES:
				_path(func(t):return _area(.076*s,.198+.621*t,.018),29,.0022,"fc9857",false)
		_webbing()
	else:
		_field_shirt()
