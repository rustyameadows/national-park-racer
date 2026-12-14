extends Node3D
## Navajo Loop. Locations are NAD83 / UTM zone 12N, elevations NAVD88.
## Profiles and undercuts are hand modeled from the photographs linked in
## references.md. A bare-earth height field cannot retain an overhanging cap.

const UP := Vector3.UP
const ROCK := preload("spire.gdshader")
const LETTERS := preload("res://Lato-Black.ttf")
var _route:RefCounted
var _stone:=ShaderMaterial.new()
var _rng:=RandomNumberGenerator.new()
var _m:float
var _pos:=PackedVector3Array()
var _norm:=PackedVector3Array()
var _ink:=PackedColorArray()
var _idx:=PackedInt32Array()


func build(route:RefCounted,grain:ImageTexture)->void:
	_route=route
	_m=route.scale_m
	_rng.seed=370621
	_stone.shader=ROCK
	_stone.set_shader_parameter("fibre",grain)
	_hammer()
	_bridges()
	_firs()
	_junction()


func _store(title:String,limit:=0.)->void:
	if _pos.is_empty():return
	var data:=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=_pos
	data[Mesh.ARRAY_NORMAL]=_norm
	data[Mesh.ARRAY_COLOR]=_ink
	data[Mesh.ARRAY_INDEX]=_idx
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	var item:=MeshInstance3D.new()
	item.name=title
	item.mesh=mesh
	item.material_override=_stone
	item.visibility_range_end=limit*_m
	add_child(item)
	_pos.clear()
	_norm.clear()
	_ink.clear()
	_idx.clear()


func _vert(p:Vector3,n:Vector3,col:Color,light:float,channel:=1.)->void:
	_pos.append(p)
	_norm.append(n)
	_ink.append(Color(col.r*light,col.g*light,col.b*light,channel))


# Sweep rings in a right-handed frame. Normals follow the contour through
# concave bands, including the underside of the cap and the two spans.
func _skin(first:int,count:int)->void:
	var stop:=_pos.size()-count
	for row in range(first,stop+1,count):
		for k in count:
			var i:=row+k
			var j:=row+(k+1)%count
			var along:=_pos[mini(row+count,stop)+k]-_pos[maxi(first,row-count)+k]
			var across:=_pos[j]-_pos[row+posmod(k-1,count)]
			_norm[i]=along.cross(across).normalized()
			if row==stop:continue
			_idx.append_array(PackedInt32Array([i,j,i+count, j,j+count,i+count]))


func _flat(side:Vector3)->Vector3:
	return Vector3(side.x,0,side.z).normalized()


func _r(a:float,b:float)->float:
	return _rng.randf_range(a,b)


func _signed(x:float,power:float)->float:
	return signf(x)*pow(absf(x),power)


func _hammer()->void:
	# Peak of the 1 m grid at column 1398, row 2401. The 2018 lidar
	# reconstruction places the cap at 2401 m, 28–42 m above the slope.
	var top:Vector3=_route.geo(397198.5,4164598.5,2401.)
	# Relative elevation, east and south radii, east and south drift,
	# superellipse exponent, bed tint. West-facing profile from the trail.
	_pillar(top,[
		[-45.,5.7,4.9,-.35,.7,.91,"a34c37"],
		[-39.,4.6,3.6,-.2,.58,.88,"b05a40"],
		[-35.,4.45,3.06,-.32,.54,.9,"bf6442"],
		[-33.8,4.22,2.94,-.47,.59,.88,"a84a2b"],
		[-33.4,4.96,3.46,-.52,.62,.81,"dc7b49"],
		[-29.,5.14,3.81,-.54,.71,.74,"cf6b3e"],
		[-25.,4.96,3.59,-.65,.68,.78,"c45a38"],
		[-23.5,4.33,3.28,-.58,.71,.8,"aa472a"],
		[-23.,4.3,3.22,-.55,.71,.8,"bf582e"],
		[-22.5,4.84,4.01,-.59,.51,.84,"df7e4b"],
		[-21.,4.96,4.12,-.45,.42,.87,"e38448"],
		[-18.3,4.74,3.89,-.38,.42,.8,"ce6033"],
		[-17.2,4.18,3.4,-.41,.31,.82,"bc562f"],
		[-16.6,4.01,3.04,-.52,.29,.82,"b04c2a"],
		[-16.3,4.65,3.63,-.55,.24,.76,"cc6230"],
		[-15.3,4.95,4.04,-.56,.18,.73,"ec8b55"],
		[-13.6,4.64,3.61,-.52,.07,.71,"df7646"],
		[-12.4,4.14,3.39,-.41,.02,.77,"e88648"],
		[-11.9,3.68,2.87,-.32,-.12,.88,"e48752"],
		[-10.,2.85,2.11,-.06,-.03,.9,"e17c43"],
		[-9.1,2.04,1.62,0.,-.04,.89,"c56537"],
		[-8.76,1.88,1.53,0.,-.05,.9,"aa4828"],
		[-8.62,2.28,2.05,0.,-.05,.92,"c5653a"],
		[-8.41,2.44,2.17,0.,-.08,.85,"de733b"],
		[-7.64,2.33,2.03,0.,-.07,.88,"ed9658"],
		[-7.31,2.01,1.86,0.,-.09,.92,"d87042"],
		[-6.99,2.11,1.9,0.,-.11,.9,"ec8c51"],
		[-6.44,1.83,1.59,0.,-.01,.94,"e78449"],
		[-5.54,1.21,1.14,.02,-.01,.92,"eb8748"],
		[-5.26,.87,.83,.04,.0,.91,"d56635"],
		[-5.03,.94,.94,.0,.01,.87,"e38351"],
		[-4.53,.9,.79,-.05,.02,.82,"c45b2d"],
		[-4.09,.84,.74,-.07,-.08,.74,"ad4826"],
		[-3.86,.93,.86,-.09,-.06,.74,"ae4c2d"],
		[-3.7,1.54,1.47,-.13,-.12,.53,"a34324"],
		[-3.53,1.7,1.61,-.1,-.11,.56,"db7141"],
		[-2.28,1.64,1.53,-.11,-.21,.52,"df7443"],
		[-1.65,1.68,1.55,-.14,-.21,.48,"d37445"],
		[-1.53,1.9,1.78,-.08,-.01,.58,"af502f"],
		[-1.24,1.95,1.87,-.08,.01,.55,"d5824b"],
		[-.52,1.89,1.76,-.12,-.02,.55,"f1b779"],
		[-.22,1.56,1.58,-.11,-.12,.55,"f7ca93"],
		[-.085,1.31,1.33,-.17,-.21,.68,"e8b376"],
		[.0,.012,.012,-.14,-.26,.73,"ebbb84"],
	],56,.19)
	# Lower adjacent rib, facing the overlook. Its shoulder hides the
	# junction between the high pedestal and the sloping ground to the west.
	_pillar(top+Vector3(-4.95,0,.82)*_m,[
		[-38.,2.6,2.84,-.43,.19,.92,"b05a36"],
		[-31.,1.45,1.83,-.36,.21,.86,"cb6637"],
		[-30.5,1.87,2.26,-.33,.16,.81,"b15129"],
		[-26.,2.02,2.54,-.42,.13,.79,"d57245"],
		[-24.1,1.87,2.38,-.44,.12,.78,"ba5632"],
		[-23.8,1.92,2.65,-.35,.12,.78,"e48551"],
		[-20.8,1.91,2.35,-.17,.13,.72,"d97846"],
		[-19.2,1.45,1.73,-.21,-.01,.8,"ea955e"],
		[-18.2,.9,.75,-.36,-.29,.87,"e99059"],
		[-17.72,.01,.01,-.39,-.41,.81,"edaa71"]
	],28,2.66)
	_store("Thors Hammer")


func _pillar(origin:Vector3,beds:Array,sides:int,phase:float)->void:
	var first:=_pos.size()
	for bed:Array in beds:
		var level:float=bed[0]
		var size:float=minf(bed[1],bed[2])
		var band:Color=Color.from_string(bed[6],Color.BROWN)
		for j in sides:
			var a:=TAU*j/sides
			var erode:=.047*sin(5.*a+phase+.29*level)+.035*sin(9.*a-phase+.06*level)+.03*cos(13.*a+phase+.04*level)
			var flute:=pow(maxf(0.,cos(7.*a+.13*level-1.41)),7.)
			var raised:=1.+erode-.095*flute+_r(-.021,.021)
			# The weathered shoulder has deeper scallops than the hard cap.
			if level < -9.:
				raised+=.042*sin(3.*a+phase+.17*level)-.055*flute
			var dx:float=bed[3]+bed[1]*raised*_signed(cos(a),bed[5])
			var dz:float=bed[4]+bed[2]*raised*_signed(sin(a),bed[5])
			var dy:=level+size*(.072*sin(a+phase)+.032*sin(3.*a+.07*level)+_r(-.019,.019))
			var point:=origin+_m*Vector3(dx,dy,dz)
			_vert(point,UP,band,_r(.956,1.047)-.133*flute+erode*.67)
	_skin(first,sides)


func _bridges()->void:
	# This side gully runs almost due north from the left turn-off.
	# The visible span, abutments and deadfall are estimated from photos.
	_span(397294.1,397306.7,4164389.2,2331.6,1.0)
	_span(397293.2,397307.4,4164398.4,2327.15,.72)
	var foot:Vector3=_route.geo(397297.3,4164396.,2326.74)
	var head:Vector3=_route.geo(397304.9,4164392.,2331.61)
	_stem(foot,head,.17,.095,Color("76513c"),9)
	_stem(foot.lerp(head,.54),head+Vector3(-2.,1.,-.43)*_m,.095,.018,Color("604731"),6)
	_store("Two Bridges")
	_board(677.6,["TWO BRIDGES"],-1)


func _span(w:float,e:float,n:float,elevation:float,size:float)->void:
	var first:=_pos.size()
	const SIDES:=22
	var bands:=[Color("ab5333"),Color("c36340"),Color("d27545"),Color("ba5732")]
	for j in 43:
		var f:=j/42.
		var reach:=pow(absf(2.*f-1.),2.65)
		var belly:=.86+reach*2.04+.097*sin(f*18.1)+.03*sin(f*27.)
		var center:Vector3=_route.geo(lerpf(w,e,f),n+.16*cos(f*7.),elevation-.67*reach+.23*cos(f*3.6))
		for k in SIDES:
			var a:=TAU*k/SIDES
			var rock:=belly*size*(1.+.052*sin(k*3.1+j*.3)+_r(-.081,.071))
			var y:=rock*_signed(cos(a),.55)
			var z:=-1.53*rock*_signed(sin(a),.67)
			var col:Color=bands[clampi(floori(1.88+y*1.3),0,3)]
			_vert(center+Vector3(0,y,z)*_m,UP,col,_r(.933,1.09))
	_skin(first,SIDES)


func _firs()->void:
	# The two crowns in the NAIP image are west of the narrows. Keep the
	# shafts to the uphill driver's left, clear of the widened track edge.
	for i in 2:
		var d:float=_route.chain([1645.,1658.][i])
		var root:Vector3=_route.point(d,-6.39)
		var h:=30.5 if i==0 else 36.
		var radius:=.42 if i==0 else .56
		var drift:=_flat(_route.frame(d).x)*_m*(.84 if i==0 else 1.24)
		var bark:=Color("814f37") if i==0 else Color("74422b")
		var trunk:=_pos.size()
		const CUTS:=32
		for f:float in [-.11,.0,.013,.038,.077,.16,.26,.34,.43,.51,.62,.75,.85,.93,.98,1.]:
			var center:=root+UP*_m*f*h+drift*f*f
			var w:=radius*_m*(1.-.92*maxf(f,0.)+.46*pow(maxf(1.-absf(f)*24.,0.),2.))
			for k in CUTS:
				var a:=k*TAU/CUTS
				var flake:=.082*sin(a*7.+1.8*f)+.055*sin(a*13.-f*2.)+_r(-.028,.031)
				var radial:=Vector3(cos(a),0,sin(a))
				_vert(center+radial*w*(1.+flake),radial,bark,_r(.84,1.03)+1.84*flake,.44)
		_skin(trunk,CUTS)
		# The tall, bare lower trunk and a handful of broken limbs are
		# visible from ground level. Most live needles are high in the light.
		for j in 18:
			var f:=_r(.19,.74)
			var base:=root+UP*_m*f*h+drift*f*f
			var ray:=Vector3(cos(j*2.4),_r(-.04,.51),sin(j*2.4))
			_stem(base,base+ray*_m*_r(.34,1.03),.072,.028,bark,6)
		for j in 87:
			var f:=j/86.
			var level:=lerpf(.615 if i==0 else .586,1.,f)
			var a:=j*2.4+_r(-.17,.17)
			var ray:=Vector3(cos(a),0,sin(a))
			var origin:=root+UP*_m*level*h+drift*level*level
			var span:float=(.31+2.86*pow(1.-f,.48))*_m*_r(.47,1.05)
			var end:=origin+(ray+UP*_r(-.18,.19))*span
			_stem(origin,end,.085*(1.-.72*f),.022,bark,5)
			var green:=Color("2c473f").lerp(Color("86a14f"),_r(.0,.57)+f*.4)
			_bough(origin.lerp(end,.18),end,green)
			for side:float in [-1.,1.]:
				var bud:=origin.lerp(end,_r(.33,.61))
				var tip:=end+(UP*.15+UP.cross(ray)*.56*side-ray*.29)*span
				_bough(bud,tip,green.lightened(.035))
		if i==1:
			var lean:Vector3=_route.point(d-4.7,-6.54,-.62)
			var tip:=root+UP*_m*h*.46+drift*.32
			_stem(lean,tip,.142,.062,Color("b99169"),11)
	_store("Wall Street Douglas firs",380.)


func _bough(a:Vector3,b:Vector3,green:Color)->void:
	var first:=_pos.size()
	var span:=a.distance_to(b)
	var crossway:=UP.cross(b-a).normalized()
	for j in 5:
		var f:float=[.0,.22,.58,.86,1.][j]
		var w:float=[.01,.32,.26,.17,.01][j]*span
		var middle:=a.lerp(b,f)+UP*span*(.35*f*f-.25*f)
		for k in 7:
			var angle:=TAU*k/7.
			var tufts:=crossway*sin(angle)+UP*cos(angle)*1.14
			var tone:=.79+.143*cos(angle)+f*.127+_r(-.07,.067)
			_vert(middle+tufts*w*_r(.72,1.38),tufts,green,tone,.44)
	_skin(first,7)


func _stem(a:Vector3,b:Vector3,r0:float,r1:float,wood:Color,count:int)->void:
	var first:=_pos.size()
	var axis:=(b-a).normalized()
	var x:=axis.cross(UP if absf(axis.y)<.95 else Vector3.FORWARD).normalized()
	var z:=x.cross(axis)
	for f:float in [.0,1.,1.001]:
		for k in count:
			var angle:=TAU*k/count
			var direction:=x*cos(angle)+z*sin(angle)
			var radius:=lerpf(r0,r1,f)*_m if f<=1. else .0001
			_vert(a.lerp(b,f)+direction*radius,direction,wood,_r(.87,1.052),.44)
	_skin(first,count)


func _junction()->void:
	# Visible portions of the two forks, traced in the NAIP photograph.
	# Keep easting/northing as 64-bit floats until they reach route.geo().
	_path(1005.,[
		[397453.5,4164106.3],[397457.5,4164114.3],[397462.5,4164119.9],
		[397472.3,4164126.5],[397483.9,4164126.5],[397497.9,4164124.9],
		[397512.3,4164116.7]
	])
	_path(1020.,[
		[397446.7,4164087.5],[397448.1,4164081.3],[397447.7,4164073.7],
		[397442.7,4164058.5],[397432.7,4164041.5]
	])
	_store("Queen's Garden and Peekaboo trails",175.)
	_board(1008.,["WALL STREET","QUEEN'S GARDEN","PEEKABOO"],1)


func _path(gps_m:float,waypoints:Array)->void:
	var d:float=_route.chain(gps_m)
	var edge:Vector3=_route.point(d,-6.34,-.081)
	var anchor:Vector3=_route.geo(397450.,4164100.,2280.)
	var centers:=PackedVector3Array([edge])
	var stride:=.76*_m
	for i in waypoints.size():
		var e:float=waypoints[i][0]
		var n:float=waypoints[i][1]
		var h:float=_route.height(e,n)
		var p:Vector3=_route.geo(e,n,h)
		if i==0 and _flat(p-edge).dot(_flat(_route.frame(d).x))>-.07:continue
		var last:=centers[-1]
		var steps:=maxi(1,ceili(last.distance_to(p)/stride))
		for j in range(1,steps+1):
			centers.append(last.lerp(p,float(j)/steps))
	for i in centers.size():
		var forward:=centers[mini(centers.size()-1,i+1)]-centers[maxi(0,i-1)]
		var right:=_flat(forward.cross(UP))
		var w:=_m*_r(.92,1.025)*lerpf(1.02,.81,smoothstep(0.,7.,i))
		var first:=_pos.size()
		for f:float in [-1.,-.64,.0,.64,1.]:
			var pt:=centers[i]+right*f*w
			var ep:=397450.+(pt.x-anchor.x)/_m
			var np:=4164100.-(pt.z-anchor.z)/_m
			var ground:Vector3=_route.geo(ep,np,_route.height(ep,np))
			var above:float=(.14-.31*pow(absf(f),3.))*_m
			if i==centers.size()-1:above-=_m*.2
			pt.y=lerpf(pt.y,ground.y+above,smoothstep(.0,3.,i))
			var tone:=Color("e5b282").lerp(Color("b67655"),absf(f)*.83)
			_vert(pt,UP,tone,_r(.966,1.038),.24)
		if i==0:continue
		for k in 4:
			var q:=first+k
			_idx.append_array(PackedInt32Array([q-5,q,q-4,q-4,q,q+1]))


func _board(gps_m:float,lines:Array,turn:int)->void:
	var d:float=_route.chain(gps_m)
	var base:Vector3=_route.point(d,-6.47)
	var toward:Vector3=_route.point(d-17.)-base
	var tr:=Basis.looking_at(-_flat(toward),UP)
	var brown:=Color("64371f")
	var w:=1.99 if lines.size()==1 else 2.51
	var rise:=1.18+lines.size()*.254
	_stem(base-UP*1.7,base+UP*rise*_m,.108,.105,brown,8)
	for i in lines.size():
		var center:=base+UP*(rise-.182-i*.258)*_m
		var end:=tr.x*(.5*w-.18)*_m
		var origin:=center+tr.z*.108*_m
		var half:=tr.y*.124*_m
		var first:=_pos.size()
		for z:float in [-.059,.052,.067,.068]:
			var radius:=1. if z<.06 else (.919 if z<.0679 else .0001)
			for j in 18:
				var angle:float=TAU*j/18.
				var dx:float=cos(angle)*.18+signf(cos(angle))*(.5*w-.18)
				var p:Vector3=origin+tr.z*z*_m+radius*(tr.x*dx*_m-half*sin(angle))
				_vert(p,tr.z,brown,1.32 if z==.067 else 1.,.44)
		_skin(first,18)
		var text:=Label3D.new()
		text.font=LETTERS
		text.font_size=64
		text.outline_size=0
		text.text=lines[i]
		text.pixel_size=minf(.00271,(w-.51)/LETTERS.get_string_size(text.text,HORIZONTAL_ALIGNMENT_LEFT,-1,64).x)*_m
		text.transform=Transform3D(tr,origin+tr.z*.078*_m)
		text.modulate=Color("ffefbe")
		text.visibility_range_end=120.*_m
		text.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(text)
		var sign_x:=turn if i==0 else -1
		var arrow:=origin+tr.z*.091*_m+end*sign_x
		var stem:=tr.x*sign_x*.085*_m
		for s:float in [-1.,1.]:
			_stem(arrow+stem,arrow+half*s*.55,.017,.018,Color("ffebbd"),6)
		_stem(arrow-stem,arrow+stem,.017,.017,Color("ffebbd"),6)
	_store("Trail sign "+lines[0],120.)

func set_night(active:bool)->void:
	_stone.set_shader_parameter("bounce_strength",.12 if active else 1.)
