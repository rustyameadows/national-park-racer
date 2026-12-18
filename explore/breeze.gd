extends Node
## Quiet stereo landscape and movement for Explore. All samples are
## synthesized by geography/explore/breeze.py and the racing audio tools. Different
## periods and park-specific mixes let the beds drift against one another.
const Weather=preload("res://forecast.gd")
const BEDS:=[
	preload("open_air.ogg"),preload("leaf_air.ogg"),preload("soft_rain.ogg")]
const STEPS:=[
	preload("sand_l.wav"),preload("sand_r.wav"),
	preload("loam_l.wav"),preload("loam_r.wav"),
	preload("boards_l.wav"),preload("boards_r.wav")]

var _host:Node3D
var _beds:Array[AudioStreamPlayer]=[]
var _feet:Array[AudioStreamPlayer]=[]
var _rng:=RandomNumberGenerator.new()
var _mix:=Vector3.ZERO
var _phase:=.47
var _foot:=0
const Rover=preload("rover.gd")
const LOOPS:=[
	preload("res://sounds/engine.wav"),preload("res://sounds/road.wav"),
	preload("res://sounds/sand.wav"),preload("res://sounds/wash_run.wav"),
	preload("res://sounds/snow_run.wav"),preload("res://sounds/drift.wav")]
var _tires:Array[AudioStreamPlayer]=[]
var _knock:AudioStreamPlayer
var _burst:AudioStreamPlayer
var _boosting:=false
var _last_hit:=-10.
var _lift:AudioStreamPlayer
var _thud:AudioStreamPlayer
var _scatter:AudioStreamPlayer
var _last_up:=-10.
var _last_down:=-10.
var _last_stone:=-10.
var _last_splash:=-10.
const GRIT=preload("res://sounds/gravel.wav")
const WASH=preload("res://sounds/splash.wav")
const SNOW=preload("res://sounds/powder.wav")
var _level:=PackedFloat32Array()
var _rpm:=.53

func _player(sample:AudioStream)->AudioStreamPlayer:
	var p:=AudioStreamPlayer.new()
	p.stream=sample
	p.volume_db=-80.
	add_child(p)
	return p


func build(host:Node3D)->void:
	if not _beds.is_empty():return
	_host=host
	_rng.seed=82766
	for clip:AudioStreamOggVorbis in BEDS:
		clip.loop=true
		_beds.append(_player(clip))
	for step:AudioStreamWAV in STEPS:_feet.append(_player(step))
	_beds[0].pitch_scale=.86 if host.code=="OLYM" else 1.
	_beds[1].pitch_scale=1.15 if host.code=="JOTR" else .92
	for player in _beds:player.play()
	for source:AudioStreamWAV in LOOPS:
		# Keep Explore's loop settings local when returning to a race.
		var clip:AudioStreamWAV=source.duplicate()
		clip.loop_begin=0
		clip.loop_end=roundi(clip.get_length()*clip.mix_rate)
		clip.loop_mode=AudioStreamWAV.LOOP_FORWARD
		var layer:=_player(clip)
		_tires.append(layer)
		_level.append(.00001)
		layer.play()
	_knock=_player(preload("res://sounds/bump.wav"))
	_burst=_player(preload("res://sounds/boost.wav"))
	_burst.volume_db=-16.
	_lift=_player(preload("res://sounds/hop.wav"))
	_thud=_player(preload("res://sounds/land.wav"))
	_scatter=_player(GRIT)

func _touchdown(r:Rover,rough:bool,wet:bool)->void:
	# Trigger on simulation timestamps. Several render ticks can see the
	# same contact and a spring rebound should only make one sound.
	if r.air.last_push>_last_up:
		_last_up=r.air.last_push
		_lift.volume_db=-10.
		_lift.pitch_scale=_rng.randf_range(.97,1.14)
		_lift.play()
	var material:AudioStream
	var weight:=.0
	if r.air.last_landing>_last_down:
		_last_down=r.air.last_landing
		weight=r.air.force
		_thud.volume_db=linear_to_db(.085+.44*weight)
		_thud.pitch_scale=1.19-.34*weight
		_thud.play()
		if wet:material=WASH
		elif _host.forecast._powder:material=SNOW
		elif rough:material=GRIT
	elif r.jolt>.1 and not r.air.active and r.time-_last_stone>.32:
		_last_stone=r.time
		weight=.36*r.jolt
		material=GRIT
	if r.last_splash>_last_splash:
		_last_splash=r.last_splash
		weight=1.
		material=WASH
	if material and weight>.015:
		_scatter.stream=material
		_scatter.volume_db=linear_to_db(.057+.39*weight)
		_scatter.pitch_scale=_rng.randf_range(.88,1.13)
		_scatter.play()


func _drive(dt:float,r:Rover)->void:
	# Keep the toy motor quieter than the landscape. Speed, wet ground and
	# rear slip make independent sounds. Park the motor at a standstill.
	var power:=.0
	var rate:=.0
	var pitch:=.52
	var road:=.0
	var sand:=.0
	var splash:=.0
	var snow:=.0
	var slip:=.0
	var live:bool=r!=null and r.kart and r.boosting
	if live and not _boosting and not _burst.playing:_burst.play()
	_boosting=live
	if r and r.kart:
		rate=clampf(absf(r.speed)/13.5,.0,1.)
		power=smoothstep(.0,.93,absf(r.speed))
		pitch+=rate*.72+r.skid*.083+maxf(.0,r.pitch)*1.4
		var rough:bool=r.surface==0 or r.surface==6 or r.surface==1 and _host.code!="YOSE"
		var wet:bool=_host.forecast._wet or r.surface==4
		if _host.forecast._powder:snow=.071+.033*rate
		elif wet:splash=.051+.069*rate
		elif rough:sand=.072+.059*rate+.03*r.skid
		else:road=.049+.063*rate
		slip=(r.skid+.23*r.brake)*rate*.071
		_touchdown(r,rough,wet)
		if r.air.active or r.returns.waiting>.0:
			pitch+=.135*smoothstep(.01,.24,r.air.age)
			road=.0
			sand=.0
			splash=.0
			snow=.0
			slip=.0
		if r.hit>.24 and _last_hit!=r.last_hit:
			_last_hit=r.last_hit
			_knock.volume_db=linear_to_db(r.hit*.22)
			_knock.pitch_scale=_rng.randf_range(.91,1.12)
			_knock.play()
	_rpm=lerpf(_rpm,pitch,1.-exp(-dt*7.5))
	for i in _tires.size():
		var amount:float=[.039+.029*rate,road,sand,splash,snow,slip][i]
		_level[i]=lerpf(_level[i],amount*power,1.-exp(-dt*13.))
		_tires[i].pitch_scale=_rpm if i==0 else .71+.462*rate
		_tires[i].volume_db=linear_to_db(maxf(.00001,_level[i]))

func update(delta:float,pace:float,wood:bool,r:Rover=null)->void:
	if _beds.is_empty():return
	var dt:=clampf(delta,0.,.15)
	_drive(dt,r)
	var air:Vector3
	match _host.code:
		"JOTR":air=Vector3(.217,.045,.0)
		"OLYM":air=Vector3(.109,.206,.0)
		_:air=Vector3(.165,.136,.0)
	var weather:=Weather.mode(_host.code,_host.weather)
	match weather:
		"Rain":air.z=.286
		"Sun shower":air.z=.171
		"Sand gusts":air*=Vector3(1.6,1.8,1.)
		"Snow":air*=Vector3(.85,.48,1.)
	if r and r.kart and r.air.active:
		air.x+=.094*smoothstep(.09,.53,r.air.age)+.09*smoothstep(3.,12.,-r.air.vy)
	if _host.night:air*=Vector3(.81,.7,.92)
	_mix=_mix.lerp(air,1.-exp(-dt*2.6))
	for i in 3:_beds[i].volume_db=linear_to_db(maxf(_mix[i],.0001))

	# Cadence follows actual travel. Stop completely for a still camera.
	# Fast tours stay quiet rather than playing a flurry of footfalls.
	var speed:=absf(pace)
	if speed<.065 or (speed>=5. and not r):
		_phase=.47
		return
	_phase+=dt*minf(speed/.76,3.56 if r else 2.44)
	if _phase>=1.:
		_phase-=_rng.randf_range(.95,1.05)
		var index:=4 if wood else 0 if _host.code=="JOTR" else 2
		var step:=_feet[index+_foot]
		_foot=1-_foot
		var gain:=.187*smoothstep(.05,.88,speed)*(1. if r else 1.-smoothstep(2.45,5.,speed))
		if weather=="Snow":gain*=.7
		step.volume_db=linear_to_db(maxf(.0001,gain*_rng.randf_range(.82,1.06)))
		step.pitch_scale=_rng.randf_range(.91,1.06)
		step.play()


func stop()->void:
	for player in _beds:player.stop()
	for player in _feet:player.stop()
	for layer in _tires:layer.stop()
	for voice in [_knock,_burst,_lift,_thud,_scatter]:
		if voice:voice.stop()
