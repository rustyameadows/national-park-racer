extends RefCounted
## A sparse sample of the underside of the hat, in the same space as
## the cloth targets. This stays available in the WebGPU game where the
## full mesh lives on the GPU and the CPU only has the articulated rig.
var under:=PackedVector3Array()
var bends:Array[PackedVector3Array]=[]
var low:=1.

func pin(part:RefCounted)->void:
	for p in under:low=minf(low,p.y)
	if part==null:return
	var dirs:=PackedVector3Array()
	dirs.resize(under.size())
	for i in 4:
		var bent:PackedVector3Array=part.bake(under,dirs,i,true)[Mesh.ARRAY_VERTEX]
		for j in bent.size():
			low=minf(low,bent[j].y)
			bent[j]-=under[j]
		bends.append(bent)

func clear_wrist(at:Vector3,r:float,cloth:MeshInstance3D)->Vector3:
	if at.y+r<low:return at
	var arc:=Vector4.ZERO
	if cloth:
		for k in 4:arc[k]=cloth.get_blend_shape_value(k)
	var ceiling:=at.y
	var rr:=r*r
	for j in under.size():
		var q:=under[j]
		if cloth:
			q+=arc.x*bends[0][j]+arc.y*bends[1][j]+arc.z*bends[2][j]+arc.w*bends[3][j]
		if q.y-r>ceiling:continue
		var dx:=at.x-q.x
		var dz:=at.z-q.z
		var d:=dx*dx+dz*dz
		# Continue the spherical contact along its tangent so the paw
		# slides around the edge without popping as the character turns.
		var drop:=sqrt(rr-d) if d<rr*.8 else 2.236068*r-2.*sqrt(d)
		ceiling=minf(ceiling,q.y-drop)
	at.y=ceiling
	return at
