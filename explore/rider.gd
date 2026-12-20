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
	var gather:=player.charge
	if gather>.0:
		# Gather weight over the wheel before the springs release.
		weight*=1.-gather
		spine.x-=SWAY[id]*gather*.193
		shift.y-=gather*.058
		neck.x+=gather*.115
		extras.y-=gather*.52
		face.x=lerpf(face.x,-.43,gather)
		face.w=lerpf(face.w,.56,gather)
	if air.active and not air.rebounding:
		var wind:=smoothstep(.0,.21,air.age)
		var fall:=wind*smoothstep(1.45,7.2,-air.vy)
		var high:=wind*smoothstep(.7,3.,maxf(air.lift,air.peak-air.y))
		var brace:=fall*(1.-smoothstep(.05,1.4,air.lift))
		# Feet up, wide eyes, then hands back to the wheel before impact.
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
		_soar(air,wind,fall,brace)
		weight*=1.-brace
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

# Blend a second, rider-specific beat into an extended flight. During
# short hops the original AIR cue plays unless the player asks to pose.
# Arms stay in shoulder coordinates, so the reach solver also works on
# a rotating kart. This code cannot change the collision body.
func _wing(side_:float,mix_:float,x:float,y:float,z:float,open:float)->void:
	var k:=int(side_>.0)
	var old:=weight[k]*(1.-mix_)
	var w:=old+mix_
	if w<.0001:return
	var goal:=Vector3(side_*x,y,-z).limit_length(.558)
	targets[k]=(targets[k]*old+goal*mix_)/w
	weight[k]=w
	spread[k]=lerpf(spread[k],open,mix_)
	elbows[k]=lerpf(elbows[k],.24,mix_)

func _soar(air:Rover.Flight,wind:float,fall:float,brace:float)->void:
	var punch:=.0
	var dt:=air.age-air.gesture
	if air.gesture>=.0:
		punch=smoothstep(.0,.096,dt)*(1.-smoothstep(.35,.62,dt))
	var ride:=smoothstep(.24,.53,air.age)*maxf(air.power,smoothstep(1.28,3.24,air.lift))
	var a:=maxf(ride,punch)*(1.-brace)
	if a<=.0001:return
	var s:float=HAND[id]*(-1. if air.launch_no%2==0 else 1.)
	var tempo:float=TEMPO[id]
	var wave:=sin(air.age*TAU*2.31/tempo)
	var beat:=cos(air.age*TAU*1.41/tempo)
	var wide:=a*(.7+.3*wind)
	var rise:=.31+.09*punch-.082*fall
	var twist:=clampf(.37*beat+.48*punch,-.72,.83)*a*s
	# A brief look back over the shoulder reads from the chase camera.
	spine.y+=twist*.37
	neck.y+=twist*.66
	neck.z-=s*a*(.082+.068*punch)
	shift.y+=a*(.031+.048*punch)
	accent=maxf(accent,a)
	face.w=lerpf(face.w,1.,a)
	face.z=lerpf(face.z,.75+.22*wave,a)
	extras.z=maxf(extras.z,wide)
	match id:
		Cast.MAPLE: # Wave with the outside paw and tip the hat.
			_wing(s,a,.329+.112*wave,rise+.056,.108,.95)
			neck.x+=.134*beat*a
		Cast.JUNE: # Two quick flings, ears trailing.
			for d in [-1.,1.]:_wing(d,wide,.335,rise+.106*wave,.066,.98)
			extras.y=lerpf(extras.y,beat,a)
		Cast.GUS: # A slow heavy fist pump.
			_wing(s,wide,.27,rise+.106*beat,.173,.16)
			spine.z+=s*a*.136
		Cast.PIP: # The two strokes of a paddle.
			for d in [-1.,1.]:_wing(d,a,.368,.18+.176*d*beat,.103+.22*d*wave,.69)
		Cast.VEGA: # Flare both wings, then bank.
			for d in [-1.,1.]:_wing(d,a,.538,.125+.135*wave+.09*d*s,.012,.99)
			spine.z+=s*a*.23
		Cast.DASH: # Stretch into the landing.
			_wing(s,a,.263,.118+.116*beat,.436,.44)
			_wing(-s,wide,.44,.06,-.191,.76)
			spine.x-=a*.124
		Cast.FERN: # Scan the landing with a paw at the brow.
			_wing(s,wide,.257,.388,.234,.82)
			neck.y+=twist*.47
		Cast.RIFF: # A rapid two-paw shimmy.
			for d in [-1.,1.]:_wing(d,a,.308+d*wave*.094,rise+.058*d*wave,.15,.97)
			spine.z-=.184*wave*a
		Cast.MICA: # Pull into the collar, then spread wide.
			for d in [-1.,1.]:_wing(d,wide,.46-.092*beat,.206-.068*beat,.06,.72)
			extras.w=lerpf(extras.w,.52+.4*beat,a)
		Cast.KIP: # Rear up with the two front hooves folded.
			for d in [-1.,1.]:_wing(d,a,.271,.224+.064*d*wave,.28,.26)
			neck.x+=.182*beat*a
		Cast.SCOUT: # Point out the next rock.
			_wing(s,a,.425,rise-.079,.241,.53)
			face.y=lerpf(face.y,-s*.86,a)
		Cast.RIO: # A fast alternating drum roll.
			for d in [-1.,1.]:_wing(d,a,.287,.23+.157*d*wave,.265,.68)
			neck.x+=.136*wave*a
