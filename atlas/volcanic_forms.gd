extends RefCounted
## Small carvings for the Bonito flow, the white dunes and the thermal rim.
## Palettes are sRGB paint swatches. The mesh stores linear colors and the
## amount of motion at a vertex in the fourth channel.
enum { CLINKER, FOLDS, SPATTER, SCREE, BRECCIA, SULPHUR, YUCCA, BLOOM, HAY, MINT, PENSTEMON, SUNFLOWER, CLUB, SNAG }
var rng:=RandomNumberGenerator.new()
var v:=PackedVector3Array()
var n:=PackedVector3Array()
var c:=PackedColorArray()
var ii:=PackedInt32Array()
var far:=false

func _r(lo:=0.,hi:=1.)->float:return rng.randf_range(lo,hi)
func _color(hex:String,light:=1.,wind:=0.)->Color:
	var a:=Color(hex).srgb_to_linear()*light
	a.a=wind
	return a

func _out(angle:float)->Vector3:
	return Vector3(cos(angle),0.,sin(angle))

func _face(a:Vector3,b:Vector3,d:Vector3,col:Color,shade:=1.)->void:
	var start:=v.size()
	var norm:=(b-a).cross(d-a).normalized()
	if norm.length_squared()<.01:return
	v.append(a)
	v.append(b)
	v.append(d)
	var out:=col
	out.r*=shade
	out.g*=shade
	out.b*=shade
	for i in 3:
		n.append(norm)
		c.append(out)
		ii.append(i+start)

func _facet(a:Vector3,b:Vector3,d:Vector3,e:Vector3,col:Color)->void:
	_face(a,b,d,col)
	_face(a,d,e,col,.93)

# Ringed wedge, split on tilted cleavage planes. The last outline contracts
# into a bevel. Sink the open lower outline through the surveyed slope.
func _stone(p:Vector3,span:Vector3,angle:float,ink:String,rough:float,rays:int)->void:
	var old:=PackedVector3Array()
	var form:=PackedVector3Array()
	var lean:=_out(_r(0.,TAU))*rough*.49
	var slope:=_out(_r(0.,TAU))*rough*.39
	var col:=_color(ink,_r(.74,1.13))
	var summit:=p+(Vector3.UP+lean)*span
	for j in rays:
		var q:=_out(angle+TAU*(j+_r(-.17,.17))/rays)
		q=(q*.59+q.sign()*.34)*_r(.81,1.16)
		form.append(q)
	for ring in 3:
		var next:=PackedVector3Array()
		for f in form:
			var q:=f*(.74 if ring==2 else 1.)*_r(.93,1.08)
			var h:=(-1.73 if ring==0 else (.54 if ring==1 else .96))
			if ring>0:h+=rough*_r(-.19,.19)+slope.dot(q)
			var corner:=p+span*(q+lean*maxf(.0,h)+Vector3.UP*h)
			next.append(corner)
		for k in rays:
			var j:=(k+1)%rays
			if ring>0:
				var lit:=_r(.70,1.08)*(.77 if ring==1 else 1.04)
				_face(old[k],next[k],next[j],col,lit)
				_face(old[k],next[j],old[j],col,lit*_r(.83,1.17))
			if ring==2:_face(next[k],summit,next[j],col,_r(.91,1.19))
		old=next

func _lava(tall:bool)->void:
	var inks:=["433944","4c4350","524755","64565d","382d39","685051","3a353c","4c4751"]
	var main:="773a2b" if tall and _r()<.42 else str(inks[rng.randi()%5])
	_stone(Vector3.ZERO,Vector3(.76,1.16 if tall else .75,.72),.3,main,.71,8)
	for i in (3 if far else 6):
		var a:=i*2.4
		var p:=_out(a)*_r(.42,.83)
		var s:=_r(.23,.49)
		var h:=_r(.32,.82)*(1.36 if tall else .87)
		var ink:String=inks[rng.randi()%inks.size()]
		if _r()<.17:ink="8a503d"
		_stone(p,Vector3(s,h,.9*s),a,ink,.96,5)
	for i in (4 if far else 9):
		var angle:=i*2.39
		var p:=_out(angle)*_r(.39,.83)+Vector3.UP*_r(.15,.39)
		var s:=_r(.132,.35)
		p.y=minf(p.y,s*.9)
		_stone(p,Vector3(s,s*_r(.65,1.46),s*1.09),angle,"693929" if _r()<.18 else inks[rng.randi()%7],.86,5)
	if far:return
	for i in 13:
		var angle:=i*2.39
		var p:=_out(angle)*_r(.68,1.12)
		var s:=_r(.07,.23)
		_stone(p,Vector3(s,s*_r(.57,1.42),s*.92),angle,"93503d" if _r()<.22 else inks[rng.randi()%7],.9,4)

# Flow lobes with concentric folds and a diagonal break in their crust.
func _ribbon()->void:
	_stone(Vector3.ZERO,Vector3(.93,.55,.91),.54,"443543",.19,9)
	for i in 7:
		var z:=(i-3.)*.251+_r(-.026,.042)
		var col:=_color(["5b4549","584247","463c45","503f46"][i%4],_r(.81,1.13))
		var edge:=PackedVector3Array()
		for j in 12:
			var x:=(j-5.5)/5.5
			var p:=Vector3(x,.59-.55*x*x-.31*z*z+.063*sin(i*.61+x*5.3),z+.283*(1.-x*x)+.091*sin(5.*x-z))
			if j==0 or j==11:p.y-=.32
			var row:=PackedVector3Array()
			for k in 6:
				var a:=PI*(k-.34)/4.36
				var offset:=Vector3(.32*x*cos(a),sin(a),cos(a))*(.145+.025*sin(x*8.+i))
				if k==0 or k==5:offset.y-=.27
				row.append(p+offset)
				if j>0 and k>0:_facet(edge[k-1],edge[k],row[k],row[k-1],col)
			edge=row

func _warm_rock(pale:bool)->void:
	var tone:=["b4865e","c79963","e9c68c","c48150","dfae7c","ac725a"] if pale else ["806158","80665e","76514b","836751","966d60","665757"]
	_stone(Vector3.ZERO,Vector3(.92,.78,.72),.25,tone[rng.randi()%6],.41,8)
	for i in (3 if far else 6):
		var a:=i*2.41
		var s:=_r(.20,.47)
		_stone(_out(a)*.81,Vector3(s,s*_r(.8,1.4),s),a,tone[rng.randi()%6],.61,6)

func _tube(a:Vector3,b:Vector3,r1:float,r2:float,col:Color,sides:=5)->void:
	var up:=(b-a).normalized()
	var side:=up.cross(Vector3.FORWARD if absf(up.z)<.95 else Vector3.UP).normalized()
	var forward:=side.cross(up)
	for j in sides:
		var start:=TAU*j/sides
		var end:=TAU*(j+1)/sides
		var l:=side*cos(start)+forward*sin(start)
		var r:=side*cos(end)+forward*sin(end)
		_facet(a+l*r1,b+l*r2,b+r*r2,a+r*r1,col)

func _blade(p:Vector3,angle:float,length_m:float,high:float,drop:float,width:float,pigment:String,wind:float,detailed:bool)->void:
	var d:=_out(angle)
	var a:=d.cross(Vector3.UP)
	var b:=d*cos(high)+Vector3.UP*sin(high)
	var h:=Vector3.UP*cos(high)-d*sin(high)
	var q:=p+length_m*(b*.54-Vector3.UP*drop*.18)
	var tip:=p+length_m*(b-Vector3.UP*drop+a*_r(-.11,.11))
	var bright:=_r(.75,1.14)
	var lo:=_color(pigment,.61*bright,wind*.46)
	var hi:=_color(pigment,1.19*bright,wind)
	var l:=q-a*width
	var r:=q+a*width
	if detailed:
		var mid:=q+h*width*.81
		_facet(p-a*width*.57,l,mid,p,lo)
		_facet(p,mid,r,p+a*width*.57,lo)
		_face(l,tip,mid,hi)
		_face(mid,tip,r,hi,.77)
	else:
		_face(p,l,r,lo)
		_face(l,tip,r,hi)

func _bell(p:Vector3,angle:float,size:float,ink:String,wind:float)->void:
	var d:=_out(angle)
	var s:=d.cross(Vector3.UP)
	var base:=p+size*(d*.45-Vector3.UP)
	for i in 5:
		var a:=TAU*i/5.
		var b:=TAU*(i+1)/5.
		var start:=d*cos(a)+s*sin(a)
		var end:=d*cos(b)+s*sin(b)
		var col:=_color(ink,_r(.8,1.13),wind)
		_face(p,base+start*size*.55,base+end*size*.55,col)
		_face(base+start*size*.55,base+end*size*.55,base+size*((start+end)*.39-Vector3.UP*.45),col,1.13)

func _yucca(flower:bool)->void:
	var base:=Vector3.UP*(_r(.68,1.36) if flower else _r(.26,1.03))
	_tube(Vector3.DOWN*.38,base,.145,.178,_color("80502d"),8)
	for i in (17 if far else 38):
		_blade(base-Vector3.UP*_r(.02,.27),i*2.4,_r(.31,.76),_r(-1.42,-.31),.3,_r(.05,.089),["a76331","96562a","ca8e44","6d4a31"][i%4],.083,false)
	var total:=31 if far else 76
	for i in total:
		var h:=float(i)/total
		var tone:String=["5f8538","67923f","608d56","728d3e","9eb035","769e42","436f49"][i%7]
		if h<.23:tone=["969853","ac9e41","a48434"][i%3]
		_blade(base,i*2.4,_r(.77,1.26),h*1.58-.075,_r(.12,.39)*(1.-h),_r(.033,.068),tone,.28,not far)
	if not flower:return
	var head:=base+Vector3(_r(-.14,.14),_r(1.71,2.12),_r(-.16,.16))
	_tube(base,head,.049,.024,_color("a29c4e",1.,.46),7)
	var stalks:=12 if far else 22
	for k in stalks:
		var a:=2.4*k
		var t:=float(k)/stalks
		var p:=head-Vector3.UP*(1.-t)*.94
		var q:=p+_out(a)*(.082+.20*(1.-t))+Vector3.UP*.175
		_tube(p,q,.021,.009,_color("e0bc76",1.,.63),4)
		_bell(q,a,_r(.12,.19),"fff1bc",.66)
		if not far:
			_bell(p.lerp(q,.62)+Vector3.UP*.04,a+.54,_r(.10,.16),"ffdd88",.66)
			_bell(q+Vector3.UP*.09,a-.76,_r(.10,.14),"fffde6",.66)

func _brush(kind:int)->void:
	var flowers:=kind!=HAY
	for j in (2 if far else 3):
		var center:=_out(2.4*j)*.28-Vector3.UP*.12
		var height:=_r(.68,1.15)
		for k in (15 if far else 32):
			var color:String=["ab752e","bb8135","d39d38","ebba5a","a89046"][k%5] if not flowers else ["73905d","a9b964","82a450","647d53","75a48c"][k%5]
			_blade(center,k*2.39,_r(.46,.97)*height,_r(.55,1.58),_r(.05,.38),_r(.027,.045) if not flowers else .066,color,.48,false)
		var stems:=2 if far else 4
		for k in stems:
			var p:=center+_out(k*2.39)*_r(.05,.33)+Vector3.UP*_r(.66,1.09)*height
			_tube(center,p,.019,.011,_color("7d8634" if flowers else "c79650",.83,.57),3)
			if not flowers:
				_tube(p,p+Vector3(.05,.19,.04),.039,.009,_color("ffcd72",.9,.76),4)
			elif kind==SUNFLOWER:
				for a in 7:
					var d:=_out(a*TAU/7)
					var end:=p+d*.118+Vector3.UP*.046
					var side:=d.cross(Vector3.UP)*.041
					_face(p,end+side,end-side,_color("ffbe16",1.,.58))
				_tube(p,p+Vector3.UP*.042,.066,.037,_color("bb540a",.83,.58),5)
			else:
				for a in (2 if far else 4):
					var tone:=("b087ed" if a%2 else "f3bafa") if kind==MINT else ("fc421a" if a%2 else "ef2525")
					_bell(p+Vector3.UP*.067*a+_out(a*2.41)*.056,a*2.41,_r(.089,.14),tone,.63)

func _marker()->void:
	_tube(Vector3.DOWN*.42,Vector3.UP*2.5,.053,.048,_color("74472a"),6)
	for side in [-1.,1.]:
		_facet(Vector3(-.29,1.74,side*.05),Vector3(-.29,2.55,side*.05),Vector3(.29,2.55,side*.05),Vector3(.29,1.74,side*.05),_color("095dbb"))
		for hub in [Vector2(.0,2.34),Vector2(-.096,2.177),Vector2(.096,2.177)]:
			for i in 9:
				var q:=Vector3(hub.x,hub.y,side*.063)
				var a:=TAU*i/9
				var b:=TAU*(i+1)/9
				_face(q,q+Vector3(cos(a),sin(a),0)*.108,q+Vector3(cos(b),sin(b),0)*.108,_color("fff7de"))
		_face(Vector3(-.09,1.92,side*.063),Vector3(.09,1.92,side*.063),Vector3(0,2.25,side*.063),_color("fff7de"))

func make(kind:int,variation:int,distant:bool)->ArrayMesh:
	far=distant
	rng.seed=59325+kind*337+variation*771
	match kind:
		CLINKER,SPATTER:_lava(kind==SPATTER)
		FOLDS:_ribbon()
		SCREE:
			for i in 7:
				var a:=i*2.39
				var size:=_r(.08,.28)
				_stone(_out(a)*_r(.2,.71),Vector3(size,size*_r(.4,1.12),size*.92),a,["493642","4d4753","833e2a","714739","483a42"][i%5],.84,4)
		BRECCIA,SULPHUR:_warm_rock(kind==SULPHUR)
		YUCCA,BLOOM:_yucca(kind==BLOOM)
		HAY,MINT,SUNFLOWER,PENSTEMON:_brush(kind)
		CLUB:_marker()
		SNAG:
			var p:=Vector3(.1,2.,.18)
			_tube(Vector3.DOWN*.85,p,.24,.146,_color("785243"),7)
			_tube(p,Vector3(-.15,4.76,.46),.16,.042,_color("b59267"),7)
			for i in 8:
				var a:=p.lerp(Vector3(-.15,4.76,.46),i*.117)
				_tube(a,a+_out(i*2.39)*_r(.3,.91)+Vector3.UP*.37,.056,.02,_color("917360"))
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=v
	arrays[Mesh.ARRAY_NORMAL]=n
	arrays[Mesh.ARRAY_COLOR]=c
	arrays[Mesh.ARRAY_INDEX]=ii
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh
