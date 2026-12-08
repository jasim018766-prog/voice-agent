class_name CameraRig
extends Node3D

enum View { CHASE, BRIDGE, BOW, SIDE, DRONE }
const NAMES := ["chase", "bridge", "bow", "side", "drone"]

var ship: Ship
var cam := Camera3D.new()
var view := View.CHASE
var yaw := -0.55
var pitch := 0.22
var zoom_factor := 1.0
var menu_orbit := false

func _ready() -> void:
	cam.near = 0.8
	cam.far = 28000.0
	cam.fov = 52.0
	add_child(cam)
	cam.make_current()

func next() -> void:
	view = (view + 1) % NAMES.size() as View
	yaw = -0.55 if view == View.CHASE else 0.0
	pitch = 0.22 if view == View.CHASE else 0.0
	zoom_factor = 1.0

func look(drag: Vector2) -> void:
	yaw -= drag.x * 0.005
	pitch = clampf(pitch + drag.y * 0.003, -0.3, 1.2)

func zoom(pixels: float) -> void:
	zoom_factor = clampf(zoom_factor * (1.0 - pixels * 0.002), 0.45, 2.8)

func update(delta: float) -> void:
	var l := ship.model.length
	var h := -ship.heading
	var flat := Basis(Vector3.UP, h)
	cam.fov = 52.0
	var pos := Vector3.ZERO
	var target := Vector3(0, 14, 0)
	if menu_orbit:
		yaw += delta * 0.035
		pos = flat * (Vector3(sin(yaw - 1.2) * l * 1.05, 42.0, cos(yaw - 1.2) * l * 1.05))
		target = Vector3(0, 12, 0)
	elif view == View.CHASE:
		var d := l * 1.15 * zoom_factor
		var dir := Basis(Vector3.UP, h + yaw) * Vector3(0, sin(pitch + 0.05), cos(pitch + 0.05))
		pos = dir * d + Vector3(0, 12, 0)
		target = flat * Vector3(0, 14, -l * 0.08)
	elif view == View.BRIDGE:
		cam.fov = clampf(66.0 * zoom_factor, 18.0, 80.0)
		var xf := ship.global_transform
		pos = xf * ship.model.eye
		target = pos + xf.basis * (Basis(Vector3.UP, yaw) * Vector3(0, -0.08 - pitch * 0.5, -1.0))
		cam.global_transform = Transform3D(Basis.looking_at(target - pos, xf.basis.y), pos)
		return
	elif view == View.BOW:
		pos = ship.global_transform * Vector3(0, 27.0, -l * 0.5 + 34.0)
		target = pos + flat * (Basis(Vector3.UP, yaw) * Vector3(0, -0.34 - pitch * 0.5, -1.0))
	elif view == View.SIDE:
		pos = flat * Vector3(cos(yaw) * l * 0.8 * zoom_factor, 9.0 + pitch * 90.0, sin(yaw) * l * 0.8 * zoom_factor)
		target = Vector3(0, 11, 0)
	else:
		pos = flat * Vector3(sin(yaw) * 90.0, 420.0 * zoom_factor, cos(yaw) * 90.0 + 130.0)
		target = flat * Vector3(0, 0, -40.0)
	pos.y = maxf(pos.y, 4.0)
	cam.global_transform = Transform3D(Basis.looking_at(target - pos), pos)
