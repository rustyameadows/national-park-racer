extends RefCounted
## Wheel plane for every cockpit. The rim centre line is common to the
## articulated fingers. Only the grip profile, metalwork and inlays vary.
const ENAMEL:=0
const LEATHER:=1
const METAL:=2
const CANVAS:=3
const INK:=["302925","a94c27","2f2323","202329","b4572d","732e24","262326","282627","b45c35","cd4634","262629","233037"]
const BAND:=["ebb255","593738","b5875a","d7e0db","f5c96e","ffda93","d6a555","ba7040","e4bf74","fff0bf","e5b458","f4bd60"]
const CENTRE:=["3f6352","ebbc66","943e27","1c6565","253852","ba3124","403124","ab4522","74854b","c6372a","35554d","d4512f"]
const COUNT:=[3,4,3,3,4,3,3,4,3,3,4,3]
const PROFILE:=[.03,.0248,.031,.028,.028,.021,.027,.026,.029,.031,.027,.023]
const N:=Vector3(0.,.5553,.8317)
const X:=Vector3.RIGHT
const D:=Vector3(0.,-.8317,.5553)
const PLANE:=Basis(X,N,D)
var c
var id:int
var o:Vector3
var r:float
var stem:String
var hero:bool

func _init(kart:Node3D)->void:
	c=kart
	id=c._rival
	o=c.GRIP
	r=c.RIM_RADIUS
	stem="aca29a" if id in [3,5,9,11] else "bd8b4f" if id!=2 else "7d685a"
	hero=c._hero and not Engine.get_main_loop().get_meta("webgpu",false)

func _dir(a:float)->Vector3:
	return X*sin(a)+D*cos(a)

func _spoke(a:float)->void:
	var u:=_dir(a)
	var t:=X*cos(a)-D*sin(a)
	var wide:=.024 if id in [0,2,9] else .018
	var bend:=.008 if id in [1,5,8] else -.004
	var end:=r-.007
	c._grid(12 if hero else 6,8 if hero else 3,func(s,f):
		var theta:float=s*TAU
		var w:float=wide*(.783+.841*(1.-f)**3+.328*f**4)
		var edge:float=cos(theta)
		var mid:float=bend*sin(f*PI)
		var dome:float=.008+.004*(1.-f)**2
		return o+u*lerpf(.042,end,f)+t*(mid-w*sin(theta))+N*(dome*edge+.008*(1.-f)),stem,METAL)
	if not hero:return
	for outer:float in [-1.,1.]:
		for j in 3:
			var f:=.231+j*.198
			var mid:=o+u*lerpf(.042,end,f)+t*(bend*sin(f*PI))
			var raised:=.0081+.004*(1.-f)**2
			var p:=mid+N*(.008*(1.-f)+raised*outer)
			var radius:=.0088-.00153*j
			if id in [2,4,7,10] and j==1:
				c._ball(p,Vector3(.0078,.003,.0078),BAND[id],METAL,PLANE)
			else:
				c._ball(p,Vector3(radius,.00148,radius),"322d2b",LEATHER,PLANE)
	c._tube(o+u*(r-.048),o+u*(r-.014),wide*1.07,BAND[id],METAL,wide*1.23)

func _inlay()->void:
	var at:=o+N*.039
	c._tube(at,at+N*.011,.055,BAND[id],METAL,.05)
	c._tube(at+N*.011,at+N*.015,.045,CENTRE[id],ENAMEL,.041)
	at+=N*.015
	# Inlaid mountain, north star, or the racing dart.
	var stamp:=[Vector2(-.031,.012),Vector2(-.013,-.012),Vector2(-.005,.0),Vector2(.011,-.021),Vector2(.031,.012)]
	if id in [1,4,6,10]:
		stamp=[]
		for i in 9:
			var a:=i*PI/4
			stamp.append(Vector2(sin(a),cos(a))*(.031 if i%2==0 else .011))
	elif id in [5,11,3]:
		stamp=[Vector2(-.027,.013),Vector2(.0,-.019),Vector2(.027,.013),Vector2(.0,.001),Vector2(-.027,.013)]
	for i in range(1,stamp.size()):
		var a:Vector2=stamp[i-1]
		var b:Vector2=stamp[i]
		c._tube(at+X*a.x+D*a.y,at+X*b.x+D*b.y,.0038,"fff1c9",METAL)
	for j in 6:
		var p:=o+.044*_dir(j*PI/3.)
		c._tube(p-N*.03,p-N*.039,.0058,BAND[id],METAL,.0051)

func build()->void:
	c._rim(o,Vector3(r,0,r),PROFILE[id],INK[id],LEATHER,PLANE)
	c._tube(o-N*.01,o-N*.64,.028,"9c5837" if id==0 else "574943",METAL)
	c._tube(o-N*.052,o-N*.107,.038,stem,METAL,.031)
	c._tube(o-N*.03,o+N*.026,.054,stem,METAL,.062)
	c._tube(o+N*.026,o+N*.039,.062,CENTRE[id],ENAMEL,.056)
	var n:int=COUNT[id]
	for j in n:_spoke(TAU*j/n+(.7854 if n==4 else 0.))
	if not hero:return
	c._tube(o-N*.036,o-N*.056,.044,BAND[id],METAL,.036)
	c._rim(o-N*.028,Vector3(.054,0,.054),.0042,stem,METAL,PLANE)
	c._rim(o-N*.096,Vector3(.033,0,.033),.0031,BAND[id],METAL,PLANE)
	_inlay()
	var size:float=PROFILE[id]
	for j in 64:
		var u:=TAU*(j+.12)/64.
		var v:=TAU*(j+.73)/64.
		var p:=o+_dir(u)*(r-size*.588)+N*size*.799
		var q:=o+_dir(v)*(r-size*.347)+N*size*.929
		c._tube(p,q,.00235,"e5b68a" if id in [1,4,8,9] else "ab7657",CANVAS)
	# Top dead centre mark turned with the finger grips.
	var w:=.022 if id in [5,11,0] else .012
	c._grid(18,8,func(u,v):
		var a:float=PI-(v-.5)*2.*w/r
		var edge:float=.0005+.0018*pow(maxf(.0,sin(PI*v)),.54)
		return o+_dir(a)*r+(_dir(a)*cos(TAU*u)+N*sin(TAU*u))*(size+edge),BAND[id],ENAMEL)
