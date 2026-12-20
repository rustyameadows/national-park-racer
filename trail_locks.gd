extends RefCounted
## Sculpted masses under the free ends. Each lock has its own twist and
## painted tip. The side tufts, forelock and beard are combed separately.
var face
var c
var rng:=RandomNumberGenerator.new()
var bison:=false
var hero:=false
const NAP:=5

func _init(artist)->void:
	face=artist
	c=face.c
	bison=face.id==face.GUS
	hero=c._hero and not Engine.get_main_loop().get_meta("webgpu",false)
	rng.seed=36380233+face.id*13

func lock(p:Vector3,n:Vector3,flow:Vector3,height:float,length:float,width:float,dye:Color)->void:
	var t:Vector3=flow.slide(n).normalized()
	if t.is_zero_approx():return
	var x:=t.cross(n).normalized()
	var spin:=rng.randf_range(-1.,1.)
	var wave:=rng.randf_range(-1.,1.)
	var curve:=PackedVector3Array()
	var axes:Array[Basis]=[]
	var swell:=PackedFloat32Array()
	var bands:=8 if hero else 4
	var around:=7 if hero else 5
	var data:Array=c._geo[NAP]
	var start:int=data[0].size()
	for i in bands+1:
		var f:=float(i)/bands
		var h:=lerpf(-width*1.34,height,1.-pow(1.-f,1.17))
		var roll:=sin(PI*f)*width*.286
		var drift:=spin*f*width*1.8+wave*roll+f*f*width*.467*sin(TAU*f)
		var point:=p+t*length*f+n*(h+roll*.228)+x*drift
		curve.append(point)
		var lobe:=f*.84+.073
		swell.append(width*pow(sin(lobe*PI),.86)*(1.-.876*f*f) if i<bands else .0)
	for i in bands+1:
		var f:=float(i)/bands
		var tangent:Vector3=(curve[mini(bands,i+1)]-curve[maxi(0,i-1)]).normalized()
		var rib:=x.slide(tangent).normalized().rotated(tangent,spin*.658*f)
		axes.append(Basis(rib,tangent,rib.cross(tangent)))
	c._grid(around,bands,func(u,v):
		var k:=roundi(v*bands)
		var a:float=u*TAU
		var r:float=swell[k]*(1.+.084*sin(a*3.+v*4.7))
		return curve[k]+axes[k]*Vector3(sin(a)*r,.0,cos(a)*r*.729),
		"ffffff",NAP)
	for j in range(start,data[0].size()):
		var f:float=(j-start)/(around+1)/float(bands)
		var normal:Vector3=data[1][j]
		data[1][j]=(normal*.46+n*.85).normalized()
		data[2][j]=dye.darkened(.084-.137*f+.033*normal.dot(x))
	if not hero:return
	# Strands around one lock share its wave but separate into finer curls
	# near the end. The last strand is an occasional longer flyaway.
	for k in 5:
		var phase:=rng.randf_range(-1.41,1.41)
		var amplitude:=rng.randf_range(.006,.018)
		var turn:=rng.randf_range(4.,8.7)*signf(wave)
		var radius:=rng.randf_range(.00116,.00264)
		var loose:=rng.randf_range(.041,.089) if k==4 else .026
		var strand:=dye.darkened(rng.randf_range(-.085,.072))
		var at:int=data[0].size()
		for j in range(2,bands+3):
			var f:=float(j-2)/bands
			var a:=phase+f*turn
			var seg:=mini(j,bands)
			var axis:Basis=axes[seg]
			var q:=curve[seg]+axis.y*(loose*maxf(.0,(f-.75)*4.))
			q+=axis.x*(swell[seg]*sin(phase)+amplitude*sin(a)*f)
			q+=n*(swell[seg]*.71*cos(phase)+amplitude*cos(a)*f+.003)
			var bore:=radius*maxf(.012,pow(1.-f,.586))
			var norm:Vector3=(n+x*.328*sin(a)).normalized()
			var color:=strand.darkened(.106-.132*f)
			var first:int=data[0].size()
			for s:float in [-1.,1.]:
				data[0].append(q+axis.x*(s*bore))
				data[1].append(norm)
				data[2].append(color)
			if first>at:
				data[3].append_array(PackedInt32Array([first-2,first,first-1,first-1,first,first+1]))

func mane()->void:
	var count:=195 if hero else 43
	for i in count:
		var level:=.158+1.54*(float(i)/count-.5)+rng.randf_range(-.057,.057)
		var angle:float=i*2.39996+.63+rng.randf_range(-.214,.214)
		var p:Vector3=face._point(angle,level*face.head_size.y)
		if p.z<-.054 and absf(p.x)<.301 and p.y<.185:continue
		var n:Vector3=(p/face.head_size/face.head_size).normalized()
		var phase:=sin(27.*p.x+16.*p.y)
		var high:=smoothstep(.12,.34,p.y)
		var length:=rng.randf_range(.089,.184) if bison else rng.randf_range(.089,.175)
		var w:=rng.randf_range(.035,.064) if bison else rng.randf_range(.021,.048)
		var direction:=Vector3(phase*.46+high*.673,-.824+.114*phase,.878)
		if bison and p.z<-.107 and p.y>.16:
			direction=Vector3(-1.083,-.628,-.21)
			length*=.742
		var lift:=rng.randf_range(.022,.103) if bison else rng.randf_range(.017,.081)
		if bison and p.y>.28:
			direction.y+=.431
			length*=1.207
			lift+=.028*maxf(.0,phase)
		elif not bison and p.z>.0:
			# Long cape over the back of the neck with a central parting.
			length*=1.106+.528*smoothstep(.144,.354,p.z)
			direction+=Vector3(sin(p.x*13.)*.349,-.071,.216)
			lift+=.033
		if p.z<-.122 and absf(p.x)<.285:lift*=.457
		var tone:Color=face._coat(p).darkened(rng.randf_range(-.048,.167 if bison else .075))
		lock(p,n,direction,lift,length,w,tone)
	if bison:_cowlick()

func _cowlick()->void:
	# Climb up from one horn socket and comb across the forehead.
	# Leave the high outside curl loose enough to break the outline.
	var count:=63 if hero else 16
	for j in count:
		var u:=float(j)/count
		var root:=Vector3(.223-.424*u,.219+.214*pow(u,.61),-.0)
		root.z=face._depth(root.x,root.y)
		root.z+=rng.randf_range(.002,.059)
		var n:=Vector3(root.x*.42,.111+u,-.901).normalized()
		var flow:=Vector3(-.95,.286+.598*u,.193)+Vector3(.0,sin(j*5.72)*.364,.0)
		var tip:=rng.randf_range(.048,.119)
		var length:=rng.randf_range(.11,.206)
		var width:=rng.randf_range(.027,.052)
		var dye:=Color(face.fur).darkened(rng.randf_range(-.09,.132))
		lock(root,n,flow,tip,length,width,dye)

func beard()->void:
	var crest:=44 if hero else 13
	for j in crest:
		var x:float=j*2./(crest-1)-1.
		var y:=rng.randf_range(-.255,-.207) if bison else rng.randf_range(-.232,-.184)
		var width:=.296 if bison else .125
		var p:=Vector3(x*width,y,-.384+.117*x*x if bison else face._depth(x*width,y)+.027)
		var n:=Vector3(x*.55,-.318,-1.).normalized()
		var length:float=(.211 if bison else .192)-.075*x*x+rng.randf_range(-.048,.037)
		var tone:=Color(face.fur).darkened(rng.randf_range(-.074,.221 if bison else .074))
		var drift:=Vector3(x*.105+.168*sin(j*3.57),-1.,-.19)
		lock(p,n,drift,rng.randf_range(.024,.075),length,.038 if bison else .026,tone)
		if not hero:continue
		for k in 7:
			var root:=p+Vector3(rng.randf_range(-.013,.013),.011,-.018)
			var reach:=length*rng.randf_range(.84,1.424)
			face._fiber(c._geo[NAP],root,n,reach,rng.randf_range(.0016,.0034),drift,
				tone.lightened(.036),rng.randf_range(-.922,.923),true)
