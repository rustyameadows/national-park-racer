extends "res://camp_joinery.gd"
## Fittings shared by multiple racers. Each pack, lantern and bedroll is
## assembled around the actual attachment point, including its hardware.
const CROSSCUT:=11
var _flags:Array=[]
var _cloth:Array[Node3D]=[]
var _mallets:Array[Node3D]=[]
var _awning:Node3D

func _deck(width:float,front:float,back:float,col:=OAK,top:=.385)->void:
	var span:=(back-front)*.5
	for j in 5:
		var center:=Vector3(width*.4*(j-2),top-.044,front+span)
		_box(center,Vector3(width*.198,.044,span),_grain(col,.843+.048*((j*3)%5)),TIMBER,.01)
		for s:float in SIDES:
			if close:_peg(center+Y*.043+Z*(span-.043)*s,Y,.012,.004,IRON)
	for s:float in SIDES:
		_box(Vector3(s*width*.88,top-.113,front+span),Vector3(.032,.039,span-.036),HICKORY,TIMBER)

func _valise(p:Vector3,h:Vector3,col:String,edge:String,b:=Basis.IDENTITY)->void:
	_box(p,h,col,HIDE,.047,b)
	if close:
		var cap:=p+b.z*(h.z+.001)
		_loop(cap,b,Vector2(h.x-.036,h.y-.021),.0035,_grain(edge,1.07),HIDE)
		_worn(cap+b.y*(h.y-.031),b,h.x*.886,"d8a46d")
	var rim:=Vector3(h.x+.006,h.y+.007,h.z*.146)
	_box(p+b.z*h.z*.44,rim,edge,HIDE,.013,b)
	for side:float in SIDES:
		for height:float in SIDES:
			var corner:=p+b*Vector3((h.x-.042)*side,(h.y-.04)*height,h.z-.036)
			_box(corner,Vector3(.06,.059,.049),edge,HIDE,.03,b)
			_peg(corner+b.z*.044,b.z,.008,.008,BRASS)
		var point:=p+b.z*h.z+b.x*side*h.x*.67
		_box(point,Vector3(.049,.058,.013),BRASS,METAL,.007,b)
		_box(point+Y*.016+b.z*.02,Vector3(.027,.046,.012),GOLD,METAL,.008,b)
		_peg(point+b.z*.033,b.z,.011,.006,IRON)
		if close:
			_rod(point-b.x*.031+b.z*.029+b.y*.034,point+b.x*.031+b.z*.029+b.y*.034,.007,GOLD)
			_rod(point+b.z*.033,point+b.z*.033-b.y*.015,.005,INK,HIDE)
			for k:float in SIDES:_peg(point+b.z*.014+b.x*.035*k-b.y*.033,b.z,.005,.003,BRASS)
		var hinge:=p+b.x*side*.127+b.z*h.z
		_box(hinge,Vector3(.024,.027,.025),BRASS,METAL,.011,b)
		_rod(hinge,hinge+b.z*.059,.012,edge,HIDE)
	_rod(p+b.z*(h.z+.059)-b.x*.129,p+b.z*(h.z+.059)+b.x*.129,.023,edge,HIDE)
	if close:
		_seam(p+b*Vector3(-h.x+.075,-h.y+.025,h.z+.002),p+b*Vector3(h.x-.075,-h.y+.025,h.z+.002),"c6945f",.002,.03)

func _roll(p:Vector3,w:float,r:float,col:String,strap:=BELT,b:=Basis.IDENTITY)->void:
	var x:=b.x
	var y:=b.y
	var z:=b.z
	var shade:=_grain(col,.615)
	_rod(p-x*w,p+x*w,r,col,TWILL)
	for s:float in SIDES:
		var end:=p+s*w*x
		var t:=p+x*s*w*.53
		_rod(t-x*.028,t+x*.028,r+.014,strap,HIDE)
		if close:_buckle(t+z*(r+.022),.028,b)
		_peg(end,s*x,r*.922,.005,shade,TWILL)
		var coil:=PackedVector3Array()
		var n:=70 if close else 16
		for j in n+1:
			var a:=float(j)/n
			var angle:=a*PI*5.4
			coil.append(end+s*x*.009+(y*cos(angle)+z*sin(angle))*r*(.046+.84*a))
		_wire(coil,r*.111,_grain(col,1.025),TWILL,x)
		if close:
			_hoop(end,STARBOARD if x==X else FRONT,r*.969,.006,_grain(col,.91),TWILL)
			_peg(end+s*x*.013,s*x,r*.168,.005,_grain(col,.66),TWILL)

func _canvas(p:Vector3,h:Vector3,col:String)->void:
	if not close:
		_box(p,h,col,TWILL,.044)
		return
	# Soft pinches and bowed sides on the overstuffed canvas pack.
	c._grid(24,14,func(u:float,v:float):
		var arc:=TAU*u
		var theta:=(v-.5)*3.139
		var y:=signf(theta)*pow(absf(sin(theta)),.363)
		var squeeze:=.013*sin(arc*7.+theta*8.1)+.012*cos(arc*4.2-2.8*y)
		var width:=pow(cos(theta),.344)*(1.-.042*y+squeeze)
		var x:=width*signf(sin(arc))*pow(absf(sin(arc)),.378)
		var z:=width*signf(cos(arc))*pow(absf(cos(arc)),.339)
		return p+h*Vector3(x,y,z),col,TWILL)

func _pack(p:Vector3,h:Vector3,col:String,trim:String)->void:
	_canvas(p,h,col)
	_box(p-Y*h.y*.827,Vector3(h.x*.91,h.y*.181,h.z*.928),trim,HIDE,.045)
	var edge:=_grain(col,.746)
	var lid:=p+Vector3(0.,.57*h.y,h.z*.83)
	_canvas(lid,Vector3(h.x,h.y*.402,h.z*.333),edge)
	_canvas(lid+Y*.015,Vector3(h.x+.005,h.y*.389,h.z*.343),col)
	var pouch:=p+Vector3(0.,-h.y*.29,h.z)
	_canvas(pouch,Vector3(h.x*.801,h.y*.327,h.z*.306),_grain(col,.843))
	_canvas(pouch+Y*h.y*.19,Vector3(h.x*.809,h.y*.152,h.z*.333),col)
	for s:float in SIDES:
		var t:=p+Vector3(h.x*.46*s,0.,h.z*1.296)
		_box(t+Y*.046,Vector3(.026,h.y*.577,.015),trim,HIDE,.009)
		_box(t+Y*h.y*.384-Z*h.z*.463,Vector3(.026,h.y*.626,h.z*.47),trim,HIDE,.015)
		_buckle(t+Z*.02,.03)
		if close:
			_peg(t-Y*.073+Z*.015,Z,.006,.004,BRASS)
			_seam(t-X*.019+Y*.043+Z*.016,t-X*.019+Y*.167+Z*.016,"d6a66c",.0018,.017)
			for j in 3:_peg(t+Y*(.068+.024*j)+Z*.015,Z,.003,.003,INK,HIDE)
			_peg(t+Y*.074+Z*.015,Z,.006,.004,BRASS)
		var pocket:=p+X*s*h.x
		_box(pocket-Y*.061,Vector3(.04,h.y*.412,h.z*.765),_grain(col,.86),TWILL,.036)
		_box(pocket+Y*.023,Vector3(.047,.047,h.z*.754),col,TWILL,.026)
		_peg(pocket+Y*.019+X*s*.046,X*s,.013,.007,BRASS)
	if close:
		var cord:=PackedVector3Array()
		for k in 21:
			var x:=k*.1-1.
			cord.append(lid+Vector3(.858*h.x*x,h.y*(-.271+.098*pow(x,6)),h.z*(.318-.064*pow(x,6))))
		_wire(cord,.006,_grain(trim,.879),HIDE)
		_seam(pouch+Vector3(-h.x*.641,h.y*.136,h.z*.339),pouch+Vector3(h.x*.641,h.y*.136,h.z*.339),"d9b481",.0018)
	# A small felt medallion on the flap sits between the leather straps.
	# Distinct shapes keep the packs recognizable from behind at race speed.
	var center:=lid+Z*h.z*.34+Y*.012
	var radius:=minf(h.x*.25,h.y*.214)
	var dye:="27614f" if id==Cast.MAPLE else ("a03c21" if id==Cast.GUS else "334f63")
	_peg(center-Z*.014,Z,radius,.026,dye,TWILL)
	var front:=center+Z*.013
	_hoop(front,Basis.IDENTITY,radius*.954,.006,"ebb263",TWILL)
	if close:
		for i in 16:
			var a:=TAU*i/16.
			var q:=front+(cos(a)*X+sin(a)*Y)*radius*.849
			_rod(q,q+(-sin(a)*X+cos(a)*Y)*.009,.0019,LINEN,TWILL)
	match id:
		Cast.MAPLE:
			_pine(front,Basis.IDENTITY,radius*1.18,IVORY)
			_rod(front-Y*.4*radius,front-Y*.682*radius,.005,IVORY,TWILL)
		Cast.GUS:
			for j in 6:
				var a:=j*PI/3.
				_rod(front,front+(X*cos(a)+Y*sin(a))*.641*radius,.005,IVORY,TWILL)
			_hoop(front,Basis.IDENTITY,.492*radius,.005,IVORY,TWILL)
		Cast.KIP:
			_print(front,Basis.IDENTITY,[Vector2(-.052,-.02),Vector2(-.016,.044),Vector2(.019,-.02)],IVORY,TWILL)
			_print(front+Z*.001,Basis.IDENTITY,[Vector2(-.018,-.02),Vector2(.021,.022),Vector2(.05,-.02)],"dc7939",TWILL)
		Cast.RIFF:
			_stamp(front,Basis.IDENTITY,.69*radius,IVORY)
	_wire([p+Vector3(-.089,h.y,0),p+Vector3(-.064,h.y+.041,0),p+Vector3(.064,h.y+.041,0),p+Vector3(.089,h.y,0)],.013,trim,HIDE)

func _lantern(p:Vector3,r:float,col:=BRASS)->void:
	_rod(p,p+Y*r*.46,r,col,METAL,r*.87)
	_rod(p+Y*.388*r,p+Y*r*1.754,r*.691,"f5b851",GLASS)
	_rod(p+Y*r*1.71,p+Y*r*2.08,r*.93,col,METAL,r*.516)
	_rod(p+Y*r*2.07,p+Y*r*2.29,r*.56,IRON,METAL)
	_peg(p+Y*r*.46,Y,r*.468,.019,INK,METAL)
	_ball(p+Y*r*.919,Vector3(.31,.47,.31)*r,"ffce63",ENAMEL)
	if close:
		_hoop(p+Y*r*2.54,Basis.IDENTITY,.337*r,.006,col)
		for s:float in SIDES:
			_wire([p+X*.75*r*s+Y*r*.18,p+X*.95*r*s+Y*r*.66,p+X*.91*r*s+Y*r*1.815,p+X*.504*r*s+Y*r*2.032],.108*r,col)
			_wire([p-X*.873*r*s+Y*r*.63,p+Z*.701*r+Y*r*1.08,p+X*.88*r*s+Y*r*1.56],.036*r,BRASS)

func _pole(root:Vector3,tip:Vector3,col:String,extent:float,hand:=1.)->void:
	_rod(root,tip,.014,HONEY,TIMBER,.009)
	_dot(tip,.025,GOLD)
	_rod(root,root.lerp(tip,.16),.023,BRASS)
	_rod(root.lerp(tip,.821),root.lerp(tip,.969),.016,col,TWILL)
	_flags.append([tip-Y*.027,col,extent,hand])

func _pennant(item:Array)->void:
	var node:Node3D=c._part(c._body,"Pennant",item[0])
	_cloth.append(node)
	var col:String=item[1]
	var span:float=item[2]
	var side:float=item[3]
	var point:=func(u:float,v:float):
		var gap:=.68*(1.-u*.968)
		var bow:=.084*u
		var sweep:=u
		match id:
			Cast.MAPLE:
				bow=.43*u
				gap=.629*(1.-u*.975)
			Cast.JUNE:
				gap=.794
				bow=.144*u+.02*sin(u*TAU)
			Cast.GUS:
				gap=.68-.085*u
				sweep=u*(1.-.146*(1.-absf(2.*v-1.)))
				bow=.089*u+.038*sin(u*TAU)
			Cast.MICA:
				bow=.451*u+.081*sin(TAU*u)
				gap=.739*(1.-u*.997)
			Cast.VEGA:
				bow=.324*u+.092*sin(PI*u)
		return span*Vector3((.628*sweep+.034*sin(u*TAU))*side,-bow-gap*v,.693*sweep+.113*sin(u*TAU+.381*v)*u)
	c._begin()
	var n:=16 if close else 8
	for j in 2:c._grid(n,6 if close else 4,func(u,v):return point.call(u,v if j==0 else 1.-v),col,TWILL,false)
	if close:
		for v:float in [.032,.973]:
			var hem:=PackedVector3Array()
			for j in n+1:hem.append(point.call(j/float(n),v))
			_wire(hem,.0018,_grain(col,.791),TWILL,Y)
		var mid:=.474 if id==Cast.JUNE else .262
		var mark:Vector3=point.call(mid,.455)
		var dx:Vector3=(point.call(mid+.093,.455)-point.call(mid-.093,.455)).normalized()
		var dy:Vector3=(point.call(mid,.24)-point.call(mid,.68)).normalized()
		var axis:=dx.cross(dy).normalized()
		for s:float in SIDES:
			var under:=mark+s*axis*.009
			var face:=Basis(dy.cross(axis*s),dy,axis*s)
			match id:
				Cast.VEGA:
					for j in 5:
						var a:=j*TAU/5.
						_rod(under,under+span*.163*(face.y*cos(a)+face.x*sin(a)),span*.041,HONEY,TWILL,.001)
				Cast.MAPLE:
					_pine(under,face,.367*span,IVORY)
					_rod(under-Y*.173*span,under-Y*.061*span,.004,IVORY,TWILL)
				Cast.JUNE:
					_digit(under,face,2,.042*span,"292122")
				Cast.GUS:
					var w:=span*.341
					_print(under,face,[Vector2(-w*.42,w*.48),Vector2(w*.42,w*.48),Vector2(w*.325,-w*.184),Vector2(0.,-w*.48),Vector2(-w*.325,-w*.184)],PINE)
					_pine(under+s*axis*.002,face,w*.647,LINEN)
				Cast.MICA:
					var w:=span*.376
					_print(under,face,[Vector2(-w*.36,-w*.19),Vector2(w*.39,-w*.19),Vector2(0.,w*.069)],LINEN)
					var branch:=under+Y*w*.135+axis*s*.002
					_rod(branch,branch-Y*w*.277,.004,"815536",TIMBER)
					for j in 6:
						var a:=j*TAU/6.
						var unit:=face.x*cos(a)+Y*sin(a)
						_rod(branch,branch+unit*w*.288,.009,"587139",TWILL,.001)
				_:
					_peg(mark,axis*s,span*.078,.009,IVORY,TWILL)
	c._commit(node)

func _mudguard(k:int,col:String)->void:
	var front:=k>=2
	var side:=1. if k%2==1 else -1.
	var radius:=(.297 if front else .334)*float(c.FRONT_SCALE[id] if front else c.REAR_SCALE[id])+.026
	var w:=.146 if front else .171
	var sweep:=1.198 if front else 1.321
	var steps:=12 if not close else 24
	var here:=func(t:float,angle:float,inset:float):
		var bend:=radius+.032*sqrt(1.-t*t*.994)+inset
		return Vector3(t*w,bend*cos(angle),bend*sin(angle))
	c._begin()
	for layer in [0,1]:
		c._grid(8,steps,func(u:float,v:float):
			return here.call((1.-2.*u)*(1.-2*layer),(2.*v-1.)*sweep,-.023*layer),col if layer==0 else HICKORY,ENAMEL,false)
	for s:float in SIDES:
		var trim:=PackedVector3Array()
		for i in range(steps+1):trim.append(here.call(s,(2.*i/steps-1.)*sweep,-.01))
		_wire(trim,.015,col,ENAMEL,X)
		var a:Vector3=here.call(-1.,s*sweep,-.013)
		var b:Vector3=here.call(1.,s*sweep,-.013)
		var end:=PackedVector3Array()
		for i in 9:end.append(here.call(-1.+i*.25,s*sweep,-.01))
		_wire(end,.014,col,ENAMEL,Z)
		var mount:=Vector3(-side*(w+.021),0,0)
		var tip:Vector3=here.call(-side,.705*s,-.025)
		_rod(mount,tip,.018,IRON)
		_rod(tip,tip+X*side*.063,.016,BRASS)
		if close:
			_peg((a if side<0 else b),X*side,.014,.008,BRASS)
	c._commit(c._wheels[k])

func _mallet(side:float)->void:
	var loc:=Vector3(side*.391,.649,.755)
	var pivot:Node3D=c._part(c._body,"Mallet",loc)
	_mallets.append(pivot)
	c._begin()
	var end:=Vector3(side*.254,.91,.105)
	_rod(Vector3.ZERO,end,.014,HONEY,TIMBER,.01)
	_dot(end,.066,"e8aa66",TWILL)
	_rod(Vector3.ZERO,end*.089,.023,IRON)
	_peg(Vector3.ZERO,X*side,.043,.041,GOLD)
	c._commit(pivot)

func fenders()->void:
	_moving_piece()
	if id==Cast.RIFF:_tent()
	for flag in _flags:_pennant(flag)
	if id==Cast.MICA:
		for k in 4:_mudguard(k,"f8e3ac")
	elif id==Cast.GUS:
		for k in 4:_mudguard(k,"df985a")
	elif id==Cast.RIO:
		for s:float in SIDES:_mallet(s)

func react(t:float,steer:float,pace:float,brake:float,load:float,air:float,hit:float)->void:
	_settle(t,steer,pace,brake,load,air,hit)
	for node in _cloth:
		node.rotation.y=sin(t*15.6+id)*(.091+pace*.223)-.294*steer
		node.rotation.x=.114-.286*pace+.045*sin(t*17.15)+.16*load
	for k in _mallets.size():
		_mallets[k].rotation.x=sin(t*9.3+k*1.24)*(.039+pace*.1)+.18*load+.11*hit
	if _awning:
		_awning.rotation.x=.076*sin(8.741*t)*(.22+pace)-.086*air+.054*brake


func _tent()->void:
	_awning=c._part(c._body,"Riff canvas",Vector3(.43,1.451,.674))
	c._begin()
	var shape:=func(t:float,u:float):
		return Vector3(.39*t-.061*u+.075*sin(PI*t+1.71*u)*u,.255*t-.102*sin(PI*t)-u*(.333+.073*sin(PI*t)),.365*t+.17*u)
	for layer in [0,1]:
		for half in [0,1]:
			c._grid(6,5,func(u:float,v:float):
				return shape.call((half+u)/2.,v if layer==0 else 1.-v),"ecb346" if not half else "c55b2b",TWILL,false)
	for q:float in [0.,.5,1.]:
		var seam:=PackedVector3Array()
		for j in 6:seam.append(shape.call(q,j/5.))
		_wire(seam,.0055,"995730",TWILL,X)
		var start:Vector3=shape.call(q,0.)
		_hoop(start,STARBOARD,.014,.006,BRASS)
		if close:
			for i in 6:
				var stitch:Vector3=shape.call(q,(i+.09)/6.)
				_rod(stitch+X*.009,stitch-X*.009,.003,"eed49c",TWILL)
	var tip:Vector3=shape.call(1.,1.)
	_rod(tip,tip-Y*.112,.004,IRON)
	_peg(tip-Y*.138,Y,.018,.031,BRASS)
	c._commit(_awning)

# One prop per chassis has a real hinge or attachment eye, in the chassis
# frame. The same pivot serves normal spring travel and event accents.
var _keepsake:Node3D
var _hinge:=Basis.IDENTITY
var _rest_pose:=Basis.IDENTITY

func _moving_piece()->void:
	var anchor:=Vector3.ZERO
	var label:=""
	c._begin()
	match id:
		Cast.MAPLE:
			label="Canvas canteen"
			anchor=Vector3(.468,.981,.617)
			_rod(Vector3.ZERO,Vector3(.012,-.112,.024),.01,"8a5327",HIDE)
			_hoop(Vector3.ZERO,STARBOARD,.019,.004,GOLD)
			var bottle:=Vector3(.014,-.189,.028)
			_ball(bottle,Vector3(.047,.112,.078),"737448",TWILL)
			_peg(bottle+Y*.091,Y,.022,.035,"777747",ENAMEL)
			_peg(bottle+Y*.12,Y,.024,.014,GOLD)
			_hoop(bottle,Basis.IDENTITY,.05,.008,"96502b",HIDE)
			_peg(bottle+X*.044,X,.026,.007,"c4853d",HIDE)
		Cast.JUNE:
			label="Luggage fob"
			anchor=Vector3(-.435,1.106,.86)
			_hoop(Vector3.ZERO,PORT,.026,.006,GOLD)
			_rod(-Y*.018,-Y*.125,.008,HICKORY,HIDE)
			var pouch:=-Y*.157
			_ball(pouch,Vector3(.053,.087,.083),"c99357",TWILL)
			if close:
				for j in range(-3,4):
					_hoop(pouch+Y*.018*j,TOP,.065-.0021*j*j,.006,"b17941",TWILL)
			var tag:=pouch-Y*.087+Z*.056
			_box(tag,Vector3(.063,.051,.009),"398484",TWILL,.009,PORT*Basis(Z,.24))
			_peg(tag-X*.006,X*-1.,.011,.008,GOLD)
		Cast.GUS:
			label="Thermos clamp"
			anchor=Vector3(-.476,.743,.73)
			_rod(-X*.058,X*.028,.03,BELT,HIDE)
			_peg(X*-.058,-X,.023,.008,GOLD)
			_rod(-Y*.151,Y*.114,.059,"c3321b",ENAMEL)
			_rod(-Y*.159,-Y*.126,.061,ALUMINUM)
			_rod(Y*.027,Y*.092,.06,IVORY,ENAMEL)
			_peg(Y*.108,Y,.058,.034,"a03223",ENAMEL)
			_peg(Y*.136,Y,.039,.047,IRON)
			_rod(Y*.184-X*.055,Y*.184+X*.055,.01,ALUMINUM)
			_hoop(-Y*.036,TOP,.061,.009,IRON)
			_hoop(Y*.103,TOP,.06,.006,BRASS)
			_box(Vector3(-.061,.06,0.),Vector3(.002,.019,.025),"597d72",HIDE,.001)
			_hinge=Basis(X,.23)
		Cast.PIP:
			label="Bow line"
			anchor=Vector3(.483,.66,.181)
			# A doubled catenary, suspended from the two rail knots.
			for strand in (3 if close else 1):
				var lay:=PackedVector3Array()
				for i in (37 if close else 13):
					var u:=i/(36. if close else 12.)
					var n:=TAU*(u*7.5+strand/3.)
					lay.append(Vector3(.014+.008*sin(n),-.224*4.*u*(1.-u)+.008*cos(n),-.196+u*.392))
				_wire(lay,.009 if close else .016,"80512a" if strand==0 else "d0a061",TWILL,X)
		Cast.VEGA:
			label="Storm lantern"
			anchor=Vector3(.346,1.059,.898)
			_lantern(-Y*.305,.109,IRON)
			_hoop(-Y*.014,Basis.IDENTITY,.029,.009,GOLD)
			_rod(-Y*.026,-Y*.063,.013,IRON)
			_hoop(-Y*.054,TOP,.045,.007,GOLD)
			_hoop(-Y*.269,TOP,.101,.009,COPPER)
		Cast.DASH:
			label="Exhaust flap"
			anchor=Vector3(0.,.79,1.129)
			_rod(-X*.064,X*.064,.013,BRASS)
			_peg(-Y*.082,Z,.082,.012,CHILI,ENAMEL)
			_peg(-Y*.082+Z*.009,Z,.062,.009,"8d3425",ENAMEL)
			_peg(-Y*.082+Z*.016,Z,.014,.012,ALUMINUM)
			if close:
				for j in 6:
					var b:=Basis(Z,j*TAU/6.)
					var pos:=-Y*.082+b.x*.039+Z*.019
					_rod(pos-b.x*.013-b.y*.007,pos+b.x*.013+b.y*.007,.004,"522c23")
			_hoop(-Y*.082+Z*.012,Basis.IDENTITY,.074,.006,"e65629",ENAMEL)
		Cast.FERN:
			label="Contact prints"
			anchor=Vector3(-.299,.944,-.823)
			for i in 2:
				var spin:=FRONT*Basis(Z,.21-i*.45)
				var print_pos:=Vector3(-.037+.067*i,-.046-i*.013,-.012*i)
				_mountain(print_pos,.073,spin,i==1)
				_box(print_pos-spin.y*.057,Vector3(.073,.014,.003),LINEN,HIDE,.001,spin)
				if close:_seam(print_pos-spin.y*.057-X*.036-Z*.004,print_pos-spin.y*.057+X*.036-Z*.004,HICKORY,.0012,.009)
			_peg(Vector3.ZERO,-Z,.011,.034,ALUMINUM)
		Cast.RIFF:
			label="Tea mug"
			anchor=Vector3(.249,.374,-1.346)
			_hoop(-Y*.031,FRONT,.032,.007,BRASS)
			var mug:=Vector3(.046,-.083,-.006)
			_rod(mug-Y*.053,mug+Y*.045,.054,"26767a",ENAMEL)
			_hoop(mug+Y*.045,TOP,.054,.005,IVORY,ENAMEL)
			_peg(mug+Y*.044,Y,.046,.003,PINE,HIDE)
			_rod(mug+X*.044,mug+X*.071-Y*.036,.004,LINEN,TWILL)
			_box(mug+X*.074-Y*.044,Vector3(.014,.016,.004),HONEY,HIDE,.003,Basis(Z,.385))
			_hinge=Basis(Z,.54)
		Cast.MICA:
			label="Picnic lid"
			anchor=Vector3(-.071,.909,.571)
			var lid:=Z*.237
			_box(lid,Vector3(.341,.025,.252),"b17237",CROSSCUT,.024)
			_box(lid-Y*.026,Vector3(.295,.004,.217),"c98a47",TIMBER,.003)
			if close:
				for i in 15:
					var y:=-.202+.029*i
					_rod(lid+Vector3(-.294,-.029,y),lid+Vector3(.294,-.029,y),.007,"e3a05b",CROSSCUT)
			for s:float in SIDES:
				_box(lid+Vector3(s*.193,.033,.0),Vector3(.016,.013,.253),BELT,HIDE,.009)
				_peg(lid+Vector3(s*.193,.044,.201),Y,.008,.005,GOLD)
			if close:
				for j in 19:
					var x:=-.315+j*.035
					_rod(Vector3(x,.023,-.008),Vector3(x,.023,.482),.009,"dd9a52",TIMBER)
				for j in 11:
					var z:=.011+.046*j
					_rod(Vector3(-.333,.026,z),Vector3(.333,.026,z),.005,"d9873e",CROSSCUT)
			_wire([lid+Vector3(-.104,.026,-.011),lid+Vector3(-.082,.074,0.),lid+Vector3(.082,.074,0.),lid+Vector3(.104,.026,-.011)],.013,BELT,HIDE)
		Cast.KIP:
			label="Climber mug"
			anchor=Vector3(-.407,1.015,.981)
			_loop(-Y*.076,PORT,Vector2(.043,.081),.009,ALUMINUM)
			_rod(-Y*.032-Z*.043,-Y*.076-Z*.043,.013,BRASS)
			var mug:=-Y*.198
			_hoop(mug+Y*.012-Z*.093,PORT,.056,.011,IVORY,ENAMEL)
			_rod(mug-Y*.074,mug+Y*.064,.088,"2f6d74",ENAMEL)
			_rod(mug+Y*.023,mug+Y*.064,.089,IVORY,ENAMEL)
			_hoop(mug+Y*.067,TOP,.089,.006,IRON)
			_peg(mug+Y*.064,Y,.081,.004,"5d3822",HIDE)
			_peg(mug-X*.077,-X,.033,.014,"bc7c41",HIDE)
			_hinge=Basis(X,-.21)
		Cast.SCOUT:
			label="Survey needle"
			_hinge=Basis(-X,Vector3(0.,.6,.8),Vector3(0.,.8,-.6))
			anchor=Vector3(0.,.594,-.91)+_hinge*Vector3(.145,.139,.117)
			for s:float in SIDES:
				_print(Vector3.ZERO,Basis.IDENTITY,[Vector2.RIGHT*.014,-Vector2.RIGHT*.014,Vector2(.039,.073)*s],CHILI if s>0 else INK)
			_peg(Vector3.ZERO,Z,.01,.007,GOLD)
		Cast.RIO:
			label="Clattering lid"
			anchor=Vector3(0.,.645,-.654)
			var lid:=Vector3(0.,.03,-.283)
			_ball(lid,Vector3(.309,.061,.309),"db4726",ENAMEL)
			_hoop(lid-Y*.013,TOP,.307,.014,IRON)
			_hoop(lid+Y*.017,TOP,.284,.008,"ef6232",ENAMEL)
			_wire([lid+Y*.045-X*.076,lid+Y*.09-X*.059,lid+Y*.098+X*.071,lid+Y*.045+X*.087],.013,INK)
	_keepsake=c._part(c._body,label,anchor)
	_keepsake.basis=_hinge
	c._commit(_keepsake)

func _settle(t:float,steer:float,pace:float,brake:float,load:float,air:float,hit:float)->void:
	var wiggle:=sin(t*6.3+id*.728)*pace
	var recoil:=.27*air-.18*load+.28*brake+.35*hit
	match id:
		Cast.PIP:_rest_pose=Basis(Z,.112+.071*wiggle+.079*steer)
		Cast.DASH:_rest_pose=Basis(X,-.31-.48*pace+.079*wiggle)
		Cast.FERN:_rest_pose=Basis(Z,-.08+.161*steer+.04*wiggle)
		Cast.MICA:_rest_pose=Basis(X,-.312-clampf(.041*air-.038*load+.007*wiggle,0.,.073))
		Cast.SCOUT:_rest_pose=Basis(Z,-.29*steer+.067*wiggle)
		Cast.RIO:_rest_pose=Basis(X,clampf(.029*air-.047*load+.014*wiggle,0.,.07))
		_:
			var intensity:=.46 if id in [Cast.GUS,Cast.VEGA] else 1.
			_rest_pose=Basis(X,intensity*(recoil+.101*wiggle))*Basis(Z,intensity*(.117*steer+.066*wiggle))
	_keepsake.basis=_hinge*_rest_pose

func emote(t:float,energy:float,side:float)->void:
	# Absolute time drives accents so a replay seek never adds impulses.
	if not _keepsake:return
	var bob:=sin(t*14.6+id*.83)
	var tilt:=energy*(.6+.4*bob)
	var accent:=Basis.IDENTITY
	match id:
		Cast.MAPLE:accent=Basis(X,-.29*energy*bob)*Basis(Z,.137*tilt)
		Cast.JUNE:accent=Basis(Z,-.382*tilt)
		Cast.GUS:accent=Basis(X,.149*bob*energy)
		Cast.PIP:accent=Basis(Z,.474*tilt)
		Cast.VEGA:accent=Basis(Z,.255*tilt)
		Cast.DASH:accent=Basis(X,-.704*tilt)
		Cast.FERN:accent=Basis(Z,.274*energy*bob)
		Cast.RIFF:accent=Basis(X,.41*tilt)*Basis(Z,.195*tilt*side)
		Cast.MICA:accent=Basis(X,-.19*tilt)
		Cast.KIP:accent=Basis(X,-.42*tilt)*Basis(Z,-.246*tilt)
		Cast.SCOUT:accent=Basis(Z,energy*(.667*side+.741*bob))
		Cast.RIO:accent=Basis(X,.192*tilt)
	_keepsake.basis=_hinge*_rest_pose*accent
	for flag in _cloth:flag.rotation.x-=.238*tilt
	for i in _mallets.size():_mallets[i].rotation.x+=tilt*(.184 if i==0 else -.221)
	if _awning:_awning.rotation.x-=.16*tilt

# Hardware on the faces the driver sees most. Keep the center of the
# number board clear, even at full bump or with the rear cam reversed.
func _bumper_strap(root:Vector3,hand:float)->void:
	var col:=ALUMINUM if id in [Cast.GUS,Cast.DASH,Cast.MICA] else BRASS
	var span:=.024 if id in [Cast.MAPLE,Cast.GUS,Cast.RIFF] else .017
	_box(root,Vector3(span,.085,.068),col,METAL,.007)
	for s:float in SIDES:
		var q:=root+Vector3(0.,.051*s,.069)
		_peg(q,Z,.011,.004,IRON)
		_peg(q+.004*Z,Z,.008,.006,HONEY)
		var rib:=root+X*hand*s*span*.766
		_rod(rib+Z*.068-Y*.071,rib+Z*.068+Y*.071,.0026,"855537")
	_rod(root+Z*.068-Y*.074,root+Z*.068+Y*.074,.0029,"dba270")
	_peg(root+Y*.085,Y,.009,.003,IRON)

# A rolled steel cup with open interior and an oval loop spot-welded to
# the barrel. Center of the handle is the attachment point on the pack.
func _cup(pin:Vector3,b:Basis,col:String,rad:float,mark:String)->void:
	var p:=pin-b.x*1.377*rad-b.y*.05*rad
	var rail:=PackedVector3Array()
	for i in 17:
		var a:=i*PI/16.
		rail.append(p+(b.x*(.932+.762*sin(a))+b.y*.669*cos(a))*rad)
	_wire(rail,.129*rad,col,ENAMEL,b.z)
	_rod(p-rad*b.y,p-.83*rad*b.y,.914*rad,col,ENAMEL)
	for j:float in SIDES:
		c._grid(24,4,func(u:float,v:float):
			var a:=u*TAU*j
			return p+rad*((b.x*cos(a)-b.z*sin(a))*(.899+.043*j+.06*v)+b.y*(1.994*v-.98)),
			col if j>0 else _grain(col,.52),ENAMEL)
	_hoop(p+b.y*rad*1.014,b*TOP,.962*rad,.088*rad,"eee0be",ENAMEL)
	_hoop(p-b.y*rad*.922,b*TOP,.87*rad,.064*rad,INK)
	_peg(p+b.z*.878*rad,b.z,.542*rad,.144*rad,IVORY,ENAMEL)
	_pine(p+b.z*1.045*rad,b,.938*rad,mark)
	_peg(pin-b.z*.085,b.z,.011,.1,IRON)
	_peg(pin+b.z*.011,b.z,.022,.009,GOLD)

func _blanket_binding(p:Vector3,r:float,w:float,col:String,trim:String)->void:
	for hand:float in SIDES:
		for j in 3:
			var end:=p+X*(w-.027-j*.036)*hand
			var span:=.014 if j==1 else .006
			_rod(end-X*span,end+X*span,r+.0017,trim if j==1 else col,TWILL)

func _trip_kit()->void:
	match id:
		Cast.MAPLE:
			_blanket_binding(Vector3(0.,1.279,.741),.139,.462,"ebcd88","214d42")
			_cup(Vector3(-.176,.799,1.113),Basis(Z,-.644),"1f6859",.091,PINE)
		Cast.JUNE:
			# Brass baggage check, eyelet and string tied to the suitcase.
			var b:=Basis(Z,.321)
			var pin:=Vector3(.159,.807,1.004)
			var center:=pin-b.y*.091
			_box(center,Vector3(.058,.108,.006),"e8bf7c",HIDE,.004,b)
			_box(center-b.y*.036+Z*.007,Vector3(.057,.032,.003),"a2412b",HIDE,.002,b)
			_peg(pin,Z,.016,.008,HICKORY)
			_hoop(pin+Z*.011,b,.014,.0037,GOLD)
			_wire([pin+Z*.016,pin+Vector3(-.033,.041,.009),Vector3(.118,.861,.95),Vector3(.153,.829,.937),pin-Z*.015],.0049,LINEN,TWILL)
			for j in 3:
				var pos:=center+Z*.007+b.y*(.051-j*.014)
				_rod(pos-b.x*.039,pos+b.x*(.018 if j==1 else .039),.0031,IRON)
			_stamp(center-b.y*.036+Z*.012,b,.031,IVORY)
		Cast.GUS:
			# Drop gate latches and the eye on the towing frame.
			for s:float in SIDES:
				var frame:=Vector3(.353*s,.637,1.085)
				_box(frame,Vector3(.029,.112,.007),"8b6b50",METAL,.005)
				_rod(frame-Y*.06,frame+Y*.078,.02,ALUMINUM)
				_peg(frame-Y*.069+Z*.011,Z,.016,.014,GOLD)
				_box(frame+Y*.063+Z*.023,Vector3(.052,.038,.014),IRON,METAL,.008)
				_rod(frame+Y*.056+Z*.035-X*.036,frame+Y*.056+Z*.035+X*.036,.009,GOLD)
				_peg(frame+Y*.077+Z*.037,Z,.008,.005,"c79762")
			_rod(Vector3(0.,.284,.902),Vector3(0.,.284,1.151),.041,IRON)
			_hoop(Vector3(0.,.268,1.151),Basis.IDENTITY,.057,.016,"bb4022")
			_blanket_binding(Vector3(0.,1.305,.708),.128,.416,"e3ba79","723121")
		Cast.PIP:
			# A cork lifebuoy lashed to the canoe stem.
			var pin:=Vector3(0.,.672,1.286)
			_rod(pin-Z*.084,pin,.025,OAK,TIMBER)
			_hoop(pin,Basis.IDENTITY,.133,.039,"d34621",TWILL)
			for k in 4:
				var center:=.6+PI*k*.5
				c._grid(6,12,func(u:float,v:float):
					var a:=center+.357*(u-.5)
					return pin+(X*cos(a)+Y*sin(a))*(.133+.041*cos(v*TAU))+Z*.041*sin(v*TAU),LINEN,TWILL)
				var rope:=PackedVector3Array()
				for j in 12:
					var t:=j/11.
					var a:=center+PI*.5*t
					rope.append(pin+(X*cos(a)+Y*sin(a))*(.17+.03*sin(t*PI)))
				_wire(rope,.008,"d39b5b",TWILL)
			_wire([pin+Y*.13-Z*.063,pin+Y*.18-Z*.021,pin+Y*.179+Z*.027,pin+Y*.119+Z*.039,pin+Y*.083,pin+Y*.126-Z*.05],.009,BRASS)
		Cast.VEGA:
			# Cobalt enamel bezel around the constellation stamped on the case.
			var center:=Vector3(0.,.546,.891)
			_box(center-Z*.006,Vector3(.229,.061,.007),"1c3745",ENAMEL,.006)
			_loop(center+Z*.002,Basis.IDENTITY,Vector2(.231,.064),.006,GOLD)
			for s:float in SIDES:
				var pin:=center+X*.257*s-Z*.002
				_peg(pin,Z,.015,.008,BRASS)
				_peg(pin+Z*.007,Z,.009,.004,GOLD)
				_peg(Vector3(.282*s,.679,.915),Z,.012,.003,GOLD)
			_rod(center-X*.18+Z*.002,center+X*.18+Z*.002,.0024,"e2ad5f")
		Cast.DASH:
			# Six turbine vanes inside a rolled exhaust lip.
			var throat:=Vector3(0.,.705,1.078)
			for side:float in SIDES:
				c._grid(32,1,func(u:float,v:float):
					var spin:=u*TAU*side
					return throat+Z*(.031*v-.016)+(X*cos(spin)+Y*sin(spin))*(.09+side*.008),
					ALUMINUM if side>0. else IRON,METAL)
			_hoop(throat+Z*.015,Basis.IDENTITY,.09,.009,"eccb94")
			_hoop(throat-Z*.014,Basis.IDENTITY,.097,.006,IRON)
			for j in 6:
				var b:=Basis(Z,j*TAU/6.)
				_box(throat+b.x*.039,Vector3(.024,.009,.008),"ab9987",METAL,.004,b*Basis(X,.62))
			_rod(throat-Z*.017,throat+Z*.022,.027,"d79549",METAL,.006)
			for s:float in SIDES:
				for i in 3:
					var p:=Vector3((.131+.044*i)*s,.691,.979-.029*i)
					var b:=Basis(Y,s*(.488+.129*i))
					_box(p,Vector3(.015,.061,.009),IRON,METAL,.01,b)
					_rod(p+b.x*s*.012-Y*.052,p+b.x*s*.012+Y*.048,.006,ALUMINUM)
		Cast.FERN:
			# Film cartridge in a leather sleeve. Leave the center and left of
			# the case clear for the white tip of the fox's swinging tail.
			var base:=Vector3(.286,.595,.911)
			_peg(base,Y,.066,.168,"ebaf34",ENAMEL)
			_peg(base+Y*.164,Y,.068,.014,INK)
			_peg(base+Y*.176,Y,.034,.024,IRON)
			_hoop(base+Y*.147,TOP,.068,.005,CHILI,ENAMEL)
			_hoop(base+Y*.116,TOP,.068,.005,CHILI,ENAMEL)
			_peg(base+Y*.062,Y,.072,.032,HICKORY,HIDE)
			_mount_photo_clips(base)
		Cast.RIFF:
			var board:=Vector3(-.016,.45,.973)
			_peg(board,Y,.07,.214,"307774",ENAMEL)
			_peg(board+Y*.034,Y,.071,.114,"efc777",TWILL)
			_peg(board+Y*.211,Y,.074,.018,"cf9960")
			_peg(board+Y*.228,Y,.03,.019,BRASS)
			_peg(board+Y*.079+Z*.067,Z,.04,.006,"a73125",ENAMEL)
			_pine(board+Y*.079+Z*.074,Basis.IDENTITY,.073,LINEN)
			_hoop(board+Y*.03,TOP,.076,.005,GOLD)
			_hoop(board+Y*.178,TOP,.076,.005,GOLD)
			_rod(board+Z*.075-Y*.017,board+Z*.075+Y*.178,.006,BRASS)
			_blanket_binding(Vector3(.203,1.161,.721),.082,.278,"dfb366","1f5251")
		Cast.MICA:
			# A leather closure with an oval brass turn button.
			var pin:=Vector3(-.071,.766,1.059)
			_box(pin+Y*.034,Vector3(.044,.09,.009),BELT,HIDE,.01)
			_wire([pin+Y*.091-Z*.031,pin+Y*.143-Z*.003,pin+Y*.157+Z*.014,pin+Y*.172+Z*.016],.013,BELT,HIDE,X)
			_box(pin+Z*.013,Vector3(.061,.051,.011),BRASS,METAL,.009)
			_box(pin+Z*.023,Vector3(.047,.023,.007),IRON,METAL,.006)
			_ball(pin+Z*.033,Vector3(.038,.014,.009),GOLD)
			for s:float in SIDES:_peg(pin+Y*.036*s+Z*.023,Z,.006,.004,HONEY)
		Cast.KIP:
			# Climbing rope and a locking carabiner on a bar-tacked loop.
			var knot:=Vector3(.29,.838,1.012)
			_box(knot-.027*Z,Vector3(.047,.031,.072),BELT,HIDE,.012)
			_peg(knot+Z*.044,Z,.014,.017,GOLD)
			var b:=Basis(Z,.18)
			for j in 3:
				var cord:=PackedVector3Array()
				var size:=.067+j*.018
				for i in 27:
					var a:=i*TAU/26.
					cord.append(knot+X*(size*cos(a))+Y*(size*1.335*sin(a)-.112)+Z*(.047+.009*j))
				_wire(cord,.012,"cd6832" if j==1 else "d99643",TWILL)
			var pin:=knot+Vector3(-.024,-.077,.099)
			_wire([pin+b*Vector3(-.021,-.021,0.),pin+b*Vector3(-.04,.062,0.),pin+b*Vector3(-.023,.095,0.),pin+b*Vector3(.02,.1,0.),pin+b*Vector3(.047,.072,0.),pin+b*Vector3(.043,.044,0.),pin+b*Vector3(.016,-.041,0.),pin+b*Vector3(-.012,-.05,0.),pin+b*Vector3(-.021,-.021,0.)],.011,ALUMINUM)
			_rod(pin+b*Vector3(.021,-.027,0.),pin+b*Vector3(.04,.032,0.),.016,"396378",ENAMEL)
		Cast.SCOUT:
			# A folded pocket chart tucked below the wooden scale.
			var b:=Basis(Z,-.036)
			var page:=Vector3(.069,.552,.969)
			for j in 3:
				_box(page-Z*.006*j+X*.006*j,Vector3(.163,.063,.004),"ebd6aa" if j==0 else "b98554",TWILL,.002,b)
			for j in 5:
				var ink:=PackedVector3Array()
				for k in 14:
					var x:=k*.021-.151
					ink.append(page+b*Vector3(x,.018*sin(x*35.+.48*j)+j*.015-.031,.0055))
				_wire(ink,.0018,"c88a5e",HIDE)
			_box(page+X*.073+Z*.006,Vector3(.014,.062,.005),BELT,HIDE,.003,b)
			_peg(page-X*.122+Y*.027+Z*.005,Z,.021,.003,PINE,HIDE)
			_pine(page-X*.122+Y*.027+Z*.009,b,.037,IVORY)
			_rod(page+b*Vector3(-.164,-.036,.021),page+b*Vector3(.185,-.033,.021),.011,"bf3d23",ENAMEL)
			_rod(page+b*Vector3(-.187,-.036,.021),page+b*Vector3(-.164,-.036,.021),.003,"dbc590",TIMBER,.011)
			_rod(page+b*Vector3(.131,-.033,.021),page+b*Vector3(.169,-.033,.021),.013,GOLD)
			for s:float in SIDES:
				var grip:=page+b*Vector3(.091*s,-.033,.021)
				_hoop(grip,b*STARBOARD,.012,.004,BRASS)
				_rod(grip-Z*.013,grip-Z*.072,.009,GOLD)
				_box(grip-Z*.078+Y*.046,Vector3(.018,.063,.009),BELT,HIDE,.007)
		Cast.RIO:
			# Printed rising sun on the drum head. Use the same dye for the
			# rim and pennants, outside the high-contrast number tag.
			var skin:=Vector3(0.,.619,1.065)
			_hoop(skin,Basis.IDENTITY,.319,.005,"934625",HIDE)
			_hoop(skin,Basis.IDENTITY,.297,.003,"b47a39",HIDE)
			for j in 18:
				var b:=Basis(Z,TAU*j/18.)
				var tip:=.281 if j%2==0 else .243
				_print(skin,b,[Vector2(-.031,.19),Vector2(0.,.146),Vector2(.03,.19),Vector2(0.,tip)],"bf4e25" if j%2==0 else "e0a345")
			_peg(skin-Z*.003,Z,.157,.004,"bc4626",HIDE)
			_hoop(skin,Basis.IDENTITY,.161,.006,"e6a04b",HIDE)
			for j in 10:
				var a:=TAU*j/10.
				var lug:=skin+(X*sin(a)+Y*cos(a))*.377
				_peg(lug-Z*.035,Z,.019,.042,BRASS)
				_peg(lug+Z*.006,Z,.013,.011,"edc783")

func _mount_photo_clips(base:Vector3)->void:
	# Flush corners avoid catching Fern's tail on the road.
	var edge:=base+Vector3(-.039,-.042,.098)
	var b:=Basis(Z,.158)
	_mountain(edge,.07,b,true)
	_peg(edge+X*.038+Y*.033+Z*.009,Z,.008,.006,GOLD)
	_rod(base+Y*.075+Z*.075,edge+X*.044+Y*.041,.006,BRASS)
