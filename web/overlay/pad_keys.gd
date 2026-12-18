extends RefCounted
## Controller legends use the same physical glyphs as the HTML setup and
## remapper. The browser sends 18 private-use characters only on changes.
const PROMPTS:=preload("res://park-buttons.ttf")
const NAMES:=["a","b","x","y","lb","rb","lt","rt","map","menu","l3","r3","up","down","left","right","ls","rs"]
static var active:=false
static var labels:Dictionary={}

static func setup()->void:
	for font:FontFile in [preload("res://Lato-Black.ttf"),preload("res://Lato-HeavyItalic.ttf")]:
		if not font.fallbacks.has(PROMPTS):
			var extras:Array[Font]=font.fallbacks
			extras.push_front(PROMPTS)
			font.fallbacks=extras

static func change(symbols:String,using_pad:bool)->void:
	active=using_pad and symbols.length()==NAMES.size()
	if not active:return
	for i in NAMES.size():labels[NAMES[i]]=symbols[i]
	var boost:=PackedStringArray()
	for i in [6,7,3]:
		if symbols[i]!="–":boost.append(symbols[i])
	labels["boost"]=" ".join(boost)
	labels["short"]=boost[0] if boost.size()==1 else " ".join(boost.slice(0,2)) if boost.size()>1 else "Shift"
	# Unrecognized raw axes stay off until calibrated. Never suggest a
	# missing trigger for map travel or fast flight.
	labels["travel"]=labels.rt if labels.rt!="–" else "Right-click"
	labels["speed"]=labels.rt if labels.rt!="–" else "Shift"

static func hint(text:String)->String:
	return text.format(labels) if active else text
