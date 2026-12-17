extends "res://roadside.gd"
## The loss markers, station and shelf all use the same bevelled joinery
## as the race gates. Each belonging is one mesh, reused for its shelf copy.
const X:=Vector3.RIGHT
const Y:=Vector3.UP
const Z:=Vector3.BACK
const FACE:=Basis(X,Z,-Y)
const SIDES:=[-1.,1.]
const INK:=.19
const PAPER:=.34
const GLASS:=.42
const DARK:="2b3231"
const BUTTER:="ffecc2"
const NUT:="803f27"
const GOLD:="efb64f"
const TEAL:="105b58"
const CHILI:="de4221"
var surface:ShaderMaterial

func prepare(shared:ShaderMaterial)->void:
	surface=shared
	_rng.seed=6628
	_chamfer_template()

func block(p:Vector3,size:Vector3,col:String,m:=WOOD,rounding:=.016,b:=Basis.IDENTITY)->void:
	_cut(p,size,b,minf(size[size.min_axis_index()]*.42,rounding),col,false,m)

func turn(p:Vector3,section:Array,col:String,m:=STEEL,b:=Basis.IDENTITY,n:=20)->void:
	var profile:=PackedVector2Array()
	var colors:=[]
	for i in range(0,section.size(),2):
		profile.append(Vector2(section[i],section[i+1]))
		colors.append(col)
	_turned(p,b,profile,colors,n,m)

func rod(a:Vector3,b:Vector3,r:float,col:String,m:=WOOD,sides:=12,tip:=-1.)->void:
	var y:=(b-a).normalized()
	var x:=(X if absf(y.x)<.85 else Y).slide(y).normalized()
	var length:=a.distance_to(b)
	var end:=r if tip<.0 else tip
	var round_:=minf(length*.22,r*.17)
	turn(a,[.0,.0,r*.87,.0,r,round_,end,length-round_,end*.88,length,.0,length],col,m,Basis(x,y,x.cross(y)),sides)

func wheel(p:Vector3,r:float,d:float,col:String,mat:=BRASS,axis:=Z)->void:
	rod(p-axis*d*.5,p+axis*d*.5,r,col,mat,18)

func badge(p:Vector3,r:float,col:=TEAL)->void:
	wheel(p,r,.009,col,PAINT)
	wheel(p+Z*.006,r*.77,.008,GOLD,INK)
	# The little summit patch belongs to PARKBOUND, not an agency seal.
	for s:float in SIDES:
		block(p+Vector3(s*.21,-.14,.0)*r+Z*.013,Vector3(.55,.76,.06)*r,TEAL,INK,.002,Basis(Z,.71*s))

func belonging(kind:String)->MeshInstance3D:
	match kind:
		"hat":_hat()
		"bottle":_canteen()
		"camera":_camera()
		"glasses":_binoculars()
		"pack":_rucksack()
	var mesh:=_panel_mesh()
	var item:=MeshInstance3D.new()
	item.mesh=mesh
	item.name=kind
	item.material_override=surface
	add_child(item)
	return item

func _hat()->void:
	# Rolled, tilted brim with a stitched edge and two pinches in the crown.
	var points:=PackedVector3Array()
	for j in 57:
		var a:=TAU*j/56.
		var edge:=Vector3(.479*cos(a),-.135+.064*cos(2.*a)+.026*sin(a),.411*sin(a))
		var p:=_p.size()
		points.append(edge)
		for k in 5:
			var t:=k*.25
			var q:=Vector3(.248*cos(a),-.14,.218*sin(a)).lerp(edge,t)
			q.y-=.024*sin(t*PI)
			var n:=Vector3(-cos(a)*(edge.y+.14)*4.,1.,-sin(a)*(edge.y+.14)*4.).normalized()
			_vertex(q,n,Color(1.,.727,.297,HEMP),Vector2(q.x,q.z))
			if j and k:_pair(p+k-6,p+k-1,p+k-5,p+k)
		if j%2==1:
			var q:=edge*.941+Y*.005
			_wire(PackedVector3Array([q,q+Vector3(-sin(a),.0,cos(a))*.05]),Y,.005,BUTTER,HEMP)
	_wire(points,Y,.016,"b46724",HEMP,8)
	turn(Vector3.ZERO,[.0,-.141,.274,-.141,.276,-.108,.272,-.04,.249,.105,.217,.166,.171,.176,.11,.153,.0,.118],"ffbe49",HEMP,Basis.IDENTITY.scaled(Vector3(1.,1.,.89)),40)
	turn(Vector3.ZERO,[.275,-.117,.288,-.102,.282,-.003,.269,.008],CHILI,HEMP,Basis.IDENTITY.scaled(Vector3(1.,1.,.89)),40)
	badge(Vector3(.0,-.056,.255),.067)
	for s:float in SIDES:
		for j in 2:
			wheel(Vector3(s*.151,.078,.187)+X*s*.041*j,.013,.012,NUT,BRASS,Vector3(s*.68,.0,.74))

func _canteen()->void:
	# Pressed enamel body, rolled top lip, cream stripe, brass screw cap.
	var oval:=Basis.IDENTITY.scaled(Vector3(1.,1.,.61))
	turn(Vector3.ZERO,[.0,-.358,.167,-.358,.202,-.321,.22,-.236,.218,.089,.204,.155,.141,.209,.085,.223,.082,.265,.0,.265],"179dd4",ENAMEL,oval,32)
	turn(Vector3.ZERO,[.22,-.152,.225,-.146,.225,-.004,.219,.0],BUTTER,HEMP,oval,32)
	turn(Vector3.ZERO,[.0,.212,.102,.212,.104,.225,.09,.238,.09,.285,.0,.285],DARK,STEEL)
	turn(Vector3.ZERO,[.0,.265,.108,.265,.115,.286,.115,.368,.099,.381,.0,.381],CHILI,ENAMEL)
	for j in 16:
		var b:=Basis(Y,j*PI/8.)
		block(b*Vector3(0.,.328,.115),Vector3(.013,.062,.012),"a83c22",ENAMEL,.004,b)
	_wire(PackedVector3Array([Vector3(.2,.129,.0),Vector3(.323,.235,-.018),Vector3(.304,.358,.0),Vector3(.102,.317,.0)]),Z,.021,NUT,HEMP,8)
	for s:float in SIDES:
		block(Vector3(.208*s,-.108,.0),Vector3(.047,.391,.075),NUT,HEMP)
		wheel(Vector3(.223*s,.041,.036),.018,.027,GOLD)
	badge(Vector3(.0,-.074,.142),.081,"1c6685")

func _camera()->void:
	block(Vector3.ZERO,Vector3(.71,.424,.302),CHILI,ENAMEL,.063)
	block(Y*.148,Vector3(.728,.147,.316),"ffda8c",BRASS,.023)
	block(-Y*.2,Vector3(.703,.057,.297),DARK,STEEL)
	block(Vector3(-.012,.239,-.012),Vector3(.228,.139,.241),DARK,STEEL,.037)
	block(Vector3(-.012,.25,.105),Vector3(.138,.073,.033),"73bbca",GLASS)
	block(Vector3(-.252,.116,.157),Vector3(.134,.079,.024),BUTTER,INK)
	for s:float in SIDES:
		wheel(Vector3(s*.241,.237,.0),.067,.057,DARK,STEEL,Y)
		wheel(Vector3(s*.241,.27,.0),.053,.022,CHILI if s>0 else GOLD,ENAMEL,Y)
		wheel(Vector3(s*.349,.092,.0),.027,.084,GOLD,BRASS,X)
		for j in 3:
			block(Vector3(s*(.249+j*.027),-.079,.153),Vector3(.011,.147,.015),NUT,HEMP)
	turn(Vector3(.0,-.021,.127),[.0,.0,.197,.0,.187,.038,.157,.063,.155,.162,.151,.179,.0,.179],DARK,STEEL,FACE,32)
	for j in 3:wheel(Vector3(.0,-.021,.21+.036*j),.161,.014,GOLD,BRASS)
	wheel(Vector3(.0,-.021,.309),.118,.021,"144959",GLASS)
	wheel(Vector3(-.039,.03,.321),.026,.006,BUTTER,INK)
	var strap:=PackedVector3Array()
	for j in 24:
		var a:=j*PI/23.
		strap.append(Vector3(.368*cos(a),.089+.247*sin(a),-.26*sin(a)))
	_wire(strap,Z,.023,NUT,HEMP,8)

func _binoculars()->void:
	var strap:=PackedVector3Array()
	for j in 25:
		var a:=j*PI/24.
		strap.append(Vector3(.377*cos(a),.036-.36*sin(a),-.078-.052*sin(a)))
	_wire(strap,Z,.029,"a24a28",HEMP,8)
	var b:=Basis(X,.55)
	for side:float in SIDES:
		var p:=X*side*.186
		var axis:=b*FACE
		turn(p,[.0,-.298,.093,-.298,.104,-.269,.106,-.114,.134,-.109,.178,.187,.173,.249,.0,.249],TEAL,ENAMEL,axis,28)
		for z:float in [-.242,-.15,.175,.253]:
			wheel(p+b.z*z,.181 if z>0 else .111,.024,GOLD,BRASS,b.z)
		wheel(p+b.z*.099,.174,.108,NUT,HEMP,b.z)
		wheel(p+b.z*.266,.148,.056,DARK,STEEL,b.z)
		wheel(p+b.z*.295,.126,.012,"377899",GLASS,b.z)
		wheel(p+b*Vector3(-.036,.058,.303),.024,.01,BUTTER,INK,b.z)
		rod(p+b.y*.024,p+X*side*.192+b.y*.024,.046,NUT,BRASS)
	block(-b.z*.021,Vector3(.391,.098,.162),DARK,STEEL,.021,b)
	wheel(b.y*.086,.062,.185,GOLD,BRASS,b.z)

func _rucksack()->void:
	block(Vector3.ZERO,Vector3(.564,.667,.346),"ffad19",HEMP,.108)
	block(Vector3(.0,-.129,.184),Vector3(.445,.267,.132),"f58c1f",HEMP,.059)
	block(Vector3(.0,.174,.134),Vector3(.554,.247,.166),"ffd556",HEMP,.063)
	block(Vector3(.0,-.294,.0),Vector3(.52,.105,.325),NUT,HEMP,.045)
	_wire(PackedVector3Array([Vector3(-.092,.301,.0),Vector3(-.082,.418,.0),Vector3(.082,.416,.0),Vector3(.092,.298,.0)]),Z,.029,NUT,HEMP,8)
	for s:float in SIDES:
		var t:=X*.154*s
		block(t+Vector3(.0,.094,.234),Vector3(.051,.296,.027),NUT,HEMP)
		block(t+Vector3(.0,.064,.251),Vector3(.08,.067,.018),GOLD,BRASS)
		block(t+Vector3(.0,.068,.262),Vector3(.046,.03,.012),NUT,HEMP)
		_wire(PackedVector3Array([t+Vector3(.0,.258,-.127),t+Vector3(.0,.21,-.305),t+Vector3(.0,-.072,-.332),t+Vector3(.0,-.248,-.111)]),X,.039,TEAL,HEMP)
		block(X*.287*s-Y*.127,Vector3(.116,.238,.234),CHILI,HEMP,.044)
	badge(Vector3(.0,.16,.218),.087)
	for j in 10:block(Vector3(-.152+j*.034,-.084,.252),Vector3(.017,.006,.006),BUTTER,HEMP,.002)

func _light(burst:bool,radius:float)->MeshInstance3D:
	var mat:=ShaderMaterial.new()
	mat.shader=preload("find_light.gdshader")
	mat.set_shader_parameter("burst",burst)
	mat.set_shader_parameter("radius",radius)
	var beacon:=MeshInstance3D.new()
	beacon.material_override=mat
	beacon.mesh=_panel_mesh()
	beacon.extra_cull_margin=3.
	beacon.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(beacon)
	return beacon

func _flecks(n:int,wide:bool)->void:
	for i in n:
		var a:=TAU*i/n
		var color:=Color(1.,1. if i%3==0 else .4,0.)
		var uv:=Vector2(a,fposmod(float(i)*.618,1.))
		var w:=.035+.037*uv.y
		var j:=_p.size()
		_vertex(Vector3.ZERO,Z,color,uv)
		for k in 8:
			var ray:=(X if wide else Y)*cos(k*PI*.25)+(Y if wide else X)*sin(k*PI*.25)
			_vertex(ray*w*(.34 if k%2 else (1.48 if k%4==0 else 1.)),Z,color,uv)
			_idx.append_array(PackedInt32Array([j,j+1+k,j+1+(k+1)%8]))

func beacon(outpost:bool)->MeshInstance3D:
	for i in 97:
		var a:=TAU*i/96.
		for r:float in [.0,.76,.842,.882,.969,1.]:
			var j:=_p.size()
			_vertex(Vector3(cos(a)*r,.0,sin(a)*r),Y,Color.BLACK,Vector2(a,r))
			if i and r>.0:_pair(j-7,j-1,j-6,j)
	_flecks(9,false)
	return _light(false,1.42 if outpost else .78)

func sparkles()->MeshInstance3D:
	_flecks(23,true)
	return _light(true,1.)
