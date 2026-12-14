extends Node3D
## Western Joshua trees and low Mojave scrub. See trees.py for the NAIP
## crown selection and the distinction between measured and inferred data.
## Each template is in metres before scaling to its individual crown size.

const U:=Vector3.UP
const PHI:=2.39996323
const STRIDE:=9
enum { JOSHUA, MIDDLE, DISTANT, YUCCA, CHOLLA, PEAR, SAGE, CREOSOTE, BRUSH, JUNIPER }
const VARIANTS:=[7,5,3,3,2,2,3,3,2,3]
const BARK:=Color("86604b")
const RIND:=Color("a49873")
const NEEDLE:=Color("80924c")
const STRAW:=Color("d09756")
var _rng:=RandomNumberGenerator.new()
var _v:=PackedVector3Array()
var _n:=PackedVector3Array()
var _c:=PackedColorArray()
var _ix:=PackedInt32Array()
var _mat:=ShaderMaterial.new()


func build(route:RefCounted,grain:ImageTexture)->void:
	_rng.seed=712110
	_material(grain)
	var path:String=get_script().resource_path.get_base_dir().path_join("forest.dat")
	var data:=FileAccess.get_file_as_bytes(path).to_float32_array()
	if data.is_empty() or data.size()%STRIDE!=0:
		push_error("Missing or invalid Mojave forest.dat")
		return
	var templates:Array[Mesh]=[]
	var first:=PackedInt32Array()
	for tier in VARIANTS.size():
		first.append(templates.size())
		for style in VARIANTS[tier]:
			match tier:
				JOSHUA,MIDDLE,DISTANT:_tree(tier,style)
				YUCCA:_yucca(style)
				CHOLLA:_cholla(style)
				PEAR:_pear(style)
				_ :_shrub(tier,style)
			templates.append(_mesh())
	# Share geometry by species, template and spatial cell. Distance from
	# the route selects the detail level, so plants never pop between models.
	var cells:Dictionary={}
	for k in range(0,data.size(),STRIDE):
		var tier:=int(data[k+8])
		var id:=first[tier]+_rng.randi()%int(VARIANTS[tier])
		var cell:=200. if tier!=DISTANT and tier!=BRUSH else 325.
		var tile:=Vector3i(floori(data[k]/cell),floori(data[k+1]/cell),id)
		if not cells.has(tile):cells[tile]=[]
		cells[tile].append(k)
	for tile:Vector3i in cells:
		var batch:=MultiMesh.new()
		batch.transform_format=MultiMesh.TRANSFORM_3D
		batch.use_colors=true
		batch.mesh=templates[tile.z]
		var instances:Array=cells[tile]
		batch.instance_count=instances.size()
		for i in instances.size():
			var k:int=instances[i]
			var root:Vector3=route.geo(576000.+data[k],3766600.-data[k+1],data[k+2])
			var dimensions:=Vector3(data[k+4],data[k+3],data[k+4])*float(route.scale_m)
			var basis:=Basis(U,data[k+5]).scaled(dimensions)
			var color:=Color(.79,.922,1.).lerp(Color(1.,.96,.738),data[k+6])
			var value:=data[k+7]
			batch.set_instance_color(i,Color(color.r*value,color.g*value,color.b*value,1.))
			batch.set_instance_transform(i,Transform3D(basis,root))
		var item:=MultiMeshInstance3D.new()
		item.multimesh=batch
		item.material_override=_mat
		var tier:=int(data[instances[0]+8])
		if tier==DISTANT or tier==BRUSH:
			item.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if tier>2:item.visibility_range_end=350.*route.scale_m
		add_child(item)


func _material(grain:ImageTexture)->void:
	var shader:=Shader.new()
	shader.code="""
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D grain: repeat_enable, filter_linear_mipmap;
varying vec3 wood;
void vertex(){wood=VERTEX;}
void fragment(){
	vec3 smooth_n=FRONT_FACING?NORMAL:-NORMAL;
	vec3 face=normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
	face=dot(face,VIEW)<0.?-face:face;
	if(dot(smooth_n,face)<0.)smooth_n=-smooth_n;
	NORMAL=normalize(mix(smooth_n,face,.56));
	vec2 uv=wood.xz+wood.y*vec2(.61,.22);
	float rough=texture(grain,uv*2.3).r-.5;
	float bark=texture(grain,vec2(dot(wood.xz,vec2(1.156,.97)),wood.y)*vec2(5.8,.74)).r-.5;
	float foliage=step(.35,COLOR.a);
	float tip=step(.7,COLOR.a);
	float side=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),2.6);
	vec3 norm=mat3(INV_VIEW_MATRIX)*NORMAL;
	float high=smoothstep(-.34,.83,norm.y);
	vec3 tint=COLOR.rgb*(.94+rough*.36+mix(.76,.25,foliage)*bark);
	vec3 base=pow(clamp(tint,vec3(.01),vec3(1.)),vec3(2.2));
	ALBEDO=base;
	BACKLIGHT=base*foliage*(.14+.37*tip);
	SPECULAR=.17;
	ROUGHNESS=.93;
	EMISSION=base*(vec3(.054,.071,.094)+tip*.042)+vec3(.038,.055,.083)*side*(.24+.69*high)*(.7+.6*foliage);
}
"""
	_mat.shader=shader
	_mat.set_shader_parameter("grain",grain)


func _mesh()->ArrayMesh:
	var data:=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=_v
	data[Mesh.ARRAY_NORMAL]=_n
	data[Mesh.ARRAY_COLOR]=_c
	data[Mesh.ARRAY_INDEX]=_ix
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	_v.clear()
	_n.clear()
	_c.clear()
	_ix.clear()
	return mesh


func _r(a:float,b:float)->float:
	return _rng.randf_range(a,b)


func _at(a:float)->Vector3:
	return Vector3(cos(a),0.,sin(a))


func _vert(p:Vector3,n:Vector3,col:Color,lum:=1.,kind:=.48)->void:
	_v.append(p)
	_n.append(n.normalized())
	_c.append(Color(col.r*lum,col.g*lum,col.b*lum,kind))


func _join(count:int)->void:
	var first:=_v.size()-count*2
	for k in count:
		var a:=first+k
		var b:=first+(k+1)%count
		_ix.append_array(PackedInt32Array([a,b,a+count, b,b+count,a+count]))


func _basis(axis:Vector3)->Basis:
	var x:Vector3=axis.cross(Vector3.BACK if absf(axis.z)<.84 else U).normalized()
	return Basis(x,axis,x.cross(axis))


func _piece(a:Vector3,b:Vector3,ra:float,rb:float,col:Color,count:int,kind:=.12)->void:
	var r:=_basis((b-a).normalized())
	for j in 2:
		for k in count:
			var n:=r*_at(TAU*k/count)
			_vert((a if j==0 else b)+n*(ra if j==0 else rb),n,col,_r(.84,1.09),kind)
		if j>0:_join(count)


# A continuous swept branch. Transport the cross section around each elbow
# so that the bark follows the curve instead of pinching at every bend.
func _branch(path:Array,radii:Array,count:int,col:Color)->void:
	var frame:=Basis.IDENTITY
	for j in path.size():
		var previous:Vector3=path[maxi(j-1,0)]
		var current:Vector3=path[j]
		var next:Vector3=path[mini(j+1,path.size()-1)]
		var tangent:Vector3=((next-current).normalized()+(current-previous).normalized()).normalized()
		if j==0:frame=_basis(tangent)
		else:frame=Basis(Quaternion(frame.y,tangent))*frame
		var radius:float=radii[j]
		for k in count:
			var angle:=TAU*k/count
			var n:=frame*_at(angle)
			var ridge:=.074*sin(angle*5.+j*.32)+_r(-.055,.061)
			_vert(current+n*radius*(1.+ridge),n,col,_r(.81,1.077)+ridge,_r(.06,.22))
		if j>0:_join(count)


func _bulb(center:Vector3,frame:Basis,size:Vector3,col:Color,count:int,kind:=.48)->void:
	var top:=_v.size()
	_vert(center-frame.y*size.y,-frame.y,col,.56,kind)
	for j in 2:
		for k in count:
			var a:=TAU*(k+.37*j)/count
			var n:=_at(a)*_r(.81,1.09)+U*(-.34 if j==0 else .46)
			_vert(center+frame*(size*n),frame*n,col,_r(.64,.88) if j==0 else _r(.89,1.14),kind)
		if j==1:_join(count)
	var end:=_v.size()
	_vert(center+frame.y*size.y,frame.y,col,1.22,kind)
	for k in count:
		var a:=top+1+k
		var b:=top+1+(k+1)%count
		_ix.append_array(PackedInt32Array([top,b,a,a+count,b+count,end]))


func _thorn(base:Vector3,tip:Vector3,edge:Vector3,n:Vector3,col:Color,kind:=.86)->void:
	var i:=_v.size()
	_vert(base-edge,n,col,.72,kind)
	_vert(base+edge,n,col,.88,kind)
	_vert(tip,n,col,1.23,kind)
	_ix.append_array(PackedInt32Array([i,i+1,i+2]))


func _tree(lod:int,style:int)->void:
	var close:=lod==JOSHUA
	var steps:int=[11,7,5][lod]
	var drift:=Vector3(_r(-.28,.34),0,_r(-.33,.27))
	var tall:float=[4.,4.7,4.45,4.32,3.68,4.25,4.59][style]
	var fork:float=[.23,.54,.42,.29,.37,.58,.2][style]*tall
	var shoulder:=drift+U*fork
	var head:=drift*1.5+U*tall+_at(style*1.3)*.48
	var elbow:=shoulder.lerp(head,.5)+_at(style*.83)*.4
	var bark:=BARK.lerp(RIND,_r(.18,.68))
	if lod==DISTANT:
		_branch([-U*.85,shoulder,head],[.32,.235,.16],steps,bark)
	else:
		_branch([-U*1.12,Vector3.ZERO,shoulder*.57,shoulder,elbow,head],
			[.27,.354,.239,.246,.188,.149],steps,bark)
	_top(head,(head-elbow).normalized(),lod,close and style==2)
	var arms:int=[4,3,5,6,3,2,5][style]
	for j in arms:
		var angle:=j*PHI+_r(-.25,.24)
		var ray:=_at(angle)
		var origin:=shoulder.lerp(elbow,clampf(.13+j*.142+_r(-.37,.08),0.,1.))
		var joint:=origin+ray*_r(.59,1.29)+U*_r(-.08,.86)
		var turn:=ray.rotated(U,_r(-.63,.61))
		var end:=joint+turn*_r(.21,1.08)+U*_r(.52,1.48)
		var tip:=end+U*_r(.29,1.07)+turn*_r(-.23,.51)
		if lod==DISTANT:
			_branch([origin,joint,tip],[.19,.155,.132],4,bark)
		else:
			var bend:=joint.lerp(end,.49)+turn.rotated(U,1.54)*(.09*sin(angle*2.21))
			_branch([origin,joint,bend,end,tip],[.199,.169,.161,.159,.131],steps-1,bark)
		_top(tip,(tip-end).normalized(),lod,close and (style==1 or style==6) and j==1)
		# Repeated flowering leads to the uneven forks and crooked elbows.
		if (j+style)%3!=0:
			var twig:=turn.rotated(U,_r(.87,1.46)*(-1. if j%2 else 1.))
			var knuckle:=joint+twig*_r(.46,.95)+U*.32
			var bud:=knuckle+U*_r(.51,1.31)+twig*.25
			_branch([joint,knuckle,bud],[.147,.13,.124],maxi(4,steps-2),bark)
			_top(bud,(bud-knuckle).normalized(),lod,false)
		if close:
			for k in 13:
				var root:=joint.lerp(end,_r(.05,.98))
				var side:=_at(k*PHI)
				_thorn(root+side*.141,root+side*.235-U*_r(.12,.41),U.cross(side)*.061,side,bark)
	if close:
		# Small lifted strips catch grazing light on the lower trunk.
		for j in 62:
			var t:=_r(.08,.93)
			var root:=shoulder*t
			var side:=_at(j*PHI)
			var w:=lerpf(.31,.235,smoothstep(.0,.57,t))
			var p:=root+side*w
			_thorn(p,p+side*.064-U*_r(.10,.43),U.cross(side)*_r(.024,.061),side,bark.lerp(RIND,_r(.1,.6)))


func _top(tip:Vector3,axis:Vector3,lod:int,flower:bool)->void:
	var frame:=_basis(axis)
	var w:=_r(.41,.58)
	var foliage:=NEEDLE.lerp(Color("b9bc54"),_r(.0,.59))
	var count:int=[10,7,4][lod]
	# A dark mass under the blades holds the silhouette at a distance.
	var core:=.65 if lod==JOSHUA else .78
	_bulb(tip,frame,Vector3(core,.91,core)*w,Color("394e28").lerp(foliage,.34),count)
	var base:=tip-axis*w*1.1
	var straw:=BARK.lerp(STRAW,_r(.34,.94))
	if lod==DISTANT:
		_piece(base,tip,w*.44,w*.8,straw,4)
		return
	_piece(base,tip,w*.41,w*.67,BARK,7)
	var skirt:=39 if lod==JOSHUA else 12
	for j in skirt:
		var ray:=frame*_at(j*PHI)
		var start:=tip-axis*w*_r(.01,.92)+ray*w*.41
		var end:=start+ray*w*_r(.21,.55)-axis*w*_r(.52,1.21)
		_thorn(start,end,axis.cross(ray)*.077,ray,straw.lerp(BARK,_r(.0,.47)),.17)
	_rosette(tip,frame,w*1.22,foliage,83 if lod==JOSHUA else 31,false)
	if flower:_blossom(tip,axis,1.)


func _rosette(p:Vector3,frame:Basis,r:float,col:Color,count:int,broad:bool)->void:
	for j in count:
		var a:=j*PHI
		var t:=float(j)/count
		var direction:=frame*_at(a)
		var side:=frame*_at(a+PI*.5)
		var up:=frame.y
		var angle:=lerpf(-.14 if broad else -.66,1.52,t)+_r(-.1,.1)
		var ray:=direction*cos(angle)+up*sin(angle)
		var bend:=up*cos(angle)-direction*sin(angle)
		# A twist reveals a sliver of the blade in profile and catches
		# the low light around the three-dimensional rosette.
		side=side.rotated(ray,.81*sin(a*3.34))
		bend=side.cross(ray)
		var base:=p+direction*r*.103+up*r*(t-.47)*(.27 if broad else .57)
		var length:=r*_r(.81,1.13)
		var tip:=base+ray*length
		var tint:=col.lerp(Color("d4d867"),_r(.03,.28)+t*.12)
		var w:=r*(.067 if broad else .092)*_r(.67,1.17)
		var mid:=base.lerp(tip,.42)+bend*w*.28
		var i:=_v.size()
		_vert(base,bend,col,.44,.82)
		_vert(mid+side*w,bend+side*.45,tint,.94,.82)
		_vert(mid-side*w,bend-side*.45,tint,.76,.82)
		_vert(tip,bend,tint,1.26,.82)
		_ix.append_array(PackedInt32Array([i,i+1,i+2,i+2,i+1,i+3]))


func _blossom(base:Vector3,axis:Vector3,size:float)->void:
	var frame:=_basis(axis)
	var flower:=Color("ffedaf")
	_piece(base,base+axis*size*.86,.046,.031,Color("ccba74"),5)
	for i in 18:
		var f:=i/17.
		var ray:=frame*_at(i*PHI)
		var center:=base+size*(axis*(.51+.46*f)+ray*(.138-.067*f))
		_bulb(center,frame,Vector3(.085,.111,.085)*size,flower.lerp(Color("cccd79"),_r(0.,.41)),4,.96)


func _yucca(style:int)->void:
	var green:=Color("67804a").lerp(Color("80a16e"),style*.34)
	for j in (2 if style==1 else 1):
		var p:=Vector3(-.37,.091,.31) if j>0 else U*.21
		var w:=.68 if j>0 else 1.
		_bulb(p-U*.12,Basis.IDENTITY,Vector3(.43,.48,.43)*w,BARK,7)
		for i in 24:
			var ray:=_at(i*PHI)
			_thorn(p,p+ray*_r(.39,.73)*w-U*.31,U.cross(ray)*.124,ray,RIND,.21)
		_rosette(p,Basis.IDENTITY,w,green,87,true)
	if style==2:
		var axis:=Vector3(.114,.99,.0)
		_piece(U*.18,axis*1.38,.04,.028,STRAW,6)
		_blossom(axis*.61,axis,1.48)


func _cholla(style:int)->void:
	var grey:=Color("9a9656")
	var tips:=[U*.43,Vector3(.21,.34,.09),Vector3(-.14,.63,-.14)]
	_piece(-U*.28,U*.47,.087,.066,BARK,6)
	for j in 2:
		_piece(U*.22,tips[j+1],.082,.055,BARK,6)
	for i in 25:
		var a:Vector3=tips[_rng.randi()%tips.size()]
		var dir:=(_at(i*PHI)+U*_r(.28,1.68)).normalized()
		var b:=a+dir*_r(.16,.3)
		var center:=a.lerp(b,.5)
		var r:=_basis(dir)
		var shade:=grey.lerp(Color("eabf77"),_r(.0,.66))
		_bulb(center,r,Vector3(.082,.191,.082),shade,5)
		for k in 15:
			var ray:=r*_at(k*PHI)
			var start:=center+dir*_r(-.116,.116)+ray*.048
			_thorn(start,start+ray*_r(.041,.077)+dir*_r(-.04,.066),dir.cross(ray)*.013,ray,Color("ffe4ac"))
		if b.y<1.04:tips.append(b)
		if i>20 and style==1:_bulb(b+dir*.027,r,Vector3(.062,.08,.062),Color("ff9c46"),5,.96)


func _pear(style:int)->void:
	for i in 7:
		var ray:=_at(i*PHI)
		var p:=ray*_r(.03,.32)-U*.17
		var count:=_rng.randi_range(2,4)
		for j in count:
			var up:=(U+ray*_r(.22,.87)).normalized()
			var r:=Basis(up.cross(ray.cross(U)).normalized(),up,ray.cross(U).normalized())
			var center:=p+up*.157
			var col:=Color("627750").lerp(Color("9bab79"),_r(.13,.97))
			_bulb(center,r,Vector3(.156,.222,.046),col,9)
			for k in 8:
				var side:=r.x*sin(k*PHI)
				var start:=center+side*.082+r.y*_r(-.11,.11)
				var face:=r.z*(-1. if k%2 else 1.)
				_thorn(start+face*.034,start+face*.075+r.y*.021,r.x*.017,face,Color("f1d49b"))
			p=center+up*.145
			if j==count-1 and (i+style)%3==0:
				for k in 6:
					var lobe:=p+up*.1+_at(k*PHI)*.045
					_bulb(lobe,r,Vector3(.035,.061,.036),Color("ef4575"),4,.98)
				_bulb(p+up*.131,r,Vector3(.046,.043,.045),Color("ffc953"),4,.97)


func _shrub(tier:int,style:int)->void:
	var tree:=tier==JUNIPER
	var open:=tier==CREOSOTE
	var coarse:=tier==BRUSH
	var count:=4 if coarse else 19 if open or tree else 11
	var tone:Color=[Color("909e7b"),Color("c0b878"),Color("96a77e")][style]
	if tree:tone=Color("4c673d").lerp(Color("667952"),.31*style)
	if open:tone=Color("81953f").lerp(Color("bba244"),.32*style)
	if tree:_piece(-U*.64,U*.53,.123,.102,BARK,6)
	for i in count:
		var ray:=_at(i*PHI)
		var spread:=_r(.08,.48)
		var outer:=spread*1.78
		var top:=ray*spread+U*(_r(.74,.97)-outer*.24)
		var w:=_r(.129,.241) if tree else _r(.067,.116) if open else _r(.172,.279)
		if tree:
			top+=U*(.132*sin(1.7*i+style)-.12)+ray*.088
		if coarse:
			top=top*.71
		var origin:=U*.19 if tree else -U*.26
		if not coarse:
			_piece(origin,top,.053 if tree else .019,.017 if tree else .009,BARK,4)
		var tint:=tone.lerp(Color("d7bc6e"),_r(.0,.13 if tree else .34))
		var scale_y:=w*_r(.92,1.4) if open or tree else .38
		if coarse:scale_y=.56
		_bulb(top-U*scale_y*.47,Basis.IDENTITY,Vector3(w,scale_y,w),tint,4 if coarse else 6)
		if coarse:continue
		for k in (4 if open else 7):
			var side:=_at(PHI*k)
			var start:=top+side*w*.55-U*scale_y*.53
			_thorn(start,start+side*w*.65+U*scale_y*_r(.35,1.12),U.cross(side)*w*.309,side,tint)
		if open and i%3==0:
			_bulb(top,Basis.IDENTITY,Vector3.ONE*.037,Color("ffd263"),4,.96)

