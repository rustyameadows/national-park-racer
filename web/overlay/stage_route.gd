extends RefCounted
## A single run over a streamed regional survey. Negative stations keep
## the grid on the approach. The exit remains in the same compass frame.
const CELL:=9.0
var code:String
var meta:Dictionary
var TITLES:Array
var scale_m:float
var length:float
var step:float
var count:int
var apron:int
var paths:Array[PackedFloat32Array]=[PackedFloat32Array(),PackedFloat32Array([1.e8]),PackedFloat32Array([1.e8])]
var points:=PackedVector3Array()
var gps:=PackedFloat32Array()
var _turn:=PackedFloat32Array()
var _curve:=PackedFloat32Array()
var _poses:=PackedVector4Array()
var _plan:=PackedFloat32Array()
var _cells:Dictionary={}

func _init(id:String)->void:
	code=id
	var root:="res://atlas/"+id+"/"
	meta=JSON.parse_string(FileAccess.get_file_as_string(root+"profile.dat"))
	TITLES=meta.titles
	scale_m=meta.scale
	length=meta.length
	count=int(meta.count)
	apron=int(meta.apron)
	step=meta.step
	var rows:=FileAccess.get_file_as_bytes(root+"line.dat").to_float32_array()
	var n:=apron+count+1+int(meta.after)
	assert(rows.size()==n*7 and step>0. and apron*step>32.)
	for i in n:
		var offset:=7*i
		var p:=Vector3(rows[offset],rows[offset+1],rows[offset+2])
		points.append(p)
		gps.append(rows[offset+3])
		_turn.append(rows[offset+4])
		var k:=rows[offset+5]
		_curve.append(k)
		k=maxf(.001,absf(k))
		_plan.append(minf(40.5,minf(sqrt(25.5/k),1.48/k)))
		if i==0:continue
		# A thin analytic road replaces millions of redundant tread
		# triangles for the 14 km drive. Include both ends of each segment.
		var last:=points[i-1]
		var a:=last.min(p)-Vector3(8.,0.,8.)
		var b:=last.max(p)+Vector3(8.,0.,8.)
		for z in range(floori(a.z/CELL),floori(b.z/CELL)+1):
			for x in range(floori(a.x/CELL),floori(b.x/CELL)+1):
				var key:=Vector2i(x,z)
				if not _cells.has(key):_cells[key]=[]
				_cells[key].append(i-1)
	for i in n:
		var fw:=(points[mini(n-1,i+4)]-points[maxi(0,i-4)]).normalized()
		var q:=Basis.looking_at(fw,Vector3.UP).get_rotation_quaternion()
		_poses.append(Vector4(q.x,q.y,q.z,q.w))
	for i in range(n-2,-1,-1):
		var later:=_plan[i+1]
		_plan[i]=minf(_plan[i],sqrt(later*later+54.*step))
	for i in range(1,n):
		var before:=_plan[i-1]
		_plan[i]=minf(_plan[i],sqrt(before*before+36.*step))

func wake(d:float,shoulder:float)->float:
	if code=="KELS" or (code=="AMBO" and d>=meta.sectors[2]):return 1.
	return shoulder

func open_stage()->bool:
	return true

func height(p:Vector3)->float:
	var bin:=Vector2i(floori(p.x/CELL),floori(p.z/CELL))
	var best:=64.
	var level:=-INF
	for i:int in _cells.get(bin,[]):
		var a:=points[i]
		var d:=points[i+1]-a
		var u:=p.x-a.x
		var v:=p.z-a.z
		var f:=clampf((d.x*u+d.z*v)/(d.x*d.x+d.z*d.z),0.,1.)
		u-=d.x*f
		v-=d.z*f
		var dist:=u*u+v*v
		if dist<best:
			best=dist
			level=a.y+d.y*f
	return level

func _station(d:float)->float:
	return clampf(apron+d/step,0.,points.size()-1.)

func chain(m:float)->float:
	var i:=clampi(gps.bsearch(m),1,gps.size()-1)
	return (i-1-apron+clampf(inverse_lerp(gps[i-1],gps[i],m),0.,1.))*step

func remaining(d:float)->float:
	var f:=_station(d)
	var i:=mini(int(f),gps.size()-2)
	return clampf(meta.length_gps-lerpf(gps[i],gps[i+1],f-i),0.,meta.length_gps)

func limit(d:float)->float:
	return _plan[int(_station(d))]

func point(d:float,lateral:=0.,y:=0.)->Vector3:
	var u:=_station(d)
	var i:=mini(int(u),points.size()-2)
	var p:=points[i].lerp(points[i+1],u-i)
	if lateral==0. and y==0.:return p
	return p+frame(d)*Vector3(lateral,y,0.)

func frame(d:float)->Basis:
	var u:=_station(d)
	var i:=mini(int(u),points.size()-2)
	var a:=_poses[i]
	var b:=_poses[i+1]
	var r:=a.lerp(b if a.dot(b)>0. else -b,u-i).normalized()
	return Basis(Quaternion(r.x,r.y,r.z,r.w))

func curve(d:float)->float:
	var u:=_station(d)
	var i:=mini(int(u),points.size()-2)
	return lerpf(_turn[i],_turn[i+1],u-i)

func section(d:float)->int:
	var i:=0
	while i+1<meta.sectors.size() and d>=meta.sectors[i+1]:i+=1
	return i

func sample(d:float,_path:int,channel:int)->float:
	var i:=int(_station(d))
	match channel:
		0:return d
		1:return point(d).x
		2:return point(d).y
		3:return point(d).z
		4:return gps[i]
		5:return 1.
		6:return _curve[i]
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
	return clampf(1.-lateral*_curve[int(_station(d))],.65,1.33)

func supplies()->Array:
	return meta.rows
