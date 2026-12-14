extends SceneTree
## Run with godot --headless --script res://tests/lighting.gd.
## Check binary bake boundaries, including both invented Hidden Valley lines.
const Basin=preload("res://lighting/basin.gd")
const Trip=preload("res://trip.gd")
const Mojave=preload("res://route.gd")
var errors:=0

func check(ok:bool,label:String)->void:
	if not ok:
		push_error(label)
		errors+=1

func contains(rect:Vector4,p:Vector2)->bool:
	var u:=(p.x-rect.x)*rect.z
	var v:=(p.y-rect.y)*rect.w
	return minf(minf(u,v),minf(1.-u,1.-v))>.07

func _init()->void:
	for stop in Trip.STOPS:
		var code:String=stop.code
		var basin:=Basin.new(code)
		check(basin.probes!=null,code+" lighting field")
		if not basin.probes:continue
		var wooded:=code not in ["JOTR","BRCA","WHSA"]
		check((basin.trees!=null)==wooded,code+" tree layer")
		if basin.trees:
			check(basin.trees.get_size()==basin.probes.get_size(),code+" canopy scale")
		for p in Trip.line(code):
			if not contains(basin.mapping,p):
				check(false,code+" missing track coverage")
				break
		if code=="JOTR":
			var course:=Mojave.new()
			for lane in [1,2]:
				var data:=course.paths[lane]
				for i in range(0,data.size(),8):
					if not contains(basin.mapping,Vector2(data[i+1],data[i+3])):
						check(false,"Missing light at fork "+str(lane))
						break
		var mat:=ShaderMaterial.new()
		mat.shader=preload("res://road.gdshader")
		basin.track(mat)
		basin.relight(false,0.,0.)
		var day:Vector4=mat.get_shader_parameter("basin_color")
		basin.relight(false,1.,0.)
		var rain:Vector4=mat.get_shader_parameter("basin_color")
		basin.relight(true,0.,0.)
		var night:Vector4=mat.get_shader_parameter("basin_color")
		check(day.w>rain.w and rain.w>night.w and night.z>night.x,code+" weather or night tint")
		basin.relight(false,0.,0.)
		check(mat.get_shader_parameter("basin_color")==day,code+" restore daylight")
	print("Lighting fields • ",Trip.STOPS.size()," courses • failures ",errors)
	quit(int(errors>0))
