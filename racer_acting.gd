extends RefCounted
## One performer per kart. The race is read-only. All timings run on the
## simulation clock, including the autonomous opponents and offline replays.
const Cast=preload("trail_racers.gd")
enum {GRID,LAUNCH,CHECK,PASS,LOSE,DRIFT,RELEASE,PICK,USE,BLOCK,TAG,BOOST,BRAKE,BUMP,AIR,LAND,SPLASH,LOOSE,REJOIN,LAP,LEAD,WIN,FINISH,DRAFT}
const TITLES:=["Roll call","Go!","Side by side","Overtake","Passed","Carve","Drift exit","Pickup","Item play","Block","Tagged","Boost","Hard brake","Bump","Airtime","Landing","Splash","Loose ground","Back on track","Lap stamp","Take the lead","Victory","Finish","Slipstream"]
const LENGTH:=[1.68,.79,.92,1.13,.91,.98,.78,.73,.78,.89,.94,.97,.61,.53,1.13,.55,.79,.89,1.12,1.24,1.47,2.89,2.43,.81]
const PRIORITY:=[1,6,1,4,3,2,2,3,4,7,8,6,3,5,8,9,6,3,10,8,7,14,14,1]
const COOLDOWN:=[6.,6.,5.,4.1,3.6,3.,3.8,3.1,2.3,2.,1.8,2.6,2.6,1.36,1.12,.84,1.8,4.,3.,5.,6.,10.,10.,4.6]
# Stature affects the arc and timing. Small June snaps to a pose quickly.
# Gus and Mica have to gather their weight before committing to the turn.
const TEMPO:=[1.05,.85,1.16,.93,.94,.89,1.,.91,1.2,1.08,.96,.84]
const SWAY:=[.88,1.09,.76,1.17,.96,1.13,.93,1.09,.71,.90,.96,1.08]
const HAND:=[1.,-1.,-1.,1.,-1.,1.,1.,-1.,1.,-1.,1.,-1.]
const BIG:=[PASS,PICK,USE,BLOCK,LEAD,LAP,WIN,FINISH]
var id:int
var active:=-1
var start:=-99.
var length:=1.
var side:=1.
var stamped:=PackedFloat64Array()
var serial:=0
var previous:=-1.
var prev_place:=0
var prev_flags:=0
var edges:=0
var _last_neighbour:=0.
var _last_slide:=-10.
var _finish:=false
var _blend_at:=-10.
# Additive pose channels. Hand weights blend between exact steering contacts
# and a target described in the driver's shoulder frame.
var spine:=Vector3.ZERO
var neck:=Vector3.ZERO
var shift:=Vector3.ZERO
var face:=Vector4.ZERO # brow, sideways gaze, jaw, smile
var extras:=Vector4.ZERO # blink, ear attitude, fan, tuck
var accent:=.0
var weight:=Vector2.ZERO
var spread:=Vector2.ZERO
var elbows:=Vector2.ZERO
var targets:=[Vector3.ZERO,Vector3.ZERO]
var _held:Array=[]

func _init(actor:int)->void:
	id=actor
	reset()

func reset()->void:
	stamped.resize(TITLES.size())
	stamped.fill(-99.)
	active=-1
	serial=0
	start=-99.
	previous=-1.
	prev_place=0
	prev_flags=0
	edges=0
	_finish=false
	_blend_at=-10.
	_last_neighbour=HAND[id]
	_last_slide=-10.
	_held.clear()
	_clear()

func _clear()->void:
	spine=Vector3.ZERO
	neck=Vector3.ZERO
	shift=Vector3.ZERO
	face=Vector4.ZERO
	extras=Vector4.ZERO
	weight=Vector2.ZERO
	spread=Vector2.ZERO
	elbows=Vector2.ZERO
	accent=0.

func cue(kind:int,t:float,sign_x:float=0.,preview:=false)->bool:
	if kind<0 or kind>=TITLES.size():return false
	var age:=t-start
	if not preview:
		if t-stamped[kind]<COOLDOWN[kind]:return false
		if active>=0 and age<length:
			if PRIORITY[kind]<PRIORITY[active] and age<length*.78:return false
			if PRIORITY[kind]<=PRIORITY[active] and age<length*.57:return false
			if age<.24 and PRIORITY[kind]<7:return false
		if PRIORITY[kind]<=2 and age<length+.39:return false
	if not preview and active>=0 and age<length:
		_held=[spine,neck,shift,face,extras,accent,weight,spread,elbows,targets[0],targets[1]]
		_blend_at=t
	else:_held.clear()
	start=t
	active=kind
	side=signf(sign_x) if absf(sign_x)>.01 else float(HAND[id])
	stamped[kind]=t
	length=LENGTH[kind]*TEMPO[id]
	serial+=1
	return true

func _edge(flag:int,on:bool)->bool:
	var test:=1<<flag
	var was:=(edges&test)!=0
	if on:edges|=test
	else:edges&=~test
	return on and not was

func watch(r:RefCounted,i:int)->void:
	var t:float=r.time
	var fresh:=previous<0. or t<previous or t-previous>.2
	if fresh:reset()
	previous=t
	var items:RefCounted=r.items
	var place:=1
	var near:=3.35
	var other:=.0
	for j in r.DRIVERS:
		if i==j:continue
		var gap:float=r.meters[j]-r.meters[i]
		if gap>.0:place+=1
		if absf(gap)>near or r.absent(j) or r.branch[i]!=r.branch[j]:continue
		var dx:float=r.lane[j]-r.lane[i]
		if absf(dx)<.46 or absf(dx)>5.6:continue
		near=absf(gap)
		other=signf(dx)
	if other!=.0:_last_neighbour=other
	var turn:=signf(r.wheel[i])
	var event:=-1
	var direction:=.0
	var seat:RefCounted=r.player(i)
	var sliding:bool=(seat.drift>.47 if seat else r.skid[i]>.54) and r.speed[i]>9.
	var airborne:bool=r.air_height[i]>.068
	var new_slide:=_edge(DRIFT,sliding)
	var new_air:=_edge(AIR,airborne)
	var landing:=_edge(LAND,r.landing[i]>.19)
	var bump:=_edge(BUMP,r.hit[i]>.136)
	var hard_stop:=_edge(BRAKE,r.brake[i]>.61 and r.speed[i]>8.)
	var splash:=_edge(SPLASH,r.water[i]>.11 or r.bank_depth[i]>.12)
	var loose:=_edge(LOOSE,r.loose[i]>.5)
	var back:=_edge(REJOIN,r.out_time[i]<.0)
	var slip:=_edge(DRAFT,items.drafting[i]>0 and r.speed[i]>8.)
	var beside:=_edge(CHECK,other!=0. and near<1.65 and r.speed[i]>8.)
	var flags:int=r.flags[i]
	var full_lap:=flags>prev_flags and flags>=2
	var gain:=place<prev_place
	var loss:=place>prev_place
	prev_flags=flags
	prev_place=place
	if sliding:_last_slide=t
	if t<r.countdown:
		if t>=.06+float(id%5)*.094 and serial==0:
			cue(GRID,t,-signf(r.lane[i]))
		return
	if _finish:return
	if is_finite(r.finish_at[i]):
		_finish=true
		var rank:=1
		for time in r.finish_at:
			if time<r.finish_at[i]:rank+=1
		if seat and seat.finish_rank:rank=seat.finish_rank
		cue(WIN if rank==1 else FINISH,t)
		return
	if fresh:return
	if back:event=REJOIN
	elif r.absent(i):return
	elif full_lap:event=LAP
	elif t-r.countdown<.023:event=LAUNCH
	elif landing:event=LAND
	elif new_air:event=AIR
	elif is_equal_approx(items.tagged[i],t):event=TAG
	elif is_equal_approx(items.blocked[i],t):event=BLOCK
	elif splash:event=SPLASH
	elif is_equal_approx(items.spent[i],t):event=BOOST
	elif bump:
		event=BUMP
		direction=r.impact_side[i]
	elif is_equal_approx(items.used[i],t):event=USE
	elif gain and place==1 and t>r.countdown+1.:event=LEAD
	elif gain and t>r.countdown+1.:
		event=PASS
		direction=_last_neighbour
	elif is_equal_approx(items.caught[i],t):event=PICK
	elif loss and t>r.countdown+1.:
		event=LOSE
		direction=_last_neighbour
	elif hard_stop:event=BRAKE
	elif loose:event=LOOSE
	elif new_slide:
		event=DRIFT
		direction=turn
	elif not sliding and t-_last_slide<.022 and r.speed[i]>8. and r.clean_slide(i):
		event=RELEASE
	elif beside:
		event=CHECK
		direction=other
	elif slip:event=DRAFT
	if event>=0:cue(event,t,direction)

# A small wind-up, a clean accent, then a longer release. Motions in the same
# family share contacts, but have separate paths, pacing and follow-through.
func _hand(s:float,amount:float,reach:float,height:float,forward:float,palm:float,bend:=.0)->void:
	var k:=int(s>.0)
	weight[k]=saturate(amount)
	spread[k]=saturate(palm)
	elbows[k]=clampf(bend,-1.,1.)
	targets[k]=Vector3(s*reach,height,-forward).limit_length(.562)

func saturate(x:float)->float:return clampf(x,0.,1.)

func pose(t:float)->void:
	_clear()
	var u:=(t-start)/length
	if active<0 or u<.0 or u>=1.:return
	var s:=side
	var a:=smoothstep(.0,.15,u)*(1.-smoothstep(.63,1.,u))
	var punch:=smoothstep(.02,.245,u)*(1.-smoothstep(.62,.98,u))
	var windup:=smoothstep(.0,.09,u)*(1.-smoothstep(.09,.205,u))
	var wiggle:=sin(TAU*(u-.21)*2.)
	var rebound:=sin((u-.15)*TAU*1.32)*a
	var beat:=sin(TAU*(u-.18)*3.)
	var w:=a
	var glance:=.0
	var jaw:=.0
	var grin:=.0
	var brow:=.0
	var squeeze:=.0
	var ears:=.0
	var fan:=.0
	var tuck:=.0
	var bold:=active in BIG
	match active:
		GRID:
			var peer:=sin(PI*smoothstep(.0,.84,u))
			neck=Vector3(.042+.092*wiggle,-s*(.46+.678*peer),s*.16)
			spine.y=-.253*s
			shift.x=s*.038
			glance=s
			brow=.44
			grin=.63
			jaw=.28*wiggle
			ears=.59
			_hand(s,punch,.398+.066*beat,.295-.109*beat,.154,.96,.5)
		LAUNCH:
			spine.x=-.241+.131*rebound
			neck.x=.177-.133*rebound
			shift.z=-.042
			jaw=.75
			brow=.53
			grin=.88
			ears=-1.
			fan=.59
		CHECK:
			spine=Vector3(.035,-.23*s,-.103*s)
			neck=Vector3(.11,-1.17*s,.199*s)
			shift.x=.046*s
			glance=s
			jaw=-.52
			grin=.15
			brow=.61
			ears=.89
		PASS:
			spine=Vector3(.061,-.29*s,-.13*s)
			neck=Vector3(.137-.072*beat,-1.28*s,.085*s)
			shift=Vector3(.055*s,.024,.0)
			glance=s
			grin=.94
			jaw=.54
			brow=.34
			fan=.84
			_hand(s,punch,.451+.052*wiggle,.241-.111*wiggle,.031,.94,.7)
		LOSE:
			neck=Vector3(.15*wiggle,-.98*s,-.23*s)
			spine.z=.145*s
			shift.y=-.031
			brow=-.71
			grin=-.83
			jaw=.51+.31*wiggle
			glance=s
			ears=-.6
			_hand(s,punch,.391,.025+.134*wiggle,.204,.96,-.53)
		DRIFT:
			neck=Vector3(-.059,-.285*s,.22*s)
			spine=Vector3(-.126,-.058*s,-.265*s)
			shift=Vector3(.047*s,-.035,.0)
			brow=-.85
			glance=.71*s
			grin=.75
			jaw=-.44
			fan=-1.
			ears=-.52
		RELEASE:
			neck=Vector3(.137*wiggle,.119*s,.241*s)
			spine=Vector3(.121,-.069*s,-.085*s)
			grin=.96
			jaw=.72+.21*wiggle
			shift.y=.047
			ears=.77
			_hand(s,punch,.36,.298+.107*wiggle,.167,.0,.46)
		PICK:
			neck=Vector3(.156*wiggle,-.448*s,.154*s)
			spine.z=-.11*s
			grin=.82
			jaw=.48
			brow=.9
			ears=1.
			_hand(s,punch,.342,.366-.137*wiggle,.169,.0,.8)
		USE:
			var cast_out:=smoothstep(.17,.44,u)
			spine.y=s*(.34-.63*cast_out)
			neck=Vector3(.081,-s*.39,-s*.174)
			glance=.5*s
			brow=-.61
			grin=.48
			fan=.7
			_hand(s,a,lerpf(.43,.275,cast_out),lerpf(.31,.065,cast_out),lerpf(-.097,.45,cast_out),cast_out,.64)
		BLOCK:
			neck=Vector3(.057+.135*rebound,-.367*s,.161*s)
			spine=Vector3(.082,.143*s,.102*s)
			shift.y=.015
			brow=-.58
			grin=.96
			jaw=-.39
			fan=.77
			_hand(s,punch,.331,.31,.263,.982,.87)
		TAG:
			spine=Vector3(-.196,.175*wiggle,.252*s)
			neck=Vector3(.15+.233*rebound,.396*beat,.231*beat)
			brow=-.91
			grin=-.97
			jaw=.92
			squeeze=1.-smoothstep(.22,.46,u)
			ears=-1.
			tuck=.88
			_hand(s,punch,.411,.242+.111*beat,.109,.93)
		BOOST:
			spine.x=.14-.273*smoothstep(.12,.5,u)
			neck.x=.162+.071*rebound
			neck.z=.086*s
			shift.z=-.024
			jaw=.86
			grin=.94
			brow=-.38
			fan=1.
			ears=-1.
			_hand(-s,punch,.43,.231+.096*wiggle,.034,.0,.64)
		BRAKE:
			spine.x=-.259+.118*rebound
			neck.x=.139-.08*rebound
			shift=Vector3(.0,-.038,-.064)
			brow=.89
			jaw=.67
			grin=-.81
			ears=.77
			tuck=.68
		BUMP:
			spine.z=.294*s
			neck=Vector3(.104*wiggle,.506*s,-.243*s)
			shift.x=-.061*s
			brow=-.67
			jaw=.26
			grin=-.71
			squeeze=1.-smoothstep(.16,.42,u)
			tuck=.42
		AIR:
			spine=Vector3(.108,-.152*s,.087*s)
			neck=Vector3(.159,-.433*s,-.165*s)
			shift.y=.093
			brow=.96
			grin=.92
			jaw=1.
			ears=.93
			fan=1.
			_hand(s,a,.452,.292+.064*beat,.063,.95,.34)
			_hand(-s,punch,.479,.123+.102*wiggle,.122,.98,.21)
		LAND:
			w=smoothstep(.0,.096,u)*(1.-smoothstep(.5,1.,u))
			spine.x=-.167+.138*rebound
			neck.x=-.243+.183*rebound
			shift.y=-.065+.052*rebound
			brow=-.55
			jaw=-.68
			squeeze=1.-smoothstep(.09,.352,u)
			ears=-.66
			tuck=.72
		SPLASH:
			spine=Vector3(.163,.19*s,.08*s)
			neck=Vector3(.13,.47*beat,-.22*beat)
			squeeze=.73+.27*wiggle
			jaw=.74
			brow=-.89
			grin=-.51
			tuck=.75
			_hand(s,punch,.353,.282,.283,.94,-.61)
		LOOSE:
			spine=Vector3(-.032,.11*wiggle,.131*wiggle)
			neck=Vector3(.097*beat,-.32*s,-.195*beat)
			shift.y=.038*beat
			glance=-.7*s
			grin=-.19
			jaw=.276+.344*beat
			brow=.79
			fan=.66*beat
		REJOIN:
			spine=Vector3(-.031,.107*s,-.111*s)
			neck=Vector3(-.091+.244*wiggle,-.637*s,.139*beat)
			brow=.72
			grin=.523
			jaw=-.14
			squeeze=.77*(1.-smoothstep(.12,.35,u))
			ears=.31
			_hand(s,punch,.358,.414,.135,.84,.73)
		LAP:
			spine=Vector3(.146,-.097*s,-.076*s)
			neck=Vector3(.14+.083*beat,-.64*s,.181*s)
			shift.y=.048
			jaw=.94
			grin=1.
			brow=.83
			ears=1.
			fan=.92
			_hand(s,punch,.38,.302+.152*wiggle,.112,.0,.38)
		LEAD:
			spine=Vector3(.077,-.284*s,-.077*s)
			neck=Vector3(.114,-1.523*s,.088*s)
			shift.y=.041
			jaw=.62
			grin=1.
			brow=.58
			ears=.93
			glance=s
			fan=1.
			_hand(s,punch,.462,.267+.091*beat,.01,.93,.8)
		WIN:
			w=smoothstep(.0,.105,u)*(1.-smoothstep(.82,1.,u))
			spine=Vector3(.073,-.186*s,.227*beat)
			neck=Vector3(.212+.094*beat,-s*(.72+.51*wiggle),-.189*beat)
			shift.y=.085+.036*beat
			grin=1.
			jaw=.85+.15*beat
			brow=.87
			fan=1.
			ears=1.
			for d:float in [-1.,1.]:
				_hand(d,w,.409-.079*d*beat,.314+.12*d*beat,.098,.96,.53)
		FINISH:
			neck=Vector3(.13*wiggle,-.854*s,.186*s)
			spine=Vector3(-.042,-.152*s,.075*s)
			grin=.87
			brow=.34
			jaw=.52+.24*wiggle
			fan=.68
			ears=.52
			_hand(s,a,.394+.095*beat,.303-.11*beat,.078,1.,.77)
		DRAFT:
			spine=Vector3(-.233,-.081*s,-.091*s)
			neck=Vector3(.073,-.294*s,.054*s)
			shift=Vector3(.0,-.047,-.039)
			brow=-.76
			jaw=-.81
			grin=.3
			glance=.521*s
			ears=-.88
			tuck=.79
	# Each actor has a recognizable secondary rhythm. Use it during reactions
	# as well as gestures, so the back of the silhouette tells the story.
	var spice:=1. if bold or active in [AIR,GRID] else .46
	var cheer:=1. if bold else .0
	var pop:=sin(PI*smoothstep(.1,.54,u))
	var flick:=sin(TAU*u*4.)
	match id:
		Cast.MAPLE: # A deep chuckle travels from the belly up to the hat.
			spine.x+=.093*wiggle*spice
			neck.x+=.102*beat*spice
			shift.y+=.039*absf(beat)*spice
			jaw+=.24*beat
			if active==WIN:
				# Three uneven chuckles. The eyelids close on the first
				# accent and the shoulders settle a fraction later.
				var first:=1.-smoothstep(.016,.136,absf(u-.203))
				var echo:=1.-smoothstep(.022,.117,absf(u-.409))
				var last:=1.-smoothstep(.012,.186,absf(u-.709))
				var rumble:=first+.873*echo+.993*last
				neck.x=.021+.153*rumble
				neck.y*=.824
				shift.y+=.041*rumble-.029
				brow=.29+.48*rumble
				squeeze=maxf(squeeze,.954*first+.431*echo+.193*last)
				jaw=-.609+1.525*rumble
				grin=.65+.35*rumble
				glance-=s*(.39-.28*wiggle)
				_hand(-s,w,.44,.153+.144*rumble,.157,1.,.4)
		Cast.JUNE: # Wind-up, then a pair of quick little hops.
			var spring:=pow(absf(sin(TAU*(u-.08))),3.)
			shift.y+=(spring*.103-.026)*spice
			neck.z+=s*.182*wiggle*spice
			ears+=.62*flick
			spine.x-=.084*spring
			if active==WIN:_hand(s,w,.415,.145+.25*spring,.134,1.)
		Cast.GUS: # Very still shoulders, one enormous nod and a late hoof.
			spine*=.75
			neck.y*=.74
			neck.x+=(-.237*pop+.12*rebound)*spice
			brow+=.21*pop
			grin*=.68
			if bold:_hand(s,punch,.456,.073+.233*pop,.167,0.,.5)
		Cast.PIP: # The otter paddles, shoulder first.
			spine.z+=.164*wiggle*spice
			neck.z-=.083*wiggle
			fan+=.76*beat
			jaw+=.21*wiggle
			if active==WIN:
				var whoop:=smoothstep(-.62,.855,sin(PI*(u-.101)*5.21))
				neck.x=.041+.121*whoop
				neck.y*=.87
				squeeze=maxf(squeeze,(1.-smoothstep(.004,.049,absf(u-.492)))+.191*whoop)
				jaw=-.428+1.381*whoop
				grin=.7+.3*whoop
			if bold:_hand(s,punch,.388,.138+.188*beat,.187+.15*cos(TAU*u*3.),.85,.38)
		Cast.VEGA: # Wing tips go wide and the bill chatters in triplets.
			jaw+=.43*flick
			neck.z+=.244*wiggle*spice
			neck.y+=s*.11*beat
			if bold or active in [AIR,GRID]:
				_hand(s,a,.497,.145+.246*beat,.008,.97,.09)
				if active in [WIN,AIR]:_hand(-s,a,.497,.145+.246*beat,.008,.97,.09)
		Cast.DASH: # Dip the forks and sweep them forward like a sprinter.
			spine.x-=.117*pop
			neck.x+=.127*rebound
			ears+=.21*beat
			shift.z-=.055*pop
			if bold:_hand(s,punch,.269,.19+.226*wiggle,.327,.0,-.43)
		Cast.FERN: # A slow cock of the head, then a paw like a shutter click.
			neck.z+=.237*s*pop*spice
			neck.y-=.127*s*pop
			fan+=.77*wiggle
			if bold:
				_hand(s,punch,.354,.277,.27,smoothstep(-.4,.28,wiggle),.31)
				squeeze=maxf(squeeze,1.-smoothstep(.0,.081,absf(u-.49)))
		Cast.RIFF: # A conspiratorial double wave with a curling tail.
			neck.y-=s*.183*wiggle
			spine.z-=s*.184*spice
			fan+=.89*wiggle
			if bold:_hand(s,punch,.409+.078*flick,.249-.146*flick,.057,1.,.64)
		Cast.MICA: # Disappear into the collar before a slow bob upward.
			var shy:=1.-smoothstep(.14,.46,u)
			shift.y+=.037*cheer-.064*shy
			neck.x+=.173*rebound*spice
			spine*=.74
			tuck+=shy*.82
			if active==WIN:
				# Reach forward once the chin has risen, then rock the open
				# palms gently below the floppy brim, with a beat between.
				var offer:=sin(TAU*(u-.26)*1.53)
				neck.x*=.676
				neck.y*=.814
				neck.z*=.574
				for d:float in [-1.,1.]:
					var lift:=.106*offer*d
					_hand(d,w,.416-lift*.31,.161+lift,.217+.051*beat,.92,.19+.33*d*offer)
			elif bold:_hand(s,punch,.415,.21+.122*rebound,.157,.97,.13)
		Cast.KIP: # Delayed beard shake, then plant one hoof in the air.
			neck.y+=.246*beat*spice
			neck.z+=.081*flick
			shift.y+=.053*pop
			if bold:_hand(s,punch,.425,.255+.12*pop,.046,.0,.56)
		Cast.SCOUT: # Ear twitch and a deliberate survey down one side.
			var scan:=smoothstep(.18,.39,u)-smoothstep(.55,.73,u)
			neck.y-=s*.342*scan*spice
			neck.z+=s*.131*pop
			ears+=.68*pow(maxf(.0,flick),3.)
			if bold:_hand(s,punch,.354,.298+.068*scan,.252,.91,.41)
		Cast.RIO: # Alternate stick strokes and a syncopated head bob.
			neck.x+=.142*flick*spice
			shift.y+=.042*beat*spice
			fan+=.81*beat
			jaw+=.34*beat
			if bold:
				_hand(s,punch,.354,.145+.23*flick,.24,.81,.57)
				if active==WIN:_hand(-s,w,.354,.145-.23*flick,.24,.81,.57)
	# Anticipate a rise by settling a few centimeters. Heavy drivers turn
	# less than light ones, and every gesture has an exact return to rest.
	spine=spine*(w*SWAY[id])
	neck=neck*w
	shift=shift*w
	if bold or active==AIR:
		shift.y-=windup*.036
		spine.x-=windup*.085
	face=Vector4(brow,glance,jaw,grin).clamp(Vector4.ONE*-1.,Vector4.ONE)*w
	extras=Vector4(squeeze,ears,fan,tuck).clamp(Vector4.ONE*-1.,Vector4.ONE)*w
	accent=w*lerpf(.46,1.,spice)
	if not _held.is_empty():
		var blend:=smoothstep(.0,.135,t-_blend_at)
		# Keep the previous release visible through a high-priority attack.
		# Blend weights and positions together; a zero-weight hand has no
		# target of its own and must follow the original path to the wheel.
		for k in 2:
			var p:float=_held[6][k]*(1.-blend)
			var q:float=weight[k]*blend
			if p+q>.00001:targets[k]=(_held[9+k]*p+targets[k]*q)/(p+q)
		spine=lerp(_held[0],spine,blend)
		neck=lerp(_held[1],neck,blend)
		shift=lerp(_held[2],shift,blend)
		face=lerp(_held[3],face,blend)
		extras=lerp(_held[4],extras,blend)
		accent=lerpf(_held[5],accent,blend)
		weight=lerp(_held[6],weight,blend)
		spread=lerp(_held[7],spread,blend)
		elbows=lerp(_held[8],elbows,blend)
		if blend>=1.:_held.clear()

func hand(k:int,a:Vector3,b:Vector3,seat:=Basis.IDENTITY)->Vector3:
	var x:=weight[k]
	if x<.00001:return b
	# Arc outboard on release. A direct line would slice through the rim,
	# or the muzzle if the driver is hunched forward on the approach.
	var wrist:=b.lerp(a+seat*targets[k],x)
	var side:=1. if k else -1.
	# Extend the palm on an arc in the shoulder's plane. At either end
	# ease into the pin instead of snapping to the standard arm length.
	wrist+=seat*Vector3(.157*side,-.052,-.06)*sin(PI*x)
	return a+(wrist-a).limit_length(lerpf(maxf(.59,b.distance_to(a)),.59,x))
