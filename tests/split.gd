extends SceneTree
## Both hands drive the live simulation. No second world or network clock.
const Race:=preload("res://race.gd")
const Track:=preload("res://tests/handling.gd").Track
const Pad:=preload("res://kart_controls.gd")
var checks:=0
var failures:=0

func check(ok:bool,note:String)->void:
	checks+=1
	if not ok:
		failures+=1
		if failures<=16:print("FAIL  ",note)

func pair(a:=0,b:=1,back:=false)->Race:
	var r:=Race.new(Track.new())
	r.pilots.driver=a
	r.automatic=false
	if back:r.back_row()
	check(r.add_player(b),"second driver joins")
	r.items.seed_draws(492)
	return r

func grid()->void:
	for first in 12:
		for second in 12:
			if first==second:continue
			for rear in [false,true]:
				var r:=pair(first,second,rear)
				var j:=r.partner.slot
				check(r.player(j)==r.partner and r.tune(j)==Race.TUNE[second],"player two tune")
				check(r.grid[j]==(10 if rear else 5) and r.grid[0]==(11 if rear else 4),"shared row")
				check(r.meters[j]==r.meters[0] and r.lane[j]==-r.lane[0],"fair start")
				check(not r.add_player(second),"no third player")
				for k in r.DRIVERS:check(r.grid.count(k)==1,"one kart per spot")
	var single:=Race.new(Track.new())
	check(not single.add_player(0) and not single.add_player(-1) and not single.add_player(12),"no duplicates or invalid racers")
	single.advance()
	check(not single.add_player(1),"no joining during play")

func controls()->void:
	for id in [-1,0,1,3]:
		var pad:=Pad.new()
		pad.bind_device(id)
		for device in [0,1,3]:
			var press:=InputEventJoypadButton.new()
			press.button_index=JOY_BUTTON_A
			press.device=device
			press.pressed=true
			check((pad.observe(press)>=0)==(device==id),"only the assigned controller can claim the seat")
			var axis:=InputEventJoypadMotion.new()
			axis.device=device
			axis.axis_value=1.
			pad.observe(axis)
			check(pad.pad==id or pad.pad==-1,"analog cannot reassign a seat")
	var r:=pair(9,3)
	var p:=r.partner
	var j:=p.slot
	while r.time<r.countdown-.1:r.advance()
	p.input(1.,.0,false,true)
	for n in 44:r.advance()
	check(r.items.boosts[j]==1 and r.items.boosts[0]==0,"late launch input for second only")
	check(r.speed[0]==0. and r.speed[j]>6.,"independent pedals")
	p.input(1.,.0,true)
	r.advance(1.,.0,false,true)
	check("hop" in p.cues and "hop" not in r.events and "boost" in r.events and "boost" not in p.cues,"separate feedback for a simultaneous hop and boost")
	check(r.hop_height[j]>0. and r.hop_height[0]==0.,"independent hop")
	check(r.items.boosts[0]==1 and r.items.boosts[j]==1,"no boost repeated")
	for n in 84:
		p.input(1.,.0)
		r.advance(1.)
	for n in 10:
		p.input(-1.,1.)
		r.advance(1.,-1.)
	check(r.lateral[0]<0. and r.lateral[j]>0. and r.brake[j]>r.brake[0],"opposing controls")
	check(not r.pilots._next[j] and not r.pilots._next[0],"no AI on manual karts")
	r._fall(j)
	check("drop" in p.cues and "drop" not in r.events,"tow cues stay with the driver")
	var before:=r.meters[0]
	for n in 90:
		p.input(1.,.0)
		r.advance(1.)
	check(r.meters[0]>before and r.out_time[j]<.0 and not r.absent(0),"a tow is local")

func supplies()->void:
	var r:=pair(2,7)
	var j:=r.partner.slot
	r.time=6.
	var kit:=r.items
	var target:float=kit.gates[0].d
	for i in [0,j]:
		r.meters[i]=target-.1
		r.speed[i]=26.
		r.lane[i]=1.16 if i else -1.16
	r.partner.input(1.,.0)
	r.advance(1.)
	check(kit.pickups[0]==1 and kit.pickups[j]==1,"two pins in the same row")
	kit.held[0]=kit.CANOPY
	kit.held[j]=kit.SUN
	kit.bank[j]=.0
	r.partner.input(1.,.0,false,false,true)
	r.advance(1.)
	check(kit.bank[j]>=2. and kit.held[j]==-1 and kit.held[0]==kit.CANOPY,"only the second item spent")
	r.advance(1.,.0,false,false,true)
	check(kit.canopy[0]>r.time and kit.canopy[j]<r.time,"only first player shielded")
	r=pair()
	j=r.partner.slot
	r.time=7.
	var prev:=r.meters.duplicate()
	for i in [0,j]:
		prev[i]=target-(.1 if i else .3)
		r.meters[i]=target+.1
		r.lane[i]=1.16
	r.items.collect(r,prev)
	check(r.items.pickups[j]==1 and r.items.pickups[0]==0,"first across gets the same pin")
	r.set_boosts(false)
	for n in 61:
		r.partner.input(1.,.0,true,true,true)
		r.advance(1.,.0,true,true,true)
	check(r.items.boosts[j]==0 and r.items.bank[j]==0. and r.items.held[j]==-1,"Driving only for both")

func finish()->void:
	for second_wins in [false,true]:
		var r:=pair(4,11)
		var j:=r.partner.slot
		var early:=j if second_wins else 0
		var late:=0 if second_wins else j
		r.time=122.
		for i in [0,j]:
			r.player(i).completed=2
			r.player(i).lap_start=80.
			r.meters[i]=3.*r.total-Race.NOSE-(.10 if i==early else 13.)
			r.next_mark[i]=24
			r.flags[i]=3
			r.speed[i]=24.
		r.partner.input(1.,.0)
		r.advance(1.)
		var crossing:=r.player(early).clock
		var distance:=r.meters[early]
		check(r.absent(early) and not r.finished() and not r.absent(late),"first finisher retires without ending race")
		for n in 90:
			if r.finished():break
			r.partner.input(1.,.0)
			r.advance(1.)
		check(r.finished() and r.player(late).clock>crossing,"both finish independently")
		check(r.player(early).clock==crossing and r.meters[early]==distance,"no post-finish movement")
		check(r.player(early).finish_rank==1 and r.player(late).finish_rank==2,"frozen order")
		# Both noses cross on one tick. The outside kart finishes first
		# even though the faster kart has moved farther when the tick ends.
		r=pair(4,11)
		r.time=122.
		for i in [0,j]:
			r.player(i).completed=2
			r.next_mark[i]=24
			r.flags[i]=3
			r.meters[i]=3.*r.total-Race.NOSE-(.02 if i==early else .19)
			r.speed[i]=9. if i==early else 38.
		r.partner.input(1.,.0)
		r.advance(1.)
		check(r.finished() and r.player(early).finish_rank==1 and r.player(late).finish_rank==2 and r.meters[late]>r.meters[early],"photo finish uses crossing times")

func _init()->void:
	grid()
	controls()
	supplies()
	finish()
	print("Split race   ",checks," checks   ",failures," failures")
	quit(int(failures>0))
