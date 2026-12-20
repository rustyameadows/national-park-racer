extends RefCounted
## Tactical decisions for all twelve seats. No target position or catch-up
## factor. The inputs change with difficulty, the vehicle rules do not.
const Kit:=preload("items.gd")
const Verge:=preload("verges.gd")
const LEVELS:=["Friendly","Rally","Expert"]
const COUNT:=12
enum { PATIENT, APEX, EXPLORER, SPRINTER }
# In trail_racers.gd order, rotated with the character chosen at the desk.
const STYLE:=[PATIENT,APEX,PATIENT,EXPLORER,APEX,SPRINTER,APEX,EXPLORER,PATIENT,EXPLORER,SPRINTER,SPRINTER]
var driver:=0
var line:=PackedFloat64Array()
var throttle:=PackedFloat64Array()
var drift:=PackedFloat64Array()
var fork:=PackedByteArray()
var _slide:=PackedByteArray()
var _reaction:=PackedFloat64Array()
var _next:=PackedFloat64Array()
var _commit:=PackedFloat64Array()
var _pass:=PackedFloat64Array()
# A contact horizon is recycled between drivers, in road coordinates.
var _near:=PackedInt32Array()
var _gaps:=PackedFloat64Array()
var _count:=0
var _weed_ahead:=false

func _init()->void:
	for v in [line,throttle,drift,fork,_slide,_reaction,_next,_commit,_pass,_near,_gaps]:v.resize(COUNT)
	throttle.fill(1.)

func think(r:RefCounted)->void:
	for i in COUNT:
		var local:RefCounted=r.player(i)
		if local and not local.automatic:continue
		if r.absent(i):
			_next[i]=0.
			_commit[i]=0.
			line[i]=0.
			throttle[i]=1.
			drift[i]=0.
			_slide[i]=0
			fork[i]=0
			continue
		if r.time>=_next[i]:
			var level:=clampi(r.difficulty,0,2) if not local else 1
			var who:=(driver+i)%COUNT
			_plan(r,i,level,who,STYLE[who])
			# A driver thinking about passing can be a beat late turning
			# in. Vary the cadence per seat without non-replayable RNG.
			_reaction[i]=.5+.5*sin(who*4.73+r.meters[i]*.047)
			_next[i]=r.time+(9.-2.7*level+float(who%3)+2.6*_reaction[i])/60.
		drift[i]=move_toward(drift[i],float(_slide[i]),(.0825 if _slide[i] else .064))

func _plan(r:RefCounted,i:int,level:int,who:int,style:int)->void:
	var d:float=r.meters[i]
	var path:int=r.branch[i]
	var x:float=r.lane[i]
	var v:float=r.speed[i]
	var kit:RefCounted=r.items
	var local:=r.player(i)!=null
	var bend:float=r.route.bend(d+1.5,path)
	var near:float=r.route.bend(d+clampf(v*.32,4.,13.),path)
	var far:float=r.route.bend(d+clampf(v*.88,11.,31.),path)
	var grip:float=1.-.16*r.damp-.31*r.frost-.12*r.wash[i]-.06*r.grit
	var caution:=.014*(who%3) if level==2 else (.62 if level==0 else .16)+.041*(who%4)
	var sharp:=maxf(absf(near),absf(far))
	var entry:=smoothstep(.28,.79,sharp)
	# Lapses last a stretch of road. Some racers turn in early, some
	# straighten late. Neither depends on the human's rank or speed.
	var rhythm:=sin(d*.019+who*4.57)
	var lapse:=smoothstep(.44,.94,.61*rhythm+.39*cos(d*.061+who))
	if level==2:lapse*=.25
	var late:=lapse*smoothstep(.18,.63,maxf(sharp,absf(bend)))
	throttle[i]=1.-entry*(.49*caution+.48*(1.-grip))
	# All seats take their pace from the chosen setting. Roll in and
	# out of the gas over stretches of road, independent of human rank.
	if not local:
		var wave:=.5+.5*rhythm
		if level==0:
			throttle[i]*=.69+.027*(who%4)+.06*wave
			if v>(32.8+.86*(who%4)) and entry>.1:throttle[i]*=.66
		elif level==1:
			# Two confident rivals, six regulars and three cautious drivers.
			var pace:=.89 if i in [3,5] else .74 if i in [2,8,11] else .803
			throttle[i]*=pace+.014*(who%3)+.071*wave
		else:
			throttle[i]*=.957+.012*(who%4)+.02*wave
		throttle[i]=clampf(throttle[i],.45,1.)
		if d<.0:throttle[i]=maxf(throttle[i],.81+.063*level)
		var wait:=(.06+.043*(who%5)+.038*_reaction[i])*(1.45-.40*level)
		if r.time-r.countdown<wait:throttle[i]=.0
		else:throttle[i]*=1.-.22*late
	var trigger:=(.35 if level==2 else .396)+.45*caution+.24*late-(.066 if _slide[i] else .0)
	# Learners and Rally drivers choose their drift entries. Commit
	# through the bend once they have turned in. Use driver and road
	# position, never the player's position, to vary the decision.
	if not local and level<2 and not _slide[i] and kit.boosts_enabled:
		var read:=.5+.5*sin(d*.015+1.85*who)
		var risk:=.051 if style==APEX else .142 if style==PATIENT else .098
		var confident:=level==1 and i in [3,5]
		trigger+=(risk+.147*read)*(.57 if confident else 1.)+(.14 if level==0 else .0)
		if kit.boost_until[i]>r.time or kit.aurora[i]>r.time:trigger+=1.
	_slide[i]=int(path!=2 and v>7. and absf(bend)>trigger and near*bend>0. and absf(x)<3.65)

	var leader:=_traffic(r,i,d,x,path)
	var ahead:=_gaps[leader] if leader>=0 else INF

	# Whoever is ahead has the right of way. When pinched slow down and
	# choose a side, even when the opponent is a stationary human driver.
	var closing:float=v-r.speed[leader] if leader>=0 else .0
	var building:bool=r.gears[i].draft<.72 and closing<2.1 and v>18. and ahead>4.65
	var patient:bool=leader>=0 and building and (style==PATIENT or level>=1)
	var pass_now:bool=leader>=0 and not patient and ahead<clampf(4.85+closing*.88,4.,16.)
	if leader>=0 and v>6. and ahead<3.6+maxf(.0,closing)*.28:
		if closing>4.:throttle[i]=-.54
		elif closing>.1:throttle[i]=.0
		else:throttle[i]*=.84

	# Plan the physical lane before the split. Only commit to a jump with
	# a charge and a favorable gust at the projected time of arrival.
	var entering:=_split(r,i,level,who,ahead,pass_now,near,far)

	# Deliberately start outside a corner, clip the apex and open the exit.
	# Imprecision is continuous in distance, so nobody twitches every tick.
	var width:=1.08+.77*level+(.32 if style==APEX else .0)
	var aim:=near*width-far*.61+(.48+caution)*sin(d*.031+who*2.73)
	if level==2:aim=near*2.88+bend*.48+.26*sin(d*.031+who*2.73)
	if not local:aim+=late*(1.18 if who%2 else -1.18)
	if patient and ahead<13.:aim=lerpf(aim,r.lane[leader],.81)
	if path:aim=near*.54
	elif entering and (fork[i] or local or level<2):
		# Auto drive can commit to the requested cut while the lane
		# is clear. Traffic still has priority in the contact solver.
		aim=(-2.62 if local else -2.18) if fork[i] else 1.94
	elif d<9.:aim=-1.9 if r.grid[i]%2==0 else 1.9
	elif kit.enabled and kit.held[i]<0:
		aim=lerpf(aim,_supplies(r,i,d,x,v,aim),.78 if level==2 else 1.)
	var danger:=_danger(r,i,d,x,v,path) if kit.enabled else INF
	if not local and kit.enabled and kit.held[i]>=0:_badge(r,i,absf(near),level,danger)
	line[i]=_space(r,i,aim,entering,leader if pass_now else -1,danger)

func _space(r:RefCounted,i:int,aim:float,entering:bool,leader:int,danger:float)->float:
	var x:float=r.lane[i]
	var v:float=r.speed[i]
	var d:float=r.meters[i]
	var path:int=r.branch[i]
	var side:=signf(aim)
	var limit:=1.49 if path else 3.41
	var left:=limit
	var right:=limit
	if not path:
		var look:=d+maxf(v*.42,5.)
		if r.verges.kind(look,-1.)>=Verge.BANK or r.verges.kind(d,-1.)>=Verge.BANK:left=2.55
		if r.verges.kind(look,1.)>=Verge.BANK or r.verges.kind(d,1.)>=Verge.BANK:right=2.55
	if r.player(i) and entering:
		return aim
	aim=clampf(aim,-left,right)
	if (d<9. and danger==INF) or (_count==0 and danger==INF and _commit[i]<=r.time):
		return aim
	if leader>=0 and _commit[i]<=r.time:
		var a:float=r.lane[leader]
		var margin:=2.38+(.13 if r.difficulty==0 else .0)
		var l:=maxf(-left,a-margin)
		var h:=minf(right,a+margin)
		var ls:=_cost(r,i,x,v,aim,l,danger)
		var hs:=_cost(r,i,x,v,aim,h,danger)
		_pass[i]=l if ls<hs else h
		_commit[i]=r.time+.83+.095*((i+driver)%3)
	if _commit[i]>r.time and not entering:aim=clampf(_pass[i],-left,right)
	var best:=aim
	var price:=_cost(r,i,x,v,aim,best,danger)
	for c:float in [x,-left,-left*.33,right*.33,right]:
		if c< -left or c>right:continue
		if entering and signf(c)!=side:continue
		var score:=_cost(r,i,x,v,aim,c,danger)
		if score<price:
			price=score
			best=c
	return best

func _traffic(r:RefCounted,i:int,d:float,x:float,path:int)->int:
	_count=0
	var leader:=-1
	var ahead:=22.
	for j in COUNT:
		if i==j or r.branch[j]!=path:continue
		# Use the physical gap, including at the lap seam and in lapped traffic.
		var gap:float=r.meters[j]-d
		if absf(gap)>r.total*.5:gap=fposmod(gap+r.total*.5,r.total)-r.total*.5
		if gap< -16. or gap>22. or r.absent(j):continue
		_near[_count]=j
		_count+=1
		_gaps[j]=gap
		if gap>.0 and gap<ahead and absf(r.lane[j]-x)<2.1:
			leader=j
			ahead=gap
	return leader

func _split(r:RefCounted,i:int,level:int,who:int,ahead:float,pass_now:bool,near:float,far:float)->bool:
	var kit:RefCounted=r.items
	var d:float=r.meters[i]
	var lap_d:=fposmod(d,r.total)
	var path:int=r.branch[i]
	var x:float=r.lane[i]
	var v:float=r.speed[i]
	var style:int=STYLE[who]
	var sand:float=r.branches[0]-lap_d
	var jump:float=r.branches[1]-lap_d
	# At boosted speed the old fixed 43 m was too late to change
	# from the far shoulder, especially when another kart was passing.
	var approach:=clampf(v*1.74,46.,85.)
	var entering:=path==0 and ((sand>=0. and sand<approach) or (jump>=0. and jump<approach))
	var explorer:=style==EXPLORER or (who+floori(d/r.total))%4==1
	if level==0:explorer=style==EXPLORER and d>=r.total
	elif level==1:explorer=style==EXPLORER or (d>=r.total and explorer)
	var save:=explorer and jump>.0 and jump<122.
	var take:=false
	if entering:
		if r.player(i):take=r.alternate
		elif sand>=.0 and sand<approach:take=explorer or (level==2 and pass_now)
		else:
			var eta:=jump/maxf(v,15.)
			var gust:=fposmod(r.time+eta,4.)<3.1
			var ready:bool=kit.bank[i]>=1. or kit.boost_until[i]>=r.time+eta
			if not kit.boosts_enabled:ready=v>=r.jump_pace()-.8
			take=save and gust and ready and (v>16. or eta>.4)
	fork[i]=int(take)
	var jump_now:=take and jump>=.0 and jump<minf(16.,v*.71+2.)
	if not r.player(i) and kit.bank[i]>=1. and kit.boost_until[i]<=r.time and r.air_height[i]<.02 and kit.stagger[i]<=r.time and kit.aurora[i]<=r.time:
		var clear:bool=ahead>5.5 or pass_now and ahead>4. and absf(line[i]-x)>1.7
		var release:=.17+.15*level+(.11 if style==SPRINTER else .0)
		var commit:bool=not save or kit.bank[i]>=2. and jump>51.
		var straight:=absf(near)<release and absf(far)<release+.27
		var patience:=.47 if style==SPRINTER else 1.19 if style==PATIENT else .92
		# Stagger the first attack and the time between bursts, especially
		# when there are also item powers in play. Leave room to pass on gas.
		var full:bool=kit.enabled and r.difficulty<2
		var first:=patience+.235*(who%6)
		var wait:=3.46+patience*2.54+.56*(who%4)
		if full:
			first+=.68*((who*5+1)%8)
			wait+=4.55+.64*((who+1)%4)+1.8*_reaction[i]
		if r.difficulty<2:first+=2.25 if r.difficulty==1 else 3.4
		var launch:bool=r.time-r.countdown>first
		var refill:=wait*.82 if full else 4.48
		var ready:bool=r.time-kit.spent[i]>(refill if kit.bank[i]>2.8 else wait)
		var opening:=pass_now or (style==APEX and absf(r.route.bend(d,path))>.4 and absf(near)<.2)
		var chance:=sin(d*.033+who*2.31)
		var final_stretch:bool=d>r.total*r.LAPS-150.
		var opportunity:bool=not kit.enabled or opening or final_stretch or kit.bank[i]>2.24 or chance>(-.36 if level==2 else .17 if level==1 else .65)
		if jump_now or (launch and ready and opportunity and path==0 and commit and straight and clear and kit.firefly[i]<r.time):
			kit.spend(r,i)
	return entering

# Predict side-by-side occupancy at the overlap time. A side immediately
# alongside is expensive to cross even if the gap beyond it looks inviting.
func _cost(r:RefCounted,i:int,x:float,v:float,aim:float,target:float,danger:float)->float:
	var price:=absf(aim-target)+.22*absf(target-x)+.11*absf(target-line[i])
	if danger!=INF:price+=maxf(.0,2.1-absf(target-danger))*4.
	for k in _count:
		var j:=_near[k]
		var gap:=_gaps[j]
		var closing:float=v-r.speed[j]
		var horizon:=clampf(gap/closing,.0,.6) if absf(closing)>.05 else .0
		var overlap:=absf(gap-horizon*closing)
		if overlap>6.5:continue
		var there:float=r.lane[j]+clampf(r.lateral[j]*horizon,-.78,.78)
		var room:=absf(there-target)
		var buffer:=1.-smoothstep(2.1,6.5,overlap)
		price+=maxf(.0,2.34-room)*4.9*buffer
		# Respect a kart already pulling alongside. Compare time to the
		# rear bumper so a quicker driver gets the same room from either side.
		var approach:=clampf(signf(gap)*closing,.0,16.)
		var merging:=absf(x-r.lane[j])>.68 and minf(v,r.speed[j])>8.
		var window:=2.52+(.32*approach if merging else .0)
		if absf(gap)<window and (target-r.lane[j])*(x-r.lane[j])<0.:price+=12.
	return price

func _supplies(r:RefCounted,i:int,d:float,x:float,v:float,aim:float)->float:
	var kit:RefCounted=r.items
	var n:int=kit.stations.size()
	var seq:int=kit.row[i]
	var dist:float=(kit.stations[seq%n]+floori(float(seq)/n))*r.total-d
	if dist<0. or dist>33.:return aim
	var price:=INF
	var best:=aim
	for k in 4:
		var g:Dictionary=kit.gates[4*(seq%n)+k]
		if g.ready>r.time+dist/maxf(v,7.):continue
		var cost:=absf(g.x-x)*.56+absf(g.x-aim)*.38
		for j in _count:
			var other:=_near[j]
			# A pin taken far enough ahead will be back by our arrival.
			if _gaps[other]>.0 and _gaps[other]<minf(dist,Kit.RETURN*v) and absf(g.x-r.lane[other])<1.3:cost+=2.
		if cost<price:
			price=cost
			best=g.x
	return lerpf(aim,best,.92*(1.-smoothstep(19.,33.,dist)))

func _danger(r:RefCounted,i:int,d:float,x:float,v:float,path:int)->float:
	_weed_ahead=false
	var soon:=1.1
	var lane:=INF
	for obj:Dictionary in r.items.rolls:
		if obj.owner==i or obj.path!=path:continue
		var diff:float=v-obj.pace
		if absf(diff)<1.:continue
		var eta:float=(fposmod(obj.d-d+r.total*.5,r.total)-r.total*.5)/diff
		if eta<.0 or eta>soon:continue
		var target:float=obj.x+eta*obj.dx
		if absf(target-x)>2.44:continue
		_weed_ahead=obj.kind==Kit.WEED and eta*diff<12.
		lane=target
		soon=eta
	return lane

func _badge(r:RefCounted,i:int,bend:float,level:int,danger:float)->void:
	var kit:RefCounted=r.items
	var age:float=r.time-kit.caught[i]
	var k:int=kit.held[i]
	var defensive:=danger!=INF and (k==Kit.CANOPY or (k==Kit.GUST and _weed_ahead))
	if kit.aurora[i]>r.time or kit.stagger[i]>r.time:return
	# Give the field time to spread out after a busy row.
	var delay:=.96-.25*level+.04*(i%4)
	if k in [Kit.WEED,Kit.STONE,Kit.GUST]:delay=minf(1.38,delay+.18+.67*_reaction[i])
	if age<(.16 if defensive else delay):return
	var use:=age>2.66
	match k:
		Kit.STONE,Kit.GUST,Kit.WEED:
			for j in _count:
				var other:=_near[j]
				var d:=_gaps[other]
				var dx:float=absf(r.lane[other]-r.lane[i])
				if k==Kit.WEED:
					if d< -2. and d> -14. and dx<1.74:use=true
				elif d>.7 and d<(16. if k==Kit.GUST else 22.) and dx<2.6:
					use=true
			if k==Kit.GUST and defensive:use=true
			if k==Kit.STONE and not use and age>1.4 and kit._target(r,i)>=0:use=true
		Kit.CANOPY:use=use or defensive or _count>1 or age>1.48
		Kit.AURORA,Kit.FIREFLY:use=use or bend<.5 and kit.boost_until[i]<=r.time
		Kit.SUN:use=use or kit.bank[i]<1.6
	if use:kit.activate(r,i)
