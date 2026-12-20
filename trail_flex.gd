extends RefCounted
## Constant-curvature bending along the free axis of a soft part.
## A root section remains rigid. Cross sections rotate with the tangent,
## so a folded tip keeps its thickness and its length along the spine.
var base:Vector3
var along:Vector3
var pivot:Vector3
var turn:Vector3
var span:float
var fold:float
var curl:float
var bank:float

func _init(p:Vector3,axis:Vector3,hinge:Vector3,length:float,up:float,down:float,twist:float)->void:
	base=p
	along=axis.normalized()
	pivot=hinge.slide(along).normalized()
	turn=pivot.cross(along)
	span=length
	fold=up
	curl=down
	bank=twist

func bake(points:PackedVector3Array,normals:PackedVector3Array,k:int)->Array:
	var change:=[]
	change.resize(Mesh.ARRAY_MAX)
	var verts:=points.duplicate()
	var dirs:=normals.duplicate()
	if not Engine.get_main_loop().get_meta("webgpu",false):
		var arc:=fold if k==0 else curl
		for i in points.size():
			var p:=points[i]-base
			var h:=p.dot(along)
			if h<.00001:continue
			var u:=h/span
			var offset:=p-along*h
			var rotation:Basis
			if k==2:
				rotation=Basis(along,bank*u*u)
				verts[i]=base+along*h+rotation*offset
			else:
				var angle:=arc*u
				rotation=Basis(pivot,angle)
				var spine:=(sin(angle)*along+(1.-cos(angle))*turn)*(span/arc)
				verts[i]=base+spine+rotation*offset
			dirs[i]=(rotation*normals[i]).normalized()
	change[Mesh.ARRAY_VERTEX]=verts
	change[Mesh.ARRAY_NORMAL]=dirs
	return change

static func drive(part:MeshInstance3D,fold_amount:float,twist:float)->void:
	var amount:=clampf(fold_amount,-1.,1.)
	part.set_blend_shape_value(0,maxf(.0,amount))
	part.set_blend_shape_value(1,maxf(.0,-amount))
	part.set_blend_shape_value(2,clampf(twist,.0,1.-absf(amount)))
