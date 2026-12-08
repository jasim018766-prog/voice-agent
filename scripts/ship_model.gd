class_name ShipModel
extends Node3D
# Procedural merchant ship. Bow is -Z, starboard is +X, y = 0 is the waterline.

const TYPES := {
	"container": {"l": 190.0, "b": 30.0, "hull": Color(0.025, 0.05, 0.1), "speed": 22.0},
	"tanker": {"l": 170.0, "b": 30.0, "hull": Color(0.03, 0.03, 0.035), "speed": 16.0},
	"bulk": {"l": 160.0, "b": 27.0, "hull": Color(0.12, 0.05, 0.035), "speed": 15.0},
}
const BOXES := [Color(0.62, 0.1, 0.08), Color(0.06, 0.24, 0.5), Color(0.07, 0.36, 0.22), Color(0.82, 0.5, 0.06),
	Color(0.55, 0.57, 0.6), Color(0.35, 0.08, 0.1), Color(0.05, 0.45, 0.55), Color(0.85, 0.85, 0.82)]
const DECK := 8.0
const DRAFT := 7.5

var type := "container"
var detail := true
var length := 190.0
var beam := 30.0
var eye := Vector3.ZERO
var radar: Node3D
var smoke: CPUParticles3D
var nav: Array[StandardMaterial3D] = []
var windows := Lib.lamp(Color(1.0, 0.82, 0.5))
var search: SpotLight3D

func _init(kind := "container", full := true) -> void:
	type = kind
	detail = full

func _ready() -> void:
	var spec: Dictionary = TYPES[type]
	length = spec.l
	beam = spec.b
	_hull(spec.hull)
	var b := Lib.Batch.new()
	_house(b)
	_deck_fittings(b)
	match type:
		"container": _containers()
		"tanker": _tanker(b)
		"bulk": _bulk(b)
	b.commit(self)
	_lights()
	if detail:
		_smoke()

# Half width of the deck at t (-0.5 stern .. 0.5 bow).
func _half(t: float, flare: float) -> float:
	var w := 1.0
	if t > 0.26:
		var u := (t - 0.26) / (0.24 + flare * 0.012)
		w = maxf(0.0, 1.0 - pow(u, 1.9 + flare * 0.7))
	elif t < -0.34:
		var u := (-0.34 - t) / 0.16
		w = 1.0 - u * u * (0.22 + (1.0 - flare) * 0.4)
	return w * beam / 2.0

func _hull(colour: Color) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var red := Color(0.36, 0.045, 0.03)
	var white := Color(0.8, 0.8, 0.78)
	var n := 56
	var rows: Array = []
	for i in n + 1:
		var t := -0.5 + float(i) / n
		var z := -t * length
		var rise := smoothstep(0.36, 0.5, -t) * DRAFT * 0.8
		var sheer := smoothstep(0.33, 0.36, t) * 3.0
		var wl := _half(t, 0.0)
		var deck := _half(t, 1.0)
		# [half width, height, z shift, colour of the band that starts here]
		rows.append([
			Vector3(0.0, -DRAFT + rise, z), Vector3(wl * 0.82, -DRAFT + rise, z),
			Vector3(wl, -DRAFT * 0.72 + rise * 0.8, z), Vector3(wl, 0.6, z),
			Vector3(lerpf(wl, deck, 0.1), 1.0, z), Vector3(deck, DECK + sheer, z), Vector3(deck, DECK + sheer + 1.3, z)])
	var bands := [red, red, red, white, colour, colour]
	for side in [-1.0, 1.0]:
		for k in bands.size():
			for i in n:
				var a: Vector3 = rows[i][k]
				var b: Vector3 = rows[i][k + 1]
				var c: Vector3 = rows[i + 1][k + 1]
				var d: Vector3 = rows[i + 1][k]
				for p in [a, b, c, a, c, d] if side > 0.0 else [a, c, b, a, d, c]:
					st.set_color(bands[k])
					st.set_smooth_group(k)
					st.add_vertex(Vector3(p.x * side, p.y, p.z))
	var deck_colour := Color(0.3, 0.08, 0.06) if type == "tanker" else Color(0.1, 0.22, 0.17)
	for i in n:
		var a: Vector3 = rows[i][5]
		var b: Vector3 = rows[i + 1][5]
		for p in [Vector3(-a.x, a.y, a.z), Vector3(-b.x, b.y, b.z), b, Vector3(-a.x, a.y, a.z), b, a]:
			st.set_color(deck_colour)
			st.set_smooth_group(-1)
			st.add_vertex(p)
	# Transom.
	var s: Array = rows[0]
	for k in bands.size():
		var a: Vector3 = s[k]
		var b: Vector3 = s[k + 1]
		for p in [Vector3(-a.x, a.y, a.z), a, b, Vector3(-a.x, a.y, a.z), b, Vector3(-b.x, b.y, b.z)]:
			st.set_color(bands[k])
			st.set_smooth_group(-1)
			st.add_vertex(p)
	st.generate_normals()
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/steel.gdshader")
	m.set_shader_parameter("vertex_paint", true)
	m.set_shader_parameter("roughness_paint", 0.38)
	m.set_shader_parameter("wear", 0.75)
	Lib.rust_maps(m)
	Lib.node(self, st.commit(), m, Vector3.ZERO)
	var bulb := CapsuleMesh.new()
	bulb.radius = 2.6
	bulb.height = 13.0
	Lib.node(self, bulb, Lib.mat(red, 0.5), Vector3(0, -3.6, -length * 0.47), Vector3(PI / 2, 0, 0))
	var name := {"container": "MV BANGLAR SAMUDRA", "tanker": "MT PADMA STAR", "bulk": "MV MEGHNA PRIDE"}[type] as String
	if detail:
		for side in [-1.0, 1.0]:
			var x: float = side * (_half(0.31, 0.8) + 0.12)
			var slope := atan((_half(0.27, 1.0) - _half(0.35, 1.0)) / (0.08 * length))
			Lib.label(self, name, Vector3(x, 6.2, -0.31 * length), 2.2, Color.WHITE, side * PI / 2 + side * slope)
		Lib.label(self, name + "\nCHATTOGRAM", Vector3(0, 5.0, length * 0.5 + 0.12), 1.5, Color.WHITE, 0.0)

func _house(b: Lib.Batch) -> void:
	var white := Lib.worn(Color(0.78, 0.79, 0.76), 11.0, 0.45, 0.2)
	var glass := Lib.mat(Color(0.03, 0.06, 0.09), 0.06, 0.7)
	var rail := Lib.mat(Color(0.75, 0.76, 0.76), 0.5, 0.2)
	var z := length * 0.355
	var w := beam * 0.74
	var decks := 6 if type == "container" else 4
	var h := 3.1
	for i in decks:
		var y := DECK + i * h
		var depth := 15.0 - i * 0.5
		b.box(Vector3(0, y + h / 2, z), Vector3(w - i * 0.6, h, depth), white)
		b.box(Vector3(0, y + 0.06, z), Vector3(w - i * 0.6 + 2.2, 0.18, depth + 2.0), white)
		var half := (w - i * 0.6) / 2
		var x := -half + 1.2
		while x < half - 0.6:
			var m: Material = windows if (i * 7 + int(x * 3.0)) % 4 == 0 else glass
			b.box(Vector3(x, y + 1.75, z - depth / 2 - 0.03), Vector3(0.9, 1.0, 0.08), m)
			b.box(Vector3(x, y + 1.75, z + depth / 2 + 0.03), Vector3(0.9, 1.0, 0.08), m)
			x += 2.1
		var wz := z - depth / 2 + 1.5
		while wz < z + depth / 2 - 1.0:
			for side in [-1.0, 1.0]:
				b.box(Vector3(side * (half + 0.03), y + 1.75, wz), Vector3(0.08, 1.0, 0.9), glass)
			wz += 2.4
		if detail and i > 0:
			for side in [-1.0, 1.0]:
				var ex: float = side * (half + 1.05)
				b.box(Vector3(ex, y + 1.15, z), Vector3(0.07, 0.07, depth + 1.9), rail)
				var pz := z - depth / 2 - 0.9
				while pz <= z + depth / 2 + 0.9:
					b.box(Vector3(ex, y + 0.62, pz), Vector3(0.07, 1.1, 0.07), rail)
					pz += 1.8
	# Navigation bridge with wings.
	var by := DECK + decks * h
	var bw := beam + 3.0
	b.box(Vector3(0, by + 0.5, z - 1.0), Vector3(bw, 1.0, 9.0), white)
	b.box(Vector3(0, by + 2.0, z - 0.6), Vector3(w * 0.9, 2.0, 8.0), glass)
	var x := -w * 0.45
	while x <= w * 0.45 + 0.1:
		b.box(Vector3(x, by + 2.0, z - 4.65), Vector3(0.16, 2.0, 0.12), white)
		x += w * 0.9 / 10.0
	b.box(Vector3(0, by + 3.2, z - 1.0), Vector3(w * 0.96, 0.45, 9.6), white)
	for side in [-1.0, 1.0]:
		b.box(Vector3(side * (bw / 2 - 1.2), by + 1.7, z - 1.0), Vector3(2.2, 1.5, 3.0), white)
	eye = Vector3(0, by + 2.3, z - 5.4)
	# Mast.
	var my := by + 3.4
	b.cyl(Vector3(0, my + 4.5, z), 0.35, 9.0, white, Vector3.ZERO, 0.2)
	b.box(Vector3(0, my + 5.0, z), Vector3(7.0, 0.18, 0.18), white)
	b.box(Vector3(0, my + 7.0, z), Vector3(4.0, 0.14, 0.14), white)
	for side in [-1.0, 1.0]:
		b.beam(Vector3(side * 2.4, my, z + 1.5), Vector3(0, my + 6.0, z), 0.14, white)
		b.add(_ball(0.9), Transform3D(Basis(), Vector3(side * w * 0.3, my + 0.9, z + 1.0)), white)
	radar = Node3D.new()
	radar.position = Vector3(0, my + 9.2, z)
	add_child(radar)
	Lib.node(radar, Lib.box_mesh(Vector3(5.2, 0.35, 0.45)), white, Vector3.ZERO)
	# Funnel.
	var fz := z + 12.5
	var black := Lib.mat(Color(0.02, 0.02, 0.02), 0.7)
	b.box(Vector3(0, DECK + 6.0, fz), Vector3(10.0, 12.0, 7.0), white)
	b.box(Vector3(0, by - 1.0, fz), Vector3(7.0, 12.0, 6.0), Lib.mat(Color(0.0, 0.22, 0.14), 0.45, 0.2))
	b.box(Vector3(0, by + 1.5, fz), Vector3(7.1, 1.8, 6.1), Lib.mat(Color(0.7, 0.04, 0.07), 0.45, 0.2))
	b.box(Vector3(0, by + 5.5, fz), Vector3(7.05, 1.4, 6.05), black)
	for i in 3:
		b.cyl(Vector3(-1.8 + i * 1.8, by + 7.2, fz + 0.8), 0.55, 2.4, black, Vector3(-0.2, 0, 0))
	# Lifeboats on davits.
	var orange := Lib.mat(Color(0.95, 0.32, 0.02), 0.4)
	for side in [-1.0, 1.0]:
		var boat := CapsuleMesh.new()
		boat.radius = 1.5
		boat.height = 8.5
		var at := Vector3(side * (beam / 2 - 1.4), DECK + 6.6, z + 2.0)
		b.add(boat, Transform3D(Basis.from_euler(Vector3(PI / 2, 0, 0)), at), orange)
		for dz in [-2.8, 2.8]:
			b.beam(Vector3(side * (w / 2), DECK + 9.0, z + 2.0 + dz), at + Vector3(side * 0.5, 2.0, dz), 0.3, white)

static func _ball(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 14
	s.rings = 7
	return s

func _deck_fittings(b: Lib.Batch) -> void:
	var dark := Lib.worn(Color(0.09, 0.09, 0.1), 5.0, 0.6)
	var white := Lib.mat(Color(0.8, 0.81, 0.8), 0.5)
	var fy := DECK + 3.0
	var bow := -length * 0.5
	# Forecastle gear: windlasses, bollards, foremast, anchors.
	for side in [-1.0, 1.0]:
		b.cyl(Vector3(side * 3.5, fy + 0.8, bow + 22.0), 1.0, 3.0, dark, Vector3(0, 0, PI / 2))
		b.box(Vector3(side * 3.5, fy + 0.4, bow + 24.0), Vector3(2.4, 0.8, 1.6), dark)
		b.beam(Vector3(side * 3.5, fy + 0.7, bow + 22.0), Vector3(side * 5.0, fy + 0.2, bow + 14.0), 0.3, dark)
		var hx: float = side * (_half(0.43, 0.9) + 0.25)
		b.box(Vector3(hx, 5.5, bow + length * 0.07), Vector3(0.5, 2.8, 0.7), dark)
		b.box(Vector3(hx, 4.2, bow + length * 0.07), Vector3(0.5, 0.6, 2.4), dark)
		for i in 9:
			var t := -0.44 + i * 0.095
			b.cyl(Vector3(side * (_half(t, 1.0) - 1.0), DECK + 0.45, -t * length), 0.28, 0.9, dark)
	b.cyl(Vector3(0, fy + 6.0, bow + 18.0), 0.28, 12.0, white, Vector3.ZERO, 0.16)
	b.box(Vector3(0, fy + 9.0, bow + 18.0), Vector3(2.6, 0.14, 0.14), white)

func _containers() -> void:
	var mesh := Lib.box_mesh(Vector3(2.38, 2.54, 12.1))
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/container.gdshader")
	m.set_shader_parameter("logos", _logo_atlas())
	m.set_shader_parameter("has_logos", true)
	Lib.rust_maps(m)
	mesh.material = m
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var list: Array = []
	var z := -length * 0.34
	while z < length * 0.27:
		var t := -z / length
		var across := int((_half(t, 1.0) * 2.0 - 2.0) / 2.52)
		var bay := rng.randi_range(2, 4)
		for c in across:
			var colour: Color = BOXES[rng.randi() % BOXES.size()]
			var tiers := clampi(bay + rng.randi_range(-1, 1), 1, 4)
			for k in tiers:
				if rng.randf() < 0.4:
					colour = BOXES[rng.randi() % BOXES.size()]
				list.append([Vector3((c - (across - 1) / 2.0) * 2.52, DECK + 1.5 + k * 2.6, z), colour])
		z += 13.4
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = list.size()
	for i in list.size():
		mm.set_instance_transform(i, Transform3D(Basis(), list[i][0]))
		mm.set_instance_color(i, list[i][1])
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	add_child(node)
	if detail:
		_lashing()

# Fictional shipping-line names painted on the boxes, rendered once into a texture.
func _logo_atlas() -> Texture2D:
	var vp := SubViewport.new()
	vp.size = Vector2i(768, 1024)
	vp.transparent_bg = true
	vp.disable_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	var names := ["PADMA LINE", "BENGAL CARGO", "ORIONSEA", "MEGHNA", "BLUE DELTA", "NORDHAV", "SUNDARBAN", "KAIRO  CO"]
	for i in names.size():
		var l := Label.new()
		l.text = names[i]
		l.position = Vector2(0, i * 128)
		l.size = Vector2(768, 128)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", 92)
		l.add_theme_constant_override("outline_size", 7)
		l.add_theme_color_override("font_outline_color", Color.WHITE)
		vp.add_child(l)
	add_child(vp)
	return vp.get_texture()

# Steel lashing bridges between the container bays.
func _lashing() -> void:
	var b := Lib.Batch.new()
	var steel := Lib.worn(Color(0.16, 0.19, 0.2), 6.0, 0.55, 0.4)
	var z := -length * 0.34 + 6.7
	while z < length * 0.27:
		var half := _half(-z / length, 1.0) - 0.6
		for y in [DECK + 2.9, DECK + 5.5]:
			b.box(Vector3(0, y, z), Vector3(half * 2.0, 0.14, 0.7), steel)
			b.box(Vector3(0, y + 0.9, z), Vector3(half * 2.0, 0.06, 0.06), steel)
		var x := -half
		while x <= half + 0.01:
			b.box(Vector3(x, DECK + 3.2, z), Vector3(0.18, 6.4, 0.3), steel)
			x += half / 5.0
		z += 13.4
	b.commit(self)

func _tanker(b: Lib.Batch) -> void:
	var pipe := Lib.worn(Color(0.55, 0.56, 0.55), 4.0, 0.4)
	var yellow := Lib.mat(Color(0.85, 0.62, 0.05), 0.5)
	var z0 := -length * 0.34
	var z1 := length * 0.26
	for x in [-3.0, -1.2, 1.2, 3.0]:
		b.cyl(Vector3(x, DECK + 1.2, (z0 + z1) / 2), 0.45, z1 - z0, pipe, Vector3(PI / 2, 0, 0))
	var z := z0
	while z < z1:
		b.box(Vector3(0, DECK + 0.6, z), Vector3(8.0, 1.2, 0.5), pipe)
		for side in [-1.0, 1.0]:
			b.cyl(Vector3(side * 9.0, DECK + 0.5, z + 5.0), 1.5, 1.0, pipe)
		z += 11.0
	for side in [-1.0, 1.0]:
		b.box(Vector3(side * 8.0, DECK + 1.2, 0), Vector3(9.0, 0.9, 0.9), yellow)
		b.cyl(Vector3(side * 6.0, DECK + 6.0, 4.0), 0.4, 10.0, yellow)
		b.beam(Vector3(side * 6.0, DECK + 11.0, 4.0), Vector3(side * 13.0, DECK + 7.0, -4.0), 0.4, yellow)
	b.box(Vector3(0, DECK + 2.7, (z0 + z1) / 2), Vector3(1.6, 0.2, z1 - z0), yellow)

func _bulk(b: Lib.Batch) -> void:
	var hatch := Lib.worn(Color(0.32, 0.13, 0.08), 8.0, 0.6, 0.3)
	var crane := Lib.worn(Color(0.82, 0.74, 0.55), 6.0, 0.5)
	var z := -length * 0.3
	var i := 0
	while z < length * 0.22:
		b.box(Vector3(0, DECK + 1.1, z), Vector3(beam * 0.62, 2.2, 14.0), hatch)
		for k in 5:
			b.box(Vector3(0, DECK + 2.3, z - 5.6 + k * 2.8), Vector3(beam * 0.6, 0.25, 0.4), hatch)
		if i % 2 == 1 and z < length * 0.15:
			b.cyl(Vector3(0, DECK + 8.0, z + 9.8), 1.5, 16.0, crane)
			b.box(Vector3(0, DECK + 16.5, z + 9.8), Vector3(4.0, 2.6, 4.0), crane)
			b.beam(Vector3(0, DECK + 15.5, z + 8.0), Vector3(0, DECK + 10.0, z - 10.0), 1.0, crane)
		z += 19.6
		i += 1

func _lights() -> void:
	var specs := [[Vector3(-beam / 2 - 1.6, eye.y - 1.0, length * 0.35), Color(1, 0.03, 0.02)],
		[Vector3(beam / 2 + 1.6, eye.y - 1.0, length * 0.35), Color(0.02, 1, 0.15)],
		[Vector3(0, DECK + 15.4, -length * 0.5 + 18.0), Color(1, 0.97, 0.9)],
		[Vector3(0, eye.y + 9.0, length * 0.355), Color(1, 0.97, 0.9)],
		[Vector3(0, DECK + 2.4, length * 0.5 + 0.3), Color(1, 0.97, 0.9)]]
	for s in specs:
		var m := Lib.lamp(s[1])
		nav.append(m)
		Lib.node(self, _ball(0.45), m, s[0])
	if detail:
		search = SpotLight3D.new()
		search.position = Vector3(0, eye.y + 1.5, eye.z - 1.0)
		search.rotation.x = -0.12
		search.spot_range = 600.0
		search.spot_angle = 11.0
		search.light_energy = 24.0
		search.spot_attenuation = 0.5
		search.visible = false
		add_child(search)

func _smoke() -> void:
	smoke = CPUParticles3D.new()
	var puff := QuadMesh.new()
	puff.size = Vector2(4.0, 4.0)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.particles_anim_h_frames = 1
	m.vertex_color_use_as_albedo = true
	var soft := GradientTexture2D.new()
	soft.fill = GradientTexture2D.FILL_RADIAL
	soft.fill_from = Vector2(0.5, 0.5)
	soft.fill_to = Vector2(0.5, 0.0)
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	soft.gradient = g
	m.albedo_texture = soft
	puff.material = m
	smoke.mesh = puff
	smoke.amount = 48
	smoke.lifetime = 9.0
	smoke.direction = Vector3(0, 1, 0.4)
	smoke.spread = 8.0
	smoke.initial_velocity_min = 2.5
	smoke.initial_velocity_max = 4.0
	smoke.gravity = Vector3(1.0, 0.4, 0.6)
	smoke.scale_amount_min = 0.7
	smoke.scale_amount_max = 1.2
	var grow := Curve.new()
	grow.max_value = 5.0
	grow.add_point(Vector2(0, 0.5))
	grow.add_point(Vector2(1, 4.0))
	smoke.scale_amount_curve = grow
	var fade := Gradient.new()
	fade.set_color(0, Color(0.12, 0.11, 0.1, 0.55))
	fade.set_color(1, Color(0.5, 0.5, 0.52, 0.0))
	smoke.color_ramp = fade
	smoke.position = Vector3(0, eye.y + 6.5, length * 0.355 + 13.5)
	smoke.local_coords = false
	add_child(smoke)

func update(delta: float, power: float, night: bool, lights: bool, spot: bool) -> void:
	radar.rotate_y(delta * 2.6)
	windows.emission_energy_multiplier = 1.8 if night else 0.0
	for m in nav:
		m.emission_energy_multiplier = 7.0 if lights else 0.0
	if search:
		search.visible = spot
	if smoke:
		smoke.speed_scale = 0.6 + absf(power)
