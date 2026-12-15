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
	_box(p,h,col,HIDE,.052,b)
	var rim:=Vector3(h.x+.006,h.y+.007,h.z*.146)
	_box(p+b.z*h.z*.44,rim,edge,HIDE,.013,b)
	for side:float in SIDES:
		for height:float in SIDES:
			var corner:=p+b*Vector3((h.x-.042)*side,(h.y-.04)*height,h.z-.036)
			_box(corner,Vector3(.06,.059,.049),edge,HIDE,.03,b)
			_peg(corner+b.z*.044,b.z,.008,.008,BRASS)
		var point:=p+b.z*h.z+b.x*side*h.x*.67
		_box(point,Vector3(.044,.051,.013),BRASS,METAL,.007,b)
		_box(point+Y*.016+b.z*.02,Vector3(.027,.046,.012),GOLD,METAL,.008,b)
		_peg(point+b.z*.033,b.z,.011,.006,IRON)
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
		var n:=52 if close else 16
		for j in n+1:
			var a:=float(j)/n
			var angle:=a*PI*5.4
			coil.append(end+s*x*.009+(y*cos(angle)+z*sin(angle))*r*(.046+.84*a))
		_wire(coil,r*.106,_grain(col,1.06),TWILL,x)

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
		_peg(lid+Z*h.z*.336,Z,.018,.007,BRASS)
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
		return span*Vector3((.751*u+.042*sin(u*TAU))*side,-.063*u-.632*(1.-u*.956)*v,.608*u+.131*sin(u*TAU+.26*v)*u)
	c._begin()
	c._grid(7,3,point,col,TWILL,false)
	c._grid(7,3,func(u:float,v:float):return point.call(u,1.-v),col,TWILL,false)
	if close:
		var edge:=PackedVector3Array()
		for j in 8:edge.append(point.call(float(j)/7.,.95))
		_wire(edge,.0027,_grain(col,.8),TWILL,Y)
		var mark:Vector3=point.call(.271,.475)
		var axis:=Vector3(.636,0.,-.762*side).normalized()
		var tangent:=Y.cross(axis)
		for s:float in SIDES:
			var under:=mark+s*axis*.009
			if id==Cast.VEGA:
				for j in 5:
					var a:=j*TAU/5.
					_rod(under,under+span*.149*(Y*cos(a)+tangent*sin(a)),span*.041,HONEY,TWILL,.001)
			elif id==Cast.MAPLE or id==Cast.GUS:
				_rod(under-Y*.117*span,under+Y*.053*span,.004,IVORY,TWILL)
				for j in 3:
					var root:=under+Y*(j-1)*span*.051
					_rod(root,root+Y*.079*span,span*(.091-.016*j),IVORY,TWILL,.001)
			else:
				_peg(mark,axis*s,span*.078,.009,IVORY,TWILL)
	c._commit(node)

func _mudguard(k:int,col:String)->void:
	var front:=k>=2
	var side:=1. if k%2==1 else -1.
	var radius:=.34 if front else .381
	var w:=.157 if front else .19
	var sweep:=1.086 if front else 1.232
	var steps:=12 if not close else 24
	var here:=func(t:float,angle:float,inset:float):
		var bend:=radius+.039*sqrt(1.-t*t*.994)+inset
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
	if id==Cast.RIFF:_tent()
	for flag in _flags:_pennant(flag)
	if id==Cast.MICA:
		for k in 4:_mudguard(k,"f8e3ac")
	elif id==Cast.GUS:
		for k in 4:_mudguard(k,"df985a")
	elif id==Cast.RIO:
		for s:float in SIDES:_mallet(s)

func react(t:float,steer:float,pace:float,brake:float,load:float,air:float,hit:float)->void:
	for node in _cloth:
		node.rotation.y=sin(t*15.6+id)*(.091+pace*.223)-.294*steer
		node.rotation.x=.114-.286*pace+.045*sin(t*17.15)+.16*load
	for k in _mallets.size():
		_mallets[k].rotation.x=sin(t*9.3+k*1.24)*(.039+pace*.1)+.18*load+.11*hit
	if _awning:
		_awning.rotation.x=.076*sin(8.741*t)*(.22+pace)-.086*air+.054*brake


func _tent()->void:
	_awning=c._part(c._body,"Riff canvas",Vector3(.521,1.401,.704))
	c._begin()
	var shape:=func(t:float,u:float):
		return Vector3(.241*t-.032*u+.047*sin(PI*t+1.71*u)*u,.215*t-.117*sin(PI*t)-u*(.245+.08*sin(PI*t)),.268*t+.128*u)
	for layer in [0,1]:
		for half in [0,1]:
			c._grid(6,5,func(u:float,v:float):
				return shape.call((half+u)/2.,v if layer==0 else 1.-v),"ecb346" if not half else "c55b2b",TWILL,false)
	for q:float in [0.,.5,1.]:
		var seam:=PackedVector3Array()
		for j in 6:seam.append(shape.call(q,j/5.))
		_wire(seam,.0055,"995730",TWILL,X)
	var tip:Vector3=shape.call(1.,1.)
	_rod(tip,tip-Y*.112,.004,IRON)
	_peg(tip-Y*.138,Y,.018,.031,BRASS)
	c._commit(_awning)
