class_name Bus
extends Node3D
# A Dhaka city bus with an arcade driving model (flat roads, drives on the left, driver sits on the right).

const BUS_LEN := 10.4
const BUS_WID := 2.5
const WHEELBASE := 5.6
const MAX_V := 20.0
const MAX_REV := 5.0

var world: World
var speed := 0.0
var yaw := 0.0
var t_steer := 0.0        # touch / autopilot inputs
var t_gas := 0.0
var t_brk := 0.0
var reverse := false
var steer_angle := 0.0
var body: Node3D
var _steer_nodes: Array[Node3D] = []
var _spin_nodes: Array[Node3D] = []
var _roll := 0.0
var _pitch := 0.0
var _last_speed := 0.0
var lights: Array[Light3D] = []

func _ready() -> void:
	_build()

func forward() -> Vector3:
	return Vector3(-sin(yaw), 0.0, -cos(yaw))

func pos2() -> Vector2:
	return Vector2(position.x, position.z)

func set_pose(p: Vector3, y: float) -> void:
	position = p
	yaw = y
	rotation.y = y
	speed = 0.0
	_roll = 0.0
	_pitch = 0.0
	_last_speed = 0.0

func _physics_process(dt: float) -> void:
	var key_steer := 0.0
	var key_gas := 0.0
	var key_brk := 0.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		key_steer -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		key_steer += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		key_gas = 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_SPACE):
		key_brk = 1.0
	var steer_in := clampf(t_steer + key_steer, -1.0, 1.0)
	var gas := maxf(t_gas, key_gas)
	var brk := maxf(t_brk, key_brk)

	var dirf := -1.0 if reverse else 1.0
	var accel := 0.0
	if gas > 0.0:
		var lim := MAX_REV if reverse else MAX_V
		accel += gas * 4.0 * clampf(1.0 - absf(speed) / lim, 0.0, 1.0) * dirf
	if brk > 0.0:
		var b := brk * 9.5
		if absf(speed) < b * dt:
			speed = 0.0
		else:
			speed -= signf(speed) * b * dt
	accel -= speed * 0.045 + signf(speed) * 0.22
	speed += accel * dt
	if gas <= 0.0 and brk <= 0.0 and absf(speed) < 0.15:
		speed = 0.0

	var target_angle := steer_in * 0.5 * (1.0 - clampf(absf(speed) / 24.0, 0.0, 0.6))
	steer_angle = lerpf(steer_angle, target_angle, clampf(8.0 * dt, 0.0, 1.0))
	var yaw_rate := speed / WHEELBASE * tan(steer_angle)
	yaw -= yaw_rate * dt
	rotation.y = yaw

	var np := position + forward() * speed * dt
	if _hits(np):
		if OS.get_cmdline_user_args().has("--smoke") and absf(speed) > 0.5:
			print("HIT at %.1f,%.1f yaw=%.2f speed=%.1f" % [position.x, position.z, yaw, speed])
		speed = -speed * 0.25
	else:
		position = np

	# body motion and wheels
	var acc_vis := (speed - _last_speed) / maxf(dt, 0.0001)
	_last_speed = speed
	_roll = lerpf(_roll, clampf(yaw_rate * speed * 0.004, -0.07, 0.07), clampf(5.0 * dt, 0.0, 1.0))
	_pitch = lerpf(_pitch, clampf(-acc_vis * 0.006, -0.05, 0.05), clampf(5.0 * dt, 0.0, 1.0))
	if body:
		body.rotation = Vector3(_pitch, 0.0, _roll)
	for n in _spin_nodes:
		n.rotation.x += speed * dt / 0.55
	for n in _steer_nodes:
		n.rotation.y = -steer_angle

func _hits(np: Vector3) -> bool:
	if world == null:
		return false
	var b := Basis(Vector3.UP, yaw)
	for lx in [-1.15, 1.15]:
		for lz in [-BUS_LEN * 0.5, 0.0, BUS_LEN * 0.5]:
			var p: Vector3 = np + b * Vector3(lx, 0.0, lz)
			if world.blocked(Vector2(p.x, p.z)):
				return true
	return false

# --- model ---------------------------------------------------------------------------------

func _build() -> void:
	body = Node3D.new()
	add_child(body)
	var red := Lib.mat(Color(0.78, 0.17, 0.10), 0.45, 0.15)
	var cream := Lib.mat(Color(0.93, 0.87, 0.70), 0.5, 0.05)
	var green := Lib.mat(Color(0.05, 0.42, 0.25), 0.5, 0.1)
	var dark := Lib.mat(Color(0.05, 0.05, 0.06), 0.7)
	var glass := Lib.glass()
	var chrome := Lib.mat(Color(0.75, 0.75, 0.78), 0.25, 0.9)
	var rubber := Lib.mat(Color(0.04, 0.04, 0.045), 0.9)
	var hl := Lib.glow(Color(1.0, 0.95, 0.75), 2.5)
	var tl := Lib.glow(Color(0.9, 0.05, 0.03), 1.5)
	var h := 0.75   # ground clearance of the floor
	var w := BUS_WID
	var l := BUS_LEN
	# lower body (red), waist stripe (cream), upper body (green roofline)
	Lib.box(body, Vector3(w, 1.05, l), Vector3(0, h + 0.52, 0), red)
	Lib.box(body, Vector3(w + 0.02, 0.22, l + 0.02), Vector3(0, h + 1.16, 0), cream)
	Lib.box(body, Vector3(w, 1.05, l), Vector3(0, h + 1.9, 0), red)
	Lib.box(body, Vector3(w - 0.1, 0.12, l - 0.1), Vector3(0, h + 2.48, 0), cream)
	Lib.box(body, Vector3(w - 0.4, 0.14, l - 1.4), Vector3(0, h + 2.6, 0.2), green)
	# side window bands (both sides), pillars
	for sx in [-1.0, 1.0]:
		Lib.box(body, Vector3(0.04, 0.78, l - 1.5), Vector3(sx * (w * 0.5 + 0.02), h + 1.88, 0.3), glass)
		for i in 8:
			var z := -l * 0.5 + 1.9 + i * 1.12
			Lib.box(body, Vector3(0.06, 0.8, 0.09), Vector3(sx * (w * 0.5 + 0.03), h + 1.88, z), red)
	# door on the left side (passengers board from the left), near the front
	Lib.box(body, Vector3(0.05, 1.9, 1.15), Vector3(-(w * 0.5 + 0.03), h + 1.05, -l * 0.5 + 1.3), Lib.mat(Color(0.08, 0.30, 0.20), 0.4, 0.1))
	# front: windscreen, destination board, bumper, lights, wipers
	Lib.box(body, Vector3(w - 0.25, 1.25, 0.06), Vector3(0, h + 1.85, -l * 0.5 - 0.02), glass)
	Lib.box(body, Vector3(w - 0.9, 0.3, 0.07), Vector3(0, h + 2.45, -l * 0.5 - 0.04), Lib.mat(Color(0.02, 0.02, 0.02), 0.6))
	var board := Label3D.new()
	board.text = "ফার্মগেট - শাহবাগ"
	board.font = Lib.font()
	board.font_size = 56
	board.pixel_size = 0.0036
	board.modulate = Color(1.0, 0.75, 0.1)
	board.outline_size = 0
	board.position = Vector3(0, h + 2.45, -l * 0.5 - 0.085)
	board.rotation.y = PI
	board.double_sided = false
	body.add_child(board)
	Lib.box(body, Vector3(w + 0.1, 0.32, 0.28), Vector3(0, h + 0.18, -l * 0.5 - 0.1), chrome)
	Lib.box(body, Vector3(w + 0.1, 0.32, 0.28), Vector3(0, h + 0.18, l * 0.5 + 0.1), chrome)
	for sx in [-1.0, 1.0]:
		Lib.box(body, Vector3(0.38, 0.22, 0.06), Vector3(sx * (w * 0.5 - 0.3), h + 0.62, -l * 0.5 - 0.03), hl)
		Lib.box(body, Vector3(0.3, 0.2, 0.06), Vector3(sx * (w * 0.5 - 0.28), h + 0.7, l * 0.5 + 0.03), tl)
		# mirrors
		Lib.box(body, Vector3(0.05, 0.05, 0.5), Vector3(sx * (w * 0.5 + 0.28), h + 1.9, -l * 0.5 + 0.55), dark)
		Lib.box(body, Vector3(0.1, 0.42, 0.22), Vector3(sx * (w * 0.5 + 0.5), h + 1.78, -l * 0.5 + 0.5), dark)
	# rear window and a luggage grid on the roof
	Lib.box(body, Vector3(w - 0.5, 0.6, 0.06), Vector3(0, h + 1.9, l * 0.5 + 0.02), glass)
	for i in 5:
		Lib.box(body, Vector3(w - 0.7, 0.04, 0.05), Vector3(0, h + 2.72, -3.0 + i * 1.6), dark)
	# driver's cabin (right-hand drive): dashboard and steering wheel
	Lib.box(body, Vector3(1.6, 0.45, 0.6), Vector3(0.0, h + 1.0, -l * 0.5 + 0.45), dark)
	var sw := Lib.cyl(body, 0.2, 0.03, Vector3(0.62, h + 1.38, -l * 0.5 + 0.95), dark, false, 12)
	sw.rotation.x = deg_to_rad(65)
	# wheels: front axle steers
	var axle_z := [-l * 0.5 + 1.55, l * 0.5 - 2.0]
	for az in axle_z:
		for sx in [-1.0, 1.0]:
			var steer := Node3D.new()
			steer.position = Vector3(sx * (w * 0.5 - 0.05), 0.55, az)
			body.get_parent().add_child(steer)
			if az == axle_z[0]:
				_steer_nodes.append(steer)
			var spin := Node3D.new()
			steer.add_child(spin)
			_spin_nodes.append(spin)
			Lib.cyl(spin, 0.55, 0.34, Vector3.ZERO, rubber, true, 18)
			Lib.cyl(spin, 0.27, 0.36, Vector3.ZERO, chrome, true, 12)
			# a rim marker so the spin is visible
			Lib.box(spin, Vector3(0.37, 0.08, 0.5), Vector3.ZERO, dark)
	# shadow-ish underside so the bus does not float
	Lib.box(body, Vector3(w - 0.2, 0.3, l - 0.6), Vector3(0, h + 0.05, 0), dark)
	# headlight beams (cheap)
	var sl := SpotLight3D.new()
	sl.position = Vector3(0, h + 0.7, -l * 0.5 - 0.2)
	sl.rotation.x = deg_to_rad(-6)
	sl.spot_range = 45.0
	sl.spot_angle = 38.0
	sl.light_energy = 0.0
	sl.shadow_enabled = false
	body.add_child(sl)
	lights.append(sl)
