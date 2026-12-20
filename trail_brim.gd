extends RefCounted
## Mica's linen hat holds its shape at the band. Roll the outside of each
## radius into an arc. All layers pick up the same motion including the
## binding, visible stitches and loose fibres along the cut edge.
const CENTER:=Vector3(0.,.217,.018)
const PIN:=.364
const REACH:=.372
var offset:=Vector2.ZERO
var speed:=Vector2.ZERO
var previous:=-1.

func _angle(direction:Vector3,k:int)->float:
	var front:float=maxf(.0,-direction.z)
	var side:=direction.x
	match k:
		0:return .571+.468*front-.933*maxf(.0,direction.z)
		1:return -.986+.763*front
		2:return .95*side+.182*sin(side*4.7+direction.z*2.)
		_:return -.882*side+.234*sin(-side*5.3+direction.z)

func bake(points:PackedVector3Array,normals:PackedVector3Array,k:int,probe:=false)->Array:
	var result:=[]
	result.resize(Mesh.ARRAY_MAX)
	var verts:=points.duplicate()
	var dirs:=normals.duplicate()
	if probe or not Engine.get_main_loop().get_meta("webgpu",false):
		for i in points.size():
			var p:=points[i]-CENTER
			var planar:=Vector3(p.x,.0,p.z)
			var radius:=planar.length()
			if radius<=PIN:continue
			var d:=planar/radius
			var arc:=_angle(d,k)
			if absf(arc)<.0001:continue
			var theta:=arc*(radius-PIN)/REACH
			var frame:=Basis(d.cross(Vector3.UP),theta)
			# The existing undulation stays in the cloth at rest. Bend
			# the radial line, carrying the offsets in the turned frame.
			var y:=p.y+.108*p.x
			var h:float=clampf(y,-.019,.019)
			verts[i]=points[i]+d*(PIN+REACH*sin(theta)/arc-radius)+Vector3.UP*(REACH*(1.-cos(theta))/arc-h)+frame.y*h
			dirs[i]=(frame*normals[i]).normalized()
	result[Mesh.ARRAY_VERTEX]=verts
	result[Mesh.ARRAY_NORMAL]=dirs
	return result

func update(t:float,pace:float,steer:float,brake:float,air:float,load:float,hit:float,nod:Vector3)->void:
	var wind:=pace*(.305+.121*sin(11.223*t)+.088*sin(6.81*t))
	var pitch:=wind+.091*nod.x-.395*brake-.76*load+.694*air+.061*sin(t*2.94)
	var roll:=.514*steer+.682*hit+.127*nod.z+.136*sin(t*8.1+.71)*pace
	var target:=Vector2(clampf(pitch,-.812,.867),clampf(roll,-.853,.853))
	var dt:=t-previous
	previous=t
	if dt<.0 or dt>.179 or t<.001:
		offset=target
		speed=Vector2.ZERO
	elif dt>.0:
		var steps:=ceili(dt*99.)
		var h:=dt/steps
		for j in steps:
			speed+=((target-offset)*Vector2(226.,163.)-speed*Vector2(10.3,8.8))*h
			offset+=speed*h

func pose(brim:MeshInstance3D,lift:float,lean:float)->void:
	var arc:=offset+Vector2(.434*lift,.218*lean)
	arc/=maxf(1.,absf(arc.x)+absf(arc.y))
	brim.set_blend_shape_value(0,maxf(.0,arc.x))
	brim.set_blend_shape_value(1,maxf(.0,-arc.x))
	brim.set_blend_shape_value(2,maxf(.0,arc.y))
	brim.set_blend_shape_value(3,maxf(.0,-arc.y))
