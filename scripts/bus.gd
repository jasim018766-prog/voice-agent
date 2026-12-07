class_name Bus
extends VehicleBody3D
# Heavy coach: gearbox, air-brake lag, speed-sensitive steering, fuel, damage, lamps, door.
# Front is +Z, so +X is the left side (door) and -X the right side (driver).

signal message(key: String)
signal gear_changed
signal brake_released
signal crashed(speed: float)

const MASS := 13000.0
const RADIUS := 0.52
const RATIOS := [6.6, 3.9, 2.4, 1.6, 1.0, 0.78]
const REVERSE := 6.0
const FINAL := 4.3
const TORQUE := 900.0
const TANK := 300.0

# Inputs, written by the HUD (or the test autopilot).
var in_steer := 0.0      # +1 = turn right
var in_gas := false
var in_brake := false

var selector := 1        # -1 reverse, 0 neutral, 1 drive
var gear := 1
var rpm := 600.0
var fuel := 180.0
var damage := 0.0
var handbrake := true
var steer := 0.0
var throttle := 0.0
var brake_level := 0.0
var headlights := false
var cabin := false
var indicator := 0       # -1 left, 1 right, 2 hazard
var blink := false
var door_open := false

var model: BusModel
var wheels: Array[VehicleWheel3D] = []
var _shift := 0.0
var _blink_time := 0.0
var _door := 0.0
var _last_velocity := Vector3.ZERO
var _crash_cooldown := 0.0

func _ready() -> void:
	mass = MASS
	center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, 0.95, 0)
	can_sleep = false
	linear_damp_mode = RigidBody3D.DAMP_MODE_REPLACE
	linear_damp = 0.0
	contact_monitor = true
	max_contacts_reported = 4
	var shape := BoxShape3D.new()
	shape.size = Vector3(2.5, 2.6, 11.0)
	var hull := CollisionShape3D.new()
	hull.shape = shape
	hull.position = Vector3(0, 2.1, 0)
	add_child(hull)
	model = BusModel.new()
	add_child(model)
	for i in 4:
		var w := VehicleWheel3D.new()
		var front := i < 2
		w.position = Vector3(1.08 if i % 2 == 0 else -1.08, 0.62, 3.2 if front else -2.8)
		w.use_as_steering = front
		w.use_as_traction = not front
		w.wheel_radius = RADIUS
		w.wheel_rest_length = 0.2
		w.suspension_travel = 0.18
		w.suspension_stiffness = 28.0
		w.suspension_max_force = 200000.0
		w.damping_compression = 3.0
		w.damping_relaxation = 4.0
		w.wheel_friction_slip = 2.2
		w.wheel_roll_influence = 0.15
		add_child(w)
		model.wheel(w, i % 2 == 0)
		wheels.append(w)

func speed_kmh() -> float:
	return linear_velocity.length() * 3.6

func forward_speed() -> float:
	return linear_velocity.dot(global_basis.z)

func select(s: int) -> void:
	if s == selector:
		return
	if s != 0 and speed_kmh() > 3.0:
		message.emit("stop_first")
		return
	selector = s
	gear = 1
	gear_changed.emit()

func toggle_door() -> void:
	if speed_kmh() > 3.0:
		message.emit("stop_first")
		return
	door_open = not door_open

func toggle_handbrake() -> void:
	handbrake = not handbrake
	brake_released.emit()

func toggle_indicator(side: int) -> void:
	indicator = 0 if indicator == side else side

func reset_to(z: float) -> void:
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	_last_velocity = Vector3.ZERO
	global_transform = Transform3D(Basis(Vector3.UP, Road.yaw(z)), Road.point(z, 1.9, 0.15))
	PhysicsServer3D.body_set_state(get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, global_transform)
	PhysicsServer3D.body_set_state(get_rid(), PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY, Vector3.ZERO)
	PhysicsServer3D.body_set_state(get_rid(), PhysicsServer3D.BODY_STATE_ANGULAR_VELOCITY, Vector3.ZERO)
	damage = 0.0
	handbrake = true
	selector = 1
	gear = 1
	fuel = maxf(fuel, 20.0)
	reset_physics_interpolation()

func _ratio() -> float:
	if selector == 0:
		return 0.0
	return (REVERSE if selector < 0 else RATIOS[gear - 1]) * FINAL

func _physics_process(delta: float) -> void:
	throttle = move_toward(throttle, 1.0 if in_gas else 0.0, delta * (1.8 if in_gas else 4.0))
	var gas := 0.0 if (fuel <= 0.0 or door_open) else throttle
	_shift -= delta

	var wheel_rpm := absf(forward_speed()) / RADIUS * 60.0 / TAU
	var coupled := wheel_rpm * _ratio()
	var free := lerpf(600.0, 2400.0 if selector == 0 else 1300.0, gas)
	rpm = lerpf(rpm, clampf(maxf(coupled, free), 600.0, 2400.0) if fuel > 0.0 else 0.0, minf(1.0, delta * 6.0))

	if selector == 1 and _shift <= 0.0:
		if coupled > 1900.0 and gear < RATIOS.size():
			gear += 1
			_shift = 0.45
			gear_changed.emit()
		elif coupled < 950.0 and gear > 1:
			gear -= 1
			_shift = 0.45
			gear_changed.emit()

	var curve := 1.0
	if rpm < 1100.0:
		curve = lerpf(0.7, 1.0, clampf((rpm - 600.0) / 500.0, 0.0, 1.0))
	elif rpm > 1700.0:
		curve = lerpf(1.0, 0.65, clampf((rpm - 1700.0) / 700.0, 0.0, 1.0))
	var torque := TORQUE * curve * gas * lerpf(1.0, 0.45, damage / 100.0)
	var limited := _shift > 0.0 or coupled >= 2400.0 or speed_kmh() >= 100.0 or (selector < 0 and speed_kmh() > 15.0)
	var force := 0.0 if limited else torque * _ratio() * 0.9 / RADIUS * signf(selector)

	var before := brake_level
	brake_level = move_toward(brake_level, 1.0 if in_brake else 0.0, delta * 2.5)
	if before > 0.4 and brake_level <= 0.4:
		brake_released.emit()

	steer = move_toward(steer, in_steer, delta * (1.1 if absf(in_steer) > 0.01 else 1.6))
	var lock := lerpf(deg_to_rad(40.0), deg_to_rad(8.0), clampf((speed_kmh() - 10.0) / 70.0, 0.0, 1.0))
	steering = -steer * lock

	# VehicleBody3D brake values are impulses per physics tick.
	var service := brake_level * MASS * 4.8 * delta / 4.0
	var hold := MASS * 3.0 * delta / 2.0 if handbrake else 0.0
	var drag := 0.0 if gas > 0.05 else MASS * 0.15 * delta / 4.0
	for i in 4:
		var rear := i >= 2
		var b := service + drag + (hold if rear else 0.0)
		var drive := force / 2.0 if rear and not handbrake and brake_level < 0.05 else 0.0
		wheels[i].engine_force = drive
		wheels[i].brake = 0.0 if drive != 0.0 else b

	apply_central_force(-linear_velocity * linear_velocity.length() * 3.2)

	if fuel > 0.0:
		var kw := torque * rpm * TAU / 60.0 / 1000.0
		fuel = maxf(0.0, fuel - (kw * 220.0 / 840.0 / 3600.0 + 2.0 / 3600.0) * delta)

	# Damage from sudden horizontal velocity change while touching something.
	_crash_cooldown -= delta
	var dv := (linear_velocity - _last_velocity) * Vector3(1, 0, 1)
	if dv.length() > 1.2 and get_contact_count() > 0 and _crash_cooldown <= 0.0:
		_crash_cooldown = 0.6
		damage = minf(100.0, damage + dv.length() * 5.0)
		crashed.emit(dv.length())
	_last_velocity = linear_velocity

func _process(delta: float) -> void:
	if indicator != 0:
		_blink_time += delta
		if _blink_time >= 0.38:
			_blink_time = 0.0
			blink = not blink
	else:
		blink = false
		_blink_time = 0.38
	_door = move_toward(_door, 1.0 if door_open else 0.0, delta * 0.8)
	model.update(self, _door)
