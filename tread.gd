extends RefCounted
## The exact triangle buffers sent to the renderer also define the tread.
## Index by horizontal cell once. Four tire probes then cost local tests
## only, including through a fork where the two ribbons can overlap.
const CELL:=1.38
var bins:Dictionary={}
var p:=PackedVector3Array()
var u:=PackedVector3Array()
var v:=PackedVector3Array()
var area:=PackedFloat32Array()

func index_strip(pts:PackedVector3Array,tri:PackedInt32Array)->void:
	for j in range(0,tri.size(),3):
		var a:=pts[tri[j]]
		var b:=pts[tri[j+1]]
		var c:=pts[tri[j+2]]
		var x:=b-a
		var y:=c-a
		var det:=x.x*y.z-x.z*y.x
		if absf(det)<.000001:continue
		var id:=p.size()
		p.append(a)
		u.append(x)
		v.append(y)
		area.append(1./det)
		var lo:=a.min(b).min(c)/CELL
		var hi:=a.max(b).max(c)/CELL
		for z in range(floori(lo.z),floori(hi.z)+1):
			for k in range(floori(lo.x),floori(hi.x)+1):
				var key:=z*4096+k
				if not bins.has(key):bins[key]=[]
				bins[key].append(id)

func surface(q:Vector3)->float:
	var y:=support_height(q)
	return y if is_finite(y) else q.y

# Leave a missing road distinguishable from a level patch at a ramp lip.
func support_height(q:Vector3)->float:
	var cell:=floori(q.z/CELL)*4096+floori(q.x/CELL)
	if not bins.has(cell):return -INF
	var best:=-INF
	for i:int in bins[cell]:
		var d:=q-p[i]
		var s:=(d.x*v[i].z-d.z*v[i].x)*area[i]
		if s<-.00001 or s>1.00001:continue
		var t:=(d.z*u[i].x-d.x*u[i].z)*area[i]
		if t<-.00001 or s+t>1.00001:continue
		var y:=p[i].y+s*u[i].y+t*v[i].y
		if y>best and absf(y-q.y)<.485:best=y
	return best
