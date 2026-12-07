class_name BusModel
extends Node3D
# Original coach design built as curved surfaces. +Z front, +X left, -X right.

const EYE := Vector3(-0.65, 2.4, 3.95)

var head := Lib.lamp(Color(1.0, 0.94, 0.8))
var tail := Lib.lamp(Color(1.0, 0.03, 0.02))
var reverse := Lib.lamp(Color.WHITE)
var left := Lib.lamp(Color(1.0, 0.5, 0.0))
var right := Lib.lamp(Color(1.0, 0.5, 0.0))
var strip := Lib.lamp(Color(0.9, 0.95, 1.0))
var beams: Array[SpotLight3D] = []
var cabin_light: OmniLight3D
var door: Node3D
var steering_wheel: Node3D
var speed_needle: Node3D
var rpm_needle: Node3D

var green := Lib.paint(Color(0.0, 0.3, 0.19))
var red := Lib.paint(Color(0.7, 0.02, 0.05))
var white := Lib.paint(Color(0.88, 0.88, 0.85))
var black := Lib.mat(Color(0.025, 0.025, 0.03), 0.45)
var chrome := Lib.mat(Color(0.8, 0.8, 0.82), 0.15, 0.95)

func _ready() -> void:
	_body()
	_lamps()
	_interior()

# Extrudes a side profile of [x, y] points from z0 to z1.
func _extrude(profile: Array, z0: float, z1: float, m: Material, out_x: float) -> void:
	var st := Lib.begin()
	for i in profile.size() - 1:
		var a: Vector2 = profile[i]
		var b: Vector2 = profile[i + 1]
		var out := Vector3(out_x, 0.3, 0)
		Lib.quad(st, Vector3(a.x, a.y, z0), Vector3(b.x, b.y, z0), Vector3(b.x, b.y, z1), Vector3(a.x, a.y, z1), out)
	Lib.node(self, Lib.finish(st), m, Vector3.ZERO)

# Bowed front or rear panel between two heights; z leans back by `rake` at the top.
func _bow(z: float, dir: float, y0: float, y1: float, rake: float, m: Material, bulge := 0.22) -> void:
	var st := Lib.begin()
	const N := 14
	for i in N:
		var xa := -1.25 + 2.5 * i / N
		var xb := -1.25 + 2.5 * (i + 1) / N
		var za := z + dir * bulge * (1.0 - pow(absf(xa) / 1.25, 4.0))
		var zb := z + dir * bulge * (1.0 - pow(absf(xb) / 1.25, 4.0))
		Lib.quad(st, Vector3(xa, y0, za), Vector3(xb, y0, zb), Vector3(xb, y1, zb - dir * rake), Vector3(xa, y1, za - dir * rake), Vector3(0, 0, dir))
	Lib.node(self, Lib.finish(st), m, Vector3.ZERO)

func _body() -> void:
	for s in [-1.0, 1.0]:
		var skirt := [Vector2(s * 1.19, 0.62), Vector2(s * 1.255, 0.85), Vector2(s * 1.27, 1.3)]
		var waist := [Vector2(s * 1.27, 1.3), Vector2(s * 1.265, 1.6)]
		var upper := [Vector2(s * 1.265, 1.6), Vector2(s * 1.25, 1.88)]
		# Left side (s = +1) leaves a gap for the door between z 3.7 and 4.9.
		var spans := [[-5.4, 3.7], [4.9, 5.4]] if s > 0 else [[-5.4, 5.4]]
		for span in spans:
			_extrude(skirt, span[0], span[1], green, s)
			_extrude(waist, span[0], span[1], red, s)
			_extrude(upper, span[0], span[1], white, s)
		# Tinted side windows and pillars.
		var glass_end := 3.7 if s > 0 else 5.4
		_extrude([Vector2(s * 1.245, 1.88), Vector2(s * 1.2, 3.02)], -5.4, glass_end, Lib.glass(0.28), s)
		var z := -5.4
		while z < glass_end + 0.1:
			Lib.box(self, Vector3(s * 1.225, 2.45, minf(z, glass_end)), Vector3(0.05, 1.18, 0.09), black, Vector3(0, 0, s * 0.04))
			z += 1.52
		Lib.box(self, Vector3(s * 1.24, 1.89, (glass_end - 5.4) / 2), Vector3(0.05, 0.04, glass_end + 5.4), chrome)
		# Wheel arches.
		for wz in [3.2, -2.8]:
			for i in 9:
				var a := PI * i / 8.0
				Lib.box(self, Vector3(s * 1.275, 0.55 + sin(a) * 0.66, wz + cos(a) * 0.66), Vector3(0.04, 0.09, 0.28), black, Vector3(a - PI / 2, 0, 0))
	# Rounded roof.
	_extrude([Vector2(-1.2, 3.02), Vector2(-1.14, 3.22), Vector2(-0.95, 3.35), Vector2(-0.5, 3.42), Vector2(0, 3.44),
		Vector2(0.5, 3.42), Vector2(0.95, 3.35), Vector2(1.14, 3.22), Vector2(1.2, 3.02)], -5.45, 5.4, white, 0.0)
	Lib.box(self, Vector3(0, 3.52, -1.0), Vector3(1.7, 0.2, 3.4), white)
	Lib.box(self, Vector3(0, 0.92, 0), Vector3(2.44, 0.1, 10.8), black)
	# Front.
	_bow(5.38, 1, 0.62, 1.3, 0.0, green)
	_bow(5.38, 1, 1.3, 1.6, 0.0, red)
	_bow(5.38, 1, 1.6, 1.85, 0.03, white)
	_bow(5.35, 1, 1.85, 3.0, 0.2, Lib.glass(0.14))
	_bow(5.15, 1, 3.0, 3.3, 0.12, black)
	_bow(5.4, 1, 0.62, 0.9, 0.0, black, 0.26)
	for s in [-1.22, 0.0, 1.22]:
		Lib.box(self, Vector3(s, 2.43, 5.26 + (0.22 if s == 0.0 else 0.0)), Vector3(0.05, 1.2, 0.05), black, Vector3(-0.17, 0, 0))
	# Rear.
	_bow(-5.38, -1, 0.62, 1.6, 0.0, green, 0.12)
	_bow(-5.38, -1, 1.6, 2.2, 0.0, white, 0.12)
	_bow(-5.38, -1, 2.2, 3.0, 0.05, Lib.glass(0.55), 0.12)
	_bow(-5.33, -1, 3.0, 3.3, 0.1, white, 0.12)
	Lib.label(self, "সোনার বাংলা এক্সপ্রেস", Vector3(1.285, 1.12, -0.2), 0.34, Color.WHITE, PI / 2)
	Lib.label(self, "সোনার বাংলা এক্সপ্রেস", Vector3(-1.285, 1.12, -0.2), 0.34, Color.WHITE, -PI / 2)
	Lib.label(self, "ঢাকা - চট্টগ্রাম", Vector3(0, 3.14, 5.37), 0.2, Color(1.0, 0.75, 0.1), 0.0)
	Lib.label(self, "ঢাকা মেট্রো-ব ১১-২০২৬", Vector3(0, 1.05, 5.62), 0.13, Color.WHITE, 0.0)
	# Door (left side).
	door = Node3D.new()
	door.position = Vector3(1.245, 0, 4.3)
	add_child(door)
	Lib.box(door, Vector3(0, 1.28, 0), Vector3(0.05, 1.2, 1.18), red)
	Lib.box(door, Vector3(-0.01, 2.45, 0), Vector3(0.02, 1.12, 1.14), Lib.glass(0.28))
	for z in [-0.58, 0.0, 0.58]:
		Lib.box(door, Vector3(0, 2.45, z), Vector3(0.05, 1.16, 0.05), black)
	# Mirrors.
	for s in [-1.0, 1.0]:
		Lib.box(self, Vector3(s * 1.38, 2.55, 5.45), Vector3(0.36, 0.04, 0.04), black)
		Lib.box(self, Vector3(s * 1.54, 2.28, 5.5), Vector3(0.28, 0.52, 0.12), black)

func _lamps() -> void:
	for i in 2:
		var s := 1.0 if i == 0 else -1.0     # 0 = left
		var side := left if i == 0 else right
		Lib.box(self, Vector3(s * 0.82, 1.1, 5.55), Vector3(0.4, 0.17, 0.06), head, Vector3(0, s * 0.18, 0))
		Lib.box(self, Vector3(s * 1.1, 1.1, 5.46), Vector3(0.16, 0.15, 0.06), side, Vector3(0, s * 0.55, 0))
		Lib.box(self, Vector3(s * 1.08, 1.55, -5.45), Vector3(0.18, 0.16, 0.05), side)
		Lib.box(self, Vector3(s * 1.285, 1.18, 2.2), Vector3(0.03, 0.07, 0.18), side)
		Lib.box(self, Vector3(s * 1.08, 1.28, -5.45), Vector3(0.18, 0.3, 0.05), tail)
		Lib.box(self, Vector3(s * 0.8, 1.2, -5.5), Vector3(0.18, 0.12, 0.05), reverse)
		var beam := SpotLight3D.new()
		beam.position = Vector3(s * 0.82, 1.1, 5.7)
		beam.rotation = Vector3(-0.1, PI, 0)
		beam.spot_range = 55.0
		beam.spot_angle = 30.0
		beam.light_energy = 6.0
		beam.light_color = Color(1.0, 0.93, 0.78)
		beam.visible = false
		add_child(beam)
		beams.append(beam)

func _seat(p: Vector3, cloth: Material) -> void:
	Lib.box(self, p + Vector3(0, 0.35, 0), Vector3(0.43, 0.14, 0.45), cloth)
	Lib.box(self, p + Vector3(0, 0.8, -0.23), Vector3(0.43, 0.8, 0.1), cloth, Vector3(-0.1, 0, 0))
	Lib.box(self, p + Vector3(0, 1.24, -0.28), Vector3(0.28, 0.2, 0.12), cloth, Vector3(-0.1, 0, 0))

func _interior() -> void:
	var dash := Lib.mat(Color(0.055, 0.055, 0.065), 0.55)
	var cloth := Lib.mat(Color(0.06, 0.1, 0.28), 0.95)
	Lib.box(self, Vector3(0, 1.62, 5.0), Vector3(2.35, 0.42, 0.55), dash)
	Lib.box(self, Vector3(-0.65, 1.88, 5.0), Vector3(0.75, 0.16, 0.2), dash)
	_seat(Vector3(-0.65, 0.97, 3.8), cloth)
	var z := 2.6
	while z > -5.0:
		for x in [-0.92, -0.45, 0.45, 0.92]:
			_seat(Vector3(x, 0.97, z), cloth)
		z -= 0.98
	Lib.box(self, Vector3(0, 3.3, -0.5), Vector3(0.14, 0.03, 8), strip)
	cabin_light = OmniLight3D.new()
	cabin_light.position = Vector3(0, 3.0, 0)
	cabin_light.omni_range = 7.0
	cabin_light.light_energy = 1.5
	cabin_light.visible = false
	add_child(cabin_light)

	var column := Node3D.new()
	column.position = Vector3(-0.65, 1.84, 4.5)
	column.rotation.x = 0.6
	add_child(column)
	steering_wheel = Node3D.new()
	column.add_child(steering_wheel)
	var rim := TorusMesh.new()
	rim.inner_radius = 0.22
	rim.outer_radius = 0.265
	Lib.node(steering_wheel, rim, black, Vector3.ZERO, Vector3(PI / 2, 0, 0))
	Lib.box(steering_wheel, Vector3.ZERO, Vector3(0.45, 0.04, 0.025), chrome)
	Lib.box(steering_wheel, Vector3(0, -0.11, 0), Vector3(0.04, 0.23, 0.025), chrome)
	# Seen by the driver, screen-right is -X.
	speed_needle = _gauge(Vector3(-0.49, 2.0, 4.78), "km/h", "0", "60", "120")
	rpm_needle = _gauge(Vector3(-0.81, 2.0, 4.78), "x100", "0", "15", "30")

func _gauge(p: Vector3, unit: String, lo: String, mid: String, hi: String) -> Node3D:
	Lib.node(self, Lib.cyl_mesh(0.135, 0.02, 32), Lib.mat(Color(0.005, 0.005, 0.008), 0.3), p, Vector3(PI / 2, 0, 0))
	var face := p + Vector3(0, 0, -0.016)
	for entry in [[lo, Vector3(0.08, -0.05, 0)], [mid, Vector3(0, 0.09, 0)], [hi, Vector3(-0.08, -0.05, 0)], [unit, Vector3(0, -0.095, 0)]]:
		Lib.label(self, entry[0], face + entry[1], 0.035, Color.WHITE, PI)
	var pivot := Node3D.new()
	pivot.position = face + Vector3(0, 0, -0.004)
	add_child(pivot)
	Lib.box(pivot, Vector3(0, 0.05, 0), Vector3(0.009, 0.1, 0.004), Lib.mat(Color(1.0, 0.1, 0.05), 0.4))
	return pivot

# Builds the visible tyre and rim as children of a physics wheel.
func wheel(w: VehicleWheel3D, is_left: bool) -> void:
	var rubber := Lib.mat(Color(0.018, 0.018, 0.02), 0.9)
	var side := 1.0 if is_left else -1.0
	var tyre := TorusMesh.new()
	tyre.inner_radius = 0.27
	tyre.outer_radius = Bus.RADIUS
	tyre.rings = 36
	tyre.ring_segments = 14
	var t := Lib.node(w, tyre, rubber, Vector3.ZERO, Vector3(0, 0, PI / 2))
	t.scale = Vector3(1, 2.4, 1)
	Lib.node(w, Lib.cyl_mesh(0.31, 0.2, 28), chrome, Vector3(side * 0.02, 0, 0), Vector3(0, 0, PI / 2))
	Lib.node(w, Lib.cyl_mesh(0.11, 0.1, 16), chrome, Vector3(side * 0.13, 0, 0), Vector3(0, 0, PI / 2))
	for i in 8:
		var a := i * TAU / 8
		Lib.node(w, Lib.cyl_mesh(0.035, 0.03, 8), black, Vector3(side * 0.125, cos(a) * 0.2, sin(a) * 0.2), Vector3(0, 0, PI / 2))

func update(bus: Bus, door_amount: float) -> void:
	head.emission_energy_multiplier = 4.0 if bus.headlights else 0.0
	for b in beams:
		b.visible = bus.headlights
	var braking := bus.brake_level > 0.05
	tail.emission_energy_multiplier = 3.5 if braking else (0.8 if bus.headlights else 0.0)
	reverse.emission_energy_multiplier = 2.0 if bus.selector < 0 else 0.0
	left.emission_energy_multiplier = 4.0 if bus.blink and (bus.indicator == -1 or bus.indicator == 2) else 0.0
	right.emission_energy_multiplier = 4.0 if bus.blink and (bus.indicator == 1 or bus.indicator == 2) else 0.0
	strip.emission_energy_multiplier = 1.5 if bus.cabin else 0.0
	cabin_light.visible = bus.cabin
	door.position = Vector3(1.245 + 0.17 * clampf(door_amount * 3, 0, 1), 0, 4.3 - 1.15 * clampf((door_amount - 0.33) * 1.5, 0, 1))
	steering_wheel.rotation.z = bus.steer * 7.8
	# Viewed from behind (looking +Z), a positive Z rotation turns clockwise.
	speed_needle.rotation.z = lerpf(-2.27, 2.27, clampf(bus.speed_kmh() / 120.0, 0, 1))
	rpm_needle.rotation.z = lerpf(-2.27, 2.27, clampf(bus.rpm / 3000.0, 0, 1))
