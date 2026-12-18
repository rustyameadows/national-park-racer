extends SceneTree
## Headless item draws using the live field rules. Test-only races use a
## known seed, while the normal race constructor always starts a new stream.
const Race:=preload("res://race.gd")
const Track:=preload("res://tests/handling.gd").Track
const Kit:=preload("res://items.gd")
const N:=12000
var checks:=0
var failures:=PackedStringArray()

func check(ok:bool,note:String)->void:
	checks+=1
	if not ok and note not in failures:failures.append(note)

func field(place:int,gap:float,seat:=0)->Race:
	var r:=Race.new(Track.new())
	r.automatic=false
	r.time=12.
	r.items.seed_draws(81332)
	# Sort by actual course progress. Include mixed branches and held
	# items so the draw cannot depend on who happened to take this row.
	for j in 12:
		var i:=(j+seat)%12
		r.meters[i]=250.+(gap+.5*(j-1) if j<place else -8.*j)
		r.branch[i]=j%2
		if j:r.items.held[i]=Kit.CANOPY
	r.meters[seat]=250.
	return r

func distribution(place:int,gap:float,bank:=0.,seat:=0,recent:=false)->PackedInt32Array:
	var counts:=PackedInt32Array()
	counts.resize(Kit.SOUNDS.size())
	var r:=field(place,gap,seat)
	r.items.bank[seat]=bank
	if recent:r.items.spent[seat]=r.time-2.
	for trial in N:
		# Independent first draws with no previous item or dry streak.
		r.items._last[seat]=-1
		r.items._dry[seat]=0
		var k:=r.items._draw(r,seat)
		check(k>=0 and k<counts.size(),"every draw gives one valid item")
		if k>=0 and k<counts.size():counts[k]+=1
	print("Place %d, gap %.1f, bank %.1f, seat %d  "%[place,gap,bank,seat],Array(counts))
	return counts

func odds()->void:
	var leader:=distribution(1,0.)
	var front:=distribution(3,12.)
	var middle:=distribution(6,65.)
	var close:=distribution(12,3.)
	var trailing:=distribution(12,45.)
	var far:=distribution(12,150.)
	var full:=distribution(6,65.,3.)
	var refilled:=distribution(6,65.,3.,0,true)
	var cpu:=distribution(12,150.,.0,9)
	for group in [leader,front,middle]:
		check(group[Kit.AURORA]==0,"first through sixth cannot draw Aurora")
	check(leader[Kit.STONE]==0 and leader[Kit.WEED]+leader[Kit.CANOPY]>.73*N,"first place mostly defends")
	check(leader[Kit.FIREFLY]+leader[Kit.SUN]<.15*N,"leader rarely gets straight-line power")
	check(middle[Kit.STONE]+middle[Kit.GUST]>.30*N,"midfield has passing tools")
	check(close[Kit.FIREFLY]>middle[Kit.FIREFLY] and close[Kit.WEED]<=.02*N,"trailing drivers get forward help")
	check(close[Kit.AURORA]<.04*N and trailing[Kit.AURORA]>.16*N and trailing[Kit.AURORA]<far[Kit.AURORA],"a close pack is different from losing touch")
	check(far[Kit.AURORA]>.53*N and far[Kit.AURORA]<.85*N,"deep recovery is favored but the first draw is still random")
	check(full[Kit.SUN]>0 and full[Kit.SUN]*3<middle[Kit.SUN],"full bank still allows a spare")
	check(refilled[Kit.SUN]>full[Kit.SUN]*3 and refilled[Kit.SUN]<middle[Kit.SUN],"a recent spender is more likely to get a spare")
	for k in cpu.size():
		check(absi(far[k]-cpu[k])<N*.025,"same rules in a CPU seat")

func streams()->void:
	var a:=field(4,9.)
	var b:=field(4,9.)
	var c:=field(4,9.)
	c.items.seed_draws(728)
	var different:=false
	var seen:={}
	var previous:=-1
	var older:=-1
	for j in 240:
		var got:=a.items._draw(a,0)
		seen[got]=true
		for i in range(1,1+j%12):b.items._draw(b,i)
		check(got==b.items._draw(b,0),"another kart cannot reroll my next item")
		if c.items._draw(c,0)!=got:different=true
		check(got!=previous or got!=older,"no three of one ordinary item in a row")
		older=previous
		previous=got
	check(seen.size()==6 and different,"fresh seed gives a different sequence and six ordinary possibilities")
	var seeds:={}
	for trial in 8:
		var live:=Race.new(Track.new())
		seeds[live.items._random[0].seed]=true
	check(seeds.size()>1,"new live races use fresh randomness")

func crossings()->void:
	for offset in 4:
		var r:=field(10,45.)
		var kit:=r.items
		var expected:=field(10,45.)
		r.meters[0]=249.8
		r.lane[0]=kit.COLUMNS[offset]
		var prev:=r.meters.duplicate()
		r.meters[0]=250.
		kit.collect(r,prev)
		check(r.power==expected.items._draw(expected,0),"the lane cannot determine a prize")
		check(kit.gates[offset].owner==0 and kit.pickups[0]==1,"one pin, one pickup")
		var collected:=r.power
		kit.activate(r,0)
		check(r.power==-1 and kit.kind[0]==collected,"immediate use during the flip")
	# No charge for an empty lane. If a second pin actually overlaps
	# the kart it is taken instead. A wide miss never slides to a far lane.
	for overlap in [false,true]:
		var r:=field(10,45.)
		var kit:=r.items
		var state:=kit._random[0].state
		r.lane[0]=-.19 if overlap else -1.13
		kit.gates[1].ready=r.time+Kit.RETURN
		var prev:=r.meters.duplicate()
		prev[0]-=.15
		kit.collect(r,prev)
		check((r.power>=0)==overlap and (kit.gates[2].owner==0)==overlap,"only a reachable live pin can be claimed")
		check((state!=kit._random[0].state)==overlap,"a missed item never consumes a draw")

func recovery()->void:
	var r:=field(12,125.)
	var kit:=r.items
	var misses:=0
	for j in 300:
		var id:=kit._draw(r,0)
		if id==Kit.AURORA:
			misses=0
			kit.held[0]=id
			kit.activate(r,0)
			r.time=kit.aurora[0]+.01
			check(kit.next_run[0]>r.time,"Aurora cooldown survives the run")
			for k in 6:check(kit._draw(r,0)!=Kit.AURORA,"cooldown prevents chaining")
			r.time=kit.next_run[0]
		else:misses+=1
		check(misses<3,"no prolonged dry spell far behind sixth")

func _init()->void:
	odds()
	streams()
	crossings()
	recovery()
	for message in failures:printerr("FAIL  ",message)
	print("Mystery items  %d checks  %d distinct failures"%[checks,failures.size()])
	quit(int(not failures.is_empty()))
