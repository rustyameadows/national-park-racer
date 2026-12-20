extends SceneTree
## In-memory route, discontinuities and viewport culling. Pixel coordinates
## are measured at the actual 148 square minimap scale.
const Route=preload("res://explore/journey.gd")
var errors:=0

func expect(value:bool,what:String)->void:
	if value:return
	errors+=1
	push_error(what)

func _init()->void:
	var line:=Route.new()
	var clip:=Rect2(0.,0.,148.,148.)
	var start:=Vector2(22032.,-18048.)
	var offset:=Vector2(74.,74.)-start
	for i in 80001:
		var p:=start+Vector2(2.*i,0.)
		expect(line.record(p),"lost sample")
		expect(not line.record(p+Vector2(.1,.2)),"parked jitter")
	expect(is_equal_approx(line.distance,160000.),"piece boundary distance")
	var ink:=line.visible(offset,1.,clip)
	expect(ink.size()==74,"first 74 metres are visible after 160 km")
	expect(ink[0].is_equal_approx(Vector2(74.,74.)),"lost first point")
	expect(ink[-1].is_equal_approx(Vector2(148.,74.)),"broken close edge")
	line.lift()
	line.record(start+Vector2(22.,10.))
	line.record(start+Vector2(22.,18.))
	line.lift()
	line.record(start+Vector2(24.,10.))
	line.record(start+Vector2(24.,18.))
	expect(line.serial==3 and line.distance==160016.,"jump counted as travel")
	expect(line.visible(offset,1.,clip).size()==78,"jump drew an imaginary segment")
	expect(line.visible(offset,8.,clip).is_empty(),"offscreen culling")
	line.record(Vector2.ZERO)
	expect(line.serial==4,"long jump safety")
	line=Route.new()
	line.record(Vector2(-14.,4.))
	line.record(Vector2(20.,4.))
	ink=line.visible(Vector2.ZERO,1.,Rect2(0,0,12,12))
	expect(ink.size()==2 and ink[0].is_equal_approx(Vector2(0.,4.)) and ink[1].is_equal_approx(Vector2(12.,4.)),"opposite edges")
	print("160 km, culling, jumps, edge clips, failures ",errors)
	quit(1 if errors else 0)
