class_name Hud
extends Control
# Everything is drawn in one place: dashboard, steering wheel, pedals, mini-map, messages.

var main: Node
var font: Font
var wheel_angle := 0.0
var _was_steering := false
var _touches := {}
var _wheel_start := 0.0
var _wheel_base := 0.0
var _map_center := Vector2(1e9, 1e9)
var _map_lines: Array = []
var _map_route: PackedVector2Array

func _ready() -> void:
	font = Lib.font()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _u() -> float:
	return size.y / 1080.0

func _wheel_c() -> Vector2:
	var u := _u()
	return Vector2(300.0 * u, size.y - 270.0 * u)

func _wheel_r() -> float:
	return 190.0 * _u()

func _gas_rect() -> Rect2:
	var u := _u()
	return Rect2(size.x - 280.0 * u, size.y - 400.0 * u, 200.0 * u, 320.0 * u)

func _brake_rect() -> Rect2:
	var u := _u()
	return Rect2(size.x - 540.0 * u, size.y - 300.0 * u, 220.0 * u, 220.0 * u)

func _cam_c() -> Vector2:
	return Vector2(size.x - 80.0 * _u(), 260.0 * _u())

func _rev_c() -> Vector2:
	return Vector2(size.x - 80.0 * _u(), 380.0 * _u())

func _role_at(p: Vector2) -> String:
	if p.distance_to(_wheel_c()) < _wheel_r() * 1.35:
		return "wheel"
	if _gas_rect().grow(20.0).has_point(p):
		return "gas"
	if _brake_rect().grow(20.0).has_point(p):
		return "brake"
	if p.distance_to(_cam_c()) < 60.0 * _u():
		return "cam"
	if p.distance_to(_rev_c()) < 60.0 * _u():
		return "rev"
	return ""

func _input(e: InputEvent) -> void:
	var bus: Bus = main.bus
	if e is InputEventScreenTouch:
		if e.pressed:
			var role := _role_at(e.position)
			if role == "":
				return
			_touches[e.index] = role
			match role:
				"wheel":
					_wheel_start = (e.position - _wheel_c()).angle()
					_wheel_base = wheel_angle
				"gas":
					bus.t_gas = 1.0
				"brake":
					bus.t_brk = 1.0
				"cam":
					main.cockpit = not main.cockpit
				"rev":
					bus.reverse = not bus.reverse
		elif _touches.has(e.index):
			match _touches[e.index]:
				"gas":
					bus.t_gas = 0.0
				"brake":
					bus.t_brk = 0.0
			_touches.erase(e.index)
	elif e is InputEventScreenDrag:
		if _touches.get(e.index, "") == "wheel":
			var a: float = (e.position - _wheel_c()).angle()
			wheel_angle = clampf(_wheel_base + angle_difference(_wheel_start, a), -2.4, 2.4)
	elif e is InputEventKey and e.pressed and not e.echo:
		if e.keycode == KEY_C:
			main.cockpit = not main.cockpit
		elif e.keycode == KEY_R:
			bus.reverse = not bus.reverse

func _process(dt: float) -> void:
	var holding := false
	for k in _touches:
		if _touches[k] == "wheel":
			holding = true
	if not holding:
		wheel_angle = move_toward(wheel_angle, 0.0, 5.0 * dt)
	if holding or wheel_angle != 0.0 or _was_steering:
		main.bus.t_steer = clampf(wheel_angle / 1.6, -1.0, 1.0)
	_was_steering = holding or wheel_angle != 0.0
	queue_redraw()

func _text(s: String, p: Vector2, sz: int, col := Color.WHITE, align := HORIZONTAL_ALIGNMENT_LEFT, w := -1.0) -> void:
	draw_string(font, p + Vector2(2, 2), s, align, w, sz, Color(0, 0, 0, 0.55))
	draw_string(font, p, s, align, w, sz, col)

func _draw() -> void:
	if main == null or main.bus == null:
		return
	var u := _u()
	var bus: Bus = main.bus
	# speed
	var kmh := int(round(absf(bus.speed) * 3.6))
	_panel(Rect2(30 * u, 30 * u, 270 * u, 150 * u))
	_text(str(kmh), Vector2(52 * u, 130 * u), int(104 * u), Color.WHITE)
	_text("কিমি/ঘ", Vector2(185 * u, 130 * u), int(34 * u), Color(0.8, 0.85, 0.9))
	_text("R" if bus.reverse else "D", Vector2(52 * u, 168 * u), int(34 * u), Color(1, 0.7, 0.2) if bus.reverse else Color(0.5, 0.9, 0.5))
	# next stop
	var stops: Array = main.world.stops
	_panel(Rect2(size.x * 0.5 - 330 * u, 24 * u, 660 * u, 118 * u))
	if main.finished:
		_text("যাত্রা শেষ! মোট আয় ৳%d" % main.money, Vector2(size.x * 0.5, 96 * u), int(46 * u), Color(1, 0.85, 0.3), HORIZONTAL_ALIGNMENT_CENTER, 640 * u)
	else:
		var st: Dictionary = stops[main.next_stop]
		var rem: float = maxf(0.0, st["s"] - main.progress)
		_text("পরবর্তী স্টপ", Vector2(size.x * 0.5 - 310 * u, 66 * u), int(28 * u), Color(0.75, 0.85, 0.95))
		_text(st["name"], Vector2(size.x * 0.5 - 310 * u, 116 * u), int(50 * u), Color(1, 0.85, 0.3))
		var dtxt := ("%d মি" % int(rem)) if rem < 1000.0 else ("%.1f কিমি" % (rem / 1000.0))
		_text(dtxt, Vector2(size.x * 0.5 + 310 * u, 116 * u), int(46 * u), Color.WHITE, HORIZONTAL_ALIGNMENT_RIGHT, 300 * u)
	# route progress bar
	var bw := 640.0 * u
	var bx := size.x * 0.5 - bw * 0.5
	draw_rect(Rect2(bx, 152 * u, bw, 8 * u), Color(0, 0, 0, 0.5))
	var frac: float = clampf(main.progress / maxf(main.world.route_len, 1.0), 0.0, 1.0)
	draw_rect(Rect2(bx, 152 * u, bw * frac, 8 * u), Color(0.3, 0.8, 0.45))
	for s in stops:
		var sx: float = bx + bw * float(s["s"]) / maxf(main.world.route_len, 1.0)
		draw_circle(Vector2(sx, 156 * u), 7 * u, Color.WHITE)
	# money
	_panel(Rect2(size.x - 330 * u, 30 * u, 300 * u, 150 * u))
	_text("৳ %d" % main.money, Vector2(size.x - 312 * u, 100 * u), int(56 * u), Color(0.5, 0.95, 0.55))
	_text("যাত্রী: %d" % main.passengers, Vector2(size.x - 312 * u, 150 * u), int(36 * u), Color.WHITE)
	# buttons
	_round_button(_cam_c(), 58 * u, "ক্যাম")
	_round_button(_rev_c(), 58 * u, "R/D")
	# pedals
	_pedal(_brake_rect(), "ব্রেক", Color(0.8, 0.2, 0.2), bus.t_brk > 0.0)
	_pedal(_gas_rect(), "গ্যাস", Color(0.25, 0.7, 0.35), bus.t_gas > 0.0)
	_draw_wheel()
	_draw_minimap(u)
	# message
	if main.message_t > 0.0:
		_text(main.message, Vector2(size.x * 0.5, size.y * 0.32), int(52 * u), Color(1, 0.95, 0.6), HORIZONTAL_ALIGNMENT_CENTER, size.x * 0.8)

func _panel(r: Rect2) -> void:
	draw_rect(r, Color(0.04, 0.06, 0.09, 0.55))

func _round_button(c: Vector2, r: float, label: String) -> void:
	draw_circle(c, r, Color(0.04, 0.06, 0.09, 0.6))
	draw_arc(c, r, 0, TAU, 32, Color(1, 1, 1, 0.7), 3.0)
	_text(label, c + Vector2(0, r * 0.2), int(r * 0.6), Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, r * 2.0)

func _pedal(r: Rect2, label: String, col: Color, down: bool) -> void:
	var c := col.darkened(0.35) if down else col
	c.a = 0.85
	draw_rect(r, c)
	draw_rect(r, Color(1, 1, 1, 0.6), false, 3.0)
	for i in 5:
		var y := r.position.y + r.size.y * (0.18 + 0.15 * i)
		draw_line(Vector2(r.position.x + 18, y), Vector2(r.end.x - 18, y), Color(0, 0, 0, 0.35), 4.0)
	_text(label, Vector2(r.position.x + r.size.x * 0.5, r.end.y - 16), int(r.size.x * 0.22), Color.WHITE, HORIZONTAL_ALIGNMENT_CENTER, r.size.x)

func _draw_wheel() -> void:
	var c := _wheel_c()
	var r := _wheel_r()
	draw_circle(c, r * 1.02, Color(0.04, 0.06, 0.09, 0.35))
	draw_set_transform(c, wheel_angle, Vector2.ONE)
	draw_arc(Vector2.ZERO, r * 0.9, 0, TAU, 48, Color(0.1, 0.1, 0.11, 0.95), r * 0.14)
	draw_arc(Vector2.ZERO, r * 0.9, 0, TAU, 48, Color(0.75, 0.75, 0.78, 0.55), 3.0)
	for a in [0.0, TAU / 3.0, TAU * 2.0 / 3.0]:
		var d := Vector2(cos(a + PI / 2.0), sin(a + PI / 2.0))
		draw_line(Vector2.ZERO, d * r * 0.85, Color(0.12, 0.12, 0.13, 0.95), r * 0.09)
	draw_circle(Vector2.ZERO, r * 0.2, Color(0.8, 0.15, 0.1, 0.95))
	draw_rect(Rect2(-r * 0.03, -r * 0.98, r * 0.06, r * 0.14), Color(1, 0.8, 0.2))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_minimap(u: float) -> void:
	var r := 150.0 * u
	var c := Vector2(size.x - 190.0 * u, size.y * 0.5 - 20.0 * u)
	c = Vector2(190.0 * u + 40.0 * u, 360.0 * u)
	var bus: Bus = main.bus
	var bp := bus.pos2()
	if _map_center.distance_to(bp) > 25.0:
		_refresh_map(bp)
	draw_circle(c, r, Color(0.06, 0.08, 0.1, 0.65))
	var f := Vector2(bus.forward().x, bus.forward().z)
	var rt := Vector2(-f.y, f.x)
	var k := r / 220.0
	for line in _map_lines:
		var pl := PackedVector2Array()
		for p in line["p"]:
			var rel: Vector2 = p - bp
			var q := Vector2(rel.dot(rt), -rel.dot(f)) * k
			pl.append(c + q)
		if _in_circle(pl, c, r):
			draw_polyline(pl, Color(0.55, 0.6, 0.65, 0.9), maxf(1.5, line["w"] * k * 0.5))
	var rl := PackedVector2Array()
	for p in _map_route:
		var rel2: Vector2 = p - bp
		rl.append(c + Vector2(rel2.dot(rt), -rel2.dot(f)) * k)
	if rl.size() >= 2 and _in_circle(rl, c, r):
		draw_polyline(rl, Color(0.25, 0.65, 1.0, 0.95), 5.0 * u)
	for s in main.world.stops:
		var rel3: Vector2 = s["pos"] - bp
		var q3 := Vector2(rel3.dot(rt), -rel3.dot(f)) * k
		if q3.length() < r - 8:
			draw_circle(c + q3, 7 * u, Color(1, 0.85, 0.2))
	draw_colored_polygon(PackedVector2Array([c + Vector2(0, -14 * u), c + Vector2(-9 * u, 10 * u), c + Vector2(9 * u, 10 * u)]), Color(1, 0.35, 0.25))
	draw_arc(c, r, 0, TAU, 48, Color(1, 1, 1, 0.8), 3.0)

func _in_circle(pl: PackedVector2Array, c: Vector2, r: float) -> bool:
	for p in pl:
		if p.distance_to(c) < r:
			return true
	return false

func _refresh_map(bp: Vector2) -> void:
	_map_center = bp
	_map_lines = []
	for r in main.world.roads:
		var pts: PackedVector2Array = r["p"]
		var keep := PackedVector2Array()
		for p in pts:
			if p.distance_to(bp) < 330.0:
				keep.append(p)
		if keep.size() >= 2:
			_map_lines.append({"p": keep, "w": r["w"]})
	_map_route = PackedVector2Array()
	for p in main.world.route:
		if p.distance_to(bp) < 330.0:
			_map_route.append(p)
