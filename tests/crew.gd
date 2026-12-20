extends SceneTree
## Verify modeled eyelids, mirrored hardware, gaze and moving poses on both detail tiers.
const Car=preload("res://maple.gd")
class Preview extends Node3D:
	var field:Array=[]
func _init():
	call_deferred("run")
func run():
	var parent=Preview.new()
	root.add_child(parent)
	var world=Node3D.new()
	parent.add_child(world)
	var count:=0
	var worst_y:=0.
	var worst_z:=0.
	for hero in [true,false]:
		if not hero:parent.field.append(1)
		for i in 12:
			var car=Car.new()
			world.add_child(car)
			car.build(true,i)
			var face:RefCounted=car._artist
			assert(car._hero==hero)
			assert(car._eyes.size()==2)
			assert(car._wheels.size()==4 and car._arms.size()==2)
			assert(car._camp!=null and car._body.get_child_count()>2)
			var ntri:=0
			var eyelids:Array=face.eyelids
			assert(eyelids.size()==2)
			var eye=car._eyes[0]
			var y=Car.Cast.HEAD_Y[i]+eye.position.y*Car.Cast.HEAD_SCALE[i]
			var z=.005+(eye.position.z-.125*eye.basis.z.z)*Car.Cast.HEAD_SCALE[i]
			worst_y=maxf(worst_y,absf(y-Car.Cast.EYE_Y[i]))
			worst_z=maxf(worst_z,absf(z-Car.Cast.EYE_Z[i]))
			for mesh in car._head.find_children("*","MeshInstance3D",true,false):
				for sid in mesh.mesh.get_surface_count():
					var vertices=mesh.mesh.surface_get_arrays(sid)[Mesh.ARRAY_VERTEX]
					var normals=mesh.mesh.surface_get_arrays(sid)[Mesh.ARRAY_NORMAL]
					for p in vertices:assert(p.is_finite())
					for n in normals:assert(n.is_finite())
					ntri+=mesh.mesh.surface_get_array_index_len(sid)/3
			for lid in eyelids:assert(lid.get_blend_shape_count()==2)
			var highest:=0.
			var lowest:=1.
			for step in 340:
				var t:=step/60.
				var steer:=clampf(sin(t*2.5)*1.25,-1.,1.)
				var brake:=maxf(0.,sin(t*5.4))
				var hit:=smoothstep(2.12,2.24,t)*(1.-smoothstep(2.24,2.51,t))
				var air:=smoothstep(3.6,3.95,t)*(1.-smoothstep(4.,4.41,t))
				var load:=.083*sin(t*3.4)
				car.ride(t,t*28.,steer,load,steer*.054,-brake*.027,air,hit,brake,34.,.0,PackedFloat32Array(),PackedFloat32Array())
				for lid in eyelids:
					var thin=lid.get_blend_shape_value(0)
					var shut=lid.get_blend_shape_value(1)
					assert(thin>=0. and shut>=0. and thin+shut<=1.0001)
					highest=maxf(highest,shut)
					lowest=minf(lowest,thin+shut)
				for n in car._head.find_children("*","Node3D",true,false):
					assert(n.global_transform.is_finite())
					assert(n.global_basis.determinant()>0.)
				count+=1
			assert(highest>.91)
			assert(lowest<.3)
			print("OK ",Car.Cast.NAMES[i],"   hero ",hero,"   triangles ",ntri,"   blink ",highest)
			car.free()
	assert(worst_y<.00001 and worst_z<.00001,"Studio eye target drifted off the finished model")
	print("Maximum targeting offset Y ",worst_y," Z ",worst_z)
	print("Poses checked ",count)
	quit(0)
