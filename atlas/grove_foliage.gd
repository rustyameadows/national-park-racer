extends RefCounted
## Four relief masks for the outermost foliage. Mounted on the branches,
## oriented with the branch growth rather than with the camera.
var random := RandomNumberGenerator.new()
var ink := PackedStringArray()
static var mask: ImageTexture

func _r(a: float, b: float) -> float:
	return random.randf_range(a,b)

func _line(a: Vector2, b: Vector2, w: float, value: float) -> void:
	var c := clampi(roundi(value*255.),25,255)
	ink.append('<path d="M%.1f %.1fL%.1f %.1f" stroke="#%02x%02x%02x" stroke-width="%.1f"/>' % [a.x,a.y,b.x,b.y,c,c,c,w])

func _leaf(start: Vector2, to: Vector2, width: float, light: float) -> void:
	var vec := to-start
	var across := vec.orthogonal().normalized()*width
	var shape := ''
	for q in [start, start+vec*.28+across*.86,start+vec*.63+across,
			start+vec*.61+across*.65,start+vec*.82+across*.68,
			to,start+vec*.69-across*.51,start+vec*.7-across*.85,start+vec*.37-across]:
		shape += '%.1f,%.1f ' % [q.x,q.y]
	var c := clampi(roundi(light*255.),38,255)
	ink.append('<polygon points="%s" fill="#%02x%02x%02x"/>' % [shape,c,c,c])
	if width>6.:
		# A darker bevel on one side reads through the clustered leaves.
		var shade:=clampi(roundi(light*194.),35,255)
		var edge:=start+vec*.63+across
		var lip:=start+vec*.28+across*.86
		ink.append('<polygon points="%.1f,%.1f %.1f,%.1f %.1f,%.1f %.1f,%.1f" fill="#%02x%02x%02x"/>' % [
			start.x,start.y,lip.x,lip.y,edge.x,edge.y,to.x,to.y,shade,shade,shade])
		_line(start,to.lerp(start,.16),1.63,light+.18)
		if width>10.:
			for k in 3:
				var base:=start+vec*(.17+.19*k)
				_line(base,base+vec*.164+across*.67,1.31,light+.044)
				_line(base,base+vec*.169-across*.63,1.26,light+.121)

func _broadleaf() -> void:
	var root := Vector2(128,244)
	for j in 9:
		var f := float(j)/8.
		var side := 1. if j%2 else -1.
		var base := root.lerp(Vector2(130,64),f*.83)
		var end := base+Vector2(side*_r(74.,102.)*(1.-f*.44),-_r(32.,62.))
		if j==8: end=Vector2(123,39)
		_line(root,base,6.,.29)
		_line(base,end,3.8,.47)
		for k in 10:
			var unit := float(k+3)/12.
			var start := base.lerp(end,unit)
			var angle := _r(-1.1,1.1)
			var to := start+(end-base).normalized().rotated(angle)*_r(23.,49.)
			if k==9: to=end+(end-base).normalized()*27.
			to=to.clamp(Vector2.ONE*11.,Vector2.ONE*245.)
			_leaf(start,to,_r(8.,17.),_r(.43,.84)+.16*f)
	# Loose leaflets break the spaces between stems.
	for j in 26:
		var a:=Vector2(_r(58.,198.),_r(78.,200.))
		_leaf(a,a+Vector2(_r(-28.,28.),-_r(12.,31.)),_r(8.,15.),_r(.5,1.))

func _needle_branch(spruce: bool) -> void:
	var root := Vector2(128.,244.)
	var tip := Vector2(126.,43.)
	_line(root,tip,5.5,.28)
	for k in (20 if spruce else 11):
		var f := float(k)/(19. if spruce else 10.)
		var base:=root.lerp(tip,f*.82)
		var side:=1. if k%2 else -1.
		var end:=base+Vector2(side*_r(67.,100.)*(1.-.67*f),-_r(29.,59.))
		if not spruce: end=base+Vector2(side*_r(44.,82.)*(1.-.68*f),-_r(38.,59.))
		if f>=.99:end=tip
		_line(base,end,3.4,.36)
		var stem:=(end-base).normalized()
		var count:=21 if spruce else 32
		for j in count:
			var u:=(j+1.)/count
			var p:=base.lerp(end,u if spruce else .53+u*.47)
			var direction:=stem.rotated(_r(-1.13,1.13))
			var dart:=p+direction*(_r(18.,32.) if spruce else _r(23.,48.))
			dart=dart.clamp(Vector2.ONE*6.,Vector2.ONE*250.)
			var c:=_r(.38,.85)+.18*u
			_line(p,dart,3.15 if spruce else 3.0,c*.73)
			_line(p.lerp(dart,.38),dart,1.94,c)

func _moss() -> void:
	for j in 21:
		var p:=Vector2(_r(18.,236.),239.)
		var l:=_r(44.,172.)+47.*sin(PI*p.x/256.)
		if j%6==0:l=229.
		var t:=_r(.4,.91)
		var bend:=_r(1.,5.)
		for k in 13:
			var a:=p+Vector2(sin(j*.48+k*.77)*bend,-l/13.)
			_line(p,a,_r(6.,17.)*(1.-k*.069),t-.018*k)
			_line(p,a+Vector2(_r(-8.,8.),-4.),_r(2.1,3.7),t+.08)
			p=a

func texture() -> ImageTexture:
	if mask: return mask
	random.seed=560921
	ink.append('<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512" stroke-linecap="round">')
	for id in 4:
		ink.append('<g transform="translate(%d %d)">'%[256*(id%2),256*(id>>1)])
		match id:
			0:_broadleaf()
			1:_needle_branch(false)
			2:_moss()
			3:_needle_branch(true)
		ink.append('</g>')
	ink.append('</svg>')
	var pic:=Image.new()
	var result:=pic.load_svg_from_string("".join(ink),2.)
	if result!=OK:push_error("Unable to bake the grove foliage masks")
	pic.fix_alpha_edges()
	pic.generate_mipmaps()
	mask=ImageTexture.create_from_image(pic)
	return mask
