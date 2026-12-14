extends RefCounted
## NPS centerlines, re-sampled by physical distance on a fitted DEM road.
const scale_m:=1.65
var code:String
var folder:String
var meta:Dictionary
var tree_data:PackedFloat32Array
var edge_data:PackedFloat32Array
var water:float
var TITLES:Array
var length:float
var count:int
var step:float
var points:=PackedVector3Array()
var turns:=PackedFloat32Array()
var curvatures:=PackedFloat32Array()
var _quats:=PackedVector4Array()
var marks:=PackedFloat64Array()
var gps:=PackedFloat64Array()
var plan:=PackedFloat32Array()
func geo(e:float,n:float,h:float)->Vector3:
	return Vector3(e-meta.origin[0],h-meta.datum,meta.origin[1]-n)*scale_m

func chain(gps_m:float)->float:
	var i:=clampi(gps.bsearch(gps_m),1,count)
	return step*(i-1+clampf(inverse_lerp(gps[i-1],gps[i],gps_m),0.,1.))

func _init(id:String)->void:
	code=id
	folder="res://atlas/"+id+"/"
	meta=JSON.parse_string(FileAccess.get_file_as_string(folder+"profile.dat"))
	tree_data=FileAccess.get_file_as_bytes(folder+"grove.dat").to_float32_array()
	edge_data=FileAccess.get_file_as_bytes(folder+"edge.dat").to_float32_array()
	water=(meta.lake-meta.datum)*scale_m
	TITLES=preload("regions.gd").SECTORS[id]
	var data:=FileAccess.get_file_as_bytes(folder+"line.dat").to_float32_array()
	count=data.size()/7
	length=data[6]
	step=length/count
	for i in count:
		points.append(Vector3(data[i*7],data[i*7+1],data[i*7+2]))
		gps.append(data[i*7+3])
		turns.append(data[i*7+4])
		curvatures.append(data[i*7+5])
		var k:=absf(data[i*7+5])
		plan.append(minf(40.5,minf(sqrt(25.5/maxf(.001,k)),1.48/maxf(.001,k))))
	gps.append(meta.length_gps)
	for i in count:
		var fw:=(points[(i+8)%count]-points[posmod(i-8,count)]).normalized()
		var basis:=Basis.looking_at(fw,Vector3.UP)*Basis(Vector3.BACK,-.108*turns[i])
		var r:=basis.get_rotation_quaternion()
		_quats.append(Vector4(r.x,r.y,r.z,r.w))
	for f:float in meta.sectors:marks.append(f)
	# Look ahead for sharp reversals so the kart can slow before the apex.
	for i in range(2*count-1,-1,-1):
		var after:=plan[(i+1)%count]
		plan[i%count]=minf(plan[i%count],sqrt(after*after+2.*27.*step))
	for i in 2*count:
		var prev:=plan[posmod(i-1,count)]
		plan[i%count]=minf(plan[i%count],sqrt(prev*prev+2.*18.*step))

func limit(d:float)->float:
	return plan[int(fposmod(d,length)/step)%count]

func point(d:float,lateral:=0.,y:=0.)->Vector3:
	var u:=fposmod(d,length)/step
	var i:=int(u)%count
	var p:=points[i].lerp(points[(i+1)%count],u-floorf(u))
	if lateral==0. and y==0.:return p
	return p+frame(d)*Vector3(lateral,y,0.)

func frame(d:float)->Basis:
	var u:=fposmod(d,length)/step
	var i:=int(u)%count
	var a:=_quats[i]
	var b:=_quats[(i+1)%count]
	var r:=a.lerp(b if a.dot(b)>0 else -b,u-floorf(u)).normalized()
	return Basis(Quaternion(r.x,r.y,r.z,r.w))

func curve(d:float)->float:
	var u:=fposmod(d,length)/step
	var i:=int(u)%count
	return lerpf(turns[i],turns[(i+1)%count],u-floorf(u))

func section(d:float)->int:
	var f:=fposmod(d,length)
	var i:=0
	while i+1<marks.size() and f>=marks[i+1]:i+=1
	return i

# The measured stations form one complete circuit.
# This race follows just the closed loop and uses no alternate lanes.
var paths:Array[PackedFloat32Array]=[PackedFloat32Array(),PackedFloat32Array([1.e8]),PackedFloat32Array([1.e8])]

func sample(d:float,_path:int,channel:int)->float:
	var i:=int(fposmod(d,length)/step)%count
	match channel:
		0:return fposmod(d,length)
		1:return point(d).x
		2:return point(d).y
		3:return point(d).z
		4:return gps[i]
		5:return 1.
		6:return curvatures[i]
	return 0.

func on_path(_d:float,_path:int)->bool:
	return false

func in_fork(_d:float)->bool:
	return false

func axis(d:float,_path:int)->Vector3:
	return point(d)

func facing(d:float,_path:int)->Basis:
	return frame(d)

func track(d:float,_path:int,lateral:=0.,y:=0.)->Vector3:
	return point(d,lateral,y)

func bend(d:float,_path:int)->float:
	return curve(d)

func ratio(d:float,_path:int,lateral:float)->float:
	var i:=int(fposmod(d,length)/step)%count
	return clampf(1.-lateral*curvatures[i],.65,1.33)

func supplies()->Array:
	return meta.rows
