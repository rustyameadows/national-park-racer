extends RefCounted
## A little local journal per park. Counts are per kind and a single small
## rotation per area replaces an unbounded log of pickups or positions.
## The order of KINDS and the first three finds per park is save data.
const KINDS:=["hat","bottle","camera","glasses","pack","mug","compass","book","lantern","beanie","lunchbox","bear"]
const TITLES:=["Sun hat","Blue canteen","Red camera","Binoculars","Rain pack","Camp mug","Brass compass","Sketchbook","Camp lantern","Knit cap","Lunch tin","Teddy bear"]
const FIRST:={"JOTR":[0,1,2],"OLYM":[4,3,1],"YOSE":[2,0,3]}
const PATCH_NAMES:={
	"JOTR":["Desert sun","Rock garden","Joshua tree"],
	"OLYM":["Sword fern","Old growth","Raindrop"],
	"YOSE":["Half Dome","Meadow bloom","Merced River"]
}
const STORIES:=[
	["That hat has seen twelve summers!","Just in time for the sunny trail."],
	["They knew that dent in the lid.","A little hiker has a lucky bottle back."],
	["Their whole trip is on that roll!","They took a photo of us to say thanks."],
	["Now they can finish the bird count.","Grandpa made that leather strap."],
	["Dry socks, just when they needed them!","The trail mix was still inside."],
	["They saved you a seat by the fire.","Just in time for cocoa!"],
	["A gift from their first camping trip.","That needle still points true."],
	["The last page is a drawing of you!","So many tiny sketches of birds."],
	["Their campsite is glowing again.","Back in time for stories after dark."],
	["Their sister knit it by hand.","Two warm ears and a big smile."],
	["Lunch is back on the picnic table.","The note inside made their day."],
	["Someone can sleep easy tonight.","He’s been on every trip since 1992."]
]
const PERIOD:=12 # Both the site variant and the kind repeat after 12 picks.
const VERSION:=2
var code:String
var bag:=0
var pockets:=PackedInt64Array()
var recent:=PackedInt32Array()
var shelf:=PackedInt32Array()
var awards:=PackedInt64Array([0,0,0])
var turns:=PackedInt32Array() # negative while a find is resting out of play
var returned:=0
var bonuses:=0
var best:=0
var quiet:=false
var saved:=true
var ever_saved:=false
var migrated:=false

static func path(tag:String)->String:
	# Concurrent headless runs must not use the player's real file.
	var prefix:="test-%d-"%OS.get_process_id() if DisplayServer.get_name()=="headless" else ""
	return "user://"+prefix+"lost-"+tag+".cfg"

static func _number(value:Variant,limit:=999999999999)->int:
	if (value is int or value is float) and value>=0 and value<=limit:return int(value)
	return 0

static func read(tag:String)->Dictionary:
	var raw:Variant=""
	var flags:Variant=0
	if OS.has_feature("web"):
		var win:=JavaScriptBridge.get_interface("window")
		raw=win.parkJournal(tag)
		flags=win.parkFinds(tag)
	else:
		var file:=ConfigFile.new()
		if file.load(path(tag))==OK:
			raw=file.get_value("explore","journal","")
			flags=file.get_value("explore","finds",0)
	if raw is String and not raw.is_empty() and raw.length()<65536:
		var state:Variant=JSON.parse_string(raw)
		if state is Dictionary and state.get("version")==VERSION and state.get("pockets") is Array:
			return state
	return {"legacy":_number(flags,1023)}

static func collection(state:Dictionary)->int:
	if state.has("legacy"):
		var flags:int=state.legacy
		return ((flags>>6)|flags)&7
	var bits:=0
	var earned:Variant=state.get("awards")
	if earned is Array:
		for i in mini(earned.size(),3):
			if _number(earned[i]):bits|=1<<i
	return bits

func _history(data:Variant)->PackedInt32Array:
	var result:=PackedInt32Array()
	if data is Array:
		for value:Variant in data.slice(-3):
			if (value is float or value is int) and value>=0 and value<KINDS.size():result.append(int(value))
	return result

func open(tag:String,areas:int)->void:
	code=tag
	turns.resize(areas)
	pockets.resize(KINDS.size())
	var state:=read(tag)
	if state.has("legacy"):
		var flags:int=state.legacy
		var earned:=collection(state)
		quiet=bool(flags&512)
		for i in 3:
			var kind:int=FIRST[tag][i]
			if earned&(1<<i):
				awards[i]=1
				returned+=1
			if flags&(1<<i):shelf.append(kind)
			elif flags&(8<<i):stow(kind)
			else:continue
			if i<areas:turns[i]=-1
		ever_saved=flags!=0
		migrated=ever_saved
		return
	ever_saved=true
	returned=_number(state.get("returned"))
	bonuses=_number(state.get("bonuses"),returned)
	best=_number(state.get("best"),returned)
	quiet=state.get("quiet",false)==true
	for i in mini(state.pockets.size(),KINDS.size()):
		pockets[i]=_number(state.pockets[i])
		bag+=pockets[i]
	if bag:recent=_history(state.get("recent"))
	shelf=_history(state.get("shelf"))
	var earned:Variant=state.get("awards")
	if earned is Array:
		for i in mini(earned.size(),3):awards[i]=_number(earned[i])
	var rotations:Variant=state.get("turns")
	if rotations is Array:
		for i in mini(areas,rotations.size()):
			var value:Variant=rotations[i]
			if (value is int or value is float) and absf(value)<=PERIOD:turns[i]=int(value)

func keep()->void:
	ever_saved=true
	var raw:=JSON.stringify({"version":VERSION,"quiet":quiet,"returned":returned,"bonuses":bonuses,
		"best":best,"pockets":Array(pockets),"recent":Array(recent),"shelf":Array(shelf),
		"awards":Array(awards),"turns":Array(turns)})
	if OS.has_feature("web"):
		var win:=JavaScriptBridge.get_interface("window")
		saved=bool(win.parkKeepJournal(code,raw))
	else:
		var file:=ConfigFile.new()
		file.set_value("explore","journal",raw)
		saved=file.save(path(code))==OK

func stamps()->int:
	return returned+bonuses

func next_patch()->int:
	return 1 if stamps()==0 else 5-stamps()%5

func request()->int:
	# A different optional request each time one is filled. Any instance
	# of that kind works, wherever and whenever it was picked up.
	return (FIRST[code][0]+bonuses*5)%KINDS.size()

func requested()->bool:
	return pockets[request()]>0

func _remember(list:PackedInt32Array,kind:int)->void:
	if list.size()==3:list.remove_at(0)
	list.append(kind)

func stow(kind:int)->void:
	pockets[kind]+=1
	bag+=1
	_remember(recent,kind)

func deliver()->Dictionary:
	if not bag:return {}
	var old:=stamps()
	var bonus:=requested()
	if bonus:bonuses+=1
	returned+=bag
	best=maxi(bag,best)
	for kind in recent:_remember(shelf,kind)
	# First delivery, then each fifth stamp, forever. Fill any gaps in
	# a migrated patch set before sewing the next series.
	var n:=int(stamps()/5.)-int(old/5.)+int(old==0)
	var badge:=-1
	var before:=awards.duplicate()
	# Skip whole sets at once. Even an unusually large delivery should
	# never hold up a frame. Keep the last award for the animated card.
	if n>3:
		var sets:=int((n-1)/3.)
		for k in 3:awards[k]+=sets
	var remaining:=n if n<=3 else (n-1)%3+1
	for i in remaining:
		badge=0
		for k in range(1,3):
			if awards[k]<awards[badge]:badge=k
		awards[badge]+=1
	var designs:=PackedInt32Array()
	for k in 3:
		if awards[k]>before[k]:designs.append(k)
	var receipt:={"designs":designs,"count":bag,"bonus":bonus,"stamps":stamps()-old,"patch":badge,"earned":n,
		"kind":shelf[-1] if shelf.size() else 0}
	recent.clear()
	pockets.fill(0)
	bag=0
	return receipt
