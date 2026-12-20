extends SceneTree
## Run in the native project with --headless --script web/gpu/tests/acting.gd.
## Exercise both LODs and all the live animations with the production rig.
const Kart=preload("res://maple.gd")

class Race:
	extends Node3D
	var field:=[0,1]

var samples:=0
var failures:=0
var hands:=0
var furthest:=.0
func require(good:bool,message:String)->void:
	if not good:
		if failures<5:push_error(message)
		failures+=1

func _initialize()->void:
	call_deferred("run")

func run()->void:
	var track:=Race.new()
	root.add_child(track)
	var group:=Node3D.new()
	track.add_child(group)
	for detailed in [false,true]:
		for who in Kart.NAMES.size():
			var car:=Kart.new()
			group.add_child(car)
			car.build(true,who,detailed)
			require(car._hero==detailed,"failed to select LOD")
			var parts:=car.find_children("*","MeshInstance3D",true,false)
			var keys:Array[MeshInstance3D]=[]
			for part:MeshInstance3D in parts:
				if part.get_blend_shape_count()>0:keys.append(part)
			var waves:=who in [Kart.Cast.PIP,Kart.Cast.RIFF,Kart.Cast.FERN]
			var beard:=who in [Kart.Cast.GUS,Kart.Cast.KIP]
			var soft:=2 if who==Kart.Cast.JUNE else 1 if waves or beard or who==Kart.Cast.MICA else 0
			require(keys.size()==5+soft,"missing animation targets")
			require(car._travel._knuckles.size()==2,"missing wrist")
			var most:=Vector3.ZERO
			var asymmetry:=.0
			var extremes:=Vector4.ZERO
			var t:=5.
			for kind in Kart.Acting.TITLES.size():
				var ok:=car.acting.cue(kind,t,1. if kind%2==1 else -1.,true)
				require(ok,"invalid event index")
				for step in 17:
					var q:=float(step)/16.
					var clock:=t+car.acting.length*q
					car.pose(clock,clock*12.,sin(clock*2.7))
					samples+=1
					if who==Kart.Cast.MICA:
						for k in 4:extremes[k]=maxf(extremes[k],car._artist.hat_cloth.get_blend_shape_value(k))
					if waves or beard:
						var tip:=car._artist.beard if beard else car._travel.brush
						for k in 3:most[k]=maxf(most[k],tip.get_blend_shape_value(k))
					if who==Kart.Cast.JUNE:
						var first:=.0
						for j in 2:
							var pinna:MeshInstance3D=car._artist.fabric[j]
							var delta:=Vector3.ZERO
							for k in 3:delta[k]=pinna.get_blend_shape_value(k)
							most=most.max(delta)
							var curl:=delta.x-delta.y
							if j==0:first=curl
							else:asymmetry=maxf(asymmetry,absf(curl-first))
					for k in 2:
						var paw:Transform3D=car._travel._knuckles[k].global_transform
						require(absf(paw.basis.determinant()-1.)<.00006,"distorted wrist")
						if car.acting.weight[k]>.00001:continue
						var spot:=Kart.GRIP+Vector3.RIGHT*Kart.RIM_RADIUS*(1. if k else -1.)
						var error:=paw.origin.distance_to(car._tiller.to_global(spot))
						hands+=1
						furthest=maxf(furthest,error)
						require(error<.00002,"lost grip")
					for node:Node3D in parts:
						require(node.global_transform.is_finite(),"invalid transform")
					for node in keys:
						var weight:=0.
						for k in node.get_blend_shape_count():
							var v:=node.get_blend_shape_value(k)
							require(v>=-.00001 and v<=1.00001,"invalid weight")
							weight+=v
						require(weight<=1.0001,"overshot shape envelope")
				t+=car.acting.length+.5
			if who==Kart.Cast.MICA:
				for k in 4:require(extremes[k]>.062,"linen brim not responding")
			if waves or beard:require(most.x>.1 and most.y>.1 and most.z>.1,"inert secondary motion")
			if who==Kart.Cast.JUNE:
				require(most.x>.1 and most.y>.1 and most.z>.1,"inert ear flex")
				require(asymmetry>.15,"ears flap in lockstep")
			print(Kart.NAMES[who]," ",detailed," parts=",parts.size()," morphing=",keys.size())
			car.free()
	track.free()
	print("Acting ",samples," poses, ",hands," held grips max offset ",furthest,", failures ",failures)
	quit(1 if failures>0 else 0)
