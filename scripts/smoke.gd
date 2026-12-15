extends Node
# CI test: drives the real route with a tiny autopilot, checks the world and saves screenshots to ci_out/.

var main: Node
var failures := 0

func _ready() -> void:
	_run()

func _wait(seconds: float, draw := false) -> void:
	get_viewport().disable_3d = not draw
	var t := 0.0
	while t < seconds:
		await get_tree().process_frame
		t += get_process_delta_time()

func _shot(name: String) -> void:
	get_viewport().disable_3d = false
	for i in 6:
		await get_tree().process_frame
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg("res://ci_out/%s.jpg" % name, 0.9)
	print("shot ", name)

func _check(ok: bool, what: String) -> void:
	print("PASS " if ok else "FAIL ", what)
	if not ok:
		failures += 1

func _drive(seconds: float) -> void:
	var bus: Bus = main.bus
	var w: World = main.world
	var t := 0.0
	while t < seconds:
		var s: float = w.nearest_s(bus.pos2())
		var look: Array = w.sample(s + 14.0)
		var target: Vector2 = look[0]
		var to := target - bus.pos2()
		var f := Vector2(bus.forward().x, bus.forward().z)
		var err := f.angle_to(to)
		bus.t_steer = clampf(err * 1.8, -1.0, 1.0)
		bus.t_gas = 1.0 if bus.speed < 8.0 else 0.0
		bus.t_brk = 0.0
		await get_tree().process_frame
		t += get_process_delta_time()
		if int(t * 4.0) % 20 == 0 and int((t - get_process_delta_time()) * 4.0) % 20 != 0:
			for c in main.traffic._cars:
				var nd: Node3D = c["node"]
				if nd.visible and nd.global_position.distance_to(bus.position) < 16.0:
					print("  near kind=%d rad=%.1f ghost=%.1f wait=%.1f stuck=%.1f speed=%.1f base=%.1f pos=%s bus=%s" % [c["kind"], c["rad"], c["ghost"], c["wait"], c["stuck"], c["speed"], c["base"], nd.position, bus.position])
			print("t=%.0f speed=%.1f s=%.0f err=%.2f steer=%.2f" % [t, bus.speed, s, err, bus.t_steer])
	bus.t_steer = 0.0
	bus.t_gas = 0.0

func _run() -> void:
	var m := main
	_check(m.world != null and m.world.roads.size() > 100, "roads loaded: %d" % m.world.roads.size())
	_check(m.world.building_count > 100, "buildings loaded: %d" % m.world.building_count)
	_check(m.world.route_len > 3000.0, "route length %.0f m" % m.world.route_len)
	_check(m.world.stops.size() == 4, "four stops")
	get_viewport().disable_3d = true
	await _wait(1.0)
	await _shot("00_start")
	m.cockpit = true
	await _wait(0.5, true)
	await _shot("01_cockpit")
	m.cockpit = false
	var p0: Vector2 = m.bus.pos2()
	await _drive(40.0)
	var moved: float = m.bus.pos2().distance_to(p0)
	_check(moved > 150.0, "autopilot moved %.0f m along the road" % moved)
	m.snap_camera()
	await _wait(0.3, true)
	await _shot("02_driving")
	for s in [700.0, 1800.0, 2900.0, 4200.0]:
		if s < m.world.route_len - 50.0:
			m.place_bus(s)
			m.snap_camera()
			await _wait(1.0, true)
			await _shot("03_route_%d" % int(s))
	# boarding at the first stop
	m.place_bus(m.world.stops[1]["s"] - 5.0)
	await _wait(2.5)
	_check(m.money > 0, "boarding at a stop earns money (%d)" % m.money)
	print("SMOKE DONE failures=%d" % failures)
	get_tree().quit()
