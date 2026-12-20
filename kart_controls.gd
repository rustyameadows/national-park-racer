extends RefCounted
## Race and Explore use one driving layout. A/B are the pedals, and ZL,
## ZR and Y all request boost. Foot travel and flight also use left Y.
const STEER_DEAD:=.15
const LOOK_DEAD:=.16
const TRIGGER_DEAD:=.055
const GAS:=1
const STOP:=2
const SLIDE:=4
const FAST:=8
const ACTION:=16
const REAR:=32
const TURN:=64
const WALK:=256
const BOOST_R:=512
const BOOST_L:=1024
# The two shoulders and Space share a hold only while exploring. The
# race continues to consume ACTION and SLIDE independently.
const JUMP:=2048

# Keep separate press edges so either trigger can fire while the other is held.
const BOOST_INPUTS:=FAST|BOOST_L|BOOST_R
# Solo play follows the most recent input. For local races, lock a pad
# (or the keyboard) to one view until the player explicitly rejoins.
const ANY:=-2
const KEYBOARD:=-1
var binding:=ANY
var pad:=-1
var using_pad:=false
var left:=Vector2.ZERO
var right:=Vector2.ZERO
var rt:=.0
var lt:=.0
var steer:=.0
var drive:=.0
var brake_only:=false
var _reverse_time:=.0
var drift:=false
var jump_held:=false
var boost:=false
var use:=false
var rear:=false
var travel:=Vector2.ZERO
var lift:=.0
var look:=Vector2.ZERO
var _blocked:=0
var _last:=0
var _pressed:=0
var _rearm:=false
var _switch_order:=false
var _axes_mapped:=false
var _held_stick:=Vector2.ZERO
var _held_arrows:=Vector2.ZERO
var _arrows:=Vector2.ZERO

static func nintendo(name_:String)->bool:
	var name_lc:=name_.to_lower()
	return "nintendo" in name_lc or "switch pro" in name_lc or "joy-con" in name_lc

static func face(b:int,swap:bool)->int:
	# Standard gamepad indices describe positions. Match the letters on
	# Nintendo's diamond too. The web adapter already does this before Godot.
	return b ^ 1 if swap and b>=JOY_BUTTON_A and b<=JOY_BUTTON_Y else b

static func swap_for(id:int)->bool:
	return id>=0 and not OS.has_feature("web") and nintendo(Input.get_joy_name(id))

static func menu_button(e:InputEventJoypadButton)->int:
	return face(e.button_index,swap_for(e.device))

func _device(id:int)->void:
	if pad==id:return
	pad=id
	_switch_order=swap_for(pad)
	# SDL maps the Linux hub to standard axes even when Godot doesn't
	# find a named controller in its database. The browser adapts it in JS.
	_axes_mapped=pad>=0 and (OS.has_feature("web") or Input.is_joy_known(pad) or Input.get_joy_name(pad)=="Game Controller Hub")
	_held_stick=Vector2.ZERO
	right=Vector2.ZERO
	if pad<0:using_pad=false
	_reverse_time=.0
	look=Vector2.ZERO
	_blocked=0
	_last=0
	_pressed=0

func bind_device(device:int)->void:
	binding=device
	_device(device)
	using_pad=device>=0
	release()

func accepts(device:int)->bool:
	return binding==ANY or binding==device

func observe(e:InputEvent)->int:
	if binding!=ANY:
		if e is InputEventJoypadButton or e is InputEventJoypadMotion:
			if not accepts(e.device):return -1
		elif binding!=KEYBOARD:return -1
	if e is InputEventJoypadMotion and absf(e.axis_value)>.26:
		_device(e.device)
		using_pad=true
	if e is InputEventJoypadButton:
		if e.pressed:
			_device(e.device)
			using_pad=true
		if pad==e.device:return face(e.button_index,_switch_order)
	elif e is InputEventKey and e.pressed or e is InputEventMouseButton and e.pressed:
		using_pad=false
	return -1

func down(b:int)->bool:
	return pad>=0 and Input.is_joy_button_pressed(pad,face(b,_switch_order))

func axis(k:JoyAxis)->float:
	return Input.get_joy_axis(pad,k) if pad>=0 else .0

static func channel(v:float,dead:float)->float:
	return signf(v)*clampf((absf(v)-dead)/(1.-dead),.0,1.)

static func camera_stick(v:Vector2)->Vector2:
	# A circular dead zone keeps slow diagonals smooth and contains drift.
	var strength:=clampf((v.length()-LOOK_DEAD)/(1.-LOOK_DEAD),.0,1.)
	return v.normalized()*strength*(.48+.52*strength)

func reset_look()->void:
	look=Vector2.ZERO
	rear=false
	_blocked|=REAR
	_held_stick=right
	_held_arrows=_arrows

# Block only a deflection carried through recenter, load or pause. Fresh
# movement in either direction must work without a perfect neutral sample.
static func same_hold(v:Vector2,held:Vector2)->bool:
	if v.is_zero_approx() or held.is_zero_approx():return false
	return v.dot(held)>.94*v.length()*held.length() and v.length()<held.length()+.13

# Called only by a driven Explore kart. A held boost can launch from
# rest. The brake still wins, including the stop before reverse.
func explore_throttle()->float:
	if drive<.0 and boost:brake_only=true
	return 1. if boost and drive>=.0 else drive

func reversing(dt:float,speed:float)->bool:
	# Give the brakes a short stop detent. Holding both pedals parks the
	# kart. Only continued brake pressure on its own selects reverse.
	if brake_only or drive>=-.05 or speed>.12:
		_reverse_time=.0
		return false
	_reverse_time+=dt
	return speed<-.02 or _reverse_time>=.22

func release()->void:
	# Require only the inputs held through a menu, landing or focus change
	# to return to neutral. A held pedal must never disable looking around.
	_reverse_time=.0
	_rearm=true
	_pressed=0
	_last=0
	look=Vector2.ZERO
	rear=false
	# Snapshot now, before a newly pressed control can be mistaken for the one that closed the menu.
	sample(.0)

# Holding A through a new race's countdown is a valid launch. Keep
# menu inputs like a held trigger suppressed until their next pull.
func arm_grid()->void:
	_blocked&=~GAS

func take(action:int)->bool:
	var active:=bool(_pressed&action)
	_pressed&=~action
	return active

func queue(action:int)->void:
	if not _rearm and not (_blocked&action):_pressed|=action

func sample(dt:float)->void:
	var devices:=Input.get_connected_joypads()
	if binding!=ANY:_device(binding if devices.has(binding) else -1)
	elif not devices.has(pad):_device(devices[0] if not devices.is_empty() else -1)
	var buttons:=0
	if pad>=0:
		for b in [JOY_BUTTON_A,JOY_BUTTON_B,JOY_BUTTON_X,JOY_BUTTON_Y,JOY_BUTTON_LEFT_SHOULDER,JOY_BUTTON_RIGHT_SHOULDER,JOY_BUTTON_DPAD_LEFT,JOY_BUTTON_DPAD_RIGHT]:
			if down(b):buttons|=1<<b
	var movement:=Vector2(float(Input.is_key_pressed(KEY_D))-float(Input.is_key_pressed(KEY_A)),
		float(Input.is_key_pressed(KEY_W))-float(Input.is_key_pressed(KEY_S)))
	var arrows:=Vector2(float(Input.is_key_pressed(KEY_RIGHT))-float(Input.is_key_pressed(KEY_LEFT)),
		float(Input.is_key_pressed(KEY_UP))-float(Input.is_key_pressed(KEY_DOWN)))
	var keys:=0
	if Input.is_key_pressed(KEY_W):keys|=GAS
	if Input.is_key_pressed(KEY_S):keys|=STOP
	if Input.is_key_pressed(KEY_SHIFT):keys|=FAST
	if Input.is_key_pressed(KEY_SPACE):keys|=SLIDE
	if Input.is_key_pressed(KEY_E):keys|=ACTION
	if Input.is_key_pressed(KEY_X):keys|=REAR
	if binding>=0:
		movement=Vector2.ZERO
		arrows=Vector2.ZERO
		keys=0
	var triggers:=Vector2.ZERO
	# Unmapped joysticks can expose the right stick as axes 4/5. Never
	# interpret unknown axes as triggers. Face buttons remain available.
	if _axes_mapped:
		triggers=Vector2(axis(JOY_AXIS_TRIGGER_LEFT),axis(JOY_AXIS_TRIGGER_RIGHT))
	mix(dt,Vector2(axis(JOY_AXIS_LEFT_X),axis(JOY_AXIS_LEFT_Y)),Vector2(axis(JOY_AXIS_RIGHT_X),axis(JOY_AXIS_RIGHT_Y)),
		triggers,buttons,movement,arrows,keys)
	# Space sets a pin in flight. It must never raise the camera.
	var up:=(drift and down(JOY_BUTTON_RIGHT_SHOULDER)) or (use and Input.is_key_pressed(KEY_E))
	var down_flight:=(use and down(JOY_BUTTON_LEFT_SHOULDER)) or Input.is_key_pressed(KEY_Q)
	lift=float(up)-float(down_flight)

func mix(dt:float,ls:Vector2,rs:Vector2,triggers:Vector2,buttons:int,movement:=Vector2.ZERO,arrows:=Vector2.ZERO,keys:=0)->void:
	left=Vector2(channel(ls.x,STEER_DEAD),channel(ls.y,STEER_DEAD))
	right=camera_stick(Vector2(rs.x,-rs.y))
	lt=channel(maxf(.0,triggers.x),TRIGGER_DEAD)
	rt=channel(maxf(.0,triggers.y),TRIGGER_DEAD)
	if buttons or left.length_squared()>.005 or right.length_squared()>.002 or lt+rt>.04:using_pad=true
	var side:=movement.x+left.x+float(bool(buttons&(1<<JOY_BUTTON_DPAD_RIGHT)))-float(bool(buttons&(1<<JOY_BUTTON_DPAD_LEFT)))
	var walk:=movement.y-left.y
	_arrows=arrows.limit_length()
	if _rearm:
		_held_stick=right
		_held_arrows=_arrows
	if not same_hold(right,_held_stick):_held_stick=Vector2.ZERO
	if not same_hold(_arrows,_held_arrows):_held_arrows=Vector2.ZERO
	var target:=Vector2.ZERO
	if _held_stick.is_zero_approx():target=right*3.25
	if _held_arrows.is_zero_approx():target+=_arrows*2.18
	var held:=keys
	if buttons&(1<<JOY_BUTTON_A):held|=GAS
	if buttons&(1<<JOY_BUTTON_B):held|=STOP
	if buttons&(1<<JOY_BUTTON_RIGHT_SHOULDER):held|=SLIDE
	if buttons&(1<<JOY_BUTTON_LEFT_SHOULDER):held|=ACTION
	if buttons&(1<<JOY_BUTTON_Y):held|=FAST
	if buttons&(1<<JOY_BUTTON_X):held|=REAR
	if keys&SLIDE or buttons&((1<<JOY_BUTTON_LEFT_SHOULDER)|(1<<JOY_BUTTON_RIGHT_SHOULDER)):held|=JUMP
	# Keep a trigger down until a definite release. This accepts digital
	# ZL/ZR and avoids spending the whole bank on a noisy analog squeeze.
	var down_before:=_last|_blocked
	var rt_edge:=.22 if down_before&BOOST_R else .53
	var lt_edge:=.22 if down_before&BOOST_L else .53
	if rt>rt_edge:held|=BOOST_R
	if lt>lt_edge:held|=BOOST_L
	if absf(side)>.001:held|=TURN
	if absf(walk)>.001:held|=WALK
	if _rearm:
		_blocked=held
		_rearm=false
	_blocked&=held
	if _blocked&BOOST_R:rt=.0
	if _blocked&BOOST_L:lt=.0
	if _blocked&TURN:side=.0
	if _blocked&WALK:walk=.0
	held&=~_blocked
	var rising:=held&~_last
	_pressed|=rising&(ACTION|SLIDE|JUMP)
	if rising&BOOST_INPUTS:_pressed|=FAST
	_last=held
	steer=clampf(side,-1.,1.)
	travel=Vector2(steer,clampf(walk,-1.,1.)).limit_length()
	brake_only=bool(held&STOP) and bool(held&GAS)
	drive=-1. if held&STOP else 1. if held&GAS else .0
	jump_held=bool(held&JUMP)
	drift=bool(held&SLIDE)
	boost=bool(held&BOOST_INPUTS)
	use=bool(held&ACTION)
	rear=bool(held&REAR)
	if rear:target=Vector2.ZERO
	look=look.lerp(target,1.-exp(-dt*(48. if target.is_zero_approx() else 29.)))
	if look.length_squared()<.0001:look=Vector2.ZERO
