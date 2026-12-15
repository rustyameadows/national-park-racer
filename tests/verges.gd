extends SceneTree
## Guarantee that an opening seen by a player is the same one the tires
## can hit, on the correct side of the course and on every lap.
const V:=preload("res://verges.gd")
const Atlas:=preload("res://atlas/route.gd")
const Mojave:=preload("res://route.gd")
const Canyon:=preload("res://bryce/route.gd")
const Shoulder:=preload("res://roadside.gd")
var failed:=0
var count:=0

func _expect(ok:bool,detail:String)->void:
	count+=1
	if ok:return
	print("FAIL ",detail)
	failed+=1

func _init()->void:
	var totals:=[0,0,0,0,0,0]
	for park:Dictionary in preload("res://trip.gd").STOPS:
		var code:String=park.code
		var r:RefCounted
		if code=="JOTR":r=Mojave.new()
		elif code=="BRCA":r=Canyon.new()
		else:r=Atlas.new(code)
		var v:=V.new(r)
		_expect(v.code==code and v.sites.size()>=3,code+" index")
		v.survey(r)
		var water_rect:=Rect2()
		if code=="ROMO" or code=="LAVO":
			var shore:=preload("res://atlas/shore.gd").new()
			shore.build(r,ImageTexture.new())
			var lake:MeshInstance3D=shore.get_child(0)
			var bounds:=lake.mesh.get_aabb()
			var low:=lake.position+bounds.position
			water_rect=Rect2(low.x,low.z,bounds.size.x,bounds.size.z)
			shore.free()
		if code=="ROMO":_road(r,v)
		var previous:=.0
		for site:Array in v.sites:
			var a:float=site[0]
			var b:float=site[1]
			var side:float=site[2]
			var kind:int=site[3]
			var note:="%s %.0f..%.0f, kind %d "%[code,a,b,kind]
			totals[kind]+=1
			_spill(r,site,note)
			_expect(a>previous and b>a+24. and b<r.length-20.,note+"spacing")
			previous=b
			_expect(v.kind(a,side)==kind and v.kind(a-.001,side)==V.RAIL and v.kind(b,side)==V.RAIL,note+"boundaries")
			var width:=5.7
			for j in 13:
				var narrowed:=v.width(b-12.+j,side,5.7)
				_expect(narrowed<=width+.0001 and narrowed>=width-.18,note+"smooth exit")
				width=narrowed
			_expect(is_equal_approx(width,4.32),note+"exit width")
			for f:float in r.supplies():
				_expect(not v.clear(f*r.length,side,10.),note+"near supply "+str(f))
			for d in range(site[0],site[1],5):
				_expect(v.kind(d,side)==kind and v.kind(d,-side)==V.RAIL,note+"side")
				_expect(v.kind(d+r.length*2.+.01,side)==kind and v.kind(d-r.length+.01,side)==kind,note+"wrap")
				_expect(not r.in_fork(d),note+"in fork")
				var u:=v.profile(d,side*5.6)
				_expect(int(u.x)==kind,note+"mapped material")
				var high:=V.rise(d,6.2*side,u)
				_expect(absf(high)<.398,note+"probe clearance")
				if kind in [V.WATER,V.CLIFF]:
					var p:Vector3=r.point(d,side*7.9)
					_expect(v.floor_at(p)<(r.water-.68 if kind==V.WATER else p.y-3.25),note+"undercut")
					if kind==V.WATER:
						_expect(water_rect.has_point(Vector2(p.x,p.z)),note+"missing lake")
						_expect(p.y-r.water<2.9,note+"water too far below wheels")
	var total:=0
	for k in range(1,totals.size()):
		_expect(totals[k]>1,"variation "+str(k))
		total+=totals[k]
	print("Course edges ",total," across ",V.SITES.size()," courses (",totals,"). ",count-failed," / ",count," checks.")
	quit(1 if failed else 0)

# Sample the generated Bear Lake race mesh. It has both gravel/snow banks
# and open water, including a right bank opposite a protected lakeshore.
func _road(r:RefCounted,v:V)->void:
	var props:=Shoulder.new()
	props._route=r
	props._length=r.length
	props._chamfer_template()
	props._ground()
	for site:Array in v.sites:
		var d:float=(site[0]+site[1])*.5
		var side:float=site[2]
		var note:="Bear Lake %.1f "%d
		_expect(not props._needs_rail(d,side,props._left_exposure),note+"guard across opening")
		for lane:float in [4.1,5.2,5.8,6.15]:
			var p:Vector3=r.point(d,lane*side)
			var y:float=props.tread.support_height(p)
			_expect(is_finite(y),note+"no tire support")
			if lane>5.7:
				if site[3]==V.BANK:_expect(y>p.y+.075,note+"missing bank")
				if site[3]==V.WATER:_expect(y<p.y-.09,note+"missing lip")
	props.free()

# Off-axis manual entry with established lateral velocity, on lap two.
# Exercise the production solver for all locations, including recovery.
func _spill(r:RefCounted,site:Array,note:String)->void:
	var kart:=preload("res://race.gd").new(r)
	kart.time=36.
	kart.automatic=false
	kart.meters[0]=r.length+site[0]+7.
	var side:float=site[2]
	var kind:int=site[3]
	kart.speed[0]=17.
	kart.lateral[0]=side*4.8
	kart.lane[0]=side*4.66
	kart.turn_in[0]=side*5.
	for i in 24:
		kart.time+=kart.H
		kart._drive(0,1.,side,false)
		if kart.absent(0):break
	match kind:
		V.CLIFF,V.WATER:
			var cue:="drop" if kind==V.CLIFF else "splash"
			_expect(kart.absent(0) and cue in kart.events,note+"no "+cue)
			var station:=kart.meters[0]
			for tick in ceili(kart.TOW_TIME/kart.H):
				kart.time+=kart.H
				kart._drive(0,1.,.0,false)
			_expect(kart.meters[0]==station and kart.out_time[0]<.0,note+"retrieval advanced")
			_expect(absf(kart.lane[0])<3. and kart.rescues[0]==1,note+"poor re-entry")
		V.FORD:_expect("ford" in kart.events and not kart.absent(0),note+"untraversable ford")
		V.BANK:_expect("gravel" in kart.events and not kart.absent(0),note+"unresponsive bank")
		V.LOOSE:_expect(kart.loose[0]>.15 and not kart.absent(0),note+"unresponsive runoff")
