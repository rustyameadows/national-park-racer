extends RefCounted
## An articulated bill. Coordinates are relative to the jaw joint and
## increase toward -Z. A strip of soft palate joins the two cutting edges.
const SKIN:=5
const LINING:=1
var raven:bool
var axis:Vector3
var reach:float
var span:float
var open:float
var gap:float
var mandible:Basis
var fine:bool

func _init(is_raven:bool)->void:
	raven=is_raven
	axis=Vector3(.0,-.075,-.321) if raven else Vector3(.0,-.058,-.201)
	reach=.373 if raven else .467
	span=.16 if raven else .083
	open=.514 if raven else .425

func _width(f:float)->float:
	var fan:float=(.917+.129*sin(f*PI*1.83)) if raven else (.93-.292*sin(f*PI*1.45))
	var taper:float=pow(maxf(0.,1.-f*f),.741 if raven else .672)
	return span*fan*taper

func _edge(f:float)->float:
	var arch:=.019 if raven else .015
	var lift:=.033 if raven else .019
	var hook:=.041 if raven else .066
	return arch*sin(f*PI)+lift*f-hook*pow(maxf(.0,f),8.)+.012*(1.-smoothstep(.03,.357,f))

func _hinged(x:float,f:float,t:float)->Vector3:
	var p:=Vector3(x,_edge(f),-reach*f)
	return axis+(p if t==.0 else mandible*p)

func _shell(angle:float,f:float,top:bool)->Vector3:
	var radius:=_width(f)
	var x:=radius*sin(angle)
	var y:=cos(angle)
	var local:=Vector3(x,_edge(f),-reach*f)
	if top:
		if y>=0.:
			var z:=f-.451
			var naris:=Vector2((absf(x)/span-.355)*12.6,(f-.378)*17.).length()
			# Recess each nostril into the ridge, with a small raised lip.
			var low:=.205*exp(-1.7*naris*naris)-.048*exp(-pow((naris-1.)*3.,2.))
			var crown:float=(.704-.354*z if raven else .69+.162*sin(TAU*f))
			local.y+=radius*(crown*pow(y,.78)-low*y)
		else:
			local.y+=radius*.018*y
		return axis+local
	# The rolled lower lip is tucked a little behind the hook. The visible
	# angle relaxes as the bird closes its mouth.
	var turn:=smoothstep(.32,1.,f)*minf(1.,gap)
	local.y-=.0038
	local.y+=(.033 if raven else .031)*turn
	local.z+=(.046 if raven else .028)*turn
	local.y+=radius*(.609 if raven else .464)*minf(y,.0)
	local.y+=radius*(.019*y-.106*y*y) if y>0. else .0
	return axis+mandible*local

func _keratin(face,top:bool)->void:
	var c=face.c
	var g:Array=c._geo[SKIN]
	var start:int=g[0].size()
	var steps:=64 if fine else 24
	var sections:=54 if fine else 16
	var dark:=(Color("231d19") if raven else Color("b67539"))
	var crest:=(Color("383328") if raven else Color("ecc68a"))
	var rim:=(Color("755c4a") if raven else Color("ffc789"))
	var gum:=Color("321b1a" if raven else "4f251e")
	var inner:=Color("350f15")
	c._grid(steps,sections,func(u,v):
		return _shell(u*TAU,-.17+v*1.17,top),"43392e",SKIN)
	for j in sections+1:
		var f:float=-.17+1.17*j/sections
		var radius:=_width(f)
		for i in steps+1:
			var a:=TAU*i/steps
			var p:float=cos(a)*(1. if top else -1.)
			var value:=dark.lerp(crest,(.65 if top else .422)*p+.233)
			if not raven:
				value=value.lerp(Color("734326"),.786*smoothstep(.79,1.,f))
			elif top:
				value=value.lerp(Color("191716"),.383*smoothstep(.48,1.,f))
			var tissue:=inner.lerp(gum,smoothstep(-.03,.85,f))
			value=tissue.lerp(value,smoothstep(-.327,-.028,p))
			value=value.lerp(rim,.654*exp(-p*p*437.))
			if top and p>.0:
				var dist:=Vector2((absf(sin(a))*radius/span-.355)*12.6,(f-.378)*17.).length()
				value=Color("130e0d").lerp(value,smoothstep(.414,1.156,dist))
			g[2][start+j*(steps+1)+i]=value
	if not fine:return
	for side:float in [.25,.75]:
		var edge:=PackedVector3Array()
		for i in 32:edge.append(_shell(side*TAU,.014+.974*i/31.,top))
		face._stroke(edge,.0032 if raven else .0027,"725445" if raven else "f5b479",SKIN,.804)

func _palate(u:float,v:float)->Vector3:
	var a:float=(u-.5)*PI
	var x:=sin(a)
	var gather:float=1.-absf(v*2.-1.)
	var dist:float=(.083 if raven else .059)+.027*pow(x,4.)-sin(v*PI)*(.032+.007*x*x)
	var f:=dist/reach
	var half:=_width(f)
	var p:=_hinged((.991-.026*gather)*x*half,f,.0)
	var q:=_hinged((.991-.026*gather)*x*half,f,1.)
	p.y+=.008*(1.-x*x)
	q.y-=.005+.024*(1.-x*x)
	var middle:=p.lerp(q,v)
	middle.z+=gap*.039*sin(PI*v)*(1.-x*x)
	return middle

func _cavity(face)->void:
	var c=face.c
	var g:Array=c._geo[LINING]
	var start:int=g[0].size()
	var rows:=12 if fine else 6
	var n:=32 if fine else 16
	# Cross the opening from cheek to cheek. Continue the corners into
	# narrow folded webs at the hinge so the dark interior wraps around.
	c._grid(n,rows,func(u,v):return _palate(u,v),"250f17",LINING,false)
	for j in rows+1:
		for i in n+1:
			var y:=float(j)/rows
			var x:=float(i*2)/n-1.
			var pad:=Color("7e2c24").lerp(Color("521310"),y)
			g[2][start+j*(n+1)+i]=Color("280f16").lerp(pad,smoothstep(.20,.98,x*x))
	for s:float in [-1.,1.]:
		c._grid(10 if fine else 5,rows,func(u,v):
			var t:float=u if s>0. else 1.-u
			var lip:=_palate(.5+.5*s,v)
			var root:=axis+Vector3(s*_width(.0)*.607,.0,.088)
			var p:=lip.lerp(root,t)
			p.x+=s*.012*sin(PI*t)
			p.y+=.013*sin(PI*t)*(.5-v)
			return p,"362119" if raven else "a25328",LINING,false)
		if fine:
			var corner:=PackedVector3Array()
			for i in rows+1:corner.append(_palate(.5+.5*s,float(i)/rows))
			face._stroke(corner,.0049,"713429" if raven else "bb6742",LINING,.328)
	# An arched tongue sits low in the inner trough. Its tip lifts further
	# than the root as the character inhales for a cheer.
	var nn:=32 if fine else 12
	var depth:=23 if fine else 10
	start=g[0].size()
	c._grid(nn,depth,func(u,v):
		var r:=sqrt(maxf(.0,1.-pow(2.*v-1.,2.)))
		var f:float=.094+(.533 if raven else .544)*v
		var x:float=r*sin(u*TAU)
		var y:float=r*cos(u*TAU)
		var rise:float=minf(1.32,gap)*(.039+.131*v+.158*y+.061*x*x-.041*exp(-36.*x*x))
		var radius:=_width(f)
		var point:=Vector3(.598*radius*x,_edge(f)-radius*.091+rise*radius,-reach*f)
		return axis+mandible*point,"c44341",LINING)
	for j in depth+1:
		for i in nn+1:
			var y:=cos(i*TAU/nn)
			var t:=smoothstep(.0,1.,float(j)/depth)
			g[2][start+j*(nn+1)+i]=Color("882333").lerp(Color("eb7b66"),t*(.617+.347*y))

func upper(face,detailed:bool)->void:
	fine=detailed
	_keratin(face,true)
	face.c._commit(face.c._head)
	face.c._head.get_child(-1).name="Upper bill"

func build(face,value:float)->Array:
	gap=value
	mandible=Basis(Vector3.RIGHT,-open*gap)
	face.c._begin()
	_keratin(face,false)
	_cavity(face)
	return [face.c._geo[LINING],face.c._geo[SKIN]]
