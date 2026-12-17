extends RefCounted
## Sewn circles in journal coordinates. No platform emoji or downloaded art.
const INK:=Color("102f36")
const GOLD:=Color("ffbb44")
const MILK:=Color("fff3d4")
const JADE:=Color("47bca2")
const PINE:=Color("174d47")
const TANGERINE:=Color("f7763c")
var u:Control
var c:Vector2
var r:float

func _p(x:float,y:float)->Vector2:
	return c+Vector2(x,y)*r

func _line(points:Array,color:Color,width:float)->void:
	var v:=PackedVector2Array()
	for i in range(0,points.size(),2):v.append(_p(points[i],points[i+1]))
	u.draw_polyline(v,color,maxf(.7,width*r),true)

func _cut(points:Array,color:Color)->void:
	var v:=PackedVector2Array()
	for i in range(0,points.size(),2):v.append(_p(points[i],points[i+1]))
	u.draw_colored_polygon(v,color)

func _spot(x:float,y:float,rad:float,color:Color)->void:
	u.draw_circle(_p(x,y),rad*r,color,true,-1.,true)

func _arc(x:float,y:float,rad:float,a:float,b:float,color:Color,w:float)->void:
	u.draw_arc(_p(x,y),rad*r,a,b,36,color,maxf(.75,w*r),true)

func _tree(x:float,y:float,h:float,color:Color)->void:
	_cut([x,y-h,x-.29*h,y-.35*h,x-.14*h,y-.35*h,x-.34*h,y,x+.34*h,y,x+.15*h,y-.35*h,x+.25*h,y-.35*h],color)

func patch(center:Vector2,radius:float,code:String,i:int)->void:
	c=center
	r=radius
	var josh:=code=="JOTR"
	var hoh:=code=="OLYM"
	var edge:Color=([GOLD,Color("ff8848"),Color("ffce70")] if josh else [JADE,Color("94c86b"),Color("49c0d2")] if hoh else [Color("70c8ed"),Color("ffa56c"),Color("a4d8bd")])[i]
	_spot(.0,.064,1.,Color("081e27b0"))
	_spot(.0,.0,1.,INK)
	_spot(.0,.0,.956,edge)
	_spot(.0,.0,.83,INK)
	_spot(.0,.0,.766,Color("ffd488") if josh else Color("bee4bc") if hoh else Color("8edaea"))
	if josh:
		_spot(-.236,-.356,.252,Color("fa6037"))
		_cut([-.744,.082,-.496,-.185,-.28,-.214,-.16,-.09,.13,-.148,.327,-.39,.523,-.345,.73,.153,.39,.436,-.539,.403],Color("ce6336"))
		_cut([-.675,.293,-.36,.035,.113,.162,.528,-.058,.73,.173,.433,.518,-.444,.558],Color("873b29"))
		if i==1:
			for sample in [[-.31,.264,.244],[.006,.075,.287],[.365,.312,.233]]:
				_spot(sample[0],sample[1],sample[2],Color("ffab5c"))
				_arc(sample[0],sample[1],sample[2]*.87,3.36,5.19,MILK,.053)
		if i==2:
			_line([-.046,.568,.021,.074,-.042,-.442],INK,.116)
			_line([.029,.175,.313,-.017,.368,-.335],INK,.083)
			_line([.03,.054,-.288,-.102,-.352,-.27],INK,.076)
			for t in [[-.04,-.465],[.384,-.357],[-.358,-.276]]:
				for j in 5:
					var a:=j*TAU/5.
					_line([t[0],t[1],t[0]+sin(a)*.172,t[1]-cos(a)*.163],PINE,.073)
		if i==0:
			for j in 9:
				var a:=j*TAU/9.
				_line([-.236+.304*sin(a),-.356-.304*cos(a),-.236+.384*sin(a),-.356-.384*cos(a)],MILK,.046)
	elif hoh:
		_spot(.257,-.316,.206,Color("fff0b6"))
		for j in 7:
			_tree((j-3)*.171,.272,.518+.195*cos(j*3.),Color("589e7a"))
		if i==1:
			_tree(.27,.428,.97,PINE)
			_tree(-.206,.44,1.1,INK)
			_tree(-.469,.417,.664,PINE)
		elif i==0:
			# A curved midrib with paired tapering sword-fern fronds.
			_arc(.0,.0,.59,.0,TAU,Color("c4e6b1"),.118)
			_spot(.0,.0,.571,Color("c4e6b1"))
			_line([-.34,.56,-.217,.253,.0,-.065,.194,-.307,.369,-.556],PINE,.057)
			for j in 5:
				var s:=j*.184
				var x:=-.214+s*.653
				var y:=.259-s
				var h:=.25-j*.026
				_cut([x,y,x-h*.84,y-h*.4,x-h*.941,y-h*1.48,x-.026,y-h*.533],PINE)
				_cut([x,y,x+h*.55,y+h*.17,x+h*1.544,y-h*.469,x+h*.712,y-h*.442],INK)
		else:
			_cut([-.03,-.626,-.366,.024,.32,.028],INK)
			_spot(-.021,.137,.366,INK)
			_spot(-.016,.131,.273,JADE)
			_arc(.0,.152,.213,1.79,3.,MILK,.052)
	else:
		_spot(-.39,-.365,.138,Color("fff2bd"))
		# The abrupt northwest face and long curving shoulder of Half Dome.
		_cut([-.734,.104,-.56,-.055,-.37,.002,-.24,-.144,-.204,-.481,-.092,-.534,.053,-.539,.223,-.483,.389,-.322,.511,-.1,.728,.12,.327,.457,-.385,.5],Color("43617b"))
		_cut([-.203,-.48,-.084,-.528,.072,-.532,.219,-.477,.395,-.301,.514,-.113,.615,.0,.393,-.007,.221,-.121,.046,-.4],MILK)
		_cut([-.171,-.393,-.101,-.47,-.078,-.132,-.185,.0],Color("8398a9"))
		_cut([-.026,-.427,.073,-.318,.105,-.055,.03,.018],Color("67829d"))
		_cut([-.709,.139,-.387,.042,.018,.221,.481,.006,.695,.165,.363,.492,-.46,.449],PINE)
		_tree(.455,.388,.543,PINE)
		_tree(-.495,.394,.43,INK)
		if i==1:
			for j in 5:
				var a:=TAU*j/5.
				_spot(.276*sin(a),.105-.276*cos(a),.19,MILK)
			_spot(.0,.105,.162,TANGERINE)
			_spot(.0,.105,.092,GOLD)
		elif i==2:
			_cut([-.636,.164,.674,.163,.438,.514,.129,.672,-.259,.59,-.423,.478],PINE)
			_line([-.103,.169,.312,.274,-.202,.458,.202,.582],MILK,.087)
	_arc(.0,.0,.627,.55,2.59,INK,.187)
	_arc(.0,.0,.77,.0,TAU,INK,.063)
	for j in (36 if r>31. else 24):
		var a:=j*TAU/(36 if r>31. else 24)
		_line([.854*cos(a),.854*sin(a),.932*cos(a+.044),.932*sin(a+.044)],MILK,.029)

func icon(kind:String,center:Vector2,radius:float,ink:=INK,accent:=GOLD)->void:
	c=center
	r=radius
	match kind:
		"radio":
			_line([-.45,-.184,-.55,-.924],ink,.13)
			_line([-.51,-.342,-.51,-.504,-.118,-.504,-.118,-.342],ink,.1)
			_cut([-.644,-.36,.289,-.36,.389,-.257,.389,.772,.27,.858,-.61,.858,-.698,.77,-.698,-.263],ink)
			_line([-.52,-.088,.208,-.088],accent,.118)
			_spot(.096,.184,.115,accent)
			for j in 3:_line([-.483,.31+j*.137,-.094,.31+j*.137],accent,.06)
			for j in 2:_arc(.191,-.375,.35+j*.282,-1.482,.03,ink,.095)
		"station":
			_cut([-.9,-.25,.0,-.855,.90,-.25,.80,-.086,.0,-.61,-.80,-.086],ink)
			_cut([-.667,-.131,.0,-.506,.667,-.131,.667,.631,-.667,.631],ink)
			_line([-.416,.061,.416,.061],accent,.341)
			_line([-.495,.352,.495,.352],accent,.092)
		"hat":
			_cut([-.56,.0,-.391,-.534,-.147,-.599,.103,-.505,.393,-.534,.542,.03,.933,.155,.861,.353,.33,.461,-.441,.441,-.918,.287,-.925,.117],ink)
			_line([-.487,-.067,.0,.027,.469,-.067],accent,.125)
		"camera":
			_cut([-.806,-.462,-.323,-.462,-.202,-.674,.245,-.674,.34,-.461,.809,-.461,.809,.536,-.806,.536],ink)
			_spot(.0,.028,.374,accent)
			_spot(.0,.028,.246,ink)
			_spot(.553,-.234,.075,accent)
		"bottle":
			_cut([-.218,-.449,-.226,-.78,.226,-.78,.226,-.449,.43,-.246,.442,.637,.351,.739,-.36,.739,-.442,.636,-.442,-.235],ink)
			_line([-.31,.166,.301,.166],accent,.25)
			_arc(.255,-.471,.261,-PI*.5,.916,ink,.124)
		"pack":
			_arc(.0,-.43,.31,PI,TAU,ink,.13)
			_cut([-.584,-.314,-.396,-.531,.402,-.531,.58,-.314,.58,.613,.439,.727,-.444,.727,-.584,.613],ink)
			_line([-.42,.119,.42,.119],accent,.119)
			for s:float in [-1.,1.]:
				_line([.305*s,-.259,.305*s,.323],accent,.101)
				_line([.69*s,.023,.69*s,.578],ink,.093)
		"glasses":
			for s:float in [-1.,1.]:
				_line([s*.284,-.549,s*.469,.369],ink,.518)
				_spot(s*.42,.292,.424,ink)
				_spot(s*.42,.292,.253,accent)
			_line([-.32,-.126,.32,-.126],ink,.283)
		"mug":
			_cut([-.771,-.46,.326,-.46,.326,.482,.21,.587,-.642,.587,-.771,.442],ink)
			_arc(.368,-.016,.333,-PI*.5,PI*.5,ink,.169)
			_line([-.764,-.31,.322,-.31],accent,.097)
			_spot(-.217,.123,.205,accent)
		"compass":
			_arc(.0,-.698,.156,.0,TAU,ink,.092)
			_spot(.0,.069,.692,ink)
			_spot(.0,.069,.537,accent)
			_cut([.269,-.35,.125,.151,-.265,.484,-.115,-.017],ink)
		"book":
			_cut([-.55,-.727,.582,-.727,.582,.727,-.55,.727],ink)
			_line([.352,-.707,.352,.703],accent,.112)
			_line([-.251,-.258,.182,-.258],accent,.131)
			for i in 4:_line([-.733,-.487+i*.318,-.39,-.487+i*.318],ink,.108)
		"lantern":
			_arc(.0,-.322,.433,PI,TAU,ink,.116)
			_cut([-.59,-.211,-.268,-.47,.268,-.47,.59,-.211,.427,-.16,.427,.402,.582,.699,-.582,.699,-.427,.402,-.427,-.16],ink)
			_line([.0,-.127,.0,.322],accent,.563)
			_cut([.0,-.046,.137,.201,.0,.255,-.132,.188],ink)
		"beanie":
			_spot(.0,-.583,.223,ink)
			_arc(.0,.203,.344,PI,TAU,ink,.57)
			_line([-.737,.468,.737,.468],ink,.345)
			_line([-.654,.229,.654,.229],accent,.077)
		"lunchbox":
			_line([-.31,-.338,-.31,-.668,.31,-.668,.31,-.338],ink,.143)
			_cut([-.783,-.382,.783,-.382,.783,.592,-.783,.592],ink)
			_line([-.75,-.012,.75,-.012],accent,.109)
			for s:float in [-1.,1.]:_line([s*.434,-.138,s*.434,.142],accent,.141)
		"bear":
			_spot(.0,.042,.663,ink)
			for s:float in [-1.,1.]:
				_spot(s*.497,-.425,.281,ink)
				_spot(s*.251,-.084,.084,accent)
			_spot(.0,.213,.246,accent)
			_spot(.0,.143,.093,ink)
		"check":
			_line([-.68,.03,-.24,.449,.678,-.553],ink,.255)
		"star":
			_cut([.0,-.929,.242,-.234,.841,.0,.232,.213,.0,.892,-.254,.229,-.843,.0,-.262,-.256],ink)
