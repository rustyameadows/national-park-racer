extends RefCounted
## Hand-built, folded leaves. All flower heads, fronds, stalks and stems use
## solid facets. This keeps their little silhouettes intact against the sky.
enum Species {FERN, SORREL, MUSHROOM, SALAL, GRASS, HAY, LUPINE, PAINTBRUSH, DAISY, SEEDLING, LEAVES, ASTER, TRILLIUM}
const UP:=Vector3.UP
const SPIRAL:=2.39996323
const PETAL:=.66
const WOOD:=.91
const CURL:=.11
const GREEN:=.24
const LEAF:=.42
var rng:=RandomNumberGenerator.new()
var v:=PackedVector3Array()
var n:=PackedVector3Array()
var c:=PackedColorArray()
var uv:=PackedVector2Array()
var idx:=PackedInt32Array()
var park:String

func r(a:float,b:float)->float:
	return rng.randf_range(a,b)

func ray(a:float)->Vector3:
	return Vector3(cos(a),0.,sin(a))

func add(p:Vector3,normal:Vector3,color:Color,amount:float,type:float,u:=0.,t:=0.)->void:
	v.append(p)
	n.append(normal.normalized())
	c.append(Color(color.r*amount,color.g*amount,color.b*amount,type))
	uv.append(Vector2(u,t))

func tri(i:int,j:int,k:int)->void:
	idx.append(i)
	idx.append(j)
	idx.append(k)

func stalk(p:Vector3,q:Vector3,a:Vector3,b:Vector3,col:Color,t1:float,t2:float,surface:=GREEN)->void:
	var i:=v.size()
	var normal:=a.cross(q-p).normalized()+UP*.64
	add(p-a,normal,col,.7+.21*t1,surface,-1.,t1)
	add(p+a,normal,col,.61+.22*t1,surface,1.,t1)
	add(q-b,normal,col,.81+.23*t2,surface,-1.,t2)
	add(q+b,normal,col,.97+.19*t2,surface,1.,t2)
	tri(i,i+1,i+2)
	tri(i+1,i+2,i+3)

func leaf(p:Vector3,d:Vector3,w:Vector3,col:Color,light:=1.,type:=LEAF)->void:
	var i:=v.size()
	var across:=w.normalized()
	var normal:=UP+d.normalized()*.47
	var k:=p+d*.47
	var center:=k+UP*w.length()*.35
	add(p,normal,col,.67*light,type)
	add(k-w,normal-across*.42,col,.92*light,type,-1.,.51)
	add(center,normal,col,1.05*light,type,0.,.5)
	add(k+w,normal+across*.42,col,.87*light,type,1.,.5)
	add(p+d,normal+d.normalized()*.25,col,1.16*light,type,.0,1.)
	tri(i,i+1,i+2)
	tri(i,i+2,i+3)
	tri(i+1,i+2,i+4)
	tri(i+2,i+3,i+4)

func needle(p:Vector3,d:Vector3,w:Vector3,col:Color,val:=1.,type:=GREEN)->void:
	var i:=v.size()
	var normal:=d.normalized()+UP*1.07
	add(p-w,normal,col,val*.75,type,-1.,.0)
	add(p+w,normal,col,val*.83,type,1.,.0)
	add(p+d,normal,col,val*1.17,type,.0,1.)
	tri(i,i+1,i+2)

func drop(p:Vector3,diameter:float,h:float,col:Color,face:float,sides:=5)->void:
	var i:=v.size()
	add(p-UP*h,Vector3.DOWN,col,.56,face)
	add(p+UP*h,UP,col,1.18,face)
	for k in sides:
		var d:=ray(TAU*k/sides)
		add(p+d*diameter*.5,d+UP*.51,col,r(.84,1.12),face)
		var a:=i+2+k
		var b:=i+2+(k+1)%sides
		tri(i,a,b)
		tri(i+1,b,a)

func _frond(root:Vector3,d:Vector3,span:float,height:float,w:float,col:Color,count:int)->void:
	var side:=d.cross(UP)
	var a:=root
	for j in count:
		var f:=float(j+1)/count
		var b:=root+d*span*pow(f,1.238)+UP*(height*(1.-pow(1.-f,2.8))-f*f*f*span*.56)
		var tangent:=(b-a).normalized()
		stalk(a,b,side*(.018-.009*f),side*(.016-.011*f),col.lerp(Color("cee163"),.38),f-.1,f)
		if j>0:
			var length:=w*(1.-f*.86)*(.91+.17*sin(PI*f))
			var width:=span*(.68-.18*f)/count
			for sign_side:float in [-1.,1.]:
				var p:=a.lerp(b,.23 if sign_side<.0 else .54)
				var out:=side*sign_side*length+tangent*(.061+.33*length)
				out.y+=.009+length*(.19-.28*f+.17*sin(j*1.7))
				var across:=(tangent+UP*(.39*cos(j*2.4)))*width
				var hue:=col.lerp(Color("d4d945"),.056+.27*f)
				# The short pinnae near the tip barely open into a fold.
				if j==1 or j>=count-2:needle(p,out,across*.79,hue,.91+.126*f)
				else:leaf(p,out,across,hue,.91+.126*f)
		a=b
	leaf(a,(d-UP*.31)*.19,side*.038,col,1.16)

# Two crossed strands of new growth unfurl in a spiral above the older
# sword-shaped fronds. The curl is visible even against a dark tree trunk.
func _crozier(d:Vector3,rise:float)->void:
	var side:=d.cross(UP)
	var copper:=Color("828128")
	var fresh:=Color("d4cf4b")
	var p:=d*.081-UP*.069
	var radius:=.135*rise
	var center:=p+UP*rise+d*(radius+.105)
	var q:=center-d*radius
	for j in 15:
		if j>0:
			var a:=j*.593
			q=center+(UP*sin(a)-d*cos(a))*radius*(1.-.053*j)
		var w:=(.021-j*.00091)*rise
		var perp:=(q-p).cross(side).normalized()
		var shade:=copper.lerp(fresh,.22+.051*j)
		stalk(p,q,side*w,side*w,shade,.4,.8,CURL)
		stalk(p,q,perp*w,perp*w,shade,.4,.8,CURL)
		if j==0:
			for k in 6:
				var b:=p.lerp(q,.46+.08*k)
				var out:=side*(1. if k%2 else -1.)+UP*.71
				needle(b,out*.081,d*.025,Color("a7bd36"),1.,CURL)
		p=q

func fern()->void:
	var fronds:=10 if park=="OLYM" or park=="REDW" else 8
	for j in fronds:
		var age:=float(j)/fronds
		var dir:=ray(j*SPIRAL+r(-.13,.13))
		var p:=dir*.059- UP*.073
		var width:=r(.231,.324)
		var shade:=Color("29703a").lerp(Color("98b832"),age*.74+r(.01,.21))
		_frond(p,dir,r(1.12,1.38)*(.99-age*.57),r(.77,.86)+age*.34,width,shade,10 if age<.57 else 7)
	if park=="OLYM" or park=="REDW":
		_crozier(ray(.74),1.257)
		_crozier(ray(3.07),.94)

func _heart(p:Vector3,d:Vector3,size:float,col:Color)->void:
	var side:=d.cross(UP).normalized()
	for sign_side:float in [1.,-1.]:
		var petal:=d+side*sign_side*.36
		leaf(p,petal*size,side*size*.318,col)

func sorrel()->void:
	for j in 24:
		var root:=ray(j*SPIRAL)*sqrt(r(.0,1.))*.723-UP*.076
		var head:=root+UP*r(.172,.41)+ray(j*SPIRAL+.7)*.082
		var shade:=Color("368132").lerp(Color("8cc737"),r(.0,1.))
		stalk(root,head,ray(j)*.009,ray(j)*.005,shade,.0,1.)
		for k in 3:
			var d:=ray(TAU*k/3.+j)
			_heart(head,d+UP*r(-.05,.26),r(.101,.184),shade)
		if j%9==1:_bloom(root,head+UP*.14,.078,Color("f8f2df"),5)

func mushroom()->void:
	var capcolor:=Color("bf3a15").lerp(Color("f17c20"),r(.06,.91))
	for j in 8:
		var p:=ray(j*SPIRAL)*r(.084,.44)-UP*.041
		var size:=r(.65,1.42)
		var head:=p+(UP*r(.192,.37)+ray(j*SPIRAL)*.06)*size
		drop(p.lerp(head,.43),.108*size,head.distance_to(p)*.79,Color("fad3a8"),WOOD)
		drop(head,.302*size,.047*size,Color("fde0ae"),WOOD,9)
		var i:=v.size()
		add(head+UP*.128*size,UP,capcolor,1.33,WOOD)
		for k in 9:
			var out:=ray(k*TAU/9.)
			add(head+out*.169*size,out+UP*.37,capcolor,r(.81,1.13),WOOD)
			tri(i,i+1+k,i+1+(k+1)%9)
		if j%2==0:
			for k in 4:
				drop(head+(ray(k*1.86)*.075+UP*.07)*size,.026,.011,Color("ffdfa6"),WOOD,3)

func shrub()->void:
	var rust:=park=="GRSM" or park=="ACAD"
	var tint:=Color("52732a").lerp(Color("923925"),r(.14,1.) if rust else .0)
	var sun:=Color("d69327") if rust else Color("89a939")
	for j in 14:
		var d:=ray(j*SPIRAL)
		var p:=d*r(.0,.31)-UP*.193
		var top:=p+d*r(.31,.62)+UP*r(.41,1.07)
		var elbow:=p.lerp(top,.41)+UP*r(.02,.09)
		stalk(p,elbow,d.cross(UP)*.026,d.cross(UP)*.012,Color("704534"),.1,.3,WOOD)
		stalk(elbow,top,d.cross(UP)*.012,d.cross(UP)*.006,Color("9e7041"),.3,.7,WOOD)
		for k in 9:
			var f:=float(k+1)/9.
			var axis:=ray(j*SPIRAL+k*2.5)
			var hub:=elbow.lerp(top,f)
			leaf(hub,axis*r(.21,.35)+UP*r(.028,.163),axis.cross(UP)*r(.074,.15),tint.lerp(sun,r(.0,.51)+f*.38))
		if j%3==0:
			var berry:=Color("3a5277") if park=="ACAD" else Color("c83320")
			for k in 4:
				drop(top+ray(k*1.79)*.044+UP*.041,.064,.033,berry,WOOD,4)

func grass(straw:bool)->void:
	var cool:=park=="MORA" or park=="ROMO"
	var green:=Color("60832a") if not cool else Color("426f38")
	var gold:=Color("c49235") if straw else Color("b3b537")
	if park=="YELL":gold=Color("e2b352")
	var count:=82 if not straw else 68
	for j in count:
		var side:=ray(j*SPIRAL)
		var p:=side*sqrt(r(.0,1.))*.74- UP*r(.054,.161)
		var axis:=side.rotated(UP,r(-1.,1.))
		var w:=axis.cross(UP)*r(.015,.032)
		var tip:=p+axis*r(.067,.38)+UP*r(.263,.76)
		var crease:=p.lerp(tip,.56)+UP*r(.03,.143)
		var tint:=green.lerp(gold,r(.56,1.) if straw else r(.0,.64))
		stalk(p,crease,w,w*.69,tint,.0,.54)
		needle(crease,tip-crease,w*.69,tint.lerp(Color("e5c64c"),.19))
		if j%6==1 and straw:
			var head:=tip+UP*.164+axis*.094
			stalk(crease,head,w*.21,w*.13,tint,.4,1.)
			leaf(tip,head-tip,w*.88,Color("efc97c"),1.,PETAL)

func _bloom(base:Vector3,head:Vector3,size:float,petals:Color,count:int)->void:
	var axis:=(head-base).normalized()
	var across:=axis.cross(Vector3.RIGHT).normalized()
	var stem:=Color("698830")
	stalk(base,head,across*.014,across*.009,stem,.0,.93)
	stalk(base,head,axis.cross(across)*.014,axis.cross(across)*.009,stem,.0,.93)
	var lean:=ray(r(.0,TAU))*r(.12,.57)
	for j in count:
		var d:=ray(TAU*j/count)
		var w:=d.cross(UP)
		d.y+=d.dot(lean)+.27+r(-.26,.19)
		leaf(head,d*size,w*size*minf(.61,3.38/count),petals,1.,PETAL)
	drop(head+UP*size*.21,size*.68,size*.24,Color("ffb31e"),PETAL)
	for j in 3:
		var d:=ray(SPIRAL*j)
		leaf(base.lerp(head,.25+.17*j),d*.174+UP*.131,d.cross(UP)*.039,stem)

func flower(species:int)->void:
	var shade:=Color("fbba2c")
	if species==Species.ASTER:
		shade=Color("c596f2") if park=="ACAD" else Color("fff5e2")
		if park=="ROMO":shade=Color("9ebcfd")
	if species==Species.TRILLIUM:shade=Color("f8f2e6")
	var count:=5 if species==Species.TRILLIUM else 8
	for j in count:
		var d:=ray(SPIRAL*j)
		var root:=d*r(.061,.717)-UP*.094
		var head:=root+UP*r(.46,.88)+d*r(.018,.21)
		if species==Species.TRILLIUM:
			head.y*=.64
			for k in 3:
				var a:=ray(TAU*k/3.+j)
				leaf(head-UP*.081,a*.25+UP*r(-.04,.077),a.cross(UP)*.117,Color("699039"))
			_bloom(root,head,.114,shade,3)
		else:_bloom(root,head,r(.088,.162),shade,7 if species==Species.DAISY else 8)

func raceme(species:int)->void:
	var lupine:=species==Species.LUPINE
	var green:=Color("638638")
	var color:=Color("5b65cf") if lupine else Color("f14d21")
	var light:=Color("c4aafb") if lupine else Color("ff9b35")
	if park=="GRSM" and not lupine:
		color=Color("e18c18")
		light=Color("f9e666")
	for j in 5:
		var dir:=ray(j*SPIRAL)
		var root:=dir*r(.09,.52)-UP*.107
		var top:=root+dir*r(.047,.31)+UP*r(.79,1.23)
		var w:=dir.cross(UP)
		stalk(root,top,w*.021,w*.009,green,.0,1.)
		stalk(root,top,dir*.021,dir*.009,green,.0,1.)
		for k in 8:
			var d:=ray(k*SPIRAL+j)
			var hub:=root.lerp(top,.16+k*.042)
			leaf(hub,d*.184+UP*.214,d.cross(UP)*.049,green)
		var total:=22 if lupine else 16
		for k in total:
			var f:=float(k)/total
			var hub:=top.lerp(root,(1.-f)*(.32 if lupine else .22))
			var raylet:=ray(k*SPIRAL)
			var tone:=color.lerp(light,f*.82+r(-.07,.18))
			var size:=1.-.42*f
			var d:=(raylet*.079+UP*(.076 if lupine else .12))*size
			leaf(hub,d,raylet.cross(UP)*.046*size,tone,1.,PETAL)
			if k%3==1 and lupine:needle(hub+d*.64,UP*.044,raylet.cross(UP)*.027,Color("ede7ee"),1.,PETAL)

func seedling()->void:
	var bark:=Color("79452b")
	for j in 4:
		var direction:=ray(j*PI*.5)
		stalk(Vector3.DOWN*.21,UP*1.96,direction*.065,direction*.012,bark,.0,1.,WOOD)
	for j in 35:
		var f:=float(j)/35.
		var dir:=ray(j*SPIRAL)
		var axis:=UP*lerpf(.19,1.94,f)
		var w:=pow(1.-f,.69)*r(.39,.82)
		var d:=dir*w+UP*(f*.18+.037)
		var side:=dir.cross(UP)
		var tone:=Color("174431").lerp(Color("819b43"),f*.47+r(.03,.57))
		leaf(axis,d,side*w*.34,tone)
		for k in 5:
			var p:=axis+d*(k*.126+.16)
			var out:=d*.38+side*w*(.31 if k%2 else -.31)+UP*r(.021,.158)
			needle(p,out,side*w*.12,tone,1.08)
	for j in 6:
		var axis:=ray(SPIRAL*j)
		needle(UP*1.78,axis*.131+UP*.34,axis.cross(UP)*.054,Color("849a38"))

func autumn()->void:
	for j in 48:
		var root:=ray(j*SPIRAL)*sqrt(r(.01,1.))*.88+UP*r(.012,.082)
		var d:=ray(r(.0,TAU))
		var w:=d.cross(UP)
		var c1:=Color("ba3d16").lerp(Color("f4b025"),r(.0,1.))
		for k in 3:
			needle(root,(d+w*(k-1)*1.38)*.117+UP*r(.012,.044),w*.044,c1,1.,PETAL)

func _sward(plant:int)->void:
	var dark:=park=="REDW" or park=="OLYM"
	var brown:=park=="GRSM" or park=="YELL"
	var span:=.88 if plant in [Species.SORREL,Species.TRILLIUM,Species.MUSHROOM] else 1.18
	var low:=Color("314922") if dark else Color("8f5225") if brown else Color("6c7526")
	var light:=Color("899e32") if dark else Color("cf9639") if brown else Color("bdba4f")
	for j in 78:
		var side:=ray(SPIRAL*j)
		var root:=side*sqrt(r(.01,.93))*span-UP*.16
		var axis:=side.rotated(UP,r(-1.46,1.46))
		var w:=axis.cross(UP)*r(.023,.071)
		var d:=axis*r(.09,.28)+UP*r(.241,.57)
		if plant==Species.MUSHROOM or plant==Species.SORREL:d.y*=.67
		if plant==Species.SALAL:d.y*=1.21
		needle(root,d,w,low.lerp(light,r(.051,.93)))
	if plant==Species.SALAL or plant==Species.FERN:
		for j in 16:
			var a:=ray(j*SPIRAL)
			leaf(a*.37-UP*.147,a*r(.21,.51)+UP*r(.37,.64),a.cross(UP)*.132,low.lerp(light,r(.12,.78)))

func create(code:String,plant:int,seeded:int)->ArrayMesh:
	park=code
	rng.seed=790121+886*plant+17401*seeded
	match plant:
		Species.FERN:fern()
		Species.SORREL:sorrel()
		Species.MUSHROOM:mushroom()
		Species.SALAL:shrub()
		Species.GRASS:grass(false)
		Species.HAY:grass(true)
		Species.LUPINE,Species.PAINTBRUSH:raceme(plant)
		Species.DAISY,Species.TRILLIUM,Species.ASTER:flower(plant)
		Species.SEEDLING:seedling()
		Species.LEAVES:autumn()
	if plant!=Species.LEAVES:_sward(plant)
	var data:=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=v
	data[Mesh.ARRAY_NORMAL]=n
	data[Mesh.ARRAY_COLOR]=c
	data[Mesh.ARRAY_TEX_UV]=uv
	data[Mesh.ARRAY_INDEX]=idx
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return mesh
