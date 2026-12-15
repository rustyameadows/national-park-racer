extends "res://camp_fixtures.gd"
## One fixed travel object per driver. Only the underlying steering geometry,
## speed and collision envelope are shared. All longitudinal dimensions are
## relative to the two physical axles at -.78 and +.748.
const NUMBERS:=["07","2","3","4","5","6","8","9","1","10","11","12"]

func vehicle()->void:
	# Chassis brackets carry both shock eyes and the lower wishbone anchors.
	for z:float in [.748,-.78]:
		var y:=.334 if z>0. else .297
		for s:float in SIDES:
			_box(Vector3(.311*s,y-.068,z),Vector3(.046,.061,.193),IRON,METAL)
			for d:float in SIDES:
				_rod(Vector3(.314*s,y-.091,z+.164*d),Vector3(.314*s,y+.096,z+.164*d),.025,IRON)
				if close:_peg(Vector3(.315*s,y-.091,z+.164*d),X*s,.025,.038,BRASS)
	# The handwheel column passes through this ferrule below its boot.
	# Extend it to both actual steering pivots on the chassis.
	var socket:Vector3=c.DRIVER_SEAT+c.GRIP-c.STEERING_AXIS*.616
	_rod(socket,socket-c.STEERING_AXIS*.101,.051,BRASS)
	_rod(socket,socket+c.STEERING_AXIS*.023,.054,IRON)
	for s:float in SIDES:
		_rod(socket-c.STEERING_AXIS*.065,Vector3(s*.319,.299,-.794),.027,IRON)
		# Small racers need raised pedal blocks. Rio's sit higher so both
		# feet can keep time on separate treadles under the snare.
		if id in [Cast.PIP,Cast.VEGA,Cast.RIFF,Cast.SCOUT,Cast.RIO]:
			var height:=.492 if id==Cast.RIO else .436
			var z:=-.314 if id==Cast.RIO else -.275
			var pedal:=Vector3(.272*s,height,z)
			var angle:=Basis(X,.121)
			_rod(pedal-Y*.021,pedal-Y*(height-.34)+Z*.053,.027,BRASS)
			_box(pedal-Y*.024,Vector3(.077,.021,.099),HICKORY,TIMBER,.012,angle)
			_box(pedal,Vector3(.079,.009,.099),IRON,METAL,.008,angle)
			if close:
				for i in range(-2,3):
					var step:=pedal+angle*Vector3(0.,.01,.035*i)
					_rod(step-X*.066,step+X*.066,.005,ALUMINUM)
	match id:
		Cast.MAPLE:_camp_pack()
		Cast.JUNE:_luggage()
		Cast.GUS:_service_truck()
		Cast.PIP:_canoe()
		Cast.VEGA:_star_chest()
		Cast.DASH:_streamliner()
		Cast.FERN:_bellows()
		Cast.RIFF:_cooler()
		Cast.MICA:_picnic_buggy()
		Cast.KIP:_chairlift()
		Cast.SCOUT:_survey_desk()
		Cast.RIO:_orchestra()
	# A common leather-edged number tag identifies all karts from chase height.
	var z:float=[1.104,1.112,1.137,1.15,1.078,1.046,1.075,1.105,1.121,1.09,1.078,1.113][id]
	var y:float=[.378,.396,.46,.476,.389,.453,.428,.397,.45,.415,.403,.605][id]
	if id!=Cast.RIO:
		_box(Vector3(0.,y,z-.035),Vector3(.398,.081,.064),[OAK,BELT,ALUMINUM,OAK,RUSSET,"e0c699","c59660",OAK,"96b65e",OAK,OAK,HICKORY][id],CROSSCUT if id in [0,3,4,7,9,10] else ENAMEL,.023)
		for s:float in SIDES:
			_rear_lamp(Vector3(.323*s,y,z+.028),.049)
			_rod(Vector3(.282*s,.306,.838),Vector3(.282*s,y,z-.011),.024,IRON)
		_plate(Vector3(0.,y,z+.041),NUMBERS[id])

func _squab(p:Vector3,h:Vector3,dye:String,lean:=.079)->void:
	# Tufted pads make a backrest between the luggage and the seat pan.
	var face:=Basis(X,lean)
	_box(p,h,_grain(dye,.741),HIDE,minf(.044,h.z*.705),face)
	if close:
		for j in 5:
			var pad:=p+face*Vector3(h.x*.373*(j-2),0.,-h.z*.838)
			var shape:=Vector3(.195*h.x,.932*h.y,.414*h.z)
			_box(pad,shape,dye,HIDE,minf(.026,shape.z*.86),face)
		for s:float in SIDES:
			var line:=p+face*Vector3(h.x*s,0.,0.)
			_seam(line-face.y*.717*h.y,line+face.y*.717*h.y,"d6a672",.002,.023)

func _camp_pack()->void:
	_deck(.424,-1.196,1.064,OAK)
	_box(Vector3(0.,.336,-1.191),Vector3(.519,.054,.051),HICKORY,CROSSCUT)
	_box(Vector3(0.,.413,.716),Vector3(.359,.045,.227),HICKORY,CROSSCUT)
	var p:=Vector3(0.,.865,.726)
	_pack(p,Vector3(.381,.417,.241),"bf6033","824320")
	_squab(Vector3(0.,.691,.437),Vector3(.313,.235,.063),"974922")
	_roll(Vector3(0.,1.307,.716),.429,.121,"568475","b5793d")
	_pole(Vector3(.344,.562,.888),Vector3(.545,1.695,.953),"d04024",.329)
	for s:float in SIDES:
		_beam(Vector3(.386*s,.418,.117),Vector3(.368*s,1.248,.698),.026,.016,"d59545",HIDE,X)
		_peg(Vector3(.383*s,.522,.213),X*s,.021,.025,BRASS)
		var h:=Vector3(.424*s,.493,.097)
		_box(h,Vector3(.085,.112,.191),OAK,HIDE,.028)
		_box(h+Y*.043,Vector3(.102,.081,.196),"be713c",HIDE,.029)
		if close:
			var direction:=STARBOARD if s>0 else PORT
			_mountain(h+Vector3(.106*s,.055,.018),.046,direction*Basis(Z,.141))
			_wire([h+Vector3(.019,.106,-.065),h+Vector3(.019,.149,-.049),h+Vector3(.019,.149,.049),h+Vector3(.019,.106,.065)],.011,BELT,HIDE,X)
			_seam(h+Vector3(.104*s,-.014,-.144),h+Vector3(.104*s,-.014,.144),IVORY,.0018)
		for j:float in SIDES:
			var a:=h+Z*.105*j
			_box(a+X*.061*s,Vector3(.053,.111,.022),BELT,HIDE,.012)
			_buckle(a+X*.121*s,.024,STARBOARD if s>0 else PORT)
	# A folded canvas hood over two ash bows, with leather binding.
	for layer in [0,1]:
		c._grid(14,16,func(u:float,v:float):
			var t:=PI*(v*.955+.022)
			var x:float=(u*2.-1.)*(1.-layer*2.)
			return Vector3(x*.31,.378+(.351-.024*layer)*sin(t)-.022*(1.-x*x),-.88+(.316-.021*layer)*cos(t)),LINEN if layer==0 else "b99463",TWILL,false)
	for s:float in SIDES:
		for i in [0,1]:
			var x:=s*(.177 if i==0 else .307)
			var path:=PackedVector3Array()
			for k in 19:
				var t:=PI*k/18.
				path.append(Vector3(x,.385+(.346+.007*i)*sin(t),-.88+.319*cos(t)))
			_wire(path,.022 if not i else .012,BELT if not i else IVORY,HIDE if not i else TWILL,X)
		_box(Vector3(s*.178,.393,-1.208),Vector3(.034,.042,.023),BRASS,METAL)
		# Loose inset canvas end panels keep the column and tie rod recessed.
		c._grid(16,5,func(u:float,v:float):
			var t:=PI*(u if s>0. else 1.-u)
			return Vector3(s*(.292-.014*sin(PI*v)),.386+.344*v*sin(t),-.88+.314*cos(t)),"d4ba8d",TWILL,false)
		_rod(Vector3(s*.306,.397,-1.19),Vector3(s*.306,.397,-.575),.012,BELT,HIDE)
		_rod(Vector3(.409*s,.354,-1.198),Vector3(.396*s,.477,-1.121),.023,BRASS)
		_headlight(Vector3(.391*s,.483,-1.13),.083,FRONT,IRON)
	_mountain(Vector3(0.,.646,-1.094),.081,Basis(-X,Y*.731+Z*.682,Y*.682-Z*.731))
	for j in 5:
		_box(Vector3(0.,.31+j*.016,-1.247),Vector3(.094,.004,.004),GOLD,METAL,.003)

func _luggage()->void:
	_box(Vector3(0.,.357,-.045),Vector3(.429,.105,1.137),BELT,HIDE,.049)
	_valise(Vector3(0.,.478,-.942),Vector3(.437,.159,.286),"b56a3f","713d26",FRONT)
	_valise(Vector3(0.,.83,.718),Vector3(.394,.37,.201),"824632","502919")
	_squab(Vector3(0.,.681,.421),Vector3(.293,.237,.118),"9e3c23")
	for s:float in SIDES:
		_box(Vector3(s*.394,.509,-.008),Vector3(.049,.132,.926),"ad6438",HIDE,.034)
		_box(Vector3(s*.393,.602,-.015),Vector3(.061,.028,.866),"d28952",HIDE,.021)
		_box(Vector3(.255*s,.827,.719),Vector3(.028,.388,.218),"c6844b",HIDE,.021)
		if close:
			_seam(Vector3(.445*s,.537,-.556),Vector3(.445*s,.537,.598),"dbad77",.0021,.034)
			_seam(Vector3(.255*s,.859,.939),Vector3(.255*s,1.17,.939),"f1c38b",.0022,.031)
			_wire([Vector3(.445*s,.503,-.412),Vector3(.466*s,.511,-.381),Vector3(.466*s,.518,-.295),Vector3(.445*s,.525,-.256)],.008,GOLD,METAL,X)
		_buckle(Vector3(.255*s,.832,.943))
		_mountain(Vector3(.448*s,.466,-.17),.093,STARBOARD if s>0 else PORT)
	_pole(Vector3(-.392,.592,.775),Vector3(-.527,1.42,.95),"e6ba7a",.338,-1.)
	_mountain(Vector3(.059,.631,.928),.102,Basis(Z,-.177))
	_mountain(Vector3(-.14,1.03,.923),.067,Basis(Z,.148))
	# The open guide has a bound spine and pages curling toward the dashboard.
	for s:float in SIDES:
		var b:=Basis(X,-.115)*Basis(Z,s*.165)
		var p:=Vector3(.181*s,.696,-.885)
		_box(p,Vector3(.185,.015,.293),"983522",HIDE,.01,b)
		_box(p+b.y*.035,Vector3(.179,.021,.283),IVORY,TWILL,.014,b)
		_box(p+b.y*.056,Vector3(.168,.006,.258),"ebc883",HIDE,.004,b)
		_mountain(p+b.y*.066,.088,b*TOP*Basis(Z,.26*s))
		if close:
			for j in 4:
				var row:=p+b.y*.064+b.z*(.116+.027*j)
				_rod(row-b.x*.119,row+b.x*(.1-.017*(j%2)),.0028,BELT,HIDE)
			var crayon:=Vector3(.38+.052*s,.855,-.233)
			_rod(crayon,crayon+Y*.035,.021,IVORY,ENAMEL)
			_rod(crayon+Y*.035,crayon+Y*.068,.021,CHILI if s<0 else INK,ENAMEL,.013)
		_rod(Vector3(.349,.551,-.288),Vector3(.38+.052*s,.855,-.233),.019,CHILI if s<0 else INK)
	var a:=Vector3(-.435,.611,.337)
	_rod(a,a+Y*.167,.085,"6daba9",ENAMEL)
	_ball(a+Y*.152,Vector3(.085,.073,.085),"78b9b6",ENAMEL)
	_peg(a+Y*.21,Y,.038,.039,ALUMINUM)
	_rod(a+Y*.03,a+Y*.066,.087,BELT,HIDE)
	_buckle(a+Y*.048-X*.091,.024,PORT)
	_wire([Vector3(-.146,1.202,.738),Vector3(-.104,1.264,.721),Vector3(.104,1.264,.721),Vector3(.146,1.202,.738)],.016,HICKORY,HIDE)
	_box(Vector3(0.,.651,-.894),Vector3(.019,.021,.244),"9a4d2b",HIDE,.013)
	_mountain(Vector3(.061,.432,-1.237),.047,FRONT*Basis(Z,.029))
	_rod(Vector3(-.372,1.143,.66),a+Y*.088,.013,BELT,HIDE)

func _service_truck()->void:
	var paint:="e8a15e"
	_deck(.419,-1.125,1.101,HICKORY)
	_box(Vector3(0.,.504,-.922),Vector3(.425,.216,.332),paint,ENAMEL,.114)
	_box(Vector3(0.,.67,-.902),Vector3(.311,.082,.323),"f5b96f",ENAMEL,.057)
	_box(Vector3(0.,.508,-1.214),Vector3(.249,.146,.057),"b27341",METAL,.036)
	_box(Vector3(0.,.502,-1.246),Vector3(.224,.129,.042),INK,HIDE,.029)
	for j in range(-4,5):
		_rod(Vector3(.048*j,.397,-1.288),Vector3(.048*j,.61,-1.288),.008,ALUMINUM)
	_box(Vector3(0.,.734,-1.07),Vector3(.207,.014,.03),ALUMINUM,METAL)
	_rod(Vector3(0.,.75,-1.209),Vector3(0.,.75,-.584),.009,ALUMINUM)
	_box(Vector3(0.,.291,-1.27),Vector3(.543,.059,.068),ALUMINUM,METAL,.027)
	_rod(Vector3(-.202,.421,-1.341),Vector3(.202,.421,-1.341),.035,IRON)
	for j in range(-7,8):
		var x:=.019*j
		_wire([Vector3(x,.253,-1.307),Vector3(x,.307,-1.371),Vector3(x,.538,-1.372),Vector3(x,.585,-1.292)],.011,"e0bf84",TWILL,X)
	for s:float in SIDES:
		_headlight(Vector3(.322*s,.553,-1.257),.091,FRONT,ALUMINUM)
		_peg(Vector3(.346*s,.417,-1.243),-Z,.039,.022,BRASS)
		_peg(Vector3(.346*s,.417,-1.264),-Z,.028,.006,"ff8822",ENAMEL)
		_peg(Vector3(.404*s,.292,-1.338),-Z,.02,.012,IRON)
		_rod(Vector3(.31*s,.682,-.857),Vector3(.433*s,.799,-.85),.008,IRON)
		_ball(Vector3(.428*s,.799,-.85),Vector3(.053,.043,.018),ALUMINUM)
		_wire([Vector3(.364*s,.441,-.644),Vector3(.488*s,.298,-.423),Vector3(.502*s,.289,.311),Vector3(.472*s,.511,.577)],.031,"b48764",METAL,X)
		_box(Vector3(s*.45,.567,.739),Vector3(.046,.167,.336),paint,ENAMEL,.035)
		for j in 2:
			_box(Vector3(s*.441,.693+j*.09,.765),Vector3(.025,.041,.305),OAK,TIMBER)
		_rod(Vector3(s*.446,.488,1.02),Vector3(s*.446,.883,1.02),.024,HICKORY,TIMBER)
	for j in 2:_box(Vector3(0.,.572+j*.125,1.054),Vector3(.452,.057,.028),OAK if j else "ba7844",CROSSCUT)
	_box(Vector3(0.,.449,.704),Vector3(.414,.104,.284),HICKORY,TIMBER)
	_pack(Vector3(0.,.903,.68),Vector3(.329,.356,.219),"293448","76492f")
	_squab(Vector3(0.,.706,.451),Vector3(.302,.181,.048),"74351e")
	_roll(Vector3(0.,1.305,.708),.416,.128,"b84b27")
	_pole(Vector3(-.425,.547,.747),Vector3(-.621,1.261,.882),"b4482a",.285,-1.)
	_rod(Vector3(-.442,.639,.768),Vector3(-.518,.886,.78),.051,"b93826",ENAMEL)
	_peg(Vector3(-.518,.879,.78),Y,.032,.061,IRON)
	_rod(Vector3(-.481,.768,.774),Vector3(-.501,.833,.778),.052,IVORY,ENAMEL)
	_rod(Vector3(-.482,.937,.764),Vector3(-.556,.932,.739),.011,ALUMINUM)
	for s:float in SIDES:
		_rod(Vector3(.471*s,.358,.005),Vector3(.471*s,.358,.247),.054,"808363",ENAMEL)
		for k in 2:
			var z:=.04+k*.168
			_rod(Vector3(.471*s,.358,z),Vector3(.471*s,.358,z+.021),.058,BRASS)
			_rod(Vector3(.471*s,.331,z),Vector3(.393*s,.331,z),.017,BRASS)
		_peg(Vector3(s*.414,.693,1.054),Z,.015,.028,GOLD)
		_peg(Vector3(s*.414,.571,1.054),Z,.015,.028,GOLD)
	_mountain(Vector3(.193,.691,1.083),.063,Basis(Z,.15))
	# Little enamel camp mug on the hood.
	_rod(Vector3(-.051,.74,-.883),Vector3(-.051,.841,-.883),.068,LINEN,ENAMEL)
	_hoop(Vector3(-.131,.798,-.885),Basis.IDENTITY,.039,.009,LINEN,ENAMEL)
	_hoop(Vector3(-.051,.841,-.883),TOP,.068,.007,IRON)
	_peg(Vector3(-.051,.841,-.883),Y,.06,.003,"603420",HIDE)


func _plank(s:float,h:float,t:float,pad:=0.)->Vector3:
	var x:=2.*t-1.
	var curve:=x*x
	# Tuck in the forward gunwale by the steered wheels under compression.
	var taper:=.033*(1.-smoothstep(.193,.37,t))*smoothstep(.05,.173,t)
	var width:=(.464-.418*curve*curve-taper)*(.698+.308*sqrt(h))
	return Vector3(s*(width+pad),.304+.337*h+(.147+.065*h)*curve*curve,-.031+x*(1.175+.05*h))

func _canoe()->void:
	_deck(.315,-.818,.819,"ad6839",.37)
	_rod(Vector3(0.,.337,-.97),Vector3(0.,.498,-1.242),.047,OAK,TIMBER)
	_beam(Vector3(0.,.351,-.775),Vector3(0.,.488,-1.176),.034,.084,OAK,TIMBER,X)
	_box(Vector3(0.,.423,.73),Vector3(.214,.037,.24),OAK,TIMBER)
	_box(Vector3(0.,.406,-.701),Vector3(.205,.041,.161),HONEY,CROSSCUT)
	var colors:=["9d522c","b66a3e","c57f4b","d08b51","cf8950","df9d59","eca95e"]
	for s:float in SIDES:
		for j in 7:
			c._grid(22,2,func(u:float,v:float):
				return _plank(s,(j+v*.992)/7.,1.-u if s>0. else u),colors[j],TIMBER,false)
		c._grid(22,6,func(u:float,v:float):
			return _plank(s,v,u if s>0. else 1.-u,-.018),OAK,TIMBER,false)
		for j in [1,3,5,7]:
			var rail:=PackedVector3Array()
			for i in 25:rail.append(_plank(s,j/7.,i/24.))
			_wire(rail,.019 if j==7 else .004,HONEY if j==7 else "85502d",TIMBER,Y)
		for t:float in [.199,.338,.5,.662,.802]:
			var g:=_plank(s,.938,t,.002)
			_peg(g,s*X,.009,.009,BRASS)
		var start:=_plank(s,0.,0.)
		var end:=_plank(s,1.,0.)
		start.x=0.
		end.x=0.
		start.z-=.024
		end.z-=.022
		_beam(start,end,.057,.031,"e5a15e",TIMBER,X)
		_beam(Vector3(0.,.425,1.076),Vector3(0.,.858,1.199),.056,.039,"d08244",TIMBER,X)
		var q:=_plank(s,.762,.338,.014)
		_peg(q,X*s,.078,.008,IVORY,ENAMEL)
		_digit(q+X*s*.01,STARBOARD if s>0 else PORT,4,.0104,"d15126")
	_rod(Vector3(0.,.793,-1.255),Vector3(0.,.935,-1.234),.021,IRON)
	_headlight(Vector3(0.,.968,-1.231),.066,FRONT,IRON)
	_wire([Vector3(-.22,.337,-.918),Vector3(-.136,.294,-1.147),Vector3(0.,.311,-1.247),Vector3(.136,.294,-1.147),Vector3(.22,.337,-.918)],.022,ALUMINUM,METAL,Y)
	_box(Vector3(0.,.546,.429),Vector3(.308,.127,.06),BELT,HIDE,.051)
	_box(Vector3(.332,.687,.68),Vector3(.058,.064,.067),"424341",METAL,.024)
	for j in 3:_peg(Vector3(.367,.668+j*.027,.74),Z,.009,.008,CHILI if j else HONEY)
	_pole(Vector3(.285,.541,.721),Vector3(.308,.974,.82),"e9a923",.22)
	# Lash one paddle to the right-hand gunwale, below the driver's arm.
	_rod(Vector3(.465,.516,-.34),Vector3(.472,.546,.482),.014,HONEY,TIMBER)
	_ball(Vector3(.464,.52,-.176),Vector3(.02,.069,.144),"eb9c54",TIMBER,Basis(X,-.037))
	_dot(Vector3(.47,.543,.477),.024,OAK,TIMBER)
	for z:float in [.107,.367]:
		_rod(Vector3(.434,.54,z),Vector3(.469,.54,z),.021,BELT,HIDE)
		_hoop(Vector3(.469,.54,z),Basis.IDENTITY,.022,.008,HICKORY,HIDE)
		_rod(Vector3(.453,.52,z),Vector3(.453,.631,z),.011,"c79350",TWILL)
	var rope:=PackedVector3Array()
	for j in 19:
		var u:=j/18.
		rope.append(Vector3(.496,.653-.211*sin(PI*u),.071+u*.32))
	_wire(rope,.012,"976338",TWILL,X)
	for z:float in [.071,.391]:
		_wire([Vector3(.379,.604,z),Vector3(.412,.655,z),Vector3(.496,.649,z)],.013,HONEY,TWILL)

func _crown(t:float,x:float,pad:=0.)->Vector3:
	return Vector3(x,.539+(.238+pad)*sin(t),-.935+(.274+pad)*cos(t))

func _star_chest()->void:
	var blue:="173347"
	_deck(.418,-1.188,.99,"b27749")
	_box(Vector3(0.,.449,-.935),Vector3(.393,.145,.277),blue,TIMBER,.034)
	_box(Vector3(0.,.562,-.935),Vector3(.387,.028,.279),"111e2c",METAL)
	c._grid(5,24,func(u,v):return _crown(v*PI,(2.*u-1.)*.39),blue,CROSSCUT,false)
	for s:float in SIDES:
		c._grid(22,1,func(u,v):
			var r:float=v*.999
			var k:float=PI*(u if s>0 else 1.-u)
			return Vector3(.39*s,.539+.238*r*sin(k),-.935+.274*r*cos(k)),blue,TIMBER,false)
		var x:=s*.324
		c._grid(2,24,func(u,v):return _crown(v*PI,x+.059*(u-.5),.011),RUSSET,HIDE,false)
		for k in 7:_dot(_crown(PI*k/6.,x,.011),.01,GOLD)
		_box(Vector3(x,.461,-.935),Vector3(.031,.129,.286),RUSSET,HIDE,.008)
		_headlight(Vector3(x*.801,.447,-1.232),.081)
		_rod(Vector3(s*.392,.325,-1.229),Vector3(s*.392,.346,-1.09),.021,BRASS)
		_rod(Vector3(.244*s,.34,.55),Vector3(.241*s,.863,.536),.024,OAK,TIMBER)
	_rod(Vector3(-.412,.313,-1.242),Vector3(.412,.313,-1.242),.025,BRASS)
	_box(Vector3(0.,.565,-1.224),Vector3(.06,.057,.014),GOLD,METAL,.011)
	_peg(Vector3(0.,.589,-1.24),-Z,.028,.013,BRASS)
	_peg(Vector3(0.,.589,-1.254),-Z,.009,.006,INK)
	for s:float in SIDES:
		if close:
			var edge:=Vector3(.396*s,.569,-.928)
			var points:=PackedVector3Array()
			for j in 5:
				var q:=edge+Vector3(0.,.077*sin(1.072*j),-.17+.08*j)
				points.append(q)
				_dot(q,.011 if j%2 else .009,IVORY)
			_wire(points,.0027,"ffc47a",METAL,X)
	var path:=PackedVector3Array()
	for i in 7:
		var p:=_crown([2.55,2.31,2.587,2.093,1.861,2.23,2.15][i],-.233+i*.077,.006)
		path.append(p)
		_dot(p,.012 if i%2 else .016,"ffe494",METAL)
		if close:
			var axis:=(p-Vector3(p.x,.539,-.935)).normalized().cross(X)
			_rod(p-axis*.027,p+axis*.027,.004,"ffda79")
	if close:_wire(path,.003,HONEY,METAL,Y)
	_box(Vector3(0.,.689,.446),Vector3(.312,.265,.059),"d7b787",TWILL,.051)
	_squab(Vector3(0.,.671,.361),Vector3(.269,.191,.043),"cf9f68")
	_box(Vector3(0.,.799,.515),Vector3(.273,.022,.019),OAK,CROSSCUT)
	for s:float in SIDES:
		_peg(Vector3(.233*s,.799,.543),Z,.012,.011,GOLD)
		_beam(Vector3(.39*s,.566,-1.211),Vector3(.39*s,.566,-.659),.014,.013,BELT,HIDE)
		_peg(Vector3(.389*s,.475,-.745),s*X,.012,.011,BRASS)
		_peg(Vector3(.389*s,.475,-1.125),s*X,.012,.011,BRASS)
	_box(Vector3(0.,.511,.72),Vector3(.31,.126,.17),"b84224",ENAMEL,.064)
	_box(Vector3(0.,.676,.696),Vector3(.35,.034,.213),OAK,CROSSCUT)
	_lantern(Vector3(.273,.71,.798),.098,IRON)
	_pole(Vector3(.215,.511,.576),Vector3(.39,1.427,.632),"b64a27",.314)

func _dart(a:float,v:float,pad:=0.)->Vector3:
	var gain:=sqrt(v)
	var width:=.412*gain+.006
	var height:=.201*gain+.008
	return Vector3(-(width+pad)*sin(a),.45+.093*v+(height+pad)*cos(a),-1.386+v*.805)

func _streamliner()->void:
	var ivory:="e7d2a5"
	var red:="c03527"
	_deck(.378,-.936,.976,HICKORY,.332)
	c._grid(32,18,func(u,v):return _dart(u*TAU,v),ivory,ENAMEL)
	c._grid(8,18,func(u,v):return _dart((u-.5)*.587,v,.004),red,ENAMEL,false)
	# Roundel on the compound nose with a tangent enamel number.
	var nose:=_dart(0.,.54,.013)
	var disc:=Basis(X,-1.849)
	_peg(nose-disc.z*.032,disc.z,.108,.031,IVORY,ENAMEL)
	_digit(nose,disc*Basis(Z,PI),6,.014,INK)
	_box(Vector3(0.,.354,.185),Vector3(.4,.117,.796),ivory,ENAMEL,.055)
	for s:float in SIDES:
		_box(Vector3(.383*s,.481,.203),Vector3(.038,.113,.786),ivory,ENAMEL,.032)
		_rod(Vector3(.396*s,.582,-.581),Vector3(.396*s,.582,.953),.021,OAK,TIMBER)
		var b:=(STARBOARD if s>0 else PORT)*Basis(Z,PI*.25)
		_box(Vector3(.423*s,.49,-.188),Vector3(.061,.061,.006),CHILI,ENAMEL,.004,b)
		_peg(Vector3(.43*s,.49,-.188),s*X,.021,.004,HONEY)
		if close:
			for j in 9:_peg(Vector3(.416*s,.363,-.46+j*.167),s*X,.008,.006,ALUMINUM)
	_box(Vector3(0.,.698,.419),Vector3(.287,.273,.051),"943122",HIDE,.039)
	_squab(Vector3(0.,.694,.341),Vector3(.262,.218,.054),"943122")
	c._grid(24,12,func(u,v):
		var h:float=(.5-u)*3.141
		var a:float=v*1.571
		return Vector3(.318*sin(h),.349*cos(h)*cos(a),.391*cos(h)*sin(a))+Vector3(0.,.603,.612),ivory,ENAMEL,false)
	_box(Vector3(0.,.665,.52),Vector3(.305,.251,.107),"8b3527",HIDE,.092)
	_box(Vector3(0.,.514,.788),Vector3(.322,.095,.188),ivory,ENAMEL,.031)
	_box(Vector3(0.,.683,.576),Vector3(.31,.177,.052),ivory,ENAMEL,.049)
	_peg(Vector3(0.,.603,.612),-Z,.309,.049,ivory,ENAMEL)
	_hoop(Vector3(0.,.603,.6),FRONT,.311,.012,BELT,HIDE)
	c._grid(7,16,func(u,v):
		var h:float=(.5-u)*.618
		var angle:float=v*1.544
		return Vector3(.321*sin(h),.353*cos(h)*cos(angle),.395*cos(h)*sin(angle))+Vector3(0.,.603,.612),red,ENAMEL,false)
	_peg(Vector3(0.,.705,.919),Z,.098,.195,ALUMINUM)
	_peg(Vector3(0.,.705,1.112),Z,.077,.018,CHILI)
	_peg(Vector3(0.,.705,1.129),Z,.06,.005,INK,HIDE)
	_windshield(.741,-.637,.167,.104)

func _windshield(y:float,z:float,w:float,h:float)->void:
	var point:=func(u:float,v:float):
		var x:=2.*u-1.
		return Vector3(x*w,y+h*v*sqrt(1.-x*x*.955),z+.087*x*x+.027*v)
	c._grid(16,4,func(u,v):return point.call(1.-u,v), "a3ccc5",GLASS,false)
	var wire:=PackedVector3Array()
	for j in 17:wire.append(point.call(j/16.,1.))
	_wire(wire,.008,BRASS)
	for s:float in SIDES:_rod(Vector3(s*w,y-.073,z+.055),point.call(.5+.5*s,1.),.011,BRASS)


func _bellows()->void:
	var hide:="ad703d"
	_deck(.427,-1.207,.993)
	_box(Vector3(0.,.346,.218),Vector3(.44,.074,.774),hide,HIDE,.036)
	for s:float in SIDES:
		_box(Vector3(.398*s,.466,.271),Vector3(.047,.121,.721),hide,HIDE,.024)
		_box(Vector3(.398*s,.57,.263),Vector3(.057,.045,.754),"d2995c",HIDE,.022)
		# The case narrows into the camera standard beside the front tires.
		var front:=Vector3(.323*s,.46,-.678)
		var rear:=Vector3(.395*s,.46,-.413)
		_beam(front,rear,.041,.119,hide,HIDE)
		_beam(front+Y*.111,rear+Y*.111,.046,.041,"d2995c",HIDE)
		_peg(front+X*s*.042,X*s,.025,.011,BRASS)
	_box(Vector3(0.,.5,.693),Vector3(.392,.11,.314),"c79252",HIDE,.025)
	_box(Vector3(0.,.643,-.694),Vector3(.35,.281,.064),OAK,TIMBER,.023)
	_box(Vector3(0.,.636,-.763),Vector3(.308,.248,.03),INK,HIDE,.017)
	for j in 6:
		var scale_factor:=1.-.086*j
		_box(Vector3(0.,.623,-.787-j*.057),Vector3(.293*scale_factor,.222*scale_factor,.056),"292933",HIDE,.022)
		_box(Vector3(0.,.623,-.812-j*.057),Vector3(.272*scale_factor,.202*scale_factor,.051),"191723",HIDE,.021)
	_box(Vector3(0.,.615,-1.133),Vector3(.243,.209,.023),HICKORY,CROSSCUT,.023)
	_box(Vector3(0.,.615,-1.159),Vector3(.221,.175,.012),"b06a39",CROSSCUT,.009)
	# A stepped brass barrel, dark glass and a small reflected crescent.
	var p:=Vector3(0.,.615,-1.168)
	_peg(p,-Z,.14,.046,BRASS)
	_peg(p-.042*Z,-Z,.126,.091,INK)
	_peg(p-.131*Z,-Z,.138,.041,GOLD)
	_peg(p-.172*Z,-Z,.112,.004,HICKORY)
	_peg(p-.176*Z,-Z,.091,.011,"162436",METAL)
	_ball(p-.188*Z+Vector3(.032,.037,0.),Vector3(.014,.017,.003),"9ec6cc",ENAMEL)
	if close:
		for j in 4:_hoop(p-Z*(.055+j*.019),FRONT,.126,.004,BRASS)
		for j in 7:
			var a:=TAU*j/7.
			_rod(p-Z*.189+Vector3(cos(a),sin(a),0.)*.083,p-Z*.189+Vector3(cos(a+.626),sin(a+.626),0.)*.052,.004,"493e39")
	for s:float in SIDES:
		_box(Vector3(.243*s,.626,-1.105),Vector3(.018,.231,.035),ALUMINUM,METAL)
		_rod(Vector3(.257*s,.42,-1.123),Vector3(.297*s,.583,-.8),.013,ALUMINUM)
		for y:float in [.45,.798]:_peg(Vector3(.196*s,y,-1.159),-Z,.021,.024,GOLD)
		_peg(Vector3(.245*s,.587,-1.098),X*s,.046,.032,ALUMINUM)
		for j:float in SIDES:
			var q:=Vector3(.447*s,.498,.104+.372*j)
			_box(q,Vector3(.019,.114,.029),BELT,HIDE)
			_buckle(q+X*s*.027,.031,STARBOARD if s>0 else PORT)
		var photo:=Vector3(.305*s,.884,-.796)
		_box(photo+Z*.034,Vector3(.017,.047,.043),BELT,HIDE,.008)
		_mountain(photo,.094,FRONT*Basis(Z,s*.161))
		_peg(photo+Y*.041,-Z,.011,.021,GOLD)
		_peg(Vector3(.242*s,.816,-1.144),-Z,.017,.022,ALUMINUM)
		var base:=Vector3(.342*s,.614,.765)
		for j in 3:
			var cup:=base-Z*.105*j
			_peg(cup,Y,.044,.139-.025*j,CHILI if j==0 else HONEY,ENAMEL)
			_peg(cup+Y*(.135-.025*j),Y,.046,.016,INK)
		var postcard:=Vector3(.29*s,.682,.646)
		_mountain(postcard,.095,Basis(Z,.09*s))
		_rod(Vector3(.234*s,.609,.655),Vector3(.24*s,.661,.649),.012,BRASS)
		_seam(Vector3(.447*s,.496,-.245),Vector3(.447*s,.496,.421),IVORY,.002,.031)
		_peg(Vector3(.248*s,.671,-1.164),-Z,.016,.016,ALUMINUM)
	_peg(Vector3(.141,.744,-1.176),-Z,.032,.026,ALUMINUM)
	_peg(Vector3(.141,.744,-1.204),-Z,.021,.009,"badae2",ENAMEL)
	_rod(Vector3(.259,.903,-.696),Vector3(.308,1.095,-.749),.008,IRON)
	_ball(Vector3(.308,1.095,-.749),Vector3(.029,.042,.03),"923928",HIDE)
	_box(Vector3(0.,.599,.452),Vector3(.361,.052,.047),BELT,HIDE,.021)

func _cooler()->void:
	_deck(.44,-1.182,1.026)
	var p:=Vector3(0.,.568,-.909)
	_box(p,Vector3(.408,.225,.291),"d44824",ENAMEL,.067)
	_box(p+Y*.194,Vector3(.427,.019,.301),BELT,HIDE,.014)
	_box(p+Y*.236,Vector3(.426,.055,.302),"fce9bd",ENAMEL,.043)
	_box(p+Vector3(0.,.182,-.312),Vector3(.048,.089,.018),BRASS,METAL,.014)
	_peg(p+Vector3(0.,.178,-.329),-Z,.021,.011,IRON)
	_wire([p+Vector3(-.089,.285,0.),p+Vector3(-.084,.335,0.),p+Vector3(.084,.335,0.),p+Vector3(.089,.285,0.)],.009,ALUMINUM)
	_wire([p+Vector3(-.342,.063,-.3),p+Vector3(-.293,-.158,-.386),p+Vector3(-.198,-.202,-.396),p+Vector3(.198,-.202,-.396),p+Vector3(.293,-.158,-.386),p+Vector3(.342,.063,-.3)],.019,BRASS,METAL)
	_box(Vector3(0.,.292,-1.257),Vector3(.487,.061,.052),"bf8454",CROSSCUT)
	for s:float in SIDES:
		_peg(p+Vector3(.34*s,.059,-.289),-Z,.032,.029,GOLD)
		var jar:=p+Vector3(.283*s,.19,-.35)
		_wire([jar+Y*.023,jar+Y*.041-Z*.005,jar+Z*.035+Y*.041,jar+Z*.046+Y*.025],.005,IRON,METAL,X)
		_peg(jar,-Y,.036,.116,"30736e" if s<0 else "36627b",ENAMEL)
		_peg(jar,Y,.024,.017,INK)
		_rod(Vector3(.439*s,.344,-.437),Vector3(.439*s,.344,.364),.064,IVORY,TWILL)
		for j:float in SIDES:
			var z:=.234*j
			_rod(Vector3(.44*s,.344,z-.013),Vector3(.44*s,.344,z+.013),.07,BELT,HIDE)
	_box(Vector3(.11,.393,.686),Vector3(.294,.035,.202),OAK,CROSSCUT)
	# The left side of the rack stays open for Riff's ringed tail.
	_pack(Vector3(.205,.773,.714),Vector3(.231,.363,.176),"c18a4e","80402c")
	_roll(Vector3(.203,1.161,.721),.278,.082,"387f72")
	_lantern(Vector3(-.309,.408,.827),.091,IRON)
	_rod(Vector3(-.412,.369,.731),Vector3(-.412,.613,.731),.012,IRON)
	_wire([Vector3(-.412,.613,.731),Vector3(-.386,.663,.812),Vector3(-.312,.663,.827),Vector3(-.312,.625,.827)],.008,IRON)
	_rod(Vector3(-.371,.393,-.352),Vector3(-.371,.395,.191),.021,HICKORY,TIMBER)
	_box(Vector3(-.291,.401,.829),Vector3(.114,.033,.146),OAK,CROSSCUT)
	_box(Vector3(.437,.402,.079),Vector3(.062,.038,.269),HICKORY,TIMBER)
	_box(Vector3(.446,.447,.079),Vector3(.074,.042,.278),RUSSET,TIMBER)
	for i in 2:
		var box_pos:=Vector3(.452,.461,-.03+.178*i)
		_peg(box_pos,Y,.071,.155,CHILI if i==0 else LINEN,ENAMEL)
		_peg(box_pos+Y*.155,Y,.074,.023,BRASS)
		_peg(box_pos+Y*.177,Y,.026,.022,IRON)
	_rod(Vector3(.411,.481,.474),Vector3(.692,1.494,.798),.018,OAK,TIMBER)
	_rod(Vector3(.327,.613,.842),Vector3(.747,1.619,.961),.014,OAK,TIMBER)
	_rod(Vector3(.52,1.401,.701),Vector3(.747,1.619,.961),.009,BELT,HIDE)
	_rod(Vector3(.52,1.401,.701),Vector3(.418,.812,.641),.013,OAK,TIMBER)
	_rod(Vector3(.411,.477,.478),Vector3(.688,1.45,.795),.017,BELT,HIDE)
	_ball(Vector3(.457,.634,.545),Vector3(.021,.168,.068),"c9773a",TIMBER,Basis(Z,-.226))
	for s:float in SIDES:
		var t:=Vector3(s*.378,.419,-1.253)
		_box(t-Z*.005-Y*.064,Vector3(.022,.081,.014),BRASS,METAL,.008)
		_rod(t-Y*.12,t-Y*.12+Z*.143,.024,IRON)
		_peg(t,-Z,.018,.016,IRON)

func _wicker(a:float,h:float,r:float)->Vector3:
	var x:=sin(a)
	var z:=cos(a)
	return Vector3(-.071+(.306+r)*signf(x)*pow(absf(x),.31),.564+h*.326,.804+(.229+r)*signf(z)*pow(absf(z),.31))

func _picnic_buggy()->void:
	var green:="92b95a"
	_box(Vector3(0.,.361,-.08),Vector3(.424,.091,1.009),"546c36",ENAMEL,.048)
	_ball(Vector3(0.,.482,-.792),Vector3(.436,.26,.482),green,ENAMEL)
	_box(Vector3(0.,.428,.755),Vector3(.493,.14,.363),green,ENAMEL,.071)
	_box(Vector3(0.,.323,-1.196),Vector3(.55,.047,.056),ALUMINUM,METAL,.029)
	_windshield(.696,-.862,.275,.166)
	for s:float in SIDES:
		_rod(Vector3(.346*s,.456,-1.024),Vector3(.382*s,.598,-1.11),.026,BRASS)
		_headlight(Vector3(.374*s,.607,-1.109),.084,FRONT,"c1985b")
		_box(Vector3(.438*s,.361,-.025),Vector3(.068,.029,.357),OAK,TIMBER,.014)
		_box(Vector3(.417*s,.331,-1.245),Vector3(.043,.019,.013),GOLD,METAL,.008)
		_rod(Vector3(.215*s,.422,.662),Vector3(.215*s,.642,.797),.018,IRON)
		_box(Vector3(s*.436,.473,.71),Vector3(.071,.081,.21),green,ENAMEL,.03)
	# Wicker alternates over and under the willow uprights with each row.
	c._grid(48,6,func(u,v):return _wicker(u*TAU,v,-.005),"814520",TIMBER)
	if close:
		for i in 13:
			c._grid(112,2,func(u:float,v:float):
				var a:=u*TAU
				return _wicker(a,(i+.931*v)/13.,.007+.0063*sin(a*14.+PI*i)-.004*absf(2.*v-1.)),"be793c" if i%2 else "d29559",TIMBER)
		for i in 28:
			var a:=(i+.5)*TAU/28.
			_rod(_wicker(a,0.,.004),_wicker(a,1.,.004),.009,"c38b48",TIMBER)
	_box(Vector3(-.071,.905,.807),Vector3(.322,.035,.244),"c58243",CROSSCUT,.027)
	for s:float in SIDES:
		_box(Vector3(-.071+s*.186,.751,.806),Vector3(.016,.201,.246),BELT,HIDE)
		_buckle(Vector3(-.071+s*.186,.838,1.059),.024)
	if close:
		for i in 14:
			var x:=-.36+i*.044
			_rod(Vector3(x,.94,.595),Vector3(x,.94,1.018),.005,"dc9a5a",TIMBER)
		_wire([Vector3(-.174,.933,.789),Vector3(-.156,.986,.792),Vector3(.032,.986,.792),Vector3(.047,.933,.789)],.014,BELT,HIDE)
	_box(Vector3(.367,.593,.813),Vector3(.113,.033,.218),BELT,HIDE)
	_roll(Vector3(.37,.711,.791),.212,.101,"b29054",BELT,PORT)
	_pole(Vector3(-.386,.571,.764),Vector3(-.612,1.481,.918),"dc6339",.342,-1.)


func _chairlift()->void:
	_deck(.426,-1.123,1.019,"966333")
	_box(Vector3(0.,.395,-1.127),Vector3(.45,.113,.064),"c0834b",CROSSCUT)
	for s:float in SIDES:
		_rod(Vector3(.376*s,.378,.421),Vector3(.376*s,1.241,.648),.029,IRON)
		_wire([Vector3(.461*s,.381,-.326),Vector3(.472*s,.658,-.241),Vector3(.423*s,.674,.473)],.015,IRON,METAL,X)
		_box(Vector3(.189*s,.449,-.765),Vector3(.079,.014,.126),IRON,METAL,.009,Basis(X,-.423))
		for j in 4:
			var pad:=Vector3(.189*s,.466-.015*j,-.767-.032*j)
			_rod(pad-X*.067,pad+X*.067,.006,ALUMINUM)
		_peg(Vector3(.381*s,.657,.492),-Z,.013,.021,BRASS)
		_peg(Vector3(.378*s,.403,-1.191),-Z,.023,.01,ALUMINUM)
		_wire([Vector3(.309*s,.498,-1.085),Vector3(.305*s,.52,-1.186),Vector3(.308*s,.434,-1.221),Vector3(.311*s,.279,-1.18),Vector3(.311*s,.273,-1.05)],.019,"d19d5a",TWILL,X)
	for j in 6:
		var y:=.491+.127*j
		var z:=.463+.034*j
		_box(Vector3(0.,y,z),Vector3(.449,.056,.026),"b07a4b" if j%2 else "c58450",CROSSCUT,.014,Basis(X,.249))
		for s:float in SIDES:_peg(Vector3(.389*s,y,z+.025),Z,.016,.011,ALUMINUM)
	_pack(Vector3(.071,.828,.806),Vector3(.301,.32,.162),"b17844","8a5031")
	_box(Vector3(.057,.447,.781),Vector3(.321,.066,.19),OAK,CROSSCUT,.013)
	_squab(Vector3(0.,.73,.456),Vector3(.309,.278,.075),"8c4223",.218)
	for s:float in SIDES:
		_rod(Vector3(.244*s,.495,.491),Vector3(.244*s,.514,.76),.026,IRON)
		_rod(Vector3(.276*s,.832,.529),Vector3(.276*s,.864,.684),.022,BELT,HIDE)
	_roll(Vector3(.046,1.212,.79),.33,.111,"b68851")
	var grip:Vector3=c.DRIVER_SEAT+c.GRIP
	var axis:Vector3=c.STEERING_AXIS
	var radial:=axis.cross(X)
	_rod(grip-axis*.083,grip-axis*.702,.051,OAK,TIMBER)
	if close:
		var coil:=PackedVector3Array()
		for i in 179:
			var theta:=TAU*i/12.
			coil.append(grip-axis*(.121+.00298*i)+.058*(cos(theta)*X+sin(theta)*radial))
		_wire(coil,.018,"e4b16a",TWILL,axis)
	for j in 6:_hoop(Vector3(-.071+.027*j,.415,-1.126),STARBOARD,.121,.015,"bd8149",TWILL)
	for s:float in SIDES:
		var b:=Basis(Z,.504*s)
		var carabiner:=Vector3(s*.087,.381,-1.271)
		_wire([Vector3(s*.071,.49,-1.186),Vector3(s*.074,.461,-1.261),Vector3(s*.076,.435,-1.249),Vector3(s*.071,.429,-1.212)],.011,"bf8133",TWILL,X)
		_loop(carabiner,b,Vector2(.057,.116),.016,ALUMINUM)
		_rod(carabiner+b*Vector3(.057,-.05,0.),carabiner+b*Vector3(.057,.046,0.),.019,GOLD)
	_rod(Vector3(-.419,.629,.819),Vector3(-.362,1.303,.705),.022,OAK,TIMBER)
	_wire([Vector3(-.469,1.249,.711),Vector3(-.36,1.299,.711),Vector3(-.231,1.324,.702),Vector3(-.17,1.311,.698)],.024,INK)
	_rod(Vector3(-.329,.54,.836),Vector3(-.329,.706,.836),.083,"477576",ENAMEL)
	_box(Vector3(-.329,.502,.835),Vector3(.079,.048,.079),OAK,CROSSCUT)
	_rod(Vector3(-.32,.466,.826),Vector3(-.211,.467,.826),.032,BRASS)
	_peg(Vector3(-.329,.697,.836),Y,.088,.015,IVORY)
	_loop(Vector3(-.335,.795,.877),Basis.IDENTITY,Vector2(.062,.123),.009,ALUMINUM)

func _survey_desk()->void:
	_deck(.461,-1.237,1.007)
	var b:=Basis(-X,Vector3(0.,.6,.8),Vector3(0.,.8,-.6))
	var p:=Vector3(0.,.594,-.91)
	_box(p,Vector3(.414,.425,.038),"b07238",CROSSCUT,.015,b)
	_box(p+b.z*.041,Vector3(.369,.383,.007),"f4d699",TWILL,.005,b)
	# Ninth-point sample of geography/hidden-valley.geojson, locally projected
	# around the map's center and converted to thousandths of a body unit.
	var trace:=[182,-160,204,-138,219,-113,223,-81,222,-49,222,-15,196,-1,178,5,154,15,130,35,109,58,83,72,56,81,28,84,0,90,-26,103,-51,119,-71,141,-92,159,-116,160,-104,133,-117,108,-138,89,-164,76,-192,62,-216,51,-223,25,-218,-2,-194,-17,-173,-35,-155,-51,-131,-43,-106,-57,-81,-70,-52,-71,-27,-84,0,-96,30,-102,59,-102,86,-112,108,-133,129,-153,155,-166,182,-160]
	if close:
		var line:=PackedVector3Array()
		for k in range(0,trace.size(),2):
			line.append(p+b*Vector3(.001*trace[k],.001*trace[k+1],.053))
		_wire(line,.004,"9f4928",HIDE,b.z)
		for j in range(-3,4):
			_rod(p+b*Vector3(.096*j,-.356,.05),p+b*Vector3(.096*j,.356,.05),.001,"c39066",TWILL)
			_rod(p+b*Vector3(-.336,.096*j,.05),p+b*Vector3(.336,.096*j,.05),.001,"c39066",TWILL)
	var compass:=p+b*Vector3(.164,.117,.058)
	_peg(compass,b.z,.113,.032,BRASS)
	_peg(compass+b.z*.031,b.z,.09,.008,IVORY)
	_hoop(compass+b.z*.044,b,.094,.009,GOLD)
	for s:float in SIDES:
		var at:=compass+b.z*.052
		_rod(at,at+b.y*s*.068+b.x*s*.037,.014,CHILI if s>0 else INK,ENAMEL,.001)
		_box(Vector3(.371*s,.463,-.694),Vector3(.041,.139,.05),OAK,TIMBER)
		_beam(Vector3(.365*s,.355,-1.109),Vector3(.365*s,.804,-.611),.023,.035,HICKORY,TIMBER,X)
		_rod(Vector3(s*.345,.373,.935),Vector3(s*.345,.643,.935),.028,BRASS)
	var dial:=p+b*Vector3(-.169,.073,.061)
	_peg(dial,b.z,.104,.017,"829599",METAL)
	_rod(dial,dial+b.y*.104+b.z*.15,.009,IRON)
	_dot(dial+b.y*.104+b.z*.15,.029,CHILI)
	_mountain(p+b*Vector3(.289,.284,.054),.049,b)
	var roll:=Vector3(0.,.453,-1.241)
	_rod(roll-X*.381,roll+X*.381,.103,"f3d5a4",TWILL)
	for s:float in SIDES:
		_peg(roll+X*.38*s,X*s,.082,.006,"a9714b",HIDE)
		_hoop(roll+X*.389*s,STARBOARD,.075,.006,LINEN,TWILL)
		_box(roll+Vector3(.347*s,-.084,.031),Vector3(.024,.035,.121),BRASS,METAL)
	for j in range(-3,4):
		var line:=PackedVector3Array()
		for i in 15:
			var x:=.089*j+.014*sin(i*.786+j)
			var a:=i*.141
			line.append(roll+Vector3(x,.104*cos(a),-.104*sin(a)))
		_wire(line,.0026,"b0794b",HIDE,X)
	# A padded arch over Scout's bobtail allows the seated driver to lean.
	_box(Vector3(0.,.996,.443),Vector3(.304,.063,.046),"76382b",HIDE,.036)
	_squab(Vector3(0.,.987,.352),Vector3(.227,.061,.062),"964436")
	_box(Vector3(0.,.961,.484),Vector3(.343,.032,.029),OAK,CROSSCUT)
	for s:float in SIDES:
		_box(Vector3(.292*s,.674,.465),Vector3(.038,.305,.026),OAK,TIMBER)
		_box(Vector3(.211*s,.808,.443),Vector3(.079,.155,.046),"76382b",HIDE,.035)
		_box(Vector3(.211*s,.746,.351),Vector3(.072,.19,.067),"964436",HIDE,.031)
		_peg(Vector3(.292*s,.961,.513),Z,.016,.009,GOLD)
		if close:
			_wire([Vector3(.143*s,.684,.481),Vector3(.143*s,.896,.481),Vector3(.117*s,.934,.481),Vector3(.008*s,.934,.481)],.011,BELT,HIDE)
	_box(Vector3(-.375,.407,.758),Vector3(.152,.036,.186),HICKORY,CROSSCUT)
	var tripod:=Vector3(-.368,.985,.747)
	for j in 3:
		var a:=TAU*j/3.
		var end:=tripod+Vector3(.153*cos(a),-.57,.169*sin(a))
		_rod(end,tripod,.017,HICKORY,TIMBER)
		_rod(end.lerp(tripod,.37),end.lerp(tripod,.51),.019,BRASS)
	_peg(tripod,Y,.067,.026,BRASS)
	_box(tripod+Y*.072,Vector3(.067,.047,.052),INK,METAL)
	_peg(tripod+Y*.074,-Z,.035,.093,IRON)
	_lantern(Vector3(-.465,.401,.155),.096,BRASS)
	_peg(Vector3(-.401,.426,.527),Y,.082,.178,BRASS)
	_peg(Vector3(-.401,.599,.527),Y,.086,.029,GOLD)
	_peg(Vector3(-.401,.619,.527),Y,.022,.047,CHILI,HIDE)
	_peg(Vector3(-.377,.409,.573),Y,.081,.036,HICKORY,TIMBER)
	_wire([Vector3(-.478,.542,.498),Vector3(-.51,.544,.465),Vector3(-.508,.62,.459)],.012,IRON)
	# A graduated folding rule bridges the two survey rack uprights,
	# low enough to preserve the rear view of Scout's short tail.
	var rack:=Vector3(0.,.634,.94)
	_box(rack,Vector3(.418,.028,.044),"db994e",CROSSCUT,.009)
	_rod(Vector3(-.411,.823,.633),Vector3(-.391,.65,.962),.019,OAK,TIMBER)
	for s:float in SIDES:
		var clamp_pt:=rack+s*X*.345
		_box(clamp_pt,Vector3(.021,.036,.051),BRASS,METAL,.007)
		_peg(clamp_pt+Y*.035,Y,.014,.011,IRON)
	if close:
		for j in range(-12,13):
			var start:=rack+Vector3(j*.024,.025,.046)
			_rod(start,start-Y*(.029 if j%4==0 else .014),.0021,HICKORY,HIDE)
	# Two spare topo rolls lashed to a slotted holster.
	_box(Vector3(.322,.481,.753),Vector3(.078,.108,.124),BELT,HIDE,.019)
	for i in 2:
		var root:=Vector3(.322,.546,.705+.099*i)
		var h:=.193-.054*i
		_rod(root,root+h*Y,.043,LINEN,TWILL)
		_peg(root+h*Y,Y,.028,.003,HICKORY,TIMBER)
		_rod(root+Y*.068,root+Y*.094,.046,"c55f2c",HIDE)
	_peg(Vector3(.402,.523,.738),X,.014,.009,GOLD)
	_box(Vector3(-.417,.378,.142),Vector3(.137,.029,.104),OAK,TIMBER)

func _orchestra()->void:
	_deck(.427,-1.169,1.059,"b78049")
	_box(Vector3(0.,.395,.287),Vector3(.299,.048,.268),HICKORY,CROSSCUT)
	var pot:=Vector3(0.,.354,-.937)
	_peg(pot,Y,.301,.302,"c93517",ENAMEL)
	_hoop(pot+Y*.296,TOP,.302,.023,IRON)
	_ball(pot+Y*.322,Vector3(.309,.059,.309),"e54925",ENAMEL)
	_wire([pot+Y*.367-X*.076,pot+Y*.412-X*.059,pot+Y*.42+X*.071,pot+Y*.367+X*.087],.013,INK)
	_box(pot+Vector3(0.,.148,-.303),Vector3(.142,.063,.027),IRON,METAL)
	_box(pot+Vector3(.037,.151,-.334),Vector3(.074,.037,.009),"e2c496",ENAMEL)
	_peg(pot+Vector3(-.079,.151,-.325),-Z,.039,.026,BRASS)
	_box(Vector3(0.,.304,-1.221),Vector3(.419,.061,.048),OAK,CROSSCUT)
	for s:float in SIDES:
		_rod(pot+Y*.21+s*X*.272,pot+Y*.21+s*X*.379,.019,BRASS)
		_rod(pot+Y*.21+s*X*.371+Z*.063,pot+Y*.21+s*X*.371-Z*.064,.023,IRON)
		var leg:=Vector3(.198*s,.395,.317)
		_peg(leg,Y,.196,.156,"78a098",ENAMEL)
		_hoop(leg+Y*.136,TOP,.196,.016,IVORY)
		_rod(Vector3(s*.374,.373,.658),Vector3(s*.391,.649,.755),.021,BRASS)
		_rod(Vector3(s*.229,.396,.565),Vector3(s*.344,.586,.743),.031,OAK,TIMBER)
	# Shallow snare under the steering wheel and a bass drum facing the pack.
	_rod(Vector3(.021,.333,-.252),Vector3(.021,.694,-.611),.018,ALUMINUM)
	_wire([Vector3(.354,.828,-.798),Vector3(.38,.486,-.777),Vector3(.256,.467,-.885)],.011,BRASS)
	_ball(Vector3(.354,.831,-.799),Vector3(.037,.049,.019),HONEY,TIMBER)
	_drum(Vector3(0.,.713,-.612),Basis(X,-.867),.207,.076,"548083")
	var rear:=Vector3(0.,.619,.908)
	_drum(rear,Basis.IDENTITY,.371,.144,"d28c3e")
	_plate(rear+Z*.163,NUMBERS[id])
	for s:float in SIDES:
		_rear_lamp(Vector3(.372*s,.484,1.019),.041)
		_rod(Vector3(.322*s,.484,.946),Vector3(.372*s,.484,1.024),.032,BRASS)

func _drum(p:Vector3,b:Basis,r:float,h:float,col:String)->void:
	_rod(p-b.z*h,p+b.z*h,r,col,ENAMEL)
	for s:float in SIDES:
		var end:=p+b.z*s*h
		_peg(end,b.z*s,r*.962,.011,LINEN,TWILL)
		_hoop(end,b,r,.016,IRON)
		_hoop(end+b.z*.015*s,b,r*.973,.007,GOLD)
	for j in 10:
		var a:=TAU*j/10.
		var axis:=b.y*cos(a)+b.x*sin(a)
		var side:=p+axis*(r+.013)
		_rod(side-b.z*h,side+b.z*h,.008,ALUMINUM)
		_peg(side,axis,.018,.017,BRASS)
