class_name CameraRig
extends Node3D
# Six views plus live side mirrors in the cockpit.

enum View { FOLLOW, COCKPIT, FRONT, SIDE, REAR, FREE }
const NAMES := ["follow", "cockpit", "front", "side", "rear", "free"]

var bus: Bus
var cam := Camera3D.new()
var view := View.FOLLOW
var yaw := 0.0
var pitch := 0.0
var free_pos := Vector3.ZERO
var mirrors_allowed := true
var _mirrors := []       # [viewport, camera, quad, local transform]
var _frame := 0

func _ready() -> void:
	add_child(cam)
	cam.near = 0.12
	cam.far = 900.0
	cam.current = true
	for s in [1.0, -1.0]:
		var vp := SubViewport.new()
		vp.size = Vector2i(192, 340)
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		add_child(vp)
		var mc := Camera3D.new()
		mc.fov = 50.0
		mc.far = 160.0
		vp.add_child(mc)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_texture = vp.get_texture()
		m.uv1_scale = Vector3(-1, 1, 1)       # mirror image
		m.uv1_offset = Vector3(1, 0, 0)
		var q := QuadMesh.new()
		q.size = Vector2(0.24, 0.46)
		var glass := Lib.node(bus, q, m, Vector3(s * 1.54, 2.28, 5.43), Vector3(0, PI, 0))
		var local := Transform3D(Basis(Vector3.UP, s * 0.14), Vector3(s * 1.68, 2.3, 5.4))
		_mirrors.append([vp, mc, glass, local])

func next() -> void:
	view = (view + 1) % 6 as View
	yaw = 0.0
	pitch = 0.0
	if view == View.FREE:
		free_pos = bus.global_transform * Vector3(9, 6, -11)
		var d := bus.global_position - free_pos
		yaw = atan2(d.x, d.z)
		pitch = -0.25
	snap()

func look(delta: Vector2) -> void:
	yaw -= delta.x * 0.004
	pitch = clampf(pitch - delta.y * 0.004, -1.1, 1.0)

func zoom(pixels: float) -> void:
	if view == View.FREE:
		free_pos += -cam.global_basis.z * pixels * 0.05

func snap() -> void:
	_place(1.0)

func _process(delta: float) -> void:
	_place(1.0 - exp(-6.0 * delta))
	var show: bool = view == View.COCKPIT and mirrors_allowed
	_frame += 1
	for i in 2:
		var m: Array = _mirrors[i]
		m[1].global_transform = bus.global_transform * (m[3] as Transform3D)
		if show and _frame % 4 == i * 2:
			m[0].render_target_update_mode = SubViewport.UPDATE_ONCE

func _look_from(from: Vector3, to: Vector3) -> void:
	cam.global_transform = Transform3D(Basis.looking_at(to - from), from)

# Cameras look along -Z; the bus faces +Z.
func _place(blend: float) -> void:
	var b := bus.global_transform
	cam.fov = 70.0 if view == View.COCKPIT else 62.0
	var turned := func(extra: float, down: float) -> Basis:
		return b.basis.orthonormalized() * Basis.from_euler(Vector3(pitch + down, yaw + extra, 0))
	match view:
		View.COCKPIT:
			cam.global_transform = Transform3D(turned.call(PI, -0.1), b * BusModel.EYE)
		View.FRONT:
			cam.global_transform = Transform3D(turned.call(PI, 0.0), b * Vector3(0, 1.8, 6.0))
		View.REAR:
			cam.global_transform = Transform3D(turned.call(0.0, -0.12), b * Vector3(0, 3.1, -6.0))
		View.SIDE:
			_look_from(b * Vector3(8.2, 3.4, 5.5), b * Vector3(0, 1.8, -0.5))
		View.FREE:
			cam.global_transform = Transform3D(Basis.from_euler(Vector3(pitch, yaw + PI, 0)), free_pos)
		_:
			var forward := b.basis.z
			var heading := atan2(forward.x, forward.z) + yaw
			var want := bus.global_position + Basis(Vector3.UP, heading) * Vector3(0, 5.0 - pitch * 4.0, -14.5)
			_look_from(cam.global_position.lerp(want, blend), bus.global_position + Vector3(0, 2.2, 0))
