extends RefCounted
## One transmission per kart. All inputs and velocities are in race units.
## Shifting depends on road speed, never on time spent holding a button.
## The gearbox is also the source of the driver's tachometer and sound.
const UP:=[12.,23.,33.,41.]
const DOWN:=[10.,21.,30.85,39.05]
const RATIO:=[.083,.051,.035,.028,.0235]
const TOP:=47.3
# Allow the long-range Aurora recovery to close on a drafting pack.
# The ordinary engine and boost use their own, much lower road limits.
const MAX_SPEED:=73.
const SHIFT:=.19
# First through third launch and recover. Fourth is the long pull out
# of a corner. Fifth needs a sustained, clear stretch to wind all the way out.
const PULL:=[13.1,10.35,7.52,4.87,3.16]
const END:=[11.62,8.42,5.96,3.85,1.96]

var gear:=0
var shift:=.0
var upshift:=false
var draft:=.0
var draft_exit:=.0
var quality:=1.
var scrub_time:=.0
var loaded:=.0
var _started:=false

func clear()->void:
	gear=0
	shift=.0
	upshift=false
	draft=.0
	draft_exit=.0
	quality=1.
	scrub_time=.0
	loaded=.0
	_started=false

static func at_speed(speed:float)->int:
	return int(speed>=UP[0])+int(speed>=UP[1])+int(speed>=UP[2])+int(speed>=UP[3])

func engage(v:float,dt:float,airborne:bool)->void:
	shift=maxf(.0,shift-dt)
	if not _started:
		gear=at_speed(v)
		_started=true
		return
	if airborne or shift>.0:return
	if gear<4 and v>=UP[gear]:
		gear+=1
		upshift=true
		shift=SHIFT
	elif gear>0 and v<DOWN[gear-1]:
		# A spin or a hard stop can lose several gears in a single tick.
		gear=mini(gear-1,at_speed(v))
		upshift=false
		shift=SHIFT

# Gears one to four use the shared shift points. The speedometer
# can display each kart's own terminal speed in fifth, while the
# engine curve uses the same reference speed for all tunes.
func revs(v:float,terminal:=TOP)->float:
	var low:float=UP[gear-1] if gear>0 else .0
	var high:float=UP[gear] if gear<4 else terminal
	return clampf((v-low)/(high-low),.0,1.)

func pull(v:float,setup:Vector4)->float:
	var wind:=lerpf(PULL[gear],END[gear],revs(v))
	# A quick starter keeps a little of that advantage in fourth, while
	# the sprinters have stronger pull at the far end of the straight.
	var tune:=lerpf(setup.y,1.+(setup.x-1.)*2.1,smoothstep(23.,45.,v))
	var torque:=1.-(.31 if upshift else .12)*sin(PI*shift/SHIFT)
	return wind*tune*torque

# A solid knock breaks traction for a moment after the impact impulse.
# Use the worst hit in a pileup. Light rubbing never stacks speed penalties.
func knock(strength:float)->void:
	scrub_time=maxf(scrub_time,.39*smoothstep(2.7,9.,strength))

# A wheel on steady power can hold its line through a bend.
# Building this load changes the speed you can carry, never a boost
# or a bonus from race position. Break traction and you have to reset.
func load_tires(dt:float,gas:float,v:float,clean:bool)->float:
	var target:=smoothstep(.90,.995,gas)*smoothstep(10.,24.,v) if clean and scrub_time<=.0 else .0
	loaded=move_toward(loaded,target,dt*(.54 if target>loaded else 4.8))
	return loaded

func contact_drag(dt:float)->float:
	var slip:=smoothstep(.0,.22,scrub_time)
	scrub_time=maxf(.0,scrub_time-dt)
	return slip

func slipstream(dt:float,following:bool,clear:bool)->float:
	# Build suction behind a rival. Carry it briefly into the passing
	# lane, then feed it out without an instant loss of road speed.
	if not clear:
		draft_exit=.0
		draft=move_toward(draft,.0,dt*4.)
	elif following:
		draft_exit=.74*draft
		draft=move_toward(draft,1.,dt*1.34)
	elif draft_exit>.0:
		draft_exit-=dt
	else:
		draft=move_toward(draft,.0,dt*.585)
	return smoothstep(.0,1.,draft)

func line(dt:float,bend:float,x:float,lateral:float,slide:float,rough:float)->float:
	# A settled tire follows the inside of the turn. Going wide, sawing
	# across the road or dropping a wheel onto dirt costs exit speed.
	var apex:=1.-smoothstep(.55,3.25,absf(x-bend*1.97))
	var scrub:=smoothstep(2.8,7.2,absf(lateral))*(1.-slide*.49)
	var fit:=(.18+.82*apex)*(1.-scrub*.85)*(1.-rough)
	quality=move_toward(quality,fit,dt*(4.4 if fit<quality else 2.35))
	return scrub
