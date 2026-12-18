extends RefCounted
## Positions here are horizontal metres east and south of the park's UTM
## origin. Only render transforms use enlarged game units. Nothing in the
## surface query uses race distance, a racing lane or a lap counter.
const CELL:=6.
const Stand=preload("stand.gd")
var stand:=Stand.new()
const OUTSIDE:=-100000.
var scale_m:float
var code:String
var bounds:Rect2
var tiles:={}
var solids:={}
var num_solids:=0
# A cap denotes a fitted rock or log. Other footprints (trees, posts, walls)
# stay solid even when they stand on the same patch as a rock.
var caps:Dictionary={}
# An independent tire-only layer. Low chips never obstruct feet, prevent
# a map landing, stop the orbit arm or invalidate a Lost & Found approach.
var chips:Dictionary={}
# The visit has one solid return building in terrain metres. Store the
# transform and simple volumes only, never a reference to the scene.
var shelter_from_world:=Transform3D.IDENTITY
var shelter_bounds:Array[AABB]=[]
var grid:float
var paths:={}
var anchors:=PackedVector2Array()
var length:float
var ds:float
var boards:Array[Vector2]=[]
var has_deck:={}
const Field=preload("field.gd")
var field:Field
var missing:=0

class Patch:
	var vertices:PackedVector3Array
	var side:int
	var jump:int
	var low:Vector2
	var inverse:float
	var vertical:float

	func height(at:Vector2)->float:
		var uv:=(at-low)*inverse
		var i:=clampi(floori(uv.x),0,side-2)
		var j:=clampi(floori(uv.y),0,side-2)
		var k:=jump+i+j*(side+2*int(jump>0))
		var step:=side+2*int(jump>0)
		# Atlas positions have a 1/64-unit quantization. Measure offsets
		# between the visible vertices and use the renderer's diagonal.
		var a:=vertices[k]
		var u:=clampf((at.x-a.x*vertical)/((vertices[k+1].x-a.x)*vertical),0.,1.)
		var v:=clampf((at.y-a.z*vertical)/((vertices[k+step].z-a.z)*vertical),0.,1.)
		if u+v<=1.:
			return (a.y+u*(vertices[k+1].y-a.y)+v*(vertices[k+step].y-a.y))*vertical
		var h:=vertices[k+step+1].y
		return (h+(1.-u)*(vertices[k+step].y-h)+(1.-v)*(vertices[k+1].y-h))*vertical

func _init(trail:RefCounted)->void:
	scale_m=trail.scale_m
	code=trail.code
	grid=96. if code=="JOTR" else 32.
	# Map extents and all support samples use the same local metres.
	field=Field.new(code)
	bounds=field.bounds
	length=trail.length
	ds=length/trail.path.size()
	boards=trail.boards
	for j in trail.path.size():
		var a:Vector3=trail.path[j]
		var p:=Vector2(a.x,a.z)/scale_m
		anchors.append(p)
		# Every half metre is sufficient for the station index. Only a
		# small neighborhood needs to be examined for each wheel.
		if j%4:continue
		var key:Vector2i=Vector2i((p/CELL).floor())
		var deck:=false
		for span in boards:
			if j*ds>span.x-1. and j*ds<span.y+1.:deck=true
		for x in range(key.x-1,key.x+2):
			for y in range(key.y-1,key.y+2):
				var cell:=Vector2i(x,y)
				if not paths.has(cell):paths[cell]=[]
				paths[cell].append(j)
				if deck:has_deck[cell]=true

func tile(v:PackedVector3Array,side:int,skirt:=true)->void:
	# Joshua Tree's vertical hems are separate meshes. Atlas tiles carry a
	# one-vertex skirt. Neither is a surface a wheel can sit on.
	var j:=0 if code=="JOTR" or not skirt else side+1
	var low:=Vector2(v[j].x,v[j].z)/scale_m
	var last:=v[v.size()-1-j]
	var width:=roundi(last.x/scale_m-low.x)
	var origin:=low.round()
	if not bounds.grow(28.).intersects(Rect2(origin,Vector2.ONE*width)):return
	var t:=Patch.new()
	t.side=side if j==0 else side-2
	t.vertices=v
	t.jump=j
	t.low=origin
	t.inverse=(t.side-1.)/width
	t.vertical=1./scale_m
	var corner:=Vector2i((origin/grid).round())
	for x in roundi(width/grid):
		for z in roundi(width/grid):
			tiles[corner+Vector2i(x,z)]=t

func bare(p:Vector2)->float:
	var chunk:Patch=tiles.get(Vector2i((p/grid).floor()))
	if chunk:return chunk.height(p)
	missing+=1
	return OUTSIDE

# Result = closest point in x,y, planar separation, trail station. Only
# navigation and guided mode ask for a global search. Terrain never does.
func nearest(p:Vector2,anywhere:=true)->Vector4:
	var near:=INF
	var best:=-1
	var cell:=Vector2i((p/CELL).floor())
	var points:Array=paths.get(cell,[])
	for i:int in points:
		var d:=anchors[i].distance_squared_to(p)
		if d<near:
			near=d
			best=i
	var span:=6
	if anywhere and near>CELL*CELL:
		for i in range(0,anchors.size(),32):
			var d:=anchors[i].distance_squared_to(p)
			if d<near:
				near=d
				best=i
		span=37
	if best<0:return Vector4(.0,.0,INF,.0)
	var result:=Vector4(anchors[best].x,anchors[best].y,sqrt(near),best*ds)
	for j in range(best-span,best+span):
		var i:=posmod(j,anchors.size())
		var a:=anchors[i]
		var delta:=anchors[(i+1)%anchors.size()]-a
		var u:=clampf((p-a).dot(delta)/maxf(1.e-8,delta.length_squared()),0.,1.)
		var pt:=a+delta*u
		var d:=pt.distance_squared_to(p)
		if d<near:
			near=d
			result=Vector4(pt.x,pt.y,sqrt(d),fposmod((i+u)*ds,length))
	return result

func deck(s:float)->float:
	for span in boards:
		if s>=span.x and s<=span.y:
			return .0725+.19*smoothstep(0.,2.4,minf(s-span.x,span.y-s))
	return 0.

func height(p:Vector2)->float:
	var h:=bare(p)
	if not field.crossings.spans.is_empty():
		var surface:=field.crossings.over(p)
		if surface:h=maxf(h,surface.floor_at(p))
	if not boards.is_empty() and has_deck.has(Vector2i((p/CELL).floor())):
		var t:=nearest(p,false)
		if t.z<1.112:
			var rise:=deck(t.w)
			if rise>0.:h=maxf(h,bare(Vector2(t.x,t.y))+rise)
	return h

func normal(p:Vector2,r:=.36)->Vector3:
	var a:=Vector2(r,0.)
	var b:=Vector2(0.,r)
	return Vector3(height(p-a)-height(p+a),2.*r,height(p-b)-height(p+b)).normalized()

func support(p:Vector2)->float:
	# Ignore the centimetres of artificial plank height for side slopes.
	var x:=Vector2(.43,0.)
	var z:=Vector2(0.,.43)
	if not field.crossings.spans.is_empty() and field.crossings.over(p):
		return normal(p,.43).y
	var a:=bare(p-x)-bare(p+x)
	var b:=bare(p-z)-bare(p+z)
	return .86/sqrt(.86*.86+a*a+b*b)

func gap(p:Vector2)->float:
	var delta:Vector2=bounds.size*.5-(p-bounds.get_center()).abs()
	return minf(delta.x,delta.y)

func edge(p:Vector2,r:float)->Vector2:
	return p.clamp(bounds.position+Vector2.ONE*r,bounds.end-Vector2.ONE*r)

# Small indexed footprints are shared by walking, kart contacts, the map
# and the orbit camera. A twig or a blade of grass is never a solid wall.
func block(p:Vector2,radius:float,top:float,stone:=false,pebble:=false)->void:
	if radius<.055 or not bounds.grow(10.).has_point(p):return
	var key:=Vector2i((p/CELL).floor())
	if paths.has(key):
		var d:=nearest(p,false).z
		# Ensure the measured route remains passable even where a canopy
		# sample only approximates the actual position of a trunk.
		radius=minf(radius,d-.74)
		if radius<.055:return
	var val:=Vector4(p.x,p.y,radius,top)
	if stone and not pebble:caps[val]=true
	var index:=chips if pebble else solids
	var a:=Vector2i(((p-Vector2.ONE*(radius+1.))/CELL).floor())
	var b:=Vector2i(((p+Vector2.ONE*(radius+1.))/CELL).floor())
	for x in range(a.x,b.x+1):
		for y in range(a.y,b.y+1):
			var pos:=Vector2i(x,y)
			if not index.has(pos):index[pos]=[]
			index[pos].append(val)
	if not pebble:num_solids+=1

func beam(a:Vector3,b:Vector3,r:float)->void:
	var n:=maxi(1,ceili(a.distance_to(b)/maxf(r,.21)))
	for j in n+1:
		var v:=a.lerp(b,float(j)/n)/scale_m
		block(Vector2(v.x,v.z),r/scale_m,v.y+r/scale_m,true)

func contact(p:Vector2,r:float,base:float,chip:=.0)->Vector2:
	var bunch:Array=solids.get(Vector2i((p/CELL).floor()),[])
	var out:=p
	for q:Vector4 in bunch:
		if base>q.w or (chip>.0 and base+chip>q.w and caps.has(q)):continue
		var d:=out-Vector2(q.x,q.y)
		var rr:=r+q.z
		if d.length_squared()<rr*rr:
			out=Vector2(q.x,q.y)+(d.normalized() if d.length_squared()>1.e-8 else Vector2.RIGHT)*rr
	return out

# A kart that cleared a rock can land on it. The centre stays supported
# until its wheelbase clears the rim. Use the very same peak, radius and
# clipped footprint that the lateral collision query uses. Never step up
# onto a trunk or a building. Small chips round over under the tires.
func tire_floor(p:Vector2,terrain:float,ceiling:float)->float:
	var h:=terrain
	var cell:=Vector2i((p/CELL).floor())
	for stone:Vector4 in chips.get(cell,[]):
		var d:=p.distance_to(Vector2(stone.x,stone.y))
		if d>stone.z+.28:continue
		var rise:=minf(.17,stone.w-terrain)*(1.-smoothstep(stone.z*.28,stone.z+.28,d))
		h=maxf(h,terrain+rise)
	var bunch:Array=solids.get(cell,[])
	for q:Vector4 in bunch:
		if q.w<=h or q.w>ceiling:continue
		var d2:=p.distance_squared_to(Vector2(q.x,q.y))
		var reach:=q.z+.374
		if d2>=reach*reach:continue
		# If the kart cleared a railing or post, never let it fall into
		# the column on descent. Only stones and logs get a beveled edge.
		if not caps.has(q):
			h=q.w
			continue
		var rim:=smoothstep(.0,1.,maxf(.0,(sqrt(d2)-q.z*.53)/(reach-q.z*.53)))
		var depth:=q.w-terrain
		var bevel:=minf(depth,.122)
		h=maxf(h,q.w-bevel*rim)
	return h

func safe(p:Vector2,r:=.4)->bool:
	if gap(p)<r or field.deep(p):return false
	var h:=height(p)
	return h>OUTSIDE and normal(p,.7).y>.79 and support(p)>.735 and contact(p,r,h+.12).is_equal_approx(p)

# A map jump and an aerial landing obey the same placement rules.
# Search only within a few metres, without moving any marker.
func landing(p:Vector2,radius:float,aerial:=false)->Vector2:
	if not bounds.has_point(p) or field.deep(p):return Vector2.INF
	for ring in 7:
		for i in maxi(1,ring*8):
			var q:=p+Vector2.RIGHT.rotated(i*TAU/maxi(1,ring*8))*(ring*.72)
			if not safe(q,radius):continue
			if aerial:
				# From above a clear patch can be a steep face. Require a
				# level footprint at the wheelbase as well as the axle.
				var minimum:=.928 if radius>.4 else .864
				if support(q)<minimum or normal(q,.76).y<minimum:continue
				if normal(q,.23).y<minimum-.031:continue
			return q
	return Vector2.INF

# Foliage fades when it gets between the kart and the lens. A wall,
# porch post or overhang must always stop the camera, even on a hard-only
# query. Test the whole segment to catch thin roofs between height samples.
func _roof_clearance(eye:Vector3,dir:Vector3,distance:float)->float:
	if shelter_bounds.is_empty():return distance
	var origin:=shelter_from_world*eye
	if origin.length_squared()>pow(distance+6.,2.):return distance
	var end:=origin+shelter_from_world.basis*dir*distance
	for box in shelter_bounds:
		if box.has_point(origin):return .06
		var hit:Variant=box.intersects_segment(origin,end)
		if hit!=null:distance=minf(distance,maxf(.06,origin.distance_to(hit)-.082))
	return distance

# The detached aerial camera can descend and strafe. Ease it over the
# flag and gable as it enters the roof footprint from any direction.
func flight_floor(p:Vector2,low:float)->float:
	var floor_y:=height(p)+low
	if shelter_bounds.is_empty():return floor_y
	var local:=shelter_from_world*Vector3(p.x,floor_y,p.y)
	if absf(local.x)>6. or absf(local.z)>6.:return floor_y
	var margin:=maxf(absf(local.x)-3.04,absf(local.z-.33)-2.48)
	return floor_y+maxf(.0,4.65-local.y)*(1.-smoothstep(.0,2.48,margin))

# Avoid sweeping through the ground when orbiting on the uphill side.
func clear_arm(eye:Vector3,dir:Vector3,distance:float,obstacles:=true)->float:
	distance=_roof_clearance(eye,dir,distance)
	var d:=.15
	while d<distance+.12:
		var v:=eye+dir*minf(distance,d)
		var p:=Vector2(v.x,v.z)
		if v.y<height(p)+.215:return maxf(.06,d-.21)
		if not obstacles:
			d+=.115
			continue
		var batch:Array=solids.get(Vector2i((p/CELL).floor()),[])
		for q:Vector4 in batch:
			if v.y>q.w+.15:continue
			if p.distance_squared_to(Vector2(q.x,q.y))<pow(q.z+.16,2.):return maxf(.06,d-.21)
		d+=.115
	return distance

# Race talus includes a pile invented for the sand shortcut. Exclude those
# blocks, limit other pieces by local USGS relief and clear near-vertical
# cliffs. Preserve the DEM itself and reuse the existing shared meshes.
func fit_granite(b:PackedFloat32Array,route:RefCounted)->int:
	var m:=scale_m
	var cursor:=0
	for i in range(0,b.size(),16):
		var x:=b[i+3]/m
		var z:=b[i+11]/m
		var w:=Vector3(b[i],b[i+4],b[i+8]).length()/m
		var h:=Vector3(b[i+1],b[i+5],b[i+9]).length()/m
		var r:=maxf(maxf(w,h),Vector3(b[i+2],b[i+6],b[i+10]).length()/m)
		var at:=Vector2(x,z)
		# The race sampler is only cached for the central 1.2 km.
		var outer:=bounds.has_point(at) and (absf(x)>490. or absf(z)>490.)
		if outer:
			b[i+7]=(bare(at)-h*.52)*m
		if r>.37:
			if x>-78. and x< -62. and z> -146. and z< -129. and r>1.9:continue
			var e:=576500.+x
			var n:=3764100.-z
			var y:float=bare(at)+1270. if outer else route.height(e,n)
			var f:=minf(3.,r)
			var rim:float
			var slope:float
			if outer:
				var a:=Vector2(f,0.)
				var c:=Vector2(0.,f)
				rim=1270.+(bare(at+a)+bare(at-a)+bare(at+c)+bare(at-c))*.25
				slope=absf(bare(at+Vector2.RIGHT)-bare(at-Vector2.RIGHT))+absf(bare(at+Vector2.DOWN)-bare(at-Vector2.DOWN))
			else:
				rim=(route.height(e+f,n)+route.height(e-f,n)+route.height(e,n+f)+route.height(e,n-f))*.25
				slope=absf(route.height(e+1.,n)-route.height(e-1.,n))+absf(route.height(e,n+1.)-route.height(e,n-1.))
			var cap:=clampf(.57+(y-rim)*.64,.42,1.58)
			var shrink:=minf(1.,cap/r)*(1.-smoothstep(2.4,5.6,slope))
			if shrink<.08:continue
			if shrink<1.:
				for row in 3:
					for col in 3:b[i+4*row+col]*=shrink
				b[i+7]=(y-1270.-h*shrink*.53)*m
		# Measure the fitted transform, including rotated stones. Tiny
		# chips and the buried halves don't snag the side of a tire.
		var p:=Vector2(x,z)
		if r>.16 and bounds.grow(10.).has_point(p):
			var up:=Vector3(b[i+4],b[i+5],b[i+6]).length()/m
			var top:=b[i+7]/m+up*.96
			var y:=bare(p)
			# Keep loose talus scattered for the racing layout out of
			# the mapped trail approaches. Smaller gravel can stay.
			if top>y+.13 and field.material(p,1)>0:continue
			if top>y+.073:
				var across:=Vector3(b[i],b[i+1],b[i+2]).length()/m
				var depth:=Vector3(b[i+8],b[i+9],b[i+10]).length()/m
				block(p,sqrt(across*depth)*.84,top,true,top<=y+.21)
		if cursor<i:
			for j in 16:b[cursor+j]=b[i+j]
		cursor+=16
	return cursor>>4

func plant(v:Vector3)->Vector3:
	var p:=Vector2(v.x,v.z)/scale_m
	if bounds.grow(10.).has_point(p):v.y=bare(p)*scale_m-.04
	return v

func trunk(v:Vector3,r:float,h:float)->void:
	block(Vector2(v.x,v.z)/scale_m,r/scale_m,(v.y+h)/scale_m)
