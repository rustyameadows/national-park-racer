extends RefCounted
## Face-local mouth construction. The lip edge and the opening in the skull
## share a rim. Each expression rebuilds the very same rings in the same order.
## Depth grows towards the nape. All numbers are before the driver's head scale.
enum { MAPLE, JUNE, GUS, PIP, VEGA, DASH, FERN, RIFF, MICA, KIP, SCOUT, RIO }
const SKIN:=5
const LINING:=1
# Span from the midline, corner level, upper bow, neutral aperture.
const CUT:=[
	Vector4(.139,-.079,.008,.137),Vector4(.097,-.134,.014,.024),Vector4(.147,-.169,-.005,.004),
	Vector4(.121,-.062,.019,.096),Vector4.ZERO,Vector4(.134,-.121,.043,.003),
	Vector4(.116,-.106,.032,.004),Vector4(.129,-.108,.011,.043),Vector4(.124,-.083,.021,.008),
	Vector4(.123,-.119,.037,.005),Vector4(.086,-.148,-.016,.004),Vector4.ZERO]
const DROP:=[.047,.071,.018,.046,.0,.074,.057,.061,.064,.052,.066,.0]
const CURL:=[.052,.036,.011,.042,.0,.047,.044,.044,.046,.036,.037,.0]
const SWELL:=[.013,.014,.003,.015,.0,.017,.015,.015,.008,.018,.017,.0]
const SKEW:=[-.003,.002,.0,.002,.0,.005,.008,-.006,.003,.003,-.002,.0]
const GUM:=[.0081,.0047,.0044,.0053,.0,.0045,.0037,.0055,.0035,.0039,.0034,.0]
var id:int
var cut:Vector4
var band:Vector4
var arc:=.0
var width:=.0
var gape:=.0
var gain:=.0
var pitch:=.0

func _init(who:int)->void:
	id=who
	cut=CUT[id]
	# Top, root of the chin, side seam, and half width of the stationary
	# boundary. The curve must also contain the full laugh and the pout.
	var roof:=maxf(cut.y,cut.y-cut.z)+.066
	var chin:float=cut.y-cut.z-cut.w-DROP[id]-.041
	var seam:=cut.y-.011
	band=Vector4(roof,chin,seam,cut.x*1.39+.026)
	if id==GUS:band=Vector4(-.128,-.198,-.166,.177)

func upper(f:float)->float:
	var x:=absf(f)
	var y:float=cut.y-cut.z*(1.-f*f)+SKEW[id]*f
	if id in [SCOUT,JUNE,RIFF,FERN]:
		y-=.010*sin(x*PI)+.002*cos(1.5*x*PI)
	if id==PIP:y+=.006*exp(-f*f*19.)
	return y

# The cheek and moving face meet at the exact same positions, normals
# and pigment. Cut the opening from the original grid instead of sinking
# a second surface into it. This also keeps the seam out of the AO bake.
var boundary:=PackedVector3Array()
var outside:=PackedVector3Array()
var palette:=PackedColorArray()
var sides:=0
func _phase(p:Vector3)->Vector2:
	var height:float=(band.x-band.z) if p.y>band.z else (band.z-band.y)
	return Vector2(p.x/band.w,(band.z-p.y)/height)

func _patch(face,x:float,y:float)->Vector3:
	if id==GUS:
		var h:float=(y+.099)/.101
		var u:=absf(x)/.183
		var v:=pow(maxf(.0,1.-pow(u,2./.65)-pow(absf(h),2./.65)),.345)
		var d:=Vector2((u-.534)*4.77,(h-.151)*2.69).length()
		var carve:=.478*exp(-d*d)-.076*exp(-pow((d-1.15)*2.85,2.))
		return Vector3(x,y,-.511-.129*(v-carve))
	var w:float=face._width(y/face.head_size.y)
	return face._point(PI-asin(clampf(x/maxf(.0001,w),-1.,1.)),y)

func _join(g:Array,a:int,b:int,c:int)->void:
	var cross:Vector3=(g[0][b]-g[0][a]).cross(g[0][c]-g[0][a])
	var front:Vector3=g[1][a]+g[1][b]+g[1][c]
	if cross.dot(front)<0.:g[3].append_array(PackedInt32Array([a,b,c]))
	else:g[3].append_array(PackedInt32Array([a,c,b]))

func seam(face,g:Array,first:int,start:int)->void:
	sides=80 if face.c._hero else 32
	var v:PackedVector3Array=g[0]
	var old:PackedInt32Array=g[3]
	var hole:=PackedByteArray()
	hole.resize(v.size())
	var depth:float=-.518 if id==GUS else -.069
	for n in range(first,v.size()):
		var p:=v[n]
		if p.z>depth or absf(p.x)>band.w*1.06 or p.y>band.x+.01 or p.y<band.y-.019:continue
		if _phase(p).length_squared()<1.073:hole[n]=1
	var indices:=old.slice(0,start)
	var border:={}
	for i in range(start,old.size(),3):
		var a:=old[i]
		var b:=old[i+1]
		var c:=old[i+2]
		if hole[a]+hole[b]+hole[c]==0:
			indices.append(a)
			indices.append(b)
			indices.append(c)
		else:
			for j in 3:
				var u:=old[i+j]
				var w:=old[i+(j+1)%3]
				if not border.erase(Vector2i(w,u)):border[Vector2i(u,w)]=true
	g[3]=indices
	var loops:={}
	var smallest:=INF
	var first_id:=-1
	for edge:Vector2i in border:
		loops[edge.x]=edge.y
		var angle:=fposmod(_phase(v[edge.x]).angle(),TAU)
		if angle<smallest:
			smallest=angle
			first_id=edge.x
	assert(loops.size()==border.size() and first_id>=0)
	var ring:=PackedInt32Array()
	var phases:=PackedFloat32Array()
	var n:=first_id
	for k in loops.size():
		var a:=fposmod(_phase(v[n]).angle(),TAU)
		if not phases.is_empty():a=phases[-1]+angle_difference(phases[-1],a)
		ring.append(n)
		phases.append(a)
		n=loops[n]
	assert(n==first_id and ring.size()>6)
	if phases[-1]<phases[0]:
		ring.reverse()
		ring.remove_at(ring.size()-1)
		ring.insert(0,first_id)
		phases.reverse()
		phases.remove_at(phases.size()-1)
		for j in phases.size():phases[j]+=TAU
		phases.insert(0,smallest)
	ring.append(first_id)
	phases.append(smallest+TAU)
	var j0:=roundi(smallest*sides/TAU)
	var inner:int=g[0].size()
	for i in sides:
		var a:=TAU*i/sides
		var x:=cos(a)*band.w
		var y:=band.z+absf(sin(a))*((band.x if sin(a)<0. else band.y)-band.z)
		var p:=_patch(face,x,y)
		var dir:=_patch(face,x+.0003,y)-_patch(face,x-.0003,y)
		var up:=_patch(face,x,y+.0003)-_patch(face,x,y-.0003)
		var norm:=up.cross(dir).normalized()
		var col:=_paint(face,p)
		g[0].append(p)
		g[1].append(norm)
		g[2].append(col)
		boundary.append(p)
		outside.append(norm)
		palette.append(col)
	# Walk in order around both edges. A corner of the grid that steps
	# back in angle still consumes its edge exactly once.
	var i:=0
	var j:=j0
	while i<ring.size()-1 or j<j0+sides:
		var prev:=inner+j%sides
		var outer:=ring[i]
		if j==j0+sides or (i<ring.size()-1 and phases[i+1]+phases[i]<(2.*j+1.)*TAU/sides):
			_join(g,outer,prev,ring[i+1])
			i+=1
		else:
			_join(g,outer,prev,inner+(j+1)%sides)
			j+=1


func _prepare(pose:Vector2)->void:
	gain=pose.y*CURL[id]
	pitch=maxf(0.,pose.x)
	width=cut.x*(1.+pose.y*(.076 if pose.y>.0 else .113)-pitch*.086)
	gape=cut.w+(DROP[id]*pitch if pose.x>0. else (cut.w-.002)*pose.x)
	arc=smoothstep(.006,.046,gape)

func _y(f:float)->float:
	var corner:=gain*(1.125*pow(absf(f),1.62)-.125)
	return upper(f)+corner*(.694 if corner>.0 else .91)+.004*pitch*(1.-absf(f))

func _depth(face,x:float,y:float)->float:
	if id!=GUS:return face._depth(x,y)
	var g:=pow(maxf(.0,1.-pow(absf(x)/.183,3.08)-pow(absf(y+.099)/.101,3.08)),.345)
	return -.511-.129*g

func _edge(face,f:float,lower:bool)->Vector3:
	var height:=gape*pow(maxf(.0,1.-f*f),.612)
	var p:=Vector3(f*width,_y(f),.0)
	if lower:p.y-=height
	var back:=_depth(face,p.x,p.y)
	var roundness:float=SWELL[id]*(1.-.57*f*f)
	var relaxed:=_depth(face,p.x,_y(f))+.343*height
	# In profile, the jaw swings under the muzzle rather than following
	# every hollow and bulge in the surface of the stationary skull.
	if lower and id!=GUS:
		back=lerpf(back,relaxed,.67*arc*(1.-pow(f,4.)))
		back+=.006*arc*(1.-f*f)
	p.z=back-.007-roundness
	return p

func _section(face,f:float,rise:float,anchor:Vector3)->PackedVector3Array:
	var top:=rise>=0.
	var end:=_edge(face,f,not top)
	var out:=PackedVector3Array()
	var dir:=Vector3(f,rise,0.).normalized()
	var roll:float=GUM[id]*(1.-.48*f*f)
	var margin:=end+dir*roll*1.14
	var cheek:float=SWELL[id]*absf(rise)
	# The upper pad turns under at the lip. A softer, longer transition
	# tucks the lower jaw into the throat when the driver closes the mouth.
	for t:float in [0.,.083,.19,.31,.47,.643,.805,.922,1.]:
		var p:=anchor.lerp(margin,t)
		var base:=_depth(face,p.x,p.y)
		var outer_z:=base+(anchor.z-_depth(face,anchor.x,anchor.y))*(1.-smoothstep(.0,.49,t))
		p.z=lerpf(outer_z,end.z,smoothstep(.35,1.,t))
		var fullness:=.28+.77*pow(sin(t*PI),2.)
		if top and id in [SCOUT,JUNE,PIP,RIFF,FERN]:
			fullness+=.97*exp(-pow((absf(f)-.48)*3.4,2.))
			if id!=PIP:
				var groove:=exp(-pow(p.x/.009,2.))
				p.z+=groove*.005*pow(maxf(0.,sin(PI*t)),1.1)
		var chin:=.598 if top else 1.19+.48*arc
		p.z-=cheek*pow(maxf(.0,sin(PI*t)),1.6)*fullness*chin
		out.append(anchor if t==.0 else p)
	out.append(end+dir*roll*.67+Vector3.FORWARD*roll*.21)
	out.append(end)
	return out

func _paint(face,p:Vector3)->Color:
	if id==GUS:return Color("b96049")
	var base:Color=face._coat(p)
	if id in [PIP,SCOUT,JUNE,RIFF,FERN,DASH]:
		var warm:=.097*smoothstep(.074,.006,absf(p.y-cut.y))
		base=base.lerp(Color("c18350"),warm)
		if id in [SCOUT,JUNE,RIFF,FERN,PIP]:
			var center:=.057 if id in [SCOUT,JUNE] else .076
			var rad:=Vector2((absf(p.x)-center)/.086,(p.y-cut.y-.009)/.053)
			var glow:=.64*exp(-rad.length_squared()*.953)
			base=base.lerp(Color(face.cream),glow)
	return base

# The follicle and shaft follow exactly the same skin samples as the smile.
# Two staggered rows emerge in a shallow fan. The colour at the base fades
# to the pale tip rather than leaving an opaque line across the face.
func _vibrissae(face,loop:Array[PackedVector3Array],n:int)->void:
	if id not in [JUNE,SCOUT,RIFF,PIP,FERN]:return
	var scout:=id==SCOUT
	var light:=id in [PIP,JUNE,SCOUT]
	var otter:=id==PIP
	var c=face.c
	var fine:bool=c._hero and not Engine.get_main_loop().get_meta("webgpu",false)
	var g:Array=c._geo[LINING]
	var j0:=n*3/4
	if id!=PIP:
		var center:=PackedVector3Array()
		for k in range(3,11):
			center.append(loop[j0][k]+Vector3.BACK*.00021)
		face._stroke(center,.00153 if scout else .00127,"613228" if scout else "77422d",LINING,.861)
	var count:=8 if otter else 5 if scout or id==JUNE else 3
	var rows:=[4,5,4,6,6,6,7,7]
	var angles:=[.35,.5,.66,.29,.57,.78,.457,.701]
	var reach:=.455 if otter else .376 if scout else .284 if id==JUNE else .247
	for s:float in [-1.,1.]:
		for j in count:
			var f:float=angles[j]
			var col:=j0+roundi(s*asin(f)*n/TAU)
			var p:Vector3=loop[col][rows[j]]
			if fine:
				var radius:float=.0045 if scout else .0031 if otter else .00243
				c._grid(8,5,func(u,v):
					var a:float=PI*(v-.5)
					var ax:float=cos(a)*sin(u*TAU)
					var h:float=sin(a)
					return p+radius*Vector3(ax,h*.733,cos(a)*cos(u*TAU)*.71+.55*s*ax+.167*h),
					"77452e" if scout else "c78d54" if light else "633324",LINING)
			var num:=16 if fine else 6
			var curve:=PackedVector3Array()
			var lift:=.129-.235*j/maxi(1,count-1)+.039*gain/.044
			var drift:=.026*sin(4.84*j+s*.631)
			for i in num+1:
				var t:=float(i)/num
				var x:=reach*(1.-.109*((j+1)%3)+.033*s*sin(j*4.))*s*t
				var y:=lift*t-.079*t*t+drift*t*sin(t*2.8)
				var z:float=.001-.071*t+.051*t*t+.116*pow(t,3.)+.032*t*j/count
				curve.append(p+Vector3(x,y,z))
			var at:int=g[0].size()
			var r:=.00156 if otter else .00163 if scout else .0014
			face._stroke(curve,r,"e6cd9a" if light else "6c422b",LINING,.938,true)
			var stride:int=(g[0].size()-at)/(num+1)
			var from:=Color("e1b777") if light else Color("4b2b22")
			var to:=Color("fff7df") if light else Color("a5714f")
			for k in range(at,g[0].size()):
				g[2][k]=from.lerp(to,smoothstep(.0,.57,float(k-at)/stride/num))

func _rim(face,n:int)->void:
	var c=face.c
	var layer:Array=c._geo[SKIN]
	var start:int=layer[0].size()
	var loop:Array[PackedVector3Array]=[]
	for i in n:
		var a:=TAU*i/n
		loop.append(_section(face,cos(a),-sin(a),boundary[i]))
	var m:=loop[0].size()-1
	c._grid(n,m,func(u,v):
		return loop[roundi(u*n)%n][roundi(v*m)],"cf8754",SKIN)
	for row in m+1:
		for i in n+1:
			var j:=start+i+row*(n+1)
			var p:Vector3=layer[0][j]
			if row==0:
				layer[1][j]=outside[i%n]
				layer[2][j]=palette[i%n]
				continue
			var dye:=_paint(face,p)
			if id==MAPLE:
				# A band of cinnamon fur wraps around the lip, continuous
				# with the tan bridge across the top of the muzzle.
				var warmth:=smoothstep(.36,.941,float(row)/m)
				dye=dye.lerp(Color("a45c2f"),warmth*.766*smoothstep(-.06,-.122,p.y))
			if row==m-1:dye=dye.darkened(.083)
			if row==m:dye=dye.darkened(.267)
			layer[2][j]=dye

	_vibrissae(face,loop,n)
	# The inner mouth is a bowl behind the lip, with a rolled, dark edge.
	# Its last band tapers to a point. The outer and inner skins share
	# coordinates at their join but have independent material normals.
	var throat:=_edge(face,0.,false)
	throat.y-=.48*gape
	throat.z+=.082+.041*arc
	var depths:=[0.,-.16,.23,.96,1.63]
	var scales:=[0.,.58,1.13,1.62,1.79]
	var inset:=[.071,.182,.405,.696,1.]
	var inside:Array[PackedVector3Array]=[]
	for i in n:
		var a:=TAU*i/n
		var line:=PackedVector3Array()
		var p:Vector3=loop[i][m]
		var radius:float=GUM[id]*(1.-.48*cos(a)*cos(a))
		var delta:=Vector3(cos(a),-sin(a),0.)
		var allowance:=.43+.57*arc
		for j in 5:
			line.append(p+Vector3.BACK*radius*depths[j]-delta*radius*scales[j]*allowance)
		var lip:=line[-1]
		for f:float in inset:
			var q:=lip.lerp(throat,f)
			q.z+=.029*arc*sin(f*PI)
			line.append(throat if f>=1. else q)
		inside.append(line)
	var tissue:Array=c._geo[LINING]
	start=tissue[0].size()
	var dark:=Color("210e15")
	var roll:=Color("52231b") if id in [MAPLE,GUS,PIP] else Color("43211e")
	var blood:=Color("632124")
	c._grid(n,9,func(u,v):return inside[roundi(u*n)%n][roundi(v*9.)],"381216",LINING)
	for row in 10:
		for i in n+1:
			var j:=start+i+row*(n+1)
			var color:=roll
			if row<4:
				color=roll.lerp(dark,.51*sin(PI*row/3.))
			else:
				color=dark.lerp(blood,.59*maxf(.0,sin(TAU*i/n))*(row-3)/6.)
			tissue[2][j]=color

func _tongue(face,fine:bool)->void:
	if id==GUS:return
	var c=face.c
	var layer:Array=c._geo[LINING]
	var start:int=layer[0].size()
	# A tongue has to follow the jaw as it opens. Carry the tip and the
	# central fold with the teeth and let the back run into the throat.
	# The broad crescent on a laugh also reads from low beside the kart.
	var back:=_edge(face,.0,false)+Vector3(0.,-.48*gape,.082+.041*arc)
	var r:=.67 if id in [PIP,MAPLE] else .604
	var n:=32 if fine else 12
	var m:=18 if fine else 8
	var high:=.392 if id in [PIP,MAPLE,RIFF] else .32
	c._grid(n,m,func(u,v):
		var a:float=(1.-2.*u)
		var roundness:float=maxf(.0,sin(PI*v))
		var f:float=a*r*sqrt(maxf(.0,roundness))*(1.31-.622*v)
		var lip:=_edge(face,f,true)
		var top:float=sqrt(maxf(0.,1.-a*a))
		var crease:float=.092*exp(-f*f*139.)*smoothstep(.019,.261,v)
		var bloom:float=pow(roundness,.728)
		var h:float=.028+bloom*(high*top-crease)+.278*v
		var at:=lip.lerp(back,pow(v,1.128)*.77)
		at.y=lip.y+gape*(h-.014*f)
		at.z+=.013+.011*top*roundness+.039*(1.-arc)
		return at,"d75851",LINING,false)
	for i in m+1:
		var v:=float(i)/m
		for j in n+1:
			var k:=start+(n+1)*i+j
			var p:Vector3=layer[0][k]
			var crease:=.189*exp(-p.x*p.x*5460.)*smoothstep(.066,.366,v)
			var tone:=smoothstep(.944,.024,v)-crease
			var base:=Color("902d34").lerp(Color("f17d6e"),maxf(0.,tone))
			layer[2][k]=base.darkened(.234*smoothstep(.65,1.,absf(2.*j/n-1.)))

func _tooth(face,u:float,bottom:bool,r:float,span:float,point:float,fine:bool)->void:
	var c=face.c
	var tooth:=_edge(face,u,bottom)
	var left:=_edge(face,u-.013,bottom)
	var right:=_edge(face,u+.013,bottom)
	var angle:=atan2(right.z-left.z,right.x-left.x)
	var side:=Vector3(cos(angle),0.,sin(angle))
	var back:=Vector3(-sin(angle),0.,cos(angle))
	var lift:=smoothstep(.005,.021,gape)
	var amount:=minf(span,gape*.61)
	var origin:=tooth+back*((.0029 if bottom else .0026)+r*.34+.047*(1.-lift))
	var dir:=1. if bottom else -1.
	# The incisors have a broad base and rounded corner. Position teeth
	# from the animated rims, including at closed and side-smile extremes.
	c._grid(12 if fine else 7,6,func(a,b):
		var f:float=1.-point*smoothstep(.12,1.18,b)
		f*=.1+.9*sqrt(maxf(.0,1.-pow(b,6.)))
		var w:float=r*f*maxf(.05,lift)
		var tilt:float=.086*b*span*signf(u)
		var dx:float=sin(TAU*a)*w*dir
		var dz:float=cos(TAU*a)*w*.57
		return origin+side*(dx-tilt)+Vector3.UP*dir*(b*amount-.0014)+back*(dz+.089*b*amount),
		"ffe9c9",LINING)

func build(face,pose:Vector2,fine:bool)->Array:
	_prepare(pose)
	face.c._begin()
	_rim(face,sides)
	_tongue(face,fine)
	if id==MAPLE or id==PIP:
		for side:float in [-1.,1.]:
			_tooth(face,side*.51,false,.0114 if id==MAPLE else .0078,.020 if id==MAPLE else .014,.9,fine)
		if id==MAPLE:
			for i in 5:_tooth(face,(i-2.)*.142,true,.0105,.022,.057,fine)
	elif id==JUNE:
		for side:float in [-1.,1.]:_tooth(face,side*.123,false,.0112,.016,.031,fine)
	elif id==RIFF:
		for side:float in [-1.,1.]:
			_tooth(face,side*.394,false,.0074,.015,.772,fine)
			_tooth(face,side*.104,false,.008,.008,.158,fine)
	return [face.c._geo[LINING],face.c._geo[SKIN]]
