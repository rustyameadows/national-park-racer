extends Node3D
## The soft goods are stitched along each leaf's center seam. Grain follows
## the long axis of the wooden pieces. A single shader colors all three materials.

const TIMBER := 0.10
const STONE := 0.32
const FELT := 0.64
const LEAF := 1.
const U := Vector3.UP
var _rng := RandomNumberGenerator.new()
var _route:RefCounted
var _material := ShaderMaterial.new()
var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _uv := PackedVector2Array()
var _c := PackedColorArray()
var _idx := PackedInt32Array()


func build(route:RefCounted) -> void:
	_route=route
	_make_shader()
	_rng.seed=821480
	# Cut reusable garden strips in their own frames. A bend changes the
	# length of each bank independently, so each strip fits its two ends.
	for side:float in [-1.,1.]:
		var strips:Array[Mesh]=[]
		for j in 13:
			_border(side,j)
			strips.append(_batch())
		var total:=roundi(route.length/4.2)
		var span:float=route.length/total
		for i in total:
			var d:float=(i+.5)*span
			var f:float=d/route.length
			var gps:float=route.gps[int(d/route.step)%route.count]
			var density:=.47 if gps>240. and gps<1200. else .32
			if route.in_fork(d) and side<0.:continue
			if _rng.randf()>density:continue
			var a:Vector3=route.point(d-.5*span,5.8*side)
			var b:Vector3=route.point(d+.5*span,5.8*side)
			var basis:Basis=route.frame(d)
			basis.z=(a-b)/4.2
			var center:Vector3=route.point(d,5.8*side)
			var pos:Vector3=center.lerp((a+b)*.5,.37)-basis.x*5.8*side
			_instance(strips[_rng.randi()%13],Transform3D(basis,pos),73.)
func _instance(mesh:Mesh,tr:Transform3D,limit:float)->void:
	var item:=MeshInstance3D.new()
	item.mesh=mesh
	item.material_override=_material
	item.transform=tr
	item.visibility_range_end=limit
	add_child(item)


func _border(side:float,j:int)->void:
	var d:=-2.1
	var factor:=_r(.6,1.07)
	while d<2.1:
		_moss(_at(d,side,_r(5.59,6.17)),_r(.27,.71)*factor)
		if _rng.randf()<.7:_grass(_at(d+.1,side,_r(5.43,5.93)),_r(.12,.34))
		if _rng.randf()<(.48 if j%3 else .1):_flowers(_at(d+.16,side,_r(5.49,5.99)),_r(.31,.77))
		d+=_r(.27,.78)
	for i in 4:
		d=_r(-2.1,2.1)
		var pos:=_at(d,side,_r(6.05,6.47))
		var sz:=_r(.36,.98)
		if i%2:_moss(pos,sz)
		else:_rock(pos,Vector3(.42,_r(.22,.51),.67)*sz,Color("d67342").lerp(Color("eca56f"),_r(.0,.84)))
	for i in 7:
		_pebbles(_at(_r(-2.1,2.1),side,_r(5.33,5.73)))
		if i%2:_grass(_at(_r(-2.1,2.1),side,_r(5.31,5.51)),_r(.074,.21))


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
void vertex(){local=VERTEX;}
void fragment(){
	vec3 base=COLOR.rgb;
	vec2 uv=local.xy+local.z*vec2(.428,.831);
	float detail=texture(grain,uv*1.97).r-.5;
	float wash=texture(grain,uv*.21).r-.5;
	float fabric=step(.53,COLOR.a);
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
			base+=vec3(.129,.071,.012)*fringe*(.91+wool);
		}
		if (COLOR.a>.82) {
			float aa=clamp(fwidth(UV.x)*.47,.01,.18);
			float thread=1.-smoothstep(.036,.036+aa,abs(UV.x));
			float dash=1.-smoothstep(.215,.34,abs(fract(UV.y*9.)-.5));
			float visible=smoothstep(.075,.145,UV.y)*(1.-smoothstep(.88,.95,UV.y));
			float stitch=thread*dash*visible*clamp(1.-aa*6.7,0.,1.);
			base=mix(base,vec3(1.,.824,.345),stitch*.86);
		}
	}
	base*=.64+.36*smoothstep(-.03,.183,local.y);
	base+=fabric*vec3(.109,.071,.018)*fringe*max(.0,.97+detail);
	ALBEDO=OUTPUT_IS_SRGB?base:pow(max(base,vec3(.001)),vec3(2.2));
	ROUGHNESS=.93;
	SPECULAR=.18;
	RIM=.18*fabric;
	RIM_TINT=.82;
	EMISSION=ALBEDO*fabric*(.08+.11*fringe);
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
	_n.append(n)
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


# A soft, irregular ball. The field of rounded leaves is made from the same
# cloth as the smaller wool clusters at the base of the trees.
func _pompom(pos:Vector3, radii:Vector3, col:Color, count:=7, rows:=4) -> void:
	var spin:=_r(0.,TAU)
	var bottom:=_v.size()
	_put(pos-U*radii.y,-U,col,.5,FELT)
	for i in range(1,rows):
		var angle:=i*PI/rows-PI*.5
		for k in count:
			var normal:=_ray(spin+k*TAU/count+i*.19)*cos(angle)+Vector3.UP*sin(angle)
			var p:=pos+radii*normal*_r(.91,1.07)
			var shade:=_r(.94,1.09)*(.85+normal.y*.23)
			_put(p,(normal/radii).normalized(),col,shade,FELT)
		if i>1:_join(count)
	var cap:=_v.size()
	_put(pos+U*radii.y,U,col,1.11,FELT)
	for j in count:
		var k:=(j+1)%count
		_face(bottom,bottom+1+j,bottom+1+k)
		_face(cap,cap-count+j,cap-count+k)


# Padded leaves with a long stitched vein and scalloped edges. Pitch and
# droop vary between upright leaves, hanging boughs, and flower petals.
func _leaf(root:Vector3, direction:Vector3, top:Vector3, length:float, width:float, col:Color, droop:float, stitched:=true, lobed:=false) -> void:
	var ax:=direction.normalized()
	var across:=top.cross(ax).normalized()
	var up:=ax.cross(across)
	var shape:PackedFloat32Array
	if lobed: shape=PackedFloat32Array([.12,.67,1.,.76,1.,.74,.16])
	elif stitched: shape=PackedFloat32Array([.13,.67,1.,.92,.69,.15])
	else: shape=PackedFloat32Array([.12,.83,1.,.15])
	var cols:=6 if stitched else 4
	var thick:=width*.32
	var base_ix:=_v.size()
	for i in shape.size():
		var f:=float(i)/(shape.size()-1)
		var center:=root+ax*length*f+up*length*droop*f*f
		var along:=(ax+up*2.*droop*f).normalized()
		var roof:=along.cross(across)
		var bulge:float=shape[i]
		for k in cols:
			var angle:=k*TAU/cols
			var xpos:=sin(angle)
			var side:=cos(angle)
			var p:=center+across*xpos*width*bulge+roof*thick*bulge*side
			var norm:=(across*xpos*.69+side*roof+along*(pow(f,5.)-.13)).normalized()
			var shade:=.69+.26*smoothstep(0.,.72,f)+.09*side
			_put(p,norm,col,shade,LEAF if stitched else FELT,Vector2(xpos,f))
		if i>0:_join(cols)
	for k in range(1,cols-1):
		_face(base_ix,base_ix+k,base_ix+k+1)
		_face(_v.size()-cols,_v.size()-cols+k,_v.size()-cols+k+1)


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
	var base:=_v.size()-sides
	for k in range(1,sides-1):_face(base,base+k,base+k+1)


# A wind-twisted trunk and one long horizontal bough form the frame in the
# opening shot. Raised runs of darker wood tie the knees to their forks.
func _juniper(p:Vector3,s:float,yaw:float) -> void:
	var bark:=Color("995633").lerp(Color("4e281c"),_r(.08,.47))
	var dark:=Color("50211b")
	var nodes:=PackedVector3Array()
	var widths:=PackedFloat32Array()
	var turn:=Basis(U,yaw)
	var knot:=_r(.68,1.3)
	for i in 25:
		var f:=i/24.
		var lean:=.29*sin(f*9.9)-1.74*f+.34*f*sin(21.*f)
		var offset:=Vector3(lean,-.12+f*7.44,.38*sin(f*9.)+.075*cos(f*24.))
		nodes.append(p+turn*offset*Vector3(s,s*.66+.34,s))
		widths.append((.54-.49*f+.26*exp(-f*29.)+.041*sin(f*24.*knot))*s)
	_branch(nodes,widths,16,bark)
	for j in 9:
		var vec:=_ray(j*.69813)*s
		var end:=p+vec*_r(.69,1.11)-U*.06
		_branch([p+U*.61,p+vec*.33+U*.28,p+vec*.56+U*.14,end],[.31*s,.25*s,.13*s,.048],7,bark)
		var ridge:=PackedVector3Array()
		var diameters:=PackedFloat32Array()
		for i in 17:
			var angle:=float(j)*.698+float(i)*.16
			ridge.append(nodes[i]+_ray(angle)*widths[i]*.89)
			diameters.append(.103*s*(1.-i*.051))
		_branch(ridge,diameters,6,bark.lerp(dark,_r(.06,.79)))
	var olive:=Color("627021").lerp(Color("ac8b2d"),_r(.18,.72))
	for j in 8:
		var axis:=turn*_ray(1.72+j*2.4)
		if j==0:axis=turn*Vector3(-1.,0.,.08)
		var base:=nodes[8+j]
		var length:=s*_r(1.91,2.91)
		if j==0:length=3.48*s
		var lift:=_r(.98,1.83)
		if j==0: lift=2.24
		var a:=base+axis*length*.14+U*lift*.26
		var b:=base+axis*length*.28+U*lift*.62
		var c:=base+axis*length*.62+U*lift*.74
		var e:=base+axis*length*.81+U*lift*.69
		var tip:=base+axis*length+U*lift
		if axis.x<-.4:
			tip.y=maxf(tip.y,4.84)
			c.y=maxf(c.y,4.21)
			e.y=maxf(e.y,4.01)
			b.y=maxf(b.y,3.48)
		var w:=s*(.37 if j==0 else .23)
		_branch([base,a,(a+b)*.5+U*.08,b,c,e,tip],[w,w*.87,w*.83,w*.77,w*.61,w*.42,w*.15],12,bark)
		_branch([a+U*w*.74,b+U*w*.67,c+U*w*.5,e+U*w*.31,tip],[w*.17,w*.17,w*.12,w*.1,w*.03],6,bark.lightened(.09))
		var fork:=b+_ray(j*2.4+yaw+.98)*length*.51+U*_r(.92,1.34)
		_branch([b,(b+fork)*.5+U*.14,fork],[.17,.138,.063],8,bark)
		_cluster(tip,s*_r(.86,1.14),olive)
		_cluster(fork,s*.69,olive)
		for k in 3:
			var joint:=c.lerp(tip,k*.36)
			var sprig:=joint+_ray(j*2.47+k*2.3)*s*_r(.68,1.24)+U*_r(.49,1.14)
			_branch([joint,joint.lerp(sprig,.74)+U*.089,sprig],[.116,.083,.034],6,bark)
			_cluster(sprig,s*_r(.44,.67),olive)
	_cluster(nodes[-1],s*1.26,olive)


func _cluster(tip:Vector3,s:float,olive:Color) -> void:
	var hue:=Color("204a20").lerp(olive,_r(.12,.99))
	_pompom(tip,Vector3(.53,.28,.56)*s,hue,7,3)
	var spin:=_r(0.,PI)
	for k in 8:
		var axis:=_ray(k*TAU/8.+spin)
		var origin:=tip+(U*.24+axis*.14)*s
		var direction:=axis-U*_r(-.135,.477)
		var color:=hue.lerp(Color("eabc2b"),_r(.19,.91) if k%4==0 else _r(-.12,.34))
		_leaf(origin,direction,U,s*_r(.79,1.25),.424*s,color,-.48,true,true)


# Firs have downward swept boughs interrupted by tiny folded shoots.
func _pine(p:Vector3,h:float) -> void:
	var trunk:=Color("78432a")
	var bend:=_ray(_r(.0,TAU))*_r(.03,.12)
	_branch([p,p+(U+bend)*h*.51,p+(U+bend*.64)*h],[h*.052,h*.034,.017],7,trunk)
	var color:=Color("193e2e").lerp(Color("4b5929"),_r(.0,.58))
	for i in 5:
		var f:=i/4.
		var base:=p+(U+bend*(1.-.36*f))*h*(.39+.56*f+.11*f*(1.-f))
		var radius:=h*(.29-.14*f)
		var ink:=color.lerp(Color("828432"),f*.33)
		_pompom(base-U*radius*.34,Vector3(.62,.48,.66)*radius,ink,7,4)
		var offset:=_r(0.,TAU)
		var n:=9-i
		for j in n:
			var axis:=_ray(offset+TAU*j/n)
			var arrow:=(axis-U*_r(.42,.93)).normalized()
			var extent:=radius*_r(.85,1.24)
			var tone:=ink.lerp(Color("9f9827"),_r(.02,.16))
			_leaf(base,arrow,axis,extent,extent*.29,tone,-.27,false)
			for k in [-1.,1.]:
				var twig:Vector3=arrow+U*.08+axis.cross(U)*.62*k
				_leaf(base+arrow*extent*.36,twig,axis,.58*extent,extent*.16,tone,-.22,false)
	_pompom(p+(U+bend*.64)*h,Vector3.ONE*.036*h,Color("878335"))


# Each mound uses an irregular felt core with tangled surface loops. A shell
# of tapered fibers breaks up the silhouette in glancing light.
func _moss(origin:Vector3,size:float) -> void:
	var hue:=_r(0.,1.)
	var color:=Color("364525").lerp(Color("777526"),minf(1.,hue*1.65))
	color=color.lerp(Color("c59b33"),maxf(0.,hue-.62)*2.6)
	var spin:=_r(.0,TAU)
	for j in 4:
		var f:=float(j)/3.
		var p:=origin+(_ray(spin+j*2.09)*.34*(1.43-f)+U*(.056+.092*f))*size
		var rad:=_r(.203,.346)*size
		var ink:=color.lerp(Color("cfa831"),_r(-.17,.38))
		var squash:=_r(.76,1.15)
		var radii:=Vector3(.92,squash,1.09)*rad
		_pompom(p,radii,ink,7 if j>=2 else 6,4 if j>=2 else 3)
		_fuzz(p,radii,ink,23 if j>=2 else 13)
		if j>=2:
			var angle:=_r(0,TAU)
			_loop(p,rad,angle)


func _fuzz(p:Vector3,radii:Vector3,ink:Color,n:int) -> void:
	var spin:=_r(.0,TAU)
	for j in n:
		var height:=(float(j)+.5)/n
		var angle:=j*2.39996+spin
		var side:=_ray(angle)
		var normal:=U*height+side*sqrt(1.-height*height)
		var crosswise:=side.cross(U)
		var twist:=crosswise*_r(-.37,.37)
		var root:=p+normal*radii*.79
		var tip:=p+radii*(normal*_r(1.01,1.23)+twist)
		var width:=crosswise*radii.x*_r(.014,.051)
		var thread:=ink.lerp(Color("f6d16b"),_r(.07,.34))
		_put(root+width,normal,ink,.84,FELT)
		_put(root-width,normal,ink,.81,FELT)
		_put(tip,normal,thread,1.17,FELT)
		var i:=_v.size()
		_face(i-1,i-2,i-3)


# Individual paired strips curl outward. Their color shifts from rust at the
# ground to sun-bleached seed heads along the outside of the clump.
func _grass(p:Vector3,h:float) -> void:
	var tint:=Color("cf983b").lerp(Color("827125"),_r(.0,1.))
	var root_tint:=tint.lerp(Color("892911"),.53)
	var straw:=Color("fac773")
	for j in 17:
		var dir:=_ray(j*2.4)
		var w:=dir.cross(U)*h*_r(.019,.043)
		var base:=p+dir*_r(.0,.29)*h-U*.015
		var top:=base+(U*_r(.46,1.16)+dir*_r(.14,.96))*h
		var mid:=base.lerp(top,.59)+U*.125*h
		var n:=(U*.48+dir).normalized()
		_put(base-w,n,root_tint,.42,FELT)
		_put(base+w,n,root_tint,.48,FELT)
		_put(mid-w*.72,n,tint,.96,FELT)
		_put(mid+w*.72,n,tint,1.,FELT)
		_put(top,n,tint.lerp(straw,_r(.23,.97)),1.2,FELT)
		var i:=_v.size()-5
		_face(i,i+1,i+2)
		_face(i+2,i+1,i+3)
		_face(i+2,i+3,i+4)


# A few loose strands loop over the felted tufts.
func _loop(center:Vector3, radius:float, theta:float) -> void:
	var wide:=_ray(theta)
	var side:=U.cross(wide)
	var thread:=Color("c89739")
	var thickness:=radius*.023
	var previous:=center+wide*radius
	for j in range(1,7):
		var angle:=j*PI/6.
		var n:=wide*cos(angle)+U*sin(angle)
		var pt:=center+n*Vector3(1.,.91,1.)*radius*_r(.86,1.055)+side*sin(angle*1.8)*radius*.21
		if j==1:
			_put(previous+side*thickness,wide,thread,.73,FELT)
			_put(previous-side*thickness,wide,thread,.82,FELT)
		_put(pt+side*thickness,n,thread,.94,FELT)
		_put(pt-side*thickness,n,thread,1.1,FELT)
		var a:=_v.size()-4
		_face(a,a+1,a+2)
		_face(a+1,a+2,a+3)


func _flowers(p:Vector3,s:float) -> void:
	var sunflower:=Color("d77708").lerp(Color("f0bf28"),_r(.02,.97))
	for j in 3:
		var foot:=p+_ray(j*2.40)*.21*s
		var flower:=foot+(U*_r(.37,.84)+_ray(j*1.45)*.22)*s
		var green:=Color("637734")
		_branch([foot,flower],[.022*s,.014*s],4,green)
		_leaf(foot.lerp(flower,.38),_ray(j*2.14)+U*.52,U,.24*s,.079*s,green,-.22,false)
		var face:=Vector3(_r(-.56,.53),_r(.23,.73),.81).normalized()
		var across:=face.cross(U).normalized()
		var up:=face.cross(across)
		_pompom(flower,Vector3.ONE*.046*s,Color("b7510b"),5,3)
		for k in 6:
			var direction:=across*cos(k*PI/3)+up*sin(k*PI/3)
			_leaf(flower,direction,face,.136*s,.063*s,sunflower,.25,false)


func _pebbles(p:Vector3) -> void:
	var tint:=Color("b95c31").lerp(Color("ffbe89"),_r(.13,1.))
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
			var norm:=(dir*row.x+U*maxf(0.,row.y*1.72-.59)-tilt).normalized()
			_put(base+p*radii,norm,col,_r(.86,1.12)*(.77+k*.09),STONE)
		if k>0:_join(sides)
	var a:=_v.size()-sides
	for i in range(1,sides-1):_face(a,a+i,a+i+1)
