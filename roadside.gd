extends Node3D
## Hidden Valley. Distances for the exposed rims and switchbacks are stations
## on the NPS trace. The packed tread, low retaining walls and split rails
## share the actual banked frame of the race line.

const Verges:=preload("res://verges.gd")
var _verges:Verges
const DIM := 6.42
const AXES := [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
const FLAGS := ["ffb631","eb4a27","ffe6ae","168b88"]
var tread:=preload("tread.gd").new()
var _route:RefCounted
var _length:float
var _left_exposure:Array[Vector2]=[]
var _right_exposure:Array[Vector2]=[]
var _folds:Array[Vector2]=[]
var _streamers:=PackedFloat32Array()
var _wood:=ShaderMaterial.new()
var _cork:=ShaderMaterial.new()
var _cloth:=ShaderMaterial.new()
var _flags:=SurfaceTool.new()
var _rng:=RandomNumberGenerator.new()
var _p:=PackedVector3Array()
var _n:=PackedVector3Array()
var _uv:=PackedVector2Array()
var _tint:=PackedColorArray()
var _idx:=PackedInt32Array()
var _cube:=PackedVector3Array()
var _inset:=PackedVector3Array()
var _norm:=PackedVector3Array()
var _faces:=PackedInt32Array()


func build(route:RefCounted, grain:ImageTexture, _carved:bool) -> void:
	_route=route
	_length=route.length
	_rng.seed=92473
	_materials(grain)
	_cork.set_shader_parameter("mojave",true)
	_chamfer_template()
	_flags.begin(Mesh.PRIMITIVE_TRIANGLES)
	for span:Vector2 in [Vector2(78,136),Vector2(277,346),Vector2(720,780),Vector2(1114,1183)]:
		_left_exposure.append(_stations(span))
	for span:Vector2 in [Vector2(190,255),Vector2(580,628),Vector2(796,855),Vector2(914,972),Vector2(1212,1280)]:
		_right_exposure.append(_stations(span))
	_folds.append(_stations(Vector2(581,625)))
	for f:float in _route.supplies():
		_streamers.append(_length*f)
	_ground()
	_extra(1)
	_extra(2)
	_reflectors()
	_directions()
	for station in _streamers:
		_bunting(station)
	_flush("Bunting supports",_wood)
	_gate()
	_flush("Hidden Valley • start and finish",_wood)
	var flags:=MeshInstance3D.new()
	flags.name="Travelling pennants"
	flags.mesh=_flags.commit()
	flags.material_override=_cloth
	add_child(flags)


func animate(t:float) -> void:
	_cloth.set_shader_parameter("sec",t)


# One shared material for all rigid roadside details. The per-vertex code in
# COLOR.a is constant across each face. UV distances are in local metres.
const WALL:=.25
const BLOCK:=.52
const ENAMEL:=.65
const STEEL:=.74
const HEMP:=.8
const BRASS:=.88
const PAINT:=.95
const RINGS:=.978
const WOOD:=1.


func _tile(file:String,size:int,format:Image.Format)->ImageTexture:
	var bytes:=FileAccess.get_file_as_bytes(file)
	var data:=bytes.decompress(size*size*(4 if format==Image.FORMAT_RGBA8 else 1),FileAccess.COMPRESSION_DEFLATE)
	var img:=Image.create_from_data(size,size,false,format,data)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _materials(grain:ImageTexture) -> void:
	_cork.shader=preload("road.gdshader")
	_cork.set_shader_parameter("pattern",grain)
	_cork.set_shader_parameter("cork",preload("cork.png"))
	_cork.set_shader_parameter("length_m",_length)
	var plank:=Shader.new()
	plank.code="""
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D pattern: repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D grit: repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D timber: repeat_enable, filter_linear_mipmap_anisotropic;
// Derive the material relief directly on the bevels, too. Sparse slivers at
// grazing angles must not generate an infinite gradient or a bright flash.
vec3 relief(vec3 p,vec3 n,float h) {
	vec3 a=dFdx(p),b=dFdy(p);
	vec3 u=cross(b,n),v=cross(n,a);
	float area=dot(a,u);
	vec3 slope=(dFdx(h)*u+dFdy(h)*v)*sign(area)/max(abs(area),.0000001);
	return normalize(n-slope*inversesqrt(1.+2.9*dot(slope,slope)));
}
void fragment(){
	float code=COLOR.a;
	vec2 uv=UV;
	float t=texture(pattern,uv*vec2(.143,.055)).r;
	float lines=texture(pattern,uv*vec2(.85,.12)+.24*t).r;
	float chips=texture(grit,uv*.9).r;
	vec4 grain=texture(timber,uv/vec2(1.28,3.20));
	vec3 base=clamp(COLOR.rgb,vec3(.001),vec3(1.));
	float spec=.26;
	float rough=.74;
	float h=0.;
	vec3 emit=vec3(0.);
	float metal=0.;
	if(code<.45) {
		// Staggered dry-stone courses. Coping blocks are geometry.
		float row=uv.y*1.96+.135*(chips-.5)+.119*(t-.5);
		float u=uv.x*.863+floor(row)*.477+.04*lines;
		vec2 joints=abs(fract(vec2(u,row))-.5);
		float key=dot(floor(vec2(u,row)),vec2(1.49,7.1));
		float block=fract(sin(key)*884.7);
		float bevel=max(joints.x,joints.y);
		float seam=smoothstep(.428,.495,bevel);
		base=mix(vec3(.603,.299,.166),vec3(.901,.611,.378),block);
		base*=.89+.12*t+.17*chips-.22*uv.y/3.4;
		base*=1.-.46*seam+.12*smoothstep(.33,.427,bevel);
		spec=.11;
		h=(chips-seam)*.018;
	}else if(code<.59){
		base*=.68+.34*t+.24*chips+.11*lines;
		h=.011*chips+.014*lines;
		rough=.85;
	}else if(code<.69){
		base*=.886+.19*lines+.057*chips;
		emit=vec3(base.b>base.r ? 2.4 : .44);
		rough=.34;
	}else if(code<.77 || (code>.84 && code<.91)){
		float oxide=smoothstep(.56,.79,.42*chips+.58*lines);
		base=mix(base,vec3(.48,.292,.165),oxide*.54);
		base*=.84+.19*lines+.09*grain.r;
		spec=.45;
		metal=.8-.28*oxide;
		rough=.25+.14*grain.g+.29*oxide;
		h=.00074*grain.b;
	}else if(code<.84){
		float lay=sin(uv.y*244.+uv.x*18.85);
		base*=.88+.13*lay+.26*chips;
		h=.0006*lay;
	}else{
		bool paint=code<.962;
		bool end=code>.962&&code<.989;
		// The board ends have their own local growth centre. Reduce the
		// highest frequency pattern before it reaches the Nyquist limit.
		float radius=length(uv)+.014*(lines-.5)+.004*(chips-.5);
		float visibility=1.-smoothstep(.001,.008,fwidth(radius));
		float ring=cos(557.*radius+2.44*t)*visibility;
		float luma=.23+1.55*grain.r;
		if(end)luma=.72+.33*grain.r+.122*ring-.149*max(-ring,0.);
		float peel=paint?grain.a:0.;
		base=mix(base,vec3(.756,.503,.288),peel*.87);
		base*=sqrt(max(.023,luma))*(.91+.125*t+.067*lines);
		rough=grain.g-(paint?.15:0.)+.12*peel;
		h=.0045*grain.b-.00086*peel+(end?.00052*ring:0.);
	}
	NORMAL=relief(VERTEX,normalize(NORMAL),h);
	ALBEDO=pow(clamp(base,vec3(0.),vec3(1.)),vec3(2.2));
	EMISSION=ALBEDO*emit;
	METALLIC=metal;
	ROUGHNESS=clamp(rough,.21,.97);
	SPECULAR=spec;
}
"""
	_wood.shader=plank
	_wood.set_shader_parameter("pattern",grain)
	_wood.set_shader_parameter("grit",preload("cork.png"))
	_wood.set_shader_parameter("timber",_tile("res://timber.dat",2048,Image.FORMAT_RGBA8))
	var wool:=Shader.new()
	wool.code="""
shader_type spatial;
render_mode cull_disabled;
uniform float sec;
uniform sampler2D felt : repeat_enable, filter_linear_mipmap_anisotropic;
void vertex() {
	vec3 gust=vec3(.082*cos(sec*11.-VERTEX.z*3.9),.021*sin(sec*9.+VERTEX.x*4.),.11*sin(sec*8.-VERTEX.x*3.)-.17);
	VERTEX.xyz+=gust*UV.y;
}
void fragment() {
	float nap=texture(felt,UV*vec2(2.74,3.38)).r;
	float edge=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),2.);
	vec3 ink=clamp(COLOR.rgb,vec3(0.),vec3(1.));
	vec3 a=dFdx(VERTEX),b=dFdy(VERTEX);
	vec3 u=cross(b,NORMAL),v=cross(NORMAL,a);
	float area=dot(a,u);
	vec3 slope=(dFdx(nap)*u+dFdy(nap)*v)*.00062*sign(area)/max(abs(area),.00000001);
	NORMAL=normalize(NORMAL-slope*inversesqrt(1.+2.9*dot(slope,slope)));
	ALBEDO=pow(ink,vec3(2.2))*(.531+.92*nap)+edge*vec3(.083,.066,.042);
	// Warm light carried through the wool. The pile catches grazing light.
	EMISSION=ALBEDO*vec3(.25,.23,.21);
	SPECULAR=.067;
	ROUGHNESS=.94;
	RIM=.366;
	RIM_TINT=.76;
}
"""
	_cloth.shader=wool
	_cloth.set_shader_parameter("felt",_tile("res://felt.dat",1024,Image.FORMAT_L8))


func _flush(label:String,material:ShaderMaterial) -> void:
	if _p.is_empty():return
	var data:=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=_p
	data[Mesh.ARRAY_NORMAL]=_n
	data[Mesh.ARRAY_COLOR]=_tint
	data[Mesh.ARRAY_TEX_UV]=_uv
	data[Mesh.ARRAY_INDEX]=_idx
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	var element:=MeshInstance3D.new()
	element.mesh=mesh
	element.material_override=material
	element.name=label
	if material==_cork:
		element.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tread.index_strip(_p,_idx)
	add_child(element)
	_p.clear()
	_n.clear()
	_uv.clear()
	_tint.clear()
	_idx.clear()


func _vertex(p:Vector3,n:Vector3,ink:Color,uv:Vector2) -> void:
	_p.append(p)
	_n.append(n)
	_tint.append(ink)
	_uv.append(uv)


func _pair(a:int,b:int,c:int,e:int) -> void:
	_idx.append(a)
	_idx.append(b)
	_idx.append(c)
	_idx.append(c)
	_idx.append(b)
	_idx.append(e)


# A 24-vertex beveled box template. A corner has three samples, one on each
# face. Its 12 edge strips, 8 corner triangles and 6 faces share those vertices.
func _chamfer_template() -> void:
	for code in 8:
		var corner:=Vector3(1 if code&1 else -1,1 if code&2 else -1,1 if code&4 else -1)
		for k in 3:
			var n:Vector3=corner[k]*AXES[k]
			_cube.append(corner)
			_inset.append(corner-n)
			_norm.append((n*.88+.12*corner).normalized())
		_triangle(code*3,code*3+1,code*3+2)
	for k in 3:
		var a:=(k+1)%3
		var b:=(k+2)%3
		for start in [0,1<<k]:
			var lo:int=start*3+k
			var o:=3*(1<<a)
			var r:=3*(1<<b)
			_triangle(lo,lo+o,lo+r)
			_triangle(lo+o,lo+r,lo+o+r)
		for code in 8:
			if code&(1<<k):continue
			var first:=code*3
			var last:=first+3*(1<<k)
			_triangle(first+a,first+b,last+a)
			_triangle(first+b,last+b,last+a)


func _triangle(a:int,b:int,c:int) -> void:
	var x:=_cube[a]*2.-_inset[a]
	var y:=_cube[b]*2.-_inset[b]
	var z:=_cube[c]*2.-_inset[c]
	if (y-x).cross(z-x).dot(x+y+z)>0.:
		_faces.append(c)
		_faces.append(b)
	else:
		_faces.append(b)
		_faces.append(c)
	_faces.append(a)


# Missing fibres in split boards are actual grooves. Seed side, width and
# maturity from the same per-plank offset used by the old beam recipe.
func _sawn(c:Vector3,size:Vector3,r:Basis,radius:float,paint:String,finish:=WOOD)->void:
	var axis:=size.max_axis_index()
	var right:=(axis+1)%3
	var top:=(axis+2)%3
	var x:=r[right]
	var y:=r[top]
	var z:=r[axis]
	var hx:=size[right]*.5
	var hy:=size[top]*.5
	var hz:=size[axis]*.5
	var dye:=Color(paint)*_rng.randf_range(.946,1.047)
	dye.a=finish
	var seed:=Vector2(_rng.randf(),_rng.randf())
	var start:=Vector2(seed.x*1.28,seed.y*3.2)
	var bevel:=minf(radius,minf(hx,hy)*.41)
	var chamfer:=bevel*.52
	var flat:=hz-chamfer
	var p:=PackedVector2Array([
		Vector2(-hx+bevel,-hy),Vector2(hx-bevel,-hy),
		Vector2(hx,-hy+bevel),Vector2(hx,hy-bevel),
		Vector2(hx-bevel,hy),Vector2(-hx+bevel,hy),
		Vector2(-hx,hy-bevel),Vector2(-hx,-hy+bevel)])
	# A ray from the growth centre varies the grain continuously over
	# the bevel. Both ends of each piece come from the same cut.
	var core:=Vector2(hx*(seed.x-.5),hy*(seed.y-.5))
	for end:float in [-1.,1.]:
		var base:=_p.size()
		for pt in p:
			var q:=pt*(Vector2.ONE-Vector2(chamfer/hx,chamfer/hy))
			var ink:=dye
			ink.a=RINGS
			_vertex(c+x*q.x+y*q.y+z*end*hz,z*end,ink,q-core)
		for j in range(1,7):
			if end>0.:_idx.append_array(PackedInt32Array([base,base+j+1,base+j]))
			else:_idx.append_array(PackedInt32Array([base,base+j,base+j+1]))
	var u0:=0.
	for j in 8:
		var a:=p[j]
		var b:=p[(j+1)%8]
		var chord:=b-a
		var n:=(x*chord.y-y*chord.x).normalized()
		var width:=chord.length()
		# At a long edge chamfer the timber is paler from wear.
		var ink:=dye
		if j%2:
			ink=ink.lerp(Color("dfaf74"),.32 if finish==PAINT else .12)
			ink.a=finish
		var split:=width>.126 and (j==0 or j==4 or (axis==1 and j==2))
		var at:=.29+.42*fposmod(seed.y*5.61+seed.x*11.12+j*.36,1.)
		var end:=1. if seed.x<float(j+1)/8. else -1.
		var extent:=minf(flat*.79,.115+.33*seed.x)
		var rows:=PackedFloat32Array([-hz,-flat,flat,hz])
		if split:
			rows.insert(2,end*(flat-extent*.33))
			rows.insert(2 if end>0. else 3,end*(flat-extent))
		# A narrow V check starts at one end, then tapers to a point.
		for k in rows.size():
			var h:=rows[k]
			var tip:=k==0 or k==rows.size()-1
			var factor:=0. if tip else smoothstep(flat-extent,flat,end*h)
			var cut:=at+.037*sin(21.*h)*factor
			var w:=(.0008+minf(.006,width*.021)*factor)/width
			var side:=PackedFloat32Array([0.,cut-w,cut,cut+w,1.]) if split else PackedFloat32Array([0.,1.])
			for t in side.size():
				var pt:=a+chord*side[t]
				if tip:pt*=Vector2.ONE-Vector2(chamfer/hx,chamfer/hy)
				var color:=ink
				var d:=0.
				if t==2:
					d=bevel*.44*factor
					color=ink.darkened(.68*factor)
					color.a=finish
				var normal:=(n+z*(signf(h)*(.49 if tip else .055))).normalized()
				_vertex(c+x*pt.x+y*pt.y+z*h-n*d,normal,color,start+Vector2(u0+width*side[t],h))
				if k and t:
					var i:=_p.size()-1
					_pair(i-side.size()-1,i-1,i-side.size(),i)
		u0+=width


func _cut(c:Vector3,size:Vector3,r:Basis,radius:float,paint:String,enamel:=false,finish:=WOOD) -> void:
	var half:=size*.5
	var base:=Color(paint)*_rng.randf_range(.946,1.047)
	base.a=ENAMEL if enamel else finish
	var axis:=size.max_axis_index()
	var u:=(axis+1)%3
	var v:=(axis+2)%3
	var seed_uv:=Vector2(_rng.randf(),_rng.randf())
	var first:=_p.size()
	for i in 24:
		var pt:=_cube[i]*half-_inset[i]*radius
		var uv:=Vector2(pt[u]+pt[v]*.93,pt[axis])
		# Face corners of short trims need a full 2D map at either end.
		# The long-axis coordinate is constant across those two faces.
		if i%3==axis:
			uv=Vector2(pt[v],pt[u]) if size[u]>size[v] else Vector2(pt[u],pt[v])
			uv.y+=pt[axis]
		_vertex(c+r*pt,r*_norm[i],base,uv+seed_uv)
	for i in _faces:
		_idx.append(first+i)


func _beam(a:Vector3,b:Vector3,up:Vector3,width:float,height:float,radius:float,paint:String,finish:=WOOD,split:=false) -> void:
	var along:=(a-b).normalized()
	var across:=up.cross(along).normalized()
	var r:=Basis(across,along.cross(across),along)
	var size:=Vector3(width,height,a.distance_to(b)+.014)
	if split:_sawn((a+b)*.5,size,r,radius,paint,finish)
	else:_cut((a+b)*.5,size,r,radius,paint,false,finish)


# Turned fittings share the rail batch. Radius and axial position are
# specified in a profile through the spindle. Duplicate the ring at each
# hard break so a polished rim catches the sun independently of the shaft.
func _turned(c:Vector3,r:Basis,profile:PackedVector2Array,colors:Array,sides:=8,finish:=BRASS)->void:
	for j in profile.size()-1:
		var a:=profile[j]
		var b:=profile[j+1]
		var slope:=Vector2(b.y-a.y,a.x-b.x).normalized()
		var color:=Color(colors[j])
		color.a=ENAMEL if color.b>color.r and finish==BRASS else finish
		var offset:=_p.size()
		# A turned cap or a flat washer is a disk. Its axis coordinate
		# is constant, so unwrap that face in its own radial plane.
		var disk:=b.x<=0. or absf(b.y-a.y)<.00001
		var radial_scale:=r.x.length()
		for k in sides:
			var unit:=Vector2(cos(TAU*k/sides),sin(TAU*k/sides))
			var radial:=r.x*unit.x+r.z*unit.y
			var n:=(radial*slope.x+r.y*slope.y).normalized()
			var uv:=unit*(a.x*radial_scale) if disk else Vector2(float(k)/sides,a.y)
			_vertex(c+radial*a.x+r.y*a.y,n,color,uv)
			if b.x>0.:
				uv=unit*(b.x*radial_scale) if disk else Vector2(float(k)/sides,b.y)
				_vertex(c+radial*b.x+r.y*b.y,n,color,uv)
		if b.x<=0.:_vertex(c+r.y*b.y,r.y.normalized(),color,Vector2.ZERO)
		for k in sides:
			var next:=(k+1)%sides
			if b.x<=0.:
				_idx.append_array(PackedInt32Array([offset+k,offset+next,offset+sides]))
			else:
				var i:=offset+k*2
				var h:=offset+next*2
				_pair(i,h,i+1,h+1)


func _stud(c:Vector3,r:Basis,size:float)->void:
	# A punched dark washer, a faceted nut and the end of its bolt.
	var axis:=Basis(r.x,r.z,-r.y).scaled(Vector3.ONE*size)
	_turned(c,axis,PackedVector2Array([Vector2(1.11,-.18),Vector2(1.11,.084),
		Vector2(.995,.145),Vector2(.572,.145)]),["453323","ad894f","ce9e53"],12)
	_turned(c,axis,PackedVector2Array([Vector2(.83,.121),Vector2(.83,.451),
		Vector2(.68,.535),Vector2(0.,.535)]),["98724b","f2b85e","efc072"],6)
	_turned(c,axis,PackedVector2Array([Vector2(.359,.518),Vector2(.359,.638),
		Vector2(.27,.71),Vector2(0.,.71)]),["634b3b","c1b994","776557"],8,STEEL)


func _stations(pair:Vector2) -> Vector2:
	return Vector2(_route.chain(pair.x),_route.chain(pair.y))


func _inside(d:float,spans:Array[Vector2]) -> bool:
	for interval in spans:
		if d>=interval.x and d<=interval.y:return true
	return false


func _ground() -> void:
	_verges=Verges.new(_route)
	var parts:=ceili(_length/49.)
	var stride:=_length/parts
	for i in parts:
		var a:=i*stride
		var b:float=_length if i==parts-1 else (i+1)*stride
		var steps:=ceili(stride/.46)
		for j in steps+1:
			var s:=lerpf(a,b,float(j)/steps)
			var basis:Basis=_route.frame(s)
			var origin:Vector3=_route.point(s)
			for k in 17:
				var x:float=DIM*(k*.125-1.)
				var rise:=_relief(s,x,0.)
				var normal:=basis.y
				var ink:=Color.WHITE
				if absf(x)>2.8:
					var shape:=_verges.profile(s,x)
					if shape.x!=Verges.RAIL:
						rise+=Verges.rise(s,x,shape)
						var gradient:=(Verges.rise(s,x+.22,shape)-Verges.rise(s,x-.22,shape))/.44
						normal=(basis.y-basis.x*gradient).normalized()
						# R stays reserved for the separate loose-sand shortcut.
						# G=water, B=fall hazard, A=mound/loose, white=ordinary.
						match int(shape.x):
							Verges.WATER:ink=Color(1.,1.-shape.y,1.-shape.y)
							Verges.CLIFF:ink.b=1.-shape.y
							Verges.FORD:ink.g=1.-shape.y
							Verges.BANK:ink.a=1.-shape.y
							Verges.LOOSE:ink.a=1.-.48*shape.y
				_vertex(origin+basis.x*x+basis.y*rise,normal,ink,Vector2(x,s))
				if j>0 and k>0:
					var at:=_p.size()-1
					_pair(at-18,at-1,at-17,at)
		_flush("Packed desert tread",_cork)
		for side:float in [-1.,1.]:
			_skirting(a,b,side,steps)
			_capstones(a,b,side)
			_split_rails(a,b,side)
		_flush("Split rails and stone",_wood)
	_verge_boards()


# A carved diamond before an opening. The broken bars mark the edge that
# actually gives way. A pair of waves means shallow spray, exclamation
# means deep water or a fall. The crest is still legible at night.
func _verge_boards()->void:
	var state:=_rng.state
	for site:Array in _verges.sites:
		var side:float=site[2]
		var kind:int=site[3]
		if kind==Verges.BANK:
			# Striped depth poles just outside the rideable crest give
			# something to sight along in powder or matching pale sand.
			for mark in range(site[0]+5,site[1]-6,16):
				var up:Basis=_route.frame(mark)
				var foot:Vector3=_route.point(mark,side*6.36)
				_cut(foot+up.y*.64,Vector3(.086,1.34,.086),up,.012,"bc4a24",false,PAINT)
				for height:float in [.51,.86,1.21]:
					_cut(foot+up.y*height,Vector3(.09,.098,.09),up,.009,"f1d79f",true)
			continue
		if kind!=Verges.WATER and kind!=Verges.CLIFF and kind!=Verges.FORD:continue
		var d:float=site[0]-6.
		var basis:Basis=_route.frame(d)
		var r:=basis*Basis(Vector3.UP,-side*.26)
		var at:Vector3=_route.point(d,side*5.95)
		var c:=at+r.y*1.67
		var diamond:=r*Basis(Vector3.BACK,PI*.25)
		_sawn(at+r.y*.91-r.z*.12,Vector3(.14,2.08,.135),r,.017,"855129")
		_cut(c,Vector3(1.16,1.16,.117),diamond,.045,"503421")
		_cut(c+r.z*.069,Vector3(1.075,1.075,.05),diamond,.018,"fff0b5",false,PAINT)
		var dye:="d14e24" if kind==Verges.CLIFF else "117fae"
		_cut(c+r.z*.102,Vector3(.993,.993,.046),diamond,.015,dye,false,PAINT)
		var face:=c+r.z*.14
		if kind!=Verges.CLIFF:
			for j in (2 if kind==Verges.FORD else 1):
				for k in 4:
					var delta:=.148 if k%2==0 else -.148
					var p:=face+r.x*((k-1.5)*.155)+r.y*(j*.235-.215)
					var tilt:=r*Basis(Vector3.BACK,delta*3.58)
					_cut(p,Vector3(.207,.069,.038),tilt,.012,"cdfaff",true)
		if kind!=Verges.FORD:
			var p:=face+r.y*(.0 if kind==Verges.CLIFF else .128)
			_cut(p+r.y*.11,Vector3(.143,.443,.041),r,.014,"fff2bc",true)
			_cut(p-r.y*.240,Vector3(.143,.123,.041),r,.014,"fff2bc",true)
	_flush("Fords and drop warnings",_wood)
	_rng.state=state


func _skirting(a:float,b:float,side:float,steps:int) -> void:
	# Use the exact same row spacing and edge positions as the road.
	# Back the lip with a short dry-stone face that disappears into the cut.
	var tint:=Color(1.,1.,1.,.25)
	for j in steps+1:
		var d:=lerpf(a,b,float(j)/steps)
		var r:Basis=_route.frame(d)
		var shape:=_verges.profile(d,side*DIM)
		var rise:=_relief(d,side*DIM,.0)+Verges.rise(d,side*DIM,shape)
		var lip:Vector3=_route.point(d)+r.x*(side*DIM)+r.y*rise
		var depth:=6.2 if d>1340. and d<1560. else 3.36
		if _verges.clear(d,side,9.):depth=8.4
		var outward:=r.x*side
		_vertex(lip,outward,tint,Vector2(d,0.))
		_vertex(lip-outward*.12-Vector3.UP*.16,outward,tint,Vector2(d,.16))
		_vertex(lip-outward*.12-Vector3.UP*depth,outward,tint,Vector2(d,3.36))
		if j==0:continue
		var at:=_p.size()-3
		for k in 2:
			var t:=at+k
			if side>0.:_pair(t-3,t-2,t,t+1)
			else:_pair(t-2,t-3,t+1,t)


func _capstones(a:float,b:float,side:float) -> void:
	# Only the outside of the folded descents and climbs gets raised coping.
	# Each short block is fitted to the next, including at the tightest turns.
	var n:=ceili((b-a)/.92)
	var colors:=["bd7951","d39260","c38356","dba075","ae6848"]
	for j in n:
		var d:=lerpf(a,b,float(j)/n)
		var e:=lerpf(a,b,float(j+1)/n)
		var mid:=(d+e)*.5
		var turn:float=_route.curve(mid)*side
		var exposed:=_inside(mid,_left_exposure if side<0. else _right_exposure)
		if side<0. and _route.in_fork(mid):continue
		if _verges.clear(mid,side,2.):continue
		var switchback:=_inside(mid,_folds) and (turn<-.076 or exposed)
		var finish:=minf(mid,_length-mid)<22.
		if not (switchback or finish or (exposed and turn<-.61)):continue
		var r:Basis=_route.frame(mid)
		var start:Vector3=_route.point(d,side*6.075)
		var end:Vector3=_route.point(e,side*6.075)
		if start.distance_squared_to(end)<.057:continue
		var color:String=colors[_rng.randi()%colors.size()]
		var rise:=_rng.randf_range(.118,.164)
		if finish:
			color="d3542b" if int(mid*.52)%2 else "f4be6c"
			rise=.069
		_beam(start.lerp(end,.013),end.lerp(start,.013),r.y,.55,2.*rise,.047,color,BLOCK)
		if switchback:
			_beam(start-r.y*.205,end-r.y*.205,r.y,.518,.339,.049,"99552e",BLOCK)


func _split_rails(a:float,b:float,side:float) -> void:
	var spans:=_left_exposure if side<0. else _right_exposure
	var count:=ceili((b-a)/3.57)
	var previous:=_needs_rail(a-(b-a)*.5/count,side,spans)
	for j in count:
		var d:=lerpf(a,b,float(j)/count)
		var e:=lerpf(a,b,float(j+1)/count)
		var mid:=(d+e)*.5
		var decorated:=minf(mid,_length-mid)<23.
		if not _needs_rail(mid,side,spans):
			previous=false
			continue
		var foot:Vector3=_route.point(d,side*5.91)
		var end:Vector3=_route.point(e,side*5.91)
		var r:Basis=_route.frame(d)
		var far:Basis=_route.frame(e)
		var at:=foot+r.y*.663-r.x*(side*.154)
		var next:=end+far.y*.663-far.x*(side*.154)
		if not previous or (j==0 and d==0.):
			_post(foot,r,side,decorated)
		if e<_length-.01:_post(end,far,side,decorated)
		previous=true
		# Allow a narrow drain joint between square cuts. The steel splice
		# plate spans both pieces in front of the post.
		var kerf:=(next-at).normalized()*.012
		_beam(at+kerf,next-kerf,r.y,.221,.247,.018,"ba8250",WOOD,true)
		_beam(foot-r.y*.092,end-far.y*.092,r.y,.33,.299,.032,"854326")


func _needs_rail(d:float,side:float,spans:Array[Vector2]) -> bool:
	if side<0. and _route.in_fork(d):return false
	if _verges.clear(d,side,3.8):return false
	var turn:float=_route.curve(d)*side
	return minf(d,_length-d)<23. or (_inside(d,spans) and turn<.77) or (_inside(d,_folds) and turn<-.55)


func _post(foot:Vector3,r:Basis,side:float,decorated:bool) -> void:
	var c:=foot+r.y*.356
	var face:=r*Basis(Vector3.UP,-side*PI*.5)
	_sawn(c,Vector3(.314,1.13,.313),r,.031,"b67c46")
	var axis:=Basis(face.x,face.z,-face.y)
	var bolt:=foot+r.y*.663
	# A galvanized join plate bridges the beam ends. The nut seats
	# against the washer on a flat surface, even along a tight curve.
	var pivot:=_rng.state
	_cut(bolt+face.z*.266,Vector3(.352,.192,.053),face,.015,"705843",false,STEEL)
	_rng.state=pivot
	_turned(bolt,axis,PackedVector2Array([Vector2(.032,-.19),Vector2(.032,.305)]),["806451"],8,STEEL)
	_stud(bolt+face.z*.298,face,.068)
	for edge:float in [-.124,.124]:
		var head:=bolt+face.x*edge+face.z*.291
		_turned(head,axis,PackedVector2Array([Vector2(.025,-.005),Vector2(.025,.006),
			Vector2(.019,.013),Vector2(.0,.013)]),["574834","c0985f","97784b"],8)
	_turned(bolt,Basis(axis.x,-axis.y,-axis.z),PackedVector2Array([Vector2(.063,.146),
		Vector2(.063,.183),Vector2(.058,.192),Vector2(0.,.192)]),["645647","cc9c57","a48159"],8,STEEL)
	_cut(foot+r.y*.078,Vector3(.34,.112,.34),r,.012,"5f5146",false,STEEL)
	if decorated:
		_cut(foot+r.y*.846,Vector3(.341,.064,.341),r,.009,"695344",false,STEEL)
		_cut(foot+r.y*.914,Vector3(.366,.071,.366),r,.016,"e8ad43",false,PAINT)
		_cut(foot+r.y*.974,Vector3(.305,.076,.305),r,.023,"933c21",false,PAINT)
		_cut(foot+r.y*.307,Vector3(.324,.11,.324),r,.009,"216e69",false,PAINT)
		var state:=_rng.state
		# A zinc cover keeps water off the cut end. The cap pin is proud.
		_cut(foot+r.y*1.011,Vector3(.271,.026,.271),r,.009,"896f57",false,STEEL)
		_stud(foot+r.y*1.026,Basis(r.x,-r.z,r.y),.042)
		for h:float in [.084,.306]:
			_stud(foot+r.y*h+face.z*(.174 if h<.09 else .163),face,.031)
		for d:float in [-1.,1.]:
			_stud(foot+r.y*.846+r.z*(.173*d),r*Basis(Vector3.UP,PI if d<0. else 0.),.024)
		_rng.state=state


func _directions() -> void:
	# Pick signed curvature peaks on the actual trace. The heading change
	# resolves flat-topped peaks where a tight bend saturates route.curve.
	var candidates:Array[Vector3]=[]
	for k in range(13,ceili(_length)-13):
		var d:=float(k)
		var turn:float=_route.curve(d)
		if absf(turn)<.29:continue
		var strength:float=absf(turn+.55*(_route.curve(d-3.)+_route.curve(d+3.)))
		var before:Basis=_route.frame(d-5.)
		var after:Basis=_route.frame(d+5.)
		var bend:=1.-before.z.dot(after.z)
		if bend<.076:continue
		strength+=1.4*bend
		if strength>.88:candidates.append(Vector3(strength,d,signf(turn)))
	candidates.sort_custom(func(a:Vector3,b:Vector3):return a.x>b.x)
	var used:=PackedFloat32Array([0.,_length])
	for item in candidates:
		var d:=item.y
		var clear:=true
		var spacing:=20. if _inside(d,_folds) else 48.
		for flag in _streamers:
			if absf(d-flag)<5.:clear=false
		for prev in used:
			if absf(d-prev)<spacing:clear=false
		if not clear or (_route.in_fork(d) and item.z>0.):continue
		if _verges.clear(d-1.65,-item.z,8.):continue
		_sign(d-1.65,item.z)
		used.append(d)
	_flush("Apex boards",_wood)


func _sign(d:float,direction:float) -> void:
	var c:Vector3=_route.point(d,-6.176*direction,0.)
	var r:Basis=_route.frame(d)*Basis(Vector3.UP,.49*direction)*Basis(Vector3.BACK,direction*.029)
	var extra:=.105 if _inside(d,_folds) else .0
	var width:=.87 if direction<.0 else .97
	for side:float in [-1.,1.]:
		_sawn(c+r*Vector3(side*.931*width,.916+extra*.5,-.128),Vector3(.151,2.106+extra,.163),r,.013,"965e37")
	c+=r.y*extra
	for i in 3:
		var paint:String=["daa269","f2bf7d","e4ab6f"][i]
		var shift:float=[.018,-.015,.003][i]
		_sawn(c+r*Vector3(shift,1.292+i*.298,.0),Vector3((2.226+.033*i)*width,.292,.145),r,.011,paint)
	var state:=_rng.state
	for side:float in [-1.,1.]:
		var x:=side*.931*width
		for y:float in [1.292,1.888]:
			_stud(c+r*Vector3(x,y,.074),r,.056)
			_stud(c+r*Vector3(x,y,-.214),r*Basis(Vector3.UP,PI),.043)
		for y:float in [.098,.979]:
			_cut(c+r*Vector3(x,y,-.128),Vector3(.163,.094,.175),r,.009,"776052",false,STEEL)
			_stud(c+r*Vector3(x,y,-.039),r,.026)
		_cut(c+r*Vector3(x,1.078,-.128),Vector3(.161,.075,.172),r,.007,"f8ae36",false,PAINT)
	for x:float in [-.57,0.,.57]:
		_chevron(c+r*Vector3(x*width,1.59,0.),r,direction)
	_rng.state=state


# Rout each plank independently. The arrows retain a raised lip but the
# gaps between boards and cross-board grain continue right through them.
func _chevron(center:Vector3,r:Basis,direction:float)->void:
	var back:=Color("822c15")
	var lip:=Color("e45124")
	var face:=Color("cb3518")
	back.a=PAINT
	lip.a=PAINT
	face.a=PAINT
	for interval:Vector2 in [Vector2(-.378,-.163),Vector2(-.136,.0),
			Vector2(.0,.136),Vector2(.163,.378)]:
		var seed:=Vector2(_rng.randf(),_rng.randf())
		var corners:=PackedVector2Array()
		var top:=PackedVector2Array()
		for end in [0,1]:
			var y:=interval[end]
			var z:=y-signf(y)*.006
			for side:float in [-1.,1.]:
				var x:=(.131-.74*absf(y)+.122*side)*direction
				var a:=(.131-.74*absf(z)+.112*side)*direction
				corners.append(Vector2(x,y))
				top.append(Vector2(a,z))
		var first:=_p.size()
		for v in top:
			_vertex(center+r*Vector3(v.x,v.y,.098),r.z,face,Vector2(v.y,v.x)+seed)
		if direction>0.:_pair(first,first+2,first+1,first+3)
		else:_pair(first+2,first,first+3,first+1)
		for edge:Vector2i in [Vector2i(0,1),Vector2i(1,3),Vector2i(3,2),Vector2i(2,0)]:
			var delta:=corners[edge.y]-corners[edge.x]
			if delta.y==0. and corners[edge.x].y==0.:continue
			var n:=(r.x*delta.y-r.y*delta.x).normalized()*direction
			for k:int in [edge.x,edge.y]:
				var pt:=corners[k]
				var v:=top[k]
				var uv:=Vector2(pt.y,pt.x)+seed
				_vertex(center+r*Vector3(pt.x,pt.y,.067),n,back,uv-Vector2(.017,.0))
				_vertex(center+r*Vector3(pt.x,pt.y,.086),n,back,uv)
				_vertex(center+r*Vector3(v.x,v.y,.098),(n+r.z).normalized(),lip,uv+Vector2(.012,0.))
			var j:=_p.size()-6
			for i in [j,j+1]:
				if direction>0.:_pair(i,i+1,i+3,i+4)
				else:_pair(i+3,i+4,i,i+1)


func _bunting(d:float) -> void:
	var r:Basis=_route.frame(d)
	var origin:Vector3=_route.point(d,.0,5.31)
	for side:float in [-1.,1.]:
		var at:=origin+r.x*6.015*side
		_sawn(at-r.y*2.53,Vector3(.181,5.76,.181),r,.018,"a95528")
		_turned(at,r,PackedVector2Array([Vector2(.13,.138),Vector2(.168,.203),Vector2(.168,.274),
			Vector2(.12,.36),Vector2(0.,.396)]),["793c23","ea7329","ffb833","ffd471"],16)
		_sawn(at-r.y*5.054,Vector3(.344,.83,.344),r,.024,"7b3e25")
		_cut(at-r.y*4.752,Vector3(.366,.116,.366),r,.013,"a38968",false,STEEL)
		for j in 2:
			_cut(at-r.y*(.125+.22*j),Vector3(.205,.144,.205),r,.011,"e7471c",false,PAINT)
		for j in 4:
			var y:=(j-1.5)*.032
			_turned(at+r.y*y,r,PackedVector2Array([Vector2(.12,-.016),Vector2(.131,-.008),
				Vector2(.131,.008),Vector2(.119,.016)]),["825026","cf904a","a4713e"],12,HEMP)
		_stud(at-r.y*4.752+r.z*.185,r,.042)
	_string(origin,r,12.03,.88,.61,int(d))


func _flag_triangle(a:Vector3,b:Vector3,c:Vector3,ua:Vector2,ub:Vector2,uc:Vector2,ink:Color)->void:
	var n:=(c-a).cross(b-a).normalized()
	_flags.set_normal(n)
	_flags.set_color(ink)
	_flags.set_uv(ua)
	_flags.add_vertex(a)
	_flags.set_uv(ub)
	_flags.add_vertex(b)
	_flags.set_uv(uc)
	_flags.add_vertex(c)


# Cotton rises from one puncture, runs along the surface and returns to
# the wool. Each length has a small arched crown, with both ends tucked in.
func _sew(a:Vector3,b:Vector3,u:Vector2,v:Vector2,n:Vector3)->void:
	var col:=Color("ffdc91")
	col.a=.35
	var tangent:=(b-a).normalized()
	var side:=tangent.cross(n).normalized()
	var top:=side.cross(tangent)
	var count:=maxi(1,roundi(a.distance_to(b)/.042))
	var width:=.00265
	for k in count:
		var sa:=(k+.158)/count
		var sb:=(k+.842)/count
		var pa:=a.lerp(b,sa)-top*.001
		var pb:=a.lerp(b,sb)-top*.001
		var c:=pa+tangent*.003
		var d:=pb-tangent*.003
		var cu:=u.lerp(v,sa)
		var du:=u.lerp(v,sb)
		var mc:=c+top*.0054
		var md:=d+top*.0054
		for facing:float in [-1.,1.]:
			var rim:=side*width*facing
			var p:=c+rim+n*.00036
			var q:=d+rim+n*.00036
			if facing>0.:
				_flag_triangle(pa,mc,p,cu,cu,cu,col)
				_flag_triangle(p,mc,q,cu,cu,du,col)
				_flag_triangle(q,mc,md,du,cu,du,col)
				_flag_triangle(q,md,pb,du,du,du,col)
			else:
				_flag_triangle(pa,p,mc,cu,cu,cu,col)
				_flag_triangle(p,q,mc,cu,du,cu,col)
				_flag_triangle(q,md,mc,du,du,cu,col)
				_flag_triangle(q,pb,md,du,du,du,col)


func _swatch(p:PackedVector3Array,n:PackedVector3Array,uv:PackedVector2Array,i:int,w:int,dye:Color,reverse:bool)->void:
	_flags.set_color(dye)
	var order:=[i,i+w,i+1,i+w,i+w+1,i+1] if reverse else [i,i+1,i+w,i+w,i+1,i+w+1]
	for k:int in order:
		_flags.set_normal(n[k])
		_flags.set_uv(uv[k])
		_flags.add_vertex(p[k])


func _cord(a:Vector3,b:Vector3,r:Basis)->void:
	# Lay the rope along the sag before looping the felt over it. The ridges
	# twist at every section, and each span slightly overlaps the next.
	var axis:=(b-a).normalized()
	var x:=axis.cross(r.z).normalized()
	var z:=x.cross(axis)
	var frame:=Basis(x,axis,z)
	_turned(a-axis*.005,frame,PackedVector2Array([Vector2(.016,.0),
		Vector2(.016,a.distance_to(b)+.01)]),["b5743f"],10,HEMP)


func _string(origin:Vector3,r:Basis,width:float,sag:float,drop:float,phase:int) -> void:
	var count:=24
	for j in count:
		var u:=float(j)/count
		var v:=float(j+1)/count
		var a:=origin+r*Vector3(width*(u-.5),-sag*sin(PI*u),0.)
		var b:=origin+r*Vector3(width*(v-.5),-sag*sin(PI*v),0.)
		_cord(a,b,r)
		# Keep the course seed in step with the three original rope draws.
		for k in 3:_rng.randf()
		var ink:=Color(FLAGS[(j+phase)%4])
		var roll:=.55+.21*sin(float(phase+j)*1.79)
		var verts:=PackedVector3Array()
		var uv:=PackedVector2Array()
		var bands:=PackedFloat32Array([-.031,0.,.077,.095,.286,.518,.772,1.])
		var columns:=PackedFloat32Array([0.,.061,.285,.51,.75,.939,1.])
		var w:=columns.size()
		var last:=bands.size()-1
		var step:=bands.size()*w
		for side:float in [1.,-1.]:
			for k in bands.size():
				var h:=bands[k]
				var taper:=maxf(.0,h)
				for t in columns:
					var along:=lerpf(.048+.904*t,.497,.962*taper)
					if (t>.01 and t<.10) or (t<.99 and t>.90):along+=signf(.5-t)*taper*(1.-taper)*.11
					var fold:=sin(t*8.8+.91*j+h*3.1)
					var curl:=.024*fold+.047*sin(t*4.72-.81*j+1.15*h)
					var depth:=curl*sin(PI*taper)+.115*roll*taper
					var thick:float=.0054 if k>2 else [.009,.023,.0135][k]
					var offset:=r*Vector3(.084*taper*roll,-drop*h,depth+thick*side)
					verts.append(a.lerp(b,along)+offset)
					uv.append(Vector2(t,h))
		# Vertex normals flow around the rolled sleeve and the lengthwise
		# folds. Keep the raw cut edge crisp with its own side normals.
		var normals:=PackedVector3Array()
		for layer in 2:
			for k in last+1:
				for x in w:
					var j0:=layer*step+k*w+x
					var across:=(verts[j0+(1 if x<w-1 else 0)]-verts[j0-(1 if x else 0)]).normalized()
					var down:=(verts[j0+(w if k<last else 0)]-verts[j0-(w if k else 0)]).normalized()
					var z:=down.cross(across).normalized()
					normals.append(-z if layer else z)
		for k in last:
			for x in w-1:
				var i:=k*w+x
				var f:=i+w
				var color:=ink
				if k<=1:color=color.lerp(Color("ffcf87"),.35)
				elif k==2:color=color.darkened(.34)
				elif x==0 or x==w-2:color=color.darkened(.16)
				_swatch(verts,normals,uv,i,w,color,false)
				_swatch(verts,normals,uv,i+step,w,color,true)
				if k==1:
					var a0:=verts[i].lerp(verts[f],.59)
					var b0:=verts[i+1].lerp(verts[f+1],.59)
					_sew(a0,b0,uv[i].lerp(uv[f],.59),uv[i+1].lerp(uv[f+1],.59),r.z)
				if k>2 and (x==1 or x==w-2):
					var limit:=.47 if k==last else 1.
					_sew(verts[i],verts[i].lerp(verts[f],limit),uv[i],uv[i].lerp(uv[f],limit),normals[i])
		var contour:=PackedInt32Array()
		for x in w-1:contour.append(x)
		for k in last:contour.append(k*w+w-1)
		for x in w-1:contour.append(step-1-x)
		for k in last:contour.append((last-k)*w)
		for k in contour.size():
			var i:=contour[k]
			var q:=contour[(k+1)%contour.size()]
			var color:=ink.lerp(Color("ffcf87"),.5) if i<w else ink.darkened(.18)
			_flag_triangle(verts[q],verts[i],verts[i+step],uv[q],uv[i],uv[i],color)
			_flag_triangle(verts[i+step],verts[q+step],verts[q],uv[i],uv[q],uv[q],color)


func _gate() -> void:
	var c:Vector3=_route.point(0.,.0,5.225)
	var r:Basis=_route.frame(0.)
	var state:=_rng.state
	for side:float in [-1.,1.]:
		var pier:=c+r.x*(5.975*side)
		for z:float in [-.422,.422]:
			_sawn(pier+r*Vector3(0.,-2.18,z),Vector3(.548,6.52,.533),r,.041,"995832")
			for h:float in [-4.82,-2.61,-1.36,.82]:
				_cut(pier+r*Vector3(0.,h,z),Vector3(.592,.156,.581),r,.02,"615148",false,STEEL)
				for face:float in [-1.,1.]:
					_stud(pier+r*Vector3(.297*face,h,z),r*Basis(Vector3.UP,.5*PI*face),.057)
			var knee:=pier+r*Vector3(-side*.14,-2.23,z)
			var end:=pier+r*Vector3(-side*1.77,-.86,z)
			_beam(knee,end,r.y,.327,.307,.024,"b57842",WOOD,true)
			var outward:=r*Basis(Vector3.UP,0. if z>0. else PI)
			for u:float in [.207,.755]:
				_stud(knee.lerp(end,u)+outward.z*.164,outward,.084)
			# Retaining plank and diagonal crossings between the two posts.
			if z<0.:
				for h:float in [-3.42,-1.67]:
					_cut(pier+r.y*h,Vector3(.406,.23,.773),r,.019,"b57842")
		# Individual painted scuff boards ride in a rebated wooden frame.
		_sawn(pier+r*Vector3(.0,-3.216,.675),Vector3(.685,3.486,.107),r,.018,"674027")
		for i in 10:
			var y:=-4.72+.334*i
			_sawn(pier+r*Vector3(0.,y,.748),Vector3(.593,.32,.094),r,.012,"eeb951" if i%2 else "c54721",PAINT)
			if i in [0,9]:
				for x:float in [-.19,.19]:_stud(pier+r*Vector3(x,y,.796),r,.046)
		for x:float in [-.322,.322]:
			_sawn(pier+r*Vector3(x,-3.216,.738),Vector3(.056,3.484,.123),r,.009,"754224")
		_sawn(pier+r*Vector3(0.,-4.95,.0),Vector3(.79,.72,1.64),r,.045,"633f25")
		for h:float in [-5.146,-4.686]:
			_cut(pier+r.y*h,Vector3(.82,.108,1.69),r,.013,"766350",false,STEEL)
			for x:float in [-.245,.245]:
				_stud(pier+r*Vector3(x,h,.85),r,.047)
		# Carriage lantern. A fluted amber lens sits between two turned rings.
		var pedestal:=pier+r.y*1.112
		_sawn(pedestal,Vector3(.737,.174,1.41),r,.031,"b16b36")
		_turned(pedestal,r,PackedVector2Array([Vector2(.315,.069),Vector2(.315,.126),
			Vector2(.236,.169),Vector2(.216,.169),Vector2(.216,.374),Vector2(.251,.374),
			Vector2(.283,.41),Vector2(.122,.518),Vector2(.084,.535),Vector2(0.,.535)]),
			["663d25","996733","4a2819","d1944e","4d2919","e7ad5c","aa6537","805125","e9b456"],16)
		for i in 8:
			var axis:=r*Basis(Vector3.UP,i*PI*.25)
			_cut(pedestal+axis*Vector3(.0,.27,.218),Vector3(.028,.212,.034),axis,.005,"664731",false,STEEL)
		_turned(pedestal,r,PackedVector2Array([Vector2(.208,.168),Vector2(.228,.201),
			Vector2(.228,.346),Vector2(.202,.379)]),["ff9733","ffc64a","ffcf64"],16,ENAMEL)
	# Five horizontal courses with staggered scarf joints replace the slab.
	_cut(c,Vector3(12.95,1.914,1.37),r,.054,"57341e")
	for i in 5:
		var y:=.333*(i-2)
		var joint:=.98 if i%2==0 else -.98
		var limits:=[-6.273,-2.05+joint,2.05+joint,6.273]
		for k in 3:
			var a:float=limits[k]
			var b:float=limits[k+1]
			_sawn(c+r*Vector3((a+b)*.5,y,.697),Vector3(b-a-.005,.329,.188),r,.011,
				["245855","205553","2c5f57","235452","275b55"][i],PAINT)
	# Horizontal cap boards meet at a thin drainage channel.
	for side:float in [-1.,1.]:
		for k in 4:
			var z:=.425*(k-1.5)
			_sawn(c+r*Vector3(.0,side*.92,z),Vector3(13.23,.19,.422),r,.018,"b45a32" if k%2 else "c46d40",PAINT)
		_sawn(c+r*Vector3(.0,side*.832,.841),Vector3(12.782,.068,.102),r,.012,"efb454",PAINT)
		for y in 4:
			for x in 4:
				var tag:=Vector3(side*(4.527+x*.373),.563-y*.375,.808)
				_cut(c+r*tag,Vector3(.367,.369,.048),r,.007,"f5ddaf" if (x+y)%2 else "243231",false,PAINT)
		_cut(c+r*Vector3(side*6.076,.0,.809),Vector3(.204,1.608,.073),r,.022,"814927")
		for v:float in [-.63,.0,.63]:
			_stud(c+r*Vector3(side*6.076,v,.846),r,.079)
	_wordmark(c+r.z*.783,r)
	_string(c-r.y*.98,r,11.67,.285,.404,1)
	_rng.state=state


# Vector outlines in the same condensed italic used on the PARKBOUND title.
# The inner contours are punched through, including the small counters in B.
const WORD:=[
	[[0,0,6,0,6,28,0,28]],
	[[8,0,14,0,14,28,8,28]],
	[[16,0,22,0,22,28,16,28]],
	[[27,0,45,0,50,5,50,15,45,20,35,20,35,28,27,28],[35,6,41,6,42,7,42,12,40,14,35,14]],
	[[48,28,56,0,68,0,76,28,67,28,66,23,58,23,57,28],[59,17,62,6,65,17]],
	[[78,28,78,0,96,0,101,5,101,14,97,18,102,28,93,28,89,19,86,19,86,28],[86,6,92,6,93,7,93,11,92,12,86,12]],
	[[104,0,112,0,112,11,119,0,129,0,119,13,129,28,119,28,112,17,112,28,104,28]],
	[[131,0,149,0,153,4,153,11,150,14,154,17,154,24,150,28,131,28],[139,6,144,6,145,7,145,10,144,11,139,11],[139,17,145,17,146,18,146,21,145,22,139,22]],
	[[157,5,162,0,176,0,181,5,181,23,176,28,162,28,157,23],[165,8,167,6,171,6,173,8,173,20,171,22,167,22,165,20]],
	[[184,0,192,0,192,20,194,22,198,22,200,20,200,0,208,0,208,23,203,28,189,28,184,23]],
	[[211,0,219,0,227,14,227,0,235,0,235,28,227,28,219,14,219,28,211,28]],
	[[238,0,255,0,261,6,261,22,255,28,238,28],[246,6,251,6,253,8,253,20,251,22,246,22]]
]


func _mark_pos(pt:Vector2) -> Vector3:
	return Vector3((pt.x-130.5)*.0315+(14.-pt.y)*.0099,(14.-pt.y)*.038,.0)


func _wordmark(origin:Vector3,r:Basis) -> void:
	for letter in WORD.size():
		var shape:Array=WORD[letter]
		var ink:=Color(FLAGS[[1,0,2][letter]] if letter<3 else "fff1c6")
		if letter==1:ink=Color("fc872d")
		if letter==2:ink=Color("ffbd38")
		ink.a=PAINT
		var heights:=PackedInt32Array()
		var edges:Array[Vector4]=[]
		for path:Array in shape:
			for k in range(0,path.size(),2):
				var a:=Vector2(path[k],path[k+1])
				var b:=Vector2(path[(k+2)%path.size()],path[(k+3)%path.size()])
				var left:=origin+r*_mark_pos(a)
				var right:=origin+r*_mark_pos(b)
				# Small raised painted edges catch the light.
				var n:=(right-left).cross(r.z).normalized()
				var at:=_p.size()
				for z:float in [.0,.082]:
					_vertex(left+r.z*z,n,Color("bf8451"),a*.043)
					_vertex(right+r.z*z,n,Color("bf8451"),b*.043)
				_pair(at,at+2,at+1,at+3)
				if not heights.has(int(a.y)):heights.append(int(a.y))
				if a.y!=b.y:edges.append(Vector4(a.x,a.y,b.x,b.y))
		heights.sort()
		# Fill each horizontal band using even/odd intersections.
		for i in range(1,heights.size()):
			var y0:=float(heights[i-1])
			var y1:=float(heights[i])
			var spans:Array[Vector2]=[]
			for edge in edges:
				if y1>maxf(edge.y,edge.w) or y0<minf(edge.y,edge.w):continue
				var slope:=(edge.z-edge.x)/(edge.w-edge.y)
				spans.append(Vector2(edge.x+(y0-edge.y)*slope,edge.x+(y1-edge.y)*slope))
			spans.sort_custom(func(a:Vector2,b:Vector2):return a.x+a.y<b.x+b.y)
			for j in range(0,spans.size(),2):
				var x:=spans[j]
				var y:=spans[j+1]
				var at:=_p.size()
				for pt:Vector2 in [Vector2(x.x,y0),Vector2(y.x,y0),Vector2(x.y,y1),Vector2(y.y,y1)]:
					_vertex(origin+r*_mark_pos(pt)+r.z*.082,r.z,ink,Vector2(pt.y,pt.x)*.037)
				_pair(at,at+1,at+2,at+3)

# Two swatches of felt sewn over the launch poles. Keep a real edge even
# when viewed along the lower road, where the flags turn almost edge-on.
func _streamer(at:Vector3,r:Basis,side:float)->void:
	var shell:=r.x*.006
	for k in 12:
		var s:=float(k)/12.
		var t:=float(k+1)/12.
		var a:=at+r*Vector3(.45*s*side,3.+.27*sin(5.*s),2.41*s)
		var b:=at+r*Vector3(.45*t*side,3.+.27*sin(5.*t),2.41*t)
		var c:=a-r.y*.29
		var d:=b-r.y*.29
		var u:=Vector2(.0,1.93*s)
		var v:=Vector2(.0,1.93*t)
		var w:=Vector2(1.,1.93*s)
		var h:=Vector2(1.,1.93*t)
		var front:=Color("ffac36" if k%4<2 else "f55431")
		var hem:=front.darkened(.36)
		_flag_triangle(a-shell,b-shell,c-shell,u,v,w,front)
		_flag_triangle(c-shell,b-shell,d-shell,w,v,h,front)
		_flag_triangle(a+shell,c+shell,b+shell,u,w,v,front)
		_flag_triangle(c+shell,d+shell,b+shell,w,h,v,front)
		_flag_triangle(a+shell,b+shell,a-shell,u,v,u,hem)
		_flag_triangle(b+shell,b-shell,a-shell,v,v,u,hem)
		_flag_triangle(c-shell,d-shell,c+shell,w,h,w,hem)
		_flag_triangle(c+shell,d-shell,d+shell,w,h,h,hem)
		if k==0:
			_flag_triangle(a-shell,c-shell,a+shell,u,w,u,hem)
			_flag_triangle(c-shell,c+shell,a+shell,w,w,u,hem)
		if k==11:
			_flag_triangle(b+shell,d+shell,b-shell,v,h,v,hem)
			_flag_triangle(b-shell,d+shell,d-shell,v,h,h,hem)


func _extra(id:int)->void:
	var path:PackedFloat32Array=_route.paths[id]
	var deck:Array[PackedVector3Array]=[]
	var prior:=false
	for j in path.size()/8:
		var d:=path[j*8]
		var g:=path[j*8+4]
		var q:Vector3=_route.axis(d,id)
		var r:Basis=_route.facing(d,id)
		if id==2 and g>926. and g<969.:
			prior=false
			continue
		var width:=4.16 if id==1 else 3.94
		var ink:=Color.WHITE
		if id==1 and g>634.:ink=Color(.2,.71,.47)
		var edge:=minf(d-path[0],path[-8]-d)
		# Branches cross the main shoulder before diverging. A small reveal
		# separates the coplanar surfaces at the two ends.
		var offset:=smoothstep(.0,17.,edge)*.055
		for k in 9:
			var x:=width*(k*.25-1.)
			_vertex(q+r.x*x+Vector3.UP*(offset+_relief(d,x,1. if ink.r<.5 else .28)*smoothstep(.0,22.,edge)),r.y,ink,Vector2(x*1.36,d))
			if prior and k:
				var at:=_p.size()-1
				_pair(at-10,at-1,at-9,at)
		if id==2 and g>=913. and g<=926.:deck.append(_p.slice(_p.size()-9))
		prior=true
	_flush("Soft sand" if id==1 else "Wind window",_cork)
	for j in range(1,path.size()/8-1):
		var d:=path[j*8]
		var g:=path[j*8+4]
		if id==2 and g>926. and g<969.:continue
		var q:Vector3=_route.axis(d,id)
		var r:Basis=_route.facing(d,id)
		var ramp:=id==2 and g>=913. and g<=926.
		if ramp:
			_cut(q-r.y*.203,Vector3(7.93,.333,.61),r,.035,"a2572f" if j%2 else "bf7f45")
			for side:float in [-1.,1.]:
				_cut(q+r.x*side*3.69+r.y*.021,Vector3(.435,.256,.66),r,.034,"854022")
				_cut(q+r.x*side*3.69+r.y*.145,Vector3(.251,.084,.64),r,.023,"50fff9",true)
				if j%10==6:
					_cut(q+r.y*.082+r.x*side*.86,Vector3(2.18,.118,.416),r*Basis(Vector3.UP,-side*.51),.012,"fff692",true)
		if id==2 and g>=969. and g<=986.:
			_cut(q-r.y*.85,Vector3(7.86,1.67,.72),r,.078,"97613e")
		var clear:float=q.distance_to(_route.point(d))
		for side:float in [-1.,1.]:
			var center:=q+r.x*3.76*side
			var free:=true
			for v in range(-55,56,3):
				if center.distance_squared_to(_route.point(d+v))<45.:free=false
			if not free or (side>0. and clear<15.) or clear<8.:continue
			var at:=q+r.x*(4.05 if id==1 else 3.83)*side
			_cut(at-r.y*.862,Vector3(.22,1.72,.75),r,.032,"985945")
			if j%15==2:
				_cut(at+r.y*.38,Vector3(.165,.91,.17),r,.024,"664735")
				_cut(at+r.y*.77,Vector3(.21,.19,.21),r,.026,"ffbe3e" if id==1 else "59fff1",true)
				if ramp or (id==2 and g<926.):
					_cut(at+r.y*1.53,Vector3(.114,3.18,.119),r,.015,"774733")
					_cut(at+r.y*3.15,Vector3(.19,.23,.19),r,.015,"a6ffff",true)
					_streamer(at,r,side)
	if id==2:
		# Deep abutment beneath the first row of the landing deck.
		var start:float=_route.chain(969.3)
		var r:Basis=_route.facing(start+3.,2)
		var c:Vector3=_route.axis(start+1.,2)
		for i in 9:
			_cut(c-r.y*(.23+.346*i),Vector3(7.97,.349,2.44),r,.041,"986742" if i%2 else "ac7949")
		_landing(start)
	_flush("Launch planks and pennants",_wood)
	if deck.size()>1:_deck(deck)


# The rough track still supports the wheels. Lay the plank faces along
# those exact rows so the tyre grooves cannot poke through the timber.
func _deck(rows:Array[PackedVector3Array])->void:
	var boards:=RandomNumberGenerator.new()
	boards.seed=81429
	for j in rows.size()-1:
		# Alternate the clear cuts around the edge of the timber swatch
		# with occasional knotty heartwood. Reverse individual boards, as
		# the knots in a run of planks would otherwise line up diagonally.
		var cut:=boards.randf_range(.18,.268) if boards.randf()<.5 else boards.randf_range(.90,1.032)
		if boards.randf()<.21:cut=boards.randf()*1.28
		var start:=Vector2(cut,boards.randf()*3.2)
		var length_uv:=boards.randf_range(.55,.89)*(-1. if boards.randf()<.5 else 1.)
		var drift:=boards.randf_range(-.009,.013)
		var cross_uv:=boards.randf_range(.227,.312)
		var a:=rows[j]
		var b:=rows[j+1]
		var color:=Color("bc733e" if j%2 else "ce8a51")*boards.randf_range(.943,1.035)
		for k in 8:
			var u:=(a[k+1]-a[k]).normalized()
			var n:=u.cross(b[k]-a[k]).normalized()
			for t:float in [0.,.063,.937,1.]:
				var edge:=t==0. or t==1.
				for i in [k,k+1]:
					var p:=a[i].lerp(b[i],t)+Vector3.UP*(.007 if edge else .019)
					var shade:=.63 if edge else 1.
					_vertex(p,n,Color(color.r*shade,color.g*shade,color.b*shade),start+Vector2(t*cross_uv+drift*i,i*length_uv))
				if t>0.:
					var l:=_p.size()-4
					_pair(l,l+2,l+1,l+3)
			if k==0 or k==7:
				# A pair of shallow iron nails fixes each end to its bearer.
				var axes:=Basis(u,n,u.cross(n).normalized())
				var across:=.687 if k==0 else .313
				var near:=a[k].lerp(a[k+1],across)
				var far:=b[k].lerp(b[k+1],across)
				for edge:float in [.292,.708]:
					var pin:=near.lerp(far,edge)+Vector3.UP*.019+u*(edge-.5)*.147
					_turned(pin,axes,PackedVector2Array([Vector2(.032,-.012),
						Vector2(.032,.001),Vector2(.025,.006),Vector2(0.,.006)]),
						["46362f","a07b59","77634f"],10,STEEL)
	_flush("Wind window decking",_wood)

# Seen from the air at Wind Window. Carry the same timber joinery down
# from the upper road and put a pair of lights on the actual touchdown lip.
# The braces never touch the collision mesh or the moving wheel probes.
func _landing(start:float)->void:
	var state:=_rng.state
	var r:Basis=_route.facing(start,2)
	var c:Vector3=_route.axis(start,2)
	for side:float in [-1.,1.]:
		var edge:=c+side*3.83*r.x
		_cut(edge+Vector3.UP*.26,Vector3(.216,1.42,.25),r,.037,"643928")
		_cut(edge+Vector3.UP*.79,Vector3(.27,.196,.27),r,.042,"72fff5",true)
		_cut(edge+Vector3.UP*.926,Vector3(.3,.09,.3),r,.023,"df993d")
		for j in 6:
			var at:Vector3=_route.axis(start+.87*j,2)+side*3.69*_route.facing(start+.87*j,2).x
			_cut(at-r.y*.066,Vector3(.38,.192,.89),r,.027,"f4c266" if j%2 else "b74626")
	var a:float=_route.chain(943.)
	var b:float=_route.chain(970.)
	var spans:=ceili((b-a)/3.12)
	for j in spans:
		var d:=lerpf(a,b,float(j)/spans)
		var e:=lerpf(a,b,float(j+1)/spans)
		var p:Vector3=_route.point(d,-6.52)
		var q:Vector3=_route.point(e,-6.52)
		_beam(p+Vector3.UP*.44,q+Vector3.UP*.44,Vector3.UP,.17,.16,.03,"bc8958")
		_cut(p+Vector3.UP*.20,Vector3(.24,.91,.24),_route.frame(d),.038,"926342")
		if j%3==0:_cut(p+Vector3.UP*.68,Vector3(.24,.104,.24),_route.frame(d),.016,"85dfec",true)
		_beam(p-Vector3.UP*.19,q-Vector3.UP*.19,Vector3.UP,.42,.35,.037,"a06438")
		_beam(p-Vector3.UP*.47,q-Vector3.UP*.47,Vector3.UP,.32,.25,.026,"673e27")
		_beam(p-Vector3.UP*.28,p-Vector3.UP*4.25,_route.frame(d).x,.41,.43,.043,"81482d")
		_beam(p-Vector3.UP*2.74,q-Vector3.UP*.416,Vector3.UP,.27,.25,.032,"ae7041")
		_cut(p-Vector3.UP*.36,Vector3(.52,.135,.55),_route.frame(d),.02,"56402f")
	_cut(_route.point(b,-6.52,.2),Vector3(.24,.91,.24),_route.frame(b),.038,"926342")
	_rng.state=state

func _reflectors()->void:
	for i in ceili(_length/10.):
		var d:=i*10.
		if minf(d,_length-d)<16.:continue
		var r:Basis=_route.frame(d)
		for side:float in [-1.,1.]:
			if side<0. and _route.in_fork(d):continue
			if _verges.clear(d,side,8.):continue
			var at:Vector3=_route.point(d,side*5.75)
			var mounted:=_needs_rail(d,side,_left_exposure if side<0. else _right_exposure)
			if not mounted:
				_sawn(at+r.y*.152,Vector3(.176,.56,.181),r,.013,"9d6137")
				_cut(at+r.y*.129,Vector3(.191,.066,.197),r,.008,"d98d37",false,PAINT)
			else:
				# A brass foot fastens the lens on top of the split rail.
				at+=r.y*.416
			_turned(at,r,PackedVector2Array([Vector2(.112,.352),Vector2(.15,.411),Vector2(.15,.435),
				Vector2(.129,.447),Vector2(.129,.568),Vector2(.154,.578),Vector2(.154,.61),
				Vector2(.087,.668),Vector2(0.,.668)]),["784425","d59b49","4d3322","69dbf4","85502a",
				"e4a14b","a55832","87442b"],12)
			# The lamp is caged in four copper straps. Their ends nest in
			# the top and bottom rings instead of floating above the lens.
			var state:=_rng.state
			for strut in 4:
				var z:=r*Basis(Vector3.UP,(strut+.5)*.5*PI)
				_cut(at+z*Vector3(0.,.507,.131),Vector3(.018,.145,.021),z,.003,"85603b",false,BRASS)
			_turned(at,r,PackedVector2Array([Vector2(.038,.662),Vector2(.042,.678),
				Vector2(.032,.693),Vector2(0.,.693)]),["664025","ad7542","e6ac58"],8)
			_rng.state=state
	_flush("Moonlit trail markers",_wood)

# Small washboard ridges and two broken wheel ruts, represented in geometry.
func _relief(d:float,x:float,sand:float)->float:
	var side:=smoothstep(3.36,5.67,absf(x))
	var coord:=TAU*d/_length
	var rut:=absf(absf(x+.21*sin(coord*17.)+.13*sin(coord*33.))-1.84)
	var trough:=1.-smoothstep(.08,.41,absf(rut-.74))
	var wave:=sin(coord*77.+x*.67)*.46+sin(coord*173.-x*1.57)*.25
	wave+=.23*sin(coord*262.+x*.54)+.18*sin(coord*359.-x*1.74)
	return (wave*(.041+.058*side+.034*sand)-.023*trough)*(1.-smoothstep(5.7,6.42,absf(x)))
