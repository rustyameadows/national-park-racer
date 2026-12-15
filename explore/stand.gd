extends RefCounted
## A racing lap never gets near most of the outer canopy. For a visitor,
## move the detailed zone with the lens. Only change geometry at a fixed
## root. The collision footprint and orientation never move.
const CELL:=34.
var sectors:={}
var shown:={}
var last:=Vector2.INF

class Clump:
	var holder:MultiMeshInstance3D
	var variants:Array
	var original:Mesh
	var old_shadow:GeometryInstance3D.ShadowCastingSetting
	var level:=-1
	var shadow_proxy:=false

	func display(tier:int)->void:
		if tier==level:return
		level=tier
		var source:Mesh=variants[tier] if tier>=0 else original
		holder.multimesh.mesh=source
		if not shadow_proxy:
			holder.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if tier>=0 else old_shadow

func register(cell:Vector2i,holder:MultiMeshInstance3D,variants:Array,shadow_proxy:=false)->void:
	var branch:=Clump.new()
	branch.holder=holder
	branch.shadow_proxy=shadow_proxy
	branch.variants=variants
	branch.original=holder.multimesh.mesh
	branch.old_shadow=holder.cast_shadow
	if not sectors.has(cell):sectors[cell]=[]
	sectors[cell].append(branch)

func refresh(pos:Vector2)->void:
	if pos.distance_squared_to(last)<16.:return
	last=pos
	var key:=Vector2i((pos/CELL).floor())
	var active:={}
	for x in range(key.x-5,key.x+6):
		for z in range(key.y-5,key.y+6):
			var cell:=Vector2i(x,z)
			if not sectors.has(cell):continue
			var diff:=pos-(Vector2(cell)+Vector2(.5,.5))*CELL
			var distance:=diff.length()
			var before:int=shown.get(cell,4)
			var target:=0 if distance<36.+(9. if before==0 else .0) else (1 if distance<84.+(12. if before<=1 else .0) else -1)
			if target==-1:continue
			active[cell]=target
			if target!=before:
				for batch:Clump in sectors[cell]:batch.display(target)
	for cell:Vector2i in shown:
		if not active.has(cell):
			for batch:Clump in sectors[cell]:batch.display(-1)
	shown=active
