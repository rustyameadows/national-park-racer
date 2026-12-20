extends SceneTree
## Run in build/native.py's extracted native project. The dummy backend
## drops the shape buffers, so the extractor retains them on each mesh.
## Probe the rendered vertices of the hands against the moving hat.
const Kart=preload("res://maple.gd")

class Race:
	extends Node3D
	var field:=[0,1]

var errors:=0
var probes:=0
var close_poses:=0
var worst:=-10.
var samples:=0

func _initialize()->void:
	call_deferred("run")

func surfaces(part:MeshInstance3D,pick:Material=null)->Array:
	var mesh:=part.mesh
	var arrays:=[]
	for i in mesh.get_surface_count():
		if pick and mesh.surface_get_material(i)!=pick:continue
		var base:=mesh.surface_get_arrays(i)
		var targets:=[base[Mesh.ARRAY_VERTEX]]
		var shapes:Array=mesh.get_meta("morph_%d"%i,[])
		assert(shapes.size()==part.get_blend_shape_count())
		for shape in shapes:targets.append(shape[Mesh.ARRAY_VERTEX])
		arrays.append([targets,base[Mesh.ARRAY_INDEX]])
	assert(arrays.size())
	return arrays

func pose_vertex(rest:Array,node:MeshInstance3D,j:int)->Vector3:
	var p:Vector3=rest[0][j]
	var v:=p
	for i in node.get_blend_shape_count():
		v+=(rest[i+1][j]-p)*node.get_blend_shape_value(i)
	return v

func clearance(paw:MeshInstance3D,hand:Array,hat:MeshInstance3D,cloth:Array)->float:
	var frame:=hat.global_transform.affine_inverse()*paw.global_transform
	if frame.origin.y<-.51:return -10.
	var radius:=.24
	var vertices:=PackedVector3Array()
	var cells:={}
	for src:Array in hand:
		var rest:Array=src[0]
		for j in rest[0].size():
			var p:=frame*pose_vertex(rest,paw,j)
			var square:=Vector2i(floori(32.*p.x),floori(32.*p.z))
			if not cells.has(square):cells[square]=PackedInt32Array()
			cells[square].append(vertices.size())
			vertices.append(p)
			assert(p.distance_to(frame.origin)<radius)
	var result:=-10.
	for src:Array in cloth:
		var rest:Array=src[0]
		var indexes:PackedInt32Array=src[1]
		var pts:=PackedVector3Array()
		var near:=PackedByteArray()
		for j in rest[0].size():
			var p:=pose_vertex(rest,hat,j)
			pts.append(p)
			near.append(1 if p.y<=frame.origin.y+radius+.10 and absf(p.x-frame.origin.x)<radius+.08 and absf(p.z-frame.origin.z)<radius+.08 else 0)
		if not near.has(1):continue
		for i in range(0,indexes.size(),3):
			var ia:=indexes[i]
			var ib:=indexes[i+1]
			var ic:=indexes[i+2]
			if near[ia]==0 and near[ib]==0 and near[ic]==0:continue
			var a:=pts[ia]
			var b:=pts[ib]
			var c:=pts[ic]
			var lo:=a.min(b).min(c)
			var hi:=a.max(b).max(c)
			for x in range(floori(32.*lo.x),floori(32.*hi.x)+1):
				for z in range(floori(32.*lo.z),floori(32.*hi.z)+1):
					var cell:=Vector2i(x,z)
					if not cells.has(cell):continue
					for j in cells[cell]:
						var p:=vertices[j]
						if p.y<lo.y-.056:continue
						var cut=Geometry3D.segment_intersects_triangle(p+Vector3.UP*.064,p+Vector3.DOWN*.75,a,b,c)
						if cut!=null:
							probes+=1
							result=maxf(result,p.y-cut.y)
	return result

# Support vertices of both the fist and the spread fingers. Check their
# position against the sculpted skull, independent of the collision hulls.
func supports(part:MeshInstance3D)->Array:
	var a:=PackedVector3Array()
	var b:=PackedVector3Array()
	for i in part.mesh.get_surface_count():
		a.append_array(part.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX])
		b.append_array(part.mesh.get_meta("morph_%d"%i)[0][Mesh.ARRAY_VERTEX])
	var selected:={}
	var directions:=47
	for j in directions:
		var h:=PI*(.5-j/float(directions))
		var d:=Vector3(cos(j*2.399)*cos(h),sin(h),sin(j*2.399)*cos(h))
		var x:=0
		var y:=0
		var f:=-100.
		var g:=-100.
		for i in a.size():
			var u:=a[i].dot(d)
			var v:=b[i].dot(d)
			if u>f:
				x=i
				f=u
			if v>g:
				y=i
				g=v
		selected[x]=true
		selected[y]=true
	var ca:=PackedVector3Array()
	var cb:=PackedVector3Array()
	for i in selected:
		ca.append(a[i])
		cb.append(b[i])
	return [ca,cb]

func cheek(car:Kart,paw:MeshInstance3D,tips:Array)->float:
	var frame:=car._head.global_transform.affine_inverse()*paw.global_transform
	var a:=car._artist
	var size:=a.head_size
	if frame.origin.y<-size.y-.239:return -1.
	var amount:=paw.get_blend_shape_value(0)
	var worst:=-1.
	for i in tips[0].size():
		var pt:Vector3=frame*tips[0][i].lerp(tips[1][i],amount)
		var t:=pt.y/size.y
		if absf(t)>=1.:continue
		var w:=a._width(t)
		if absf(pt.x)>w:continue
		var z:=a._depth(pt.x,pt.y) if pt.z<.0 else size.z*sqrt(maxf(.0,1.-t*t))*sqrt(maxf(.0,1.-pow(pt.x/w,2.)))
		var dy:=size.y-absf(pt.y)
		worst=maxf(worst,minf(dy,minf(w-absf(pt.x),absf(z)-absf(pt.z))))
	return worst

func run()->void:
	var track:=Race.new()
	root.add_child(track)
	var group:=Node3D.new()
	track.add_child(group)
	for detail in [true,false]:
		for who in Kart.NAMES.size():
			var car:=Kart.new()
			group.add_child(car)
			car.build(true,who,detail)
			var hat:MeshInstance3D=car._artist.brim.get_child(0) if car._artist.brim else null
			var cloth:=surfaces(hat,car._mats[Kart.Cast.CLOTH]) if hat else []
			var hands:=[]
			var tips:=[]
			var touches:={}
			for paw in car._travel._knuckles:
				hands.append(surfaces(paw))
				tips.append(supports(paw))
			var t:=4.
			var bad:={}
			for d:float in [-1.,1.]:
				for event in Kart.Acting.TITLES.size():
					car.acting.cue(event,t,d,true)
					for step in 27:
						var clock:=t+car.acting.length*step/26.
						car.pose(clock,clock*12.,sin(clock*2.7))
						samples+=1
						for k in 2:
							var hit:=cheek(car,car._travel._knuckles[k],tips[k])
							if hit>.003:
								touches[event]=maxf(hit,touches.get(event,.0))
								errors+=1
							if not hat or car.acting.weight[k]<.00001:continue
							var y:=clearance(car._travel._knuckles[k],hands[k],hat,cloth)
							if y>-.056:close_poses+=1
							worst=maxf(worst,y)
							if y>-.004:
								bad[event]=maxf(y,bad.get(event,-1.))
								errors+=1
					t+=car.acting.length+.49
			print(Kart.NAMES[who]," detailed=",detail," hat=",bad," face=",touches)
			car.free()
	track.free()
	print("Wardrobe ",samples," poses, near=",close_poses," probes=",probes," max penetration=",worst," errors=",errors)
	quit(1 if errors>0 or samples!=31104 or probes==0 else 0)
