extends Node3D
## Hidden Valley shoulder clusters. Existing path stations control density.
## Trees and larger succulents stay on the NAIP-derived roots in pines.gd.

const TIMBER := 0.10
const STONE := 0.32
const FELT := 0.64
const PETAL := 0.96
const STRAW := 0.84
const U := Vector3.UP
var _rng := RandomNumberGenerator.new()
var _material := ShaderMaterial.new()
var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _uv := PackedVector2Array()
var _c := PackedColorArray()
var _idx := PackedInt32Array()


func build(route:RefCounted,tread:RefCounted=null) -> void:
	_make_shader()
	_rng.seed=821480
	# Thirteen short templates tied to the surveyed shoulders. Keep open
	# gaps in the pale sand. A few flowering patches occur on the low floor.
	var verges:=preload("res://verges.gd").new(route)
	for side:float in [-1.,1.]:
		var strips:Array[Mesh]=[]
		for j in 13:
			_border(side,j)
			strips.append(_batch())
		var total:=roundi(route.length/4.2)
		var span:float=route.length/total
		for i in total:
			var d:float=(i+.5)*span
			var gps:float=route.gps[int(d/route.step)%route.count]
			if route.in_fork(d) and side<0.:continue
			var shelf:=gps>=534. and gps<887.
			var open_floor:=gps>=339. and gps<534.
			var density:=.66 if shelf else .52 if open_floor else .39
			var patch:=.15*sin(.173*d+side)+.079*cos(.031*d)
			if _rng.randf()>density+patch:continue
			if verges.clear(d,side,2.3):continue
			var a:Vector3=route.point(d-.5*span,5.8*side)
			var b:Vector3=route.point(d+.5*span,5.8*side)
			var basis:Basis=route.frame(d)
			basis.z=(a-b)/4.2
			var center:Vector3=route.point(d,5.8*side)
			var pos:Vector3=center.lerp((a+b)*.5,.37)-basis.x*5.8*side
			var variant:=_rng.randi_range(0,9)
			if _rng.randf()<(.48 if open_floor else .14):
				variant=_rng.randi_range(10,12)
			elif shelf:variant=_rng.randi_range(5,9)
			_instance(strips[variant],Transform3D(basis,pos),86.)

	if tread:_wash(route,tread)

# Small fans of broken granite washed into the margin, particularly where
# the high side meets a banked corner. Anchor each chip to the SAME triangle
# the tire would touch. Group in strips so only a few patches are drawn.
func _wash(route:RefCounted,tread:RefCounted)->void:
	_rng.seed=142357
	var start:=0.
	while start<route.length:
		var end:=minf(start+43.,route.length)
		for side:float in [-1.,1.]:
			var d:=start+_r(.1,1.76)
			while d<end:
				var s:float=route.gps[int(d/route.step)%route.count]
				if not (route.in_fork(d) and side<0.):
					var wall:bool=(s>170. and s<339.) or (s>534. and s<887.)
					var radius:=_r(.051,.15) if wall else _r(.036,.105)
					var edge:=_r(5.42,6.22)
					var ink:=Color("845944").lerp(Color("e4c399"),_r(.0,1.))
					var fall:=_r(-.97,.97)
					for k in _rng.randi_range(4,10):
						var t:=_rng.randf()
						var x:=clampf(edge+.36*t+_r(-.51,.5),4.94,6.33)
						var p:Vector3=route.point(d+fall*t+_r(-.43,.43),x*side)
						var ground:float=tread.support_height(p)
						if not is_finite(ground):continue
						var h:=radius*(1.-t*.7)
						p.y=ground-h*.041
						_rock(p,Vector3(_r(.74,1.06),_r(.40,.76),_r(.79,1.34))*h,ink)
				d+=_r(.71,3.71)
		if not _v.is_empty():_instance(_batch(),Transform3D.IDENTITY,98.)
		start=end

func _instance(mesh:Mesh,tr:Transform3D,limit:float)->void:
	var item:=MeshInstance3D.new()
	item.mesh=mesh
	item.material_override=_material
	item.transform=tr
	item.visibility_range_end=limit
	add_child(item)


func _border(side:float,j:int)->void:
	var d:=_r(-1.55,.23)
	if j>=4:
		var mass:=_r(.46,.74)
		_brush(_at(d,side,_r(5.81,6.18)),mass,j%2==0)
		if j in [7,8,9]:
			_brush(_at(d+.86,side,6.08),mass*_r(.46,.88),false)
	for k in _rng.randi_range(2,5):
		var s:=_r(-1.96,1.98)
		var origin:=_at(s,side,_r(5.48,6.32))
		var h:=_r(.16,.42)
		_grass(origin,h)
		if k%2==0:_grass(origin+_ray(s*7.)*.18,h*.7)
	for i in (3 if j>=10 else 1 if j==5 else 0):
		_flowers(_at(d+i*.35,side,_r(5.55,5.96)),_r(.34,.63),j==12)
	for i in 2:
		var pos:=_at(_r(-1.99,1.99),side,_r(5.91,6.28))
		var size:=_r(.076,.31)
		_rock(pos,Vector3(.91,_r(.5,.91),1.2)*size,Color("99765c").lerp(Color("e3c09c"),_r(.0,.95)))
	for i in 6:
		_pebbles(_at(_r(-2.1,2.1),side,_r(5.33,5.86)))


# Scratchy, airy clusters with a woody core. Hard angular splits and the
# isolated dry ends read against light sand even close to the road.
func _brush(base:Vector3,s:float,silver:bool)->void:
	var leaf:=Color("818669") if silver else Color("797337")
	var bleached:=Color("baab8e") if silver else Color("b8964a")
	var twig:=Color("88725d").lerp(Color("af9c85"),_r(.0,.72))
	var stem:=base-U*.15
	for i in 13:
		var axis:=_ray(2.39996*i+_r(-.13,.13))
		var side:=axis.cross(U)
		var height:=_r(.43,1.0)
		var tip:=base+(axis*(.78-height*.52)+U*height+side*_r(-.09,.09))*s
		var fork:=stem.lerp(tip,.56)+axis*_r(.02,.11)
		_branch([stem,fork,tip],[s*.028,s*.016,s*.004],3,twig)
		for k in 4:
			var ray:=_ray(k*2.39996+.47*i)
			var a:=fork.lerp(tip,_r(.04,.81))
			var b:=tip+ray*_r(.093,.23)*s+U*_r(-.18,.14)*s
			var edge:=ray.cross(U)
			var color:=leaf.lerp(bleached,_r(.09,.89))
			var width:=s*_r(.009,.016)
			var start:=_v.size()
			var bark_face:=(b-a).cross(edge).normalized()
			_put(a-edge*width,bark_face,twig,.71,TIMBER)
			_put(a+edge*width,bark_face,twig,.87,TIMBER)
			_put(b,bark_face,bleached,1.11,TIMBER)
			_face(start,start+1,start+2)
			if i%3==2:continue
			for n in 4:
				var span:=a.lerp(b,.31+n*.21)
				var to:=span+(U*_r(.05,.19)+edge*(.092 if n%2 else -.092))*s
				var half:=(ray*.61+axis*.44)*s*_r(.017,.057)
				var j:=_v.size()
				var face:=(to-span).cross(half).normalized()
				if face.y<0.:face=-face
				_put(span,face,color,.61,FELT)
				_put(span.lerp(to,.56)+half,face+half*2.,color,1.,FELT)
				_put(span.lerp(to,.63)-half,face-half*2.,color,.86,FELT)
				_put(to,face,color,1.23,FELT)
				_face(j,j+1,j+2)
				_face(j+2,j+1,j+3)


func _make_shader() -> void:
	var grain := FastNoiseLite.new()
	grain.seed=1126
	grain.frequency=.153
	grain.fractal_octaves=3
	var tile:=grain.get_seamless_image(256,256)
	tile.generate_mipmaps()
	var sh:=Shader.new()
	sh.code="""
shader_type spatial;
render_mode cull_disabled, diffuse_burley;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
varying vec3 local;
uniform bool surround=false;
#include "res://explore/bend.gdshaderinc"
void vertex(){
	local=VERTEX;
	if(surround) {
		float fade=1.-smoothstep(37.,65.,length(MODEL_MATRIX[3].xyz-CAMERA_POSITION_WORLD));
		float fold=bend_foliage((MODEL_MATRIX*vec4(VERTEX,1.)).xyz);
		VERTEX.y*=1.-.82*fold;
		VERTEX*=fade;
		VERTEX.y-=.2*(1.-fade);
	}
}
void fragment(){
	vec3 base=COLOR.rgb;
	vec2 uv=local.xy+local.z*vec2(.428,.831);
	float detail=texture(grain,uv*1.97).r-.5;
	float wash=texture(grain,uv*.21).r-.5;
	float fabric=step(.53,COLOR.a);
	float petal=step(.93,COLOR.a);
	float fringe=pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),2.5);
	if (COLOR.a<.22) {
		float wood=texture(grain,UV*vec2(1.87,.15)+vec2(.042*wash)).r-.5;
		float swirl=UV.x*53.+wash*3.17+wood*2.14;
		float ridge=cos(swirl)*.055+sin(swirl*2.77)*.036;
		base*=1.+.83*wood+.29*detail+.12*wash+ridge;
	}else if(COLOR.a<.5){
		float facets=texture(grain,local.xz*.39+local.y*vec2(.33,.17)).r-.5;
		base*=.88+detail*.21+wash*.13+facets*.29;
		vec3 facet=normalize(cross(dFdx(VERTEX),dFdy(VERTEX)));
		if (dot(facet,VIEW)<.0) facet=-facet;
		NORMAL=normalize(mix(NORMAL,facet,.59));
	} else {
		float thread_noise=texture(grain,local.zx*.74+local.y*vec2(.33,-.7)).r-.5;
		base*=vec3(.915,.912,.886)*(1.+detail*.59+.27*wash+.42*thread_noise);
		if(COLOR.a<.82){
			float wool=texture(grain,local.zy*4.82+local.x*vec2(2.29,.4)).r-.5;
			base*=1.+.49*wool;
			base+=vec3(.081,.066,.029)*fringe*(.91+wool);
		}

	}
	base*=.64+.36*smoothstep(-.03,.183,local.y);
	base+=fabric*vec3(.072,.059,.031)*fringe*max(.0,.97+detail);
	// Very thin leaves can extrapolate vertex color outside the triangle under MSAA.
	base=clamp(base,vec3(.001),vec3(1.12));
	ALBEDO=OUTPUT_IS_SRGB?base:pow(base,vec3(2.2));
	ROUGHNESS=.93-.17*petal;
	SPECULAR=.18;
	BACKLIGHT=ALBEDO*vec3(.54,.43,.29)*fabric;
	RIM=.11*fabric;
	RIM_TINT=.82;
	EMISSION=ALBEDO*fabric*(.08+.11*fringe+.06*petal);
}
"""
	_material.shader=sh
	_material.set_shader_parameter("grain",ImageTexture.create_from_image(tile))


func _at(d:float, side:float, offset:float) -> Vector3:
	return Vector3(side*offset,-.015,-d)


func _r(a:float,b:float) -> float:
	return _rng.randf_range(a,b)


func _ray(angle:float) -> Vector3:
	return Vector3(cos(angle),0,sin(angle))


func _put(p:Vector3, n:Vector3, ink:Color, shade:float, kind:float, uv:=Vector2.ZERO) -> void:
	_v.append(p)
	_n.append(n.normalized())
	_c.append(Color(ink.r*shade,ink.g*shade,ink.b*shade,kind))
	_uv.append(uv)


func _face(a:int,b:int,c:int) -> void:
	_idx.append(a)
	if (_v[c]-_v[a]).cross(_v[b]-_v[a]).dot(_n[a]+_n[b]+_n[c])>=0.:
		_idx.append(b)
		_idx.append(c)
	else:
		_idx.append(c)
		_idx.append(b)


func _join(cols:int) -> void:
	var offset:=_v.size()-cols
	for j in cols:
		var a:=offset+j
		var b:=offset+((j+1)%cols)
		_face(a-cols,a,b)
		_face(b,b-cols,a-cols)


func _batch() -> Mesh:
	var data:=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=_v
	data[Mesh.ARRAY_NORMAL]=_n
	data[Mesh.ARRAY_COLOR]=_c
	data[Mesh.ARRAY_TEX_UV]=_uv
	data[Mesh.ARRAY_INDEX]=_idx
	var surface:=ArrayMesh.new()
	surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	_v.clear()
	_n.clear()
	_c.clear()
	_uv.clear()
	_idx.clear()
	return surface


# The raised seed disk at the centre of a desert wildflower.
func _pompom(pos:Vector3, radii:Vector3, col:Color, count:=7, rows:=4) -> void:
	var spin:=_r(0.,TAU)
	var bottom:=_v.size()
	_put(pos-U*radii.y,-U,col,.5,PETAL)
	for i in range(1,rows):
		var angle:=i*PI/rows-PI*.5
		for k in count:
			var normal:=_ray(spin+k*TAU/count+i*.19)*cos(angle)+Vector3.UP*sin(angle)
			var p:=pos+radii*normal*_r(.91,1.07)
			var shade:=_r(.94,1.09)*(.85+normal.y*.23)
			_put(p,(normal/radii).normalized(),col,shade,PETAL)
		if i>1:_join(count)
	var cap:=_v.size()
	_put(pos+U*radii.y,U,col,1.11,PETAL)
	for j in count:
		var k:=(j+1)%count
		_face(bottom,bottom+1+j,bottom+1+k)
		_face(cap,cap-count+j,cap-count+k)


# Sweep a tapered twig or stalk along its centreline.
func _branch(points:PackedVector3Array, widths:PackedFloat32Array, sides:int, bark:Color) -> void:
	var tangent:=(points[1]-points[0]).normalized()
	var right:=tangent.cross(Vector3(0.22,.01,1)).normalized()
	var meters:=0.
	for i in points.size():
		tangent=(points[mini(points.size()-1,i+1)]-points[maxi(0,i-1)]).normalized()
		var face:=tangent.cross(right).normalized()
		right=face.cross(tangent)
		if i>0:meters+=points[i].distance_to(points[i-1])
		for k in sides:
			var angle:=k*TAU/sides+.085*i
			var n:=right*cos(angle)+face*sin(angle)
			var relief:=.91+.07*cos(3.*angle)+.052*sin(5.*angle)
			var shade:float=relief*_r(.87,1.13)
			_put(points[i]+n*widths[i]*relief,n,bark,shade,TIMBER,Vector2(float(k)/sides,meters))
		if i>0:_join(sides)
	# End grain needs a separate normal from the sides of the twig.
	var base:=_v.size()
	for k in sides:
		var src:=base-sides+k
		_put(_v[src],tangent,_c[src],1.,TIMBER,_uv[src])
	for k in range(1,sides-1):_face(base,base+k,base+k+1)


# Individual paired strips curl outward. Their color shifts from rust at the
# ground to sun-bleached seed heads along the outside of the clump.
func _grass(p:Vector3,h:float) -> void:
	var tint:=Color("d8b774").lerp(Color("8c824f"),_r(.0,1.))
	var root_tint:=tint.lerp(Color("6b4b31"),.41)
	var straw:=Color("edd6a0")
	for j in 17:
		var dir:=_ray(j*2.4)
		var w:=dir.cross(U)*h*_r(.012,.029)
		var base:=p+dir*_r(.0,.29)*h-U*.046
		var top:=base+(U*_r(.46,1.16)+dir*_r(.14,.96))*h
		var mid:=base.lerp(top,.59)+U*.125*h
		var n:=w.cross(top-base).normalized()
		_put(base-w,n,root_tint,.42,STRAW)
		_put(base+w,n,root_tint,.48,STRAW)
		_put(mid-w*.72,n,tint,.96,STRAW)
		_put(mid+w*.72,n,tint,1.,STRAW)
		_put(top,n,tint.lerp(straw,_r(.23,.97)),1.2,STRAW)
		var i:=_v.size()-5
		_face(i,i+1,i+2)
		_face(i+2,i+1,i+3)
		_face(i+2,i+3,i+4)
		# A few wind-bent stalks break the even height of the clump.
		if j%6==0:
			var stalk:=top+U*.49*h+dir*.15*h
			var side:=w*1.09
			n=side.cross(stalk-mid).normalized()
			i=_v.size()
			_put(mid-w*.36,n,tint,.76,STRAW)
			_put(mid+w*.36,n,tint,.91,STRAW)
			_put(stalk,n,straw,1.16,STRAW)
			_face(i,i+1,i+2)
			for k in 5:
				var pos:=stalk-(stalk-top)*k*.081
				var end:=pos+U*h*.13+side*(2.4 if k%2 else -2.4)
				i=_v.size()
				_put(pos-side,n,tint,.89,STRAW)
				_put(pos+side,n,straw,1.03,STRAW)
				_put(end,n,straw,1.19,STRAW)
				_face(i,i+1,i+2)


# Scatter the color among a handful of fine grass stems. Deliberately
# smaller and scarcer than the compact flowers on the tree crowns.
func _flowers(p:Vector3,s:float,violet:bool) -> void:
	var color:=Color("9f6ee1") if violet else Color("f9ab2f")
	var green:=Color("69844c")
	for j in 5:
		var foot:=p+_ray(j*2.40)*.28*s
		var flower:=foot+(U*_r(.38,.94)+_ray(j*1.45)*.18)*s
		_branch([foot-U*.074,flower],[.011*s,.006*s],3,green)
		var face:=Vector3(_r(-.62,.72),_r(.33,.95),_r(-.68,.92)).normalized()
		var across:=face.cross(U).normalized()
		var up:=face.cross(across)
		# Fine leaves at staggered nodes along each living stem.
		for k in 4:
			var dir:=_ray(k*2.4+j)
			var n:=_v.size()
			var root:=foot.lerp(flower,.12+.16*k)
			var end:=root+(dir*(.23-.032*k)+U*.104)*s
			var side:=dir.cross(U)
			var mid:=root.lerp(end,.45)+U*.046*s
			_put(root,U,green,.49,FELT)
			_put(mid-side*.027*s,U-side,green,.87,FELT)
			_put(mid+side*.027*s,U+side,green,1.07,FELT)
			_put(mid+U*.012*s,U,green,1.23,FELT)
			_put(end,U,green,1.15,FELT)
			_face(n,n+1,n+3)
			_face(n,n+3,n+2)
			_face(n+1,n+4,n+3)
			_face(n+3,n+4,n+2)
		_pompom(flower,Vector3.ONE*.041*s,Color("f6b134" if violet else "a35c1e"),4,2)
		var petals:=5 if violet else 8
		for k in petals:
			var a:=k*TAU/petals
			var dir:=across*cos(a)+up*sin(a)
			var crosswise:=face.cross(dir)
			var w:=crosswise*(.047 if violet else .028)*s
			var tip:=flower+(dir*.116+face*_r(.014,.069))*s
			var mid:=flower.lerp(tip,.57)
			var n:=_v.size()
			var lip:=mid+face*.008*s
			var vein:=mid-face*.007*s
			var centre:=color.lerp(Color("6a3b94") if violet else Color("ab3f17"),.72)
			var upper:=flower.lerp(tip,.93)+face*.009*s
			var bright:=color.lerp(Color("ffdfad"),.24)
			_put(flower,face,centre,.64,PETAL)
			_put(lip-w,face+crosswise*.48,color,1.05,PETAL)
			_put(lip+w,face-crosswise*.48,color,.96,PETAL)
			_put(vein,face,color,.85,PETAL)
			_put(upper-w*.81,face+crosswise*.24,bright,1.05,PETAL)
			_put(upper+w*.81,face-crosswise*.24,bright,1.13,PETAL)
			_put(tip+dir*.008*s,face,bright,1.12,PETAL)
			_face(n,n+1,n+3)
			_face(n,n+3,n+2)
			_face(n+1,n+4,n+3)
			_face(n+3,n+5,n+2)
			_face(n+3,n+4,n+6)
			_face(n+3,n+6,n+5)
			# Sunlit pollen on the seed disk.
			var center:=flower+face*s*.025+dir*.014*s
			_put(center-crosswise*.007*s,face,Color("e4a021"),.88,PETAL)
			_put(center+crosswise*.007*s,face,Color("e4a021"),.98,PETAL)
			_put(center+face*.029*s+dir*.008*s,face,Color("fbe484"),1.18,PETAL)
			_face(n+7,n+8,n+9)


func _pebbles(p:Vector3) -> void:
	var tint:=Color("916a55").lerp(Color("f3d6b3"),_r(.13,1.))
	for j in 4:
		var pos:=p+_ray(j*2.26)*_r(.03,.34)+U*.012
		var s:=_r(.032,.104)*(1.-j*.124)
		_rock(pos,Vector3(_r(.78,1.27),_r(.42,1.11),1.31)*s,tint)


func _rock(base:Vector3,radii:Vector3,col:Color) -> void:
	var sides:=8 if radii.x>.23 else 5
	var spin:=_r(0.,TAU)
	var tilt:=_ray(spin)*_r(.1,.42)
	var rings:=[Vector2(1.,-.39),Vector2(.95,.43),Vector2(.72,.86),Vector2(.48,.99),Vector2(.08,1.)]
	if radii.x<.16: rings=[Vector2(1.,-.25),Vector2(.88,.67),Vector2(.36,.97)]
	for k in rings.size():
		var row:Vector2=rings[k]
		for j in sides:
			var a:=spin+j*TAU/sides
			var dir:=_ray(a)
			var p:=dir*row.x*(1.+.134*cos(a*3.)) + U*(row.y+.37*dir.dot(tilt)+_r(-.064,.064)) + tilt*row.y
			var nick:=sin(float(j*11+k*3)+spin)
			p+=(dir*.094+U*.037)*nick*row.x
			var norm:=(dir*row.x+U*maxf(0.,row.y*1.72-.59)-tilt).normalized()
			var hue:=col.lerp(Color("9b6745"),.33*smoothstep(.31,.78,nick))
			_put(base+p*radii,norm,hue,_r(.86,1.12)*(.77+k*.09),STONE)
		if k>0:_join(sides)
	var a:=_v.size()-sides
	for i in range(1,sides-1):_face(a,a+i,a+i+1)
