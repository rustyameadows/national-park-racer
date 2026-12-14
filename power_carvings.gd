extends RefCounted
## Little solids used by the race effects. Baked once per shape. Colour is
## linear, alpha carries the amount of glow in each inlay or leaf vein.

var surface: SurfaceTool
var rng := RandomNumberGenerator.new()

func _start() -> void:
	surface = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	rng.seed = 81114

func _ink(hex: String, glow := 0.) -> Color:
	var c := Color(hex).srgb_to_linear()
	c.a = glow
	return c

func _face(a: Vector3, b: Vector3, c: Vector3, col: Color, outward: Vector3) -> void:
	var n := (b-a).cross(c-a).normalized()
	if n.dot(outward)<0.0:
		var tmp := c
		c = b
		b = tmp
		n = -n
	surface.set_normal(n)
	surface.set_color(col)
	# Godot front faces have clockwise winding.
	surface.add_vertex(a)
	surface.add_vertex(c)
	surface.add_vertex(b)

func _branch(a: Vector3, b: Vector3, r: float, tip: float, c: Color, sides := 5) -> void:
	var axis := (b-a).normalized()
	var x := axis.cross(Vector3.UP if absf(axis.y)<.91 else Vector3.BACK).normalized()
	var z := axis.cross(x)
	for i in sides:
		var t := TAU*i/sides
		var u := TAU*(i+1)/sides
		var v := x*cos(t)+z*sin(t)
		var w := x*cos(u)+z*sin(u)
		_face(a+v*r,a+w*r,b+v*tip,c,v+w)
		_face(b+v*tip,b+w*tip,a+w*r,c,v+w)

func _gem(center: Vector3, scale: Vector3, c: Color, sides := 6) -> void:
	for j in sides:
		var a := TAU*j/sides
		var b := TAU*(j+1)/sides
		var first := Vector3(cos(a),0.,sin(a))*scale
		var second := Vector3(cos(b),0.,sin(b))*scale
		for y: float in [-1.,1.]:
			_face(center+first,center+second,center+Vector3.UP*y*scale.y,c,first+second)

func _rock_point(p: Vector3) -> Vector3:
	var d := p.normalized()
	# Broad chips and inclined strata. Leave the painted central track round.
	var variation := .039*sin(d.dot(Vector3(-4.,1.,2.)))+.019*sin(d.dot(Vector3(6.,9.,-6.)))
	var r := 1.+variation*(.46+.54*absf(d.x))
	var v := d*r
	v.x = clampf(v.x,-.865,.88)
	return v

func _facet(a: Vector3, b: Vector3, c: Vector3, depth: int) -> void:
	if depth:
		var ab := (a+b).normalized()
		var bc := (b+c).normalized()
		var ac := (a+c).normalized()
		_facet(a,ab,ac,depth-1)
		_facet(b,bc,ab,depth-1)
		_facet(c,ac,bc,depth-1)
		_facet(ab,bc,ac,depth-1)
		return
	var center := (a+b+c)/3.
	var stratum := .55+.24*sin(center.dot(Vector3(-3.,7.,6.)))+rng.randf_range(-.15,.13)
	var col := _ink("332839").lerp(_ink("8f99b1"),stratum)
	_face(_rock_point(a),_rock_point(b),_rock_point(c),col,center)

func skipper() -> ArrayMesh:
	_start()
	for side: float in [-1.,1.]:
		for j in 4:
			var a := TAU*j/4.
			var b := TAU*(j+1)/4.
			_facet(Vector3.RIGHT*side,Vector3(0.,sin(a),cos(a)),Vector3(0.,sin(b),cos(b)),3)
		# A copper pin through each flat, with an enamel centre.
		var s := Vector3.RIGHT*side
		_branch(s*.834,s*.929,.37,.29,_ink("bc652c",.05),12)
		for i in 12:
			var a := TAU*i/12.
			var b := TAU*(i+1)/12.
			var u := s*.929+Vector3(0.,sin(a),cos(a))*.29
			var v := s*.929+Vector3(0.,sin(b),cos(b))*.29
			_face(u,v,s*.95,_ink("ff572a",.67),s)
		_gem(s*.957,Vector3(.057,.155,.155),_ink("ffe8a0",.88),8)
	return surface.commit()

func tumbleweed() -> ArrayMesh:
	_start()
	# Bowed branches curl up from one root. Smaller shoots bifurcate,
	# leaving holes between the stems and breaking up the silhouette.
	var honey := _ink("ffc16a",.16)
	var bark := _ink("873917",.12)
	var husk := _ink("ffe194",.22)
	var heart := Vector3(0.,-.53,0.)
	_branch(heart-Vector3.UP*.21,heart+Vector3.UP*.38,.103,.081,bark,8)
	for k in 30:
		var phase := k*2.39996
		var radius := rng.randf_range(.42,.97)
		var curl := rng.randf_range(-2.6,2.6)
		var limb := heart
		var skin := bark.lerp(honey,rng.randf_range(.12,.8))
		for j in range(1,10):
			var f := j/9.
			var theta := phase+curl*f+.13*sin(k+j*2.43)
			var radial := Vector3(cos(theta),0.,sin(theta))
			var roll := .41+2.39*f
			var spread := radius*sin(roll)*(1.+.095*sin(3.1*j+k*1.6))
			var point := radial*spread
			point.y = -cos(roll)*(.62+.28*radius)
			point = point.limit_length(.96)
			var wood := skin.lerp(honey,f*.46)
			var w := .042*(1.-f*.55)
			_branch(limb,point,w*1.15,w,wood)
			if j>1 and (k+j)%2==0:
				var bend := radial.cross(Vector3.UP)*(1. if j%3 else -1.)
				var twig := (point+bend*.25+radial*.11+Vector3.UP*.13).limit_length(.998)
				_branch(point,twig,w*.84,.012,wood.lerp(husk,.36),4)
				var tip := (twig+radial*.085+bend*.05-Vector3.UP*.147).limit_length(1.037)
				_branch(twig,tip,.016,.004,husk,4)
				if (k+2*j)%5==0:
					_gem(twig,Vector3(.081,.093,.077),_ink("f3471d",.43))
					_gem(twig+Vector3.UP*.07,Vector3.ONE*.049,husk)
			limb = point
	# A few springier, long straw runners wind through the crown.
	for k in 6:
		var frame := Basis.from_euler(Vector3(.61*k,.92*k,1.88*k))
		var prev := Vector3.ZERO
		for j in 17:
			var a := TAU*j/16.
			var p := frame*Vector3(cos(a),.17*sin(a*3.+k),sin(a))*(.89+.075*sin(5.*a+k))
			if j: _branch(prev,p,.022,.026,husk if k%2 else bark,4)
			prev = p
	return surface.commit()

func leaf() -> ArrayMesh:
	_start()
	# Folded leaves catch different amounts of light either side of the rib.
	for s: float in [-1.,1.]:
		var edge := Vector3.ZERO
		var rib := Vector3.ZERO
		for j in 7:
			var t := j/6.
			var width := pow(maxf(0.,sin(PI*t)),.77)
			var next := Vector3(s*.47*width,2.*t-1.,-.19*t*t)
			var spine := Vector3(0.,next.y,next.z+.17*width)
			var green := _ink("2baf70",.39).lerp(_ink("caf246",.57),t)
			if j:
				_face(edge,next,spine,green,Vector3.BACK)
				_face(edge,spine,rib,green,Vector3.BACK)
				if s>0.: _branch(rib,spine,.033,.025,_ink("ffe49b",.6),4)
			edge = next
			rib = spine
	return surface.commit()

func firefly() -> ArrayMesh:
	_start()
	_gem(Vector3(0.,.06,-.38),Vector3(.34,.37,.41),_ink("85411c",.28))
	_gem(Vector3(0.,0.,.32),Vector3(.53,.51,.79),_ink("ffe535",1.),8)
	for s: float in [-1.,1.]:
		# Wing vertices carry a unique alpha value for the hinge animation.
		var c := _ink("fff9c5",.82)
		var root := Vector3(.18*s,.28,-.1)
		var tip := Vector3(1.58*s,.28,-.23)
		var ridge := Vector3(.95*s,.42,-.18)
		for z: float in [-1.,1.]:
			var edge := Vector3(1.1*s,.28,-.2+z*.38)
			_face(root,ridge,edge,c,Vector3.UP)
			_face(edge,ridge,tip,c,Vector3.UP)
	return surface.commit()
