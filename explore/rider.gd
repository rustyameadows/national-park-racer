extends "res://racer_acting.gd"
## Keep the cast's individual gestures. Layer a weight shift on top of
## them while the tires are unloaded, even if a long drop outlasts AIR.
const Rover=preload("rover.gd")
var player:Rover

# A driver parked for a portrait catches sight of the camera, looks
# across, then acknowledges it. Only the performance reads this rig.
const Lookout=preload("lookout.gd")
const CANT:=[.109,-.141,.044,-.136,.16,.064,-.112,.143,-.098,-.07,.154,-.124]
const GRIN:=[.61,.32,.12,.66,.58,.22,.16,.51,.23,.19,.084,.69]
var view:Lookout
var _last_pose:=-1.
var _caught:=.0
var _turn:=Vector3.ZERO
var _eyes:=.0
var _warmth:=.0

func _init(actor:int,r:Rover,camera:Lookout=null)->void:
	super(actor)
	player=r
	view=camera

func reset()->void:
	super()
	_last_pose=-1.
	_caught=.0
	_turn=Vector3.ZERO
	_eyes=.0
	_warmth=.0

func _notice(t:float)->void:
	var dt:=clampf(t-_last_pose,.0,.1) if _last_pose>=.0 else .0
	_last_pose=t
	var watching:=view.orbit and view.manual and not view.driver_view and not view.recentering
	var meet:=watching and player.kart and not player.air.active and (active<0 or t>=start+length)
	var delta:=angle_difference(player.heading,view.yaw)
	var interest:=smoothstep(1.07,2.05,absf(delta))*(1.-smoothstep(.22,1.48,absf(player.speed))) if meet else .0
	if interest==.0 and _warmth<.0001 and _turn.length_squared()<.00000001:
		_caught=.0
		return
	# The gaze leads by a few frames. Continue smoothly through the ±π
	# seam. Fade off at the side, well before a head would have to flip.
	var offset:=angle_difference(delta,PI)
	var focus:=interest*clampf(offset,-1.23,1.23)
	var yaw:=focus*.724
	var pitch:=clampf(-view.pitch-.128,-.18,.29)*interest
	var approach:=.0 if interest==.0 else minf(1.4,_caught+dt/TEMPO[id])
	_caught=approach
	var attention:=smoothstep(.09,.62,approach)*interest
	var dip:=smoothstep(.22,.39,approach)*(1.-smoothstep(.39,.69,approach))
	var goal:=Vector3(pitch-.114*dip*interest,yaw,CANT[id]*attention)
	var speed:=1.-exp(-dt*(8.9/TEMPO[id] if interest>.0 else 18.))
	_turn=_turn.lerp(goal,speed)
	_eyes=lerpf(_eyes,focus,1.-exp(-dt*27.))
	_warmth=lerpf(_warmth,attention,1.-exp(-dt*16.))
	spine.y+=_turn.y*.124
	neck+=_turn
	face.y-=clampf((_eyes-1.124*_turn.y)*3.77,-.94,.94)
	face.x+=.34*_warmth
	face.z+=GRIN[id]*_warmth
	face.w+=.83*_warmth
	extras.y+=.55*_warmth
	extras.z+=.398*_warmth
	extras.x=maxf(extras.x,interest*.86*smoothstep(.26,.34,approach)*(1.-smoothstep(.34,.422,approach)))

func pose(t:float)->void:
	super(t)
	if view:_notice(t)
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
