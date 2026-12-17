extends Node3D
## Hidden Valley. Distances for the exposed rims and switchbacks are stations
## on the NPS trace. The packed tread, low retaining walls and split rails
## share the actual banked frame of the race line.

const Verges:=preload("res://verges.gd")
var _verges:Verges
const DIM := 6.42
const AXES := [Vector3.RIGHT, Vector3.UP, Vector3.BACK]
var tread:=preload("tread.gd").new()
var _route:RefCounted
var _length:float
var _left_exposure:Array[Vector2]=[]
var _right_exposure:Array[Vector2]=[]
var _folds:Array[Vector2]=[]
var _streamers:=PackedFloat32Array()
var _rail_mounts:Dictionary={}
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
	_dress_finish("Hidden Valley • start and finish")


# Two cuts of felt share the same posts and braided cord on the race line.
# Keep each span in local space so a hidden row costs no draw, and retain
# the separate launch and finish streamers in their original world space.
func _dress_finish(label:String)->void:
	_reflectors()
	_directions()
	var rigging:=_flags
	var cloth:Array[ArrayMesh]=[]
	var poles:ArrayMesh
	for i in _streamers.size():
		var station:=_streamers[i]
		var index:=i%2
		if index>=cloth.size():
			_flags=SurfaceTool.new()
			_flags.begin(Mesh.PRIMITIVE_TRIANGLES)
			_span(Vector3.ZERO,Basis.IDENTITY,int(station))
			_flags.index()
			cloth.append(_flags.commit())
			if index==0:poles=_panel_mesh()
			else:_discard_geometry()
		# Even the centre flag clears the raised chase camera on each side
		# of a crest. Extend the post beneath the socket by the same amount.
		var location:=Transform3D(_route.frame(station),_route.point(station,.0,6.68))
		for layer in 2:
			var support:=MeshInstance3D.new()
			support.mesh=poles if layer==0 else cloth[index]
			support.material_override=_wood if layer==0 else _cloth
			support.name=("Bunting supports " if layer==0 else "Supply pennants ")+str(i+1)
			support.transform=location
			support.extra_cull_margin=.33
			add_child(support)
	_flags=rigging
	_gate()
	_flush(label,_wood)
	var flags:=MeshInstance3D.new()
	flags.name="Travelling pennants"
	_flags.index()
	flags.mesh=_flags.commit()
	flags.material_override=_cloth
	flags.extra_cull_margin=.4
	add_child(flags)


func animate(t:float) -> void:
	_cloth.set_shader_parameter("sec",t)


# One shared material for all rigid roadside details. The per-vertex code in
# COLOR.a is constant across each face. UV distances are in local metres.
const WALL:=.25
const BLOCK:=.52
const AMBER:=.61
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
	}else if(code<.63){
		float glass=pow(max(dot(normalize(NORMAL),VIEW),0.),4.)*(1.-smoothstep(.03,.538,abs(uv.y-.5)));
		emit=vec3(.19)+vec3(3.61,3.15,1.13)*glass+vec3(.79,.81,.62)*pow(glass,5.);
		base*=.69+.38*chips+.225*lines;
		rough=.18;
		spec=.64;
		h=.0006*grain.b;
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
		float luma=.202+1.48*grain.r;
		if(paint) luma=mix(luma,1.,.39);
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
	float phase=sec*5.5+1.8*VERTEX.x-1.7*VERTEX.z+.33*MODEL_MATRIX[3].x;
	vec3 gust=vec3(.117*cos(phase),.046*sin(phase*.86),.157*sin(phase)-.098);
	VERTEX.xyz+=gust*UV.y;
}
void fragment() {
	float nap=texture(felt,UV*vec2(1.34,1.51)).r;
	float edge=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),2.);
	vec3 ink=clamp(COLOR.rgb,vec3(0.),vec3(1.));
	vec3 a=dFdx(VERTEX),b=dFdy(VERTEX);
	vec3 u=cross(b,NORMAL),v=cross(NORMAL,a);
	float area=dot(a,u);
	vec3 slope=(dFdx(nap)*u+dFdy(nap)*v)*.00062*sign(area)/max(abs(area),.00000001);
	NORMAL=normalize(NORMAL-slope*inversesqrt(1.+2.9*dot(slope,slope)));
	ALBEDO=pow(ink,vec3(2.2))*(.366+1.137*nap)+edge*vec3(.094,.064,.034);
	// Warm light carried through the wool. The pile catches grazing light.
	EMISSION=ALBEDO*vec3(.127,.125,.118);
	SPECULAR=.067;
	ROUGHNESS=.94;
	RIM=.366;
	RIM_TINT=.76;
}
"""
	_cloth.shader=wool
	_cloth.set_shader_parameter("felt",_tile("res://felt.dat",1024,Image.FORMAT_L8))


func _panel_mesh(start:=0,lods:Dictionary={})->ArrayMesh:
	var data:=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=_p
	data[Mesh.ARRAY_NORMAL]=_n
	data[Mesh.ARRAY_COLOR]=_tint
	data[Mesh.ARRAY_TEX_UV]=_uv
	data[Mesh.ARRAY_INDEX]=_idx if start==0 else _idx.slice(start)
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data,[],lods)
	_discard_geometry()
	return mesh


func _discard_geometry()->void:
	_p.clear()
	_n.clear()
	_uv.clear()
	_tint.clear()
	_idx.clear()


func _flush(label:String,material:ShaderMaterial) -> void:
	if _p.is_empty():return
	var element:=MeshInstance3D.new()
	if material==_cork:
		element.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tread.index_strip(_p,_idx)
	element.mesh=_panel_mesh()
	element.material_override=material
	element.name=label
	add_child(element)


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


# Shared fittings for the start arch and the travelling race furniture.
# Transport a circular cross-section along a path for forged bails and braid.
func _wire(points:PackedVector3Array,normal:Vector3,radius:float,paint:String,finish:float,sides:=5)->void:
	var color:=Color(paint)
	color.a=finish
	var distance:=0.
	for k in points.size():
		var axis:=(points[mini(points.size()-1,k+1)]-points[maxi(0,k-1)]).normalized()
		var tangent:=normal.cross(axis).normalized()
		var up:=axis.cross(tangent)
		if k>0:distance+=points[k].distance_to(points[k-1])
		var start:=_p.size()
		for i in sides:
			var n:=up*cos(TAU*i/sides)+tangent*sin(TAU*i/sides)
			_vertex(points[k]+n*radius,n,color,Vector2(float(i)/sides,distance))
		if k:
			for i in sides:
				var a:=start+i
				var b:=start+(i+1)%sides
				_pair(a-sides,b-sides,a,b)


func _bail(origin:Vector3,r:Basis,radius:float,wire:float,steps:int)->void:
	var path:=PackedVector3Array()
	for k in steps+1:
		path.append(origin+radius*(r.x*sin(TAU*k/steps)-r.y*cos(TAU*k/steps)))
	_wire(path,r.z,wire,"d9923c",BRASS)


func _globe(origin:Vector3,q:Basis,sides:int)->void:
	var col:=Color("ec9928")
	col.a=AMBER
	var segments:=8
	for row in segments+1:
		var v:=row/float(segments)
		var a:=(v-.5)*1.73
		var ring:=_p.size()
		for k in sides:
			var x:=cos(TAU*k/sides)
			var z:=sin(TAU*k/sides)
			var n:=Vector3(x*cos(a),sin(a),z*cos(a))
			var p:=Vector3(.137*n.x,.201+.146*n.y,.137*n.z)
			_vertex(origin+q*p,(q*n).normalized(),col,Vector2(float(k)/sides,v))
		if row:
			for k in sides:
				var i:=ring+k
				var h:=ring+(k+1)%sides
				_pair(i-sides,h-sides,i,h)


# An amber mantle in a blown globe. Opposite helices meet the collar
# underneath the conical shade. One set of fittings at two different scales.
func _lantern(origin:Vector3,r:Basis,large:bool)->void:
	var q:=r.scaled(Vector3.ONE*(1.94 if large else 1.))
	var sides:=24 if large else 14
	_turned(origin,q,PackedVector2Array([
		Vector2(.104,-.046),Vector2(.11,-.034),Vector2(.11,.026),Vector2(.118,.032),
		Vector2(.115,.046),Vector2(.088,.05),Vector2(.082,.068),Vector2(.104,.083),
		Vector2(.104,.09),Vector2(.085,.097),Vector2(.0,.097)]),
		["71432b","c38a42","fcd276","bd783c","825028","714228","875732","ecc071","855532","752f12"],sides)
	_globe(origin,q,sides)
	_turned(origin,q,PackedVector2Array([
		Vector2(0.,.312),Vector2(.171,.311),Vector2(.174,.318),Vector2(.164,.328),
		Vector2(.071,.397),Vector2(.063,.416),Vector2(.036,.416),
		Vector2(.028,.438),Vector2(0.,.444)]),
		["77401e","ac4e22","f4a550","b86034","e8a74b","a77031","edb95b","a06434"],sides)
	for side:float in [-1.,1.]:
		for s:float in [-1.,1.]:
			var path:=PackedVector3Array()
			var count:=11 if large else 7
			for j in count+1:
				var t:=float(j)/count
				var a:=(t-.5)*1.79*side
				var rad:=(.092+.055*sin(PI*t))*(1. if side<0 else 1.035)
				path.append(origin+q*Vector3(rad*sin(a),.09+.224*t,rad*cos(a)*s))
			_wire(path,q.z.normalized(),.0098 if large else .0051,"985525",BRASS,5 if large else 3)
	_bail(origin+q.y*.487,r,.114 if large else .059,.015 if large else .008,20 if large else 14)
	for face in (8 if large else 4):
		var band:=q*Basis(Vector3.UP,TAU*face/(8 if large else 4))
		_turned(origin+band.z*.105,Basis(band.x,band.z,-band.y),PackedVector2Array([
			Vector2(.018,0.),Vector2(.02,.012),Vector2(.0,.02)]),["a96529","e8ae5d"],6)


# Rope follows a twisted, three-strand lay. The light and dark filaments
# stay separate in the silhouette, including where the knot turns the post.
func _braid(path:PackedVector3Array,normal:Vector3,radius:float,turns:float,teal:=false)->void:
	for j in 3:
		var strand:=PackedVector3Array()
		for k in path.size():
			var axis:=(path[mini(path.size()-1,k+1)]-path[maxi(0,k-1)]).normalized()
			var a:=TAU*(j/3.+turns*k/(path.size()-1))
			strand.append(path[k]+radius*.475*(normal*cos(a)+axis.cross(normal).normalized()*sin(a)))
		_wire(strand,normal,radius*.60,["ffe2a1","deab65","508781" if teal else "ecc283"][j],HEMP)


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
		_beam(at+kerf,next-kerf,r.y,.221,.247,.018,"a3592e",WOOD,true)
		# Rail geometry follows straight chords through a bend. Mount the
		# marker on the actual top face and move it off the post splice.
		var mark:=ceili(d*.1)
		if mark*10.<e:
			var along:=(at-next).normalized()
			var across:=r.y.cross(along).normalized()
			var frame:=Basis(across,along.cross(across),along)
			var fraction:=clampf(inverse_lerp(d,e,mark*10.),.23,.77)
			var position_on_rail:=at.lerp(next,fraction)+frame.y*.167
			_rail_mounts[mark*int(side)]=Transform3D(frame,position_on_rail)
		_beam(foot-r.y*.092,end-far.y*.092,r.y,.33,.299,.032,"854326")


func _needs_rail(d:float,side:float,spans:Array[Vector2]) -> bool:
	if side<0. and _route.in_fork(d):return false
	if _verges.clear(d,side,3.8):return false
	var turn:float=_route.curve(d)*side
	return minf(d,_length-d)<23. or (_inside(d,spans) and turn<.77) or (_inside(d,_folds) and turn<-.55)


func _post(foot:Vector3,r:Basis,side:float,decorated:bool) -> void:
	var face:=r*Basis(Vector3.UP,-side*PI*.5)
	_sawn(foot+r.y*.514,Vector3(.33,1.346,.33),r,.026,"a65e35")
	var bolt:=foot+r.y*.663
	var pivot:=_rng.state
	# Two brass nuts draw each split rail against a blackened splice plate.
	_cut(bolt+face.z*.277,Vector3(.376,.198,.045),face,.016,"554135",false,STEEL)
	for dx:float in [-.101,.101]:
		var b:=bolt+face.x*dx+face.z*.300
		var axis:=Basis(face.x,face.z,-face.y)
		_turned(b,axis,PackedVector2Array([Vector2(.055,-.003),Vector2(.061,.027),
			Vector2(.048,.045),Vector2(0.,.045)]),["c6762a","f8bd57","d9973a"],6)
		_turned(bolt+face.x*dx,Basis(axis.x,-axis.y,-axis.z),PackedVector2Array([
			Vector2(.045,.148),Vector2(.045,.178),Vector2(0.,.193)]),["806042","b57d49"],8,STEEL)
	_cut(foot+r.y*.864,Vector3(.341,.070,.341),face,.006,"388783",false,PAINT)
	if decorated:
		for turn in 2:
			var cord:=PackedVector3Array()
			for k in 89:
				var phi:=TAU*k/88.
				var x:=cos(phi)
				var z:=sin(phi)
				var f:=.184*pow(pow(absf(x),6.)+pow(absf(z),6.),-1./6.)
				cord.append(foot+r*Vector3(f*x,.968+turn*.059+.008*sin(3.*phi),f*z))
			_braid(cord,r.y,.031,11.,true)
	else:
		for i in 2:
			_cut(foot+r.y*(.976+i*.057),Vector3(.388,.057,.388),face,.022,
				"f6d697" if i==0 else "d8ab72",false,HEMP)
	_rng.state=pivot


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
		_sawn(c+r*Vector3(side*.915*width,.916+extra*.5,-.144),Vector3(.31,2.165+extra,.256),r,.027,"ab673f")
	c+=r.y*extra
	for i in 3:
		var paint:String=["e5b379","ffce89","ecaf70"][i]
		var shift:float=[.012,-.015,.003][i]
		_sawn(c+r*Vector3(shift,1.292+i*.298,.0),Vector3((2.287+.011*i)*width,.292,.156),r,.011,paint)
	var state:=_rng.state
	for side:float in [-1.,1.]:
		var x:=side*.943*width
		_sawn(c+r*Vector3(0.,1.59+.521*side,.0),Vector3(2.286*width,.152,.155),r,.024,"335430",PAINT)
		for sign_y:float in [-1.,1.]:
			var y:=1.59+.517*sign_y
			var head:=c+r*Vector3(x,y,.074)
			_turned(head,Basis(r.x,r.z,-r.y),PackedVector2Array([
				Vector2(.063,-.004),Vector2(.065,.009),Vector2(.054,.035),Vector2(.036,.056),
				Vector2(0.,.061)]),["734821","d79136","ffbf55","e79439"],12)
			_stud(c+r*Vector3(x,y,-.265),r*Basis(Vector3.UP,PI),.052)
	for x:float in [-.619,0.,.619]:
		_chevron(c+r*Vector3(x*width,1.59,0.),r,direction)
	_rng.state=state


# Rout each plank independently. The arrows retain a raised lip but the
# gaps between boards and cross-board grain continue right through them.
func _chevron(center:Vector3,r:Basis,direction:float)->void:
	var back:=Color("822c15")
	var lip:=Color("e45124")
	var face:=Color("ba3921")
	back.a=PAINT
	lip.a=PAINT
	face.a=PAINT
	for interval:Vector2 in [Vector2(-.414,-.154),Vector2(-.144,.0),
			Vector2(.0,.144),Vector2(.154,.414)]:
		var seed:=Vector2(_rng.randf(),_rng.randf())
		var corners:=PackedVector2Array()
		var top:=PackedVector2Array()
		for end in [0,1]:
			var y:=interval[end]
			var z:=y-signf(y)*.002
			for side:float in [-1.,1.]:
				var x:=(.151-.743*absf(y)+.147*side)*direction
				var a:=(.151-.743*absf(z)+.140*side)*direction
				corners.append(Vector2(x,y))
				top.append(Vector2(a,z))
		var first:=_p.size()
		for v in top:
			_vertex(center+r*Vector3(v.x,v.y,.088),r.z,face,Vector2(v.y,v.x)+seed)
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
				_vertex(center+r*Vector3(pt.x,pt.y,.077),n,back,uv-Vector2(.017,.0))
				_vertex(center+r*Vector3(pt.x,pt.y,.082),n,back,uv)
				_vertex(center+r*Vector3(v.x,v.y,.088),(n+r.z).normalized(),lip,uv+Vector2(.012,0.))
			var j:=_p.size()-6
			for i in [j,j+1]:
				if direction>0.:_pair(i,i+1,i+3,i+4)
				else:_pair(i+3,i+4,i,i+1)


func _span(origin:Vector3,r:Basis,phase:int) -> void:
	var state:=_rng.state
	for side:float in [-1.,1.]:
		var at:=origin+r.x*6.015*side
		var leg:=r*Basis(Vector3.BACK,side*.055)
		_turned(at,leg,PackedVector2Array([Vector2(.128,-6.95),Vector2(.108,-.47),Vector2(.087,.359),
			Vector2(.069,.381),Vector2(.0,.381)]),["97512b","b36736","da9856","efb77d"],11,WOOD)
		_sawn(at-leg.y*6.421,Vector3(.32,.86,.32),leg,.033,"8c4c2d")
		_cut(at-leg.y*6.099,Vector3(.343,.121,.343),leg,.015,"735949",false,STEEL)
		_stud(at-leg.y*6.092+leg.z*.17,leg,.044)
		# Cotton turns around the taper and ends in a short silk tassel.
		var path:=PackedVector3Array()
		for k in 121:
			var t:=k/120.
			path.append(at+leg*Vector3(.129*cos(t*TAU*3.),(t-.5)*.208,.129*sin(t*TAU*3.)))
		_braid(path,leg.y,.039,12.)
		path.clear()
		for k in 37:
			var t:=k/36.
			path.append(at+r*Vector3(side*(.081+.384*t),-.023-.5*t*t,.075*t))
		_braid(path,r.z,.028,4.)
		var knot:=path[-1]
		_turned(knot,leg,PackedVector2Array([Vector2(.039,-.029),Vector2(.051,-.018),
			Vector2(.051,.018),Vector2(.039,.029)]),["ba843f","e1ac67","a16c34"],9,HEMP)
		for k in 7:
			var end:=knot+leg*Vector3(.053*cos(TAU*k/7.),-.129,.053*sin(TAU*k/7.))
			_wire(PackedVector3Array([knot,end]),r.z,.009,"f7d194",HEMP,4)
		_rng.state=state
	for side:float in [-1.,1.]:
		_cord(origin+r.x*side*6.015,origin+r.x*side*5.623,r)
	_string(origin,r,11.246,.78,1.032,phase)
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
func _swatch(p:PackedVector3Array,n:PackedVector3Array,uv:PackedVector2Array,i:int,w:int,dye:Color,reverse:bool)->void:
	_flags.set_color(dye)
	var order:=[i,i+w,i+1,i+w,i+w+1,i+1] if reverse else [i,i+1,i+w,i+w,i+1,i+w+1]
	for k:int in order:
		_flags.set_normal(n[k])
		_flags.set_uv(uv[k])
		_flags.add_vertex(p[k])
# A fabric patch is pinned in the developed sheet and follows the fold
# below it. Position and wind weight are both interpolated on the triangle.
var _seam_points:=PackedVector3Array()
var _seam_normal:=PackedVector3Array()
var _seam_uv:=PackedVector2Array()
var _seam_cols:=PackedFloat32Array()
var _seam_rows:=PackedFloat32Array()
func _press(q:Vector2,relief:float)->void:
	var v:=q.y
	var u:=clampf(.5+q.x/(1.-.978*v),.002,.998)
	var i:=0
	var j:=0
	while i+2<_seam_cols.size() and _seam_cols[i+1]<u:i+=1
	while j+2<_seam_rows.size() and _seam_rows[j+1]<v:j+=1
	var t:=inverse_lerp(_seam_cols[i],_seam_cols[i+1],u)
	var h:=inverse_lerp(_seam_rows[j],_seam_rows[j+1],v)
	var w:=_seam_cols.size()
	var a:=i+j*w
	if t+h>1.:
		a+=w+1
		w=-w
		t=1.-t
		h=1.-h
	var b:=a+signi(w)
	var e:=a+w
	var p:=_seam_points[a]*(1.-t-h)+_seam_points[b]*t+_seam_points[e]*h
	var n:=(_seam_normal[a]*(1.-t-h)+_seam_normal[b]*t+_seam_normal[e]*h).normalized()
	_flags.set_normal(n)
	_flags.set_uv(Vector2(u,v))
	_flags.add_vertex(p+n*relief)
func _piece(shape:PackedVector2Array,ink:String,layer:=.0)->void:
	var col:=Color(ink)
	var delta:=Vector2(.0,.008)
	# The dark woven backing peeks out below the brighter cut edge.
	for shade in 2:
		_flags.set_color(col.darkened(.43) if not shade else col)
		var height:=.008+layer+shade*.006
		var mid:=Vector2.ZERO
		for v in shape:mid+=v
		mid=mid/shape.size()+delta
		for i in shape.size():
			var a:=delta+shape[i]
			var b:=delta+shape[(i+1)%shape.size()]
			if maxf(a.distance_to(b),mid.distance_to(a))>.15:
				var x:=(mid+a)*.5
				var y:=(mid+b)*.5
				var z:=(a+b)*.5
				for q in [mid,x,y,x,a,z,y,z,b,x,z,y]:
					_press(q,height)
			else:
				_press(mid,height)
				_press(a,height)
				_press(b,height)
		delta=Vector2.ZERO
func _patch(kind:int)->void:
	match kind:
		1,3:
			var s:=.63 if kind==3 else 1.
			var x:=-.184 if kind==3 else .0
			var y:=.144 if kind==3 else .115
			_piece(PackedVector2Array([Vector2(x-.041*s,y+.28*s),Vector2(x+.041*s,y+.28*s),
				Vector2(x+.041*s,y+.415*s),Vector2(x-.041*s,y+.415*s)]),"75432d")
			for j in 3:
				var w:=s*(.181-j*.031)
				var bottom:=y+s*(.336-j*.102)
				_piece(PackedVector2Array([Vector2(x,bottom-.167*s),Vector2(x+w,bottom),
					Vector2(x-w,bottom)]),["35572a","547435","809541"][j],.006*(j+1))
		2:
			var shape:=PackedVector2Array()
			for k in 16:shape.append(Vector2(-.191,.176)+Vector2.from_angle(k*PI/8.)*.113)
			_piece(shape,"ee6638")
			for k in 9:
				var d:=Vector2.from_angle(k*TAU/9.)
				var z:=d.orthogonal()*.009
				var a:=Vector2(-.191,.176)+d*.083
				_piece(PackedVector2Array([a+z,a-z,a+d*.066-z,a+d*.066+z]),"ffe6a5",.009)
		4:
			for i in 2:
				var x:=.20*i-.12
				var peak:=.177-.071*i
				var bottom:=.392
				_piece(PackedVector2Array([Vector2(x,peak),Vector2(x+.196,bottom),
					Vector2(x-.187,bottom)]),"c57926" if i==0 else "ad5721",i*.014)
				_piece(PackedVector2Array([Vector2(x,peak),Vector2(x+.074,peak+.10),
					Vector2(x+.021,peak+.08),Vector2(x-.013,peak+.122),
					Vector2(x-.072,peak+.096)]),"fffae7",.007+i*.014)
	if kind==3 or kind==5:
		var base:=Vector2(.125,.26) if kind==3 else Vector2(0.,.347)
		var size:=.071 if kind==3 else .089
		for j in 4:
			for k in 4:
				var a:=base+Vector2(k-2,j-2)*size
				_piece(PackedVector2Array([a,a+Vector2(size,0.),a+Vector2.ONE*size,a+Vector2(0.,size)]),
					"29241d" if (j+k)%2 else "ffe7ac")
# Broad blanket stitches fold around both faces of the cut wool. Their
# depth weights match the cloth so the thread stays seated during a gust.
func _whip(edge:int,near:int,step:int,w:int,cream:bool)->void:
	var needle:=_seam_points[edge]
	var outer:=_seam_points[edge+step]
	var n:=_seam_normal[edge]
	var along:=(_seam_points[edge+w]-needle).normalized()
	var inward:=(_seam_points[near]-needle).normalized()
	var length:=.053
	var u:=_seam_uv[edge]
	var v:=u.lerp(_seam_uv[near],clampf(length/needle.distance_to(_seam_points[near]),0.,1.))
	var col:=Color("c86241" if cream else "ffedc4")
	var last:=needle+inward*length-n*.001
	var last_uv:=v
	var cuts:=[needle+inward*length*.54+n*.009,needle+n*.009,needle-inward*.011-n*.005,
		outer-n*.009,outer+inward*length*.63-n*.008,outer+inward*length]
	var width:=along*.0082
	for i in cuts.size():
		var p:Vector3=cuts[i]
		var q:=u if i<4 else v
		var past:=last_uv
		_flag_triangle(last-width,last+width,p-width,past,past,q,col)
		_flag_triangle(p-width,last+width,p+width,q,past,q,col)
		last=p
		last_uv=q
func _loop(anchor:Vector3,r:Basis,color:String)->void:
	var path:=PackedVector3Array()
	for k in 11:
		var t:=-1.1+k*.46
		path.append(anchor+r*Vector3(.004*t,.007+.032*sin(t),.032*cos(t)))
	_wire(path,r.x,.014,color,PAINT,6)
func _cord(a:Vector3,b:Vector3,r:Basis)->void:
	var path:=PackedVector3Array()
	for k in 37:path.append(a.lerp(b,float(k)/36.))
	_braid(path,r.z,.026,4.)
func _string(origin:Vector3,r:Basis,width:float,sag:float,drop:float,phase:int) -> void:
	var large:=width>5.
	var count:=14 if large else 5
	var colors:=["c64c2b","f8b237","54672c","dc6027","ffe7b2","378185","fff0bb"]
	var clips:=["c35b34","387eb5","234928","b4412f","fce2a3","378fa3","976f6a"]
	for j in count:
		var u:=float(j)/count
		var v:=float(j+1)/count
		var a:=origin+r*Vector3(width*(u-.5),-sag*sin(PI*u),0.)
		var b:=origin+r*Vector3(width*(v-.5),-sag*sin(PI*v),0.)
		_cord(a,b,r)
		# Keep the course seed in step with the three original rope draws.
		for k in 3:_rng.randf()
		var kind:int=j%7 if large else [5,0,1,2,3][j]
		var ink:=Color(colors[kind])
		var along:=(b-a).normalized()
		var axis:=Basis(along,r.z.cross(along),r.z)
		for end:float in [.079,.921]:_loop(a.lerp(b,end),axis,clips[kind])
		var roll:=.88*sin(float(phase+j)*1.79)
		var lift:=.54+.46*cos(float(phase+j)*1.663)
		var verts:=PackedVector3Array()
		var uv:=PackedVector2Array()
		var bands:=PackedFloat32Array([.007,.034,.072,.122,.194,.267,.331,.42,.492,.561,.652,.753,.84,.92,1.])
		var columns:=PackedFloat32Array([0.,.154,.34,.51,.679,.845,1.])
		var w:=columns.size()
		var last:=bands.size()-1
		var step:=bands.size()*w
		for side:float in [1.,-1.]:
			for k in bands.size():
				var h:=bands[k]
				var taper:=maxf(.0,h)
				for t in columns:
					var x:=lerpf(.048+.904*t,.497,.978*taper)
					var fold:=sin(t*8.8+.91*j+h*3.1)
					var curl:=.024*fold+.047*sin(t*4.72-.81*j+1.15*h)
					var depth:=curl*sin(PI*taper)*1.08+(.284+.123*lift)*roll*taper*taper
					var thick:float=.009 if k>2 else [.012,.021,.0135][k]
					var offset:=r*Vector3(.26*roll*taper*taper,-drop*h*(1.-.281*lift*h*h),depth+thick*side)
					verts.append(a.lerp(b,x)+offset)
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
				var color:=ink
				if k<=1:color=color.lerp(Color("ffcf87"),.22)
				_swatch(verts,normals,uv,i,w,color,false)
				_swatch(verts,normals,uv,i+step,w,color,true)
		if large:
			_seam_points=verts
			_seam_normal=normals
			_seam_uv=uv
			_seam_cols=columns
			_seam_rows=bands
			_patch(kind)
			for k in range(3,last-1):
				_whip(k*w,k*w+1,step,w,kind==4)
				_whip((k+1)*w-1,(k+1)*w-2,step,w,kind==4)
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
# Curved section in the gate's x/y plane. The laminate, scarf joints and
# lettering follow the same rise, so the inset stays flush at either end.
const ARCH_RISE:=.018

func _bow(x:float)->float:
	return -ARCH_RISE*x*x

func _arch(c:Vector3,r:Basis,half_width:float,h:float,d:float,bevel:float,paint:String,finish:float,carved:=false)->void:
	# Trace the cross-section counter-clockwise as seen from the end.
	var cap:=bevel
	var contour:=PackedVector2Array([
		Vector2(-h+cap,d),Vector2(h-cap,d),Vector2(h-cap*.28,d-cap*.28),
		Vector2(h,d-cap),Vector2(h,-d+cap),Vector2(h-cap*.28,-d+cap*.28),
		Vector2(h-cap,-d),Vector2(-h+cap,-d),Vector2(-h+cap*.28,-d+cap*.28),
		Vector2(-h,-d+cap),Vector2(-h,d-cap),Vector2(-h+cap*.28,d-cap*.28)])
	var count:=contour.size()
	var tint:=Color(paint)
	tint.a=finish
	var seed:=Vector2(_rng.randf()*2.,_rng.randf()*3.)
	var sections:=52
	var chamfer:=cap*.59
	var end_pos:=half_width-chamfer
	for k in range(-1,sections+2):
		var end:=k<0 or k>sections
		var x:float=signi(k)*half_width if end else lerpf(-end_pos,end_pos,float(k)/sections)
		var u:=0.
		var start:=_p.size()
		for j in count:
			var p:=contour[j]
			var delta:=contour[(j+1)%count]-p
			var chord:=delta.normalized()+(p-contour[(j+count-1)%count]).normalized()
			if (j%3)==0:chord+=delta.normalized()
			if (j%3)==1:chord+=(p-contour[(j+count-1)%count]).normalized()
			var n:=Vector3(2.*ARCH_RISE*x*(-chord.y),-chord.y,chord.x).normalized()
			# Slightly tapered ends on the inset sign.
			if carved:
				p.y*=1.-.075*pow(absf(x)/half_width,3.)
				if finish==PAINT:
					var t:=maxf(0.,1.-pow(absf(x)/half_width,20.))
					p.y*=.39+.61*sqrt(t)
			if end:
				p*=Vector2(1.-chamfer/h,1.-chamfer/d)
				n=(n+Vector3.RIGHT*signf(x)*.92).normalized()
			var col:=tint
			if j%3==2:
				col=col.lerp(Color("ffce82"),.13)
				col.a=finish
			_vertex(c+r*Vector3(x,_bow(x)+p.x,p.y),r*n,col,seed+Vector2(u,x))
			u+=delta.length()
		if k>=0:
			for j in count:
				var a:=start+j
				var b:=start+(j+1)%count
				_pair(a-count,b-count,a,b)
		if end:
			var base:=_p.size()
			for v in contour:
				var q:=v*Vector2(1.-chamfer/h,1.-chamfer/d)
				if carved:q.y*=.925*(.39 if finish==PAINT else 1.)
				var col:=tint
				col.a=RINGS
				_vertex(c+r*Vector3(x,_bow(x)+q.x,q.y),r.x*signf(x),col,q)
			for j in range(1,count-1):
				if x<0.:_idx.append_array(PackedInt32Array([base,base+j+1,base+j]))
				else:_idx.append_array(PackedInt32Array([base,base+j,base+j+1]))


# Extruded outlines on the face of the gate, including the Alpine skyline
# and the individual radial wedges of the cedar sun.
func _relief_panel(c:Vector3,r:Basis,shape:PackedVector2Array,depth:float,color:String,finish:=PAINT)->void:
	var front:=Color(color)
	front.a=finish
	var side:=front.darkened(.28)
	side.a=finish
	var base:=_p.size()
	for q in shape:
		_vertex(c+r*Vector3(q.x,q.y,depth),r.z,front,Vector2(q.y,q.x))
	var triangles:=Geometry2D.triangulate_polygon(shape)
	for i in range(0,triangles.size(),3):
		_idx.append_array(PackedInt32Array([base+triangles[i],base+triangles[i+2],base+triangles[i+1]]))
	var orientation:=1. if not Geometry2D.is_polygon_clockwise(shape) else -1.
	for j in shape.size():
		var a:=shape[j]
		var b:=shape[(j+1)%shape.size()]
		var u:=(b-a).normalized()
		var n:=(r.x*u.y-r.y*u.x)*orientation
		var start:=_p.size()
		for q in [a,b]:
			_vertex(c+r*Vector3(q.x,q.y,0.),n,side,Vector2(q.y,q.x))
			_vertex(c+r*Vector3(q.x,q.y,depth),n,side,Vector2(q.y+depth,q.x))
		if orientation>0.:_pair(start,start+1,start+2,start+3)
		else:_pair(start,start+2,start+1,start+3)


func _sunrise(c:Vector3,r:Basis)->void:
	# Backing board, recessed heart and a halo assembled from nine wedges.
	for layer in 2:
		var arc:=PackedVector2Array()
		var radius:float=[1.07,.740][layer]
		for j in range(37):
			arc.append(Vector2(cos(j*PI/36.),sin(j*PI/36.))*radius)
		_relief_panel(c+r.z*(.04*layer),r,arc,.113+.026*layer,["6c351d","ffba49"][layer])
	for j in 9:
		var ray:=PackedVector2Array()
		for k in 5:
			var angle:=PI*(j+.026+.237*k)/9.
			ray.append(Vector2(cos(angle),sin(angle))*1.08)
		for k in 5:
			var angle:=PI*(j+.974-.237*k)/9.
			ray.append(Vector2(cos(angle),sin(angle))*.757)
		_relief_panel(c+r.z*.108,r,ray,.090,"bd572c" if j%2 else "dc6730")
	var high:=PackedVector2Array([
		Vector2(-2.21,-.084),Vector2(-1.78,.105),Vector2(-1.51,.024),Vector2(-1.17,.17),
		Vector2(-.89,.07),Vector2(-.63,.239),Vector2(-.48,.172),Vector2(-.057,.502),
		Vector2(.397,.144),Vector2(.59,.238),Vector2(.84,.135),Vector2(1.149,.261),
		Vector2(1.52,.029),Vector2(1.79,.122),Vector2(2.23,-.084),Vector2(2.23,-.28),Vector2(-2.21,-.28)])
	_relief_panel(c+r.z*.196,r,high,.083,"254834")
	_relief_panel(c+r.z*.276,r,PackedVector2Array([Vector2(-.294,.312),Vector2(-.057,.502),
		Vector2(.173,.324),Vector2(.01,.367),Vector2(-.084,.318),Vector2(-.141,.352)]),.02,"f5dba6")
	_relief_panel(c+r.z*.275,r,PackedVector2Array([Vector2(-1.48,-.015),Vector2(-.75,.105),
		Vector2(-.5,.034),Vector2(-.19,.124),Vector2(.12,.049),Vector2(.636,.141),
		Vector2(.839,.08),Vector2(1.135,.172),Vector2(1.689,-.061),Vector2(1.689,-.207),Vector2(-1.48,-.207)]),.04,"436649")


func _race_flag(base:Vector3,r:Basis,side:float)->void:
	_turned(base,r,PackedVector2Array([Vector2(.021,.0),Vector2(.021,.658),
		Vector2(.045,.693),Vector2(0.,.723)]),["573b29","ecb749","915223"],8)
	for x in 6:
		for y in 3:
			var at:=_p.size()
			var ink:=Color("fff5d4" if (x+y)%2 else "1b2420")
			ink.a=PAINT
			for i in 2:
				for j in 2:
					var u:=float(x+i)/6.
					var v:=float(y+j)/3.
					var pt:=Vector3(u*side*.47,.34+v*.279+.046*sin(u*6.),.082*sin(u*7.))
					_vertex(base+r*pt,r.z,ink,Vector2(v,u))
			if side>0.:_pair(at,at+1,at+2,at+3)
			else:_pair(at,at+2,at+1,at+3)


func _gate_post(pier:Vector3,r:Basis,side:float)->void:
	# A debarked cedar trunk with bevelled crown and iron shoe.
	_turned(pier,r,PackedVector2Array([Vector2(.643,-.32),Vector2(.643,.12),
		Vector2(.627,1.),Vector2(.612,3.54),Vector2(.586,6.26),Vector2(.544,6.395),
		Vector2(.473,6.461),Vector2(.0,6.461)]),
		["8a4525","944830","9c4d2c","a95634","b06439","cc8457","c38551"],18,WOOD)
	_turned(pier,r,PackedVector2Array([Vector2(.649,.47),Vector2(.674,.492),Vector2(.667,.887),
		Vector2(.636,.931)]),["5e4439","433c35","866747"],18,STEEL)
	for k in 6:
		var b:=r*Basis(Vector3.UP,k*TAU/6.)
		_stud(pier+b*Vector3(0.,.69,.667),b,.076)
	var plate:=pier+r*Vector3(0.,3.737,.589)
	_sawn(plate,Vector3(.345,.47,.131),r,.036,"76402a")
	_beam(plate+r*Vector3(.0,.144,.0),plate+r*Vector3(.0,.144,.561),r.y,.081,.069,.011,"754329",BRASS)
	_stud(plate+r*Vector3(0.,-.066,.061),r,.065)
	_lantern(plate+r*Vector3(0.,-.865,.467),r,true)
	var badge:=pier+r*Vector3(0.,2.319,.608)
	_relief_panel(badge,r,PackedVector2Array([Vector2(-.49,0.),Vector2(.44,.222),Vector2(.44,-.222)]),.045,"ffb85b")
	_relief_panel(badge+r.z*.041,r,PackedVector2Array([Vector2(-.38,0.),Vector2(.38,.152),Vector2(.38,-.152)]),.028,"af4528")
	_relief_panel(badge+r.z*.067,r,PackedVector2Array([Vector2(-.09,0.),Vector2(.29,.067),Vector2(.29,-.067)]),.02,"fbe5ac")
	var pin:=pier+r*Vector3(0.,1.782,.611)
	_turned(pin,Basis(r.x,r.z,-r.y),PackedVector2Array([Vector2(.193,-.012),Vector2(.193,.044),
		Vector2(.173,.062),Vector2(0.,.062)]),["885632","efc964","316462"],12,PAINT)
	_relief_panel(pin+r.z*.061,r,PackedVector2Array([Vector2(-.122,-.06),Vector2(-.012,.115),
		Vector2(.034,.033),Vector2(.067,.061),Vector2(.131,-.06)]),.015,"fee1a6")
	# The starter's checkered marker sits in a timber outrigger on the pier.
	_sawn(pier+r*Vector3(side*.36,.921,.537),Vector3(.438,.33,.747),r,.048,"93502f")
	_stud(pier+r*Vector3(side*.372,.92,.916),r,.071)
	_race_flag(pier+r*Vector3(.53*side,.996,.87),r,-side)


# Dark tapered checks reveal the long grain at either end of the beam.
func _arch_split(origin:Vector3,r:Basis,side:float,begin:float,end:float,y:float,width:float)->void:
	var col:=Color("4e2a1b")
	col.a=WOOD
	for k in 13:
		var f:=k/12.
		var x:=side*lerpf(begin,end,f)
		var line:=y+sin(f*9.2+begin*1.27)*.012+sin(f*2.2)*.055
		for s:float in [-1.,1.]:
			_vertex(origin+r*Vector3(x,_bow(x)+line+s*width*(1.-f),.699),r.z,col,Vector2(line,x))
		var at:=_p.size()-2
		if k:
			if side>0.:_pair(at-2,at-1,at,at+1)
			else:_pair(at-2,at,at-1,at+1)


func _gate()->void:
	var c:Vector3=_route.point(0.)
	var r:Basis=_route.frame(0.)
	var state:=_rng.state
	_rng.seed=94173
	var apex:=c+r.y*6.066
	_arch(apex,r,7.445,.676,.697,.181,"974928",WOOD)
	for side:float in [-1.,1.]:
		var pier:=c+r.x*6.023*side
		_arch_split(apex,r,side,4.022,5.641,.177*side,.025)
		_arch_split(apex,r,side,7.332,6.526,-.296*side,.023)
		_arch_split(apex,r,side,4.036,5.322,-.109*side,.011)
		_gate_post(pier,r,side)
		_stud(apex+r*Vector3(6.023*side,_bow(6.023),.701),r,.334)
		var warm:=apex+r*Vector3(2.84*side,.703+_bow(2.84),.337)
		_turned(warm,r,PackedVector2Array([Vector2(.034,-.08),Vector2(.034,.187),
			Vector2(.238,.193),Vector2(.232,.243),Vector2(.097,.351),
			Vector2(.044,.354),Vector2(.027,.506),Vector2(.0,.512)]),
			["aa6828","ffc76a","815136","e2a248","763f19","dfa145","fab457"],12)
	_arch(apex+r.z*.717,r,4.09,.81,.16,.072,"8e4427",WOOD,true)
	_arch(apex+r.z*.865,r,3.797,.648,.043,.034,"264733",PAINT,true)
	for side:float in [-1.,1.]:
		_arch(apex+r*Vector3(.0,.712*side,.873),r,4.051,.078,.073,.044,"c27849",WOOD,true)
		for y:float in [-.475,.475]:
			_stud(apex+r*Vector3(3.909*side,_bow(3.909)+y,.885),r,.099)
	_wordmark(apex+r.z*.909,r)
	_sunrise(apex+r*Vector3(0.,.756,.269),r)
	# A small removable race plate sits between the two hanging strings.
	_sawn(c+r*Vector3(0.,4.862,.252),Vector3(2.79,.541,.116),r,.031,"a25933")
	for side:float in [-1.,1.]:
		var at:=c+r*Vector3(1.035*side,5.256,.26)
		_bail(at,r,.176,.029,15)
		_stud(at+r*Vector3(.0,-.209,.067),r,.058)
		for j in 5:
			for k in 2:
				var white:bool=(j+k+int(side<0.))%2==0
				_cut(c+r*Vector3(side*(.09+j*.18),4.773+k*.18,.329),Vector3(.179,.179,.04),
					r,.004,"ffedbd" if white else "232d29",false,PAINT)
		_string(c+r*Vector3(side*3.41,5.174,.11),r,4.658,.59,.414,0)
	_rng.state=state


# Condensed hand-cut cream lettering follows the arc of the beam.
# The inner contours are punched through, including the small counters in B.
const WORD:=[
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


func _mark_pos(pt:Vector2,center:float) -> Vector3:
	var x:=(lerpf(center,pt.x,.942)-144.)*.0256
	return Vector3(x,_bow(x)+(14.-pt.y)*.0245,.0)


func _wordmark(origin:Vector3,r:Basis) -> void:
	for letter in WORD.size():
		var shape:Array=WORD[letter]
		var center:float=[38.,62.,90.,116.,142.,169.,196.,223.,249.][letter]
		var ink:=Color("fff0be")
		ink.a=PAINT
		var heights:=PackedInt32Array()
		var edges:Array[Vector4]=[]
		for path:Array in shape:
			for k in range(0,path.size(),2):
				var a:=Vector2(path[k],path[k+1])
				var b:=Vector2(path[(k+2)%path.size()],path[(k+3)%path.size()])
				var left:=origin+r*_mark_pos(a,center)
				var right:=origin+r*_mark_pos(b,center)
				# Small raised painted edges catch the light.
				var n:=(right-left).cross(r.z).normalized()
				var at:=_p.size()
				for z:float in [-.012,.059]:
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
					_vertex(origin+r*_mark_pos(pt,center)+r.z*.059,r.z,ink,Vector2(pt.y,pt.x)*.037)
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
			var vertex:=q+r.x*x+Vector3.UP*(offset+_relief(d,x,1. if ink.r<.5 else .28)*smoothstep(.0,22.,edge))
			# On rejoining a banked road the straight cross section of a
			# ramp can otherwise leave a high step under just one wheel.
			# Follow the actual mesh where the two ribbons share ground.
			if edge<44.:
				var parent:float=tread.support_height(vertex)
				if is_finite(parent):
					vertex.y=lerpf(parent+.006,vertex.y,smoothstep(32.,44.,edge))
			_vertex(vertex,r.y,ink,Vector2(x*1.36,d))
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

# All lamps use one of two meshes with a second index stream for distance.
# Shared meshes let Forward+ instance only visible markers in each pass.
func _lamp_mesh(mounted:bool)->ArrayMesh:
	var low:=Vector3.UP*.427
	if not mounted:
		_cut(Vector3.UP*.16,Vector3(.159,.551,.159),Basis.IDENTITY,.012,"aa6237")
	else:low=Vector3.ZERO
	_turned(low,Basis.IDENTITY,PackedVector2Array([Vector2(.105,-.046),Vector2(.105,.097)]),
		["99612a"],6,BRASS)
	_turned(low,Basis.IDENTITY,PackedVector2Array([Vector2(.122,.09),Vector2(.122,.324)]),
		["e59427"],7,AMBER)
	_turned(low,Basis.IDENTITY,PackedVector2Array([Vector2(.173,.309),Vector2(0.,.442)]),
		["ac662d"],7,BRASS)
	var tail:=_idx.size()
	var lod:={.042:_idx.duplicate()}
	if not mounted:_lamp_post(Vector3.ZERO,Basis.IDENTITY)
	else:_lantern(Vector3.ZERO,Basis.IDENTITY,false)
	return _panel_mesh(tail,lod)


func _reflectors()->void:
	var saved:=_rng.state
	var free_lamp:=_lamp_mesh(false)
	var rail_lamp:=_lamp_mesh(true)
	_rng.state=saved
	var id:=0
	for i in ceili(_length/10.):
		var d:=i*10.
		if minf(d,_length-d)<16.:continue
		var r:Basis=_route.frame(d)
		for side:float in [-1.,1.]:
			if side<0. and _route.in_fork(d):continue
			if _verges.clear(d,side,8.):continue
			var at:Vector3=_route.point(d,side*5.75)
			var key:=i*int(side)
			var mounted:=_rail_mounts.has(key)
			var fixture:=MeshInstance3D.new()
			fixture.mesh=rail_lamp if mounted else free_lamp
			fixture.material_override=_wood
			fixture.transform=_rail_mounts[key] if mounted else Transform3D(r,at)
			fixture.name="Moonlit trail markers" if id==0 else "Trail lamp %d"%id
			add_child(fixture)
			id+=1
			# Preserve the original course seed for the following assets.
			if not mounted:
				for j in 6:_rng.randf()
	_rail_mounts.clear()


func _lamp_post(at:Vector3,r:Basis)->void:
	_sawn(at+r.y*.152,Vector3(.159,.56,.159),r,.025,"aa6237")
	_cut(at+r.y*.298,Vector3(.165,.059,.165),r,.007,"3b8881",false,PAINT)
	_lantern(at+r.y*.427,r,false)


# Small washboard ridges and two broken wheel ruts, represented in geometry.
func _relief(d:float,x:float,sand:float)->float:
	var side:=smoothstep(3.36,5.67,absf(x))
	var coord:=TAU*d/_length
	var rut:=absf(absf(x+.21*sin(coord*17.)+.13*sin(coord*33.))-1.84)
	var trough:=1.-smoothstep(.08,.41,absf(rut-.74))
	var wave:=sin(coord*77.+x*.67)*.46+sin(coord*173.-x*1.57)*.25
	wave+=.23*sin(coord*262.+x*.54)+.18*sin(coord*359.-x*1.74)
	return (wave*(.041+.058*side+.034*sand)-.023*trough)*(1.-smoothstep(5.7,6.42,absf(x)))
