extends Node3D

var testing := false
var world: World
var bus: Bus
var traffic: Traffic
var hud: Hud
var cam: Camera3D
var sun: DirectionalLight3D
var cockpit := false
var cam_pos := Vector3.ZERO
var progress := 0.0
var next_stop := 1
var money := 0
var passengers := 0
var finished := false
var message := ""
var message_t := 0.0
var _board_t := 0.0
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	testing = "--smoke" in OS.get_cmdline_user_args()
	_rng.randomize()
	_setup_env()
	world = World.new()
	add_child(world)
	if not world.load_data():
		push_error("map data missing")
		print("FAIL map data missing")
		if testing:
			get_tree().quit(1)
		return
	world.build()
	bus = Bus.new()
	bus.world = world
	add_child(bus)
	traffic = Traffic.new()
	traffic.world = world
	traffic.bus = bus
	add_child(traffic)
	cam = Camera3D.new()
	cam.far = 1500.0
	cam.near = 0.15
	cam.fov = 68.0
	add_child(cam)
	cam.current = true
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Hud.new()
	hud.main = self
	layer.add_child(hud)
	_load_money()
	place_bus(0.0)
	traffic.populate()
	snap_camera()
	if testing:
		var smoke: Node = load("res://scripts/smoke.gd").new()
		smoke.main = self
		add_child(smoke)

func _setup_env() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(0.30, 0.50, 0.82)
	sm.sky_horizon_color = Color(0.78, 0.80, 0.82)
	sm.ground_horizon_color = Color(0.70, 0.72, 0.72)
	sm.ground_bottom_color = Color(0.45, 0.47, 0.45)
	sm.sky_curve = 0.12
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.9
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.fog_enabled = true
	env.fog_light_color = Color(0.76, 0.79, 0.80)
	env.fog_density = 0.0011
	env.fog_sky_affect = 0.4
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-48), deg_to_rad(-35), 0.0)
	sun.light_energy = 1.15
	sun.light_color = Color(1.0, 0.95, 0.85)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 140.0
	add_child(sun)

func place_bus(s: float) -> void:
	var smp := world.sample(s)
	var p: Vector2 = smp[0]
	var d: Vector2 = smp[1]
	var left := Vector2(d.y, -d.x)   # to the left of travel (z points south)
	var q := p + left * 1.8
	bus.set_pose(Vector3(q.x, 0.0, q.y), atan2(-d.x, -d.y))
	bus.reverse = false
	progress = s
	world.reset_hint()
	_board_t = 0.0

func snap_camera() -> void:
	cam_pos = bus.position - bus.forward() * 15.0 + Vector3.UP * 6.0

func _load_money() -> void:
	var cf := ConfigFile.new()
	if cf.load("user://save.cfg") == OK:
		money = int(cf.get_value("game", "money", 0))

func _save_money() -> void:
	var cf := ConfigFile.new()
	cf.set_value("game", "money", money)
	cf.save("user://save.cfg")

func restart_route() -> void:
	finished = false
	next_stop = 1
	passengers = 0
	place_bus(0.0)
	snap_camera()

func _process(dt: float) -> void:
	if bus == null or cam == null:
		return
	progress = world.nearest_s(bus.pos2())
	_update_stops(dt)
	message_t = maxf(0.0, message_t - dt)
	_update_camera(dt)

func _say(text: String, seconds := 3.5) -> void:
	message = text
	message_t = seconds

func _update_stops(dt: float) -> void:
	if finished:
		if absf(bus.speed) < 0.5 and Input.is_key_pressed(KEY_ENTER):
			restart_route()
		return
	var st: Dictionary = world.stops[next_stop]
	var d := bus.pos2().distance_to(st["pos"])
	if d < 32.0 and absf(bus.speed) < 1.3:
		_board_t += dt
		if _board_t > 1.6:
			_board_t = 0.0
			var n := _rng.randi_range(4, 14)
			var gain := n * 20
			money += gain
			passengers += n
			_save_money()
			_say("%s: %d জন উঠলেন  +৳%d" % [st["name"], n, gain])
			next_stop += 1
			if next_stop >= world.stops.size():
				finished = true
				_say("যাত্রা শেষ! মোট আয় ৳%d" % money, 6.0)
				get_tree().create_timer(7.0).timeout.connect(restart_route)
	else:
		_board_t = 0.0
		if progress > st["s"] + 70.0:
			_say("স্টপ মিস হয়েছে: %s" % st["name"])
			next_stop += 1
			if next_stop >= world.stops.size():
				finished = true
				get_tree().create_timer(5.0).timeout.connect(restart_route)

func _update_camera(dt: float) -> void:
	var f := bus.forward()
	if cockpit:
		cam.global_transform = bus.global_transform * Transform3D(Basis(), Vector3(0.62, 2.15, -3.9))
		cam.fov = 78.0
	else:
		cam.fov = 68.0
		var target := bus.position - f * 15.0 + Vector3.UP * 6.2
		cam_pos = cam_pos.lerp(target, 1.0 - exp(-5.0 * dt))
		cam.global_position = cam_pos
		cam.look_at(bus.position + f * 9.0 + Vector3.UP * 1.6, Vector3.UP)
