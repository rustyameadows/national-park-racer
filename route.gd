extends RefCounted
## Hidden Valley. Station zero is the fork with the trailhead spur.
const TITLES:=["Valley gate","Granite chute","Joshua flats","Boulder fork","West wall","Sunset bend","Wind window","Home stretch"]
const STARTS:=[0.,170.,339.,534.,688.,804.,887.,1060.]
const scale_m:=1.62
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
var dem:=FileAccess.get_file_as_bytes("res://elevation.dat").to_float32_array()
func geo(e:float,n:float,h:float)->Vector3:
	return Vector3(e-576500.,h-1270.,3764100.-n)*scale_m

func height(e:float,n:float)->float:
	var x:=clampf(e-575900.5,0.,1198.999)
	var z:=clampf(3764699.5-n,0.,1198.999)
	var j:=int(z)*1200+int(x)
	return lerpf(lerpf(dem[j],dem[j+1],x-int(x)),lerpf(dem[j+1200],dem[j+1201],x-int(x)),z-int(z))

func chain(gps_m:float)->float:
	var i:=clampi(gps.bsearch(gps_m),1,count)
	return step*(i-1+clampf(inverse_lerp(gps[i-1],gps[i],gps_m),0.,1.))

func _init()->void:
	var data:=FileAccess.get_file_as_bytes("res://trace.dat").to_float32_array()
	count=data.size()/7
	length=data[6]
	step=length/count
	for i in count:
		points.append(Vector3(data[i*7],data[i*7+1],data[i*7+2]))
		gps.append(data[i*7+3])
		turns.append(data[i*7+4])
		var k:=absf(data[i*7+5])
		curvatures.append(data[i*7+5])
		plan.append(minf(40.5,minf(sqrt(25.5/maxf(.001,k)),1.48/maxf(.001,k))))
	gps.append(1366.8403)
	for i in count:
		var fw:=(points[(i+8)%count]-points[posmod(i-8,count)]).normalized()
		var basis:=Basis.looking_at(fw,Vector3.UP)*Basis(Vector3.BACK,-.108*turns[i])
		var r:=basis.get_rotation_quaternion()
		_quats.append(Vector4(r.x,r.y,r.z,r.w))
	for f:float in STARTS:marks.append(chain(f))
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

# All routes share main-line stations. These two separate lanes are authored
# course features. Ratio converts odometer speed to progress on the main trace.
var paths:Array[PackedFloat32Array]=[PackedFloat32Array(),FileAccess.get_file_as_bytes("res://sand.dat").to_float32_array(),FileAccess.get_file_as_bytes("res://jump.dat").to_float32_array()]

func sample(d:float,path:int,channel:int)->float:
	var data:=paths[path]
	var u:=clampf((fposmod(d,length)-data[0])/step,0.,data.size()/8.-1.)
	var i:=mini(int(u),data.size()/8-2)
	return lerpf(data[i*8+channel],data[i*8+channel+8],u-i)

func on_path(d:float,path:int)->bool:
	if path==0:return false
	var f:=fposmod(d,length)
	return f>=paths[path][0] and f<=paths[path][-8]

func axis(d:float,path:int)->Vector3:
	if not on_path(d,path):return point(d)
	return Vector3(sample(d,path,1),sample(d,path,2),sample(d,path,3))

func facing(d:float,path:int)->Basis:
	if not on_path(d,path):return frame(d)
	var r:=Basis.looking_at(axis(d+2.2,path)-axis(d-2.2,path),Vector3.UP)
	var w:=smoothstep(0.,16.,minf(fposmod(d,length)-paths[path][0],paths[path][-8]-fposmod(d,length)))
	if w<1.:return frame(d).slerp(r,w)
	return r

func track(d:float,path:int,lateral:=0.,y:=0.)->Vector3:
	return axis(d,path)+facing(d,path)*Vector3(lateral,y,0.)

func bend(d:float,path:int)->float:
	if not on_path(d,path):return curve(d)
	return tanh(sample(d,path,6)*21.)

func in_fork(d:float)->bool:
	return on_path(d,1) or on_path(d,2)

# Motion is in physical wheel travel. Convert that distance to progress
# along the survey, including the lengthening of the outside lane.
func ratio(d:float,path:int,lateral:float)->float:
	var i:=int(fposmod(d,length)/step)%count
	if on_path(d,path):
		return maxf(.22,sample(d,path,5)*clampf(1.-lateral*sample(d,path,6),.68,1.3))
	return clampf(1.-lateral*curvatures[i],.65,1.33)

func supplies()->Array:
	return [.083,.185,.279,.357,.537,.611,.764,.875,.962]
