extends RefCounted
## Branch geometry is built once per species / age / distance band.
## Local height is twenty units, with the measured canopy height applied
## by the MultiMesh at planting time. No rotated billboards or camera LOD.
const UP:=Vector3.UP
const GOLDEN:=2.39996323
enum Species {MAPLE, OAK, MOSS, SPRUCE, REDWOOD, PONDEROSA, LODGEPOLE, SHORE, PINYON, SNAG}
const BARK:=.0
const CROWN:=.34
const MOSS:=.59
const CARD:=.95
var _rng:=RandomNumberGenerator.new()
var v:=PackedVector3Array()
var n:=PackedVector3Array()
var c:=PackedColorArray()
var uv:=PackedVector2Array()
var ix:=PackedInt32Array()
var code:String
var tier:int
var kind:int
var bark:Color
var shade:Color
var light:Color
var waist:float
var lean:Vector3
var bow:Vector3
var crooked:=.0

func _r(a:float,b:float)->float:
	return _rng.randf_range(a,b)

func _dir(a:float)->Vector3:
	return Vector3(cos(a),0.,sin(a))

func _vertex(p:Vector3,normal:Vector3,t:Color,value:float,surface:float,st:=Vector2.ZERO)->void:
	v.append(p)
	n.append(normal.normalized())
	c.append(Color(t.r*value,t.g*value,t.b*value,surface))
	uv.append(st)

func _join(count:int)->void:
	var start:=v.size()-count*2
	for i in count:
		var a:=start+i
		var b:=start+(i+1)%count
		ix.append(a)
		ix.append(b)
		ix.append(a+count)
		ix.append(b)
		ix.append(b+count)
		ix.append(a+count)

func _stem(t:float)->Vector3:
	var h:=maxf(.0,t)
	return UP*t*20.+lean*h+bow*sin(h*4.88)*sqrt(h)+Vector3(sin(13.*h),0.,sin(h*10.))*crooked*sqrt(h)

func _trunk(start:float,top:float)->void:
	var count:int=[18,10,5,3][tier]
	var rings:Array=[[-.14,0.,.021,.047,.115,.19,.3,.47,.62,.77,.91,1.],
		[-.14,.0,.072,.235,.48,.77,1.],[-.14,.012,.36,.67,1.],[-.14,1.]][tier]
	var red:=kind==Species.REDWOOD
	var brown:=bark
	var phase:=_r(0.,TAU)
	for h:float in rings:
		var t:=h*top
		var foot:=1.-smoothstep(.005,.15,t)
		var axis:=_stem(t)
		var radius:=waist*(1.+foot*(.37 if red else .54)-maxf(h,.0)*(.71 if red else .9))
		if kind==Species.SNAG:radius*=1.+.42*h
		for j in count:
			var a:=TAU*j/count
			var flute:=sin(a*5.+phase)+.82*sin(a*8.+.89+t*2.4)
			var side:=_dir(a+.12*sin(t*4.34))
			var r:=radius*(1.+flute*(.062+.072*foot))
			var y:=_r(-.39,.41) if kind==Species.SNAG and h>=.98 else _r(-.016,.016)
			if t>start: brown=bark.darkened(.085)
			var val:=(.953+flute*.115+_r(-.065,.062))*(1.-.29*foot)
			var tex:=Vector2(a*waist,t*20.)
			_vertex(axis+side*r+UP*y,side+UP*foot*.34,brown,val,BARK,tex)
		if h>-.13:_join(count)
	if tier>=2:return
	# Buttresses flare from the stem into the soil, forking over the bank.
	for j in (10 if tier==0 else 6):
		var dir:=_dir(j*GOLDEN+_r(-.18,.18))
		var a:=_stem(.09)+dir*waist*.58
		var b:=dir*waist*_r(1.38,1.95)+UP*waist*.62
		var d:=dir.rotated(UP,_r(-.42,.42))*waist*_r(2.38,4.54)-UP*waist*.58
		_tube([a,b,b.lerp(d,.59)+UP*.145,d],waist*_r(.38,.64),.026,bark,6 if tier==0 else 4)
		if tier==0:
			_tube([b,b.lerp(d,.72)+dir.cross(UP)*.53,d+dir.cross(UP)*waist*2.3],waist*.224,.006,bark,4)
	if tier>0:return
	# Lift strips of bark away from the trunk. Sharp ridges betray the
	# carving in the silhouette even at glancing angles.
	for j in (51 if red else 40):
		var t:=_r(.024,minf(top*.65,.51))
		var a:=GOLDEN*j
		var dir:=_dir(a)
		var length:=_r(.012,.083) if red else _r(.009,.059)
		var foot:=1.-smoothstep(.005,.15,t)
		var m:=waist*(1.+foot*(.37 if red else .54)-t/top*(.71 if red else .9))
		var split:=dir.cross(UP)*m*_r(-.17,.17)
		var w:=m*_r(.083,.215)
		var b:=_stem(t)+dir*m*(1.+.09*sin(a*5.+phase))
		var top_flake:=_stem(t+length)+dir*m*.79+split
		_tube([b-dir*w*1.55,b+UP*length*9.6+split*.51,top_flake],w,.007,bark*_r(.68,1.26),4)
	if code=="REDW" or code=="OLYM":
		# Small bracket fungi grow in overlapping, cream-edged shelves.
		for j in 3:
			var t:=_r(.047,.183)
			var angle:=_r(.0,TAU)
			for k in 4:
				var a:=angle+_r(-.45,.45)
				var axis:=_dir(a)
				var foot:=1.-smoothstep(.005,.15,t)
				var m:=waist*(1.+foot*(.37 if red else .54)-t/top*(.71 if red else .90))
				var anchor:=_stem(t)+axis*m*.94
				var x:=axis*m*_r(.19,.435)
				var z:=axis.cross(UP)*m*_r(.25,.48)
				var y:=UP*m*.075
				_tuft(anchor+x*.47,x,z,y,Color("db9b64"),7,MOSS)
				_tuft(anchor+x*.46+y*.36,x*.92,z*.9,y,Color("8d452c"),7,MOSS)
				t+=_r(.003,.009)

func _tube(path:Array,w:float,tip:float,paint:Color,sides:int,channel:=BARK)->void:
	var along:=.0
	var right:=Vector3.ZERO
	for j in path.size():
		var pos:Vector3=path[j]
		var unit:=float(j)/(path.size()-1)
		var tangent:Vector3=(path[mini(j+1,path.size()-1)]-path[maxi(0,j-1)]).normalized()
		if j==0:
			right=tangent.cross(UP if absf(tangent.y)<.903 else Vector3.RIGHT).normalized()
		else:
			along+=pos.distance_to(path[j-1])
			right=(right-tangent*tangent.dot(right)).normalized()
		var out:=tangent.cross(right)
		var radius:=lerpf(w,tip,unit)
		for i in sides:
			var a:=TAU*i/sides
			var normal:=right*cos(a)+out*sin(a)
			var point:=pos+normal*radius*_r(.918,1.12)
			_vertex(point,normal,paint,.98+.098*normal.y+_r(-.08,.08),channel,Vector2(w*a,along))
		if j>0:_join(sides)

func _spray(root:Vector3,delta:Vector3,wide:Vector3,paint:Color,tile:int,out:Vector3)->void:
	var start:=v.size()
	var tex:=Vector2(float(tile%2),float(tile>>1))*.5
	var normal:Vector3=(out+UP*.48).normalized()
	# Give a spray a broad, rolled highlight from the base to its rim.
	# The thin cutout never needs to turn to face the viewer.
	var flare:=wide.normalized()*.318
	_vertex(root-wide,normal-flare,paint,.735,CARD,tex+Vector2(.0,.5))
	_vertex(root+wide,normal+flare,paint,.799,CARD,tex+Vector2(.5,.5))
	_vertex(root+delta+wide,normal+flare+UP*.38,paint,1.12,CARD,tex+Vector2(.5,.0))
	_vertex(root+delta-wide,normal-flare+UP*.38,paint,1.19,CARD,tex)
	for k:int in [0,1,2,0,2,3]:ix.append(k+start)

func _tuft(p:Vector3,x:Vector3,z:Vector3,y:Vector3,paint:Color,sides:int,face:=CROWN)->void:
	# An asymmetric, notched wedge, dark undercut and pale on its upturned tips.
	var start:=v.size()
	var phase:=_r(-.72,.72)
	# Break the angular peak on large crowns. A second, irregular ring
	# rounds the shoulders while retaining the cut underside.
	var shoulder:=face==CROWN and sides>=7 and y.length_squared()>1.16 and tier<3 and kind!=Species.PINYON
	var a:=x.normalized()
	var b:=z.normalized()
	var up:=y.normalized()
	_vertex(p-y*.69,-up,paint,.72,face,Vector2(.5,1.))
	_vertex(p+y*.98+z*.13,up,paint,1.23,face,Vector2(.5,1.))
	for k in sides:
		var angle:=TAU*k/sides+phase
		var ca:=cos(angle)
		var sa:=sin(angle)
		var pos:=p+x*ca*_r(.73,1.27)+z*sa*_r(.72,1.28)+y*_r(-.49,.24)
		_vertex(pos,a*ca+b*sa+up*.25,paint,_r(.84,1.14),face,Vector2(float(k%2),.0))
		var l:=start+2+k
		var r:=start+2+(k+1)%sides
		ix.append(start)
		ix.append(l)
		ix.append(r)
		if not shoulder:
			ix.append(start+1)
			ix.append(r)
			ix.append(l)
	if shoulder:
		for k in sides:
			var angle:=TAU*(k+.27)/sides+phase
			var rim:=x*cos(angle)+z*sin(angle)
			var pos:=p+rim*(.71+.113*sin(3.46*k+phase))+y*(.69+.143*cos(1.7*k+phase))
			var facing:=a*cos(angle)+b*sin(angle)+up*1.11
			_vertex(pos,facing,paint,1.05+.115*sin(k+phase),face,Vector2(float(k%2),.64))
			ix.append(start+1)
			ix.append(start+2+sides+(k+1)%sides)
			ix.append(start+2+sides+k)
		_join(sides)

func _fir_crown(start:float,width:float,fall:float)->void:
	var pine:=kind==Species.PONDEROSA or kind==Species.SHORE
	var layers:int=[15,13,10,9][tier]
	var count:int=[10,8,5,4][tier]
	var bulk:float=[.373,.423,.53,.87][tier]
	var phase:=_r(.0,TAU)
	for j in layers:
		var f:=float(j)/(layers-1)
		var t:=lerpf(start,1.,1.-pow(1.-f,1.24))
		var p:=_stem(t)
		var r:=width*bulk*pow(maxf(.00005,1.-f),fall)
		if j==0:r*=.13
		elif j%2==0:r*=.56 if not pine else .68
		if j==layers-1:r=.02
		var base:=shade.lerp(light,.092+f*.44)
		for k in count:
			var a:=TAU*(k+.44*(j%2))/count+phase
			var ray:=_dir(a)
			var pos:=p+ray*r*_r(.71,1.24)
			pos.y+=_r(-.31,.19)*r
			var tone:=_r(.84,1.14)
			if (j%2)==1:
				tone+=.158
			else:tone-=.112
			_vertex(pos,ray+UP*(.83 if j%2==1 else -.44),base,tone,CROWN)
		if j>0:_join(count)

func _cones(start:float,width:float,fall:float)->void:
	var pine:=kind==Species.PONDEROSA or kind==Species.SHORE
	var fir:=kind==Species.SPRUCE or kind==Species.REDWOOD
	var count:int=[39,27,31,0][tier]
	if tier==3 and code not in ["GRSM","OLYM","REDW"]:count=17
	if kind==Species.LODGEPOLE:count=int(count*.83)
	_fir_crown(start,width,fall)
	if tier<=2:
		# Fanned vertical leaders keep the upper silhouette broken into
		# small climbing sprays instead of ending in an empty spike.
		for k in 7:
			var unit:=float(k)/7.
			var a:=_dir(k*GOLDEN)
			var tip:=_stem(.903+unit*.066)
			var size:=1.31-unit*.48
			_spray(tip,(UP+a*.68)*size,a.cross(UP)*size*.44,shade.lerp(light,.51+unit*.24),3,a)
	for j in count:
		var f:=float(j)/count
		var t:=lerpf(start-.032,.979,1.-pow(1.-f,1.23))
		var ray:=_dir(j*GOLDEN+_r(-.26,.26))
		var side:=ray.cross(UP)
		var p:=_stem(t)
		var w:=width*_r(.84,1.31)*pow(1.-f,fall)
		var rise:=_r(-.28,.065) if fir else _r(-.07,.31)
		rise+=f*.17
		var knee:=p+ray*w*.61+UP*w*(rise*.7-.084)
		var tip:=p+ray*w+UP*w*rise
		var span:=tip-knee
		var thickness:=_r(.124,.213)
		if pine:thickness+=.082
		var val:=_r(.118,.62)+.31*f
		var tint:=shade.lerp(light,val)
		if tier<2:
			var r:=waist*(.17-.084*f)
			_tube([p,knee,tip],r,.013,bark,4)
		if tier>=2:
			# A splayed fork fills the gap between whorls on the hillside.
			var outer:=tip-p
			var wing:=side.rotated(ray,.70 if j%2 else -.76)
			var spread:=(w*.39+.43)
			_spray(p+outer*.16,outer*1.16+UP*.11,wing*spread,tint,3,ray)
			if j%3!=1 and tier==2:
				_spray(p+outer*.34,outer*.77+UP*.23,wing.rotated(ray,1.39)*spread*.79,tint,3,ray)
			continue
		var mass:=.27 if tier==0 else .46
		var hub:=knee.lerp(tip,.24)
		var vol:=w*thickness
		_tuft(hub,(tip-p)*mass,side*vol*.87,UP*vol*(.78 if pine else .68),tint,7 if tier==0 else 5)
		# Side lobes form hanging plumose fans on spruce and flatter,
		# open cushions on the crown of the ponderosa.
		var fan:=w*_r(.207,.34)
		for s in (4 if tier==0 else 2):
			var sign_side:=1. if s%2 else -1.
			var b:=p.lerp(knee,.73) if s<2 else knee.lerp(tip,.46)
			var dart:=ray*w*_r(.18,.37)+side*sign_side*fan
			dart.y+=w*(_r(-.214,.054) if fir else _r(.026,.27))
			var leaf_color:=shade.lerp(light,val+_r(-.11,.21))
			var normal:=(ray+side*sign_side).normalized()
			if tier>0:
				# At mid distance the outer fans do more for the outline
				# than another solid lump. Keep crossing needles at the ends.
				var wing:=dart.cross(UP).normalized()*dart.length()
				_spray(b,dart*1.29,wing*.69,leaf_color,3 if fir else 1,normal)
				_spray(b+dart*.29,dart*1.14-UP*vol*.52,wing*.32+UP*vol*.85,leaf_color,3 if fir else 1,normal)
				continue
			_tuft(b+dart*.53,dart*.49,(dart.cross(UP)).normalized()*vol*.56,UP*vol*.57,leaf_color,5)
			var radius:=dart.length()
			var axis:=dart.cross(UP).normalized()
			var tile:=3 if fir else 1
			_spray(b+dart*.18,dart*1.34,axis*radius*.67,leaf_color,tile,normal)
			_spray(b+dart*.54,dart*1.03+UP*radius*.34,(UP+axis*sign_side*.6)*radius*.49,leaf_color,tile,normal)
			if fir:
				_spray(b+dart*.67,(Vector3.DOWN*.67+normal*.45)*radius,axis*radius*.41,leaf_color,3,normal)
		if tier==0:
			var root:=knee.lerp(tip,.44)
			_spray(root,span+UP*(.03 if fir else .32),side*vol*1.08,tint,3 if fir else 1,ray)
			_spray(root,span*1.07,UP*vol*1.22,tint,3 if fir else 1,ray)
			if code=="OLYM" and j%3==0:_curtain(knee,tip,ray,1.6)
		elif j%2==0:
			_spray(knee,span*1.42,UP*w*.34,tint,3 if fir else 1,ray)

func _curtain(a:Vector3,b:Vector3,normal:Vector3,depth:float)->void:
	var chartreuse:=Color("a2af41").lerp(Color("70812c"),_r(.01,.9))
	var delta:=b-a
	var length:=delta.length()
	if length<.05:return
	var p:=a.lerp(b,.49)
	var drift:=normal.cross(UP)*_r(-.25,.25)
	_spray(p,Vector3.DOWN*depth+drift,delta*.65,chartreuse,2,normal)
	_spray(p+delta*.18,Vector3.DOWN*depth*.71-drift,normal*length*.37,chartreuse,2,delta.normalized())
	if tier>0:return
	_tube([a+UP*.14,p+UP*.13,b+UP*.14],.26,.132,chartreuse,5,MOSS)
	for j in 3:
		var q:=a.lerp(b,_r(.16,.91))
		var l:=depth*_r(.27,.98)
		_tube([q,q+Vector3.DOWN*l*.41+drift*.36,q+Vector3.DOWN*l+drift*.72],_r(.057,.132),.007,chartreuse,3,MOSS)
		_tuft(q+UP*.185,delta*.208,normal*.26,UP*.31,chartreuse,6,MOSS)

# Downturned branches dress the dark underside of a crown. The camera
# sees this edge first, especially on the black oaks at Cook’s Meadow.
func _frill(center:Vector3,size:float,phase:float,paint:Color,tile:int,count:int)->void:
	for j in count:
		var angle:=TAU*j/count+phase
		var ray:=_dir(angle)
		var side:=ray.cross(UP)
		var base:=center+(ray*.31-UP*.159)*size
		var fall:=.39+.534*absf(sin(angle*1.8))
		var reach:=(ray*(.91+.136*sin(j*4.3))-UP*fall)*size
		var wing:=(side+UP*.58*cos(j*2.87))*size*.73
		var color:=paint.lerp(light,.164+.151*cos(angle))
		_spray(base,reach,wing,color,tile,ray)
		if count>4:
			_spray(base+side*.11,ray*size,(UP-side*.46)*size*.78,color,tile,ray)

func _broad(start:float,width:float)->void:
	var shag:=kind==Species.MOSS
	var arid:=kind==Species.PINYON
	var count:int=[10,9,7,4][tier]
	for j in count:
		var f:=float(j)/(count-1)
		var base:=lerpf(start,.56,f)
		var dir:=_dir(j*GOLDEN+_r(-.45,.45))
		var side:=dir.cross(UP)
		var reach:=width*_r(.59,1.07)*(1.-.54*f)
		var root:=_stem(base)
		var tip:=root+dir*reach
		tip.y=lerpf(start*20.+4.,18.72,pow(f,.74))+_r(-1.3,1.4)
		if tier==3:tip=tip.lerp(_stem(.66),.296)
		var val:=.27+f*.4+_r(-.18,.102)
		var tint:=shade.lerp(light,val)
		var bend:=side*_r(-1.1,1.4)
		var elbow:=root.lerp(tip,.43)+bend+Vector3.DOWN*_r(.08,1.68)
		var wrist:=root.lerp(tip,.71)-bend*.37+Vector3.DOWN*.69
		var radius:=waist*_r(.31,.61)
		if tier<2:
			_tube([root,elbow,wrist,tip],radius,.085,bark,7 if tier==0 else 4)
		elif tier==2:_tube([root,tip],radius,.048,bark,3)
		if shag and tier<2:
			_curtain(elbow,wrist,side,_r(1.7,3.6))
			if tier==0:_curtain(root,elbow,side,_r(.78,2.7))
		var size:=width*_r(.274,.463)
		if tier==3:size=width*.64
		var core:=size*(.83 if arid else .69 if tier<3 else .89)
		_tuft(tip,dir*core,side*core*.93,UP*core*(.73 if arid else 1.04),tint,8 if tier<2 else 6)
		if tier<3:
			if arid:
				if tier==0:_frill(tip,size,GOLDEN*j,tint,1,4)
			else:_frill(tip,size,GOLDEN*j,tint,0,6 if tier<2 else 3)
		if tier>2:
			if code not in ["GRSM","OLYM","REDW"]:
				for k in 3:
					var a:=_dir(k*GOLDEN+j)
					_spray(tip,a*size*1.39,(UP+a.cross(UP)*.68)*size*.88,tint,0,a)
			continue
		var forks:int=[6,4,2][tier]
		for k in forks:
			var ray:=_dir(k*GOLDEN+f*5.2)
			var across:=ray.cross(UP)
			var hub:=wrist if k%2 else elbow
			var b:=tip+ray*size*_r(.56,1.04)+UP*size*_r(-.61,.72)
			if k==0:b=elbow+side*size*.84+UP*size*.27
			var mid:=hub.lerp(b,.48)+side*_r(-.54,.39)-UP*.28
			var w:=size*_r(.48,.81)
			var t:=shade.lerp(light,val+_r(-.16,.334))
			if tier==0:_tube([hub,mid,b],radius*.44,.034,bark,4)
			if tier<2:
				_tuft(b,ray*w*.71,across*w*.65,UP*w*.57,t,7 if tier==0 else 5)
				if not arid:_frill(b,w,k*GOLDEN+j,t,0,4 if tier==0 or kind==Species.OAK else 2)
			if tier==0 and shag and k%3==0:_curtain(mid,b,across,_r(1.,2.14))
			if tier==2:
				for sign_side:float in [-1.,1.]:
					var wing:=ray*.78+across*sign_side*.58+UP*_r(-.24,.38)
					_spray(tip.lerp(b,.35),wing*w*1.84,(across*.59+UP*.87)*w*1.24,t,0,ray)
				continue
			for i in (7 if tier==0 else 3):
				var axis:=_dir(i*GOLDEN+k*1.57)
				var a:=axis.cross(UP)
				var l:=w*_r(.64,1.1)
				var rise:=_r(-.93,.93)
				var sprig:=axis+UP*rise
				var p:=b+sprig*w*.52
				var hue:=shade.lerp(light,val+_r(-.14,.39))
				if tier==0 and i%4==0:
					_tuft(p+sprig*l*.29,axis*l*.42,a*l*.42,UP*l*.42,hue,5)
				var tile:=1 if arid else 0
				_spray(p,sprig*l*1.34,(a+UP*_r(-.75,.85))*l*.74,hue,tile,axis)
				if tier==0:
					_spray(p,sprig*l*1.21+UP*l*.38,(UP-a*.38)*l*.68,hue,tile,axis)
					_spray(b-UP*w*.29,(axis*.72-UP*.86)*l,(a*.93+axis*.52)*l*.52,hue,tile,axis)

func _stubs(start:float)->void:
	if tier>1 and kind!=Species.SNAG:return
	var dead:=kind==Species.SNAG
	var count:=19 if dead else 11
	if tier>0:count=int(count*.51)
	for j in count:
		var t:=_r(.102,maxf(.14,start))
		var dir:=_dir(j*GOLDEN)
		var p:=_stem(t)
		var reach:=waist*_r(1.31,3.12)
		if dead:reach+=_r(.36,2.11)
		var to:=p+dir*reach+UP*reach*_r(-.41,.52)
		var elbow:=p.lerp(to,.67)-UP*.148
		var w:=waist*_r(.103,.225)
		_tube([p,elbow,to],w,w*.26,bark,5 if tier==0 else 3)
		if tier==0 and j%3==0:
			_tube([elbow,elbow+dir.rotated(UP,-.62)*reach*.47+UP*.34],w*.62,.016,bark,4)

func carve(park:String,species:int,band:int,variant:int)->ArrayMesh:
	code=park
	tier=band
	kind=species
	_rng.seed=23909+species*1217+variant*47+band*233
	bark=Color("8d5637")
	shade=Color("264335")
	light=Color("829d44")
	waist=_r(.318,.503)
	lean=_dir(_r(.0,TAU))*_r(.1,1.73)
	bow=_dir(_r(.0,TAU))*_r(.11,.55)
	crooked=_r(.016,.132)
	var start:=_r(.27,.47)
	var width:=_r(3.14,4.03)
	var fall:=_r(.55,.79)
	var broad:=false
	match species:
		Species.MAPLE:
			bark=Color("795541")
			match variant%4:
				0:shade=Color("8e3419");light=Color("ff9826")
				1:shade=Color("b45d13");light=Color("ffde4d")
				2:shade=Color("731e1d");light=Color("fa5622")
				3:shade=Color("7b5a18");light=Color("facc29")
			broad=true
			start=_r(.19,.32)
			width=_r(4.9,6.7)
			waist=_r(.45,.71)
			crooked=.36
		Species.MOSS:
			bark=Color("6b4632")
			shade=Color("364d1e")
			light=Color("acd052")
			broad=true
			start=_r(.15,.21)
			width=_r(5.7,7.5)
			waist=_r(.713,.912)
			lean*=2.56
			crooked=.49
			bow*=2.37
		Species.OAK:
			bark=Color("694634")
			shade=Color("654423") if variant%2 else Color("4d5423")
			light=Color("efb72c") if variant%2 else Color("c9c044")
			broad=true
			start=_r(.179,.26)
			width=_r(5.71,7.47)
			waist=_r(.54,.78)
			crooked=.52
			bow*=2.33
		Species.PINYON:
			bark=Color("705344")
			shade=Color("3c482f")
			light=Color("9eac67")
			start=.181
			width=_r(8.1,9.47)
			broad=true
			waist=.874
			lean*=2.71
			crooked=.74
		Species.SHORE:
			shade=Color("203d30")
			light=Color("80913f")
			bark=Color("774636")
			width=_r(4.28,5.56)
			start=_r(.208,.36)
			waist=.563
			fall=.42
			lean+=Vector3(2.1,.0,1.2)
			crooked=.34
		Species.REDWOOD:
			shade=Color("173935")
			light=Color("64813b")
			bark=Color("a14a2c")
			start=_r(.42,.55)
			waist=_r(.351,.564)
			width=_r(1.79,2.61)
			fall=.63
			lean*=.37
			crooked=.026
			bow*=.334
		Species.SPRUCE:
			shade=Color("1e3b38")
			light=Color("5b8e55")
			bark=Color("74432e")
			start=_r(.097,.28)
			width=_r(2.42,3.68)
			fall=_r(.78,.96)
			waist=_r(.291,.455)
			lean*=.48
			if code=="OLYM" or code=="REDW":
				shade=Color("153d31")
				light=Color("79973f")
				bark=Color("78452f")
				waist=.47
		Species.LODGEPOLE:
			start=_r(.321,.56)
			shade=Color("243b2d")
			light=Color("738e45")
			bark=Color("84593b")
			width=_r(2.26,2.81)
			waist=_r(.24,.316)
			fall=.49
			lean*=.52
			bow*=.47
		Species.PONDEROSA:
			start=_r(.378,.53)
			width=_r(3.37,4.25)
			fall=_r(.36,.63)
			waist=_r(.427,.569)
			bark=Color("a3542c")
			light=Color("94a847")
		Species.SNAG:
			bark=Color("a8967e") if code!="SUCR" else Color("554239")
			waist=.35
			start=.89
			crooked=.074
			if code=="SUCR":waist=.59
	_trunk(start,.659 if broad else .951)
	if broad:_broad(start,width)
	elif species!=Species.SNAG:_cones(start,width,fall)
	if not broad:_stubs(start)
	var data:=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=v
	data[Mesh.ARRAY_NORMAL]=n
	data[Mesh.ARRAY_COLOR]=c
	data[Mesh.ARRAY_TEX_UV]=uv
	data[Mesh.ARRAY_INDEX]=ix
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	return mesh
