extends Node
# CI test: drives the bus, prints physics numbers and saves screenshots to ci_out/.

var main: Node

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_run()

func _wait(seconds: float) -> void:
	for i in int(seconds * 60):
		await get_tree().physics_frame

func _shot(name: String) -> void:
	for i in 6:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_jpg("res://ci_out/%s.jpg" % name, 0.88)
	print("shot ", name)

func _report(tag: String) -> void:
	var b: Bus = main.bus
	print("%s: speed=%.1f km/h gear=%d pos=%s up=%.3f damage=%.0f" % [tag, b.speed_kmh(), b.gear, b.global_position, b.global_basis.y.y, b.damage])

func _drive(seconds: float) -> void:
	var b: Bus = main.bus
	for i in int(seconds * 60):
		# Follow the left lane.
		var z := b.global_position.z + 14.0
		var to := b.to_local(Road.point(z, 1.9))
		b.in_steer = clampf(-atan2(to.x, to.z) * 4.0, -1.0, 1.0)
		await get_tree().physics_frame

func _run() -> void:
	var b: Bus = main.bus
	var rig: CameraRig = main.rig
	main.hud.quality = 2
	main._apply_quality()
	await _shot("00_menu")
	main._show("drive")
	b.reset_to(70.0)
	rig.snap()
	await _wait(3.0)
	_report("at rest")
	await _shot("01_start")
	b.toggle_handbrake()
	b.in_gas = true
	for i in 4:
		await _drive(5.0)
		_report("accelerating %ds" % ((i + 1) * 5))
	await _shot("02_driving")
	b.in_gas = false
	b.in_brake = true
	var from := b.global_position.z
	await _drive(7.0)
	_report("after braking, distance %.0f m" % (b.global_position.z - from))
	b.in_brake = false
	b.in_steer = 0.0
	b.reset_to(255.0)
	rig.snap()
	await _wait(2.0)
	for i in 5:
		rig.next()
		if rig.view == CameraRig.View.COCKPIT:
			b.headlights = true
		await _wait(0.5)
		await _shot("1%d_view_%s" % [i, CameraRig.NAMES[rig.view]])
	rig.next()
	for place in [["20_toll", 425.0], ["21_village", 760.0], ["22_bridge", 1540.0], ["23_bazar", 2190.0], ["24_fuel", 2420.0]]:
		b.reset_to(place[1])
		rig.snap()
		await _wait(2.0)
		_report(place[0])
		await _shot(place[0])
	b.reset_to(900.0)
	b.toggle_door()
	rig.next()
	rig.next()
	rig.next()
	await _wait(2.0)
	await _shot("30_side_door")
	print("draw calls=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	print("SMOKE DONE")
	get_tree().quit()
