extends SceneTree
## A glance during a stationary orbit must never steer or fight a cue.
const Rover=preload("res://explore/rover.gd")
const Rider=preload("res://explore/rider.gd")
const Lookout=preload("res://explore/lookout.gd")
var checks:=0
var errors:=0

func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		if errors<6:push_error(label)
		errors+=1

func _init()->void:
	for i in 12:
		for hz:int in [30,60,120]:
			var r:=Rover.new(null)
			r.heading=2.93
			r.kart=true
			var cam:=Lookout.new()
			cam.reset(r.heading,true)
			var a:=Rider.new(i,r,cam)
			var dt:=1./hz
			var t:=0.
			for s:float in [-1.,1.]:
				cam.yaw=wrapf(r.heading+s*2.47,-PI,PI)
				a.pose(t)
				check(a.neck==Vector3.ZERO,"automatic view")
				cam.manual=true
				var blink:=.0
				for step in hz:
					t+=dt
					a.pose(t)
					blink=maxf(blink,a.extras.x)
					if step==1:check(a.face.y*s<-.14,"look leads")
					check(a.weight==Vector2.ZERO,"guarantee both hands hold the wheel")
				check(a.neck.y*s>.44 and a.face.y*s<-.28 and a.neck.x>.06,"yaw/pitch clock")
				check(a.face.w>.8 and a.extras.y>.5 and blink>.51,"blink, ears and smile")
				var pose:=a.neck
				a.pose(t)
				check(a.neck==pose,"paused pose")
				for step in hz:
					var old:=a.neck
					cam.yaw=wrapf(r.heading+s*(2.47+step*1.345/hz),-PI,PI)
					t+=dt
					a.pose(t)
					check(old.distance_to(a.neck)<2.6*dt,"π seam")
				check(a.neck.y*s<-.31,"other cheek")
				r.speed=s*6.
				for step in ceili(.29*hz):
					t+=dt
					a.pose(t)
				check(a.neck.length()<.006 and a.face.w<.012,"eyes back on road")
				check(cam.manual and r.pos==Vector2.ZERO and r.heading==2.93 and r.speed==s*6.,"independent of driving")
				r.speed=0.
				a.reset()
				a.cue(Rider.AIR,t)
				for step in ceili(.5*hz):
					t+=dt
					a.pose(t)
				check(a._turn==Vector3.ZERO and a._warmth==0.,"yield to emote")
				cam.reset(r.heading,true)
				a.reset()
	print("Portrait turns ",checks," checks  ",errors," failures")
	quit(1 if errors else 0)
