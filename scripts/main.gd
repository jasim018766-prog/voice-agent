extends Node3D
# Creates every system and runs the voyage.

var career := Career.new()
var sea: Sea
var weather: Weather
var coast: Coast
var ship: Ship
var traffic: Traffic
var rig: CameraRig
var audio: SeaAudio
var hud: Hud
var harbors: Array[Harbor] = []
var voyage := {}
var preview: Route
var time_index := 0
var depth := 200.0
var assisting := false
var testing := false
var _clock_extra := 0.0
var _save_timer := 0.0
var _crash_wait := 0.0

func _ready() -> void:
	get_tree().quit_on_go_back = false
	testing = "--smoke" in OS.get_cmdline_user_args()
	Geo.load_data()
	if not testing:
		career.load_save()
	weather = Weather.new()
	add_child(weather)
	sea = Sea.new()
	add_child(sea)
	coast = Coast.new()
	add_child(coast)
	ship = Ship.new()
	add_child(ship)
	ship.setup("container")
	ship.message.connect(func(k): hud.toast(k))
	traffic = Traffic.new()
	add_child(traffic)
	rig = CameraRig.new()
	rig.ship = ship
	add_child(rig)
	audio = SeaAudio.new()
	add_child(audio)
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = Hud.new()
	hud.main = self
	layer.add_child(hud)
	hud.action.connect(_on_action)
	var cfg := ConfigFile.new()
	if not testing and cfg.load("user://settings.cfg") == OK:
		hud.lang = cfg.get_value("s", "lang", "bn")
		hud.quality = cfg.get_value("s", "quality", 1)
		hud.sound = cfg.get_value("s", "sound", true)
	_apply_settings()
	if career.voyage.is_empty():
		_moor_at_home()
	else:
		_load_voyage(career.voyage)
	show_screen("menu")
	if testing:
		var smoke: Node = load("res://scripts/smoke.gd").new()
		smoke.main = self
		add_child(smoke)

func unix_time() -> float:
	return Time.get_unix_time_from_system() + _clock_extra

func _apply_settings() -> void:
	var q := hud.quality
	var vp := get_viewport()
	vp.scaling_3d_scale = [0.6, 0.8, 1.0][q]
	vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][q]
	weather.sun.shadow_enabled = q > 0
	weather.sun.directional_shadow_max_distance = [250.0, 420.0, 650.0][q]
	weather.env.glow_enabled = q > 0
	sea.build([128, 192, 256][q])
	Engine.max_fps = 30 if q == 0 else 60
	AudioServer.set_bus_mute(0, not hud.sound)

func _save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("s", "lang", hud.lang)
	cfg.set_value("s", "quality", hud.quality)
	cfg.set_value("s", "sound", hud.sound)
	cfg.save("user://settings.cfg")

func show_screen(screen: String) -> void:
	hud.screen = screen
	hud.release_all()
	ship.thruster = 0.0
	audio.horn_on = false
	rig.menu_orbit = screen in ["menu", "arrived"]

# ---------- voyages ----------

func _set_harbors(list: Array) -> void:
	for h in harbors:
		h.queue_free()
	harbors.clear()
	coast.keep_clear = []
	for item in list:
		var h := Harbor.new()
		add_child(h)
		h.setup(Geo.port(item[0]), item[1], item[2])
		harbors.append(h)
		coast.keep_clear.append([h.lon, h.lat])

# Ship lying at the current port, used behind the menu.
func _moor_at_home() -> void:
	var port := Geo.port(career.port)
	var other := "singapore" if career.port != "singapore" else "colombo"
	var r := Geo.route(career.port, other)
	var bear: float = r.sample(0.0)[2]
	voyage = {"from": career.port, "to": other}
	ship.route = r
	ship.lon = port.lon
	ship.lat = port.lat
	ship.heading = bear
	ship.progress = 0.0
	ship.speed = 0.0
	ship.power = 0.0
	ship.order = 3
	ship.autopilot = false
	_set_harbors([[career.port, bear, -1.0]])
	coast.route = r
	coast.invalidate()
	traffic.clear()

func start_voyage(offer: Dictionary) -> void:
	var r := Geo.route(career.port, offer.to)
	var port := Geo.port(career.port)
	career.voyage = {"from": career.port, "to": offer.to, "cargo": offer.cargo, "kind": offer.kind, "pay": offer.pay,
		"lon": port.lon, "lat": port.lat, "heading": r.sample(0.0)[2], "progress": 0.0, "fuel": 1.0, "damage": 0.0, "clock": _clock_extra}
	_load_voyage(career.voyage)
	career.save()
	show_screen("sail")
	hud.toast("hint")
	hud.toast_time = 9.0

func _load_voyage(v: Dictionary) -> void:
	voyage = v
	ship.setup(v.kind)
	ship.route = Geo.route(v.from, v.to)
	ship.lon = v.lon
	ship.lat = v.lat
	ship.heading = v.heading
	ship.progress = v.progress
	ship.cross_track = 0.0
	ship.fuel = v.fuel
	ship.damage = v.damage
	ship.speed = 0.0
	ship.power = 0.0
	ship.turn = 0.0
	ship.order = 3
	ship.rudder = 0.0
	ship.rudder_order = 0.0
	ship.autopilot = false
	ship.anchor = false
	_clock_extra = v.clock
	time_index = 0
	assisting = false
	rig.view = CameraRig.View.CHASE
	rig.yaw = -0.55
	rig.pitch = 0.22
	rig.zoom_factor = 1.0
	var r := ship.route
	_set_harbors([[v.from, r.sample(0.0)[2], -1.0], [v.to, r.sample(r.length - 1.0)[2], 1.0]])
	coast.route = r
	coast.invalidate()
	traffic.clear()
	sea.trail.clear()

func store_voyage() -> void:
	if career.voyage.is_empty():
		return
	career.voyage.merge({"lon": ship.lon, "lat": ship.lat, "heading": ship.heading, "progress": ship.progress,
		"fuel": ship.fuel, "damage": ship.damage, "clock": _clock_extra}, true)
	if not testing:
		career.save()

func destination() -> Harbor:
	return harbors[-1]

func to_berth() -> float:
	var p := Geo.port(voyage.to)
	return Geo.distance(ship.lon, ship.lat, p.lon, p.lat)

func can_assist() -> bool:
	return not assisting and not career.voyage.is_empty() and to_berth() < 2600.0 and ship.remaining() < 4000.0

func _arrive(manual: bool) -> void:
	var fuel_cost := int((1.0 - ship.fuel) * 90000.0)
	var repair := int(ship.damage * 400.0)
	var lines: Array = [["freight", int(voyage.pay)], ["bunker", -fuel_cost], ["repair", -repair]]
	lines.append(["bonus", 2500] if manual else ["tug", -1500])
	var total := 0
	for l in lines:
		total += l[1]
	lines.append(["total", total])
	hud.summary = lines
	career.money += total
	career.port = voyage.to
	career.trips += 1
	career.voyage = {}
	if not testing:
		career.save()
	ship.speed = 0.0
	ship.power = 0.0
	ship.order = 3
	ship.autopilot = false
	assisting = false
	time_index = 0
	audio.play("bell")
	show_screen("arrived")

# ---------- controls ----------

func turn_wheel(degrees: float) -> void:
	if ship.autopilot:
		ship.autopilot = false
	ship.rudder_order = clampf(ship.rudder_order + degrees, -35.0, 35.0)

func max_time_index() -> int:
	if ship.autopilot and ship.on_rail and ship.remaining() > 6000.0:
		return Hud.SCALES.size() - 1
	return 2

func _open_office() -> void:
	hud.offers = career.offers()
	hud.selected = 0
	preview = Geo.route(career.port, hud.offers[0].to)
	show_screen("office")

func _on_action(id: String) -> void:
	audio.play("tick")
	if id.begins_with("order:"):
		ship.order = int(id.substr(6))
		if ship.order < 3:
			ship.autopilot = false
		if ship.order != 3:
			ship.anchor = false
		audio.play("bell")
		return
	if id.begins_with("offer:"):
		hud.selected = int(id.substr(6))
		preview = Geo.route(career.port, hud.offers[hud.selected].to)
		return
	if id.begins_with("port:"):
		if hud.screen == "office" and id.substr(5) != career.port:
			career.port = id.substr(5)
			_moor_at_home()
			_open_office()
		return
	match id:
		"office": _open_office()
		"castoff": start_voyage(hud.offers[hud.selected])
		"continue": show_screen("sail")
		"back": show_screen("menu")
		"pause":
			store_voyage()
			show_screen("pause")
		"resume": show_screen("sail")
		"menu":
			store_voyage()
			show_screen("menu")
		"abandon":
			career.money -= 5000
			career.voyage = {}
			career.save()
			_moor_at_home()
			show_screen("menu")
		"quit": get_tree().quit()
		"ok":
			_moor_at_home()
			_open_office()
		"chart":
			hud.chart_lon = ship.lon
			hud.chart_lat = clampf(ship.lat, -60.0, 70.0)
			hud.chart_span = 40.0
			show_screen("chart")
		"close": show_screen("sail")
		"zin": hud.chart_span = maxf(8.0, hud.chart_span / 1.6)
		"zout": hud.chart_span = minf(360.0, hud.chart_span * 1.6)
		"camera": rig.next()
		"range": hud.range_index = (hud.range_index + 1) % Hud.RANGES.size()
		"slower": time_index = maxi(0, time_index - 1)
		"faster":
			if time_index >= max_time_index():
				hud.toast("slow_time")
			else:
				time_index += 1
		"ap": ship.toggle_autopilot()
		"anchor": ship.toggle_anchor()
		"navl": ship.lights = not ship.lights
		"search": ship.spot = not ship.spot
		"mid":
			turn_wheel(-ship.rudder_order)
		"assist":
			assisting = true
			ship.autopilot = false
			time_index = 0
			hud.toast("docking")
		"language": hud.lang = "en" if hud.lang == "bn" else "bn"
		"quality":
			hud.quality = (hud.quality + 1) % 3
			_apply_settings()
		"sound":
			hud.sound = not hud.sound
			_apply_settings()
	if id in ["language", "quality", "sound"] and not testing:
		_save_settings()

func _notification(what: int) -> void:
	# Android back button and app switching.
	if what == NOTIFICATION_WM_GO_BACK_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		if not hud:
			return
		if hud.screen == "sail":
			store_voyage()
			show_screen("pause")
		elif hud.screen == "chart":
			show_screen("sail")
		elif hud.screen == "office":
			show_screen("menu")

# ---------- simulation ----------

func _crash(key: String, amount: float) -> void:
	if _crash_wait > 0.0:
		return
	_crash_wait = 2.0
	ship.damage = minf(95.0, ship.damage + amount)
	hud.toast(key)
	audio.play("bell")

func _assist(delta: float) -> void:
	var p := Geo.port(voyage.to)
	var o := Geo.offset(ship.lon, ship.lat, p.lon, p.lat)
	var d := o.length()
	var h := destination().heading
	if d < 4.0 and absf(angle_difference(ship.heading, h)) < 0.03:
		_arrive(false)
		return
	var v := clampf(d / 14.0, 1.0, 40.0)
	var step := o.limit_length(v * delta)
	ship.lat -= step.z / Geo.M_LAT
	ship.lon += step.x / (Geo.M_LON * cos(deg_to_rad(ship.lat)))
	ship.last_moved = Vector2(step.x, step.z)
	ship.speed = minf(v, 6.0)
	ship.heading = rotate_toward(ship.heading, h, delta * 0.2)
	ship.turn = 0.0

func _sail(delta: float) -> float:
	var scale: int = Hud.SCALES[time_index]
	var sim := delta * scale
	_clock_extra += sim - delta
	if assisting:
		_assist(delta)
		return delta
	ship.thruster = (1.0 if hud.held("tr") else 0.0) - (1.0 if hud.held("tl") else 0.0)
	audio.horn_on = hud.held("horn")
	var moved := Vector2.ZERO
	var left := sim
	while left > 0.0001:
		var dt := minf(left, 4.0 if ship.on_rail else 0.25)
		left -= dt
		var was := [ship.lon, ship.lat, ship.heading]
		ship.step(dt)
		moved += ship.last_moved
		if ship.on_rail:
			continue
		var f := ship.forward()
		var tip := Vector3(f.x, 0, f.y) * ship.model.length * 0.48 * (1.0 if ship.speed >= 0.0 else -1.0)
		var quay := false
		for h in harbors:
			h.position = Geo.offset(ship.lon, ship.lat, h.lon, h.lat)
			quay = quay or h.hits(ship.heading, ship.model.length / 2.0, ship.model.beam / 2.0)
		var ground := coast.is_land(ship.lon, ship.lat, tip) and not coast.is_land(ship.lon, ship.lat, Vector3.ZERO)
		if quay or ground:
			var hard := absf(ship.speed)
			ship.lon = was[0]
			ship.lat = was[1]
			ship.heading = was[2]
			ship.speed = -ship.speed * 0.25
			ship.turn = 0.0
			if hard > 0.7:
				_crash("quay" if quay else "ground", hard * 4.0)
				ship.order = 3
			break
	ship.last_moved = moved
	if time_index > max_time_index():
		time_index = max_time_index()
	if ship.fuel <= 0.0:
		hud.toast("nofuel")
	var d := to_berth()
	if d < 90.0 and absf(ship.speed) < 1.0 and ship.remaining() < 3000.0:
		var e := absf(angle_difference(ship.heading, destination().heading))
		if e < 0.45 or e > PI - 0.45:
			_arrive(true)
	return sim

func _process(delta: float) -> void:
	delta = minf(delta, 0.1)
	var screen := hud.screen
	if screen == "pause" or screen == "chart":
		return
	_crash_wait -= delta
	var sim := delta
	if screen == "sail":
		sim = _sail(delta)
		_save_timer += delta
		if _save_timer > 15.0:
			_save_timer = 0.0
			store_voyage()
	var scale: float = sim / maxf(delta, 0.0001)
	var night := weather.elevation < 0.03
	coast.update(ship.lon, ship.lat)
	# At very high time compression the terrain cannot keep up; hide it.
	if scale > 100.0:
		coast.visible = false
		sea.trail.clear()
	for h in harbors:
		h.update(delta, ship.lon, ship.lat, night)
		h.show_berth(screen == "sail" and h == harbors[-1] and harbors.size() > 1)
	var f := ship.forward()
	var moved := ship.last_moved if screen == "sail" else Vector2.ZERO
	if scale > 10.0:
		moved = f * ship.speed * delta * 10.0
	sea.advance(delta, moved, f, ship.speed, ship.model.length / 2.0, ship.model.beam / 2.0, weather.daylight)
	ship.ride(delta, sea)
	ship.model.update(delta, ship.power, night, ship.lights and night, ship.spot)
	if traffic.update(delta, sim, ship, coast, sea, night, scale > 10.0 or screen != "sail") and screen == "sail":
		_crash("collide", 12.0)
		ship.speed *= -0.3
		ship.order = 3
		ship.autopilot = false
	rig.update(delta)
	weather.update(delta, sim, ship.lon, ship.lat, unix_time(), sea, rig.cam, 24000.0)
	audio.update(ship.power, ship.speed, sea.scale_now, rig.view == CameraRig.View.BRIDGE)
	if Engine.get_process_frames() % 20 == 0:
		depth = coast.depth(ship.lon, ship.lat)
		for h in harbors:
			depth = minf(depth, 14.0 + h.position.length() / 40.0)
