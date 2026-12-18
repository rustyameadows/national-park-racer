extends SceneTree
## The same values flow through both modes. Exercise all stick directions,
## held controls, gear changes, camera reset, state transitions and results.
const Controls=preload("res://kart_controls.gd")
const Race=preload("res://race.gd")
const Track=preload("res://route.gd")
const Step:=1./60.
const GAS:=1<<JOY_BUTTON_A
const BRAKE:=1<<JOY_BUTTON_B
var checks:=0
var failures:=0

func check(ok:bool,note:String)->void:
	checks+=1
	if ok:return
	failures+=1
	if failures<=15:print("FAIL  ",note)

func _init()->void:
	call_deferred("_run")

func stick_matrix()->void:
	var c:=Controls.new()
	for i in 64:
		var right:=Vector2.RIGHT.rotated(TAU*i/64.)
		for ls:Vector2 in [Vector2.ZERO,Vector2.DOWN,Vector2.UP,Vector2(-.58,.94),Vector2(.72,-.5)]:
			for b:int in [0,GAS,BRAKE,GAS|BRAKE]:
				c.mix(Step,ls,right,Vector2.ZERO,b)
				check(is_equal_approx(c.steer,Controls.channel(ls.x,Controls.STEER_DEAD)),"left X is the sole analog steering axis")
				check(c.drive==(-1. if b&BRAKE else 1. if b&GAS else .0),"neither stick can operate pedals")
				check(c.right.dot(Vector2(right.x,-right.y))>.999,"right stick has an independent circular response")
				check(c.brake_only==(b==(GAS|BRAKE)),"two pedals select braking")
				check(not (c.use or c.drift or c.rear or c.boost),"sticks cannot fire actions")
	c.mix(Step,Vector2(.12,.98),Vector2(.10,-.1),Vector2(.03,.05),0)
	check(c.steer==.0 and c.drive==.0 and c.right==Vector2.ZERO,"thumb and trigger noise at rest")
	check(c.travel.y<-.95,"walking gets forward and back")
	c.mix(Step,Vector2(.67,1.),Vector2(.58,.1),Vector2(0.,.66),GAS|(1<<JOY_BUTTON_X))
	check(c.rear and c.drive>.56 and c.steer>.5,"rear glance retains throttle and steering")
	c.reset_look()
	c.mix(Step,Vector2(.67,1.),Vector2(.58,.1),Vector2(0.,.66),GAS)
	check(c.look==Vector2.ZERO and c.drive>.56 and c.steer>.5,"R3 suppresses only active camera input")
	c.mix(Step,Vector2.ZERO,Vector2.ZERO,Vector2.ZERO,0)
	c.mix(Step,Vector2.ZERO,Vector2(-.46,-.46),Vector2.ZERO,0)
	check(c.look.x<0. and c.look.y>0.,"camera available after centering")
	c.reset_look()
	c.mix(Step,Vector2.ZERO,Vector2.RIGHT,Vector2.ZERO,0)
	check(c.look.x>.1,"a new direction after R3 needs no neutral frame")
	c.reset_look()
	c.mix(Step,Vector2.ZERO,Vector2.RIGHT,Vector2.ZERO,0,Vector2.ZERO,Vector2.LEFT)
	check(c.look.x<-.1,"a held stick cannot lock the keyboard")
	c.reset_look()
	c.mix(Step,Vector2.ZERO,Vector2.UP,Vector2.ZERO,0,Vector2.ZERO,Vector2.LEFT)
	check(c.look.y>.1 and c.look.x==0.,"a held arrow cannot lock a new stick direction")
	var actions:=(1<<JOY_BUTTON_LEFT_SHOULDER)|(1<<JOY_BUTTON_RIGHT_SHOULDER)|(1<<JOY_BUTTON_Y)
	c.mix(Step,Vector2.ZERO,Vector2.ZERO,Vector2.ZERO,actions)
	check(c.use and c.drift and c.boost and c.take(c.ACTION) and c.take(c.FAST) and c.take(c.SLIDE),"shoulders and Y can overlap")
	for i in 80:
		c.mix(Step,Vector2.ZERO,Vector2.ZERO,Vector2.ZERO,actions)
		check(c.drift and not c.take(c.ACTION) and not c.take(c.FAST),"actions fire once per press")
	c.mix(Step,Vector2.ZERO,Vector2.ZERO,Vector2.ZERO,0)
	c.mix(Step,Vector2.ZERO,Vector2.ZERO,Vector2.ZERO,actions)
	check(c.take(c.FAST) and c.take(c.ACTION),"release re-arms items")
	check(Controls.face(0,true)==1 and Controls.face(3,true)==2 and Controls.face(10,true)==10,"Nintendo button labels")

func shared_triggers()->void:
	var c:=Controls.new()
	var shoulders:=(1<<JOY_BUTTON_LEFT_SHOULDER)|(1<<JOY_BUTTON_RIGHT_SHOULDER)
	for squeeze:Vector2 in [Vector2.RIGHT,Vector2.DOWN,Vector2.ONE]:
		c.mix(Step,Vector2.ZERO,Vector2.ZERO,Vector2.ZERO,0)
		c.mix(Step,Vector2.ZERO,Vector2.ZERO,squeeze*.53,GAS)
		check(not c.take(c.FAST) and c.drive==1.,"small squeeze leaves gas alone")
		c.mix(Step,Vector2.LEFT,Vector2.RIGHT,squeeze,GAS|shoulders)
		check(c.drive==1. and c.steer==-1. and c.look.x>0.,"look, steer and A during a boost")
		check(c.take(c.ACTION) and c.take(c.SLIDE) and c.take(c.FAST) and not c.take(c.FAST),"both shoulders with either or both triggers fire once")
		for j in 90:
			c.mix(Step,Vector2.LEFT,Vector2.ZERO,squeeze*(.32 if j%2 else 1.),GAS|shoulders)
			check(c.boost and not c.take(c.FAST) and c.drive==1. and c.drift,"held or noisy analog trigger never drains another cell")
		c.mix(Step,Vector2.ZERO,Vector2.ZERO,squeeze*.15,0)
		check(not c.boost and c.drive==.0,"definite release")
		c.mix(Step,Vector2.ZERO,Vector2.ZERO,squeeze,0)
		check(c.take(c.FAST) and c.drive==.0 and not c.brake_only,"triggers never operate either pedal")
	c.mix(Step,Vector2.ZERO,Vector2.ZERO,Vector2.RIGHT,0)
	c.mix(Step,Vector2.ZERO,Vector2.ZERO,Vector2.ONE,GAS)
	check(c.take(c.FAST) and c.drive==1.,"ZR can fire with ZL held")
	c.mix(Step,Vector2.ZERO,Vector2.ZERO,Vector2.DOWN,0)
	c.mix(Step,Vector2.ZERO,Vector2.ZERO,Vector2.ONE,GAS|BRAKE)
	check(c.take(c.FAST) and c.drive==-1. and c.brake_only,"ZL can fire with ZR held and B still brakes")
	c._rearm=true
	c.mix(Step,Vector2.ZERO,Vector2.ZERO,Vector2.RIGHT,GAS)
	check(not c.take(c.FAST) and c.drive==.0,"button held at resume is blocked")
	c.mix(Step,Vector2.ZERO,Vector2.ZERO,Vector2.ONE,GAS)
	check(c.take(c.FAST) and c.drive==.0,"fresh trigger still fires independently")
	c.mix(Step,Vector2.ZERO,Vector2.ZERO,Vector2.ZERO,0)
	c.mix(Step,Vector2.ZERO,Vector2.ZERO,Vector2.RIGHT,GAS)
	check(c.take(c.FAST) and c.drive==1.,"trigger re-arms after menu")
	c.mix(Step,Vector2.ZERO,Vector2.ZERO,Vector2.RIGHT,GAS|(1<<JOY_BUTTON_Y))
	check(c.take(c.FAST) and c.drive==1.,"Y remains a backup when a trigger is busy")
	c._rearm=true
	c.mix(Step,Vector2.ZERO,Vector2.ZERO,Vector2.ONE,GAS|shoulders)
	c.arm_grid()
	c.mix(Step,Vector2.ZERO,Vector2.ZERO,Vector2.ONE,GAS|shoulders)
	check(c.drive==1. and not c.take(c.FAST) and not c.take(c.ACTION) and not c.drift,"A through the grid never spends a boost, hops or fires an item")
	c.mix(Step,Vector2.ZERO,Vector2.ZERO,Vector2.DOWN,GAS)
	c.mix(Step,Vector2.ZERO,Vector2.ZERO,Vector2.ONE,GAS)
	check(c.take(c.FAST) and c.drive==1.,"first fresh ZL press after race launch")

func drive_tick(r:Race,c:Controls,buttons:int,stick:=Vector2.ZERO,pan:=Vector2.ZERO)->void:
	c.mix(Step,stick,pan,Vector2.ZERO,buttons)
	r.advance(c.drive,c.steer,c.drift,false,false,c.reversing(Step,r.speed[0]))

func racing()->void:
	var route:=Track.new()
	var left:=Race.new(route)
	var right:=Race.new(route)
	for r in [left,right]:
		r.items.seed_draws(42)
		r.automatic=false
		r.time=7.
		r.meters[0]=50.
		for i in range(1,r.DRIVERS):r.meters[i]=220.+12.*i
	var p:=Controls.new()
	var q:=Controls.new()
	for i in 270:
		var b:=GAS if i>=45 and i<175 else BRAKE if i>=175 else 0
		var turn:=Vector2(.31*sin(i*.069),.98*sin(.04*i))
		drive_tick(left,p,b,turn)
		drive_tick(right,q,b,turn,Vector2.RIGHT.rotated(i*.13))
		check(left.meters[0]==right.meters[0] and left.lane[0]==right.lane[0] and left.speed[0]==right.speed[0],"looking leaves race trajectory identical")
		if i==44:check(left.meters[0]==50. and left.speed[0]==0.,"no right-stick creep before launch")
	check(left.speed[0]<-1. and left.speed[0]>=-4.91,"brake then low reverse")
	for j in 120:drive_tick(left,p,GAS|BRAKE)
	check(left.speed[0]==0.,"opposing pedals hold the kart still")
	var start:=left.meters[0]
	for j in 8:drive_tick(left,p,BRAKE)
	check(left.meters[0]==start,"short brake tap cannot roll backwards")
	for j in 80:drive_tick(left,p,GAS)
	check(left.speed[0]>8. and left.meters[0]>start+6.,"gas takes over again")
	var test:=Race.new(route)
	test.automatic=false
	test.time=12.
	for i in range(1,test.DRIVERS):test.meters[i]=500.+i*15.
	test.meters[0]=-1.4
	for i in 15:drive_tick(test,p,GAS)
	check(test.next_mark[0]==1,"first crossing counted")
	for i in 95:drive_tick(test,p,BRAKE)
	check(test.meters[0]<-2.,"backs over start")
	for i in 90:drive_tick(test,p,GAS)
	check(test.meters[0]>1. and test.next_mark[0]==1 and test.flags[0]==1 and test.completed==0,"no unearned lap")
	var gate:float=test.items.stations[0]*test.total
	test.meters[0]=gate-.18
	test.speed[0]=3.
	for i in 10:drive_tick(test,p,GAS)
	var stock:=test.items.row[0]
	for i in 95:drive_tick(test,p,BRAKE)
	check(stock==1 and test.meters[0]<gate,"back across supply row")
	for i in 95:drive_tick(test,p,GAS)
	check(test.meters[0]>gate and test.items.row[0]==1,"row credit cannot repeat")

func _run()->void:
	stick_matrix()
	shared_triggers()
	racing()
	print("Controls • ",checks," checks • ",failures," failures")
	quit(int(failures>0))
