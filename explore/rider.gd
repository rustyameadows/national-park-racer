extends "res://racer_acting.gd"
## Keep the cast's individual gestures. Layer a weight shift on top of
## them while the tires are unloaded, even if a long drop outlasts AIR.
const Rover=preload("rover.gd")
var player:Rover

func _init(actor:int,r:Rover)->void:
	super(actor)
	player=r

func pose(t:float)->void:
	super(t)
	var air:=player.air
	if air.active and not air.rebounding:
		var wind:=smoothstep(.0,.21,air.age)
		var fall:=wind*smoothstep(1.45,7.2,-air.vy)
		var high:=wind*smoothstep(.7,3.,maxf(air.lift,air.peak-air.y))
		var brace:=fall*(1.-smoothstep(.05,1.4,air.lift))
		# Feet up, wide eyes, then hands back to the wheel before impact.
		weight*=1.-brace
		spine.x+=SWAY[id]*(.06*wind-.16*brace)
		neck.x-=.14*fall+.088*brace
		neck.z-=player.steer*.094*wind
		shift.y+=SWAY[id]*(.036*wind-.064*brace)
		face.x=lerpf(face.x,.98,high)
		face.z=lerpf(face.z,.86,high)
		face.w=lerpf(face.w,.84,wind*(1.-high)*.56)
		extras.x=maxf(extras.x,brace*.82)
		extras.y=lerpf(extras.y,.93-.3*fall,wind)
		extras.z=maxf(extras.z,wind*.82)
	else:
		# The driver counterbalances a wheel pair hanging off the edge.
		spine.z-=player.edge_roll*.229*SWAY[id]
		neck.z-=player.edge_roll*.117
		var age:=player.time-air.last_landing
		var bump:=smoothstep(.47,1.,air.force)*exp(-age*7.7)
		if bump>.001:
			shift.y-=.054*bump
			spine.z+=.164*player.landing_side*bump
			neck.x-=.159*bump
			extras.y=lerpf(extras.y,-1.,bump)
			extras.x=maxf(extras.x,bump)
