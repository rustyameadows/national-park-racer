extends Node3D
## Western Joshua trees and low Mojave scrub. See trees.py for the NAIP
## crown selection and the distinction between measured and inferred data.
## Each template is in metres before scaling to its individual crown size.

const U:=Vector3.UP
const PHI:=2.39996323
const STRIDE:=9
enum { JOSHUA, MIDDLE, DISTANT, YUCCA, CHOLLA, PEAR, SAGE, CREOSOTE, BRUSH, JUNIPER }
const VARIANTS:=[7,5,3,3,2,2,3,3,2,3]
const BARK:=Color("735441")
const RIND:=Color("a59579")
const NEEDLE:=Color("657838")
const STRAW:=Color("be925c")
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
	# Keep the choice at each root stable as mesh detail changes.
	_rng.seed=148844
	var cells:Dictionary={}
	for k in range(0,data.size(),STRIDE):
		var tier:=int(data[k+8])
		var id:=first[tier]+_rng.randi()%int(VARIANTS[tier])
		# Preserve the NAIP-indexed trees on the first bend. Put a low,
		# many-forked crown against one tall, open outline across the road.
		if tier==JOSHUA:
			match Vector2i(int(data[k]),int(data[k+1])):
				Vector2i(745,2674):id=first[JOSHUA]+3
				Vector2i(744,2643):id=first[JOSHUA]+1
				Vector2i(769,2636):id=first[JOSHUA]+6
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
	// Grooved trunks are in object coordinates. Needles show strong
	// transmission at the tips and cool shade toward the crown core.
	float ridge=texture(grain,wood.xz*2.7+vec2(.043,.12)*wood.y).r;
	float fiber=smoothstep(.39,.55,ridge);
	float skin=mix(.77+fiber*.29,1.,foliage);
	float bloom=smoothstep(.89,.925,COLOR.a);
	vec3 tint=COLOR.rgb*skin*(.963+rough*.43+mix(.84,.29,foliage)*bark);
	tint*=mix(.84,1.,smoothstep(.01,.68,wood.y));
	vec3 base=pow(clamp(tint,vec3(.01),vec3(1.)),vec3(2.2));
	ALBEDO=base;
	BACKLIGHT=base*foliage*(.22+.66*tip+.17*bloom)*vec3(1.16,1.,.81);
	SPECULAR=.14+.13*tip;
	ROUGHNESS=.93-.20*tip;
	EMISSION=base*(vec3(.026,.037,.055)+tip*.044+bloom*.061)+vec3(.013,.018,.022)*side*(.21+.55*high)*(.57+.63*foliage);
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


# The first long trunk ends in a terminal bud. Old flower heads create
# offsets: a short lateral dogleg, then a fresh run of leaves toward the sky.
# Keep the forks at different ages; some retain a skirt and some are bare.
func _tree(lod:int,style:int)->void:
	var near:=lod==JOSHUA
	var far:=lod==DISTANT
	var sides:int=[10,7,5][lod]
	var lean:=_at(1.63*style+.67)*_r(.18,.54)
	var tall:float=[3.91,5.02,4.55,4.12,3.48,4.56,4.41][style]
	var first:float=[.27,.48,.38,.22,.33,.59,.19][style]*tall
	var crotch:=lean+U*first
	var tilt:=_at(1.17*style+1.42)
	var shoulder:=crotch+tilt*_r(.17,.46)+U*(tall-first)*.49
	var head:=shoulder+tilt.rotated(U,.88)*_r(-.51,.66)+U*(tall-first)*.51
	var bark:=BARK.lerp(RIND,_r(.12,.72))
	var foot:=lean*.26+tilt*.07
	if far:
		_branch([-U*.85,crotch,head],[.314,.213,.123],5,bark)
	else:
		_branch([-U*.96,Vector3.ZERO,foot+U*first*.45,crotch,shoulder,head],
			[.321,.29,.236,.226,.153,.112],sides,bark)
	_top(head,(head-shoulder).normalized(),lod,near and style==2)
	if near:
		# Longitudinal splits give the lower trunk its fibrous, weathered rind.
		for k in 29:
			var a:=TAU*k/29.
			var n:=_at(a)
			var edge:=n.cross(U)*_r(.013,.032)
			var factor:=_r(.41,.91)
			var p:=n*.282-U*.11
			var q:=(foot+U*first*.45).lerp(crotch,factor)+n*.232
			var c:=bark.lerp(Color("463529"),_r(.17,.62))
			var i:=_v.size()
			_vert(p-edge,n+edge*17.,c,.71,.12)
			_vert(p+edge,n-edge*17.,c,.87,.12)
			_vert(foot+U*first*.45+n*.261,n,bark,1.14,.12)
			_vert(q-edge*.5,n,c,.81,.12)
			_vert(q+edge*.5,n,bark,1.03,.12)
			_ix.append_array(PackedInt32Array([i,i+1,i+2,i+2,i+3,i+4]))
		for k in 57:
			var f:=_r(.18,.96)
			var side:=_at(k*PHI)
			var root:=crotch*f+side*lerpf(.269,.215,f)
			_thorn(root,root+side*.055-U*_r(.115,.36),U.cross(side)*_r(.019,.056),side,bark,.14)
	var arms:int=[3,3,5,4,3,2,5][style]
	for j in arms:
		var a:=float(j)*PHI+_r(-.37,.48)
		var ray:=_at(a)
		var origin:=crotch.lerp(shoulder,clampf(.142*j+_r(-.13,.09),0.,.8))
		var outer:=ray.rotated(U,_r(-.55,.56))
		var reach:=_r(.79,1.34)*(1.03-.038*j)
		var corner:=origin+ray*reach+U*_r(-.16,.82)
		var run:=_r(.68,1.68)
		var turn:=corner+outer*_r(.25,.74)+U*run*.49
		var axis:=(U+outer*_r(-.35,.78)+ray.rotated(U,.97)*_r(-.44,.22)).normalized()
		var tip:=turn+axis*_r(.53,1.21)
		if far:
			_branch([origin,corner,tip],[.184,.136,.105],4,bark)
		else:
			var knuckle:=corner.lerp(origin,.41)+U*_r(-.148,.093)
			_branch([origin,knuckle,corner,turn,tip],[.19,.173,.15,.138,.114],sides-1,bark)
		_top(tip,axis,lod,near and j==1 and (style==1 or style==6))
		if (j+style)%3!=0:
			var direction:=outer.rotated(U,_r(.9,1.63)*(-1. if j%2 else 1.))
			var length:=_r(.54,.88)
			var out:=corner+direction*length+U*_r(.06,.68)
			var bud:=out+(U+direction*_r(-.35,.56))*_r(.56,1.14)
			_branch([corner,out,bud],[.134,.116,.098],maxi(4,sides-3),bark)
			_top(bud,(bud-out).normalized(),lod,false)
		elif near and j==0:
			# Occasional dry snapped stubs, complete with a bleached broken tip.
			var stub:=corner+ray*.55-U*.27
			_branch([corner,stub,stub+ray*.16+U*.072],[.115,.074,.025],6,BARK)
			_thorn(stub,stub+ray*.36+U*.094,U.cross(ray)*.031,ray,RIND,.15)
		if near:
			for k in 17:
				var center:=turn.lerp(tip,_r(-.56,.82))
				var side:=_at(k*PHI)
				var root:=center+side*.123
				_thorn(root,root+side*.076-U*_r(.15,.38),U.cross(side)*.048,side,bark.lerp(STRAW,_r(.05,.38)),.15)


func _top(tip:Vector3,axis:Vector3,lod:int,flower:bool)->void:
	var frame:=_basis(axis)
	var size:=_r(.422,.589)
	var green:=NEEDLE.lerp(Color("aab343"),_r(.06,.53))
	var count:int=[8,6,4][lod]
	var core:=.59 if lod==JOSHUA else .76
	var old:=_r(.85,1.33)
	var straw:=BARK.lerp(STRAW,_r(.28,.78))
	var base:=tip-axis*size*old
	_bulb(tip,frame,Vector3(core,.82,core)*size,Color("283b26").lerp(green,.3),count)
	if lod==DISTANT:
		_piece(base,tip,size*.31,size*.73,straw,4)
		for k in 5:
			var ray:=frame*_at(k*PHI)
			_thorn(tip,tip+(ray*.88+axis*_r(.32,1.11))*size,axis.cross(ray)*size*.28,ray,green)
		return
	_piece(base,tip,size*.31,size*.58,BARK,6)
	# Hanging skirts pull down under gravity even on tilted branches.
	for j in (48 if lod==JOSHUA else 13):
		var ray:=frame*_at(j*PHI)
		var progress:=_r(.05,.98)
		var root:=tip-axis*size*progress*old+ray*size*lerpf(.51,.3,progress)
		var dieback:=(axis*.62+U*.38)*size*_r(.57,1.02)
		var forward:=ray*size*_r(.08,.45)
		var edge:=axis.cross(ray)*size*_r(.07,.16)
		var col:=straw.lerp(Color("51342b"),progress*.54+_r(.0,.24))
		if lod==JOSHUA and j%2==1:
			var mid:=root+forward-dieback*.35+ray*.033
			var v:=_v.size()
			_vert(root,ray,col,.51,.19)
			_vert(mid-edge,ray,col,1.14,.19)
			_vert(mid+edge,ray,col,.97,.19)
			_vert(root+forward*.67-dieback,ray,STRAW,.86,.19)
			_ix.append_array(PackedInt32Array([v,v+1,v+2,v+2,v+1,v+3]))
		else:_thorn(root,root+forward-dieback,edge,ray,col,.17)
	_rosette(tip,frame,size*1.24,green,86 if lod==JOSHUA else 27,false)
	if flower:_blossom(tip,axis,.97)


func _rosette(p:Vector3,frame:Basis,r:float,col:Color,count:int,broad:bool)->void:
	for j in count:
		var a:=j*PHI+_r(-.067,.067)
		var t:=float(j)/count
		var direction:=frame*_at(a)
		var side:=frame*_at(a+PI*.5)
		var up:=frame.y
		var angle:=lerpf(-.065 if broad else -.51,1.53,t)+_r(-.12,.08)
		var ray:=direction*cos(angle)+up*sin(angle)
		side=side.rotated(ray,.46*sin(a*3.34))
		var bend:=side.cross(ray)
		var base:=p+direction*r*.091+up*r*(t-.47)*(.14 if broad else .46)
		var length:=r*_r(.77,1.23)
		var tip:=base+ray*length
		var tint:=col.lerp(Color("d4ce76"),_r(.0,.26)+t*.13)
		var w:=r*(.044 if broad else .069)*_r(.66,1.24)
		var mid:=base.lerp(tip,.39)+bend*w*.55
		var i:=_v.size()
		if broad:
			# Mojave yucca blades are long and visibly channelled. Leaves near
			# the base arch away while the core stays rigid and spear-shaped.
			var arch:=smoothstep(.39,.96,1.-t)*length
			mid+=up*arch*.113
			tip-=up*arch*.127
			_vert(base,bend,col,.36,.82)
			_vert(mid+side*w,bend+side*.61,tint,.97,.82)
			_vert(mid-side*w,bend-side*.61,tint,.73,.82)
			_vert(mid+bend*w*.56,bend,tint,1.18,.83)
			_vert(tip,bend,tint,1.32,.83)
			_ix.append_array(PackedInt32Array([i,i+1,i+3,i,i+3,i+2,i+3,i+1,i+4,i+3,i+4,i+2]))
		else:
			_vert(base,bend,col,.34,.82)
			_vert(mid+side*w,bend+side*.48,tint,1.05,.82)
			_vert(mid-side*w,bend-side*.48,tint,.71,.82)
			_vert(tip,bend,tint,1.23,.82)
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
	var green:=Color("73753e").lerp(Color("859971"),style*.27)
	for j in (2 if style==1 else 1):
		var p:=Vector3(-.37,.16,.31) if j>0 else U*.218
		var w:=.62 if j>0 else 1.
		_bulb(p-U*.172,Basis.IDENTITY,Vector3(.253,.29,.253)*w,BARK,7)
		for i in 24:
			var ray:=_at(i*PHI)
			var start:=p+ray*.111*w
			var tip:=p+ray*_r(.52,.84)*w-U*_r(.184,.33)
			_thorn(start,tip,U.cross(ray)*.075*w,ray,RIND,.21)
			_thorn(start-U*.08,tip-U*.096,U.cross(ray)*.084*w,ray,BARK,.21)
		_rosette(p,Basis.IDENTITY,w,green,67,true)
	if style==2:
		var axis:=Vector3(.114,.99,.0)
		_piece(U*.18,axis*1.38,.04,.028,STRAW,6)
		_blossom(axis*.61,axis,1.48)


func _cholla(style:int)->void:
	# Silver cholla has widely spaced joints, not a ball of fuzzy stems.
	# The woody scaffold grows out first, with a denser halo on the new wood.
	var fork:=U*_r(.22,.34)
	_piece(-U*.37,fork,.079,.062,BARK,6)
	for i in 5:
		var ray:=_at(PHI*i+.31*style)
		var knee:=fork+ray*_r(.14,.37)+U*_r(-.055,.26)
		var axis:=(ray*_r(.06,.79)+U).normalized()
		var bud:=knee+axis*_r(.132,.31)
		_piece(fork,knee,.058,.039,BARK,5)
		_joint(knee,bud,.064)
		for j in (2+i%3):
			var azimuth:=ray.rotated(U,j*PHI+style)
			var dir:=(azimuth*.96+U*_r(.25,1.68)).normalized()
			var origin:=bud-axis*_r(.0,.081)
			var tip:=origin+dir*_r(.138,.239)
			_joint(origin,tip,.049)
			if j==1:
				var top:=tip+(U-azimuth*.58)*_r(.124,.266)
				_joint(tip,top,.043)
				if style==1 and i%2==1:
					for petal in 5:
						var offset:=_at(PHI*petal)*.03
						_thorn(top,top+U*.079+offset*2.,U.cross(offset),U,Color("c46b4e"),.93)
					_bulb(top+U*.043,Basis.IDENTITY,Vector3(.031,.04,.031),Color("e7bb64"),4,.96)


func _joint(base:Vector3,end:Vector3,r:float)->void:
	var along:=end-base
	var axis:=along.normalized()
	var frame:=_basis(axis)
	var skin:=Color("829051").lerp(Color("c6b067"),_r(.08,.6))
	var silk:=Color("d2b486").lerp(Color("fff4d4"),_r(.3,.94))
	_bulb((base+end)*.5,frame,Vector3(r,along.length()*.68,r),skin,5)
	for k in 13:
		var ray:=frame*_at(k*PHI)
		var root:=base+along*((k+.5)/13.)+ray*r*.85
		var w:=axis.cross(ray)
		_thorn(root,root+ray*_r(.036,.064)+axis*.029,w*.012,ray,silk,.94)
		_thorn(root,root+ray*_r(.029,.051)-axis*.017,(axis+w)*.006,ray,silk,.94)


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
	if tier==JUNIPER:
		_juniper(style)
		return
	var open:=tier==CREOSOTE
	var coarse:=tier==BRUSH
	var count:=4 if coarse else 12 if open else 9
	var tone:Color=[Color("81876b"),Color("a19a6d"),Color("8e987d")][style]
	if open:tone=Color("757d35").lerp(Color("b09842"),.29*style)
	var dry:=Color("8d775a").lerp(Color("bdb396"),.32*style)
	var lean:=_at(style*1.1)*.113
	for i in count:
		var ray:=_at(i*PHI+_r(-.11,.11))
		var spread:=_r(.18,.53)
		var top:=ray*spread+U*(_r(.61,1.03)-spread*.54)+lean
		var w:=_r(.058,.103) if open else _r(.075,.149)
		var origin:=-U*.21
		var tint:=tone.lerp(Color("ccad6e"),_r(.02,.36))
		if coarse:
			_bulb(top*.65,Basis.IDENTITY,Vector3(w*1.42,.52,w*1.43),tint,4)
			continue
		var fork:=origin.lerp(top,.54)+ray*.124-U*_r(.01,.066)
		# Rounded sage and open creosote: fork repeatedly, ending in sparse
		# flat sprays. Leave the bright granite visible between the branches.
		var upper:=top.lerp(fork,_r(.17,.66))
		_piece(origin,fork,.025,.011,dry,3,.15)
		_piece(fork,upper,.013,.006,dry,3,.15)
		if not open:
			_bulb(upper,Basis.IDENTITY,Vector3(w*.92,w*1.12,w*.94),tint,4)
			_bulb(fork,Basis.IDENTITY,Vector3(w,w*1.32,w),tint*.86,4)
		for k in 4:
			var twig:=_at(k*PHI+i*.213)
			var at:=fork.lerp(upper,_r(.3,.83))
			var twig_tip:=top.lerp(fork,_r(.0,.69))+twig*_r(.076,.21)+U*_r(-.121,.11)
			var edge:=U.cross(twig)
			var leafy:=open or k%3!=0
			_thorn(at,twig_tip,edge*.014,twig,dry,.19)
			if leafy:
				for m in (2 if open else 1):
					var origin2:=at.lerp(twig_tip,.59+.22*m)
					var puff:=edge*(.047 if m==0 else -.047)
					var tip:=twig_tip+puff
					_thorn(origin2,tip+U*w*.76,twig*w*.34,twig,tint)
					_thorn(origin2,tip+twig*w*.71,edge*w*.52,U,tint)
			if open and k==2 and i%3==0:
				_bulb(twig_tip,Basis.IDENTITY,Vector3(.036,.021,.036),Color("f7cd54"),4,.96)


# Broad evergreen crowns occur in dense, sheltered patches beside granite.
# Three forked levels of flat, olive sprays keep light in the canopy gaps.
func _juniper(style:int)->void:
	var lean:=_at(style*1.84)
	var trunk:=(U+lean*.23)*.44
	var bark:=Color("785740")
	_branch([-U*.38,U*.12,trunk],[.091,.069,.044],6,bark)
	var tone:=Color("607243").lerp(Color("738165"),.37*style)
	for i in 11:
		var ray:=_at(i*PHI+_r(-.27,.28))
		var progress:=i/10.
		var root:=trunk.lerp(U*.092,progress)
		var joint:=root+ray*_r(.137,.276)+U*_r(.047,.21)
		var tip:=joint+ray*_r(.076,.24)+U*(_r(.16,.35)-progress*.16)
		_branch([root,joint,tip],[.048,.03,.017],4,bark)
		for k in 3:
			var offset:=ray.rotated(U,k*PHI+.48*i)
			var center:=joint.lerp(tip,.23+.29*k)+offset*_r(.061,.177)+U*_r(.023,.13)
			var at:=joint.lerp(tip,.24*k)
			_piece(at,center,.021,.008,bark,3)
			var w:=_r(.113,.19)
			var col:=tone.lerp(Color("a6a864"),_r(.01,.37))
			_bulb(center,Basis.IDENTITY,Vector3(w*1.07,w*.76,w),col*.89,4)
			for j in 7:
				var side:=_at(j*PHI+i*.79+k*.18)
				var edge:=side.cross(U)
				var hue:=col.lerp(Color("bec483"),_r(.02,.26))
				var high:=side*w*_r(.85,1.59)+U*w*_r(.12,1.06)
				var end:=center+high
				var start:=center+high*.42
				var wide:=edge*w*_r(.27,.48)
				_thorn(start,end,wide,side+U,hue,.73)
				_thorn(start+wide*.66,end+wide*.91-U*w*.31,wide*.52,side,hue,.73)
				if j%2==0:_thorn(end.lerp(start,.28)-wide*.67,end-wide*.93+U*w*.32,wide*.33,U,hue,.74)
