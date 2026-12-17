extends "ranger_props.gd"
## One original game kiosk per park. Reference details and departures from
## the historic buildings are recorded in geography/explore/lost-found.md.
const Rover=preload("rover.gd")
const Maple=preload("res://maple.gd")
const CEDAR:="975632"
const SHADE:="503328"
const SAGE:="2e6459"
const COPPER:="bc592e"
const GLYPHS:=preload("res://Lato-Black.ttf")
var shelf:Array[MeshInstance3D]=[]
var cloth:MeshInstance3D
var _night:=false
var _weather:=-1
var _park:String

func dress(host:Node3D,centre:Vector2,out:Vector2)->void:
	_park=host.code
	name="Lost and Found"
	var g:RefCounted=host.trail.ground
	var face:=Rover.vector(out.normalized(),.0)
	var axis:=Y.cross(face)
	basis=Basis(axis,Y,face)
	# Place the sill above the high corner. The deep foundation returns
	# into the DEM under the low corner, without flattening any terrain.
	var base:float=g.height(centre)
	for a:float in [-1.,.0,1.]:
		for b:float in [-1.,.0,1.]:
			base=maxf(base,g.height(centre+Rover.flat(axis)*2.1*a+out*1.48*b))
	position=Rover.vector(centre,base+.037)
	prepare(ShaderMaterial.new())
	surface.shader=preload("ranger.gdshader")
	surface.set_shader_parameter("noise_tile",host.skyart.get_shader_parameter("grain"))
	surface.set_shader_parameter("grit",preload("res://cork.png"))
	surface.set_shader_parameter("loom",Maple._loom if Maple._loom else Maple._detail_map("loom"))
	surface.set_shader_parameter("window_world",to_global(Vector3(.0,1.46,1.67)))
	host.basin.add(surface)
	_rng.seed={"JOTR":1964,"OLYM":1922,"YOSE":1925}[_park]
	# Fill the solid footprint so walking, orbit and aerial landings use
	# the same bounds as the walls. The front opening remains approachable.
	g.shelter_from_world=transform.affine_inverse()
	g.shelter_bounds.assign([
		AABB(Vector3(-2.19,-.48,-1.57),Vector3(4.38,2.95,3.14)),
		AABB(Vector3(-1.56,.674,1.51),Vector3(3.12,.215,.465)),
		AABB(Vector3(-2.24,2.28,-1.83),Vector3(4.48,.57,4.51)),
	])
	if _park=="JOTR":
		g.shelter_bounds.append(AABB(Vector3(-2.82,2.49,-2.08),Vector3(5.86,.385,4.84)))
	else:
		g.shelter_bounds.append(AABB(Vector3(-2.64,2.34,-1.91),Vector3(5.28,.53,4.66)))
	for i in range(-3,4):
		for j in range(-2,3):
			var p:=centre+Rover.flat(axis)*.555*i+out*.52*j
			g.block(p,.509,base+(2.71 if _park=="JOTR" else 4.28))
	for s:float in SIDES:
		var radius:=.27 if _park=="YOSE" else .136
		g.block(centre+Rover.flat(axis)*1.966*s+out*2.32,radius,base+2.5)
		g.shelter_bounds.append(AABB(Vector3(1.966*s-radius,-.35,2.32-radius),Vector3(radius*2.,2.91,radius*2.)))
	block(-Y*.201,Vector3(4.34,.45,3.025),"897568",BLOCK,.04)
	block(-Y*.043,Vector3(4.41,.138,3.039),"be9c76",BLOCK,.02)
	block(Vector3(.0,1.19,-.39),Vector3(4.07,2.36,2.13),SHADE)
	# The return window actually recesses into the cabin, with a shelf,
	# bulletin board, short side walls and a wooden ceiling.
	for side:float in SIDES:
		block(Vector3(1.734*side,1.19,1.03),Vector3(.694,2.38,.833),SHADE)
	block(Vector3(.0,.397,1.04),Vector3(2.82,.77,.839),SHADE)
	block(Vector3(.0,2.297,1.045),Vector3(2.81,.23,.849),SHADE)
	match _park:
		"JOTR":_cottonwood()
		"OLYM":_hoh()
		"YOSE":_village()
	_window()
	_station_sign()
	_signal()
	light(.0,host.night,host.weather)

func rack(i:int,mesh:Mesh,material:ShaderMaterial)->void:
	var proxy:=MeshInstance3D.new()
	proxy.mesh=mesh
	proxy.material_override=material
	var size:=.65
	proxy.scale=Vector3.ONE*size
	proxy.position=Vector3((i-1)*.773,1.44-size*mesh.get_aabb().position.y,.955)
	proxy.rotation.y=(i-1)*-.24
	add_child(proxy)
	shelf.append(proxy)

func light(t:float,night:bool,weather:int)->void:
	if _night!=night or _weather!=weather:
		_night=night
		_weather=weather
		surface.set_shader_parameter("after_dark",float(night))
		var sky:=preload("res://forecast.gd").mode(_park,weather)
		surface.set_shader_parameter("damp",float(sky in ["Rain","Sun shower"]))
		surface.set_shader_parameter("snow",float(sky=="Snow"))
	if cloth:
		cloth.rotation.y=.19*sin(3.*t)+.065*cos(7.*t)
		cloth.rotation.x=.063*sin(5.*t)

func _letters(message:String,p:Vector3,w:float,h:float,col:String,b:=Basis.IDENTITY)->void:
	var type:=TextMesh.new()
	type.text=message
	type.font=GLYPHS
	type.font_size=73
	type.pixel_size=.005
	type.depth=.009
	type.curve_step=1.25
	var bounds:=type.get_aabb()
	var fit:=Vector3(w/bounds.size.x,h/bounds.size.y,1.)
	# Merge the extruded lettering into the station batch. It remains
	# legible through perspective and fog, with no billboard or local font.
	var data:=type.get_mesh_arrays()
	var points:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
	var normals:PackedVector3Array=data[Mesh.ARRAY_NORMAL]
	var base:=_p.size()
	var ink:=Color(col)
	ink.a=INK
	for i in points.size():
		var q:Vector3=(points[i]-bounds.get_center())*fit
		_vertex(p+b*q,b*normals[i],ink,Vector2(q.x,q.y))
	if data[Mesh.ARRAY_INDEX]!=null:
		for i in data[Mesh.ARRAY_INDEX]:_idx.append(base+i)
	else:
		for i in points.size():_idx.append(base+i)

func _station_sign()->void:
	var desert:=_park=="JOTR"
	var y:=2.37 if desert else 2.49
	var z:=2.397 if desert else 2.697
	var p:=Vector3(.0,y,z)
	block(p,Vector3(3.46,.557,.118),"643820" if not desert else "8c472d",WOOD,.048)
	block(p+Z*.062,Vector3(3.355,.477,.048),TEAL,PAINT,.018)
	_letters("LOST & FOUND",p+Z*.099,2.794,.259,BUTTER)
	for s:float in SIDES:
		_stud(p+X*s*1.54+Z*.09,Basis.IDENTITY,.045)
		block(p+Y*s*.216+Z*.09,Vector3(3.12,.017,.009),GOLD,INK)
		if desert:block(p+X*s*1.248+Y*.212-Z*.067,Vector3(.072,.29,.077),SHADE,STEEL)
	if not desert:
		block(p+Y*.436-Z*.056,Vector3(1.868,.288,.118),"943a1e",PAINT,.022)
		_letters("RANGER",p+Y*.43+Z*.017,1.22,.161,BUTTER)
		for s:float in SIDES:_stud(p+Vector3(s*.805,.445,.01),Basis.IDENTITY,.031)
	else:
		# Paired, shallow wall plaques like the original side elevation.
		for side:float in SIDES:
			var b:=Basis(Y,side*PI*.5)
			for j in 2:
				var at:=Vector3(2.178*side,1.697-j*.278,-.685)
				block(at,Vector3(.99,.218,.071),"443625",PAINT,.014,b)
				_letters("RANGER" if j==0 else "STATION",at+b.z*.04,.831,.114,BUTTER,b)

func _window()->void:
	# Dark jambs and the deep sill throw contact shadows on the returns.
	for s:float in SIDES:
		block(Vector3(1.342*s,1.465,1.446),Vector3(.109,1.488,.16),CEDAR)
		block(Vector3(1.342*s,1.465,1.544),Vector3(.034,1.438,.05),"e09856")
	for j in 14:
		block(Vector3((j-6.5)*.198,.411,1.498),Vector3(.189,.769,.107),SAGE if j%3 else "3c7366",PAINT)
	for j in 16:
		block(Vector3((j-7.5)*.174,1.505,.711),Vector3(.169,1.562,.076),["82462d","643d29","764327"][j%3])
	block(Vector3(0.,.802,1.371),Vector3(3.069,.117,1.116),"bf7741",WOOD,.031)
	block(Vector3(.0,.718,1.929),Vector3(2.91,.047,.043),SHADE)
	block(Vector3(0.,1.4,.995),Vector3(2.644,.077,.512),"cf8952")
	block(Vector3(0.,1.348,1.249),Vector3(2.646,.041,.027),SHADE)
	for j in 3:
		var p:=Vector3((j-1)*.773,1.373,1.274)
		block(p,Vector3(.205,.123,.016),GOLD,BRASS)
		block(p+Z*.012,Vector3(.173,.082,.013),BUTTER,PAPER)
		_letters("%02d"%(j+1),p+Z*.021,.081,.05,SHADE)
	# Bronze bell, reception ledger and the orange portable field radio.
	turn(Vector3(.287,.859,1.59),[.0,.0,.121,.0,.13,.04,.113,.066,.105,.116,.07,.161,.02,.174,.0,.174],"e6a441",BRASS)
	wheel(Vector3(.287,1.058,1.59),.031,.056,DARK,STEEL,Y)
	for j in 4:
		block(Vector3(-.336+j*.01,.882+j*.024,1.514),Vector3(.462,.024,.311),["a33d22","f1cc86","e3d2ae","f6daa9"][j],PAPER,.007,Basis(Y,-.15+j*.052))
	rod(Vector3(-.47,.989,1.4),Vector3(-.145,.989,1.556),.013,CHILI,PAINT,8)
	var radio:=Vector3(-.929,1.054,1.541)
	block(radio,Vector3(.586,.391,.254),"e86426",ENAMEL,.04)
	block(radio+Z*.127,Vector3(.506,.307,.026),DARK,STEEL)
	for j in 8:block(radio+Vector3(-.096,j*.03-.105,.152),Vector3(.241,.012,.013),"b59d73",BRASS)
	for j in 2:wheel(radio+Vector3(.152,.061-j*.139,.176),.054,.07,BUTTER,ENAMEL)
	rod(radio+Vector3(-.225,.164,.0),radio+Vector3(-.318,.645,.0),.012,DARK,STEEL)
	block(radio+X*.031+Y*.22,Vector3(.23,.054,.112),DARK,STEEL)
	var lamp_spot:=Vector3(.917,.905,1.517)
	_lantern(lamp_spot,Basis.IDENTITY,false)
	block(Vector3(.0,.423,1.584),Vector3(1.763,.379,.072),SHADE)
	_letters("RETURNS",Vector3(.0,.414,1.627),1.26,.195,BUTTER)
	for s:float in SIDES:
		_stud(Vector3(.764*s,.418,1.629),Basis.IDENTITY,.041)
		# Riveted tack boards, pinned notes and tiny maps.
		var q:=Vector3(1.745*s,1.46,1.544)
		block(q,Vector3(.544,.809,.08),SHADE)
		block(q+Z*.049,Vector3(.472,.73,.032),"c3864b",BLOCK)
		for j in 3:
			var b:=Basis(Z,(j-1.3)*.1*s)
			var point:=q+Vector3((.063 if j%2 else -.053)*s,.219-.204*j,.076+.015*j)
			block(point,Vector3(.269,.229,.014),[BUTTER,"f2bf76","ebe6c2"][j],PAPER,.004,b)
			for row in 3:block(point+Y*(.034-.042*row)+Z*.01,Vector3(.159-.024*row,.011,.007),[TEAL,NUT,DARK][j],PAPER,.002,b)
			wheel(point+Y*.087+Z*.018,.019,.026,CHILI,ENAMEL)
		# Window under the side overhang, inset trim and divided panes.
		var side:=Basis(Y,PI*.5*s)
		var glass:=Vector3(2.158*s,1.359,.699)
		block(glass,Vector3(1.294,1.359,.086),"59341e",WOOD,.021,side)
		block(glass+side.z*.049,Vector3(1.162,1.223,.045),"396172",GLASS,.017,side)
		for k in [-1,0,1]:
			block(glass+side.z*.087+side.x*k*.409,Vector3(.047,1.276,.041),CEDAR,WOOD,.012,side)
		block(glass+side.z*.088+Y*.178,Vector3(1.21,.059,.046),CEDAR,WOOD,.012,side)
		block(glass+side.z*.069-Y*.693,Vector3(1.441,.078,.248),"b9733d",WOOD,.017,side)
	for j in 2:
		var q:=Vector3((j-.5)*1.29,1.28,-1.571)
		block(q,Vector3(.976,.978,.061),SHADE)
		block(q-Z*.04,Vector3(.866,.878,.03),"547785",GLASS)
		for k in [-1,0,1]:
			block(q+X*k*.266-Z*.065,Vector3(.036,.89,.038),CEDAR)
	# Broad eave lamp, recessed service light and a steel rain cap.
	wheel(Vector3(.0,2.089,1.228),.14,.061,"ffc15b",AMBER,Y)
	wheel(Vector3(.0,2.15,1.228),.184,.068,DARK,STEEL,Y)

func _signal()->void:
	# Same swallowtail over every window. A small, flexible silhouette
	# helps visitors recognise the desk from the side and rear as well.
	var post:=Vector3(-1.882,2.02,1.218)
	rod(post,post+Y*2.29,.033,"67462c",WOOD,10)
	wheel(post+Y*2.287,.061,.077,GOLD,BRASS,Y)
	var origin:=post+Y*2.168
	# Keep the flag in a separate draw so it can move on the pole.
	var solid:=_panel_mesh()
	var structure:=MeshInstance3D.new()
	structure.name="Ranger station"
	structure.mesh=solid
	structure.material_override=surface
	add_child(structure)
	for k in 13:
		var t:=k/12.
		var pos:=Vector3(-.96*t,-.097*sin(t*2.14),.151*sin(6.41*t))
		for j in 3:
			var c:=Color("ef5720" if k>1 else "f5bd57")
			c.a=HEMP
			var pt:=pos-Vector3(0.,j*.251,.0)
			if j==1:pt.x+=.233*pow(t,3.)
			_vertex(pt,Z,c,Vector2(t,j*.5))
			var i:=_p.size()-1
			if k and j:_pair(i-4,i-1,i-3,i)
	cloth=MeshInstance3D.new()
	cloth.mesh=_panel_mesh()
	cloth.material_override=surface
	cloth.position=origin
	add_child(cloth)

func _cottonwood()->void:
	# Cottonwood's Mission 66 silhouette is a paper-thin floating canopy
	# and two steel portals, offset above a square stack-bond block core.
	var clay:=["d7a769","e4bb82","ce965a","eabe82","deac6c"]
	for row in 11:
		var h:=.123+row*.215
		for side:float in SIDES:
			for i in 7:
				block(Vector3(2.066*side,h,(i-3)*.43),Vector3(.148,.207,.421),clay[_rng.randi()%5],BLOCK,.009)
			for i in 2:
				block(Vector3((1.614+.347*i)*side,h,1.433),Vector3(.343,.206,.149),clay[_rng.randi()%5],BLOCK,.009)
		for i in 10:
			block(Vector3((i-4.5)*.413,h,-1.456),Vector3(.406,.205,.159),clay[_rng.randi()%5],BLOCK,.009)
	block(Vector3(.0,2.464,.124),Vector3(4.387,.223,3.292),"a2693f")
	for i in 18:
		block(Vector3(-2.55+i*.31,2.601,.33),Vector3(.304,.078,4.637),"f1d49f",WOOD)
	block(Vector3(.092,2.699,.33),Vector3(5.727,.139,4.762),"c66436",PAINT,.024)
	block(Vector3(.092,2.791,.33),Vector3(5.761,.061,4.806),"fbda99",ENAMEL)
	for s:float in SIDES:
		var post:=1.966*s
		block(Vector3(post,1.097,2.32),Vector3(.125,2.933,.153),TEAL,STEEL,.008)
		block(Vector3(post,2.483,.297),Vector3(.127,.206,4.455),TEAL,STEEL,.009)
		block(Vector3(post,2.424,2.434),Vector3(.151,.157,.028),COPPER,PAINT,.013)
		_stud(Vector3(post,2.424,2.458),Basis.IDENTITY,.039)
		block(Vector3(post,.007,2.32),Vector3(.31,.512,.339),"b2825a",BLOCK)
		for j in 2:
			block(Vector3(post,.39+j*.139,2.32),Vector3(.133,.066,.164),GOLD,INK)
		# Paired spun shades under the projecting roof.
		var q:=Vector3(s*1.775,2.26,1.817)
		turn(q,[.0,.116,.174,.116,.141,.178,.062,.231,.051,.335],SAGE,STEEL)
		wheel(q+Y*.092,.106,.068,"ffcf73",AMBER,Y)
	for i in 10:
		block(Vector3((i-4.5)*.278,2.296,1.519),Vector3(.248,.144,.055),"395e67",GLASS)
	# Vintage vertical ventilation slots low on the narrow service doors.
	for s:float in SIDES:
		block(Vector3(s*1.724,.556,1.527),Vector3(.543,.763,.066),"a1552e",PAINT)
		for i in 7:
			block(Vector3(s*1.724,.312+i*.047,1.572),Vector3(.39,.023,.049),"693921",WOOD)

func _stone(p:Vector3,size:Vector3)->void:
	var colors:=["947f71","b7a393","8d837d","c7b396","a99b8c","877c75","c5b19d"]
	var b:=Basis(Y,_rng.randf_range(-.074,.074))*Basis(Z,_rng.randf_range(-.057,.057))
	block(p,size,colors[_rng.randi()%colors.size()],BLOCK,.054,b)

func _shakes(run:float,rise:float,base:float,front:float,back:float,tile:float)->void:
	var pitch:=atan2(rise,run)
	var length:=sqrt(run*run+rise*rise)
	var rows:=ceili(length/.399)
	var cols:=ceili((front-back)/tile)
	var width:=(front-back)/cols
	var colors:=["764431","6e3a2c","8d5133","794932","814927"]
	if _park=="OLYM":colors=["354d40","445845","495644","526747","44584a","615d3d"]
	for s:float in SIDES:
		var b:=Basis(Z,-pitch*s)
		var axis:=b.x*s
		var peak:=Y*(base+rise)
		block(peak+axis*length*.5+Z*(front+back)*.5,Vector3(length,.137,front-back),SHADE,WOOD,.021,b)
		for j in rows:
			for k in cols:
				var u:=(j+.49)*length/rows
				var c:=peak+axis*(u+_rng.randf_range(-.017,.017))+Z*(back+width*(k+.5))+b.y*.111
				block(c,Vector3(length/rows+.046,.081,width-.004),colors[_rng.randi()%colors.size()],WOOD,.014,Basis(Z,-.083*s)*b)
		for z:float in [front,back]:
			block(peak+axis*length*.5+Z*z,Vector3(length+.051,.26,.115),"a06743",WOOD,.026,b)
			block(peak+axis*length*.5+Z*z+b.y*.125,Vector3(length+.05,.061,.14),SHADE,WOOD,.012,b)
		for j in 11:
			var at:=peak+axis*(length-.349)+Z*lerpf(back+.218,front-.209,j*.1)-b.y*.118
			block(at,Vector3(.771,.14,.107),CEDAR,WOOD,.023,b)
		# Narrow vertical boards fill the gable. No flat painted triangle.
		for j in 12:
			var x:=(j+.5)*run/12.
			var h:=rise*(1.-x/run)
			block(Vector3(x*s,base+h*.5-.038,front-.109),Vector3(run/12.-.007,h+.024,.086),"774631")
			block(Vector3(x*s,base+h*.5-.038,back+.109),Vector3(run/12.-.007,h+.024,.086),"6e432c")
	rod(Vector3(0.,base+rise+.12,back-.071),Vector3(0.,base+rise+.12,front+.084),.111,"835434",WOOD)

func _hoh()->void:
	# Vertical peeled logs, deep porch, high cedar shake gable. Historic
	# Hoh Ranger Station in the early 1920s, Olympic Historic Resource Study.
	var logs:=["784831","946449","8e5b40","7f5337"]
	for s:float in SIDES:
		for j in 16:
			var p:=Vector3(2.032*s,.0,(j-7.5)*.189)
			rod(p-Y*.099,p+Y*2.59,.116,logs[_rng.randi()%4],WOOD,10,.098)
		for j in 4:
			var p:=Vector3((1.461+.183*j)*s,.0,1.411)
			rod(p,p+Y*2.584,.111,logs[_rng.randi()%4],WOOD,10,.095)
		var a:=Vector3(1.966*s,0.,2.32)
		rod(a-Y*.222,a+Y*2.671,.167,"a4663a",WOOD,14,.134)
		rod(a+Y*1.758,a+Y*2.439-X*.637*s,.081,CEDAR)
		rod(a-Y*.177,a+Y*.273,.211,SHADE)
		rod(a+Y*.271,a+Y*.374,.171,"795b2c",HEMP)
		_lantern(a+Vector3(.0,1.418,.219),Basis.IDENTITY,false)
		block(a+Vector3(.0,1.944,.104),Vector3(.084,.068,.389),DARK,STEEL)
	for j in 21:
		var a:=Vector3((j-10)*.192,.0,-1.401)
		rod(a,a+Y*2.53,.111,logs[j%4],WOOD,10)
	block(Vector3(.0,2.444,.392),Vector3(4.408,.227,4.102),"633621")
	_shakes(2.462,1.976,2.519,2.545,-1.847,.266)
	for s:float in SIDES:
		rod(Vector3(.0,2.674,2.547),Vector3(s*1.1,3.496,2.544),.084,CEDAR)
		# Pale, uneven strands of hanging moss at the outer eaves.
		for j in 12:
			var a:=Vector3(s*2.41,2.539,_rng.randf_range(-1.55,2.38))
			rod(a,a+Vector3(-.046,-_rng.randf_range(.1,.59),.04),.036,"727c38",HEMP,7,.004)
	for j in 3:
		block(Vector3(.0,3.59+j*.132,2.493),Vector3(.531-.082*j,.072,.11),"352923")

func _village()->void:
	# Low cross gable and two tapered granite piers under a deep log lintel.
	# Yosemite Village Administration Building and Post Office details.
	for s:float in SIDES:
		for j in 7:
			for k in 12:
				block(Vector3(s*2.081,j*.34+.188,(k-5.5)*.25),Vector3(.109,.342,.243),"805239" if (j+k)%3 else "724530",WOOD,.013,Basis(Z,s*.064))
		for j in 3:
			for k in 6:
				_stone(Vector3(2.12*s,.111+j*.238,(k-2.5)*.495),Vector3(.167,.258,.502))
		for j in 4:
			block(Vector3(s*(1.469+j*.173),1.417,1.471),Vector3(.165,2.22,.097),CEDAR)
		var pier:=Vector3(s*1.966,.0,2.32)
		block(pier+Y*.982,Vector3(.394,2.65,.408),"685849",BLOCK)
		for j in range(-1,10):
			var radius:=.614-.022*j
			var center:=pier+Y*(j*.228+.104)
			if j%2:
				for k:float in SIDES:_stone(center+Z*k*radius*.24,Vector3(radius,.241,radius*.525))
			else:
				for k:float in SIDES:_stone(center+X*k*radius*.24,Vector3(radius*.514,.24,radius))
		rod(pier+Y*2.291,pier+Y*2.6,.294,SHADE,WOOD)
	for j in 17:
		block(Vector3((j-8)*.244,1.348,-1.426),Vector3(.237,2.449,.145),"704432")
	for row in 3:
		for j in 9:_stone(Vector3((j-4)*.47,.12+row*.23,-1.469),Vector3(.475,.252,.18))
	block(Vector3(.0,2.482,.334),Vector3(4.441,.266,4.18),SHADE)
	rod(Vector3(-2.412,2.413,2.252),Vector3(2.412,2.413,2.252),.158,"6c3b27")
	_shakes(2.622,1.012,2.548,2.585,-1.868,.293)
	for s:float in SIDES:
		_lantern(Vector3(s*1.493,1.635,1.831),Basis.IDENTITY,false)
		rod(Vector3(s*1.493,2.107,1.831),Vector3(s*1.493,2.4,1.831),.016,DARK,STEEL)
