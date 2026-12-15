extends Node
## Quiet stereo landscape and movement for Explore. All samples are
## synthesized locally by geography/explore/breeze.py. The nonmatching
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


func update(delta:float,pace:float,wood:bool)->void:
	if _beds.is_empty():return
	var dt:=clampf(delta,0.,.15)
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
	if _host.night:air*=Vector3(.81,.7,.92)
	_mix=_mix.lerp(air,1.-exp(-dt*2.6))
	for i in 3:_beds[i].volume_db=linear_to_db(maxf(_mix[i],.0001))

	# Cadence follows actual travel. Stop completely for a still camera.
	# Fast tours stay quiet rather than playing a flurry of footfalls.
	var speed:=absf(pace)
	if speed<.065 or speed>=5.:
		_phase=.47
		return
	_phase+=dt*minf(speed/.76,2.44)
	if _phase>=1.:
		_phase-=_rng.randf_range(.95,1.05)
		var index:=4 if wood else 0 if _host.code=="JOTR" else 2
		var step:=_feet[index+_foot]
		_foot=1-_foot
		var gain:=.187*smoothstep(.05,.88,speed)*(1.-smoothstep(2.45,5.,speed))
		if weather=="Snow":gain*=.7
		step.volume_db=linear_to_db(maxf(.0001,gain*_rng.randf_range(.82,1.06)))
		step.pitch_scale=_rng.randf_range(.91,1.06)
		step.play()


func stop()->void:
	for player in _beds:player.stop()
	for player in _feet:player.stop()
