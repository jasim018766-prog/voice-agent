class_name Sea
extends MeshInstance3D
# Gerstner-wave ocean. The ship stays at the origin; the water scrolls past it.

# [cycles_x, cycles_z, amplitude] — same table as shaders/waves.gdshaderinc.
const WAVES := [[22.0, 16.0, 0.55], [-14.0, 43.0, 0.34], [60.0, 45.0, 0.22], [40.0, -125.0, 0.13]]

var mat := ShaderMaterial.new()
var time := 0.0
var scale_now := 1.0
var travel := Vector2.ZERO
var trail: Array = []        # [absolute x, absolute z, age seconds, width]
var _since := 0.0

func _ready() -> void:
	mat.shader = load("res://shaders/ocean.gdshader")
	var water := Lib.tex("waternormals.jpg")
	mat.set_shader_parameter("ripples", water if water else Lib.noise_tex(0.016, true, 512, 7.0))
	mat.set_shader_parameter("foam_noise", Lib.noise_tex(0.03, false, 256))
	material_override = mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	build(192)

# Polar grid: dense around the ship, coarse out to the horizon.
func build(segments: int) -> void:
	var radii := PackedFloat32Array([0.0])
	var r := 0.0
	while r < 26000.0:
		r += 3.5 if r < 260.0 else r * 0.055
		radii.append(r)
	var verts := PackedVector3Array()
	var idx := PackedInt32Array()
	for ring in radii.size():
		for s in segments:
			var a := TAU * s / segments
			verts.append(Vector3(cos(a) * radii[ring], 0.0, sin(a) * radii[ring]))
	for ring in radii.size() - 1:
		for s in segments:
			var a := ring * segments + s
			var b := ring * segments + (s + 1) % segments
			var c := a + segments
			var d := b + segments
			idx.append_array(PackedInt32Array([a, c, d, a, d, b]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	m.custom_aabb = AABB(Vector3(-27000, -20, -27000), Vector3(54000, 40, 54000))
	mesh = m
	# Front faces must point up; flip if the winding came out the other way.
	mat.render_priority = 0

# Water height at a point given relative to the ship.
func height(x: float, z: float) -> float:
	var p := Vector2(x, z) + travel
	var h := 0.0
	for w in WAVES:
		var n := Vector2(w[0], w[1]) * (TAU / 4096.0)
		h += w[2] * scale_now * sin(n.dot(p) - sqrt(9.81 * n.length()) * time)
	return h

func advance(delta: float, moved: Vector2, forward: Vector2, speed: float, half_length: float, half_beam: float, daylight: float) -> void:
	time += delta
	travel = Vector2(fposmod(travel.x + moved.x, 4096.0), fposmod(travel.y + moved.y, 4096.0))
	for p in trail:
		p[0] -= moved.x
		p[1] -= moved.y
		p[2] += delta
	_since += delta
	var stern := -forward * half_length * 0.92
	if _since > 2.0 and absf(speed) > 0.8:
		_since = 0.0
		trail.push_front([stern.x, stern.y, 0.0, half_beam * 0.7])
	while trail.size() > 22 or (not trail.is_empty() and trail[-1][2] > 60.0):
		trail.pop_back()
	var data := PackedVector4Array()
	if absf(speed) > 0.8:
		data.append(Vector4(stern.x, stern.y, 0.0, half_beam * 0.6))
	for p in trail:
		data.append(Vector4(p[0], p[1], p[2] / 60.0, p[3] + p[2] * 0.45))
	var count := data.size()
	data.resize(24)
	mat.set_shader_parameter("trail", data)
	mat.set_shader_parameter("trail_count", count)
	mat.set_shader_parameter("wtime", time)
	mat.set_shader_parameter("sea_scale", scale_now)
	mat.set_shader_parameter("world_offset", travel)
	mat.set_shader_parameter("ship_forward", forward)
	mat.set_shader_parameter("ship_speed", absf(speed))
	mat.set_shader_parameter("half_length", half_length)
	mat.set_shader_parameter("half_beam", half_beam)
	mat.set_shader_parameter("daylight", daylight)
