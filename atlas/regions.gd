extends RefCounted
# Sector names are fictional, indexed to eight intervals of estimated driving time.
const SECTORS:={
"ACAD":["Sand Beach","Granite steps","Headland","Breaker bend","East ledges","Spruce hollow","Beach approach","The overlook"],
"GRSM":["Fighting Creek","Oak passage","Amber hollow","Cabin country","Ridges","Rock run","Maple stretch","Creek return"],
"ROMO":["Bear Lake","North bank","The divide","Ice bend","Granite fall","Lodgepole row","Bear tracks","Lake return"],
"YOSE":["Cook’s Meadow","River grass","Valley floor","Pine corner","Granite sky","Waterfall view","Black oaks","Meadow return"],
"YELL":["Mud Volcano","Clay terrace","Bison flats","Lodgepole hill","Steam row","Mineral rim","Warm bend","The cauldron"],
"WHSA":["Dune Life","Gypsum shelf","Wind line","The basin","Ripple run","Soap tree bend","White crest","Dune return"],
"MORA":["Nisqually Vista","Paradise firs","The mountain","Glacier view","Subalpine bend","Lupine hill","Alpine grove","Timber line"],
"OLYM":["Hall of Mosses","Fern corridor","The canopy","Rain arch","The understory","Spruce bend","Root hollow","Green tunnel"],
"REDW":["Lady Bird Grove","Dawn cathedral","Log house","Ancient ridge","Coast redwoods","Tree fall","Giant stairs","Redwood return"],
"LAVO":["Reflection Lake","South bank","Cinder bend","Waterline","The woods","Lily Pond","Rim road","Crags view"],
"SUCR":["Lava Flow","Basalt shelf","Pinyon pass","Volcano view","Cinder bend","Basalt folds","Charcoal grade","Lava return"]}
# Lower soil, vegetation, exposed rock, ground multiplier, snow line in m.
const PAINT:={
"ACAD":[Color("8c6d58"),Color("5d802f"),Color("c08672"),Vector3(.96,1.06,1.15),1500.],
"GRSM":[Color("924929"),Color("96802e"),Color("897263"),Vector3(.91,.84,.73),2200.],
"ROMO":[Color("978556"),Color("87a63d"),Color("989099"),Vector3(.81,.82,.92),3570.],
"YOSE":[Color("c39751"),Color("93a747"),Color("bab0a7"),Vector3(.75,.85,1.00),2720.],
"YELL":[Color("e5c391"),Color("98a543"),Color("a7765e"),Vector3(1.08,1.09,1.),3180.],
"WHSA":[Color("f6e7d6"),Color("dad196"),Color("f3dfd6"),Vector3(1.18,1.51,1.99),2960.],
"MORA":[Color("977347"),Color("679144"),Color("85818b"),Vector3(.90,.97,1.06),2030.],
"OLYM":[Color("604526"),Color("729a28"),Color("696849"),Vector3(.62,.58,.5),1850.],
"REDW":[Color("83432b"),Color("749734"),Color("775341"),Vector3(.84,.68,.55),1600.],
"LAVO":[Color("b58351"),Color("869649"),Color("786456"),Vector3(.92,.94,.96),2600.],
"SUCR":[Color("534341"),Color("746e38"),Color("362c32"),Vector3(.57,.68,.89),3110.]}
