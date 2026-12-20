extends RefCounted
## One feather is a closed, cupped vane around a curved shaft. Width U is
## signed from the shaft. Store length in negative V because positive V
## is reserved for blend-shape headers by the GPU animation packet.
const FINISH:=17
const X:=Vector3.RIGHT
const Y:=Vector3.UP
const Z:=Vector3.BACK

static func feather(c,p:Vector3,m:Vector3,q:Vector3,outward:Vector3,width:float,
		color:Color,index:int,detail:=0,band:=0.)->void:
	var along:=(q-p).normalized()
	var across:=along.cross(outward).normalized()
	if across.is_zero_approx():return
	var full:bool=c._hero
	var sides:int=([8,12,18] if full else [6,8,8])[detail]
	var steps:int=([9,18,36] if full else [6,7,13])[detail]
	var a:Array=c._geo[FINISH]
	var first:int=a[0].size()
	var phase:=1.623*index
	var cut1:=.754+.105*cos(phase)
	var cut2:=.513+.061*sin(phase)
	var ridges:=.25+.076*sin(phase)
	var ribs:Array[Vector3]=[]
	var rails:Array[Vector3]=[]
	var centers:Array[Vector3]=[]
	for j in steps+1:
		var t:=float(j)/steps
		var ray:=(m-p).lerp(q-m,t).normalized()
		var right:=across.slide(ray).normalized().rotated(ray,.242*sin(phase*2.)*t*t)
		ribs.append(right)
		rails.append(right.cross(ray))
		centers.append(p.lerp(m,t).lerp(m.lerp(q,t),t))
	c._grid(sides,steps,func(u:float,t:float):
		var j:=roundi(t*steps)
		var x:=sin(TAU*u)
		var r:=width*pow(maxf(.0002,sin(PI*pow(t,.906))),.834 if detail==0 else .748)
		var split:=cut1 if x>.0 else cut2
		var notch:float=(.218 if detail>0 else .108)*exp(-pow((t-split)*41.,2.))
		var w:=x*r*(1.-notch*x*x)*(1.+.156*x*sin(phase))
		var lift:=r*(.105*cos(TAU*u)-.183*x*x+.037*pow(absf(cos(TAU*u)),10.))
		return centers[j]+ribs[j]*w+rails[j]*lift+along*r*x*x*ridges,
		"ffffff",FINISH)
	var root:=color.darkened(.341)
	var edge:=color.lightened(.022 if color.v<.4 else .061)
	for j in steps+1:
		var t:=float(j)/steps
		for i in sides+1:
			var x:=sin(TAU*i/sides)
			var dye:=root.lerp(color,smoothstep(.0,.569,t)).lerp(edge,.61*pow(absf(x),3.)*t)
			if band>.0:
				var y:=t-.037*x*x
				dye=dye.darkened(.35*smoothstep(band-.068,band-.034,y))
				dye=dye.lerp(Color("ffedc0"),smoothstep(band-.016,band+.023,y))
			a[2][first+j*(sides+1)+i]=dye
			c._vanes.append(Vector2(x,-t))

	if not full:return
	# Part the outer barbs in little groups past the broad surface. The
	# tips catch the light when the vane is viewed edge-on or in profile.
	var length:=p.distance_to(q)
	var shell:Array=c._geo[5]
	var count:int=[8,16,35][detail]
	for side:float in [-1.,1.]:
		for j in count:
			var t:=.166+.78*(j+.09)/count
			var row:=int(t*steps)
			var f:=t*steps-row
			var center:=centers[row].lerp(centers[row+1],f)
			var right:=ribs[row].lerp(ribs[row+1],f)
			var normal:=rails[row].lerp(rails[row+1],f)
			var run:=normal.cross(right).normalized()
			var r:=width*pow(sin(PI*pow(t,.906)),.834 if detail==0 else .748)
			var spread:=.297*sin(j*.977+phase)+.13*cos(1.71*j)
			var pos:=center+right*r*side*(.769+.13*side*sin(phase))+run*r*.149
			var drive:=run+right*side*(.47+spread-.34*t)
			var hue:=color.lerp(edge,clampf(.589+spread,.0,1.))
			if band>0. and t>band:hue=Color("ffe3b1")
			var size:=minf(.076,length*.416)*(.731+.527*spread)
			var radius:=clampf(width*.066,.00089,.0031)
			c._artist._fiber(shell,pos,normal,size,radius,drive,hue,side*spread,false)

static func crown(face)->void:
	var c=face.c
	var dark:bool=face.id==4
	var h:float=face.head_size.y
	var rows:=(10 if dark else 8) if c._hero else 4
	var across:=(23 if dark else 19) if c._hero else 9
	var rng:=RandomNumberGenerator.new()
	rng.seed=4181 if dark else 6815
	for j in rows:
		var t:float=float(j)/(rows-1)
		var height:=lerpf(-.61,.966,t)
		for i in across:
			var cover:=1.791-.44*smoothstep(.726,1.,t)
			var angle:float=lerpf(-cover,cover,(i+.33*(j%2)+rng.randf_range(-.159,.159))/(across-.7))
			var y:float=minf(.969,height+rng.randf_range(-.038,.038))
			var p:Vector3=face._point(angle,y*h)
			var n:=p.normalized()
			var flow:=(Vector3(.14*sin(angle*1.852),-.811+sin(i*1.81)*.099,.51).slide(n)).normalized()
			if not dark:flow=flow.lerp(-Y,.31).normalized()
			var r:float=rng.randf_range(.872,1.137)
			var length:float=(.21 if dark else .133)*r*(1.-.36*smoothstep(.68,1.,y))
			var shoulder:float=(.031 if dark else .018)*r
			var flare:float=(.103+.092*sin(i*.97-j))*length
			var color:Color
			if dark:
				color=Color("1f1c21").lerp(Color("2d292d"),rng.randf())
				color=color.lerp(Color("1d303c"),.13*absf(sin(angle*1.92)))
			else:
				color=Color("9b451b").lerp(Color("d67f37"),rng.randf())
				if y<-.1:color=color.lerp(Color("ffefc6"),smoothstep(.09,.58,-y))
			var end:=p+flow*length+n*(flare-.173*length)
			var mid:=p+flow*(length*.553)+n*(flare+.087*length)
			feather(c,p-n*.027,mid,end,n,shoulder,color,across*j+i)


static func cheek(face)->void:
	var c=face.c
	# Short straw-colored feathers flare from each corner of the bill.
	for s:float in [-1.,1.]:
		for i in 11:
			var f:=float(i)/10.
			var p:Vector3=face._point(s*(2.493-.055*sin(1.2*i)),-.078-.007*i)
			var tip:=p+Vector3(s*(.108+.022*sin(1.71*i)),.023-.063*f,.176-.014*i)
			var mid:=p.lerp(tip,.497)+Vector3(.026*s,.032,-.021)
			var hue:=Color("ffe1a2") if i%3 else Color("a65420")
			feather(c,p-Vector3(s*.04,.0,-.013),mid,tip,Vector3(.78*s,.1,-.8),.013,hue,i,0)
	# The crest changes into smaller chestnut and honey feathers at the
	# forehead. Keep the goggle-like ring of bare skin around the eye.
	for row in 10:
		var y:=.016+row*.019
		var radius:float=.989*face._width(y/face.head_size.y)
		var w:=minf(radius*.945,.028+.00146*row*row)
		for i in range(-7,8):
			var x:=.0176*(i+.49*(row%2))
			if absf(x)>w:continue
			var p:=Vector3(x,y,face._depth(x,y))
			if Vector2(absf(x)-.13,y-.043).length()<.111:continue
			var n:=p.normalized()
			var flow:=Vector3(.199*sin(i),.927,.273).slide(n).normalized()
			var mid:=p+n*.024+flow*.02
			var hue:=Color(["d57121","e99c2d","fed57e","a94f21"][absi(i*7+row*3)%4])
			feather(c,p-n*.004,mid,p+flow*.052+n*.009,n,.011,hue,i+17*row)
