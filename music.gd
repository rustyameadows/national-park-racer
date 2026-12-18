extends Node
## Comet Run. A seamless 40-bar instrumental with ten motion layers
## and independent one-shots. All players inherit this node's pause mode.
## score.py supplies the engine and score. sounds/terrain_audio.py builds
## the additional wet and frozen tire sounds and terrain cues.

const TRACKS := {
	"score": preload("res://carved.wav"),
	"engine": preload("res://sounds/engine.wav"),
	"road": preload("res://sounds/road.wav"),
	"drift": preload("res://sounds/drift.wav"),
	"valves": preload("res://sounds/valves.wav"),
	"sand": preload("res://sounds/sand.wav"),
	"wash_run": preload("res://sounds/wash_run.wav"),
	"snow_run": preload("res://sounds/snow_run.wav"),
	"rival_l": preload("res://sounds/rival_l.wav"),
	"rival_r": preload("res://sounds/rival_r.wav"),
	"rush": preload("res://sounds/rush.wav")
}
const CUES := {
	"clean_pass": preload("res://sounds/clean_pass.wav"),
	"drop": preload("res://sounds/drop.wav"),
	"splash": preload("res://sounds/splash.wav"),
	"return": preload("res://sounds/return.wav"),
	"powder": preload("res://sounds/powder.wav"),
	"gravel": preload("res://sounds/gravel.wav"),
	"ford": preload("res://sounds/ford.wav"),
	"bump": preload("res://sounds/bump.wav"),
	"pickup": preload("res://sounds/pickup.wav"),
	"canopy": preload("res://sounds/canopy.wav"),
	"firefly": preload("res://sounds/firefly.wav"),
	"boost": preload("res://sounds/boost.wav"),
	"hop": preload("res://sounds/hop.wav"),
	"gust": preload("res://sounds/gust.wav"),
	"stone": preload("res://sounds/stone.wav"),
	"weed": preload("res://sounds/weed.wav"),
	"aurora": preload("res://sounds/aurora.wav"),
	"sun": preload("res://sounds/sun.wav"),
	"block": preload("res://sounds/block.wav"),
	"tag": preload("res://sounds/tag.wav"),
	"wake": preload("res://sounds/wake.wav"),
	"charge1": preload("res://sounds/charge1.wav"),
	"charge2": preload("res://sounds/charge2.wav"),
	"charge3": preload("res://sounds/charge3.wav"),
	"drift1": preload("res://sounds/charge1.wav"),
	"drift2": preload("res://sounds/charge2.wav"),
	"drift3": preload("res://sounds/charge3.wav"),
	"drift_exit": preload("res://sounds/wake.wav"),
	"land": preload("res://sounds/land.wav"),
	"lap": preload("res://sounds/lap.wav"),
	"tick": preload("res://sounds/tick.wav"),
	"go": preload("res://sounds/go.wav"),
	"finish": preload("res://sounds/finish.wav")
}
var players: Dictionary = {}
var motion_gain:=1.
var motor_only:=false


func build() -> void:
	if not players.is_empty(): return
	for id: String in TRACKS:
		if motor_only and id in ["score","rival_l","rival_r"]:continue
		var stream: AudioStreamWAV = TRACKS[id]
		stream.loop_begin = 0
		stream.loop_end = roundi(stream.get_length()*stream.mix_rate)
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		_player(id,stream)
	if not motor_only:
		for id: String in CUES:
			_player(id,CUES[id])
		# Use quieter, higher notes for the three tire stages. Leave the
		# normal, lower bank chime audible if a release also fills a cell.
		for j in 3:_layer("drift%d"%(j+1),1.27,.39+j*.09)
		_layer("drift_exit",1.24,.56)
	drive(0.,0.,0.,0.)
	for id: String in TRACKS:
		if players.has(id):players[id].play()


func _player(id: String, stream: AudioStreamWAV) -> void:
	var player := AudioStreamPlayer.new()
	player.name = id.capitalize()
	player.stream = stream
	player.max_polyphony = 2 if id in CUES else 1
	add_child(player)
	players[id] = player


func _layer(id: String, pitch: float, level: float) -> void:
	if motor_only and not players.has(id):return
	if id!="score" and id in TRACKS:level*=motion_gain
	var voice: AudioStreamPlayer = players[id]
	voice.pitch_scale = pitch
	voice.volume_db = linear_to_db(maxf(.00001,level))


# Same equations and time constants as score.py. Track the inertial response
# rather than driving the motor straight from normalized speed.
const Transmission:=preload("drivetrain.gd")
var _last := -1.
var _prior := 0.
var _gear := 0
var _dt := 0.
var _throttle := 0.
var _accel := 0.
var _shift := 0.
var _kick := 0.
var _lock := 0.
var _slip := 0.
var _sand := 0.
var _touch := 0.
var _flight := 0.
var _left := 0.
var _right := 0.
var _doppler := 0.
var _rpm := .585
var _surface_target:=Vector3.ZERO
var _surface_mix:=Vector3.ZERO


# X is tire spray (wash retained on exit), Y is powder under compression.
# Z eases off the engine while the driver is away from the road.
func surface(race:RefCounted,slot:=0)->void:
	var spray:=clampf(race.water[slot]+.22*race.wash[slot]+.28*race.damp,0.,1.)
	var snow:=clampf(race.frost*(.34+.51*race.bank_depth[slot]+.21*race.skid[slot]),0.,1.)
	_surface_target=Vector3(spray,snow*(1.-spray),1. if race.out_time[slot]>0. else 0.)


# Each local driver has a separate motor, gearbox and tire mix. The
# soundtrack, countdown, nearby AI and one-shot cues are shared.
func follow(race:RefCounted,slot:int,air:float,surge:float)->void:
	surface(race,slot)
	var seat=race.player(slot)
	if seat.finish_rank:
		drive(race.time,.0,.0,.0)
		return
	drive(race.time,race.speed[slot],seat.drift,surge,race.skid[slot],race.loose[slot],air,race.hit[slot],
		race.near_left,race.near_right,race.closing,race.brake[slot],race.gears[slot].gear)


func hold(paused:bool)->void:
	for voice:AudioStreamPlayer in players.values():voice.stream_paused=paused


func _follow(a:float, target:float, seconds:float) -> float:
	return lerpf(a,target,1.-exp(-_dt/seconds))


func drive(t:float, speed:float, drift:float, boost:float, skid:=0., loose:=0.,
		air:=0., hit:=0., near_left:=0., near_right:=0., closing:=0., brake:=0., in_gear:=-1) -> void:
	if players.is_empty(): return
	var s := minf(52.,absf(speed))
	if _last<0. or t<_last:
		_prior=s
		_gear=in_gear if in_gear>=0 else Transmission.at_speed(s)
		_throttle=0.
		_accel=0.
		_shift=0.
		_kick=0.
		_lock=0.
		_slip=0.
		_sand=0.
		_touch=0.
		_flight=0.
		_left=0.
		_right=0.
		_doppler=0.
		_rpm=.585
		_surface_mix=Vector3.ZERO
		_last=t-1./60.
	# The results screen freezes the race clock. Settle into idle even
	# when there are no more physics ticks advancing the telemetry.
	_dt=1./60. if t==_last and s==0. else clampf(t-_last,0.,.125)
	var v := clampf(s/Transmission.TOP,0.,1.)
	var roll := smoothstep(0.,8.,s)
	var acceleration := (s-_prior)/maxf(_dt,.001)
	_last=t
	_prior=s
	_accel=_follow(_accel,clampf(acceleration,-28.,27.),.079)
	_slip=_follow(_slip,clampf(maxf(skid,maxf(drift*.82,brake*.61)),0.,1.),.041)
	_sand=_follow(_sand,clampf(loose,0.,1.),.063)
	_flight=_follow(_flight,smoothstep(0.,.38,air),.038)
	_touch=maxf(clampf(hit,0.,1.),_follow(_touch,0.,.098))

	# Recover intake load from acceleration and rolling resistance.
	# Lower downshift points keep the motor from hunting through corners.
	var demand := clampf(.22*roll+.24*v+.064*_accel+.39*boost+.17*_slip+.14*_sand,0.,1.)
	demand*=1.-.94*clampf(brake,0.,1.)
	_throttle=_follow(_throttle,demand,.064 if demand>_throttle else .127)
	_lock=maxf(0.,_lock-_dt)
	_shift=_follow(_shift,0.,.077)
	_kick=_follow(_kick,0.,.104)
	# A frame can span several physics ticks. Read the actual gear, even
	# after a hard stop skips a ratio. Standalone sound previews use speed.
	var selected:=in_gear
	if selected<0:
		selected=_gear
		if _lock==0. and _flight<.32:
			if _gear<4 and s>=Transmission.UP[_gear]:
				selected+=1
			elif _gear>0 and s<Transmission.DOWN[_gear-1]:
				selected=mini(_gear-1,Transmission.at_speed(s))
	if selected!=_gear:
		if selected>_gear:_shift=1.
		else:_kick=1.
		_lock=Transmission.SHIFT
		_gear=selected
	var target:float=.585+Transmission.RATIO[_gear]*s+.179*_throttle+.083*_slip+.082*boost
	target+=.209*_flight+.107*_kick-.085*_shift-.119*_touch
	_rpm=_follow(_rpm,clampf(target,.54,2.08),.062 if target>_rpm else .106)
	_surface_mix=_surface_mix.lerp(_surface_target,1.-exp(-_dt/.062))
	var power := (1.-.54*_shift)*(1.-.26*_touch)*(1.-.83*_surface_mix.z)
	var contact := roll*(1.-_flight)
	var grit := clampf(.24*roll+.72*_slip+.42*brake+.24*v,0.,1.)

	# The inbound motor rises in pitch, then drops as its distance increases.
	# Each independent rival loop has its own stereo delay and crossfeed.
	var entry := maxf(near_left,near_right)-maxf(_left,_right)
	_left=_follow(_left,clampf(near_left,0.,1.),.056)
	_right=_follow(_right,clampf(near_right,0.,1.),.056)
	var rel := clampf(closing/20.,-1.,1.)
	var sweep := .03*rel+(.86+1.4*absf(rel))*entry
	_doppler=_follow(_doppler,clampf(sweep,-.19,.19),.056)
	var presence := (.17+.83*roll)*(.169+.074*absf(rel))
	var other := .697+.602*v+_doppler
	_layer("score",1.,1.-.063*roll-.056*_slip-.046*maxf(_left,_right)-.18*_touch)
	_layer("engine",_rpm,(.048+.047*roll+.071*_throttle+.015*_kick)*power)
	_layer("valves",_rpm*1.009,(.015+.024*v+.089*_throttle+.023*boost)*power)
	# Blend between road beds instead of summing every tire voice at full gain.
	var dry:=contact*(1.-.85*_surface_mix.x-.73*_surface_mix.y)
	_layer("road",.654+.651*v,(.032+.089*v)*dry*(1.-.71*_sand))
	_layer("sand",.68+.539*v+.096*_slip,dry*(_sand*(.079+.171*grit)+.116*_touch))
	_layer("drift",.771+.273*v+.117*_slip+.052*sin(14.*t),.214*dry*_slip*(1.-.704*_sand))
	_layer("wash_run",.72+.46*v,contact*_surface_mix.x*(.086+.103*v+.058*grit))
	_layer("snow_run",.62+.56*v+.08*_slip,contact*_surface_mix.y*(.122+.118*grit))
	_layer("rush",.734+.422*v+.149*boost,.063*v*v+.133*boost+.118*_flight)
	_layer("rival_l",maxf(.49,other+.048*_left),presence*_left)
	_layer("rival_r",maxf(.49,other+.061*_right),presence*_right)


func cue(id: String) -> void:
	if id in CUES and players.has(id):
		players[id].play()


func stop() -> void:
	for voice: AudioStreamPlayer in players.values():
		voice.stop()
