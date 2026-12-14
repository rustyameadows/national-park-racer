extends Node3D
## Hidden Valley. Distances for the exposed rims and switchbacks are stations
## on the NPS trace. The packed tread, low retaining walls and split rails
## share the actual banked frame of the race line.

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
void fragment(){
	bool stone=COLOR.a<.45;
	bool brass=COLOR.a>.82 && COLOR.a<.94;
	bool enamel=COLOR.a>.46&&COLOR.a<.82;
	vec2 uv=UV;
	float t=texture(pattern,uv*vec2(.143,.055)).r;
	float lines=texture(pattern,uv*vec2(.85,.12)+.24*t).r;
	float chips=texture(grit,uv*.9).r;
	float veining=sin(uv.x*168.0+21.*t+5.*lines);
	vec3 base=COLOR.rgb*(.78+.23*t+.21*lines);
	float worn=smoothstep(.581,.704,lines*.58+chips*.42);
	base=mix(base,vec3(.492,.296,.163),worn*(brass?.12:enamel?.17:.72));
	base*=.81+.23*lines+.19*(chips-.45)+.19*t+.022*veining;
	float spec=.22;
	if(stone) {
		// Staggered dry-stone courses. The cap stones above are geometry.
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
	}
	ALBEDO=pow(clamp(base,vec3(0.),vec3(1.)),vec3(2.2));
	EMISSION=enamel?ALBEDO*(base.b>base.r ? 2.4 : .51):vec3(0.);
	if(brass){
		base=COLOR.rgb*(.92+.13*lines+.08*t);
		ALBEDO=pow(clamp(base,vec3(0.),vec3(1.)),vec3(2.2));
		spec=.43;
	}
	METALLIC=brass?.68:0.;
	ROUGHNESS=(brass?.31:enamel?.48:.76)+chips*.14;
	SPECULAR=spec;
}
"""
	_wood.shader=plank
	_wood.set_shader_parameter("pattern",grain)
	_wood.set_shader_parameter("grit",preload("cork.png"))
	var silk:=Shader.new()
	silk.code="""
shader_type spatial;
render_mode cull_disabled;
uniform float sec;
void vertex() {
	vec3 gust=vec3(.082*cos(sec*11.-VERTEX.z*3.9),.021*sin(sec*9.+VERTEX.x*4.),.11*sin(sec*8.-VERTEX.x*3.)-.17);
	VERTEX.xyz+=gust*UV.y;
}
void fragment() {
	float near_stitch=1.-smoothstep(.011,.047,fwidth(UV.y));
	float seam=step(.46,abs(UV.x-.5))*step(.08,UV.y);
	float stitch=step(.45,fract(UV.y*21.))*seam*near_stitch;
	float folded=1.-smoothstep(.019,.087,UV.y);
	ALBEDO=mix(pow(clamp(COLOR.rgb,vec3(0.),vec3(1.)),vec3(2.2)),vec3(.95,.72,.41),.59*stitch);
	ALBEDO*=1.-.22*folded;
	// Warm light through the dyed canvas.
	EMISSION=ALBEDO*vec3(.315,.295,.245);
	SPECULAR=.045;
	ROUGHNESS=.91;
}
"""
	_cloth.shader=silk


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


func _cut(c:Vector3,size:Vector3,r:Basis,radius:float,paint:String,enamel:=false) -> void:
	var half:=size*.5
	var base:=Color(paint)*_rng.randf_range(.946,1.047)
	base.a=.65 if enamel else 1.
	var axis:=size.max_axis_index()
	var u:=(axis+1)%3
	var v:=(axis+2)%3
	var seed_uv:=Vector2(_rng.randf(),_rng.randf())
	var first:=_p.size()
	for i in 24:
		var pt:=_cube[i]*half-_inset[i]*radius
		_vertex(c+r*pt,r*_norm[i],base,Vector2(pt[u]+pt[v]*.93,pt[axis])+seed_uv)
	for i in _faces:
		_idx.append(first+i)


func _beam(a:Vector3,b:Vector3,up:Vector3,width:float,height:float,radius:float,paint:String) -> void:
	var along:=(a-b).normalized()
	var across:=up.cross(along).normalized()
	var r:=Basis(across,along.cross(across),along)
	_cut((a+b)*.5,Vector3(width,height,a.distance_to(b)+.014),r,radius,paint)


# Turned fittings share the rail batch. Radius and axial position are
# specified in a profile through the spindle. Duplicate the ring at each
# hard break so a polished rim catches the sun independently of the shaft.
func _turned(c:Vector3,r:Basis,profile:PackedVector2Array,colors:Array,sides:=8)->void:
	for j in profile.size()-1:
		var a:=profile[j]
		var b:=profile[j+1]
		var slope:=Vector2(b.y-a.y,a.x-b.x).normalized()
		var color:=Color(colors[j])
		color.a=.65 if color.b>color.r else .88
		var offset:=_p.size()
		for k in sides:
			var radial:=r.x*cos(TAU*k/sides)+r.z*sin(TAU*k/sides)
			var n:=(radial*slope.x+r.y*slope.y).normalized()
			_vertex(c+radial*a.x+r.y*a.y,n,color,Vector2(float(k)/sides,a.y))
			if b.x>0.:
				_vertex(c+radial*b.x+r.y*b.y,n,color,Vector2(float(k)/sides,b.y))
		if b.x<=0.:_vertex(c+r.y*b.y,r.y.normalized(),color,Vector2(.5,b.y))
		for k in sides:
			var next:=(k+1)%sides
			if b.x<=0.:
				_idx.append_array(PackedInt32Array([offset+k,offset+next,offset+sides]))
			else:
				var i:=offset+k*2
				var h:=offset+next*2
				_pair(i,h,i+1,h+1)


func _stud(c:Vector3,r:Basis,size:float)->void:
	var axis:=Basis(r.x,r.z,-r.y).scaled(Vector3.ONE*size)
	_turned(c,axis,PackedVector2Array([Vector2(.98,-.16),Vector2(.98,.12),Vector2(.77,.28),
		Vector2(.67,.49),Vector2(0.,.49)]),["60391d","b2763a","efb552","ffda89"],6)


func _stations(pair:Vector2) -> Vector2:
	return Vector2(_route.chain(pair.x),_route.chain(pair.y))


func _inside(d:float,spans:Array[Vector2]) -> bool:
	for interval in spans:
		if d>=interval.x and d<=interval.y:return true
	return false


func _ground() -> void:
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
				_vertex(origin+basis.x*x+basis.y*_relief(s,x,0.),basis.y,Color.WHITE,Vector2(x,s))
				if j>0 and k>0:
					var at:=_p.size()-1
					_pair(at-18,at-1,at-17,at)
		_flush("Packed desert tread",_cork)
		for side:float in [-1.,1.]:
			_skirting(a,b,side,steps)
			_capstones(a,b,side)
			_split_rails(a,b,side)
		_flush("Split rails and stone",_wood)


func _skirting(a:float,b:float,side:float,steps:int) -> void:
	# Use the exact same row spacing and edge positions as the road.
	# Back the lip with a short dry-stone face that disappears into the cut.
	var tint:=Color(1.,1.,1.,.25)
	for j in steps+1:
		var d:=lerpf(a,b,float(j)/steps)
		var r:Basis=_route.frame(d)
		var lip:Vector3=_route.point(d)+r.x*(side*DIM)+r.y*_relief(d,side*DIM,.0)
		var depth:=6.2 if d>1340. and d<1560. else 3.36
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
		_beam(start.lerp(end,.013),end.lerp(start,.013),r.y,.55,2.*rise,.047,color)
		if switchback:
			_beam(start-r.y*.205,end-r.y*.205,r.y,.518,.339,.049,"99552e")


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
		_beam(at,next,r.y,.221,.247,.044,"af794c")
		_beam(foot-r.y*.092,end-far.y*.092,r.y,.33,.299,.032,"854326")


func _needs_rail(d:float,side:float,spans:Array[Vector2]) -> bool:
	if side<0. and _route.in_fork(d):return false
	var turn:float=_route.curve(d)*side
	return minf(d,_length-d)<23. or (_inside(d,spans) and turn<.77) or (_inside(d,_folds) and turn<-.55)


func _post(foot:Vector3,r:Basis,side:float,decorated:bool) -> void:
	var paint:="a36538" if not decorated else "206763"
	_cut(foot+r.y*.356,Vector3(.314,1.13,.313),r,.038,paint)
	var bolt:=foot+r.y*.663-r.x*(side*.267)
	var face:=r*Basis(Vector3.UP,-side*PI*.5)
	_stud(bolt,face,.085)
	_cut(foot+r.y*.079,Vector3(.34,.098,.34),r,.018,"492d21")
	if decorated:
		_cut(foot+r.y*.863,Vector3(.342,.072,.342),r,.012,"422718")
		_cut(foot+r.y*.94,Vector3(.386,.111,.386),r,.032,"f5b53a")
		_cut(foot+r.y*1.015,Vector3(.248,.087,.248),r,.034,"e76532")
		_cut(foot+r.y*.307,Vector3(.327,.084,.327),r,.014,"f2b643")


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
		_sign(d-1.65,item.z)
		used.append(d)
	_flush("Apex boards",_wood)


func _sign(d:float,direction:float) -> void:
	var c:Vector3=_route.point(d,-6.176*direction,0.)
	var r:Basis=_route.frame(d)*Basis(Vector3.UP,.49*direction)*Basis(Vector3.BACK,direction*.029)
	var extra:=.105 if _inside(d,_folds) else .0
	var width:=.87 if direction<.0 else .97
	for side:float in [-1.,1.]:
		_cut(c+r*Vector3(side*.67*width,.882+extra*.5,-.118),Vector3(.162,1.95+extra,.163),r,.021,"945734")
	c+=r.y*extra
	for i in 3:
		var paint:String=["eab97c","f5ce92","ffe1a5"][i]
		_cut(c+r*Vector3(.0,1.292+i*.298,.0),Vector3((2.224+.024*i)*width,.297,.145),r,.014,paint)
	for side:float in [-1.,1.]:
		for y:float in [1.292,1.888]:
			_stud(c+r*Vector3(side*.992*width,y,.073),r,.06)
	for x:float in [-.57,0.,.57]:
		_chevron(c+r*Vector3(x*width,1.59,0.),r,direction)


# One continuous raised profile. The two bars of the old mark overlapped
# exactly at the elbow, leaving a torn highlight in motion.
func _chevron(center:Vector3,r:Basis,direction:float)->void:
	var outline:=PackedVector2Array([Vector2(-.237,-.36),Vector2(-.008,-.36),
		Vector2(.257,0.),Vector2(-.008,.36),Vector2(-.237,.36),Vector2(.028,0.)])
	var origin:=_p.size()
	for v in outline:
		_vertex(center+r*Vector3(v.x*direction,v.y,.117),r.z,Color("c22e19"),v)
	if direction>0.:
		_pair(origin,origin+5,origin+1,origin+2)
		_pair(origin+5,origin+4,origin+2,origin+3)
	else:
		_pair(origin+1,origin+2,origin,origin+5)
		_pair(origin+2,origin+3,origin+5,origin+4)
	for k in outline.size():
		var a:=outline[k]
		var b:=outline[(k+1)%outline.size()]
		var n:=(r.x*(b.y-a.y)*direction-r.y*(b.x-a.x)).normalized()
		for v in [a,b]:
			var p:=Vector3(v.x*direction,v.y,.0)
			_vertex(center+r*(p*1.081+Vector3.BACK*.066),n,Color("7e2514"),v)
			_vertex(center+r*(p*1.081+Vector3.BACK*.098),n,Color("ad2918"),v)
			_vertex(center+r*(p+Vector3.BACK*.117),(n+r.z).normalized(),Color("e75221"),v)
		var j:=_p.size()-6
		for t in [j,j+1]:
			if direction>0.:_pair(t,t+1,t+3,t+4)
			else:_pair(t+3,t+4,t,t+1)


func _bunting(d:float) -> void:
	var r:Basis=_route.frame(d)
	var origin:Vector3=_route.point(d,.0,5.31)
	for side:float in [-1.,1.]:
		var at:=origin+r.x*6.015*side
		_cut(at-r.y*2.53,Vector3(.181,5.76,.181),r,.022,"954a25")
		_turned(at,r,PackedVector2Array([Vector2(.13,.138),Vector2(.168,.203),Vector2(.168,.274),
			Vector2(.12,.36),Vector2(0.,.396)]),["793c23","ea7329","ffb833","ffd471"])
		_cut(at-r.y*5.054,Vector3(.344,.83,.344),r,.038,"7b3e25")
		_cut(at-r.y*4.752,Vector3(.366,.116,.366),r,.022,"ed9b32")
		for j in 2:
			_cut(at-r.y*(.125+.22*j),Vector3(.205,.144,.205),r,.02,"e7471c")
	_string(origin,r,12.03,.88,.61,int(d))


func _string(origin:Vector3,r:Basis,width:float,sag:float,drop:float,phase:int) -> void:
	var count:=24
	for j in count:
		var u:=float(j)/count
		var v:=float(j+1)/count
		var a:=origin+r*Vector3(width*(u-.5),-sag*sin(PI*u),0.)
		var b:=origin+r*Vector3(width*(v-.5),-sag*sin(PI*v),0.)
		_beam(a,b,r.y,.032,.031,.006,"8d5022")
		var col:=Color(FLAGS[(j+phase)%4])
		# The top of each cotton flag stays wrapped on the cord. Subsequent
		# rows taper and twist into the wind instead of sharing a flat tip.
		var verts:=PackedVector3Array()
		var uv:=PackedVector2Array()
		var colors:=PackedColorArray()
		var flutter:=.55+.21*sin(float(phase+j)*1.79)
		for row:float in [0.,.076,.32,.62,1.]:
			for x in 6:
				var u0:=float(x)/5.
				var w:=lerpf(.053+.894*u0,.5,row)
				var hem:=Color("ffe4af") if row==0. else col
				var roll:=sin(u0*9.2+.77*j+row*3.6)
				var crease:=.067*roll*sin(PI*row)+.17*flutter*row
				verts.append(a.lerp(b,w)+r*Vector3(.097*row*flutter,-drop*row,crease))
				colors.append(hem*(.94+.058*roll))
				uv.append(Vector2(u0,row))
		for row in 4:
			for k in 5:
				var m:=row*6+k
				var corners:=[m,m+1,m+6]
				if row<3:corners.append_array([m+6,m+1,m+7])
				for t in range(0,corners.size(),3):
					var i:int=corners[t]
					var n:=(verts[corners[t+2]]-verts[i]).cross(verts[corners[t+1]]-verts[i]).normalized()
					for j0 in 3:
						var index:int=corners[t+j0]
						_flags.set_normal(n)
						_flags.set_uv(uv[index])
						_flags.set_color(colors[index])
						_flags.add_vertex(verts[index])


func _gate() -> void:
	var c:Vector3=_route.point(0.,.0,5.225)
	var r:Basis=_route.frame(0.)
	for side:float in [-1.,1.]:
		var pier:=c+r.x*(5.975*side)
		for z:float in [-.422,.422]:
			_cut(pier+r*Vector3(0.,-2.18,z),Vector3(.548,6.52,.533),r,.062,"844528")
			for h:float in [-4.82,-2.61,-1.36,.82]:
				_cut(pier+r*Vector3(0.,h,z),Vector3(.592,.156,.581),r,.033,"4e3730")
			_beam(pier+r*Vector3(-side*.14,-2.23,z),pier+r*Vector3(-side*1.77,-.86,z),r.y,.305,.283,.036,"af663a")
		# Back the striped guards against the front posts. Each guard
		# used to stand proud of the pier with daylight behind it.
		_cut(pier+r*Vector3(.0,-3.216,.675),Vector3(.685,3.486,.107),r,.029,"58341f")
		for i in 10:
			var y:=-4.72+.334*i
			_cut(pier+r*Vector3(0.,y,.725),Vector3(.61,.319,.102),r,.019,"efb34a" if i%2 else "c84723")
			if i in [0,9]:
				for x:float in [-.19,.19]:_stud(pier+r*Vector3(x,y,.776),r,.052)
		_cut(pier+r*Vector3(0.,-4.95,.0),Vector3(.79,.72,1.64),r,.075,"522b1d")
		_cut(pier+r*Vector3(0.,-4.69,.0),Vector3(.82,.105,1.69),r,.021,"daa44e")
		_cut(pier+r*Vector3(0.,.871,.0),Vector3(.8,.23,1.61),r,.04,"f0b352")
		_cut(pier+r*Vector3(0.,1.13,.0),Vector3(.756,.42,.74),r,.126,"ca5428")
		_cut(pier+r*Vector3(0.,1.365,.0),Vector3(.47,.17,.48),r,.048,"edb550",true)
	_cut(c,Vector3(12.95,1.914,1.37),r,.069,"663623")
	_cut(c+r.z*.697,Vector3(12.54,1.695,.188),r,.04,"255755")
	for side:float in [-1.,1.]:
		_cut(c+r.y*side*.91,Vector3(13.23,.184,1.71),r,.041,"be5831")
		_cut(c+r*Vector3(.0,side*.829,.841),Vector3(12.782,.071,.084),r,.017,"ffbf58",true)
		for y in 4:
			for x in 4:
				var tag:=Vector3(side*(4.527+x*.373),.563-y*.375,.808)
				_cut(c+r*tag,Vector3(.371,.373,.045),r,.011,"f8dfac" if (x+y)%2 else "243231",true)
		for v:float in [-.63,.0,.63]:
			_stud(c+r*Vector3(side*6.055,v,.80),r,.099)
	_wordmark(c+r.z*.796,r)
	_string(c-r.y*.98,r,11.67,.285,.404,1)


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
		ink.a=.65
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
					_vertex(origin+r*_mark_pos(pt)+r.z*.082,r.z,ink,pt*.037)
				_pair(at,at+1,at+2,at+3)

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
					_cut(q+r.y*.121+r.x*side*.86,Vector3(2.18,.04,.416),r*Basis(Vector3.UP,-side*.51),.012,"fff692",true)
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
					for k in 12:
						for uv:Vector2 in [Vector2(0,0),Vector2(1,0),Vector2(0,1),Vector2(1,0),Vector2(1,1),Vector2(0,1)]:
							var f:=(k+uv.x)/12.
							_flags.set_color(Color("ffac36" if k%4<2 else "f55431"))
							_flags.set_normal(r.x)
							_flags.set_uv(Vector2(uv.y,3.8*f))
							_flags.add_vertex(at+r*Vector3(.45*f*side,3.-.29*uv.y+.27*sin(5.*f),2.41*f))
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
	for j in rows.size()-1:
		var a:=rows[j]
		var b:=rows[j+1]
		var color:=Color("c47840" if j%2 else "de9953")
		for k in 8:
			var u:=(a[k+1]-a[k]).normalized()
			var n:=u.cross(b[k]-a[k]).normalized()
			for t:float in [0.,.063,.937,1.]:
				var edge:=t==0. or t==1.
				for i in [k,k+1]:
					var p:=a[i].lerp(b[i],t)+Vector3.UP*(.007 if edge else .019)
					var shade:=.63 if edge else 1.
					_vertex(p,n,Color(color.r*shade,color.g*shade,color.b*shade),Vector2(t*.42+float(j),float(i)*.975))
				if t>0.:
					var l:=_p.size()-4
					_pair(l,l+2,l+1,l+3)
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
			var at:Vector3=_route.point(d,side*5.75)
			var mounted:=_needs_rail(d,side,_left_exposure if side<0. else _right_exposure)
			if not mounted:
				_cut(at+r.y*.152,Vector3(.176,.56,.181),r,.024,"67422a")
				_cut(at+r.y*.129,Vector3(.191,.066,.197),r,.015,"e79539")
			else:
				# A brass foot fastens the lens on top of the split rail.
				at+=r.y*.416
			_turned(at,r,PackedVector2Array([Vector2(.112,.352),Vector2(.15,.411),Vector2(.15,.435),
				Vector2(.129,.447),Vector2(.129,.568),Vector2(.154,.578),Vector2(.154,.61),
				Vector2(.087,.668),Vector2(0.,.668)]),["784425","d59b49","4d3322","69dbf4","85502a",
				"e4a14b","a55832","87442b"])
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
