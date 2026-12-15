extends RefCounted
## Road and footpath crossings above the bare-earth channels.
## Sources and approximations are in geography/explore/{olym,yose}.md.
## This shared profile supplies physics, placement, map travel and render.
class Span:
	var title:String
	var a:Vector2
	var b:Vector2
	var axis:Vector2
	var side:Vector2
	var length:float
	var y0:float
	var y1:float
	var crown:float
	var half:float
	var road:float
	var extent:Rect2
	var parapet:bool
	var timber:=false
	var east_extra:=.0

	func _init(name_:String,start:Vector3,end:Vector3,rise:float,width:float,street:float,stone:bool,planks:=false):
		title=name_
		a=Vector2(start.x,start.z)
		b=Vector2(end.x,end.z)
		axis=(b-a).normalized()
		side=Vector2(axis.y,-axis.x)
		y0=start.y
		y1=end.y
		length=a.distance_to(b)
		crown=rise
		half=width*.5
		road=street*.5
		if title=="Sentinel Bridge":east_extra=3.34
		timber=planks
		extent=Rect2(a,b-a).abs().grow(half+east_extra+.5)
		parapet=stone

	func at(d:float)->float:
		var t:=clampf(d/length,0.,1.)
		return lerpf(y0,y1,t)+crown*4.*t*(1.-t)

	func contains(p:Vector2)->bool:
		var v:=p-a
		var d:=axis.dot(v)
		return d>=0. and d<=length and side.dot(v)>-half and side.dot(v)<half+east_extra

	func floor_at(p:Vector2)->float:
		var v:=p-a
		var d:=axis.dot(v)
		return at(d)+(.08 if absf(side.dot(v))>road else .0)

	func xyz(x:float,y:float,d:float)->Vector3:
		var p:=a+axis*d+side*x
		return Vector3(p.x,at(d)+y,p.y)

var spans:Array[Span]=[]

func _init(code:String):
	if code=="OLYM":
		# About 30 ft where the archived approach crosses the low bed.
		spans.append(Span.new("Taft Creek",Vector3(-131.57,-12.671,163.42),Vector3(-127.28,-12.126,155.33),.253,2.32,2.32,false,true))
	if code!="YOSE":return
	spans.append(Span.new("Sentinel Bridge",Vector3(147.60,1.018,182.),Vector3(139.81,1.68,245.),.47,11.90,7.24,false))
	spans.append(Span.new("Yosemite Creek Bridge",Vector3(-357.32,1.54,-17.31),Vector3(-328.49,1.286,-2.21),.21,8.22,7.32,true))

	# NPS traces 20694, 15346, 22143 and 16526. The apron at each
	# end extends to firm DEM support rather than terminating in water.
	spans.append(Span.new("Yosemite Creek bike path",Vector3(-349.54,.548,-30.68),Vector3(-322.50,.49,-14.52),.16,3.81,3.81,false,true))
	spans.append(Span.new("Merced footbridge",Vector3(-173.56,-.91,217.60),Vector3(-123.80,-1.06,263.95),.52,3.26,3.26,false,true))
	spans.append(Span.new("Valley footbridge",Vector3(-238.74,.653,-98.17),Vector3(-275.73,.44,-106.9),.24,3.12,3.12,false,true))
	spans.append(Span.new("Valley footbridge",Vector3(-331.14,.98,-115.91),Vector3(-351.85,.88,-100.59),.14,3.12,3.12,false,true))

func over(p:Vector2)->Span:
	for span in spans:
		if span.extent.has_point(p) and span.contains(p):return span
	return null

# Each component has a measured pavement cross section. Build small
# batches of solid geometry so the entire bridge uses only two draws.
class Builder:
	var pose:Array[Transform3D]=[]
	var tones:Array[Color]=[]
	var span:Span
	var units:float
	var rng:=RandomNumberGenerator.new()
	var surface:=ShaderMaterial.new()

	func _init(s:Span,scale_m:float)->void:
		span=s
		units=scale_m
		rng.seed=895830
		surface.shader=preload("crossings.gdshader")
		surface.set_shader_parameter("grain",preload("res://cork.png"))

	func piece(x:float,y:float,d:float,width:float,rise:float,length:float,color:Color,level:=false)->void:
		var slope:=.0 if level else (span.at(d+.5*length)-span.at(d-.5*length))/length
		var side:=Vector3(span.side.x,0.,span.side.y)
		var along:=Vector3(span.axis.x,slope,span.axis.y)
		var basis:=Basis(side*width,Vector3.UP*rise,along*length)
		pose.append(Transform3D(basis.scaled(Vector3.ONE*units),span.xyz(x,y,d)*units))
		tones.append(color.srgb_to_linear())

	func granite()->Color:
		return Color("9d8976").lerp(Color("bfbbaf"),rng.randf()).darkened(rng.randf_range(.0,.19))

	func road_bed()->void:
		var asphalt:=Color("535454")
		var count:=ceili(span.length/1.8)
		var step:=span.length/count
		for j in count:
			var d:=(j+.5)*step
			piece(span.east_extra*.5,-.286,d,span.half*2.+span.east_extra,.47,step+.004,Color("797267"))
			piece(.0,-.044,d,span.road*2.,.088,step+.002,asphalt)
			for sign_:float in [-1.,1.]:
				var w:=span.half-span.road+(span.east_extra if sign_>0. else .0)
				piece(sign_*(span.road+w*.5),.01,d,w,.14,step-.009,Color("b5ada1"))
				piece(sign_*(span.road-.25),.005,d,.099,.009,step,Color("dedacf"))
				if not span.parapet:
					piece(sign_*.121,.005,d,.10,.009,step,Color("d7a236"))
		# Broad abutments and a curved underside at the shorter creek
		# crossing. The banks conceal the lower footings at either end.
		for edge in [0,1]:
			var reach:float=4.95 if span.parapet else 7.18
			var d:float=reach*.5 if edge==0 else span.length-reach*.5
			piece(span.east_extra*.5,-2.83,d,span.half*2.+span.east_extra-.05,5.04,reach,Color("8e8070"),true)
		if span.parapet:
			for j in 66:
				var x:=(j+.5)/66.*2.-1.
				var high:=.23+3.95*(1.-sqrt(maxf(.0,1.-x*x)))
				piece(.0,-.415-high*.5,span.length*.5+x*9.51,span.half*2.-.06,high,.291,granite())

	func sides(g:RefCounted,sign_:float)->void:
		var iron:=Color("33312e")
		var margin:=span.half+(span.east_extra if sign_>0. else .0)
		var offset:=sign_*(margin-.168)
		# Transverse paths 21598 and 20024 join both Sentinel sidewalks
		# at the north bank. They have to enter before the railing starts.
		var begin:=1.8 if span.parapet else 12.58
		var end:=span.length-(1.8 if span.parapet else 4.82)
		var n:=ceili((end-begin)/.66)
		var size:=(end-begin)/n
		# A stone fascia under the edge and squared granite guard blocks.
		for j in n:
			var d:=begin+(j+.5)*size
			piece(sign_*(margin-.04),-.257,d,.28,.59+rng.randf_range(-.04,.02),size-.009,granite())
			if span.parapet or j<4 or j>=n-4:
				piece(offset,.368,d,.45,.62,size-.009,granite())
				piece(offset,.738,d,.498,.134,size-.006,Color("a89e91"))
		if not span.parapet:
			var length:=end-begin-8.*size
			var posts:=ceili(length/1.962)
			var step:=length/posts
			for j in posts+1:
				var d:=begin+4.*size+j*step
				piece(offset,.604,d,.088,1.05,.088,iron,true)
				piece(offset,.125,d,.157,.083,.157,Color("4e473d"))
				if j==posts:continue
				for y:float in [.35,.674,1.115]:
					piece(offset,y,d+step*.5,.081,.09 if y>1. else .049,step+.009,iron)
		# A continuous side stop keeps both the low chase camera and
		# the kart on the playable side of each guard.
		var stops:=ceili((end-begin)/.25)
		for i in stops+1:
			var d:=lerpf(begin,end,float(i)/stops)
			var p:=span.xyz(offset,0.,d)
			g.block(Vector2(p.x,p.z),.219,p.y+(.807 if span.parapet else 1.16))

	func footbridge(g:RefCounted)->void:
		# Short cross planks over two runners. Each side has a short
		# landing for the turn in the recorded footpath at the bank.
		var steps:=ceili(span.length/.18)
		var step:=span.length/steps
		for i in steps:
			var d:=(i+.5)*step
			var paint:=Color("886246").lerp(Color("b59169"),rng.randf())
			piece(0.,-.063,d,span.half*2.,.126,step-.005,paint)
		for sign_:float in [-1.,1.]:
			var x:=sign_*(span.half-.101)
			var sections:=ceili(span.length/1.89)
			var landing:=.79 if span.length<15. else 2.35
			var length:=(span.length-2.*landing)/sections
			for i in sections:
				var d:=landing+(i+.5)*length
				piece(x*.77,-.21,d,.205,.23,length+.01,Color("604336"))
				piece(x,.11,d,.135,.22,length,Color("79614a"))
				piece(x,.95,d,.168,.126,length,Color("a88a61"))
				piece(x,.525,d,.074,.112,length,Color("7a5a42"))
				for a in 8:
					var station:=d+(a/8.-.5)*length
					var p:=span.xyz(x,.0,station)
					g.block(Vector2(p.x,p.z),.165,p.y+1.02)
			for i in sections+1:
				var d:=landing+i*length
				piece(x,.358,d,.151,1.104,.151,Color("6d533f"),true)
				piece(x-sign_*.08,.82,d,.024,.042,.042,Color("34312d"),true)

	func finish(root:Node3D)->void:
		var box:=BoxMesh.new()
		box.material=surface
		var m:=MultiMesh.new()
		m.transform_format=MultiMesh.TRANSFORM_3D
		m.mesh=box
		m.use_colors=true
		m.instance_count=pose.size()
		for i in pose.size():
			m.set_instance_transform(i,pose[i])
			m.set_instance_color(i,tones[i])
		var display:=MultiMeshInstance3D.new()
		display.name=span.title
		display.multimesh=m
		root.add_child(display)

func build(root:Node3D,ground:RefCounted)->void:
	for span in spans:
		var builder:=Builder.new(span,ground.scale_m)
		if span.timber:builder.footbridge(ground)
		else:
			builder.road_bed()
			builder.sides(ground,-1.)
			builder.sides(ground,1.)
		builder.finish(root)
