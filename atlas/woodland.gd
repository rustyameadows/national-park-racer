extends Node3D
## Staged forest vignettes on the surveyed routes. Individual trunks/logs
## are artistic placements. No signs or inferred visitor infrastructure.
const UP:=Vector3.UP
const X:=Vector3.RIGHT
const Z:=Vector3.BACK
const GOLD:=2.39996323
const TIMBER:=.03
const STONE:=.33
const MOSS:=.55
const LICHEN:=.83
const CAP:=.63
const TASSEL:=.911
const RAIN:=.99
var _rng:=RandomNumberGenerator.new()
var _mat:=ShaderMaterial.new()
var _v:=PackedVector3Array()
var _n:=PackedVector3Array()
var _color:=PackedColorArray()
var _uv:=PackedVector2Array()
var _indices:=PackedInt32Array()
var _ribbon:RefCounted
var _pose:=Transform3D.IDENTITY

var _ground:RefCounted

func build(route:RefCounted,grain:ImageTexture,trail:RefCounted=null)->void:
	if trail:_ground=trail.ground
	_ribbon=route
	_rng.seed=811005
	_mat.shader=preload("woodland.gdshader")
	_mat.set_shader_parameter("grain",grain)
	_mat.set_shader_parameter("mossy",route.code=="OLYM")
	if route.code=="OLYM":_mat.set_shader_parameter("hanging",preload("grove_foliage.gd").new().texture())
	match route.code:
		"OLYM":_rain_forest()
		"REDW":_old_growth()
		"GRSM":_ownby()
	if route.code in ["OLYM","REDW"]:_root_banks()

func animate(t:float)->void:
	if _ribbon!=null and _ribbon.code=="OLYM":_mat.set_shader_parameter("sec",t)

func climate(snow:float,wet:float,night:bool,_mode:String)->void:
	_mat.set_shader_parameter("snow",snow)
	_mat.set_shader_parameter("wet",wet)
	_mat.set_shader_parameter("night",1. if night else .0)

func _rngf(a:float,b:float)->float:return _rng.randf_range(a,b)
func _ray(a:float)->Vector3:return Vector3(cos(a),.0,sin(a))

func _add(p:Vector3,n:Vector3,c:Color,shade:float,material:float,st:=Vector2.ZERO)->void:
	_v.append(p)
	_n.append(n.normalized())
	_color.append(Color(c.r*shade,c.g*shade,c.b*shade,material))
	_uv.append(st)

func _face(i:int,j:int,k:int)->void:
	_indices.append(i)
	_indices.append(j)
	_indices.append(k)

func _join(count:int)->void:
	var i:=_v.size()-count*2
	for j in count:
		var a:=i+j
		var b:=i+(j+1)%count
		_face(a,b,a+count)
		_face(b,b+count,a+count)

func _mesh()->ArrayMesh:
	var data:=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=_v
	data[Mesh.ARRAY_NORMAL]=_n
	data[Mesh.ARRAY_COLOR]=_color
	data[Mesh.ARRAY_TEX_UV]=_uv
	data[Mesh.ARRAY_INDEX]=_indices
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	_v.clear()
	_n.clear()
	_color.clear()
	_uv.clear()
	_indices.clear()
	return mesh

func _end(label:String)->void:
	var mesh:=_mesh()
	var item:=MeshInstance3D.new()
	item.name=label
	item.mesh=mesh
	item.material_override=_mat
	item.transform=_pose
	item.visibility_range_end=425.
	add_child(item)
	_pose=Transform3D.IDENTITY

func _tube(points:Array,radii:Array,paint:Color,sides:=9,channel:=TIMBER,cut:=.046)->void:
	var a:=Vector3.ZERO
	var l:=.0
	var phase:=_rngf(0.,TAU)
	for j in points.size():
		var p:Vector3=points[j]
		var axis:Vector3=(points[mini(points.size()-1,j+1)]-points[maxi(0,j-1)]).normalized()
		if j==0:a=axis.cross(X if absf(axis.y)>.91 else UP).normalized()
		else:
			a=(a-axis*a.dot(axis)).normalized()
			l+=p.distance_to(points[j-1])
		var b:=axis.cross(a)
		var radius:float=radii[j]
		for k in sides:
			var angle:=TAU*k/sides
			var groove:=sin(angle*7.32+phase+l*.069)+.62*cos(angle*3.38-phase*.8)
			var normal:=a*cos(angle)+b*sin(angle)
			var point:=p+normal*radius*(1.+cut*(groove+_rngf(-.3,.34)))
			var shade:=.965+normal.y*.16+groove*.112+_rngf(-.06,.06)
			var tex:=Vector2(angle*radius,l)
			if channel==LICHEN:tex.y=l*.45
			_add(point,normal,paint,shade,channel,tex)
		if j>0:_join(sides)

func _mound(p:Vector3,x:Vector3,y:Vector3,z:Vector3,col:Color,mat:=MOSS,count:=8,st:=Vector2.ZERO)->void:
	var i:=_v.size()
	var domed:=mat==CAP or (mat==MOSS and count>=8)
	_add(p-y*.69,-y,col,.66,mat,st)
	_add(p+y,y,col,1.12,mat,st)
	for k in count:
		var angle:=TAU*k/count
		var f:=x*cos(angle)+z*sin(angle)
		_add(p+f*_rngf(.84,1.13)+y*_rngf(-.12,.27),f.normalized()+y.normalized()*.39,col,_rngf(.88,1.11),mat,st)
		var a:=i+2+k
		var b:=i+2+(k+1)%count
		_face(i,a,b)
		if not domed:_face(i+1,b,a)
	if domed:
		# Raised shoulders catch a broad sheen on wet caps and soften the
		# moss pads where they gather along the spine of the arch.
		for k in count:
			var a:=i+2+k
			var b:=i+2+(k+1)%count
			var f:=_v[a].lerp(_v[b],.19)-p
			var rise:=.66 if mat==CAP else .61+.125*sin(k*4.2)
			var normal:=f.normalized()*.739+y.normalized()
			_add(p+f*.786+y*rise,normal,col,1.07+.079*cos(k*2.871),mat,st)
			_face(i+1,b+count,a+count)
		_join(count)

func _shelf(p:Vector3,d:Vector3,size:float)->void:
	var x:=d*size
	var z:=d.cross(UP)*size*1.34
	var h:=UP*size*.24
	var a:=p+x*.56
	_mound(a,x,h,z,Color("edc595"),STONE,12)
	_mound(a+h*.42,x*.91,h*.9,z*.91,Color("bf6a35"),STONE,11)
	_mound(a+h*.82,x*.67,h*.72,z*.69,Color("914521"),STONE,10)

func _trunk(p:Vector3,w:float,red:bool)->void:
	var color:=Color("954222") if red else Color("78482b")
	var height:=maxf(13.,w*6.)
	var points:=[p-UP*1.45,p+UP*.26,p+UP*1.88,p+UP*4.63,p+UP*7.24,p+UP*height]
	_tube(points,[w*1.29,w*1.31,w*1.13,w,w*.85,w*.43],color,23,TIMBER,.09)
	for j in 18:
		var side:=_ray(j*GOLD)
		var q:=side.cross(UP)
		var a:=p+side*w*.57+UP*_rngf(3.,7.)
		var b:=p+side*w*1.06+UP*_rngf(.98,2.8)
		var c:=p+side*w*_rngf(1.34,1.64)+UP*.57+q*_rngf(-.48,.48)
		var d:=p+side*w*1.86-UP*1.13+q*_rngf(-.98,.98)
		_tube([a,b,c,d],[.34,.49,.43,.06],color*_rngf(.72,1.23),7)
		if j%3==0:_mound(c+UP*.28,side*.67,UP*.31,q*.76,Color("75822e"))
	for j in 46:
		var d:=_ray(j*GOLD)
		var t:=_rngf(.28,8.3)
		var r:=w*(1.22-.049*t)
		var hub:=p+d*r+UP*t
		var tex:=color*_rngf(.56,1.24)
		_tube([hub-d*.38,hub+UP*.74,hub+UP*2.34-d*.41],[.178,.139,.027],tex,5)
		if j%7==1:
			for k in 4:_shelf(hub+UP*k*.22+d.cross(UP)*sin(k)*.27,d,_rngf(.19,.57))
		if j%6==2:
			_mound(hub,d.cross(UP)*.61,UP*_rngf(.44,.96),d*.67,color*_rngf(.74,1.04),STONE,12)

func _fronds(p:Vector3,size:float)->void:
	for j in 6:
		var d:=_ray(j*GOLD)
		var s:=d.cross(UP)
		var a:=p
		var light:=Color("a5c046").lerp(Color("498327"),_rngf(.12,.89))
		for k in 6:
			var f:=(k+1.)/6.
			var b:=p+size*(d*f+UP*(f*1.62-f*f*1.33))
			_tube([a,b],[.018*size,.013*size],light,3,MOSS)
			for sign_side:float in [-1.,1.]:
				var delta:=(d*.113+s*(.29-f*.19)*sign_side+UP*.038)*size
				_mound(a+delta*.5,delta*.68,UP*.032*size,(b-a)*.47,light,MOSS,4)
			a=b

# Shredded tips grow from a solid whorl. Two different planes let the
# tassels cast thin shadows between the heavier strands from either side.
func _fringe(p:Vector3,lean:Vector3,width:Vector3,hue:Color)->void:
	var a:=_v.size()
	var n:=width.cross(lean).normalized()
	_add(p-width,n,hue,.76,TASSEL,Vector2(.01,.99))
	_add(p+width,n,hue,.84,TASSEL,Vector2(.49,.99))
	_add(p+width*.84+lean,n+UP*.22,hue,1.21,TASSEL,Vector2(.49,.508))
	_add(p-width*.83+lean,n+UP*.27,hue,1.11,TASSEL,Vector2(.01,.508))
	_face(a,a+1,a+2)
	_face(a+2,a+3,a)

func _curtain(p:Vector3,length:float,width:float)->void:
	var shade:=Color("728027").lerp(Color("deb43b"),_rngf(.075,.89))
	for i in 3:
		var ray:=_ray(i*GOLD+p.x)
		var curtain:=ray*(.14+i*.064)-UP*(.67+i*.188)*length
		_fringe(p+UP*.17+ray*width*.21,curtain,ray.cross(UP)*width*1.14,shade)
	for j in 6:
		var base:=p+_ray(j*GOLD)*_rngf(.0,width)
		var fall:=length*(1. if j==0 else _rngf(.35,.92))
		var mid:=base-UP*fall*.48+_ray(j)*.104
		var tip:=base-UP*fall+_ray(j+1.)*.112
		var w:=_rngf(.043,.118)
		_tube([base,base.lerp(mid,.47)+Z*w,mid,tip],[w*1.13,w,w*.82,.009],shade*_rngf(.88,1.23),4,LICHEN)
		for k in 5:
			var unit:=_rngf(.0,.88)
			var a:=base.lerp(tip,unit)
			var side:=_ray(k*GOLD+j)
			_tube([a,a+side*.071-UP*.103,a+side*.083-UP*_rngf(.19,.41)],[.046,.039,.002],shade,3,LICHEN)
		if j==0:
			var cycle:=Vector2(16.,_rngf(.0,1.))
			_mound(tip,X*.024,UP*.061,Z*.024,Color.WHITE,RAIN,5,cycle)

func _rain_forest()->void:
	# Twin boles at actual sampled canopy anchors, far side of the uphill
	# bend. The high bowed limb joins the two trees above the race ribbon.
	var a:=Vector3(-89.27,9.56,-220.29)
	var b:=Vector3(-67.98,9.88,-236.32)
	_trunk(a,2.42,false)
	_trunk(b,1.77,false)
	var across:=(b-a).normalized()
	var side:=across.cross(UP)
	var path:=[]
	var radii:=[]
	for i in 17:
		var f:=i/16.
		var p:=a.lerp(b,f)
		p.y+=6.23+f*1.71+sin(f*PI)*2.89+.21*sin(f*13.)
		p+=side*(.46*sin(f*8.)+1.62*sin(f*PI))
		path.append(p)
		radii.append(1.41-.71*f+.12*sin(19.*f))
	_tube(path,radii,Color("8b4829"),19,TIMBER,.095)
	for j in 13:
		var angle:=j*TAU/13.
		var twig:=[]
		var scales:=[]
		for i in path.size():
			var tilt:=angle+.29*sin(i*.64)
			twig.append(path[i]+(UP*sin(tilt)+side*cos(tilt))*radii[i]*.978)
			scales.append(_rngf(.073,.206))
		_tube(twig,scales,Color("9b5830")*_rngf(.57,1.07),5)
	for i in 76:
		var f:=_rngf(.12,15.78)
		var k:=floori(f)
		var center:Vector3=path[k].lerp(path[k+1],f-k)
		var r:float=radii[k]
		var p:=center+side*_rngf(-.58,.58)*r+UP*r*.86
		var moss:=Color("667c24").lerp(Color("b5b938"),_rngf(.0,.72))
		_mound(p,across*_rngf(.54,1.25),UP*_rngf(.31,.69),side*_rngf(.61,1.12),moss,MOSS,10)
		var sprout:=p+side*.39+UP*.287
		_fringe(sprout,side*.27+UP*(.44+.127*cos(f)),across*.57,moss)
		if i%7==0:_fronds(p+UP*.29,_rngf(.64,1.25))
		if i%2==0:
			var rim:=center+side*r*.94+UP*.36
			_mound(rim,across*.83,UP*.70,side*.63,moss)
			var length:=_rngf(.84,3.47)
			if f<3. or f>13.:length=_rngf(2.6,4.4)
			_curtain(rim,length,_rngf(.22,.56))
		if i%8==0:
			for j in 4:_shelf(center+side*r*.86+across*j*.37-UP*.26,side,_rngf(.23,.45))
	for j in 5:
		var p:Vector3=path[2+j*3]
		var d:Vector3=side*(1. if j%2 else -1.)
		_tube([p,p+d*1.62+UP*1.1,p+d*2.8+UP*1.73,p+d*3.1+UP*2.72],[.539,.317,.186,.041],Color("653722"),9)
		var shoot:=p+d*2.91+UP*2.04
		_fringe(shoot,-UP*.69+d*.29,across*.47,Color("a7ad41"))
		_fringe(shoot,UP*.49+d*.26,across*.61,Color("c3ca58"))
		_curtain(p+d*1.96+UP*1.26,2.49,.27)
	for i in 97:
		var f:=_rngf(.12,15.83)
		var k:=floori(f)
		var center:Vector3=path[k].lerp(path[k+1],f-k)
		var origin:Vector3=center+side*_rngf(-.1,.93)+UP*(radii[k]+.221)
		for j in 5:
			var d:=_ray(j*GOLD+i)
			var p:=origin+d*_rngf(.12,.43)+UP*_rngf(.169,.64)
			_tube([origin,p],[.046,.006],Color("b2b43e")*_rngf(.72,1.07),3,MOSS)
	# The approach sees the leading shoulder of the log in silhouette.
	# Give it an irregular shelf of old bark and new growth, with fine
	# fringes lying against the wood between the longer curtains.
	for j in 51:
		var f:=_rngf(.4,15.6)
		var k:=floori(f)
		var core:Vector3=path[k].lerp(path[k+1],f-k)
		var angle:=_rngf(-.66,.94)
		var n:=side*cos(angle)+UP*sin(angle)
		var p:Vector3=core+n*radii[k]*1.012
		var hue:=Color("597c29").lerp(Color("ddc74f"),_rngf(.03,.79))
		if j%5==0:
			for t in 3:_shelf(p+across*t*.163+UP*(.24*t),side,_rngf(.23,.44))
		else:
			_mound(p,across*.43,UP*.31,side*.27,hue)
			_fringe(p+side*.19+UP*.14,-UP*_rngf(.52,1.31)+side*.23,across*.49,hue)
		if j%6==0:_fronds(p+UP*.21,.76)
	_end("Rain arch")
	_nurse_log(258.,-1.,.91,14.,true)
	_nurse_log(1170.,1.,1.16,17.,true)
	_nurse_log(1402.,-1.,1.08,13.,true)

func _bank(d:float,side:float,offset:float)->Vector3:
	var projected:Vector3=_ribbon.point(d,side*offset)
	if _ground:return _ground.plant(projected)
	var near:=1.e6
	var anchors:PackedFloat32Array=_ribbon.edge_data
	for i in range(0,anchors.size(),8):
		var dx:=anchors[i]-projected.x
		var dz:=anchors[i+2]-projected.z
		var dd:=dx*dx+dz*dz
		if dd<near:
			near=dd
			projected.y=anchors[i+1]
	return projected

func _nurse_log(d:float,sign_side:float,r:float,span:float,mossy:bool)->void:
	var a:=_bank(d,sign_side,8.4+r)+UP*r*.73
	var b:=_bank(d+span,sign_side,13.+r)+UP*r*.61
	# Steep Redwood ridge cuts intersect the top of one bank and the
	# bottom of the next. Seat these two logs on the graded terrain mesh.
	var sag:=.0
	if _ribbon.code=="REDW":
		if d==1473.:
			a.y=3.27
			b.y=5.43
			sag=1.62
		if d==1740.:
			a.y=4.41
			b.y=1.46
			sag=-.283
	var direction:=(b-a).normalized()
	var side:=direction.cross(UP).normalized()
	var surface:=Color("673821") if mossy else Color("914225")
	var path:=[]
	var scale:=[]
	for j in 12:
		var p:=a.lerp(b,j/11.)+UP*(sin(j*.57)*.137-sag*sin(PI*j/11.))
		path.append(p)
		scale.append(r*_rngf(.88,1.02)*(1.-.015*j))
	if _ground:
		for i in 11:_ground.beam(path[i],path[i+1],scale[i]*.9)
	_tube(path,scale,surface,22,TIMBER,.053)
	# Tight alternating growth rings at the exposed heartwood.
	for i in 13:
		var radius:=r*.98*(1.-i/13.)
		var col:=Color("bb7139") if i%2 else Color("e7a057")
		if i==0:col=Color("66341f")
		_mound(a-direction*(.057+i*.016),side*radius,-direction*.017,UP*radius,col,STONE,28)
	for k in 15:
		var angle:=TAU*k/15.
		var rib:=[]
		var widths:=[]
		for j in 12:
			var radius:float=scale[j]
			rib.append(path[j]+(side*cos(angle)+UP*sin(angle))*radius*.986)
			widths.append(r*_rngf(.048,.124))
		_tube(rib,widths,surface*_rngf(.64,1.21),6)
	for j in 38:
		var f:=_rngf(.043,.96)
		var p:=a.lerp(b,f)-UP*sag*sin(PI*f)
		p+=side*_rngf(-.57,.57)*r+UP*r*.77
		if mossy or j%3==0:
			_mound(p,direction*_rngf(.31,.67),UP*.42,side*.56,Color("768331"))
		if j%9==0:_fronds(p+UP*.28,.72)
		if j%4==0:
			var radial:=side*_rngf(-.41,.41)
			_tube([p-UP*.38,p+UP*.47+radial,p+UP*.93+radial*.86],[.21,.123,.024],surface,6)
	_end("Fallen timber")

# A fallen branch gradually disappears beneath soft, overlapping moss
# cushions. These small carvings grow straight out of the surveyed bank.
# Amber caps are kept in a handful of families rather than spaced evenly.
func _bole(variant:int)->ArrayMesh:
	var length:=_rngf(1.35,2.21)
	var size:=_rngf(.38,.71)
	var sap:=Color("774127")
	var foot:=Vector3(.0,-.139,.0)
	var hump:=foot+UP*size*.81
	var path:=[foot-X*length-UP*.34,foot-X*length*.64+UP*size*.47,
		hump-Z*.087,foot+X*length*.74+UP*size*.14,foot+X*length+Z*.043-UP*.37]
	_tube(path,[.09,size*.69,size*.76,size*.57,.097],sap,8)
	for j in 3:
		var side:=_ray(_rngf(.51,2.57))
		var root:=hump+X*_rngf(-.57,.69)
		_tube([root,root+side*.55-UP*size*.53,root+side*.97-UP*.83],[.22,.138,.029],sap*_rngf(.74,1.16),5)
	for j in 13:
		var p:=hump+X*_rngf(-.89,.86)*length+Z*_rngf(-.409,.39)
		p.y+=size*(.451-absf(p.x/length)*.98)
		var hue:=Color("476426").lerp(Color("b8b545"),_rngf(.02,.79))
		_mound(p,X*_rngf(.33,.72),UP*size*_rngf(.44,.88),Z*_rngf(.29,.58),hue,MOSS,7)
		for leaf in 7:
			var c:=p+UP*size*.51+_ray(GOLD*leaf)*.157
			var out:=_ray(GOLD*leaf+j)
			var tip:=c+out*_rngf(.19,.35)+UP*_rngf(.16,.31)
			var a:=_v.size()
			var w:=out.cross(UP)*.053
			_add(c-w,UP,hue,.68,MOSS)
			_add(c+w,UP,hue,.68,MOSS)
			_add(tip,UP+out*.47,hue,1.63,MOSS)
			_face(a,a+1,a+2)
	if variant<2:
		var sign_side:=1. if variant==0 else -1.
		var here:=hump+X*_rngf(-.57,.39)+Z*sign_side*(size*.53)
		for j in 4:
			var stem:=here+X*(j-1.5)*.28+Z*sign_side*_rngf(.03,.21)
			var scale:=_rngf(.76,1.42)
			var p:=stem+UP*scale*_rngf(.45,.706)+X*.081*cos(j*GOLD)
			_tube([stem-UP*.28,p],[.065*scale,.041*scale],Color("efcd86"),6,STONE)
			_mound(p,X*.186*scale,UP*.068*scale,Z*.191*scale,Color("ffdba5"),STONE,9)
			_mound(p+UP*.04,X*.202*scale,UP*.123*scale,Z*.20*scale,Color("e6601b"),CAP,9)
	return _mesh()

func _root_banks()->void:
	var anchors:PackedFloat32Array=_ribbon.edge_data
	var count:=4
	var variants:Array[ArrayMesh]=[]
	for j in count:variants.append(_bole(j))
	var groups:Dictionary={}
	for k in range(0,anchors.size(),8):
		var d:=anchors[k+3]
		if d<8.4 or d>13.82:continue
		var p:=Vector3(anchors[k],anchors[k+1],anchors[k+2])
		var thick:=.302+.186*sin(p.x*.29+p.z*.14)
		var in_arch:bool=_ribbon.code=="OLYM" and p.distance_squared_to(Vector3(-76.,10.,-224.))<1400.
		if anchors[k+6]>(.61 if in_arch else thick):continue
		var id:=_rng.randi_range(0,count-1)
		if (id<2 and anchors[k+7]>.37):id+=2
		var key:=Vector3i(floori(p.x/116.),floori(p.z/116.),id)
		var scale:=minf((d-6.54)*.393,_rngf(.72,1.56))
		var size:=Vector3(scale,scale*_rngf(.79,1.22),scale)
		var basis:=Basis(UP,_rngf(.0,TAU)).scaled(size)
		if _ground:
			p=_ground.plant(p)
			var mid:=p+UP*scale*.26
			_ground.beam(mid-basis.x*.95,mid+basis.x*.95,.33*scale)
		if not groups.has(key):groups[key]=[]
		groups[key].append(Transform3D(basis,p))
	for key:Vector3i in groups:
		var batch:=MultiMesh.new()
		batch.transform_format=MultiMesh.TRANSFORM_3D
		batch.mesh=variants[key.z]
		batch.instance_count=groups[key].size()
		for j in batch.instance_count:batch.set_instance_transform(j,groups[key][j])
		var bank:=MultiMeshInstance3D.new()
		bank.multimesh=batch
		bank.material_override=_mat
		bank.visibility_range_end=153.
		add_child(bank)

func _old_growth()->void:
	var a:=Vector3(-242.04,-1.08,-105.49)
	var b:=Vector3(-266.8,-1.96,-98.28)
	_trunk(a,2.42,true)
	_trunk(b,3.81,true)
	_trunk(Vector3(-238.08,.78,-102.85),2.62,true)
	for k in 16:
		var q:=_ray(GOLD*k)
		var dir:=q.cross(UP)
		var p:=b+q*3.97+UP*_rngf(1.08,4.13)
		_mound(p,dir*_rngf(.74,1.72),UP*_rngf(.59,1.49),q*.94,Color("76351e"),STONE,17)
		for j in 12:
			var n:=_ray(GOLD*j)
			var at:=p+dir*n.x*.83+UP*n.z*.86+q*.46
			_mound(at,dir*.51,UP*.51,q*.61,Color("8e412a")*_rngf(.72,1.12),STONE,9)
		if k%2==1:_fronds(p+UP*.94+q*.48,1.01)
	_end("Old growth")
	_nurse_log(244.,-1.,1.21,13.,false)
	_nurse_log(835.,1.,1.52,23.,false)
	_nurse_log(1473.,1.,1.63,21.,false)
	_nurse_log(1740.,-1.,1.97,15.,false)

func _block(center:Vector3,width:Vector3,paint:Color,material:=TIMBER,orientation:=Basis.IDENTITY)->void:
	# Six boards share the same grain direction. End faces catch the light.
	for normal:Vector3 in [X,-X,UP,-UP,Z,-Z]:
		var base:=_v.size()
		var u:=X if normal.x==.0 else Z
		var v:=normal.cross(u)
		for s:Vector2 in [Vector2(-1.,-1.),Vector2(-1.,1.),Vector2(1.,1.),Vector2(1.,-1.)]:
			var q:Vector3=(normal+u*s.x+v*s.y)*width*.5
			var st:=Vector2(q.y+q.z,q.x)
			if width.y>width.x:st=Vector2(q.x+q.z,q.y)
			elif width.z>width.x:st=Vector2(q.x+q.y,q.z)
			_add(center+orientation*q,orientation*normal,paint,.92+.13*normal.y+.03*s.x,material,st+Vector2(center.y,center.z))
		_face(base,base+1,base+2)
		_face(base+2,base+3,base)

func _roof(a:Vector3,b:Vector3,span:float,rows:int)->void:
	var slope:=(b-a).normalized()
	var up:=slope.cross(X)
	if up.y<.0:up=-up
	var rotation:=Basis(X,up,X.cross(up))
	var len:=a.distance_to(b)
	_block(a.lerp(b,.5),Vector3(span,.172,len),Color("46342b"),TIMBER,rotation)
	for j in rows:
		var count:=28 if j%2 else 27
		var span_x:=span/count
		for k in count:
			var center:=a.lerp(b,(j+.5)/rows)
			center+=X*((k+.5)*span_x-span*.5)+up*(.17-j*.008)
			var paint:=Color("805638").lerp(Color("4a4039"),_rngf(.0,1.))
			var scale:=Vector3(span_x*.964,.105,len/rows*_rngf(1.11,1.36))
			_block(center,scale,paint*_rngf(.94,1.24),TIMBER,rotation)
	_block(b,Vector3(span,.229,.193),Color("643a25"))

func _ownby()->void:
	# Ownby cabin, approximated trail pin 35.684615,-83.545258.
	# NPS National Register nomination 76000167 section 7 gives the
	# 19'6" × 17'8" log walls, four-foot porch and north chimney.
	# One surveyed metre corresponds to 1.65 game units.
	_pose=Transform3D(Basis(UP,PI*.5),Vector3(-416.401,-1.23,207.863))
	var width:=9.807
	var depth:=8.885
	var hw:=width*.5
	var hd:=depth*.5
	var wood:=Color("916142")
	var stone:=Color("7e6451")
	var edge:=Color("553624")
	_block(UP*.043,Vector3(width,1.12,depth),stone,STONE)
	for j in 11:
		var y:=.79+j*.401
		var light:=_rngf(.83,1.26)
		for s:float in [-1.,1.]:
			var rim:=.18 if j%2==0 else .41
			var z:=s*hd
			_block(Vector3(.0,y,z),Vector3(width+rim,.381,.392),wood*light)
			_block(Vector3(.0,y-.196,z),Vector3(width+.1,.052,.337),Color("bc946d"))
			_block(Vector3(s*hw,y,.0),Vector3(.374,.394,depth+.61-rim),wood*_rngf(.89,1.18))
			_block(Vector3(s*hw,y+.20,.0),Vector3(.335,.049,depth+.11),Color("c19a72"))
	for j in 9:
		var span:=depth*(1.-(j+.31)/9.)
		for s:float in [-1.,1.]:
			_block(Vector3(hw*s,5.167+j*.28,.0),Vector3(.237,.261,span),wood*_rngf(.71,1.24))
	# Solid interior darkness tucked behind door and window trim.
	for s:float in [-1.,1.]:
		var dz:=s*(hd+.209)
		_block(Vector3(.0,2.167,dz),Vector3(1.51,3.09,.089),Color("291c16"))
		for off:float in [-.823,.823]:
			_block(Vector3(off,2.184,dz+s*.075),Vector3(.159,3.17,.187),edge)
		_block(Vector3(.0,3.79,dz),Vector3(1.912,.21,.24),wood)
		var wx:=s*(hw+.265)
		var wz:=2.39 if s>0. else .0
		_block(Vector3(wx,2.54,wz),Vector3(.1,1.48,1.43),Color("211713"))
		for off:float in [-.81,.81]:
			_block(Vector3(wx,2.54,wz+off),Vector3(.18,1.76,.169),edge)
			_block(Vector3(wx,2.54+off,wz),Vector3(.312,.16,1.96),wood)
	# Wide, slightly sagging porch, four posts and two split log steps.
	for j in 8:_block(Vector3(.0,.578,hd+.101+j*.27),Vector3(width,.157,.259),wood*_rngf(.79,1.08))
	_block(Vector3(.0,.373,hd+1.997),Vector3(width,.39,.31),edge)
	for j in 4:
		var x:=lerpf(-4.73,4.73,j/3.)
		_block(Vector3(x,.0,hd+1.92),Vector3(.51,.681,.46),stone,STONE)
		_tube([Vector3(x,.59,hd+1.92),Vector3(x+.057,2.18,hd+1.94),Vector3(x,3.83,hd+1.91)],[.161,.141,.128],wood,9)
	for j in 2:
		_block(Vector3(.0,.367-j*.278,hd+2.299+.541*j),Vector3(3.214-j*.172,.282,.587),wood)
	_roof(Vector3(.0,7.67,.0),Vector3(.0,4.91,-hd-.53),width+1.02,12)
	_roof(Vector3(.0,7.67,.0),Vector3(.0,4.91,hd+.53),width+1.02,12)
	_roof(Vector3(.0,4.69,hd+.11),Vector3(.0,3.68,hd+2.57),width+.69,6)
	_block(Vector3(.0,7.81,.0),Vector3(width+1.19,.247,.329),Color("5c3a23"))
	# Irregular limestone chimney tapering from the firebox into a flue.
	for j in 27:
		var w:=lerpf(3.69,1.376,smoothstep(5.,15.,j))
		var y:=j*.339-.15
		var rows:=maxi(2,roundi(w/.61))
		_block(Vector3(hw+.54,y,.0),Vector3(1.346,.372,w*.93),Color("673e2a"),STONE)
		for k in rows:
			var z:=((k+.5)/rows-.5)*w
			var gravel:=stone.lerp(Color("aa9a82"),_rngf(.0,.73))
			_block(Vector3(hw+.618,y,z),Vector3(_rngf(1.37,1.62),_rngf(.287,.338),w/rows*.974),gravel*_rngf(.79,1.12),STONE,Basis(X,_rngf(-.044,.044)))
	_end("Ownby")
