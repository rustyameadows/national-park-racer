extends RefCounted
## Offline observer only. Keep the race and all control decisions independent
## of these samples. Measure actual rivals on the same branch by unwrapped distance, with
## enough hysteresis that door contact alone cannot count as a pass.
const Race:=preload("res://race.gd")
const LENGTH:=2.38
const SAMPLE:=.05
var order:=PackedInt32Array()
var wins:=PackedInt32Array()
var beside:=PackedFloat64Array()
var affected:=PackedFloat64Array()
var peak:=.0
var together:=.0
var fights:=0
var gained:=0
var lost:=0
var swaps:=0
var mechanical:=0
var clean:=0
var contested:=.0
var green:=.0
var nearby:=.0
var quiet:=.0
var longest_quiet:=.0
var sustained:=.0
var fifth:=.0
var top:=.0
var comparisons:=0
var faster:=0
var plain_pairs:=0
var plain_wins:=0
var speed_delta:=.0
var ai_samples:=0
var ai_flat:=0
var stages:=[0,0,0]
var rival_kick:=0
var rival_burst:=0
var rival_draft:=0
var rival_item:=0
var rival_plain:=0
var rival_gas:=.0
var rival_kicks:=0
var attacks:=PackedInt32Array([0,0,0,0,0])

func _init()->void:
	for a in [order,wins,beside,affected]:a.resize(Race.DRIVERS)

func _surge(r:Race,i:int)->bool:
	var kit:=r.items
	return (kit.boost_until[i]>r.time or kit.firefly[i]>r.time or kit.gust_until[i]>r.time
		or kit.kick_until[i]>r.time
		or kit.wake_until[i]>r.time or kit.aurora[i]>r.time)

func observe(r:Race)->void:
	var free:=not _surge(r,0)
	var player:=r.clock>4. and not r.absent(0) and r.speed[0]>9. and r.finish_at[0]==INF
	# Compare local traffic at terminal speed, excluding the player's
	# item, draft, boost, drift kick and recent hit windows. Include
	# attacking rivals in the first count, then isolate normal power.
	var flat:=false
	if player and r.gears[0].gear==4:
		fifth+=SAMPLE
		flat=free and r.time>affected[0] and r.gears[0].draft<.05 and r.speed[0]>=.98*r.Transmission.TOP*r.tune(0).x
		if flat:top+=SAMPLE
	var close:=false
	var pair:=false
	for i in Race.DRIVERS:
		if _surge(r,i) or r.items.stagger[i]>r.time or r.items.blown[i]>r.time or r.hit[i]>.36:
			affected[i]=r.time+1.3
		if i==0:continue
		if not player or r.absent(i) or r.branch[i]!=r.branch[0] or r.finish_at[i]!=INF or r.speed[i]<9.:
			order[i]=0
			beside[i]=.0
			continue
		var gap:=r.meters[i]-r.meters[0]
		var distance:=absf(gap)
		ai_samples+=1
		rival_gas+=r.pilots.throttle[i]
		var mode:=0
		if r.items.boost_until[i]>r.time:
			rival_burst+=1
			mode=1
		elif r.items.kick_until[i]>r.time:
			rival_kick+=1
			mode=2
		elif _surge(r,i):
			rival_item+=1
			mode=3
		elif r.gears[i].draft>.2:
			rival_draft+=1
			mode=4
		else:rival_plain+=1
		if r.time-r.items.kicked[i]<SAMPLE-.001:rival_kicks+=1
		if r.pilots.throttle[i]>=.98:ai_flat+=1
		if flat and distance<20.:
			comparisons+=1
			if r.speed[0]>r.speed[i]:faster+=1
			else:attacks[mode]+=1
			if r.time>affected[i] and r.gears[i].draft<.05:
				plain_pairs+=1
				speed_delta+=r.speed[0]-r.speed[i]
				if r.speed[0]>r.speed[i]:plain_wins+=1
		var side:=absf(r.lane[0]-r.lane[i])
		if distance<.33*r.speed[0]:close=true
		if distance<LENGTH and side<4.5:
			pair=true
			beside[i]+=SAMPLE
			if absf(beside[i]-.45)<.001:fights+=1
			peak=maxf(peak,beside[i])
		else:beside[i]=.0
		if distance<LENGTH:continue
		var now:=int(signf(gap))
		if order[i]*now<0:
			if now<0:
				gained+=1
				if free:mechanical+=1
				if maxf(affected[0],affected[i])<r.time:clean+=1
			else:lost+=1
			if wins[i]>0:swaps+=1
			wins[i]+=1
		order[i]=now
	if not player:return
	if pair:together+=SAMPLE
	if close:nearby+=SAMPLE
	quiet=.0 if close else quiet+SAMPLE
	longest_quiet=maxf(longest_quiet,quiet)
	if free:
		green+=SAMPLE
		if close:contested+=SAMPLE
	sustained+=SAMPLE

func report()->Dictionary:
	return {"racing_s":snappedf(sustained,.01),"alongside_s":snappedf(together,.01),
		"side_max_s":snappedf(peak,.01),"duels":fights,"passes":gained,"lost":lost,
		"repeat_passes":swaps,"unpowered_passes":mechanical,"clean_passes":clean,
		"close_s":snappedf(nearby,.01),"quiet_max_s":snappedf(longest_quiet,.01),
		"fifth_s":snappedf(fifth,.01),"top_s":snappedf(top,.01),"near_pairs":comparisons,
		"faster":faster,"plain_pairs":plain_pairs,"plain_wins":plain_wins,"pace_delta":snappedf(speed_delta,.01),
		"ai_samples":ai_samples,"ai_flat":ai_flat,"kicks":stages,
		"rival_pace":[rival_plain,rival_burst,rival_kick,rival_item,rival_draft],
		"rival_kicks":rival_kicks,"attacks":Array(attacks),"rival_gas":snappedf(rival_gas,.01),
		"unpowered_s":snappedf(green,.01),"unpowered_close_s":snappedf(contested,.01)}
