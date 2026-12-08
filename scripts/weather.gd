class_name Weather
extends Node3D
# Sun position from the real date, UTC time and ship position; sea state and rain.

const STATES := [["calm", 0.28, 0.5], ["moderate", 0.42, 1.0], ["rough", 0.7, 1.8], ["storm", 0.95, 2.5]]

var env := Environment.new()
var sun := DirectionalLight3D.new()
var sky_mat := ShaderMaterial.new()
var rain := CPUParticles3D.new()
var state := 1
var cover := 0.42
var daylight := 1.0
var elevation := 0.7
var _next := 240.0
var _sky_timer := 0.0
var _sun_dir := Vector3.UP
var _skies := {}          # name -> {tex, u, v, mean, horizon}
var _from := "day"
var _to := "day"
var _blend := 1.0

func _ready() -> void:
	sky_mat.shader = load("res://shaders/sky.gdshader")
	sky_mat.set_shader_parameter("clouds", Lib.noise_tex(0.012, false, 512))
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 8.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.9
	env.adjustment_contrast = 1.05
	_load_skies()
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_depth_begin = 600.0
	env.fog_depth_curve = 1.0
	env.fog_sky_affect = 0.0
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_hdr_threshold = 1.1
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 500.0
	sun.shadow_bias = 0.15
	add_child(sun)
	var drop := QuadMesh.new()
	drop.size = Vector2(0.025, 1.1)
	var dm := StandardMaterial3D.new()
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.albedo_color = Color(0.75, 0.82, 0.9, 0.35)
	dm.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	drop.material = dm
	rain.mesh = drop
	rain.amount = 1400
	rain.lifetime = 0.9
	rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain.emission_box_extents = Vector3(35, 1, 35)
	rain.direction = Vector3(0.15, -1, 0)
	rain.spread = 3.0
	rain.initial_velocity_min = 38.0
	rain.initial_velocity_max = 45.0
	rain.gravity = Vector3.ZERO
	rain.local_coords = false
	rain.emitting = false
	add_child(rain)

func _load_skies() -> void:
	var path := "res://assets/dl/sky_info.json"
	if not FileAccess.file_exists(path):
		return
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	for name in info:
		var file := "res://assets/dl/sky_%s.hdr" % name
		if ResourceLoader.exists(file):
			_skies[name] = info[name]
			_skies[name].tex = load(file)

# Average brightness each kind of sky should have on screen.
const SKY_LEVEL := {"day": 0.55, "clear": 0.5, "overcast": 0.32}

func _photo_sky(delta: float, bearing: float, el: float, storm: float) -> void:
	var want := "day"
	if storm > 0.35:
		want = "overcast"
	elif state == 0:
		want = "clear"
	if not _skies.has(want):
		want = _skies.keys()[0]
	if want != _to and _blend >= 1.0:
		_from = _to
		_to = want
		_blend = 0.0
	if not _skies.has(_from):
		_from = want
		_to = want
		_blend = 1.0
	_blend = minf(1.0, _blend + delta * 0.6)
	for slot in [["a", _from], ["b", _to]]:
		var s: Dictionary = _skies[slot[1]]
		var gain: float = SKY_LEVEL[slot[1]] / maxf(0.001, s.mean)
		if slot[1] == "day" or slot[1] == "clear":
			gain *= lerpf(1.0, 0.45, storm)
		sky_mat.set_shader_parameter("pano_" + slot[0], s.tex)
		# Turn the photograph so its sun sits on the real compass bearing.
		sky_mat.set_shader_parameter("turn_" + slot[0], (s.u - 0.5) - wrapf(bearing / TAU, -0.5, 0.5))
		sky_mat.set_shader_parameter("gain_" + slot[0], gain)
	sky_mat.set_shader_parameter("blend", _blend)
	var share := smoothstep(0.07, 0.24, el)
	sky_mat.set_shader_parameter("photo", share)
	var a: Dictionary = _skies[_from]
	var b: Dictionary = _skies[_to]
	var ha: Color = Color(a.horizon[0], a.horizon[1], a.horizon[2]) * (SKY_LEVEL[_from] / maxf(0.001, a.mean))
	var hb: Color = Color(b.horizon[0], b.horizon[1], b.horizon[2]) * (SKY_LEVEL[_to] / maxf(0.001, b.mean))
	env.fog_light_color = env.fog_light_color.lerp(ha.lerp(hb, _blend).linear_to_srgb(), share)

# Solar elevation and azimuth (radians) for a place and Unix time.
static func solar(lon: float, lat: float, unix: float) -> Vector2:
	var day := fposmod(unix / 86400.0, 365.2425)
	var decl := deg_to_rad(-23.44) * cos(TAU / 365.2425 * (day + 10.0))
	var hour := deg_to_rad(fposmod(unix / 3600.0 + lon / 15.0, 24.0) * 15.0 - 180.0)
	var phi := deg_to_rad(lat)
	var el := asin(sin(phi) * sin(decl) + cos(phi) * cos(decl) * cos(hour))
	var az := atan2(sin(hour), cos(hour) * sin(phi) - tan(decl) * cos(phi)) + PI
	return Vector2(el, az)

func update(delta: float, sim_delta: float, lon: float, lat: float, unix: float, sea: Sea, cam: Camera3D, far: float) -> void:
	_next -= sim_delta if sim_delta < delta * 20.0 else delta * 20.0
	if _next <= 0.0:
		_next = randf_range(900.0, 2400.0)
		state = clampi(state + (1 if randf() < 0.45 else -1), 0, 3)
	var s: Array = STATES[state]
	cover = move_toward(cover, s[1], delta * 0.03)
	sea.scale_now = move_toward(sea.scale_now, s[2], delta * 0.08)
	var p := solar(lon, lat, unix)
	elevation = p.x
	# North is -Z, east is +X.
	var dir := Vector3(sin(p.y) * cos(p.x), sin(p.x), -cos(p.y) * cos(p.x))
	daylight = smoothstep(-0.12, 0.2, dir.y)
	var dusk := (1.0 - smoothstep(0.0, 0.4, absf(dir.y))) * smoothstep(-0.2, 0.0, dir.y)
	var storm := smoothstep(0.55, 0.95, cover)
	var light_dir := dir
	if dir.y < -0.07:
		light_dir = Vector3(-dir.x, absf(dir.y) * 0.7 + 0.25, -dir.z).normalized()
		sun.light_color = Color(0.55, 0.68, 0.95)
		sun.light_energy = 0.55 * (1.0 - storm * 0.7)
	elif dir.y < 0.06:
		# Twilight: low, warm glow from where the sun went down.
		light_dir = Vector3(dir.x, 0.12, dir.z).normalized()
		sun.light_color = Color(1.0, 0.58, 0.36)
		sun.light_energy = 0.6 * (1.0 - storm * 0.7)
	else:
		sun.light_color = Color(1.0, 0.55, 0.28).lerp(Color(1.0, 0.95, 0.86), smoothstep(0.03, 0.4, dir.y))
		sun.light_energy = smoothstep(0.0, 0.25, dir.y) * 1.5 * (1.0 - storm * 0.85) + 0.1
	sun.basis = Basis.looking_at(-light_dir, Vector3.UP if absf(light_dir.y) < 0.99 else Vector3.FORWARD)
	env.ambient_light_energy = lerpf(1.6, 0.95, daylight) + storm * 0.3
	# After dark the sky alone is too weak to show the ship, so add a moonlit fill.
	env.ambient_light_color = Color(0.2, 0.27, 0.42)
	env.ambient_light_sky_contribution = lerpf(0.3, 1.0, daylight)
	var horizon := Color(0.07, 0.1, 0.16).lerp(Color(0.55, 0.67, 0.78), daylight)
	horizon = horizon.lerp(Color(0.85, 0.5, 0.28), dusk * 0.6).lerp(Color(0.22, 0.25, 0.29) * (0.1 + daylight), storm * 0.8)
	env.fog_light_color = horizon
	if not _skies.is_empty():
		_photo_sky(delta, p.y, p.x, storm)
	env.fog_depth_end = lerpf(far, 3500.0, storm)
	env.tonemap_exposure = lerpf(1.7, 0.92, daylight)
	_sky_timer -= delta
	if _sky_timer <= 0.0 or _sun_dir.distance_to(dir) > 0.04:
		_sky_timer = 2.0
		_sun_dir = dir
		sky_mat.set_shader_parameter("sun_dir", dir)
		sky_mat.set_shader_parameter("cover", cover)
		sky_mat.set_shader_parameter("drift", fposmod(sea.time * 0.0006, 1.0))
	rain.emitting = state == 3
	rain.global_position = cam.global_position + Vector3(0, 18, 0)
