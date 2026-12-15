extends Node3D
## Hall of Mosses. See geography/explore/olym.md for the mapped fork, spur and limits of
## the reconstruction. Station d is the game's line, never a hiking distance.
const UP := Vector3.UP
const Wood := preload("res://atlas/woodland.gd")
const Carver := preload("res://atlas/grove_tree.gd")
const Herbs := preload("res://atlas/meadow_herbs.gd")
const SOURCE := "NPS · Hoh Rain Forest"
const GROVE := Vector3(-124.038, -.65, -77.537)

var stops:Array = []
var _ground:RefCounted

func build(host:Node3D)->void:
	_ground=host.trail.ground if "trail" in host and host.trail else null
	var route:RefCounted = host.route
	var wood:Wood = host.canyon.special
	var leaf:ShaderMaterial = host.canyon.meadow.mat
	_understory(leaf)
	var center := _place(host,177.)
	# Bilinear 3DEP heights at the specimen and the fern bed behind it.
	var fern := Vector3(-206.27,-2.17,187.62)
	var fern_mesh := SwordFern.new().create("OLYM",Herbs.Species.FERN,34)
	_plants(fern_mesh,leaf,[fern],[1.07])
	_plants(Herbs.new().create("OLYM",Herbs.Species.SORREL,7),leaf,[
		Vector3(-206.5,-2.12,186.),Vector3(-206.7,-2.19,189.),
		Vector3(-207.9,-2.17,187.),Vector3(-207.7,-2.15,188.8)],[.87,.77,.91,.83])
	_plants(fern_mesh,leaf,[Vector3(-208.,-2.09,185.),Vector3(-208.,-2.12,190.)],[.87,.76])
	_view(177.,"Sword fern","Follow a frond from its stem to its tip. What looks like a row of tiny leaves is actually part of one long leaf.",
		center+UP*1.63,fern+UP*.95,37.,SOURCE)

	# The framed view and its free-roam location are at the end of
	# the separate Maple Grove spur, behind the viewing fence.
	_grove(wood,host.canyon.grove.material,leaf)
	_view(413.,"Maple Grove","A 200-foot side path leads to this view. Look up at the bigleaf maples. Moss and ferns use their branches for support.",
		GROVE+UP*2.56,GROVE+Vector3(-3.,4.3,-13.),53.,"NPS · Maple Grove")

	# Scale the race arch back to trail width and put it in the reach
	# between the spur and the climb. The trunks are illustrative.
	var arch:MeshInstance3D = wood.get_node("Rain arch")
	var mid := _place(host,530.)
	var across:Vector3 = route.frame(530.).x
	var orient := Basis(UP,Vector3(21.29,0.,-16.03).signed_angle_to(across,UP))
	var shape := orient.scaled_local(Vector3(.40,.79,.40))
	arch.transform=Transform3D(shape,mid-shape*Vector3(-78.625,9.72,-228.305))
	_view(518.,"Mossy arch","See the moss hanging in long strands? The real arch crosses the trail past Maple Grove. Its location here is approximate.",
		_place(host,518.)+UP*2.4,mid+UP*5.23,51.,"NPS · Hall of Mosses")

	# Finish the model's upper canopy around the two existing trunk anchors.
	for i in 2:
		var foot := Vector3(-89.27,9.56,-220.29) if i==0 else Vector3(-67.98,9.88,-236.32)
		_maple(host.canyon.grove.material,arch.transform*foot,Vector3(.70,1.95,.70),i+6)

	var high := _place(host,872.)
	var ray:Vector3 = -route.frame(872.).z
	_view(872.,"Rain forest canopy","Look for gaps between the crowns. In the Hoh, towering trees shade the ground and shelter it from sudden changes in temperature.",
		high+UP*2.3,high+UP*15.+ray*18.+route.frame(872.).x*15.,67.,SOURCE)

	# Track the existing fallen timber along the easier eastern return.
	var nurse := wood._bank(1170.,1.,9.56)+UP*1.95
	var end := wood._bank(1187.,1.,14.16)+UP*1.52
	_plants(Herbs.new().create("OLYM",Herbs.Species.SEEDLING,17),leaf,
		[nurse.lerp(end,.19),nurse.lerp(end,.47),nurse.lerp(end,.57)],[.85,1.22,.67])
	_view(1160.,"Nurse logs","A fallen trunk gives seedlings a place to grow above the crowded forest floor. When the log rots away, roots can stand like stilts.",
		_place(host,1160.)+UP*2.54,nurse.lerp(end,.25)+UP*.14,28.,"NPS · Hall of Mosses")

func _place(host:Node3D,d:float)->Vector3:
	if "trail" in host and host.trail:
		return host.trail.at(host.trail.meters(d))
	return host.route.point(d)

func _view(d:float,title:String,note:String,eye:Vector3,target:Vector3,fov:float,source:String)->void:
	stops.append({"d":d,"title":title,"note":note,"eye":eye,"target":target,"fov":fov,"source":source})

func _grove(wood:Wood,paint:ShaderMaterial,leaf:ShaderMaterial)->void:
	# Split rail backed by fern beds and multiple shaggy maple stems.
	# Arrangement derived from the NPS photograph by E. Goode.
	var right := Vector3(13.,0.,-3.).normalized()
	var forward := UP.cross(right)
	var fence := GROVE+forward*5.3
	if _ground:_ground.beam(fence-right*8.+UP*1.2,fence+right*8.4+UP*1.2,.16)
	for i in range(-2,3):
		var foot := fence+right*(i*4.1+.2)
		wood._tube([foot-UP*.77,foot+UP*1.6],[.15,.137],Color("876240"),5)
		if i<2:
			var a := foot+UP*1.24
			wood._tube([a,a+right*2.-UP*.04,a+right*4.1],[.108,.122,.095],Color("a17147"),5)
	wood._end("Maple Grove viewing rail")
	var bed := []
	var sizes := []
	for i in 71:
		var spot := fence+right*wood._rngf(-14.,14.)+forward*wood._rngf(.42,12.)
		bed.append(spot+UP*wood._rngf(-.05,.18))
		sizes.append(wood._rngf(1.08,1.48))
	_plants(Herbs.new().create("OLYM",Herbs.Species.FERN,11),leaf,bed,sizes)
	var stems := [Vector3(-7.,.45,14.),Vector3(-4.,.32,13.4),Vector3(.5,.48,15.6),Vector3(4.7,.20,12.1),Vector3(8.2,.3,15.)]
	for i in stems.size():
		var p:Vector3 = stems[i]
		var girth:Vector3 = Vector3(.66,1.,.66)*[1.32,1.20,1.47,1.18,1.25][i]
		var foot := GROVE+right*p.x+forward*p.z+UP*p.y
		_maple(paint,foot,girth,i)
		# Soft shag and fern rosettes on the lower maple limbs.
		var branch := foot+UP*wood._rngf(4.43,6.43)
		var arm := right*(-1. if i%2==0 else 1.)-forward*.44
		var elbow := branch+arm*1.35+UP*.36
		var tip := elbow+arm*1.43+UP*.24-forward*.56
		wood._tube([branch,elbow,tip],[.31,.22,.085],Color("5b4424"),8)
		for j in 10:
			var base := branch.lerp(elbow,j*.2) if j<5 else elbow.lerp(tip,(j-5)*.19)
			var spread := wood._rngf(.26,.42)
			wood._mound(base+UP*.18,right*.42,UP*spread,forward*spread,Color("728732"))
			if j>1:wood._curtain(base,wood._rngf(.78,2.27),.18)
			if j==4:wood._fronds(base+UP*.39,.69)
	wood._end("Moss and fern on maple limbs")

func _maple(paint:ShaderMaterial,foot:Vector3,girth:Vector3,variant:int)->void:
	var tree := MeshInstance3D.new()
	tree.position=foot
	if _ground:_ground.trunk(foot,girth.x*1.02,17.)
	tree.rotation.y=variant*2.15
	tree.scale=girth
	tree.mesh=Carver.new().carve("OLYM",Carver.Species.MOSS,0,variant)
	tree.material_override=paint
	tree.visibility_range_end=185.
	add_child(tree)

# Group by terrain cell so that only the understory near the camera is drawn.
# Cover is a relative canopy signal from NAIP, not a species classification.
func _understory(leaf:ShaderMaterial)->void:
	var anchors := FileAccess.get_file_as_bytes("res://explore/olym.dat").to_float32_array()
	var species := [Herbs.Species.FERN,Herbs.Species.SORREL,Herbs.Species.SALAL]
	var models := []
	for id:int in species:models.append(Herbs.new().create("OLYM",id,21))
	var cells := {}
	for i in range(0,anchors.size(),7):
		var p := Vector3(anchors[i],anchors[i+1],anchors[i+2])
		var cover := anchors[i+4]
		var bright := anchors[i+5]
		var choice := anchors[i+6]
		var kind := 0 if choice<.22+.37*cover else 1 if choice<.82-.18*bright else 2
		var key := Vector3i(floori(p.x/51.),floori(p.z/51.),kind)
		if not cells.has(key):cells[key]=[[],[]]
		cells[key][0].append(p)
		cells[key][1].append(anchors[i+3])
	for key:Vector3i in cells:
		_plants(models[key.z],leaf,cells[key][0],cells[key][1])

func _plants(shape:ArrayMesh,paint:ShaderMaterial,roots:Array,sizes:Array)->void:
	var batch := MultiMesh.new()
	batch.transform_format=MultiMesh.TRANSFORM_3D
	batch.use_custom_data=true
	batch.mesh=shape
	batch.instance_count=roots.size()
	for i in roots.size():
		var tint := Color(.82,1.,.94,.9).lerp(Color(1.,1.,.78,.48),.5+.5*sin(i*1.43))
		batch.set_instance_custom_data(i,tint)
		var pose := Basis(UP,i*2.39996).scaled(Vector3.ONE*sizes[i])
		batch.set_instance_transform(i,Transform3D(pose,roots[i]))
	var group := MultiMeshInstance3D.new()
	group.multimesh=batch
	group.material_override=paint
	group.visibility_range_end=95.
	add_child(group)

# Western sword fern, Polystichum munitum. Evergreen crown with arching
# blades, alternating pinnae, a pointed tip and a forward lobe at the base.
class SwordFern extends Herbs:
	func fern()->void:
		for j in 19:
			var age := float(j)/19.
			var reach := r(1.31,1.57)-age*.91
			var rise := r(.99,1.17)+age*.73
			var side := ray(j*SPIRAL+r(-.15,.15))
			var cross := side.cross(UP)
			var color := Color("26703b").lerp(Color("91bb32"),age*.61+r(.04,.22))
			var p := side*.061-UP*.09
			for k in 38:
				var t := (k+1.)/38.
				var q := side*(.061+reach*pow(t,1.48))+UP*(rise*(1.-pow(1.-t,1.78))-.09-.51*reach*t*t*t)
				var tip := (q-p).normalized()
				var tint := color.lerp(Color("c6cb6d"),.07+.17*t)
				stalk(p,q,cross*(.018-.012*t),cross*(.017-.012*t),tint,t-.03,t)
				if k>=5 and k<37:
					var span := (.186+.059*sin(PI*t))*(1.-smoothstep(.39,1.02,t))
					for sign_side:float in [-1.,1.]:
						var root := p.lerp(q,.2 if sign_side<0. else .69)
						var direction := cross*sign_side+tip*(.45+.41*t)+UP*(.085+.09*cos(k*1.4+j))
						var widen := p.distance_to(q)*.52
						var petiole := direction*span
						leaf(root,petiole,tip*widen,tint)
						needle(root+petiole*.19,tip*widen*1.65,petiole*.076,tint)
				p=q
