extends Node
# CI test: plays through the screens, checks the voyage logic and saves screenshots to ci_out/.

var main: Node
var failures := 0

func _ready() -> void:
	_run()

# Game time passes with drawing switched off, so the test is quick on a software GPU.
func _wait(seconds: float) -> void:
	get_viewport().disable_3d = true
	var t := 0.0
	var start := Time.get_ticks_msec()
	var frames := 0
	while t < seconds:
		frames += 1
		await get_tree().process_frame
		t += get_process_delta_time()
	if seconds > 5.0:
		print("waited %.0f s: %d frames, %d ms" % [seconds, frames, Time.get_ticks_msec() - start])

func _settle() -> void:
	await _wait(0.3)
	var n := 0
	while main.coast.busy() and n < 3000:
		n += 1
		OS.delay_msec(10)
		await get_tree().process_frame
	await _wait(0.4)

func _shot(name: String) -> void:
	get_viewport().disable_3d = false
	for i in 16:  # let the sky reflection catch up
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("res://ci_out/%s.jpg" % name, 0.9)
	print("shot ", name)

func _check(ok: bool, what: String) -> void:
	print("PASS " if ok else "FAIL ", what)
	if not ok:
		failures += 1

# Sets the clock so the ship's local solar time is the given hour.
func _local_hour(hour: float) -> void:
	var now := Time.get_unix_time_from_system()
	var local := fposmod(now / 3600.0 + main.ship.lon / 15.0, 24.0)
	main._clock_extra = (hour - local) * 3600.0

func _place(s: float) -> void:
	var p: Array = main.ship.route.sample(s)
	main.ship.lon = p[0]
	main.ship.lat = p[1]
	main.ship.heading = p[2]
	main.ship.progress = s
	main.ship.cross_track = 0.0
	main.coast.invalidate()
	main.traffic.clear()
	main.sea.trail.clear()

func _run() -> void:
	var m := main
	var ship: Ship = m.ship
	m.hud.quality = 2
	m._apply_settings()
	_local_hour(15.5)
	await _settle()
	_local_hour(15.5)
	await _wait(1.0)
	await _shot("00_menu")
	var mid := get_viewport().get_texture().get_image()
	var sky_pixel := mid.get_pixel(mid.get_width() - 40, 30).get_luminance()
	_check(sky_pixel > 0.15 and sky_pixel < 0.97, "daytime sky is neither black nor burnt out (%.2f)" % sky_pixel)
	m._on_action("office")
	await _wait(0.5)
	_check(m.hud.offers.size() == 5, "five cargo offers")
	await _shot("01_office")
	m.start_voyage({"to": "singapore", "cargo": "garments", "kind": "container", "pay": 150000})
	_local_hour(9.0)
	await _settle()
	await _shot("02_moored")
	m._on_action("order:7")
	await _wait(25.0)
	print("after 25 s full ahead: %.1f kn, %.0f m from berth, damage %.0f" % [ship.knots(), ship.progress, ship.damage])
	_check(ship.knots() > 5.0 and ship.damage == 0.0, "ship leaves the berth undamaged")
	# The quay is to starboard, so swing to port, away from it.
	m.turn_wheel(-20.0)
	var before := ship.heading
	await _wait(10.0)
	_check(angle_difference(before, ship.heading) < -0.03, "port wheel turns to port")
	await _shot("03_turning")
	m.turn_wheel(-ship.rudder_order)
	_place(30000.0)
	ship.speed = 10.0
	ship.power = 1.0
	_local_hour(16.0)
	m._on_action("ap")
	await _settle()
	await _wait(12.0)
	_check(ship.autopilot and ship.on_rail, "autopilot locks on the lane")
	m.traffic.spawn(ship, m.coast, 700.0, ship.heading + 0.45, ship.heading + PI)
	await _wait(1.0)
	await _shot("04_open_sea")
	for i in 4:
		m.rig.next()
		await _wait(1.5)
		await _shot("1%d_view_%s" % [i, CameraRig.NAMES[m.rig.view]])
	m.rig.next()
	_local_hour(18.0)
	await _wait(2.5)
	await _shot("20_sunset")
	_local_hour(23.0)
	ship.spot = true
	await _wait(2.5)
	await _shot("21_night")
	ship.spot = false
	_local_hour(12.0)
	m.weather.state = 3
	m.weather.cover = 0.95
	m.sea.scale_now = 2.5
	await _wait(3.0)
	await _shot("22_storm")
	m.weather.state = 1
	m.weather.cover = 0.42
	m.sea.scale_now = 1.0
	for i in 5:
		m._on_action("faster")
	var s0 := ship.progress
	await _wait(10.0)
	var run := (ship.progress - s0) / Geo.NM
	print("10 s at x%d: %.1f NM, cross track %.0f m" % [Hud.SCALES[m.time_index], run, ship.cross_track])
	_check(m.time_index == 5 and run > 40.0, "time compression covers distance")
	m.time_index = 0
	m._on_action("chart")
	await _wait(0.5)
	await _shot("23_chart")
	m._on_action("close")
	# Approach and docking.
	_place(ship.route.length - 2300.0)
	ship.speed = 4.0
	ship.order = 4
	_local_hour(17.0)
	await _settle()
	await _shot("30_approach")
	_check(m.can_assist(), "pilot tug offered near port")
	m._on_action("assist")
	await _wait(14.0)
	await _shot("31_docking")
	var n := 0
	get_viewport().disable_3d = true
	while m.hud.screen == "sail" and n < 4000:
		n += 1
		await get_tree().process_frame
	await _wait(1.0)
	_check(m.hud.screen == "arrived" and m.career.port == "singapore", "voyage completes and pays")
	await _shot("32_arrived")
	# Coastline and canal in other parts of the world, other vessel types.
	m.career.port = "jeddah"
	m.start_voyage({"to": "piraeus", "cargo": "crude", "kind": "tanker", "pay": 90000})
	var r: Route = ship.route
	var suez := 0.0
	var d := 0.0
	while d < r.length:
		if r.sample(d)[1] > 30.3:
			suez = d
			break
		d += 500.0
	_place(suez)
	_local_hour(10.0)
	m.hud.lang = "en"
	m.rig.view = CameraRig.View.DRONE
	m.rig.zoom_factor = 2.2
	await _settle()
	await _shot("40_suez_tanker")
	m.career.voyage = {}
	m.career.port = "hongkong"
	m.start_voyage({"to": "busan", "cargo": "ore", "kind": "bulk", "pay": 90000})
	_place(2500.0)
	_local_hour(15.0)
	m.rig.view = CameraRig.View.CHASE
	m.rig.yaw = 2.2
	m.rig.zoom_factor = 1.4
	await _settle()
	await _shot("41_hongkong_bulk")
	await _controls()
	print("draw calls=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	print("SMOKE DONE failures=", failures)
	get_tree().quit(0 if failures == 0 else 1)

func _touch(pos: Vector2, pressed: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.position = pos
	e.pressed = pressed
	get_viewport().push_input(e, true)

func _tap(pos: Vector2) -> void:
	_touch(pos, true)
	await get_tree().process_frame
	_touch(pos, false)
	await get_tree().process_frame

# Real touch events on the console, then manual docking, grounding and saving.
func _controls() -> void:
	var m := main
	var ship: Ship = m.ship
	var hud: Hud = m.hud
	get_viewport().disable_3d = true
	m.career.voyage = {}
	m.career.port = "chattogram"
	m.start_voyage({"to": "colombo", "cargo": "tea", "kind": "container", "pay": 50000})
	await _wait(0.5)
	var tele := hud._tele_rect()
	await _tap(tele.position + Vector2(100, 46 + 29))
	_check(ship.order == 7, "touching the telegraph orders full ahead")
	await _tap(tele.position + Vector2(100, 46 + 4 * 58 + 29))
	_check(ship.order == 3, "touching the telegraph orders stop")
	var c := hud._wheel_centre()
	_touch(c + Vector2(0, -110), true)
	var drag := InputEventScreenDrag.new()
	drag.position = c + Vector2(110, 0)
	get_viewport().push_input(drag, true)
	_touch(c + Vector2(110, 0), false)
	_check(absf(ship.rudder_order - 15.0) < 1.0, "turning the wheel a quarter gives 15 degrees of rudder")
	await _tap(hud._buttons["mid"].get_center())
	_check(ship.rudder_order == 0.0, "midships button centres the rudder")
	for id in ["navl", "search", "anchor"]:
		var was: bool = [ship.lights, ship.spot, ship.anchor][["navl", "search", "anchor"].find(id)]
		await _tap(hud._buttons[id].get_center())
		_check([ship.lights, ship.spot, ship.anchor][["navl", "search", "anchor"].find(id)] != was, "switch " + id)
	m.store_voyage()
	m.career.save()
	var again := Career.new()
	again.load_save()
	_check(again.voyage.get("to", "") == "colombo", "voyage survives saving and loading")
	# Run into the coast.
	_place(ship.route.length * 0.5)
	var port := Geo.port("chattogram")
	ship.lon = 91.80
	ship.lat = 22.20
	m.coast.invalidate()
	await _settle()
	get_viewport().disable_3d = true
	ship.heading = PI / 2.0
	ship.anchor = false
	ship.speed = 8.0
	ship.power = 1.0
	ship.order = 7
	var n := 0
	while ship.damage == 0.0 and n < 6000:
		n += 1
		await get_tree().process_frame
	_check(ship.damage > 0.0, "running into the coast damages the hull (at %.3f E)" % ship.lon)
	# Come to rest on the berth by hand.
	var dest := Geo.port("colombo")
	_place(ship.route.length - 40.0)
	ship.lon = dest.lon
	ship.lat = dest.lat
	ship.heading = m.destination().heading
	ship.speed = 0.3
	ship.power = 0.0
	ship.order = 3
	await _wait(1.0)
	_check(m.hud.screen == "arrived" and m.hud.summary[3][0] == "bonus", "stopping on the berth by hand earns the bonus")
	DirAccess.remove_absolute(Career.PATH)
