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
var _uv:=PackedVector2Array()
var _ix:=PackedInt32Array()
var _mat:=ShaderMaterial.new()


func build(route:RefCounted,grain:ImageTexture,trail:RefCounted=null)->void:
	_rng.seed=712110
	_material(grain)
	var path:String=get_script().resource_path.get_base_dir().path_join("forest.dat")
	var data:=FileAccess.get_file_as_bytes(path).to_float32_array()
	if trail:data.append_array(FileAccess.get_file_as_bytes("res://explore/JOTR_scrub.dat").to_float32_array())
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
		if trail:
			var local:=Vector2(data[k]-500.,data[k+1]-2500.)
			if trail.ground.field.material(local,1)>0:continue
			if tier in [DISTANT,MIDDLE,BRUSH] and trail.ground.bounds.grow(147.).has_point(local):
				var key:=Vector2i((local/trail.ground.Stand.CELL).floor())
				tile=Vector3i(key.x,key.y,100+id)
		if not cells.has(tile):cells[tile]=[]
		cells[tile].append(k)
	for tile:Vector3i in cells:
		var batch:=MultiMesh.new()
		batch.transform_format=MultiMesh.TRANSFORM_3D
		batch.use_colors=true
		var sample:=tile.z%100
		batch.mesh=templates[sample]
		var instances:Array=cells[tile]
		batch.instance_count=instances.size()
		for i in instances.size():
			var k:int=instances[i]
			var root:Vector3=route.geo(576000.+data[k],3766600.-data[k+1],data[k+2])
			var dimensions:=Vector3(data[k+4],data[k+3],data[k+4])*float(route.scale_m)
			if trail:
				root=trail.ground.plant(root)
				var kind:=int(data[k+8])
				if kind<=DISTANT:trail.ground.trunk(root,.176*dimensions.x,4.9*dimensions.y)
				elif kind==JUNIPER:trail.ground.trunk(root,.137*dimensions.x,dimensions.y)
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
		if tile.z>=100:
			var choice:=sample-first[tier]
			var close:Mesh
			var mid:Mesh
			if tier==BRUSH:
				close=templates[first[SAGE if choice==0 else CREOSOTE]+posmod(tile.x+tile.y,3)]
				mid=close
			else:
				close=templates[first[JOSHUA]+choice]
				mid=templates[first[MIDDLE]+choice]
			trail.ground.stand.register(Vector2i(tile.x,tile.y),item,[close,mid])
		add_child(item)


func _material(grain:ImageTexture)->void:
	var shader:=Shader.new()
	shader.code="""
shader_type spatial;
render_mode cull_disabled;
uniform sampler2D grain: repeat_enable, filter_linear_mipmap;
varying vec3 wood;
#include "res://explore/bend.gdshaderinc"
void vertex(){
	wood=VERTEX;
	if(visitor.w>.0 && VERTEX.y<2.) {
		vec3 point=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
		float fold = bend_foliage(point) * (1.-smoothstep(1.2,2.,VERTEX.y));
		VERTEX.y*=1.-.92*fold*smoothstep(.24,.52,COLOR.a);
	}
}
#include "res://explore/sightline.gdshaderinc"
void fragment(){
	if(roaming) clear_view((INV_VIEW_MATRIX*vec4(VERTEX,1.)).xyz);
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
	// U follows the sides of a bark furrow or leaf. V runs around
	// the branch elbows, so the fibers turn with the silhouette.
	float close_up=1.-smoothstep(9.,55.,length(VERTEX));
	if (UV.x>.5 && close_up>0.) {
		float band=texture(grain,UV*vec2(3.1,.12)+.043*rough).r;
		float stain=texture(grain,UV*vec2(7.,.33)+.071*band).r;
		float chips=smoothstep(.34,.66,band*.64+stain*.36);
		tint*=1.+close_up*(.42*(chips-.47)+.39*(stain-.5));
	} else if(UV.x<-.5 && close_up>0.) {
		float flute=texture(grain,UV*vec2(1.78,.16)).r;
		float vein=abs(UV.x+1.5);
		tint*=1.+close_up*((flute-.5)*.54+.22*smoothstep(.31,.46,vein));
	}
	vec3 base=pow(clamp(tint,vec3(.01),vec3(1.)),vec3(2.2));
	ALBEDO=base;
	BACKLIGHT=base*foliage*(.22+.66*tip+.17*bloom)*(1.-.53*smoothstep(22.,123.,length(VERTEX)))*vec3(1.16,1.,.81);
	float far_needles=smoothstep(18.,102.,length(VERTEX));
	SPECULAR=(.14+.083*tip)*(1.-.86*far_needles);
	ROUGHNESS=.93-.20*tip*(1.-far_needles);
	EMISSION=base*(vec3(.026,.037,.055)+tip*.044+bloom*.061)+vec3(.013,.018,.022)*side*(.21+.55*high)*(.57+.63*foliage);
}
"""
	_mat.shader=shader
	_mat.set_shader_parameter("grain",grain)


func _mesh()->ArrayMesh:
	# Blades can grow on either side of a tilted stem. Align each triangle
	# with its authored normals once, before all the instances share it.
	for i in range(0,_ix.size(),3):
		var a:=_ix[i]
		var b:=_ix[i+1]
		var c:=_ix[i+2]
		if (_v[c]-_v[a]).cross(_v[b]-_v[a]).dot(_n[a]+_n[b]+_n[c])<0.:
			_ix[i+1]=c
			_ix[i+2]=b
	var data:=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=_v
	data[Mesh.ARRAY_NORMAL]=_n
	data[Mesh.ARRAY_COLOR]=_c
	data[Mesh.ARRAY_TEX_UV]=_uv
	data[Mesh.ARRAY_INDEX]=_ix
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	_v.clear()
	_n.clear()
	_c.clear()
	_uv.clear()
	_ix.clear()
	return mesh


func _r(a:float,b:float)->float:
	return _rng.randf_range(a,b)


func _at(a:float)->Vector3:
	return Vector3(cos(a),0.,sin(a))


func _vert(p:Vector3,n:Vector3,col:Color,lum:=1.,kind:=.48,uv:=Vector2.ZERO)->void:
	_v.append(p)
	_n.append(n.normalized())
	_uv.append(uv)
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
	if count>=9 or (count==7 and path.size()==3):
		_old_wood(path,radii,count,col)
		return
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


# Close trees keep the same recorded branch sites and bud positions.
# Curve a ribbed sleeve through the joints, widening the collars of
# older branches where they turn toward the light. The coarse tiers
# retain their original sweeps and their original random sequence.
func _old_wood(path:Array,radii:Array,count:int,col:Color)->void:
	var bark:=PackedVector3Array()
	for j in path.size():
		for k in count:
			bark.append(Vector3(_r(-.055,.061),_r(.81,1.077),_r(.06,.22)))
	var segments:=path.size()-1
	var steps:=3 if count>=9 else 2
	var width:=count*2
	var start:=_v.size()
	var frame:=Basis.IDENTITY
	var station:=0.
	var previous:Vector3=path[0]
	var shift:float=path[0].x*3.+path[-1].z*7.
	for i in segments*steps+1:
		var j:=mini(i/steps,segments-1)
		var f:=float(i-j*steps)/steps
		var a:Vector3=path[j]
		var b:Vector3=path[j+1]
		var prev:Vector3=path[maxi(0,j-1)]
		var next:Vector3=path[mini(segments,j+2)]
		# Tangent lengths follow the shorter side at each bend. Keep the
		# branches in the old anchor positions even at tight doglegs.
		var d:=a.distance_to(b)
		var left:=(b-prev).normalized()*minf(d,prev.distance_to(a) if j else d)
		var right:=(next-a).normalized()*minf(d,next.distance_to(b) if j+1<segments else d)
		var p:=a.bezier_interpolate(a+left*.32,b-right*.32,b,f)
		station+=previous.distance_to(p)
		previous=p
		var tangent:=a.bezier_derivative(a+left*.32,b-right*.32,b,f).normalized()
		if i==0:frame=_basis(tangent)
		else:frame=Basis(Quaternion(frame.y,tangent))*frame
		var age:=i/float(steps*segments)
		var radius:=lerpf(radii[j],radii[j+1],f)
		var knuckle:=1.-sin(PI*f)
		var swell:=1.+.083*knuckle+.033*cos(i*.87+shift)
		if count==10 and i==steps:swell=1.27
		if count!=10 and i==0:swell=.73
		if count!=10 and i==1:swell=1.18
		for k in width:
			var sector:=k/2
			var phase:=shift+sector*PHI
			var q:=bark[count*j+sector].lerp(bark[count*(j+1)+sector],f)
			var angle:=TAU*k/width+.063*sin(phase+age*3.)+.023*cos(i*.88+phase)+.18*age
			var n:=frame*_at(angle)
			var groove:=k%2==0
			var flake:=sin(.82*i+phase)
			var edge:=(-.076+.054*flake) if groove else (.049+.072*flake)
			var grain:=.056*sin(angle*3.+.27*i)+q.x
			var side:=n.cross(tangent)
			var shade:=(.79+.103*flake if groove else 1.011+.13*flake)*q.y
			var ink:=col.lerp(Color("64503d") if groove else RIND,.31+.19*flake)
			_vert(p+n*radius*(swell+edge+grain),n+side*(.21*flake),ink,shade,q.z,Vector2(1.+.12*(k%2),station))
		if i>0:_join(width)
	# A few long flakes lift clear of the fibrous skin. Each grows from
	# the actual ridge, breaks asymmetrically and rejoins the next ring.
	for j in range(1,segments*steps-1):
		if count<10 and j%3==1:continue
		for k in count:
			if (k+j)%3==1:continue
			var idx:=start+j*width+2*k+1
			var here:=_v[idx]
			var above:=_v[idx+width]
			var n:=_n[idx]
			var forward:=above-here
			var across:=n.cross(forward).normalized()
			var phase:=PHI*k+1.8*j+shift
			var w:float=radii[mini(j/steps,segments)]*(.08+.049*sin(phase))
			var shade:=col.lerp(RIND,.32+.27*cos(phase))
			var mid:=here+forward*.36+n*w*1.14
			var offset:=_v.size()
			_vert(here-n*w*.47,n,col,.61,.16)
			_vert(mid-across*w,n-across*.61,shade,.84,.14)
			_vert(mid+across*w,n+across*.61,shade,1.15,.17)
			_vert(here+forward*(.77+.14*sin(phase))-n*w*.37,n,col,.82,.16)
			_ix.append_array(PackedInt32Array([offset,offset+1,offset+2, offset+1,offset+2,offset+3]))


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
	var normal:=edge.cross(tip-base).normalized()
	if normal.dot(n)<0.:normal=-normal
	n=normal.lerp(n.normalized(),.46)
	_vert(base-edge,n,col,.72,kind)
	_vert(base+edge,n,col,.88,kind)
	_vert(tip,n,col,1.23,kind)
	_ix.append_array(PackedInt32Array([i,i+1,i+2]))


# Bind the bark tears to the main trunk's actual grooves. Their bases
# rise out of the soil. Short scars follow old leaf bases around the
# bole instead of making a uniform collar.
func _scars(root:int,bark:Color)->void:
	const WIDTH:=20
	const GROUND:=3
	for k in 29:
		var width:=_r(.013,.032)
		var length:=_r(.41,.91)
		var c:=bark.lerp(Color("40332c"),_r(.21,.76))
		var start:=root+WIDTH*GROUND+(k*7)%WIDTH
		for j in (5 if length>.64 else 4):
			var a:=start+WIDTH*j
			var n:=_n[a]
			var tangent:=(_v[a+WIDTH]-_v[a]).normalized()
			var across:=n.cross(tangent)
			var high:=sin(PI*j/(4. if length>.64 else 3.))
			var point:=_v[a]+n*(.023*high-.005)+across*(.021*cos(k*PHI))
			var edge:=across*width*(.4+high)
			var i:=_v.size()
			_vert(point+edge,n+across*.69,c,.8,.11)
			_vert(point-edge,n-across*.47,bark,1.05,.14)
			if j>0:_ix.append_array(PackedInt32Array([i-2,i-1,i, i-1,i,i+1]))
	for k in 57:
		var f:=_r(.18,.96)
		var a:=root+WIDTH*(GROUND+roundi(f*5.))+(k*7)%WIDTH
		var n:=_n[a]
		var along:=_v[a+WIDTH]-_v[a]
		var point:=_v[a]+along*fposmod(f*5.,1.)
		var tip:=point+n*.038-U*_r(.085,.24)
		var edge:=n.cross(U).normalized()*_r(.017,.048)
		_thorn(point-n*.009,tip,edge,n,bark.lerp(RIND,.29),.16)


func _break_tip(cut:Vector3,axis:Vector3)->void:
	# Six splinters are rooted to the actual cut, with a solid pale core.
	var rim:=_v.size()-6
	var center:=_v.size()
	_vert(cut,axis,RIND,1.22,.12)
	for j in 6:
		var a:=rim+j
		var b:=rim+(j+1)%6
		var p:=_v[a]
		_ix.append_array(PackedInt32Array([a,b,center]))
		_thorn(p,p+axis*(.082+.057*sin(PHI*j))+_n[a]*.028,(_v[b]-p)*.43,_n[a],STRAW,.17)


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
	var bark:=BARK.lerp(RIND,_r(.11,.61))
	var foot:=lean*.26+tilt*.07
	var bole:=_v.size()
	if far:
		_branch([-U*.85,crotch,head],[.314,.213,.123],5,bark)
	else:
		_branch([-U*.96,Vector3.ZERO,foot+U*first*.45,crotch,shoulder,head],
			[.321,.29,.236,.226,.153,.112],sides,bark)
	_top(head,(head-shoulder).normalized(),lod,near and style==2)
	if near:_scars(bole,bark)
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
			_break_tip(stub+ray*.16+U*.072,(ray+U*.45).normalized())
		if near:
			for k in 17:
				var u:=_r(-.56,.82)
				var center:=turn.lerp(corner,-u) if u<0. else turn.lerp(tip,u)
				var side:=_at(k*PHI)
				var root:=center+side*.091
				_thorn(root,root+side*.076-U*_r(.15,.38),U.cross(side)*.048,side,bark.lerp(STRAW,_r(.05,.38)),.39)


func _top(tip:Vector3,axis:Vector3,lod:int,flower:bool)->void:
	var frame:=_basis(axis)
	var size:=_r(.422,.589)
	var green:=NEEDLE.lerp(Color("a4ae55"),_r(.09,.62))
	if lod==JOSHUA:green=green.lerp(Color("355d48"),.41)
	var count:int=[8,6,4][lod]
	var core:=.41 if lod==JOSHUA else .68
	var old:=_r(.87,1.46)
	var straw:=BARK.lerp(STRAW,_r(.28,.78))
	var base:=tip-axis*size*old
	_bulb(tip,frame,Vector3(core,core*1.26,core)*size,Color("253218").lerp(green,.22),count)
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
		var root:=tip-axis*size*progress*old+ray*size*lerpf(.43,.248,progress)
		var dieback:=(axis*.62+U*.38)*size*_r(.57,1.02)
		var forward:=ray*size*_r(.08,.45)
		var edge:=axis.cross(ray)*size*_r(.07,.16)
		var col:=straw.lerp(Color("51342b"),progress*.54+_r(.0,.24))
		if lod==JOSHUA:
			var mid:=root+forward*.81-dieback*.24+ray*.056
			var end:=root+forward*.79-dieback*(1.16+.27*sin(PHI*j))-U*progress*.13
			if j%2==1:_shag(root,mid,end,ray,edge*.84,col)
			else:_thorn(root,end,edge*.93,ray,col,.39)
		else:_thorn(root,root+forward-dieback,edge,ray,col,.17)
	_rosette(tip,frame,size*1.24,green,86 if lod==JOSHUA else 27,false)
	if flower:_blossom(tip,axis,.97)


# Scabbard-like folded leaves grow into a fan around the flowering
# axis. Let the outer blades curl and fade, and pack fresh leaves
# into a shorter, more upright tuft at the heart.
func _sword(base:Vector3,tip:Vector3,up:Vector3,side:Vector3,normal:Vector3,w:float,
			t:float,phase:float,broad:bool,tint:Color,filament:bool)->void:
	var ray:=tip-base
	var length:=ray.length()
	var arch:=pow(1.-t,1.72)*length
	var end:=tip-up*arch*(.137 if broad else .19)+side*w*(.49*sin(phase))
	var stem:=base+ray*.312+up*arch*.083
	var mid:=base+ray*.707+up*arch*.057+normal*w*.25
	var twist:=side.rotated(ray.normalized(),.27*sin(phase*1.13))
	var dye:=tint.lerp(Color("d8b361"),.42*smoothstep(.81,.99,1.-t))
	var edge:=dye.lerp(Color("f2df96"),.225)
	var i:=_v.size()
	_vert(base,normal,dye,.35,.8,Vector2(-1.5,0.0))
	_vert(stem-side*w,normal-side*.63,dye,.66,.82,Vector2(-2.0,0.32))
	_vert(stem+side*w,normal+side*.49,edge,.94,.82,Vector2(-1.0,0.32))
	_vert(stem+normal*w*.68,normal,dye,1.12,.81,Vector2(-1.5,0.32))
	_vert(mid-twist*w*.72,normal-twist*.69,dye,.85,.83,Vector2(-1.86,0.71))
	_vert(mid+twist*w*.72,normal+twist*.72,edge,.99,.83,Vector2(-1.14,0.71))
	_vert(mid+normal*w*.45,normal,dye,1.21,.82,Vector2(-1.5,0.71))
	_vert(end,normal+ray*.25,edge,1.16,.84,Vector2(-1.5,1.0))
	_ix.append_array(PackedInt32Array([i,i+1,i+3, i,i+3,i+2,
		i+1,i+3,i+4, i+4,i+3,i+6, i+3,i+2,i+5, i+5,i+3,i+6,
		i+4,i+6,i+7, i+6,i+5,i+7]))
	if not filament:return
	# The longer leaves of a Mojave yucca shed pale curled filaments.
	# Lift a ribbon from the edge of a blade, then let its end turn back.
	var root:=mid+twist*w*.72
	var along:=ray.normalized()
	var silk:=Color("feecc6")
	for k in 7:
		var f:=k/6.
		var angle:=f*5.28
		var p:=root+twist*w*(1.-cos(angle))+along*w*(1.49*sin(angle)+.87*f)
		p+=normal*w*(.76*f-.52*sin(angle))
		var strand:=(normal+twist*.43)*w*(.056-.036*f)
		var j:=_v.size()
		_vert(p-strand,normal,silk,.97,.89)
		_vert(p+strand,normal,silk,1.08,.89)
		if k>0:_ix.append_array(PackedInt32Array([j-2,j-1,j, j-1,j,j+1]))


func _shag(root:Vector3,mid:Vector3,tip:Vector3,ray:Vector3,edge:Vector3,col:Color)->void:
	# Creased dead leaves still fastened at the crown. Both side edges
	# fold inward toward the broken tip. Sun bleaches the exposed ridge.
	var k:=_v.size()
	var spine:=mid+ray*edge.length()*.78
	var fray:=tip.lerp(mid,.29)
	var tangent:=edge.normalized()
	_vert(root,ray,col,.47,.39)
	_vert(mid-edge,ray-tangent*.73,col,.72,.39)
	_vert(mid+edge,ray+tangent*.73,col,1.08,.39)
	_vert(spine,ray,col.lerp(STRAW,.49),1.18,.39)
	_vert(fray-edge*.47,ray-tangent*.47,col,.74,.39)
	_vert(fray+edge*.31,ray+tangent*.53,col,1.04,.39)
	_vert(tip,ray,col.lerp(RIND,.49),.91,.39)
	_ix.append_array(PackedInt32Array([k,k+1,k+3, k,k+3,k+2, k+1,k+3,k+4,
			k+3,k+2,k+5, k+3,k+5,k+4, k+4,k+5,k+6]))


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
		if broad:tip+=up*.043*cos(a*2.41)
		var tint:=col.lerp(Color("d4ce76"),_r(.0,.26)+t*.13)
		var w:=r*(.044 if broad else .069)*_r(.66,1.24)
		var mid:=base.lerp(tip,.39)+bend*w*.55
		var i:=_v.size()
		if broad or count>=64:
			if broad:
				tip=base.lerp(tip,1.01-.23*t*t)
				_sword(base,tip,up,side,bend,w*1.15,t,a,true,tint,j%5==1)
			else:
				tip=base.lerp(tip,1.-.184*t*t)
				if j%2==1:
					_sword(base,tip,up,side,bend,w*.79,t,a,false,tint,false)
				else:
					mid=base.lerp(tip,.31)+up*.059*length*(1.-t)
					tip-=up*length*.145*pow(1.-t,2.)
					_vert(base,bend,col,.29,.82)
					_vert(mid+side*w*.74,bend+side*.63,tint,.89,.82)
					_vert(mid-side*w*.74,bend-side*.58,tint,.69,.82)
					_vert(mid+bend*w*.58,bend,tint,1.15,.83)
					_vert(tip,bend,tint,1.31,.85)
					_ix.append_array(PackedInt32Array([i,i+1,i+3,i,i+3,i+2,i+3,i+1,i+4,i+3,i+4,i+2]))
		else:
			_vert(base,bend,col,.34,.82)
			_vert(mid+side*w,bend+side*.48,tint,1.05,.82)
			_vert(mid-side*w,bend-side*.48,tint,.71,.82)
			_vert(tip,bend,tint,1.23,.82)
			_ix.append_array(PackedInt32Array([i,i+1,i+2,i+2,i+1,i+3]))


func _blossom(base:Vector3,axis:Vector3,size:float)->void:
	var frame:=_basis(axis)
	var flower:=Color("f3f1c6")
	_piece(base,base+axis*size*.979,.042,.016,Color("ccba74"),5,.39)
	for i in 18:
		var f:=i/17.
		var ray:=frame*_at(i*PHI)
		var root:=base+axis*size*(.49+.479*f)
		var span:=(.176-.119*f)*(.9+.18*cos(PHI*i*.72))
		var stem:=root+(ray*span+axis*.038)*size
		var facing:=(ray*.79+axis*(1.86*f-.91)).normalized()
		var bell:=_basis(facing)
		var scale:=size*(1.-f*.31)
		var tint:=flower.lerp(Color("b5bc77"),_r(0.,.41))
		_thorn(root,stem,axis.cross(ray)*.019*size,ray,Color("99a05d"),.76)
		_bulb(stem+facing*.042*scale,bell,Vector3(.041,.074,.041)*scale,tint,4,.96)
		# Cream bells on the low panicles. The upper buds stay closed.
		for k in 6:
			var out:=bell*_at(k*TAU/6.)
			var edge:=out.cross(facing)*scale*.035
			var fold:=out*scale*(.059-.022*f)
			var middle:=stem+fold+facing*.062*scale
			var end:=stem+fold*(1.28-.81*f)+facing*scale*(.123+.016*sin(k+i))
			var j:=_v.size()
			_vert(stem,out,tint,.71,.96)
			_vert(middle-edge,out,tint,1.04,.96)
			_vert(middle+edge,out,flower,1.12,.96)
			_vert(end,out+facing*.38,Color("fffbea"),1.16,.96)
			if f<.65:
				var ridge:=middle+out*scale*.019
				_vert(ridge,out,tint,.87,.96)
				_ix.append_array(PackedInt32Array([j,j+1,j+4,j,j+4,j+2,j+1,j+3,j+4,j+2,j+4,j+3]))
				if k%2==0:
					var stamen:=stem+out*scale*.021+facing*scale*.132
					_thorn(stem+facing*scale*.078,stamen,edge*.31,out,Color("e8a548"),.96)
				continue
			_ix.append_array(PackedInt32Array([j,j+1,j+2,j+2,j+1,j+3]))


func _yucca(style:int)->void:
	var green:=Color("54693e").lerp(Color("88a484"),style*.24)
	for j in (2 if style==1 else 1):
		var p:=Vector3(-.37,.16,.31) if j>0 else U*.218
		var w:=.62 if j>0 else 1.
		_bulb(p-U*.172,Basis.IDENTITY,Vector3(.253,.29,.253)*w,BARK,7,.18)
		for i in 24:
			var ray:=_at(i*PHI)
			var start:=p+ray*.111*w
			var tip:=p+ray*_r(.52,.84)*w-U*_r(.184,.33)
			_shag(start,start.lerp(tip,.43)+U*.081,tip,ray,U.cross(ray)*.051*w,RIND)
			_thorn(start-U*.08,tip-U*.096,U.cross(ray)*.084*w,ray,BARK,.39)
		_rosette(p,Basis.IDENTITY,w,green,67,true)
	if style==2:
		var axis:=Vector3(.095,.994,.024)
		_piece(U*.18,axis*1.38,.04,.028,STRAW,6,.39)
		_blossom(axis*.61,axis,1.48)


func _joint_wood(a:Vector3,b:Vector3,ra:float,rb:float,count:int)->void:
	var frame:=_basis((b-a).normalized())
	var rings:=PackedFloat32Array()
	for j in count*2:rings.append(_r(.78,1.15))
	for j in 5:
		var f:=j*.25
		var radius:=lerpf(ra,rb,f)
		var bend:=sin(PI*f)*radius
		var center:=a.lerp(b,f)+frame.x*bend*.39-frame.z*bend*.23
		for k in count*2:
			var angle:=TAU*k/(count*2)+.21*f
			var ray:=frame*_at(angle)
			var scale:=rings[k]+.066*sin(k*PHI+j)
			var p:=center+ray*radius*scale
			var c:=BARK if k%2 else RIND
			_vert(p,ray,c,scale*(.69+.31*f),.13)
		if j>0:_join(count*2)


func _cholla(style:int)->void:
	# Silver cholla has widely spaced joints, not a ball of fuzzy stems.
	# The woody scaffold grows out first, with a denser halo on the new wood.
	var fork:=U*_r(.22,.34)
	_joint_wood(-U*.37,fork,.079,.062,6)
	for i in 5:
		var ray:=_at(PHI*i+.31*style)
		var knee:=fork+ray*_r(.14,.37)+U*_r(-.055,.26)
		var axis:=(ray*_r(.06,.79)+U).normalized()
		var bud:=knee+axis*_r(.132,.31)
		_joint_wood(fork,knee,.058,.039,5)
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
	var skin:=Color("659052").lerp(Color("bcad62"),_r(.08,.59))
	var silk:=Color("ddbd80").lerp(Color("fff9dd"),_r(.3,.94))
	# Two offset rows of raised green tubercles. Wrap each areole
	# directly onto a ridge. Older spines splay while new ones stand up.
	var start:=_v.size()
	const ROWS:=[Vector2(-.09,.39),Vector2(.23,.98),Vector2(.71,1.),Vector2(.95,.73),Vector2(1.11,.25)]
	var variation:=PackedVector2Array()
	for j in 10:
		variation.append(Vector2(_r(.81,1.09),_r(.81,1.15)))
	for j in ROWS.size():
		var p:Vector2=ROWS[j]
		for k in 7:
			var noise:=variation[(k+3*j)%10]
			var ray:=frame*_at(k*TAU/7.+j*.33)
			var normal:=ray+axis*(p.x-.52)
			_vert(base+along*p.x+ray*r*p.y*noise.x,normal,skin,(.76+.39*p.x)*noise.y,.56)
		if j>0:_join(7)
	var cap:=_v.size()
	_vert(end+along*.125,axis,skin,1.24,.59)
	for j in 7:_ix.append_array(PackedInt32Array([cap,cap-7+j,cap-7+(j+1)%7]))
	for k in 13:
		var row:=1+k%3
		var a:=start+row*7+(k*3)%7
		var ray:=_n[a]
		var root:=_v[a]-ray*.002
		var w:=axis.cross(ray).normalized()
		var length:=_r(.036,.064)
		var short:=_r(.029,.051)
		_thorn(root,root+ray*length+axis*.039,w*.006,ray,silk,.89)
		_thorn(root,root+ray*short-axis*.021,(axis+w)*.004,ray,silk,.89)
		_thorn(root,root+ray*short+w*.037,(axis-w)*.003,ray,silk,.89)
		_thorn(root,root+ray*length*.74-w*.029+axis*.011,axis*.004,ray,STRAW,.89)


func _pad(center:Vector3,frame:Basis,col:Color)->void:
	const STEPS:=14
	var offset:=_v.size()
	for j in 3:
		var side:=j-1.
		var amount:=1.-absf(side)*.218
		for k in STEPS:
			var a:=k*TAU/STEPS
			var x:=cos(a)*(.92+.14*sin(a))
			var y:=sin(a)
			var rim:=1.+.042*sin(k*PHI)
			var pos:=Vector3(x*.17*amount*rim,y*.222*amount*rim,side*.034)
			var normal:=Vector3(x,y*.77,side*2.42).normalized()
			var tint:=col.lerp(Color("cbb365"),.12+.094*cos(k*PHI))
			_vert(center+frame*pos,frame*normal,tint,.91+.14*y,.64)
		if j>0:_join(STEPS)
	for sign_ in [-1.,1.]:
		var start:=offset if sign_<0. else offset+2*STEPS
		var v:=_v.size()
		_vert(center+frame.z*sign_*.047,frame.z*sign_,col,1.09,.61)
		for k in STEPS:
			_ix.append_array(PackedInt32Array([start+k,start+(k+1)%STEPS,v]))


func _pear(style:int)->void:
	for i in 7:
		var ray:=_at(i*PHI)
		var p:=ray*_r(.03,.32)-U*.17
		var count:=_rng.randi_range(2,4)
		for j in count:
			var up:=(U+ray*_r(.22,.87)).normalized()
			var r:=Basis(up.cross(ray.cross(U)).normalized(),up,ray.cross(U).normalized())
			var center:=p+up*.157
			var col:=Color("49745d").lerp(Color("9faa53"),_r(.13,.91))
			r=Basis(up,.68*sin(i*1.731+j*PHI))*r
			_pad(center,r,col)
			for k in 12:
				var theta:=k*PHI
				var radial:=sqrt((k+.53)/12.)
				var start:=center+(r.x*sin(theta)*.101+r.y*cos(theta)*.164)*radial
				var face:=r.z*(-1. if k%2 else 1.)
				var spot:=start+face*(.045-.009*radial)
				_thorn(spot-r.y*.012,spot+r.y*.015+face*.007,r.x*.013,face,Color("a77347"),.56)
				for j0 in 3:
					var delta:=r.x*sin(j0*PHI)+r.y*cos(j0*PHI)
					var light:=Color("fee1ab") if j0<2 else Color("b57647")
					_thorn(spot-face*.009,spot+face*.029+delta*.022,r.x*.0037,face,light,.89)
			p=center+up*.145
			if j==count-1 and (i+style)%3==0:
				for k in 6:
					var lobe:=p+up*.1+_at(k*PHI)*.045
					_bulb(lobe,r,Vector3(.035,.061,.036),Color("e64166"),4,.98)
					var leaf:=_at(k*TAU/6.)
					var side:=up.cross(leaf).normalized()*.053
					var mid:=p+up*.101+leaf*.061
					var tip:=p+up*.162+leaf*.117
					var n:=_v.size()
					_vert(p+up*.055,leaf,Color("911e33"),.73,.97)
					_vert(mid-side,leaf-side*9.,Color("e53656"),1.02,.97)
					_vert(mid+side,leaf+side*9.,Color("ef439c"),1.04,.97)
					_vert(mid+leaf*.037,leaf,Color("bf2259"),.97,.97)
					_vert(tip,leaf+up*.47,Color("ff9272"),1.15,.97)
					_ix.append_array(PackedInt32Array([n,n+1,n+3,n+3,n+2,n,n+1,n+3,n+4,n+2,n+4,n+3]))
				_bulb(p+up*.131,r,Vector3(.046,.043,.045),Color("ffc953"),4,.97)


# Short, folded sprays with lighter tips keep the brush translucent.
# Each spray forks twice and grows from an actual stem or branch tip.
func _sprays(center:Vector3,w:float,h:float,col:Color,phase:float)->void:
	for k in 4:
		var angle:=phase+k*PHI
		var ray:=_at(angle)
		var side:=ray.cross(U)
		var high:=.26+.19*sin(angle*.6)
		var top:=center+ray*w*(.92+.29*cos(angle))+U*h*(high+.56*sin(angle*2.3))
		var lobe:=side*w*(.39+.12*cos(3.6*angle))
		var normal:=(U-ray*high).normalized()
		var ridge:=center.lerp(top,.57)+U*h*.22
		var shade:=col.lerp(Color("c0b07d"),.105+.099*sin(angle))
		var i:=_v.size()
		_vert(center,normal,col,.52,.56)
		_vert(ridge-lobe,normal-side,col,.78,.58)
		_vert(ridge+lobe,normal+side,shade,.88,.62)
		_vert(ridge+U*h*.16,normal,col,.945,.68)
		_vert(top,normal,shade,1.25,.83)
		_vert(top.lerp(ridge,.29)+lobe*1.42,normal+side,shade,1.11,.74)
		_ix.append_array(PackedInt32Array([i,i+1,i+3,i,i+3,i+2, i+1,i+3,i+4,i+4,i+3,i+2, i+2,i+3,i+5]))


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
			_sprays(upper,w,w*1.2,tint,i*.73)
			_sprays(fork,w,w*1.4,tint*.89,i*.86)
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
					var point:=tip+U*w*.76
					var mid:=origin2.lerp(point,.61)+edge*.014
					var j:=_v.size()
					var normal:=(point-origin2).cross(twig).normalized()
					_vert(origin2,normal,tint,.62,.55)
					_vert(mid-twig*w*.37,normal-twig*.47,tint,.91,.76)
					_vert(mid+twig*w*.37,normal+twig*.45,tint,.79,.73)
					_vert(point,normal,tint,1.22,.81)
					_ix.append_array(PackedInt32Array([j,j+1,j+2,j+1,j+3,j+2]))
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
			_sprays(center,w*1.09,w*.86,col*.96,i*.9+k*1.3)
			for j in 6:
				var side:=_at(j*PHI+i*.79+k*.18)
				var edge:=side.cross(U)
				var hue:=col.lerp(Color("bec483"),_r(.02,.26))
				var high:=side*w*_r(.85,1.59)+U*w*_r(.12,1.06)
				var end:=center+high
				var start:=center+high*.093
				var wide:=edge*w*_r(.27,.48)
				if j%2==0:
					var ridge:=start.lerp(end,.51)+U*w*.091
					var p:=_v.size()
					_vert(start,side,col,.55,.57)
					_vert(ridge-wide,side-edge+U,hue,.81,.72)
					_vert(ridge+wide,side+edge+U,hue,1.04,.76)
					_vert(end+side*.043,side+U,hue,1.19,.83)
					_ix.append_array(PackedInt32Array([p,p+1,p+2,p+2,p+1,p+3]))
				else:_thorn(start,end,wide,side+U,hue,.73)
				_thorn(start.lerp(end,.36)+wide*.39,end+wide*.94-U*w*.24,wide*.47,side,hue,.73)
				if j%2==0:_thorn(end.lerp(start,.28)-wide*.67,end-wide*.93+U*w*.32,wide*.33,U,hue,.74)
