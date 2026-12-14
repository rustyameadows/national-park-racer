extends SceneTree
func _init():
	var route=load("res://route.gd").new()
	for mode in ["normal","no_momentum","gust","quiet"]:
		var race=load("res://race.gd").new(route)
		race.automatic=false
		race.time=20.7 if mode!="quiet" else 23.48
		race.meters[0]=race.branches[1]-5
		race.lane[0]=-2.2 if mode!="normal" else 2.2
		race.reserve=2 if mode!="no_momentum" else 0
		race.speed[0]=29.
		var prev=route.point(race.meters[0],race.lane[0])
		var step=0.
		for i in 460:
			var steer=clamp(-race.lane[0]*.37,-1.,1.) if i>32 else 0.
			race.advance(1.,steer,false,i==0,false)
			var v=route.track(race.meters[0],race.branch[0],race.lane[0])
			step=maxf(step,v.distance_to(prev))
			prev=v
		print(mode," jumps ",race.jump_count," maximum tick displacement ",step)
		if race.jump_count!=int(mode=="gust") or step>1.41:
			quit(1)
			return
	var test=load("res://race.gd").new(route)
	test.automatic=false
	test.time=13.4
	test.meters[0]=test.branches[0]-3.
	test.lane[0]=-1.79
	test.speed[0]=26.
	for i in 500:test.advance(1.,0.,false,false,false)
	print("Manual sand route ",test.sand_count," position ",test.meters[0]," branch ",test.branch[0])
	quit(int(test.sand_count!=1 or test.branch[0]!=0))
