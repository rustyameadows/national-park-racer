extends Node3D
## Tire throw follows the two driven contact patches. Each particle keeps its
## birth position, banked road frame and launch velocity in world space. A
## skipped render therefore has no effect on where or when the sand lands.

const DT := 1.0 / 60.0
const GRAVITY := 26.0
var course: Node3D
var rng := RandomNumberGenerator.new()
var powder := Spray.new()
var stones := Spray.new()
var tires: Array[Tire] = []

# Each channel accumulates fractional emissions per tire independently.
class Tire:
	var previous := Vector3.ZERO
	var grounded := false
	var plume := .5
	var haze := .5
	var chip := .5
	var compression := 0.0

# Fixed-size rings. Full-precision instance data on Forward+ carries the
# initial conditions. Only upload once, even if several steps ran this frame.
class Spray:
	var mesh := MultiMesh.new()
	var material := ShaderMaterial.new()
	var buffer := PackedFloat32Array()
	var cursor := 0
	var count := 0
	var dirty := false

	func build(holder: Node3D, shape: Mesh, capacity: int, source: String) -> void:
		material.shader = Shader.new()
		material.shader.code = source
		mesh.transform_format = MultiMesh.TRANSFORM_3D
		mesh.use_colors = true
		mesh.use_custom_data = true
		mesh.mesh = shape
		mesh.instance_count = capacity
		mesh.visible_instance_count = 0
		buffer.resize(capacity * 20)
		var cloud := MultiMeshInstance3D.new()
		cloud.multimesh = mesh
		cloud.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		cloud.material_override = material
		cloud.extra_cull_margin = 13.0
		holder.add_child(cloud)

	func clear() -> void:
		cursor = 0
		count = 0
		mesh.visible_instance_count = 0
		dirty = false

	func launch(t: float, origin: Vector3, axes: Basis, speed: Vector3, size: float, weight: float, fine: float, seed_value: float) -> void:
		var j := cursor * 20
		buffer[j] = axes.x.x
		buffer[j+1] = axes.y.x
		buffer[j+2] = axes.z.x
		buffer[j+3] = origin.x
		buffer[j+4] = axes.x.y
		buffer[j+5] = axes.y.y
		buffer[j+6] = axes.z.y
		buffer[j+7] = origin.y
		buffer[j+8] = axes.x.z
		buffer[j+9] = axes.y.z
		buffer[j+10] = axes.z.z
		buffer[j+11] = origin.z
		buffer[j+12] = size
		buffer[j+13] = weight
		buffer[j+14] = fine
		buffer[j+15] = seed_value
		buffer[j+16] = t
		buffer[j+17] = speed.x
		buffer[j+18] = speed.y
		buffer[j+19] = speed.z
		cursor = (cursor + 1) % mesh.instance_count
		count = mini(mesh.instance_count, count + 1)
		dirty = true

	func upload(t: float) -> void:
		if dirty:
			mesh.buffer = buffer
			mesh.visible_instance_count = count
			dirty = false
		material.set_shader_parameter("seconds", t)


const CLOUD := """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap;
uniform sampler2D scene : hint_depth_texture, filter_nearest, repeat_disable;
uniform float seconds;
uniform float night;
varying vec4 cloud;
varying vec2 phase;
void vertex() {
	float age = seconds - INSTANCE_CUSTOM.x;
	float fine = COLOR.b;
	float seed = COLOR.a;
	float strength = COLOR.r;
	float duration = mix(0.30 + 0.14*seed, 0.86 + 0.49*seed, fine);
	float f = age/duration;
	vec3 center = vec3(0.,0.,1.);
	cloud = vec4(0.);
	phase = vec2(0.);
	if (f >= 0.0 && f < 1.0) {
		// Sand fans out and drops quickly. The fine fraction loses its
		// initial velocity to air drag and drifts east on the desert wind.
		float drag = mix(4.2, 5.1, fine);
		vec3 offset = INSTANCE_CUSTOM.yzw * (1.0-exp(-drag*age))/drag;
		offset.y += 0.046 + mix(-2.65*age*age, 0.39*age, fine);
		vec3 drift = vec3(0.57,0.0,-0.18) * age * fine;
		center = (MODELVIEW_MATRIX*vec4(offset,1.0)).xyz + mat3(VIEW_MATRIX)*drift;
		float fade = (1.0-smoothstep(0.05,1.0,f))*smoothstep(1.25,3.5,-center.z);
		float diameter = mix(0.48,0.73,fine) + strength*0.30;
		diameter += (0.72+0.8*strength)*mix(1.,1.44,fine)*(1.-exp(-2.34*f));
		diameter *= 0.82 + 0.39*fract(13.9*seed);
		float a = (seed-0.5)*(0.78 + age*2.6);
		vec2 corner = VERTEX.xy * diameter * vec2(1.52,0.86);
		center.xy += mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a))) * corner;
		cloud = vec4(fade*COLOR.g, f, fine, seed);
		phase = vec2(seed*11.74,seed*3.51 - f*0.054);
	}
	VERTEX = center;
}
void fragment() {
	// Soften intersections with the road, tires and other racers.
	float depth = textureLod(scene,SCREEN_UV,0.).x;
	vec4 ground = INV_PROJECTION_MATRIX*vec4(SCREEN_UV*2.-1.,depth,1.);
	float clearance = smoothstep(0.0,0.18,VERTEX.z-ground.z/ground.w);
	vec2 p = UV - 0.5;
	float base = texture(grain, phase + p*0.29).r;
	float tuft = texture(grain, phase.yx + p*0.78 + 0.05*cloud.y).r;
	float billow = 0.69*base + 0.31*tuft;
	float edge = length(p) + 0.33*(0.5-billow);
	float body = (1.0-smoothstep(0.025,0.49,edge)) * (0.29+1.12*billow);
	float light = clamp(0.24 + 0.47*billow + 0.13*cloud.w - 0.59*p.y + 0.19*cloud.z,0.,1.);
	vec3 sand = mix(vec3(0.41,0.142,0.056),vec3(1.47,0.826,0.335),light);
	vec3 moon = mix(vec3(0.057,0.045,0.102),vec3(0.286,0.287,0.468),light);
	ALBEDO = mix(sand,moon,night);
	ALPHA = clamp(body*clearance*cloud.x,0.,0.8);
}
"""

const CHIP := """
shader_type spatial;
render_mode specular_disabled;
uniform float seconds;
uniform float gravity;
varying vec3 clay;
void vertex() {
	float age = seconds - INSTANCE_CUSTOM.x;
	vec3 v = INSTANCE_CUSTOM.yzw;
	float first = 2.0*v.y/gravity;
	float life = first*1.34 + 0.055;
	float seed = COLOR.a;
	clay = mix(vec3(0.184,0.067,0.028),vec3(0.763,0.392,0.153),seed);
	if (age < 0.0 || age > life) {
		VERTEX = vec3(0.);
	} else {
		// First flight and a short, inelastic bounce on the local road.
		float bounce = max(0.0,age-first);
		float flight = min(age,first);
		float y = flight*(v.y-0.5*gravity*flight);
		y += max(0.,bounce*(0.34*v.y-0.5*gravity*bounce));
		float travel = flight+0.49*min(bounce,0.34*first);
		float radius = COLOR.r*(1.0-smoothstep(life*0.54,life,age));
		float a = 14.6*seed + travel*(8.0+13.0*seed);
		float b = 4.81*seed - travel*7.7;
		mat2 yaw = mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));
		mat2 roll = mat2(vec2(cos(b),sin(b)),vec2(-sin(b),cos(b)));
		VERTEX *= radius*vec3(1.4,0.71,0.91);
		VERTEX.xz = yaw*VERTEX.xz;
		NORMAL.xz = yaw*NORMAL.xz;
		VERTEX.xy = roll*VERTEX.xy;
		NORMAL.xy = roll*NORMAL.xy;
		VERTEX += vec3(v.x*travel,y+radius*0.73,v.z*travel);
	}
}
void fragment(){
	ALBEDO = clay;
	ROUGHNESS = 0.99;
}
"""

func build(grain: ImageTexture, _crafted: bool) -> void:
	course = get_parent().get_parent()
	powder.build(self, QuadMesh.new(), 1152, CLOUD)
	powder.material.set_shader_parameter("grain", grain)
	var chip := SphereMesh.new()
	chip.radial_segments = 5
	chip.rings = 2
	chip.radius = 1.0
	chip.height = 2.0
	stones.build(self, chip, 896, CHIP)
	stones.material.set_shader_parameter("gravity", GRAVITY)
	reset()


func reset() -> void:
	rng.seed = 4604
	tires.clear()
	powder.clear()
	stones.clear()


func tick(t: float, field: Array[Node3D]) -> void:
	var race: RefCounted = course.race
	while tires.size() < 2*field.size():
		var tire := Tire.new()
		tire.plume = rng.randf()
		tire.haze = rng.randf()
		tire.chip = rng.randf()
		tires.append(tire)
	for i in field.size():
		var car := field[i]
		var impact: float = maxf(race.landing[i], race.hit[i]*0.72)
		var speed: float = maxf(0.0, race.speed[i])
		if (race.partner and is_finite(race.finish_at[i])) or race.water[i] > .02 or not car.visible or race.air_height[i] > 0.0 or (speed < 0.4 and impact < 0.1):
			for j in 2:
				tires[i*2+j].grounded = false
				tires[i*2+j].compression = 0.0
			continue
		var patches: PackedVector3Array = car.contacts
		var axes := car.basis
		# Front and rear contacts define the plane even as the body rolls.
		if patches.size() >= 4:
			var axle := (patches[1]-patches[0]).normalized()
			var back := patches[0]+patches[1]-patches[2]-patches[3]
			var normal := back.cross(axle).normalized()
			if normal.y > .2:
				axes = Basis(axle, normal, axle.cross(normal))
		if patches.size() < 2:
			continue
		var pace := smoothstep(0.2, 13.0, speed)
		var slip: float = race.lateral[i]*cos(race.slip[i])-speed*sin(race.slip[i])
		var scrub := maxf(race.skid[i], smoothstep(1.65, 8.5, absf(slip))*.62)
		var local:RefCounted=race.player(i)
		if local:
			scrub = maxf(scrub, maxf(local.drift*.95, .4 if race.items.boost_until[i]>race.time else 0.0))
		var distance := car.position.distance_to(field[0].position)
		if race.partner:distance=minf(distance,car.position.distance_to(field[race.partner.slot].position))
		var level := 1.0-.62*smoothstep(15.,86.,distance)
		for j in 2:
			var state := tires[2*i+j]
			if not (car.support_mask & (1<<j)):
				state.grounded = false
				state.compression = 0.0
				continue
			var side := -1.0 if j == 0 else 1.0
			var here := patches[j]
			var continuous := state.grounded and state.previous.distance_squared_to(here)<4.0
			var from := state.previous if continuous else here
			var travel := (here-from)/DT
			var across := clampf(.64*slip+.36*travel.dot(axes.x), -10.,10.)
			var bump := maxf(impact, .44*smoothstep(.55,2.45,-travel.dot(axes.y)))
			var struck := impact > state.compression+.31
			var loose: float = race.loose[i]
			if race.branch[i] != 1:
				# The tire biting into the shoulder throws the denser fan.
				var shoulder := smoothstep(3.67,4.76,absf(race.lane[i]+side*.728))
				loose = maxf(shoulder,loose*lerpf(.54,1.,shoulder))
			var power := clampf(.72*scrub+loose*.92+absf(across)*.026+bump,0.,1.)
			var energy := maxf(bump, pace*(.19+.81*power))
			var carry := minf(speed*.145, 6.1)
			var spray := side*(1.22+1.9*energy)+across*.36
			var rate := level*maxf(pace, bump)
			var hero := i == 0
			state.plume += DT*rate*((32.+28.*energy) if hero else (10.+14.*energy))
			state.haze += DT*rate*((8.+10.*energy) if hero else (4.+6.*energy))
			state.chip += DT*rate*((10.+133.*energy*energy) if hero else (2.+38.*energy*energy))
			if struck:
				state.plume += 3.0 if hero else 1.0
				state.haze += 2.0 if hero else 1.0
				state.chip += 11.0 if hero else 4.0
			var opacity := (1.0 if hero else .64)*maxf(pace,bump)
			while state.plume >= 1.0 or state.haze >= 1.0:
				var fine := state.plume < 1.0
				if fine: state.haze -= 1.0
				else: state.plume -= 1.0
				var lag := rng.randf()*.64 if continuous and not struck else 0.0
				var p := here.lerp(from,lag)+axes.x*rng.randf_range(-.09,.09)
				var v := Vector3(spray*rng.randf_range(.51,1.54), (.87+energy*2.34)*rng.randf_range(.69,1.37), -carry*rng.randf_range(.59,1.26))
				var alpha := opacity*(.11+.45*energy)
				if fine:
					v *= .72
					alpha *= .45
				powder.launch(t-lag*DT,p,axes,v,energy,alpha,1.0 if fine else 0.0,rng.randf())
			while state.chip >= 1.0:
				state.chip -= 1.0
				var lag := rng.randf() if continuous and not struck else 0.0
				var p := here.lerp(from,lag)+axes.x*rng.randf_range(-.145,.145)
				var v := Vector3(spray*rng.randf_range(.41,1.83),(.94+energy*3.92)*rng.randf_range(.38,1.27),rng.randf_range(-carry,3.73))
				var radius := rng.randf_range(.011,.024)*(.8+.86*energy)
				stones.launch(t-lag*DT,p,axes,v,radius,1.0,0.0,rng.randf())
			state.previous = here
			state.grounded = true
			state.compression = impact


func pose(t: float, _field: Array[Node3D], _camera: Camera3D) -> void:
	powder.material.set_shader_parameter("night", 1.0 if course.night else 0.0)
	powder.upload(t)
	stones.upload(t)
