extends RefCounted
## The load strap rises from the low hip, folds through a buckle and
## returns to the high shoulder. All its fittings use the same surface.
const Cast=preload("trail_racers.gd")
const CLOTH:=3
const LEATHER:=1
const ALLOY:=2
var tailor
var car:Node3D
var id:int
var angle:float
var mid:float
var w:float
var linen:bool
var fine:bool
var dye:String
var thread:String
var frame_color:String
var length:=.0
var rows:Array[Transform3D]=[]
var lengths:=PackedFloat32Array()
var buckle:=.0

func _init(rig)->void:
	tailor=rig
	car=rig.c
	id=rig.id
	linen=id==Cast.MAPLE
	fine=car._hero and not Engine.get_main_loop().get_meta("webgpu",false)
	angle=1. if linen else -1.
	w=.059 if linen else .032 if id==Cast.JUNE else .052
	mid=.486 if linen else .729 if id==Cast.JUNE else .814 if id==Cast.KIP else 1.028
	dye={Cast.MAPLE:"d88731",Cast.JUNE:"874928",Cast.GUS:"683419",Cast.KIP:"884528"}[id]
	thread="ffd186" if linen else "c68754"
	frame_color="c2a37b" if linen else "c38e5b"

func _at(d:float)->Transform3D:
	var j:=clampi(lengths.bsearch(d),1,lengths.size()-1)
	return rows[j-1].interpolate_with(rows[j],clampf(inverse_lerp(lengths[j-1],lengths[j],d),.0,1.))

func _path()->void:
	var count:=94 if fine else 36
	for i in count+1:
		var a:=lerpf(-1.263,2.46,float(i)/count)
		var t:=a/(PI*.52)
		var p:Vector3=tailor._sling_at(t)
		var along:Vector3=(tailor._sling_at(t+.007)-tailor._sling_at(t-.007)).normalized()
		var normal:=Vector3(sin(a)*angle,.0,-cos(a))
		var slope:float=(p.y-tailor._seat_center.y)/tailor._r.y
		normal.y=clampf(slope*.85,-.22,.601)
		var z:=normal.slide(along).normalized()
		var x:Vector3=-angle*along
		var y:=z.cross(x)
		if i>0:length+=p.distance_to(rows[-1].origin)
		lengths.append(length)
		rows.append(Transform3D(Basis(x,y,z),p))
		if a<mid:buckle=length

func _web(lo:float,hi:float,half:float,raise:float,layer:bool)->void:
	var count:=maxi(5,ceili((hi-lo)/(.029 if fine else .068)))
	var stations:Array[Transform3D]=[]
	var extent:=PackedFloat32Array()
	for j in count+1:
		var v:=float(j)/count
		var d:=lerpf(lo,hi,v)
		var row:=_at(d)
		var r:=half
		var h:=raise
		if layer:
			# Doubled tail with a little air under the fold and two
			# chamfered corners where the weft has been cut back.
			r*=1.-.398*(1.-smoothstep(.0,.092,v))
			h+=.009*sin(PI*v)+.009*smoothstep(.81,1.,v)
		row.origin+=row.basis.z*h
		stations.append(row)
		extent.append(r)
	var depth:=.007 if layer else .009
	var color:=dye if not layer else "c68232" if linen else "995736"
	car._grid(20 if fine else 8,count,func(u,v):
		var j:=roundi(v*count)
		var x:float=sin(TAU*u*angle)
		var y:float=cos(TAU*u)
		return stations[j]*Vector3(0.,extent[j]*signf(x)*pow(absf(x),.419),depth*signf(y)*pow(absf(y),.464)),
		color,CLOTH if linen else LEATHER)
	if not fine:return
	for s:float in [-1.,1.]:
		var trim:=PackedVector3Array()
		for i in count+1:
			trim.append(stations[i]*Vector3(0.,s*extent[i]*.945,depth*.517))
			if i==count:continue
			var p:=stations[i]*Vector3(.0,s*extent[i]*.77,depth*.948)
			var q:=stations[i+1]*Vector3(.0,s*extent[i+1]*.77,depth*.948)
			car._camp._seam(p,q,thread,.00154,.018)
		car._camp._wire(trim,.0022,"b46c2a" if linen else "552f23",LEATHER,Vector3.UP)

func _fittings()->void:
	var m=car._camp
	var row:=_at(buckle)
	var b:=row.basis
	var p:=row.origin+b.z*.029
	var r:=w*.169
	# Cast frame, spinning sleeve, pin, and a duller split keeper.
	m._loop(p,b,Vector2(w*1.116,w*1.183),r,frame_color)
	var pin:=p-b.x*angle*w*1.112
	m._rod(pin-b.y*.92*w,pin+b.y*.92*w,r*1.344,"dac29d",ALLOY)
	var top:=pin+b.z*r*.783
	m._rod(top,top+b.x*angle*w*1.472,r*.733,"b57b3e",ALLOY)
	m._rod(top+b.x*angle*w*1.47,top+b.x*angle*w*1.64-b.z*.021,r*.716,frame_color,ALLOY,.0028)
	for j in 4:
		var g:=_at(buckle-w*(.51+.885*j))
		var center:=g.origin+g.basis.z*(.032 if j<3 else .014)
		m._hoop(center,g.basis,r*.866,r*.24,"84461d",LEATHER)
		m._peg(center,g.basis.z,r*.719,.0005,"2d1b14",LEATHER)
	var keeper:=_at(buckle-w*2.26)
	m._box(keeper*Vector3(.0,.0,.036),Vector3(.222*w,1.067*w,.007),"65361f",LEATHER,.004,keeper.basis)
	for s:float in [-1.,1.]:
		var tack:=keeper*Vector3(.0,.825*w*s,.044)
		m._peg(tack,keeper.basis.z,r*.485,.0015,frame_color)
		m._box(keeper*Vector3(.0,1.035*w*s,.021),Vector3(.222*w,.007,.022),"50291a",LEATHER,.003,keeper.basis)

func fit()->void:
	_path()
	_web(.0,length,w,.0,false)
	if fine:
		_web(buckle-3.537*w,buckle+1.156*w,w*.858,.018,true)
		_fittings()
