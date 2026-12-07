extends Node3D
# Creates and connects every system.

var world: World
var bus: Bus
var rig: CameraRig
var audio: BusAudio
var hud: Hud
var sun: DirectionalLight3D
var env := Environment.new()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().quit_on_go_back = false
	_lighting()
	var game := Node3D.new()
	game.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(game)
	world = World.new()
	game.add_child(world)
	bus = Bus.new()
	game.add_child(bus)
	bus.reset_to(10.0)
	rig = CameraRig.new()
	rig.bus = bus
	game.add_child(rig)
	rig.snap()
	audio = BusAudio.new()
	audio.bus = bus
	game.add_child(audio)
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Hud.new()
	hud.bus = bus
	hud.rig = rig
	layer.add_child(hud)
	hud.action.connect(_on_action)
	bus.message.connect(hud.toast)
	bus.crashed.connect(func(_v): hud.toast("crash"))

	var cfg := ConfigFile.new()
	if cfg.load("user://settings.cfg") == OK:
		hud.lang = cfg.get_value("s", "lang", "bn")
		hud.arrows = cfg.get_value("s", "arrows", false)
		hud.quality = cfg.get_value("s", "quality", 1)
	_apply_quality()
	_show("start")
	if "--smoke" in OS.get_cmdline_user_args():
		var smoke: Node = load("res://scripts/smoke.gd").new()
		smoke.main = self
		add_child(smoke)

func _lighting() -> void:
	var sky := Sky.new()
	var path := "res://assets/dl/sky.hdr"
	if ResourceLoader.exists(path):
		var pano := PanoramaSkyMaterial.new()
		pano.panorama = load(path)
		sky.sky_material = pano
	else:
		sky.sky_material = ProceduralSkyMaterial.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.9
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.95
	env.tonemap_white = 6.0
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = Color(0.68, 0.76, 0.82)
	env.fog_depth_begin = 90.0
	env.fog_depth_end = 750.0
	env.fog_sky_affect = 0.15
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	sun = DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-42), deg_to_rad(35), 0)
	sun.light_color = Color(1.0, 0.93, 0.8)
	sun.light_energy = 1.35
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 90.0
	add_child(sun)

func _apply_quality() -> void:
	var q := hud.quality
	var vp := get_viewport()
	vp.scaling_3d_scale = [0.65, 0.85, 1.0][q]
	vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][q]
	sun.shadow_enabled = q > 0
	sun.directional_shadow_max_distance = [40.0, 80.0, 140.0][q]
	env.glow_enabled = q > 0
	env.glow_intensity = 0.5
	env.glow_hdr_threshold = 1.1
	env.fog_depth_end = [420.0, 650.0, 850.0][q]
	rig.cam.far = env.fog_depth_end + 50.0
	rig.mirrors_allowed = q > 0
	Engine.max_fps = 30 if q == 0 else 60

func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("s", "lang", hud.lang)
	cfg.set_value("s", "arrows", hud.arrows)
	cfg.set_value("s", "quality", hud.quality)
	cfg.save("user://settings.cfg")

func _show(screen: String) -> void:
	hud.screen = screen
	hud.release_all()
	bus.in_gas = false
	bus.in_brake = false
	audio.horn_on = false
	get_tree().paused = screen != "drive"

func _on_action(id: String) -> void:
	audio.play("tick")
	match id:
		"start":
			_show("drive")
			hud.toast("start_hint")
		"resume": _show("drive")
		"pause": _show("pause")
		"menu":
			bus.reset_to(10.0)
			hud.trip = 0.0
			rig.snap()
			_show("start")
		"quit": get_tree().quit()
		"reset":
			bus.reset_to(clampf(bus.global_position.z, 10.0, Road.END - 30.0))
			rig.snap()
			_show("drive")
		"language": hud.lang = "en" if hud.lang == "bn" else "bn"
		"steering": hud.arrows = not hud.arrows
		"quality":
			hud.quality = (hud.quality + 1) % 3
			_apply_quality()
		"camera": rig.next()
		"il": bus.toggle_indicator(-1)
		"ir": bus.toggle_indicator(1)
		"hazard": bus.toggle_indicator(2)
		"lights": bus.headlights = not bus.headlights
		"cabin": bus.cabin = not bus.cabin
		"door": bus.toggle_door()
		"hand": bus.toggle_handbrake()
		"gr": bus.select(-1)
		"gn": bus.select(0)
		"gd": bus.select(1)
	if id in ["language", "steering", "quality"]:
		_save()

func _notification(what: int) -> void:
	# Android back button and app switching pause the game.
	if what == NOTIFICATION_WM_GO_BACK_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		if hud and hud.screen == "drive":
			_show("pause")

func _process(delta: float) -> void:
	if hud.screen != "drive" or "--smoke" in OS.get_cmdline_user_args():
		return
	bus.in_gas = hud.held("gas") or Input.is_key_pressed(KEY_W)
	bus.in_brake = hud.held("brake") or Input.is_key_pressed(KEY_S)
	bus.in_steer = hud.steer_value()
	if Input.is_key_pressed(KEY_A):
		bus.in_steer = -1.0
	if Input.is_key_pressed(KEY_D):
		bus.in_steer = 1.0
	audio.horn_on = hud.held("horn")
	world.update_for(bus, delta)
	if world.refuelling(bus):
		bus.fuel = minf(Bus.TANK, bus.fuel + 8.0 * delta)
		hud.toast("refuel")
	if world.arrived(bus):
		hud.toast("arrived")
	else:
		hud.trip += delta
