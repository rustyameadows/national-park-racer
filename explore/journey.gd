extends RefCounted
## Explore route in park metres, owned by a single visit. A jump lifts the
## pen. Previous legs stay on the paper even after the nearby recovery
## buffer is rewound. No save data or camera motion enters this path.
const SPACING:=1.6
const PIECE:=128
class Stroke:
	var points:=PackedVector2Array()
	var bounds:Rect2
	func start(p:Vector2)->void:
		points.append(p)
		bounds=Rect2(p,Vector2.ZERO)
	func add(p:Vector2)->void:
		points.append(p)
		bounds=bounds.expand(p)
var strokes:Array[Stroke]=[]
var serial:=0
var last:=Vector2.INF
var count:=0
var distance:=.0

func lift()->void:
	last=Vector2.INF

func record(p:Vector2)->bool:
	if not p.is_finite():return false
	var step:=last.distance_squared_to(p)
	if step<SPACING*SPACING:return false
	if not last.is_finite() or step>42.*42.:
		serial+=1
		strokes.append(Stroke.new())
		strokes[-1].start(p)
	else:
		if strokes[-1].points.size()>=PIECE:
			strokes.append(Stroke.new())
			strokes[-1].start(last)
		strokes[-1].add(p)
		distance+=sqrt(step)
	last=p
	count+=1
	return true

# Cull whole strips first. Zoomed all the way out, thin the ink by screen
# distance while retaining both ends of every stroke. Never connect jumps.
func visible(origin:Vector2,scale_px:float,clip:Rect2)->PackedVector2Array:
	var lines:=PackedVector2Array()
	var area:=Rect2((clip.position-origin)/scale_px,clip.size/scale_px)
	for strip in strokes:
		if not area.intersects(strip.bounds,true):continue
		var path:=strip.points
		if path.size()<2:continue
		var previous:=origin+path[0]*scale_px
		var inside:=clip.has_point(previous)
		for i in range(1,path.size()):
			var next:=origin+path[i]*scale_px
			if i!=path.size()-1 and previous.distance_squared_to(next)<1.44:continue
			var valid:=clip.has_point(next)
			if valid and inside:
				lines.append(previous)
				lines.append(next)
			elif valid or inside or Rect2(previous,next-previous).abs().intersects(clip,true):
				# End the line exactly at the edge of the inset. A long
				# airborne interval can have both endpoints out of view.
				var a:=previous
				var b:=next
				var lo:=.0
				var hi:=1.
				for k in 2:
					var d:=b[k]-a[k]
					if absf(d)<.00001:
						if a[k]<clip.position[k] or a[k]>clip.end[k]:hi=-1.
					else:
						var t0:=(clip.position[k]-a[k])/d
						var t1:=(clip.end[k]-a[k])/d
						lo=maxf(lo,minf(t0,t1))
						hi=minf(hi,maxf(t0,t1))
				if lo<hi:
					lines.append(a.lerp(b,lo))
					lines.append(a.lerp(b,hi))
			previous=next
			inside=valid
	return lines

func draw(u:CanvasItem,origin:Vector2,scale_px:float,clip:Rect2,big:bool)->void:
	var lines:=visible(origin,scale_px,clip)
	if lines.size()<2:return
	u.draw_multiline(lines,Color("fff7d9"),5.3 if big else 3.7,true)
	u.draw_multiline(lines,Color("006c89"),3.25 if big else 2.25,true)
