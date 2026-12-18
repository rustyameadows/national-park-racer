extends RefCounted
## Offline race observer. Only count misses if the driver had a free
## slot, crossed on the main road and could actually have taken a pin.
const Race:=preload("res://race.gd")
var _seen:=PackedInt32Array()
var _streak:=PackedInt32Array()
var attempts:=PackedInt32Array()
var misses:=PackedInt32Array()
var longest:=PackedInt32Array()
var player_rows:=[]
var occupied:=0

func _init()->void:
	for a in [_seen,_streak,attempts,misses,longest]:a.resize(Race.DRIVERS)

func observe(r:Race)->void:
	var kit:=r.items
	if not kit.enabled:return
	for i in Race.DRIVERS:
		if _seen[i]==kit.row[i]:continue
		_seen[i]=kit.row[i]
		var caught:=kit.caught[i]==r.time
		if not caught:
			if kit.held[i]>=0:
				if not i:occupied+=1
				continue
			if r.absent(i) or r.air_height[i]>=.85 or r.branch[i] or kit.aurora[i]>r.time or absf(r.lane[i])>4.85:continue
			misses[i]+=1
			_streak[i]+=1
			longest[i]=maxi(longest[i],_streak[i])
		else:_streak[i]=0
		attempts[i]+=1
		if not i:
			var field:=r.meters.duplicate()
			field.sort()
			player_rows.append([kit.row[0],r.rank,roundi(field[6]-r.meters[0]),kit.held[0],snappedf(r.clock,.01)])

func report()->Dictionary:
	return {"attempts":Array(attempts),"misses":Array(misses),"consecutive":Array(longest),
		"occupied_rows":occupied,"draws":player_rows}
