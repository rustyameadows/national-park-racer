extends SceneTree

const Voice=preload("res://music.gd")
const Race=preload("res://race.gd")
var mixer:=Voice.new()
var race:=Race.new(preload("res://route.gd").new())
var failures:=PackedStringArray()
var checks:=0

func expect(p:bool,m:String)->void:
	checks+=1
	if not p:failures.append(m)

func run(n:int,s:float,air:=0.)->void:
	for j in n:
		race.time+=1./60.
		race.speed[0]=s
		mixer.surface(race)
		mixer.drive(race.time,s,0.,0.,0.,0.,air)

func _init():
	call_deferred("_verify")

func _verify():
	root.add_child(mixer)
	mixer.build()
	var p:=mixer.players
	for id in ["drop","splash","powder","gravel","ford","clean_pass","return"]:
		expect(p[id].stream.mix_rate==48000 and p[id].stream.stereo and p[id].stream.get_length()>.35,id+" audio source")
		mixer.cue(id)
		expect(p[id].playing,id+" reaches actual Godot player")
		p[id].stop()
	for id in ["drift1","drift2","drift3","drift_exit"]:
		mixer.cue(id)
		expect(p[id].playing and p[id].pitch_scale>1. and p[id].volume_db<.0,id+" has its own soft cue")
		p[id].stop()
	for id in ["snow_run","wash_run"]:
		expect(p[id].playing and p[id].stream.loop_mode==AudioStreamWAV.LOOP_FORWARD,"loop "+id)
	var heard:=[]
	for gear in 5:
		for frame in 20:
			race.time+=Race.H
			mixer.drive(race.time,36.,0.,0.,0.,0.,0.,0.,0.,0.,0.,0.,gear)
		heard.append(mixer._gear)
	expect(heard==[0,1,2,3,4],"real shifts override the fallback pitch schedule")
	var pitch:float=p.engine.pitch_scale
	for frame in 12:
		race.time+=Race.H
		mixer.drive(race.time,36.,0.,0.,0.,0.,0.,0.,0.,0.,0.,0.,3)
	expect(p.engine.pitch_scale>pitch+.05,"downshift raises engine pitch at the same road speed")
	run(80,31.)
	var dry:float=p.road.volume_db
	expect(dry> -27. and p.snow_run.volume_db< -80. and p.wash_run.volume_db< -80.,"dry road isolation")
	race.frost=1.
	run(30,31.)
	var light:float=p.snow_run.volume_db
	expect(light> -28. and p.road.volume_db<dry and p.wash_run.volume_db< -80.,"snow crossfade")
	race.bank_depth[0]=.95
	run(24,31.)
	expect(p.snow_run.volume_db>light+5.,"bank compression increases snow")
	race.water[0]=1.
	run(30,31.)
	var wet:float=p.wash_run.volume_db
	expect(wet> -21. and p.snow_run.volume_db< -70. and p.road.volume_db<dry-12.,"water takes over from snow")
	run(30,31.,1.)
	expect(p.wash_run.volume_db< -75.,"no wash in air")
	race.water[0]=0.
	race.wash[0]=.85
	race.frost=0.
	run(24,31.)
	expect(p.wash_run.volume_db<wet-10. and p.wash_run.volume_db> -40.,"tire wetness remains audible on exit")
	race.wash[0]=0.
	run(40,0.)
	var idle:float=p.engine.volume_db
	race.out_time[0]=1.
	run(25,0.)
	expect(p.engine.volume_db<idle-12. and p.wash_run.volume_db< -80.,"tow settles engine")
	race.out_time[0]=-.5
	run(32,31.)
	expect(absf(p.road.volume_db-dry)<.25 and p.engine.volume_db>idle,"recovery restores normal mix")
	for message in failures:printerr(message)
	print("Audio checks %d / %d" % [checks-failures.size(),checks])
	await create_timer(.16).timeout
	mixer.stop()
	await create_timer(.3).timeout
	mixer.free()
	quit(int(not failures.is_empty()))
