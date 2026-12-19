extends "res://camp_fixtures.gd"
## One fixed travel object per driver. Only the underlying steering geometry,
## speed and collision envelope are shared. All longitudinal dimensions are
## relative to the two physical axles at -.78 and +.748.
const NUMBERS:=["07","2","3","4","5","6","8","9","1","10","11","12"]

func vehicle()->void:
	# Chassis brackets carry both shock eyes and the lower wishbone anchors.
	for z:float in [.748,-.78]:
		var ratio:float=c.REAR_SCALE[id] if z>0. else c.FRONT_SCALE[id]
		var y:=.334 if z>0. else .297
		var foot:=(y-.091)*ratio
		for s:float in SIDES:
			var rail:=Vector3(.311*s,foot+.018,z)
			_box(rail,Vector3(.037,.028,.192),IRON,METAL,.014)
			for d:float in SIDES:
				var tab:=Vector3(.314*s,foot,z+.164*d)
				_rod(tab,Vector3(.314*s,y+.078,z+.164*d),.026,IRON)
				_peg(tab-X*.014*s,X*s,.031,.056,IRON)
				if close:
					_peg(tab+X*.031*s,X*s,.023,.013,BRASS)
					_peg(tab+X*.043*s,X*s,.008,.005,HICKORY)
			var boss:=Vector3(.311*s,foot+.057,z)
			_rod(boss,Vector3(.331*s,y+.036,z),.054,IRON)
			_rod(boss-Y*.018,Vector3(.327*s,y+.01,z+.082),.029,"735641")
			_rod(rail-Z*.097,Vector3(.338*s,y+.001,z),.013,BRASS)
	# The handwheel column passes through this ferrule below its boot.
	# Extend it to both actual steering pivots on the chassis.
	var socket:Vector3=c.DRIVER_SEAT+c.GRIP-c.STEERING_AXIS*.616
	_rod(socket,socket-c.STEERING_AXIS*.101,.051,BRASS)
	_rod(socket,socket+c.STEERING_AXIS*.023,.054,IRON)
	for s:float in SIDES:
		_rod(socket-c.STEERING_AXIS*.065,Vector3(s*.319,.299,-.794),.027,IRON)
		# Small racers need raised pedal blocks. Rio's sit higher so both
		# feet can keep time on separate treadles under the snare.
		if id in [Cast.KIP,Cast.GUS]:
			var step:=Vector3(.364*s,.438,-.29)
			_box(step-Y*.036,Vector3(.052,.029,.086),HICKORY,TIMBER,.011)
			_box(step,Vector3(.06,.01,.094),IRON,METAL,.008)
			if close:
				for j in range(-2,3):
					var groove:=step+Y*.01+Z*.034*j
					_rod(groove-X*.05,groove+X*.05,.003,ALUMINUM)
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
	var z:float=[1.104,1.112,1.137,1.246,1.078,1.046,1.075,1.105,1.121,1.09,1.078,1.113][id]
	var y:float=[.378,.396,.46,.361,.389,.453,.428,.397,.45,.415,.403,.605][id]
	if id!=Cast.RIO:
		_box(Vector3(0.,y,z-.035),Vector3(.398,.081,.064),[OAK,BELT,ALUMINUM,OAK,RUSSET,"e0c699","c59660",OAK,"96b65e",OAK,OAK,HICKORY][id],CROSSCUT if id in [0,3,4,7,9,10] else ENAMEL,.023)
		for s:float in SIDES:
			_rear_lamp(Vector3(.323*s,y,z+.028),.049)
			_rod(Vector3(.282*s,.306,.838),Vector3(.282*s,y,z-.011),.024,IRON)
			if close:_bumper_strap(Vector3(.231*s,y,z-.035),s)
		_plate(Vector3(0.,y,z+.041),NUMBERS[id])
		if id==Cast.PIP:
			_rod(Vector3(0.,.367,1.062),Vector3(0.,.362,1.223),.031,BRASS)
			for s:float in SIDES:_rod(Vector3(.209*s,.378,.774),Vector3(.33*s,.362,1.214),.017,IRON)

	if close:_trip_kit()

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
	_pack(p,Vector3(.381,.417,.241),"b85127","884022")
	_box(Vector3(.395,.644,.534),Vector3(.046,.187,.1),"c4481f",TWILL,.036)
	_rod(Vector3(.38,.469,.44),Vector3(.411,.789,.437),.017,"8d3820",TWILL)
	_box(Vector3(.414,.681,.525),Vector3(.018,.037,.098),BELT,HIDE)
	_buckle(Vector3(.436,.682,.51),.029,STARBOARD)
	_squab(Vector3(0.,.691,.437),Vector3(.313,.235,.063),"974922")
	_roll(Vector3(0.,1.279,.741),.462,.139,"487463","ab6631")
	_pole(Vector3(.344,.562,.888),Vector3(.511,1.658,1.01),"d43e23",.384)
	for s:float in SIDES:
		_beam(Vector3(.386*s,.418,.117),Vector3(.368*s,1.248,.698),.026,.016,"d59545",HIDE,X)
		_peg(Vector3(.383*s,.522,.213),X*s,.021,.025,BRASS)
		if s>0.:
			_rod(Vector3(.408,.974,.617),Vector3(.471,.981,.617),.019,BRASS)
		var h:=Vector3(.424*s,.507,.139)
		_box(h,Vector3(.085,.126,.199),OAK,HIDE,.028)
		_box(h+Y*.043,Vector3(.114,.081,.2),"b7642d",HIDE,.029)
		if close:
			var direction:=STARBOARD if s>0 else PORT
			_mountain(h+Vector3(.12*s,.065,.04),.046,direction*Basis(Z,.141))
			_wire([h+Vector3(.019,.106,-.065),h+Vector3(.019,.149,-.049),h+Vector3(.019,.149,.049),h+Vector3(.019,.106,.065)],.011,BELT,HIDE,X)
			_seam(h+Vector3(.117*s,-.014,-.144),h+Vector3(.117*s,-.014,.144),IVORY,.0018)
		for j:float in SIDES:
			var a:=h+Z*.105*j
			_box(a+X*.061*s,Vector3(.053,.111,.022),BELT,HIDE,.012)
			_buckle(a+X*.121*s,.024,STARBOARD if s>0 else PORT)
	# Canvas drapes over two leather-covered ash bows. The free end panels
	# fall almost straight below the short rounded ridge.
	var roof:=func(x:float,t:float):
		var z:=cos(t)
		var sag:float=.018*(1.-x*x)*sin(t)+.004*sin(17.*x)*sin(t)
		return Vector3(x*.331,.378+.363*pow(maxf(0.,sin(t)),1.78)-sag,-.878+.327*z)
	for layer in [0,1]:
		c._grid(14,22,func(u:float,v:float):
			var t:float=PI*v
			return roof.call((u*2.-1.)*(1.-layer*2.),t)-Y*.015*layer,LINEN if layer==0 else "b99463",TWILL,false)
	for s:float in SIDES:
		var piping:=PackedVector3Array()
		for k in 29:
			var t:=PI*k/28.
			piping.append(roof.call(s,t))
		_wire(piping,.009,IVORY,TWILL,X)
		var leather:=func(u:float,v:float):
			var t:float=PI*v
			return roof.call(s*.529+(u-.5)*.161,t)+Vector3(0.,.009,.006*cos(t))
		c._grid(4,28,leather,BELT,HIDE,false)
		if close:
			for j:float in SIDES:
				var trim:=PackedVector3Array()
				for k in 29:trim.append(leather.call(.5+.5*j,k/28.))
				_wire(trim,.003,"a66038",HIDE,X)
		var float_tab:=Vector3(s*.175,.423,-1.203)
		_box(float_tab,Vector3(.036,.061,.021),GOLD,METAL,.016,Basis(X,.478)*Basis(Z,.48))
		_peg(float_tab-Z*.025,-Z,.014,.007,BRASS)
		# Folded tent ends, tied back to reveal a dark inset panel.
		c._grid(22,5,func(u:float,v:float):
			var t:=PI*(u if s>0. else 1.-u)
			var edge:Vector3=roof.call(s,t)
			edge.y=.38+(edge.y-.38)*(.014+.977*v)
			edge.x=s*(.294-.022*sin(PI*v))
			return edge,"b4986a",TWILL,false)
		_rod(Vector3(s*.306,.397,-1.19),Vector3(s*.306,.397,-.575),.012,BELT,HIDE)
		_rod(Vector3(s*.409,.354,-1.198),Vector3(s*.413,.468,-1.171),.023,BRASS)
		_headlight(Vector3(s*.417,.493,-1.168),.096,FRONT,IRON)
	var patch:=Vector3(0.,.633,-1.046)
	var face:=Basis(-X,Y*.674+Z*.739,Y*.739-Z*.674)
	_mountain(patch+face.z*.01,.086,face)
	for j in 5:
		_box(Vector3(0.,.31+j*.016,-1.247),Vector3(.094,.004,.004),GOLD,METAL,.003)

func _luggage()->void:
	_box(Vector3(0.,.357,-.045),Vector3(.438,.127,1.137),"884328",HIDE,.04)
	_valise(Vector3(0.,.455,-.943),Vector3(.452,.202,.286),"a85b34","592d21",FRONT)
	_valise(Vector3(0.,.83,.718),Vector3(.405,.381,.201),"80432d","4c291d")
	_squab(Vector3(0.,.681,.421),Vector3(.293,.237,.118),"9e3c23")
	for s:float in SIDES:
		_box(Vector3(s*.397,.477,-.008),Vector3(.049,.162,.932),"a15832",HIDE,.034)
		_box(Vector3(s*.393,.604,-.015),Vector3(.061,.045,.887),"b16a3d",HIDE,.021)
		_box(Vector3(.255*s,.827,.719),Vector3(.028,.388,.218),"c6844b",HIDE,.021)
		if close:
			_seam(Vector3(.445*s,.537,-.556),Vector3(.445*s,.537,.598),"dbad77",.0021,.034)
			_seam(Vector3(.255*s,.859,.939),Vector3(.255*s,1.17,.939),"f1c38b",.0022,.031)
			_wire([Vector3(.445*s,.503,-.412),Vector3(.466*s,.511,-.381),Vector3(.466*s,.518,-.295),Vector3(.445*s,.525,-.256)],.008,GOLD,METAL,X)
		_buckle(Vector3(.255*s,.832,.943))
		var side:=STARBOARD if s>0 else PORT
		_mountain(Vector3(.448*s,.461,-.14),.087,side*Basis(Z,.183*s))
		_mountain(Vector3(.448*s,.478,.32),.072,side*Basis(Z,-.253*s),true)
		_mountain(Vector3(.408*s,1.059,.658),.058,side*Basis(Z,.084*s))
		_box(Vector3(.412*s,.86,.684),Vector3(.006,.068,.037),"aac4b0",TWILL,.004)
		if close:
			for j in 4:
				var ink:=Vector3(.42*s,.89-.013*j,.658)
				_rod(ink,ink+Z*(.036+.01*(j%2)),.0024,BELT,HIDE)
			_worn(Vector3(.448*s,.339,.17),side,.441,"da9e6f")
		for j:float in SIDES:
			var hinge:=Vector3(.45*s,.56,.317*j)
			_box(hinge,Vector3(.01,.026,.053),BRASS,METAL,.006)
			_rod(hinge-Z*.053,hinge+Z*.053,.013,GOLD)
			_peg(hinge+Y*.014,X*s,.006,.013,IRON)
	_pole(Vector3(-.392,.592,.775),Vector3(-.534,1.527,1.008),"e9cd93",.358,-1.)
	_mountain(Vector3(.059,.631,.928),.102,Basis(Z,-.177))
	_mountain(Vector3(-.14,1.03,.923),.067,Basis(Z,.148),true)
	# The open guide has a bound spine and pages curling toward the dashboard.
	for s:float in SIDES:
		var b:=Basis(X,.143)*Basis(Z,s*.227)
		var p:=Vector3(.196*s,.727,-.902)
		_box(p,Vector3(.206,.019,.311),"983522",HIDE,.01,b)
		_box(p+b.y*.035,Vector3(.19,.021,.295),IVORY,TWILL,.014,b)
		_box(p+b.y*.056,Vector3(.18,.006,.279),"ebc883",HIDE,.004,b)
		_mountain(p+b.y*.066,.088,b*TOP*Basis(Z,.26*s),s>0.)
		if close:
			for j in 4:
				var row:=p+b.y*.064+b.z*(.116+.027*j)
				_rod(row-b.x*.119,row+b.x*(.1-.017*(j%2)),.0028,BELT,HIDE)
			var crayon:=Vector3(.366+.032*s,.896,-.688-.069*s)
			_rod(crayon,crayon+Y*.035,.021,IVORY,ENAMEL)
			_rod(crayon+Y*.035,crayon+Y*.068,.021,CHILI if s<0 else INK,ENAMEL,.013)
		_rod(Vector3(.354,.582,-.558),Vector3(.366+.032*s,.896,-.688-.069*s),.019,CHILI if s<0 else INK)
		_rod(Vector3(.354,.605,-.548),Vector3(.375,.756,-.606),.028,BELT,HIDE)
	_rod(Vector3(-.379,1.106,.86),Vector3(-.436,1.106,.86),.014,BRASS)
	var photoframe:=Vector3(-.394,.726,-.152)
	var photo_face:=PORT*Basis(X,-.051)*Basis(Z,-.114)
	_box(photoframe,Vector3(.097,.091,.019),HICKORY,TIMBER,.012,photo_face)
	_mountain(photoframe+photo_face.z*.021,.08,photo_face)
	_rod(photoframe-Y*.081,photoframe-Y*.132,.015,HICKORY,TIMBER)
	var a:=Vector3(-.422,.611,.274)
	_rod(a,a+Y*.167,.085,"6daba9",ENAMEL)
	_ball(a+Y*.152,Vector3(.084,.079,.084),"78b9b6",ENAMEL)
	_peg(a+Y*.21,Y,.038,.039,ALUMINUM)
	_rod(a+Y*.03,a+Y*.066,.087,BELT,HIDE)
	_buckle(a+Y*.048-X*.091,.024,PORT)
	_wire([Vector3(-.146,1.202,.738),Vector3(-.104,1.264,.721),Vector3(.104,1.264,.721),Vector3(.146,1.202,.738)],.016,HICKORY,HIDE)
	_box(Vector3(0.,.679,-.894),Vector3(.021,.044,.252),"9a4d2b",HIDE,.013,Basis(X,.145))
	_rod(Vector3(-.325,.655,-.933),Vector3(-.318,.738,-.968),.012,BRASS)
	_rod(Vector3(.325,.655,-.933),Vector3(.318,.738,-.968),.012,BRASS)
	_mountain(Vector3(.224,.382,-1.237),.052,FRONT*Basis(Z,.029))
	_rod(Vector3(-.372,1.143,.66),a+Y*.088,.013,BELT,HIDE)
	_box(Vector3(-.429,.721,.081),Vector3(.029,.096,.092),"f3d9ad",HIDE,.011,Basis(X,.123))
	_rod(Vector3(-.458,.779,.004),Vector3(-.458,.755,.111),.003,"b76933",HIDE)

func _service_truck()->void:
	var paint:="e19253"
	_deck(.419,-1.125,1.101,HICKORY)
	_box(Vector3(0.,.482,-.94),Vector3(.443,.197,.338),paint,ENAMEL,.114)
	_box(Vector3(0.,.632,-.902),Vector3(.336,.081,.346),"f3b16a",ENAMEL,.074)
	_box(Vector3(0.,.508,-1.214),Vector3(.249,.146,.057),"b27341",METAL,.036)
	_box(Vector3(0.,.502,-1.246),Vector3(.224,.129,.042),INK,HIDE,.029)
	for j in range(-4,5):
		_rod(Vector3(.048*j,.397,-1.288),Vector3(.048*j,.61,-1.288),.008,ALUMINUM)
	_box(Vector3(0.,.67,-1.239),Vector3(.226,.019,.02),ALUMINUM,METAL)
	_rod(Vector3(0.,.711,-1.209),Vector3(0.,.711,-.584),.009,ALUMINUM)
	_box(Vector3(0.,.291,-1.27),Vector3(.543,.059,.068),ALUMINUM,METAL,.027)
	_rod(Vector3(-.202,.421,-1.341),Vector3(.202,.421,-1.341),.035,IRON)
	for j in range(-7,8):
		var x:=.019*j
		_wire([Vector3(x,.253,-1.307),Vector3(x,.307,-1.371),Vector3(x,.538,-1.372),Vector3(x,.585,-1.292)],.011,"e0bf84",TWILL,X)
	for s:float in SIDES:
		_headlight(Vector3(.381*s,.541,-1.272),.103,FRONT,ALUMINUM)
		_peg(Vector3(.364*s,.398,-1.243),-Z,.039,.022,BRASS)
		_peg(Vector3(.364*s,.398,-1.264),-Z,.028,.006,"ff8822",ENAMEL)
		_peg(Vector3(.404*s,.292,-1.338),-Z,.02,.012,IRON)
		_rod(Vector3(.272*s,.681,-.857),Vector3(.451*s,.79,-.919),.008,IRON)
		_ball(Vector3(.45*s,.793,-.919),Vector3(.064,.056,.019),ALUMINUM,METAL,Basis(Y,-s*.351))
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
	_rod(Vector3(-.415,.746,.73),Vector3(-.478,.744,.73),.016,BRASS)
	for s:float in SIDES:
		_rod(Vector3(.471*s,.358,.005),Vector3(.471*s,.358,.247),.054,"808363",ENAMEL)
		for k in 2:
			var z:=.04+k*.168
			_rod(Vector3(.471*s,.358,z),Vector3(.471*s,.358,z+.021),.058,BRASS)
			_rod(Vector3(.471*s,.331,z),Vector3(.393*s,.331,z),.017,BRASS)
		_peg(Vector3(s*.414,.693,1.054),Z,.015,.028,GOLD)
		_peg(Vector3(s*.414,.571,1.054),Z,.015,.028,GOLD)
	_mountain(Vector3(.193,.691,1.083),.063,Basis(Z,.15))
	for s:float in SIDES:
		_box(Vector3(.467*s,.743,.879),Vector3(.024,.114,.193),"9d603a",TIMBER,.023)
		var face:=STARBOARD if s>0 else PORT
		_mountain(Vector3(.493*s,.786,.787),.063,face*Basis(Z,.142))
		_peg(Vector3(.49*s,.769,.958),X*s,.049,.005,"bca374",METAL)
		_pine(Vector3(.496*s,.769,.958),face,.078,PINE)
		for j in range(-2,3):
			var pt:=Vector3(.443*s,.506,-.873+j*.049)
			_rod(pt-Y*.036,pt+Y*.033-Z*.013,.005,"6f361f",HIDE)
	if close:
		for j in range(-3,4):
			var pt:=Vector3(.045*j,.669,-1.261)
			_peg(pt,-Z,.01,.007,"4b3930")
		_worn(Vector3(0.,.258,-1.339),FRONT,.467,"765644")
		for j in 6:
			var pt:=Vector3(.0,.421+.031*j,-1.29)
			_rod(pt-X*.209,pt+X*.209,.006,"685745",METAL)
		for side:float in SIDES:
			for j in 5:
				var y:=.348+j*.042
				_rod(Vector3(side*.136,y,-1.372),Vector3(side*.207,y+.007,-1.323),.006,"c39867",TWILL)
	# Little enamel camp mug on the hood.
	_rod(Vector3(-.051,.706,-.883),Vector3(-.051,.824,-.883),.068,LINEN,ENAMEL)
	_hoop(Vector3(-.131,.798,-.885),Basis.IDENTITY,.039,.009,LINEN,ENAMEL)
	_hoop(Vector3(-.051,.824,-.883),TOP,.068,.007,IRON)
	_peg(Vector3(-.051,.824,-.883),Y,.06,.003,"603420",HIDE)


func _plank(s:float,h:float,t:float,pad:=0.)->Vector3:
	var x:=2.*t-1.
	var curve:=x*x
	# Tuck in the forward gunwale by the steered wheels under compression.
	var taper:=.033*(1.-smoothstep(.193,.37,t))*smoothstep(.05,.173,t)
	var width:=(.465-.411*curve*curve-taper)*(.739+.267*sqrt(h))
	var flare:=curve*curve
	var depth:=.264+.389*h+(.069+.208*h)*flare
	var stem:=1.131+.086*h+.119*flare*sin(PI*h)
	if x<0.:depth+=.041*curve
	return Vector3(s*(width+pad),depth,-.031+x*stem)

func _canoe()->void:
	_deck(.315,-.818,.819,"ad6839",.37)
	_rod(Vector3(0.,.337,-.97),Vector3(0.,.498,-1.242),.047,OAK,TIMBER)
	_beam(Vector3(0.,.351,-.775),Vector3(0.,.488,-1.176),.034,.084,OAK,TIMBER,X)
	_box(Vector3(0.,.423,.73),Vector3(.214,.037,.24),OAK,TIMBER)
	_box(Vector3(0.,.406,-.701),Vector3(.205,.041,.161),HONEY,CROSSCUT)
	var colors:=["93411f","b86229","c3733d","c78649","ca8443","e19e55","d9944d"]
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
		var forward:=PackedVector3Array()
		var aft:=PackedVector3Array()
		for j in 17:
			var u:=j/16.
			var a:=_plank(s,u,0.)
			var d:=_plank(s,u,1.)
			forward.append(Vector3(.039*s,a.y,a.z))
			aft.append(Vector3(.039*s,d.y,d.z))
		_wire(forward,.042,"cb8741",TIMBER,X)
		_wire(aft,.042,"bd7933",TIMBER,X)
		# The race number faces outward from the curved plank above the axle.
		var t:=.267
		var q:=_plank(s,.679,t,.023)
		var normal:=(X*s-.221*Z-.18*Y).normalized()
		var tangent:=Y.cross(normal).normalized()
		var roundel:=Basis(tangent,normal.cross(tangent),normal)
		_rod(q-normal*.018,q+normal*.002,.106,IVORY,HIDE)
		_digit(q+normal*.006,roundel,4,.0142,"bf4a13")
		# Slender plank knees, bolted through the top rail at each end.
		for low:float in [.084,.903]:
			var knee:=PackedVector3Array()
			for j in 9:
				var u:=j/8.
				var pos:=_plank(s,u,low+.012*u,.007)
				knee.append(pos)
			_wire(knee,.021,"aa642c",TIMBER,Z)
			_peg(knee[7],X*s,.014,.016,BRASS)
		if close:
			_worn(_plank(s,.887,.548,.007),STARBOARD if s>0 else PORT,.141,"995433")
	c._grid(18,4,func(u:float,v:float):
		var sample:=_plank(0.,u,0.)
		return Vector3((v-.5)*.094,sample.y,sample.z-.013),"d48b47",TIMBER,false)
	c._grid(18,4,func(u:float,v:float):
		var sample:=_plank(0.,1.-u,1.)
		return Vector3((v-.5)*.094,sample.y,sample.z+.013),"c17936",TIMBER,false)
	_rod(Vector3(.059,.926,-1.229),Vector3(-.059,.926,-1.229),.029,HONEY,TIMBER)
	_rod(Vector3(0.,.897,-1.253),Vector3(0.,1.023,-1.239),.021,IRON)
	_headlight(Vector3(0.,1.068,-1.238),.074,FRONT,IRON)
	_wire([Vector3(-.22,.337,-.918),Vector3(-.136,.294,-1.147),Vector3(0.,.311,-1.247),Vector3(.136,.294,-1.147),Vector3(.22,.337,-.918)],.022,ALUMINUM,METAL,Y)
	_box(Vector3(0.,.546,.429),Vector3(.308,.127,.06),BELT,HIDE,.051)
	_box(Vector3(.332,.687,.68),Vector3(.058,.064,.067),"424341",METAL,.024)
	for j in 3:_peg(Vector3(.367,.668+j*.027,.74),Z,.009,.008,CHILI if j else HONEY)
	_pole(Vector3(.27,.574,.765),Vector3(.315,1.003,.876),"e9a923",.22)
	# Lash one paddle to the right-hand gunwale, below the driver's arm.
	_rod(Vector3(.465,.515,-.225),Vector3(.479,.559,.496),.015,"d59642",TIMBER)
	var blade:=func(u:float,v:float):
		var angle:=TAU*u
		var shoulder:=smoothstep(0.,.349,v)*(.986-.552*smoothstep(.556,1.,v))
		var across:=.011+.065*shoulder
		return Vector3(.467+.019*sin(angle),.518+across*cos(angle),-.327+.286*v)
	c._grid(14,12,blade,"db8941",TIMBER)
	_rod(Vector3(.486,.52,-.311),Vector3(.49,.518,-.069),.004,"ebb869",TIMBER)
	_ball(Vector3(.476,.558,.477),Vector3(.016,.037,.04),OAK,TIMBER)
	for z:float in [.107,.367]:
		_rod(Vector3(.431,.54,z),Vector3(.475,.54,z),.021,BELT,HIDE)
		_hoop(Vector3(.476,.539+.04*z,z),Basis.IDENTITY,.022,.008,HICKORY,HIDE)
		_rod(Vector3(.453,.52,z),Vector3(.453,.631,z),.011,"c79350",TWILL)
	for z:float in [-.015,.377]:
		_wire([Vector3(.397,.614,z),Vector3(.426,.664,z),Vector3(.494,.66,z)],.013,HONEY,TWILL)
		_hoop(Vector3(.464,.657,z),Basis.IDENTITY,.022,.006,BELT,HIDE)

func _crown(t:float,x:float,pad:=0.)->Vector3:
	return Vector3(x,.539+(.238+pad)*sin(t),-.935+(.274+pad)*cos(t))

func _star_chest()->void:
	var blue:="112532"
	_deck(.418,-1.188,.99,"b27749")
	_box(Vector3(0.,.449,-.935),Vector3(.394,.145,.277),blue,TIMBER,.034)
	_box(Vector3(0.,.542,-.935),Vector3(.391,.009,.282),"111e2c",METAL)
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
		_headlight(Vector3(x*.801,.432,-1.237),.093)
		_rod(Vector3(s*.392,.325,-1.229),Vector3(s*.392,.346,-1.09),.021,BRASS)
		_rod(Vector3(.244*s,.34,.55),Vector3(.241*s,.863,.536),.024,OAK,TIMBER)
	_rod(Vector3(-.412,.313,-1.242),Vector3(.412,.313,-1.242),.025,BRASS)
	# Hand-hammered hasp with clipped corners over the lid joint.
	var hasp:=Vector3(0.,.555,-1.229)
	_box(hasp,Vector3(.058,.052,.014),BRASS,METAL,.011)
	_box(hasp+Y*.024,Vector3(.071,.034,.016),GOLD,METAL,.014)
	_box(hasp-Y*.029,Vector3(.037,.046,.017),GOLD,METAL,.009)
	_peg(hasp-Z*.021-Y*.031,-Z,.014,.007,INK,HIDE)
	_rod(hasp-Y*.033-Z*.024,hasp-Y*.052-Z*.024,.008,INK,HIDE)
	_rod(Vector3(-.39,.539,-1.218),Vector3(.39,.539,-1.218),.005,GOLD)
	for s:float in SIDES:
		_box(Vector3(.326*s,.355,-1.229),Vector3(.056,.043,.023),BRASS,METAL,.016)
		_peg(Vector3(.328*s,.411,-1.223),-Z,.011,.016,GOLD)
		for j in 3:_peg(Vector3(.369*s,.428+j*.056,-1.214),-Z,.008,.007,GOLD)
		for j in 2:
			var joint:=Vector3(.17*s+.018*j,.321,-1.247)
			_hoop(joint,STARBOARD,.026,.008,COPPER)
		_box(Vector3(.39*s,.347,-.951),Vector3(.012,.061,.228),RUSSET,HIDE,.011)
		if close:
			for j in 8:
				var at:=_crown(PI*(.094+j*.115),.326*s,.02)
				_dot(at,.007,"f7c16a")
			var stars:=[Vector2(.221,.482),Vector2(.142,.368),Vector2(.043,.473)]
			for j in 3:
				var uv:Vector2=stars[j]
				_stamp(Vector3(uv.x*s,uv.y,-1.216),FRONT,.023 if j!=1 else .033,"d89e42")
	_peg(Vector3(0.,.589,-1.24),-Z,.028,.013,BRASS)
	_peg(Vector3(0.,.589,-1.254),-Z,.009,.006,INK)
	for s:float in SIDES:
		if close:
			var edge:=Vector3(.396*s,.569,-.928)
			var points:=PackedVector3Array()
			for j in 5:
				var q:=edge+Vector3(0.,.077*sin(1.072*j),-.17+.08*j)
				points.append(q)
				_stamp(q,STARBOARD if s>0. else PORT,.033 if j%2 else .021,"eab64b")
			_wire(points,.0027,"ffc47a",METAL,X)
	var path:=PackedVector3Array()
	for i in 7:
		var p:=_crown([2.826,2.562,2.827,2.174,1.834,2.54,2.291][i],-.233+i*.077,.008)
		path.append(p)
		var angle:=(p-Vector3(p.x,.539,-.935)).normalized()
		_stamp(p,Basis(X,angle.cross(X),angle),.026 if i%2 else .047,"efb542")
		if close:
			var ast:=_crown(1.426+fmod(i*.981,1.614),-.237+i*.063,.002)
			var d:=(ast-Vector3(ast.x,.539,-.935)).normalized()
			_stamp(ast,Basis(X,d.cross(X),d),.016,"c78734")
		if close:
			var axis:=(p-Vector3(p.x,.539,-.935)).normalized().cross(X)
			_rod(p-axis*.027,p+axis*.027,.004,"ffda79")
	if close:_wire(path,.0026,HONEY,METAL,Y)
	_box(Vector3(0.,.689,.446),Vector3(.312,.265,.059),"d7b787",TWILL,.051)
	_squab(Vector3(0.,.671,.361),Vector3(.269,.191,.043),"cf9f68")
	_box(Vector3(0.,.799,.515),Vector3(.273,.022,.019),OAK,CROSSCUT)
	for s:float in SIDES:
		_peg(Vector3(.233*s,.799,.543),Z,.012,.011,GOLD)
		_beam(Vector3(.39*s,.566,-1.211),Vector3(.39*s,.566,-.659),.014,.013,BELT,HIDE)
		_peg(Vector3(.389*s,.475,-.745),s*X,.012,.011,BRASS)
		_peg(Vector3(.389*s,.475,-1.125),s*X,.012,.011,BRASS)
	_box(Vector3(0.,.511,.72),Vector3(.31,.126,.17),"b84224",ENAMEL,.064)
	# Brass constellation inlay on the lantern rack echoes the hood.
	for i in 5:
		_stamp(Vector3(.089*(i-2),.547,.893),Basis.IDENTITY,.047 if i==2 else .023,"f3bc54")
	_rod(Vector3(-.18,.549,.891),Vector3(.18,.549,.891),.002,GOLD)
	_box(Vector3(0.,.676,.696),Vector3(.35,.034,.213),OAK,CROSSCUT)
	_wire([Vector3(.297,.709,.551),Vector3(.309,1.031,.659),Vector3(.346,1.084,.874),Vector3(.346,1.063,.906),Vector3(.346,1.04,.921)],.017,BRASS,METAL,X)
	_rod(Vector3(.297,.694,.551),Vector3(.299,.763,.578),.033,HICKORY,TIMBER)
	_dot(Vector3(.346,1.04,.921),.018,IRON)
	_pole(Vector3(.215,.511,.576),Vector3(.39,1.427,.632),"b64a27",.314)

func _dart(a:float,v:float,pad:=0.)->Vector3:
	var gain:=pow(v,.469)
	var width:=.412*gain+.009
	var height:=.191*gain+.008
	# The lower shell has a squarer section by the axle. Its rounded keel
	# folds up to meet the razor line without leaving the viewer an open edge.
	var x:=sin(a)
	var y:=cos(a)
	if y<0.:
		var e:=.52-.176*gain
		x=signf(x)*pow(absf(x),e)
		y=-pow(-y,e+.141)
		height+=.072*gain
	return Vector3(-(width+pad)*x,.431+.09*v+(height+pad)*y,-1.396+v*.815)


func _streamliner()->void:
	var ivory:="d7c39d"
	var red:="bc3123"
	_deck(.378,-.936,.976,HICKORY,.332)
	c._grid(32,18,func(u,v):return _dart(u*TAU,v),ivory,ENAMEL)
	c._grid(8,18,func(u,v):return _dart((u-.5)*.584,v,.004),red,ENAMEL,false)
	# Fold line, copper fasteners and five stained veneers beneath the prow.
	for s:float in SIDES:
		var seam:=PackedVector3Array()
		var pipe:=PackedVector3Array()
		for j in 20:
			seam.append(_dart(1.566*s,j/19.,.004))
			pipe.append(_dart(.31*s,j/19.,.004))
		_wire(seam,.005,"a67544",METAL,Y)
		_wire(pipe,.003,"d3a76b",METAL,X)
		for j in 9:_dot(_dart(1.681*s,.127+.107*j,.004),.006,BRASS)
	for j in 5:
		c._grid(4,14,func(u:float,v:float):
			return _dart(1.604+(j+u*.993)*.615,v*.368,.004),"814225" if j%2 else "a56238",TIMBER,false)
	# Roundel on the compound nose with a tangent enamel number.
	var nose:=_dart(0.,.54,.013)
	var disc:=Basis(X,-1.847)
	_peg(nose-disc.z*.032,disc.z,.108,.031,IVORY,ENAMEL)
	_digit(nose,disc*Basis(Z,PI),6,.014,INK)
	_box(Vector3(0.,.354,.185),Vector3(.4,.117,.796),ivory,ENAMEL,.055)
	for s:float in SIDES:
		_box(Vector3(.383*s,.473,.203),Vector3(.038,.118,.786),ivory,ENAMEL,.032)
		for y:float in [.323,.409]:
			_rod(Vector3(.41*s,y,-.555),Vector3(.41*s,y,.976),.007,"b3a587",METAL)
		_rod(Vector3(.402*s,.283,-.561),Vector3(.402*s,.283,.927),.015,"986338",TIMBER)
		var patch:=_dart(.47*s,.969,.001)
		_rod(patch,patch+Z*.121-Y*.076,.014,BRASS)
		for t:float in [1.776,2.191]:
			var edging:=PackedVector3Array()
			for j in 15:
				edging.append(_dart(-t*s,.368+.632*j/14.,.005))
			_wire(edging,.005,"a9946b",METAL,Y)
		_rod(Vector3(.42*s,.332,-.575),Vector3(.42*s,.576,-.574),.007,"ae8054",METAL)
		var face:=STARBOARD if s>0. else PORT
		_worn(Vector3(.424*s,.401,.056),face,.434,"895c34")
		_peg(Vector3(.317*s,.74,.693),X*s,.063,.012,"c8452d",ENAMEL)
		_stamp(Vector3(.329*s,.74,.693),face,.047,IVORY)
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
	_peg(Vector3(0.,.705,.919),Z,.098,.145,ALUMINUM)
	_peg(Vector3(0.,.705,1.061),Z,.088,.007,INK,HIDE)
	_rod(Vector3(-.038,.787,1.083),Vector3(-.038,.793,1.129),.013,BRASS)
	_windshield(.699,-.685,.205,.092)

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
	var hide:="a86537"
	_deck(.427,-1.207,.993)
	_box(Vector3(0.,.346,.218),Vector3(.44,.074,.774),hide,HIDE,.036)
	for s:float in SIDES:
		_box(Vector3(.396*s,.444,.266),Vector3(.049,.171,.736),hide,HIDE,.024)
		_box(Vector3(.396*s,.606,.267),Vector3(.057,.043,.734),"c68c57",HIDE,.022)
		# The case narrows into the camera standard beside the front tires.
		var front:=Vector3(.323*s,.46,-.678)
		var rear:=Vector3(.395*s,.46,-.441)
		_beam(front,rear,.041,.156,hide,HIDE)
		_beam(front+Y*.144,rear+Y*.144,.046,.041,"d2995c",HIDE)
		_peg(front+X*s*.042,X*s,.025,.011,BRASS)
	_box(Vector3(0.,.5,.693),Vector3(.392,.11,.314),"c79252",HIDE,.025)
	_box(Vector3(0.,.638,-.694),Vector3(.359,.284,.064),OAK,TIMBER,.023)
	_box(Vector3(0.,.636,-.763),Vector3(.308,.248,.03),INK,HIDE,.017)
	# Each fold has an inset valley and a broad outward facing pleat.
	for j in 6:
		for k in 2:
			c._grid(32,1,func(u:float,v:float):
				var z:float=j+(k+v)*.5
				var lip:float=.027*(v if k==0 else 1.-v)
				var a:=TAU*u
				var x:=signf(cos(a))*pow(absf(cos(a)),.365)
				var y:=-signf(sin(a))*pow(absf(sin(a)),.365)
				return Vector3((.289-z*.013+lip)*x,.617+(.204-z*.008+lip)*y,-.786-.055*z),"302e32" if k else "151421",HIDE)
	_box(Vector3(0.,.615,-1.133),Vector3(.257,.216,.027),HICKORY,CROSSCUT,.023)
	_box(Vector3(0.,.615,-1.159),Vector3(.222,.181,.014),"985126",CROSSCUT,.009)
	# A stepped brass barrel, dark glass and a small reflected crescent.
	var p:=Vector3(0.,.615,-1.168)
	_peg(p,-Z,.151,.048,BRASS)
	_hoop(p-Z*.039,FRONT,.144,.009,"ffd38c")
	_hoop(p-Z*.057,FRONT,.122,.01,"352527")
	_peg(p-.042*Z,-Z,.126,.091,INK)
	_peg(p-.131*Z,-Z,.138,.041,GOLD)
	_peg(p-.172*Z,-Z,.116,.011,HICKORY)
	_hoop(p-Z*.174,FRONT,.13,.008,"f1bc64")
	_hoop(p-Z*.183,FRONT,.105,.006,"d79444")
	_peg(p-.181*Z,-Z,.097,.011,"071426",METAL)
	_ball(p-.193*Z+Vector3(.037,.039,0.),Vector3(.012,.014,.003),"87afcf",ENAMEL)
	_ball(p-.193*Z+Vector3(.015,.049,0.),Vector3(.006,.006,.002),"c3ece5",ENAMEL)
	_peg(p-Z*.194,-Z,.045,.003,"090d16",METAL)
	if close:
		for j in 4:_hoop(p-Z*(.055+j*.019),FRONT,.126,.004,BRASS)
		for j in 7:
			var a:=TAU*j/7.
			_rod(p-Z*.194+Vector3(cos(a),sin(a),0.)*.087,p-Z*.194+Vector3(cos(a+.626),sin(a+.626),0.)*.052,.003,"493e39")
		for j in 40:
			var dir:=Vector3(cos(TAU*j/40.),sin(TAU*j/40.),0.)
			_rod(p-Z*.137+dir*.14,p-Z*.168+dir*.14,.0024,"80512c" if j%2 else "efb550")
	for s:float in SIDES:
		_box(Vector3(.243*s,.626,-1.105),Vector3(.018,.231,.035),ALUMINUM,METAL)
		_rod(Vector3(.257*s,.42,-1.123),Vector3(.297*s,.583,-.8),.013,ALUMINUM)
		for y:float in [.45,.798]:_peg(Vector3(.196*s,y,-1.159),-Z,.021,.024,GOLD)
		_peg(Vector3(.245*s,.587,-1.098),X*s,.046,.032,ALUMINUM)
		for j:float in SIDES:
			var q:=Vector3(.451*s,.511,.091+.333*j)
			_box(q,Vector3(.019,.127,.029),BELT,HIDE)
			_peg(q+Y*.091,X*s,.012,.021,GOLD)
			_peg(q-Y*.093,X*s,.006,.021,IRON)
			_box(q+Y*.083,Vector3(.026,.039,.044),"824624",HIDE,.014)
			_rod(q-Y*.106+X*.018*s-Z*.026,q-Y*.106+X*.018*s+Z*.026,.004,"bf835b",HIDE)
			_buckle(q+X*s*.027,.031,STARBOARD if s>0 else PORT)
		var photo:=Vector3(.305*s,.884,-.796)
		_box(photo+Z*.034,Vector3(.017,.047,.043),BELT,HIDE,.008)
		if s<0.:
			_rod(photo+Z*.021,Vector3(-.299,.944,-.823),.015,BRASS)
		else:_mountain(photo,.086,FRONT*Basis(Z,s*.161),true)
		_peg(photo+Y*.041,-Z,.011,.021,GOLD)
		_peg(Vector3(.242*s,.816,-1.144),-Z,.017,.022,ALUMINUM)
		var base:=Vector3(.358*s,.645,.726)
		for j in 3:
			var cup:=base-Z*.105*j
			_peg(cup,Y,.044,.139-.025*j,CHILI if j==0 else HONEY,ENAMEL)
			_peg(cup+Y*(.135-.025*j),Y,.046,.016,INK)
		var postcard:=Vector3(.38*s,.736,.733)
		var mount:=(STARBOARD if s>0. else PORT)*Basis(Z,.137*s)
		_mountain(postcard+X*.025*s,.144,mount,s>0.)
		_box(postcard+X*.017*s,Vector3(.009,.104,.011),OAK,TIMBER,.005)
		_peg(postcard+X*.031*s-Y*.074,X*s,.011,.011,GOLD)
		_worn(Vector3(.447*s,.354,.153),STARBOARD if s>0 else PORT,.516,"dbaf75")
		_peg(Vector3(.245*s,.536,-1.074),X*s,.039,.042,BRASS)
		_rod(Vector3(.278*s,.54,-1.097),Vector3(.29*s,.436,-.753),.013,HONEY)
		_rod(Vector3(.27*s,.398,-1.155),Vector3(.31*s,.421,-.761),.014,GOLD)
		_rod(Vector3(.377*s,.61,.729),Vector3(.398*s,.674,.738),.014,BRASS)
		_seam(Vector3(.447*s,.55,-.345),Vector3(.447*s,.55,.86),IVORY,.002,.031)
		_peg(Vector3(.248*s,.671,-1.164),-Z,.016,.016,ALUMINUM)
	_peg(Vector3(.14,.752,-1.176),-Z,.032,.026,ALUMINUM)
	_peg(Vector3(.14,.752,-1.204),-Z,.021,.009,"badae2",ENAMEL)
	_peg(Vector3(.184,.902,-.715),Y,.04,.134,"ad3725",ENAMEL)
	_peg(Vector3(.184,1.003,-.715),Y,.043,.039,IVORY,ENAMEL)
	_peg(Vector3(.184,1.04,-.715),Y,.042,.008,INK)
	_rod(Vector3(.259,.903,-.696),Vector3(.308,1.095,-.749),.008,IRON)
	_ball(Vector3(.308,1.095,-.749),Vector3(.029,.042,.03),"923928",HIDE)
	_box(Vector3(0.,.599,.452),Vector3(.361,.052,.047),BELT,HIDE,.021)

func _cooler()->void:
	_deck(.44,-1.182,1.026)
	var p:=Vector3(0.,.568,-.909)
	_box(p,Vector3(.417,.233,.303),"da431c",ENAMEL,.067)
	_box(p+Y*.194,Vector3(.423,.018,.308),BELT,HIDE,.014)
	_box(p+Y*.236,Vector3(.431,.059,.312),"f8e8c7",ENAMEL,.043)
	_box(p+Vector3(0.,.182,-.312),Vector3(.052,.091,.018),BRASS,METAL,.014)
	_peg(p+Vector3(0.,.167,-.331),-Z,.019,.009,IRON)
	_rod(p+Vector3(-.056,.234,-.334),p+Vector3(.056,.234,-.334),.014,"d3a461")
	_box(p+Vector3(0.,.137,-.337),Vector3(.025,.041,.007),ALUMINUM,METAL,.005)
	_peg(p+Vector3(0.,.128,-.344),-Z,.008,.003,IRON)
	_worn(p+Vector3(0.,.158,-.306),FRONT,.293,"b27a47")
	for s:float in SIDES:
		var latch:=p+Vector3(s*.418,.093,.012)
		_peg(latch,X*s,.036,.021,ALUMINUM)
		_rod(latch-X*.017*s-Z*.23,latch+X*.011*s-Z*.198,.015,ALUMINUM)
		_rod(latch-X*.017*s+Z*.23,latch+X*.011*s+Z*.198,.015,ALUMINUM)
		_rod(latch+X*.011*s-Z*.198,latch+X*.011*s+Z*.198,.015,ALUMINUM)
	_wire([p+Vector3(-.089,.285,0.),p+Vector3(-.084,.335,0.),p+Vector3(.084,.335,0.),p+Vector3(.089,.285,0.)],.009,ALUMINUM)
	_wire([p+Vector3(-.342,.063,-.3),p+Vector3(-.293,-.158,-.386),p+Vector3(-.198,-.202,-.396),p+Vector3(.198,-.202,-.396),p+Vector3(.293,-.158,-.386),p+Vector3(.342,.063,-.3)],.019,BRASS,METAL)
	# Through-pin at the bend in the cooler bail carries the enamel mug.
	_wire([Vector3(.222,.375,-1.303),Vector3(.217,.391,-1.344),Vector3(.251,.374,-1.346),Vector3(.262,.369,-1.313)],.007,ALUMINUM)
	_box(Vector3(0.,.292,-1.257),Vector3(.488,.061,.052),"af7241",CROSSCUT)
	for s:float in SIDES:
		_peg(p+Vector3(.34*s,.059,-.289),-Z,.032,.029,GOLD)
		if s<0.:
			var jar:=p+Vector3(-.31,.19,-.36)
			_wire([jar+Y*.023,jar+Y*.041-Z*.005,jar+Z*.035+Y*.041,jar+Z*.046+Y*.025],.005,IRON,METAL,X)
			_peg(jar,-Y,.044,.116,"42566e",ENAMEL)
			_peg(jar,Y,.024,.017,INK)
		_rod(Vector3(.454*s,.352,-.394),Vector3(.454*s,.352,.356),.076,IVORY,TWILL)
		_hoop(Vector3(.454*s,.352,-.394),Basis.IDENTITY,.068,.006,BELT,HIDE)
		for j:float in SIDES:
			var z:=.234*j
			_rod(Vector3(.454*s,.352,z-.013),Vector3(.454*s,.352,z+.013),.082,BELT,HIDE)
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
	for i in 3:
		var box_pos:=Vector3(.452,.469,-.113+.173*i)
		_peg(box_pos,Y,.071,.155,["d59732",LINEN,CHILI][i],ENAMEL)
		_peg(box_pos+Y*.155,Y,.074,.023,BRASS)
		_peg(box_pos+Y*.177,Y,.026,.022,IRON)
	_rod(Vector3(.451,.469,-.362),Vector3(.44,1.496,.869),.017,HICKORY,TIMBER)
	_ball(Vector3(.453,.651,-.15),Vector3(.024,.061,.243),"ac5c2e",TIMBER,Basis(X,-.679))
	_rod(Vector3(.41,.452,.342),Vector3(.419,1.597,.689),.017,OAK,TIMBER)
	for j in 2:
		var railing:=Vector3(.521,.561+.057*j,-.242)
		_rod(railing,railing+Z*.541,.006,BRASS)
		_rod(railing-X*.048-Y*.096,railing,.007,BRASS)
		_rod(railing-X*.048-Y*.096+Z*.541,railing+Z*.541,.007,BRASS)
	_rod(Vector3(.416,.455,.332),Vector3(.871,1.835,1.117),.015,HICKORY,TIMBER)
	_rod(Vector3(.433,1.453,.682),Vector3(.82,1.704,1.04),.009,BELT,HIDE)
	_rod(Vector3(.415,1.443,.646),Vector3(.466,.803,.877),.01,HICKORY,TIMBER)
	_rod(Vector3(.415,1.443,.646),Vector3(.414,.817,.514),.019,BELT,HIDE)
	_wire([Vector3(.456,.861,.656),Vector3(.418,1.223,.654),Vector3(.397,1.217,.736),Vector3(.45,.722,.881)],.011,BELT,HIDE)
	_box(Vector3(.438,.53,.904),Vector3(.096,.067,.107),OAK,CROSSCUT,.008)
	_lantern(Vector3(.442,.598,.914),.101,IRON)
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
	var green:="86ab56"
	_box(Vector3(0.,.361,-.08),Vector3(.424,.091,1.009),"546c36",ENAMEL,.048)
	_ball(Vector3(0.,.437,-.792),Vector3(.474,.259,.494),green,ENAMEL)
	_box(Vector3(0.,.428,.755),Vector3(.493,.14,.363),green,ENAMEL,.071)
	_box(Vector3(0.,.306,-1.254),Vector3(.568,.054,.044),"928874",METAL,.024)
	_windshield(.652,-.868,.29,.204)
	_worn(Vector3(0.,.283,-1.301),FRONT,.474,"75492b")
	_peg(Vector3(0.,.481,-1.279),-Z,.014,.008,BRASS)
	_peg(Vector3(0.,.481,-1.286),-Z,.009,.004,HICKORY,HIDE)
	for s:float in SIDES:
		_rod(Vector3(.328*s,.436,-1.024),Vector3(.375*s,.589,-1.129),.026,BRASS)
		_headlight(Vector3(.367*s,.589,-1.127),.096,FRONT,"c1985b")
		_box(Vector3(.438*s,.361,-.025),Vector3(.068,.029,.357),OAK,TIMBER,.014)
		_box(Vector3(.46*s,.312,-1.303),Vector3(.043,.019,.013),GOLD,METAL,.008)
		_rod(Vector3(.215*s,.422,.662),Vector3(.215*s,.642,.797),.018,IRON)
		_box(Vector3(s*.436,.473,.71),Vector3(.071,.081,.21),green,ENAMEL,.03)
		_box(Vector3(s*.455,.315,-1.299),Vector3(.059,.024,.009),IRON,METAL,.008)
		_peg(Vector3(.513*s,.304,-1.301),-Z,.011,.007,BRASS)
		_rod(Vector3(.413*s,.341,-1.248),Vector3(.416*s,.356,-.93),.016,IRON)
		_box(Vector3(.428*s,.438,.434),Vector3(.071,.065,.064),"935023",HIDE)
		_peg(Vector3(.489*s,.448,.438),X*s,.018,.02,GOLD)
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
	_box(Vector3(-.071,.871,.805),Vector3(.287,.016,.207),"875036",TIMBER)
	# Tuck a folded check cloth into the basket under the raised willow lid.
	_box(Vector3(-.072,.879,.821),Vector3(.262,.018,.191),"b9432b",TWILL)
	for i in 9:
		_box(Vector3(-.31+.059*i,.898,.821),Vector3(.013,.001,.18),"f1866a",TWILL,.0005)
	for j in 6:
		var check:=Vector3(-.07,.9,.695+.055*j)
		_box(check,Vector3(.256,.001,.012),"f38164",TWILL,.0005)
		if close:
			for i in 9:
				_box(check+Vector3(-.24+.059*i,.002,0.),Vector3(.013,.001,.012),IVORY,TWILL,.0005)
	_rod(Vector3(-.379,.85,1.036),Vector3(.222,.85,1.036),.007,OAK,TIMBER)
	for s:float in SIDES:
		_rod(Vector3(-.067+s*.199,.904,.576),Vector3(-.067+s*.132,.904,.576),.019,BRASS)
		_box(Vector3(-.071+s*.189,.735,1.04),Vector3(.016,.159,.011),BELT,HIDE)
		_buckle(Vector3(-.071+s*.189,.838,1.059),.024)
	_box(Vector3(.367,.593,.813),Vector3(.113,.033,.218),BELT,HIDE)
	_roll(Vector3(.37,.711,.791),.212,.101,"b29054",BELT,PORT)
	_pole(Vector3(.249,.548,.912),Vector3(.467,1.604,1.103),"d6562e",.483)
	for j in 2:
		var end:=Vector3(.286+.015*j,.712+.057*j,.936+.008*j)
		_rod(end-X*.061,end,.014,GOLD)
		_hoop(end,TOP,.017,.005,BRASS)


func _chairlift()->void:
	_deck(.426,-1.123,1.019,"966333")
	_box(Vector3(0.,.391,-1.127),Vector3(.49,.117,.064),"b67a49",CROSSCUT)
	for s:float in SIDES:
		_rod(Vector3(.376*s,.378,.421),Vector3(.376*s,1.26,.703),.029,IRON)
		_wire([Vector3(.469*s,.371,-.326),Vector3(.47*s,.639,-.266),Vector3(.472*s,.677,-.177),Vector3(.432*s,.683,.527)],.015,IRON,METAL,X)
		_box(Vector3(.189*s,.449,-.765),Vector3(.079,.014,.126),IRON,METAL,.009,Basis(X,-.423))
		for j in 4:
			var pad:=Vector3(.189*s,.466-.015*j,-.767-.032*j)
			_rod(pad-X*.067,pad+X*.067,.006,ALUMINUM)
		_peg(Vector3(.381*s,.657,.492),-Z,.013,.021,BRASS)
		_peg(Vector3(.378*s,.403,-1.191),-Z,.023,.01,ALUMINUM)
		_wire([Vector3(.309*s,.498,-1.085),Vector3(.305*s,.52,-1.186),Vector3(.308*s,.434,-1.221),Vector3(.311*s,.279,-1.18),Vector3(.311*s,.273,-1.05)],.019,"d19d5a",TWILL,X)
	for j in 6:
		var y:=.491+.127*j
		var z:=.449+.046*j
		_box(Vector3(0.,y,z),Vector3(.475,.051,.036),"995836" if j%2 else "b97345",CROSSCUT,.014,Basis(X,.249))
		for s:float in SIDES:_peg(Vector3(.419*s,y,z+.033),Z,.019,.014,ALUMINUM)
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
	# Six coils cross the front rail and finish in a knot on the port side.
	for j in 6:
		var yoke:=Vector3(-.075+.03*j,.402,-1.126)
		_hoop(yoke,STARBOARD,.127,.018,"bd8149",TWILL)
		if close:
			var twist:=PackedVector3Array()
			for i in 97:
				var a:=TAU*i/96.
				twist.append(yoke+(Y*cos(a)+Z*sin(a))*(.127+.014*cos(a*24.))+X*.015*sin(a*24.))
			_wire(twist,.004,"e8bd76",TWILL,X)
	for sign_x:float in SIDES:
		_rod(Vector3(.472*sign_x,.29,-1.145),Vector3(.472*sign_x,.49,-1.145),.023,HICKORY,TIMBER)
		_peg(Vector3(.486*sign_x,.372,-1.129),X*sign_x,.017,.014,BRASS)
		_hoop(Vector3(.334*sign_x,.417,-1.224),FRONT,.037,.012,HONEY,TWILL)
		_hoop(Vector3(.313*sign_x,.388,-1.226),FRONT,.041,.013,"cf904d",TWILL)
		_rod(Vector3(.432*sign_x,.65,.533),Vector3(.401*sign_x,.732,.543),.023,HICKORY,TIMBER)
	for s:float in SIDES:
		var b:=Basis(Z,.481*s+.109)
		var carabiner:=Vector3(s*.092,.365,-1.271)
		_wire([Vector3(s*.071,.49,-1.186),Vector3(s*.074,.461,-1.261),Vector3(s*.076,.435,-1.249),Vector3(s*.071,.429,-1.212)],.011,"bf8133",TWILL,X)
		_loop(carabiner,b,Vector2(.064,.131),.015,"d4cac2")
		var sleeve:=carabiner+b.x*.064
		_rod(sleeve-b.y*.049,sleeve+b.y*.05,.022,ALUMINUM)
		if close:
			for j in 6:
				var loc:=sleeve+b.y*(.012*j-.034)
				_rod(loc,loc+b.y*.007,.025,"a84524" if j>=4 else "c59568")
		_rod(carabiner+b*Vector3(.057,-.05,0.),carabiner+b*Vector3(.057,.046,0.),.019,GOLD)
	_rod(Vector3(-.391,.589,.654),Vector3(-.388,1.322,1.012),.026,OAK,TIMBER)
	_rod(Vector3(-.414,.731,.727),Vector3(-.419,.904,.808),.018,HICKORY,TIMBER)
	_rod(Vector3(-.386,1.206,.96),Vector3(-.388,1.334,1.016),.026,IRON)
	_box(Vector3(-.386,1.313,1.019),Vector3(.021,.046,.037),INK,METAL,.014)
	_wire([Vector3(-.39,1.25,.842),Vector3(-.392,1.306,.944),Vector3(-.387,1.321,1.052),Vector3(-.387,1.307,1.162),Vector3(-.391,1.284,1.221)],.024,INK)
	_rod(Vector3(-.212,1.013,.91),Vector3(-.408,1.015,.981),.016,BELT,HIDE)
	_peg(Vector3(-.408,1.015,.981),Y,.018,.019,BRASS)

# The field map and the unfurling paper use the same little survey.
# Read the USGS raster once per build and share it across both sheets.
# A single contour segment is stored as two pairs of normalized coordinates.
var _contours:=PackedVector4Array()

func _survey_contours()->void:
	if not _contours.is_empty():return
	var heights:=FileAccess.get_file_as_bytes("res://elevation.dat").to_float32_array()
	if heights.size()!=1200*1200:return
	const CELLS:=36
	var h:=PackedFloat32Array()
	h.resize((CELLS+1)*(CELLS+1))
	# UTM11N center (576532, 3764088). Average 8 m of relief to avoid
	# trying to print every granite boulder on the miniature map.
	for y in CELLS+1:
		for x in CELLS+1:
			var col:=632+roundi(25.*(x-18))
			var row:=612-roundi(25.*(y-18))
			var k:=col+1200*row
			h[y*(CELLS+1)+x]=(heights[k]*2.+heights[k-4]+heights[k+4]+heights[k-4800]+heights[k+4800])/6.
	var corners:=[Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]
	for y in CELLS:
		for x in CELLS:
			var k:=y*(CELLS+1)+x
			var z:=[h[k],h[k+1],h[k+CELLS+2],h[k+CELLS+1]]
			# Use 10 m lines, interpolated at the cell boundary.
			for level in range(ceili(z.min()*.1),ceili(z.max()*.1)):
				var first:=true
				var last:=Vector2.ZERO
				for j in 4:
					var after:=(j+1)%4
					var from:float=z[j]
					var to:float=z[after]
					if (from>=level*10)==(to>=level*10):continue
					var f:=inverse_lerp(from,to,level*10.)
					var step:Vector2=corners[j].lerp(corners[after],f)
					var pt:=(Vector2(x,y)+step)/CELLS
					if not first and pt.distance_squared_to(last)>.000001:
						_contours.append(Vector4(last.x,last.y,pt.x,pt.y))
					last=pt
					first=not first

func _scroll(center:Vector3,u:float,v:float,pad:=0.)->Vector3:
	var t:=.033+3.18*v
	var r:=.128+.014*v+pad
	var w:=u*2.-1.
	return center+Vector3(-.473*w,r*cos(t)-.013*sin(v*PI)*w*w,-r*sin(t)-.012*w*w)

func _cartography(p:Vector3,b:Basis,scroll:Vector3)->void:
	_survey_contours()
	for segment in _contours:
		var a:=Vector2(segment.x,segment.y)
		var d:=Vector2(segment.z,segment.w)
		var normal:=-(d-a).orthogonal().normalized()*.00233
		# The roll curves around the spindle, keeping its printed lines attached.
		c._grid(1,1,func(u:float,v:float):
			var pt:=a.lerp(d,v)+normal*(1.-u*2.)
			return _scroll(scroll,pt.x,1.-pt.y,.0014),"915c37",HIDE,false)
		var lo:Vector2=.846*(a-Vector2(.5,.5))
		var hi:Vector2=.846*(d-Vector2(.5,.5))
		if maxf(absf(lo.x),absf(hi.x))>.356 or maxf(absf(lo.y),absf(hi.y))>.37:continue
		c._grid(1,1,func(u:float,v:float):
			var pt:=lo.lerp(hi,v)+normal*(1.-2.*u)*.736
			return p+b*Vector3(pt.x,pt.y,.0498),"aa774b",HIDE,false)

func _survey_desk()->void:
	_deck(.461,-1.237,1.007)
	var b:=Basis(-X,Vector3(0.,.6,.8),Vector3(0.,.8,-.6))
	var p:=Vector3(0.,.594,-.91)
	_box(p,Vector3(.436,.439,.043),"925729",CROSSCUT,.015,b)
	_box(p+b.z*.042,Vector3(.377,.386,.007),"f4d699",TWILL,.005,b)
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
	if close:
		for j in range(-8,9):
			var mark:=p+b*Vector3(j*.0415,.372,.051)
			_rod(mark,mark-b.y*(.014 if j%4==0 else .008),.0015,BELT,HIDE)
	var compass:=p+b*Vector3(.145,.139,.058)
	_peg(compass,b.z,.113,.032,BRASS)
	_peg(compass+b.z*.031,b.z,.09,.008,IVORY)
	_hoop(compass+b.z*.044,b,.096,.008,GOLD)
	if close:
		for j in 36:
			var angle:=j*TAU/36.
			var ray:=b.x*cos(angle)+b.y*sin(angle)
			var edge:=compass+ray*.081+b.z*.041
			_rod(edge,edge-ray*(.016 if j%9==0 else .008),.0018,INK,HIDE)
			_rod(compass+ray*.112,compass+ray*.112+b.z*.029,.0027,"946031")
	for s:float in SIDES:
		_box(Vector3(.371*s,.463,-.694),Vector3(.041,.139,.05),OAK,TIMBER)
		_beam(Vector3(.365*s,.355,-1.109),Vector3(.365*s,.804,-.611),.023,.035,HICKORY,TIMBER,X)
		_rod(Vector3(s*.345,.373,.935),Vector3(s*.345,.643,.935),.028,BRASS)
	var dial:=p+b*Vector3(-.172,.084,.061)
	_peg(dial,b.z,.125,.017,"7898ae",METAL)
	if close:
		for j in 36:
			var angle:=j*TAU/36.
			var ray:=b.x*cos(angle)+b.y*sin(angle)
			var edge:=dial+ray*.118+b.z*.018
			_rod(edge,edge-ray*(.022 if j%9==0 else .009),.0018,IRON,HIDE)
		_rod(dial+b.z*.022,dial+b.y*.111+b.z*.022,.006,INK,HIDE)
		_peg(dial,b.z,.031,.023,BRASS)
		_rod(dial+b.z*.023,dial+b.y*.103+b.z*.108,.021,CHILI,ENAMEL,.005)
	_rod(dial,dial+b.y*.184+b.z*.219,.008,BRASS)
	_dot(dial+b.y*.184+b.z*.219,.031,CHILI)
	var badge:=p+b*Vector3(.321,.259,.056)
	_mountain(badge,.079,b*Basis(Z,-.043))
	_rod(badge-b.y*.066,badge-b.y*.164-b.x*.021,.012,GOLD)
	_box(badge-b.y*.158-b.x*.014,Vector3(.034,.017,.013),BRASS,METAL,.006,b)
	# A fully rolled edge. Small variation across the width lifts the tips.
	var roll:=Vector3(0.,.463,-1.229)
	for face in 2:
		c._grid(18,32,func(u:float,v:float):
			return _scroll(roll,1.-u if face==0 else u,v,-.004*face),
			"f1d6ad" if face==0 else "a47551",TWILL,false)
	for side:float in SIDES:
		var edge:=PackedVector3Array()
		for j in 31:
			edge.append(_scroll(roll,.5+.5*side,j/30.))
		_wire(edge,.003,"d09d62",TWILL,X)
		var flap:=func(u:float,v:float):
			var last:Vector3=_scroll(roll,u,1.)
			return last+Vector3(.021*v*(2.*u-1.),-.093*v+.047*v*v-.078*(1.-u)*v,.248*v)
		c._grid(18,6,func(u,v):return flap.call(1.-u,v) if side<0. else flap.call(u,v),"e1b881" if side<0. else "e9cfaa",TWILL,false)
		var end:=Vector3(.352*side,-.092,.037)
		_box(roll+end,Vector3(.024,.035,.124),BRASS,METAL)
		_rod(roll+end,roll+end+Y*.091,.022,GOLD)
		_peg(roll+end+Y*.091,X*side,.026,.026,BRASS)
	c._grid(18,26,func(u:float,v:float):
		var a:=3.211+4.63*v
		var radius:=.142-.067*v
		return roll+Vector3((u-.5)*(.945-.055*v),radius*cos(a)-.013*pow(u*2.-1.,2.),-radius*sin(a)-.012*pow(u*2.-1.,2.)),"cfaa7c",TWILL,false)
	_rod(roll-X*.389,roll+X*.389,.059,"835832",TIMBER)
	for s:float in SIDES:
		var under:=Vector3(s*.376,.569,-.899)
		var near:=Vector3(.371*s,.393,-1.065)
		var far:=Vector3(.377*s,.799,-.566)
		_beam(near,far,.035,.021,OAK,TIMBER,X)
		_beam(far,Vector3(.377*s,.373,-.566),.036,.026,HICKORY,TIMBER,X)
		_beam(near,Vector3(.377*s,.373,-.566),.044,.035,HICKORY,TIMBER,X)
		for side:float in SIDES:
			c._grid(7,3,func(u:float,v:float):
				var t:float=.018+.971*(u if s*side<0. else 1.-u)
				return Vector3(.376*s+.03*s*side,.381+v*.415*t,-1.067+.497*t),"824729",TIMBER,false)
		_rod(under+X*s*.047-Y*.154+Z*.055,under+X*s*.047+Y*.007+Z*.208,.013,GOLD)
		_peg(under+X*s*.046-Y*.154+Z*.055,X*s,.021,.011,BRASS)
		var rule:=p+b*Vector3(s*.392,-.058,.055)
		_rod(rule,rule-b.x*.119*s+b.y*.174,.014,GOLD)
		_peg(rule,b.z,.019,.009,GOLD)
		_peg(rule-b.x*.116*s+b.y*.171,b.z,.017,.007,BRASS)
		_peg(rule-b.x*.116*s+b.y*.171+b.z*.005,b.z,.009,.007,IRON)
	if close:_cartography(p,b,roll)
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
	_rod(tripod+Y*.027,tripod+Y*.134,.09,INK,METAL)
	_peg(tripod+Y*.133,Y,.027,.021,IRON)
	for j in 3:
		var loc:=tripod+Y*.081+Vector3(cos(TAU*j/3.),0.,sin(TAU*j/3.))*.089
		_peg(loc,(loc-tripod-Y*.081).normalized(),.022,.014,IRON)
	_peg(tripod+Y*.074,-Z,.035,.101,IRON)
	_lantern(Vector3(-.466,.41,.155),.114,BRASS)
	_rod(Vector3(-.471,.682,.151),Vector3(-.391,.735,.171),.009,IRON)
	_rod(Vector3(-.39,.735,.172),Vector3(-.294,.426,.331),.019,HICKORY,TIMBER)
	_peg(Vector3(-.471,.666,.151),Y,.046,.031,GOLD)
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
	var pot:=Vector3(0.,.342,-.937)
	_peg(pot,Y,.301,.302,"c93517",ENAMEL)
	_hoop(pot+Y*.296,TOP,.302,.023,IRON)
	_rod(pot+Y*.29+Z*.28-X*.064,pot+Y*.29+Z*.28+X*.064,.026,IRON)
	_box(pot+Vector3(0.,.148,-.303),Vector3(.142,.063,.027),IRON,METAL)
	_box(pot+Vector3(.037,.151,-.334),Vector3(.074,.037,.009),"e2c496",ENAMEL)
	_peg(pot+Vector3(-.079,.151,-.325),-Z,.039,.026,BRASS)
	_box(Vector3(0.,.306,-1.221),Vector3(.437,.072,.048),"b47a45",CROSSCUT)
	for s:float in SIDES:
		_rod(pot+Y*.21+s*X*.272,pot+Y*.21+s*X*.379,.019,BRASS)
		_rod(pot+Y*.21+s*X*.371+Z*.063,pot+Y*.21+s*X*.371-Z*.064,.023,IRON)
		_peg(Vector3(.343*s,.308,-1.269),-Z,.012,.006,IRON)
		_peg(Vector3(.219*s,.308,-1.269),-Z,.011,.005,GOLD)
		var leg:=Vector3(.198*s,.382,.317)
		_peg(leg,Y,.196,.156,"78a098",ENAMEL)
		_hoop(leg+Y*.136,TOP,.196,.016,IVORY)
		_rod(leg+Z*.15+X*s*.11,leg+Z*.15+X*s*.11+Y*.154,.014,BRASS)
		_rod(leg-Z*.151+X*s*.11,leg-Z*.151+X*s*.11+Y*.154,.014,BRASS)
		_peg(leg+Y*.14,Y,.185,.004,"dfbc88",TWILL)
		_rod(Vector3(s*.374,.373,.658),Vector3(s*.391,.649,.755),.021,BRASS)
		_rod(Vector3(s*.229,.396,.565),Vector3(s*.344,.586,.743),.031,OAK,TIMBER)
	# Shallow snare under the steering wheel and a bass drum facing the pack.
	_rod(Vector3(.021,.333,-.252),Vector3(.021,.694,-.611),.018,ALUMINUM)
	_wire([Vector3(.354,.828,-.798),Vector3(.38,.486,-.777),Vector3(.256,.467,-.885)],.011,BRASS)
	_ball(Vector3(.354,.831,-.799),Vector3(.037,.049,.019),HONEY,TIMBER)
	_drum(Vector3(0.,.718,-.625),Basis(X,-.867),.217,.087,"49808b")
	# Wooden spoon and two short sticks clipped to the kitchen hardware.
	var spoon:=pot+Vector3(.341,.137,-.132)
	_rod(spoon-Y*.063+Z*.167,spoon+Y*.049-Z*.092,.018,"deba73",TIMBER)
	_ball(spoon+Y*.061-Z*.093,Vector3(.017,.081,.118),"f2d292",TIMBER,Basis(X,.56))
	_hoop(spoon-Y*.033+Z*.092,Basis(X,.43),.023,.007,COPPER)
	_rod(spoon-Y*.033+Z*.092,spoon+Vector3(-.059,-.021,.087),.013,BRASS)
	for j in 2:
		var tip:=Vector3(.053-.183*j,.89+.071*j,-.947+.053*j)
		var foot:=Vector3(.116-.182*j,.681,-.723)
		_rod(foot,tip,.009,HONEY,TIMBER,.005)
		_dot(tip,.018,"f1ba63",TIMBER)
		var clip:=foot.lerp(tip,.385)
		_rod(clip,Vector3(clip.x,.78,-.69),.008,BRASS)
		_hoop(clip,Basis(X,-2.36),.013,.004,BRASS)
	for j in 7:
		var scale_mark:=pot+Vector3(.085-.016*j,.158,-.345)
		_rod(scale_mark-Y*.019,scale_mark+Y*(.021 if j%2==0 else .008),.0024,IRON)
	_peg(pot+Vector3(.036,.138,-.347),-Z,.009,.004,CHILI)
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
