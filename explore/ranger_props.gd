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

func belonging(kind:String)->Mesh:
	match kind:
		"hat":_hat()
		"bottle":_canteen()
		"camera":_camera()
		"glasses":_binoculars()
		"pack":_rucksack()
		"mug":_mug()
		"compass":_compass()
		"book":_sketchbook()
		"lantern":_camp_lamp()
		"beanie":_cap()
		"lunchbox":_lunchbox()
		"bear":_teddy()
	return _panel_mesh()

func _hoop(p:Vector3,rx:float,ry:float,t:float,col:String,m:=BRASS,a:=.0,b:=TAU)->void:
	var curve:=PackedVector3Array()
	for j in 25:
		var phi:=lerpf(a,b,j/24.)
		curve.append(p+Vector3(rx*cos(phi),ry*sin(phi),.0))
	_wire(curve,Z,t,col,m,8)

func _mug()->void:
	var p:=-X*.068
	turn(p,[.0,-.262,.204,-.262,.243,-.25,.263,-.201,.268,.198,.276,.219,.276,.243,.25,.248,.244,.218,.237,-.17,.216,-.204,.0,-.204],"14a99e",ENAMEL,Basis.IDENTITY,36)
	turn(p,[.0,-.263,.221,-.263,.25,-.244,.256,-.222],BUTTER,ENAMEL)
	turn(p,[.251,.181,.263,.224,.281,.227,.284,.242,.274,.255,.247,.255,.24,.241,.244,.215],DARK,STEEL,Basis.IDENTITY,36)
	_hoop(p+X*.299,.144,.17,.038,"1e7776",ENAMEL,-1.95,1.95)
	# Speckled enamel with a sun-and-mountain badge.
	for j in 34:
		var b:=Basis(Y,j*2.4)
		var pos:=p+b.z*.263+Y*_rng.randf_range(-.174,.19)
		wheel(pos,_rng.randf_range(.004,.011),.013,BUTTER,INK,b.z)
	badge(p+Z*.266,.139,"a6341f")

func _compass()->void:
	_hoop(Y*.348,.091,.096,.018,GOLD)
	wheel(Y*.289,.055,.105,NUT,BRASS,Y)
	turn(Vector3.ZERO,[.0,-.082,.279,-.082,.322,-.049,.322,.059,.303,.086,.285,.089,.28,.062,.0,.06],GOLD,BRASS,FACE,44)
	wheel(Z*.064,.277,.014,"173e42",ENAMEL)
	wheel(Z*.073,.247,.009,BUTTER,PAINT)
	for i in 32:
		var b:=Basis(Z,i*TAU/32.)
		var major:=i%8==0
		block(b.y*(.195 if major else .221)+Z*.081,Vector3(.025 if major else .011,.076 if major else .035,.009),CHILI if i==0 else TEAL,INK,.003,b)
	for s:float in SIDES:
		var needle:=Basis(Z,-.58)*Y*s
		rod(Z*.102,Z*.102+needle*.224,.047,CHILI if s>0 else "143963",ENAMEL,5,.003)
	wheel(Z*.145,.034,.018,GOLD)

func _sketchbook()->void:
	block(Vector3.ZERO,Vector3(.481,.589,.129),BUTTER,PAPER)
	for s:float in SIDES:
		block(Z*.075*s,Vector3(.507,.616,.037),TEAL,HEMP,.015)
	block(-X*.24,Vector3(.049,.605,.18),"124a4d",HEMP)
	for i in 6:
		var p:=Y*(i*.093-.225)-X*.24
		_wire(PackedVector3Array([p+Vector3(.067,.0,.096),p+Vector3(-.064,.0,.115),p+Vector3(-.064,.0,-.106),p+Vector3(.067,.0,-.093)]),Y,.014,GOLD,BRASS,8)
	block(X*.167,Vector3(.042,.629,.203),"df5429",HEMP)
	block(Vector3(-.016,.015,.095),Vector3(.269,.32,.012),BUTTER,PAPER)
	badge(Vector3(-.016,.053,.105),.093)
	for j in 2:block(Vector3(-.016,-.072-.037*j,.107),Vector3(.166,.011,.007),TEAL,INK)
	var p:=X*.281
	rod(p-Y*.208,p+Y*.262,.029,"ffb417",PAINT,6)
	rod(p-Y*.208,p-Y*.279,.029,"f6c998",WOOD,6,.004)
	rod(p-Y*.26,p-Y*.288,.012,DARK,INK,7,.001)
	wheel(p+Y*.257,.03,.043,GOLD,BRASS,Y)
	wheel(p+Y*.301,.028,.045,CHILI,HEMP,Y)
	block(Vector3(.264,.03,.0),Vector3(.114,.084,.104),NUT,HEMP)

func _camp_lamp()->void:
	_hoop(Y*.12,.236,.303,.015,DARK,STEEL,-.24,PI+.24)
	turn(Vector3.ZERO,[.0,-.366,.205,-.366,.216,-.328,.19,-.209,.14,-.184,.0,-.184],CHILI,ENAMEL)
	turn(Vector3.ZERO,[.0,-.2,.119,-.2,.16,-.135,.149,.062,.116,.144,.0,.144],"ffcc6d",GLASS)
	turn(Vector3.ZERO,[.0,.12,.192,.12,.207,.145,.094,.217,.094,.259,.0,.263],CHILI,ENAMEL)
	for y:float in [-.34,-.189,.117,.262]:wheel(Y*y,.221 if y<-.3 else .179 if y<.24 else .078,.023,GOLD,BRASS,Y)
	for s:float in SIDES:
		rod(Vector3(s*.185,-.226,.0),Vector3(s*.19,.133,.0),.02,TEAL,STEEL)
		_wire(PackedVector3Array([Vector3(s*.129,-.206,.105),Vector3(.0,-.041,.171),Vector3(-s*.129,.13,.106)]),Z,.01,NUT,BRASS,6)
		wheel(Vector3(.203*s,.065,.0),.038,.075,GOLD,BRASS,X)
	wheel(Vector3(.0,-.26,.208),.044,.037,DARK,STEEL)

func _ball(p:Vector3,sizes:Vector3,col:String,m:=HEMP)->void:
	var section:=[]
	for j in 13:
		var a:=PI*(j/12.-.5)
		section.append(maxf(.0,cos(a)))
		section.append(sin(a))
	turn(p,section,col,m,Basis.IDENTITY.scaled(sizes),20)

func _cap()->void:
	var plum:="933359"
	turn(Vector3.ZERO,[.0,-.221,.261,-.221,.27,-.121,.25,.083,.195,.194,.102,.251,.0,.263],plum,HEMP,Basis.IDENTITY,32)
	turn(Vector3.ZERO,[.249,.048,.262,.059,.246,.116,.229,.124],CHILI,HEMP)
	turn(Vector3.ZERO,[.0,-.27,.27,-.27,.294,-.234,.294,-.092,.27,-.06,.0,-.056],CHILI,HEMP,Basis.IDENTITY,32)
	for j in 36:
		var b:=Basis(Y,j*PI/18.)
		rod(b.z*.29-Y*.237,b.z*.29-Y*.092,.013,"f0713c",HEMP,6)
		rod(b.z*.264-Y*.063,b.z*.252+Y*.043,.009,"be5274",HEMP,6)
	_ball(Y*.316,Vector3(.123,.116,.122),GOLD)
	for i in 12:
		var b:=Basis(Y,i*2.4)
		_ball(b.z*.087+Y*(.271+i*.009),Vector3.ONE*.049,"ffcb59")
	block(Vector3(.0,-.169,.299),Vector3(.162,.123,.023),BUTTER,HEMP)
	badge(Vector3(.0,-.163,.313),.05)

func _lunchbox()->void:
	block(-Y*.071,Vector3(.689,.331,.322),"f99019",ENAMEL,.047)
	block(Y*.162,Vector3(.708,.161,.35),CHILI,ENAMEL,.062)
	block(Y*.081,Vector3(.711,.043,.349),BUTTER,ENAMEL)
	_wire(PackedVector3Array([Vector3(-.147,.235,.0),Vector3(-.14,.353,.0),Vector3(.14,.353,.0),Vector3(.147,.235,.0)]),Z,.032,TEAL,HEMP)
	for s:float in SIDES:
		var p:=X*(s*.217)
		block(p+Y*.07+Z*.184,Vector3(.084,.172,.037),NUT,BRASS)
		block(p+Y*.092+Z*.204,Vector3(.069,.083,.026),GOLD,BRASS)
		wheel(p+Y*.019+Z*.206,.015,.008,BUTTER)
		wheel(X*(s*.146)+Y*.244,.055,.032,GOLD,BRASS,Y)
	badge(Vector3(.0,-.059,.164),.116)

func _teddy()->void:
	# Tiny mended camping bear with felt pads, glass eyes and a tied scarf.
	var brown:="a15429"
	var honey:="d58a42"
	_ball(-Y*.134,Vector3(.181,.215,.144),brown)
	_ball(Vector3(.0,.141,.016),Vector3(.238,.205,.175),honey)
	_ball(Vector3(.0,.092,.174),Vector3(.123,.078,.056),"ffd197")
	for s:float in SIDES:
		var p:=X*s
		_ball(p*.185+Y*.291,Vector3(.095,.098,.062),brown)
		_ball(p*.185+Y*.291+Z*.042,Vector3(.059,.061,.036),"ffb670")
		_ball(p*.101+Y*.161+Z*.17,Vector3.ONE*.036,DARK,GLASS)
		_ball(p*.101+Vector3(-.009,.174,.2),Vector3.ONE*.009,BUTTER,INK)
		_ball(p*.184-Y*.135,Vector3(.079,.129,.095),honey)
		_ball(p*.129-Y*.263+Z*.105,Vector3(.109,.103,.108),brown)
		_ball(p*.129-Y*.271+Z*.199,Vector3(.07,.062,.025),"ffc68b")
		rod(Vector3(.0,.073,.232),p*.039+Vector3(.0,.082,.226),.006,DARK,HEMP,6)
	_ball(Vector3(.0,.112,.229),Vector3(.041,.027,.019),DARK,GLASS)
	rod(Vector3(.0,.073,.232),Vector3(.0,.108,.232),.006,DARK,HEMP,6)
	wheel(-Y*.041,.174,.082,"00867f",HEMP,Y)
	block(Vector3(.116,-.113,.152),Vector3(.077,.188,.046),"0a9691",HEMP,.015,Basis(Z,.4))
	_ball(Vector3(.1,-.043,.152),Vector3.ONE*.048,TEAL)
	badge(Vector3(-.054,-.129,.143),.038)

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
