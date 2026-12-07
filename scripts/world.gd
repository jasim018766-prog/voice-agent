class_name World
extends Node3D
# Builds the road and scenery. Fixed random seed, so it is the same on every run.

const TOLL_Z := 450.0
const FUEL_Z := 2450.0
const DEST_Z := 3100.0

var rng := RandomNumberGenerator.new()
var batches := {}        # [chunk, material] -> SurfaceTool
var solids := StaticBody3D.new()
var foliage := {}        # [chunk, kind] -> Array[Transform3D]
var barrier: Node3D
var barrier_shape: CollisionShape3D
var barrier_target := 0.0
var unit_box := Lib.box_mesh(Vector3.ONE)

func _ready() -> void:
	rng.seed = 1971
	add_child(solids)
	_ground()
	_road()
	_bridge()
	_terminal(40.0, "ঢাকা বাস টার্মিনাল\nDHAKA TERMINAL")
	_toll()
	_villages()
	_bazar()
	_fuel_station()
	_terminal(DEST_Z, "চট্টগ্রাম\nCHATTOGRAM STOP")
	_signs()
	_vegetation()
	_poles()
	_flush()

# ---------- helpers ----------

func _add(mesh: Mesh, xf: Transform3D, m: Material) -> void:
	var key := [floori(xf.origin.z / 200.0), m]
	if not batches.has(key):
		batches[key] = Lib.begin()
	batches[key].append_from(mesh, 0, xf)

func _block(pos: Vector3, size: Vector3, m: Material, yaw_angle := 0.0, solid := false, roll := 0.0) -> void:
	var rot := Basis.from_euler(Vector3(0, yaw_angle, roll))
	_add(unit_box, Transform3D(rot * Basis.from_scale(size), pos), m)
	if solid:
		var shape := BoxShape3D.new()
		shape.size = size
		var cs := CollisionShape3D.new()
		cs.shape = shape
		cs.transform = Transform3D(rot, pos)
		solids.add_child(cs)

# Block beside the road: lateral > 0 is left of the centre line, height is absolute.
func _side(z: float, lateral: float, height: float, size: Vector3, m: Material, solid := false) -> void:
	var p := Road.point(z, lateral)
	p.y = height
	_block(p, size, m, Road.yaw(z), solid)

func _in_river(z: float) -> bool:
	return z > Road.RIVER_A - 15.0 and z < Road.RIVER_B + 15.0

func _flush() -> void:
	for key in batches:
		var mi := MeshInstance3D.new()
		var st: SurfaceTool = batches[key]
		mi.mesh = st.commit()
		mi.material_override = key[1]
		add_child(mi)
	var kinds := _foliage_kinds()
	for key in foliage:
		var list: Array = foliage[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = kinds[key[1]]
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i])
		var node := MultiMeshInstance3D.new()
		node.multimesh = mm
		if key[1] == "tuft":
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.visibility_range_end = 220.0
		add_child(node)

# ---------- terrain and road ----------

func _ground() -> void:
	var grass := Lib.tex("grass", 5.0, Color(0.25, 0.42, 0.15), Color(0.85, 1.0, 0.75))
	var bed := Lib.tex("soil", 6.0, Color(0.3, 0.25, 0.18))
	var g := Road.GROUND - 1.0
	var a := Road.START - 200.0
	var d := Road.END + 300.0
	_block(Vector3(0, g, (a + Road.RIVER_A) / 2), Vector3(1400, 2, Road.RIVER_A - a), grass, 0.0, true)
	_block(Vector3(0, g, (Road.RIVER_B + d) / 2), Vector3(1400, 2, d - Road.RIVER_B), grass, 0.0, true)
	_block(Vector3(0, -8, (Road.RIVER_A + Road.RIVER_B) / 2), Vector3(1400, 2, Road.RIVER_B - Road.RIVER_A), bed, 0.0, true)
	var water := _water()
	_block(Vector3(0, -3.2, (Road.RIVER_A + Road.RIVER_B) / 2), Vector3(1400, 0.1, Road.RIVER_B - Road.RIVER_A), water)
	var paddy := [Lib.tex("grass", 2.0, Color(0.4, 0.62, 0.15), Color(0.9, 1.35, 0.45)),
		Lib.tex("grass", 2.5, Color(0.6, 0.65, 0.2), Color(1.4, 1.3, 0.5)),
		Lib.tex("grass", 2.0, Color(0.2, 0.5, 0.2), Color(0.6, 1.15, 0.55))]
	var n := 0
	var z := 80.0
	while z < Road.END:
		for s in [-1.0, 1.0]:
			if _in_river(z) or _in_river(z + 20) or _in_river(z - 20):
				continue
			n += 1
			_side(z, s * rng.randf_range(48, 70), Road.GROUND + 0.03, Vector3(36, 0.04, 38), water if n % 7 == 0 else paddy[n % 3])
			_side(z, s * rng.randf_range(105, 140), Road.GROUND + 0.03, Vector3(50, 0.04, 39), paddy[(n + 1) % 3])
		z += 42.0

func _water() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.16, 0.26, 0.23)
	m.roughness = 0.06
	m.metallic = 0.45
	var noise := FastNoiseLite.new()
	noise.frequency = 0.03
	var t := NoiseTexture2D.new()
	t.noise = noise
	t.seamless = true
	t.as_normal_map = true
	t.bump_strength = 2.0
	m.normal_enabled = true
	m.normal_texture = t
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE / 12.0
	return m

func _strip(left: float, right: float, lift: float, m: Material, collide: bool, from := Road.START, to := Road.END) -> void:
	var st := Lib.begin()
	var z := from
	while z < to:
		var z2 := minf(z + 4.0, to)
		Lib.quad(st, Road.point(z, left, lift), Road.point(z, right, lift), Road.point(z2, right, lift), Road.point(z2, left, lift), Vector3.UP)
		z = z2
	_surface(st, m, collide)

func _surface(st: SurfaceTool, m: Material, collide: bool) -> void:
	st.generate_normals()
	var mesh := st.commit()
	var mi := Lib.node(self, mesh, m, Vector3.ZERO)
	if collide:
		var body := StaticBody3D.new()
		var cs := CollisionShape3D.new()
		var shape: ConcavePolygonShape3D = mesh.create_trimesh_shape()
		shape.backface_collision = true
		cs.shape = shape
		body.add_child(cs)
		mi.add_child(body)

func _road() -> void:
	_strip(-Road.HALF, Road.HALF, 0.0, Lib.tex("asphalt", 4.0, Color(0.13, 0.13, 0.14), Color(0.65, 0.65, 0.68), 0.75), true)
	var yellow := Lib.mat(Color(0.95, 0.7, 0.05), 0.6)
	var white := Lib.mat(Color(0.85, 0.85, 0.82), 0.6)
	_strip(0.08, 0.2, 0.012, yellow, false)
	_strip(-0.2, -0.08, 0.012, yellow, false)
	_strip(-3.85, -3.7, 0.012, white, false)
	_strip(3.7, 3.85, 0.012, white, false)
	var earth := Lib.tex("soil", 4.0, Color(0.36, 0.3, 0.18))
	for span in [[Road.START, Road.RIVER_A], [Road.RIVER_B, Road.END]]:
		for s in [-1.0, 1.0]:
			var st := Lib.begin()
			var z: float = span[0]
			while z < span[1]:
				var z2 := minf(z + 4.0, span[1])
				var b1 := Road.point(z, s * (Road.HALF + 2.0 + Road.y(z)))
				var b2 := Road.point(z2, s * (Road.HALF + 2.0 + Road.y(z2)))
				b1.y = Road.GROUND
				b2.y = Road.GROUND
				Lib.quad(st, Road.point(z, s * Road.HALF, -0.01), b1, b2, Road.point(z2, s * Road.HALF, -0.01), Vector3.UP)
				z = z2
			_surface(st, earth, true)
	for z in [Road.START + 1.0, Road.END - 1.0]:
		_side(z, 0.0, 0.6, Vector3(Road.HALF * 2, 1.2, 0.6), Lib.mat(Color(0.8, 0.2, 0.15)), true)

func _bridge() -> void:
	var concrete := Lib.tex("concrete", 3.0, Color(0.6, 0.6, 0.58))
	var z := Road.RIVER_A
	while z < Road.RIVER_B:
		var h := Road.y(z + 2)
		_block(Vector3(0, h - 0.55, z + 2), Vector3(11.4, 1.0, 4.05), concrete)
		for s in [-1.0, 1.0]:
			_block(Vector3(s * 5.45, h + 0.4, z + 2), Vector3(0.35, 0.8, 4.1), concrete, 0.0, true)
			_block(Vector3(s * 5.45, h + 1.05, z), Vector3(0.1, 0.55, 0.1), Lib.mat(Color(0.7, 0.72, 0.74), 0.35, 0.8))
			_block(Vector3(s * 5.45, h + 1.32, z + 2), Vector3(0.12, 0.1, 4.05), Lib.mat(Color(0.7, 0.72, 0.74), 0.35, 0.8))
		z += 4.0
	z = Road.RIVER_A + 20.0
	while z < Road.RIVER_B:
		var top := Road.y(z) - 1.0
		_add(Lib.cyl_mesh(1.6, top + 7.0, 20), Transform3D(Basis.IDENTITY, Vector3(0, (top - 7.0) / 2, z)), concrete)
		_block(Vector3(0, top - 0.3, z), Vector3(9, 0.6, 3), concrete)
		z += 40.0
	var wood := Lib.mat(Color(0.25, 0.14, 0.07), 0.8)
	for i in 7:
		var p := Vector3(rng.randf_range(30, 130) * (1.0 if i % 2 == 0 else -1.0), -3.0, rng.randf_range(Road.RIVER_A + 30, Road.RIVER_B - 30))
		var a := rng.randf_range(0, PI)
		_block(p, Vector3(1.8, 0.55, 7), wood, a)
		var nose := Basis(Vector3.UP, a) * Vector3(0, 0.25, 4.1)
		_block(p + nose, Vector3(1.0, 0.4, 1.6), wood, a)
		_block(p - nose, Vector3(1.0, 0.4, 1.6), wood, a)
		_add(Lib.cyl_mesh(0.95, 2.6, 12), Transform3D(Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, PI / 2), p + Vector3(0, 0.35, 0)), Lib.mat(Color(0.55, 0.42, 0.2)))

# ---------- places ----------

func _sign(z: float, lateral: float, height: float, text: String, board: Color, ink: Color, width: float, size: float) -> void:
	var a := Road.yaw(z)
	var p := Road.point(z, lateral, height)
	var h := size * (3.4 if "\n" in text else 2.0)
	_block(p, Vector3(width, h, 0.1), Lib.mat(board, 0.4), a)
	var post := p.y - Road.GROUND
	for s in [-0.42, 0.42]:
		var q := p + Basis(Vector3.UP, a) * Vector3(s * width, -post / 2, 0.1)
		_block(q, Vector3(0.14, post, 0.14), Lib.mat(Color(0.4, 0.4, 0.42), 0.4, 0.7), a)
	# Text faces drivers coming from -Z.
	Lib.label(self, text, p + Basis(Vector3.UP, a) * Vector3(0, 0, -0.07), size, ink, a + PI)

func _person(p: Vector3) -> void:
	var shirts := [Color(0.7, 0.15, 0.15), Color(0.15, 0.28, 0.6), Color(0.85, 0.85, 0.8), Color(0.8, 0.5, 0.1), Color(0.08, 0.42, 0.3), Color(0.5, 0.15, 0.4)]
	var shirt := Lib.mat(shirts[rng.randi() % shirts.size()])
	var skin := Lib.mat(Color(0.45, 0.28, 0.18), 0.7)
	var legs := Lib.mat(Color(0.12, 0.13, 0.18))
	for s in [-0.1, 0.1]:
		_add(Lib.cyl_mesh(0.08, 0.82, 8), Transform3D(Basis.IDENTITY, p + Vector3(s, 0.41, 0)), legs)
	_add(Lib.cyl_mesh(0.19, 0.65, 10, 0.23), Transform3D(Basis.from_scale(Vector3(1, 1, 0.65)), p + Vector3(0, 1.13, 0)), shirt)
	for s in [-0.28, 0.28]:
		_add(Lib.cyl_mesh(0.055, 0.62, 6), Transform3D(Basis.IDENTITY, p + Vector3(s, 1.12, 0)), shirt)
	var head := SphereMesh.new()
	head.radius = 0.13
	head.height = 0.29
	head.radial_segments = 10
	head.rings = 6
	_add(head, Transform3D(Basis.IDENTITY, p + Vector3(0, 1.62, 0)), skin)

func _terminal(z: float, title: String) -> void:
	var floor_mat := Lib.tex("concrete", 2.5, Color(0.5, 0.48, 0.45))
	var pole := Lib.mat(Color(0.7, 0.72, 0.74), 0.35, 0.8)
	_side(z, 9.0, -0.78, Vector3(7, 1.5, 44), floor_mat, true)
	var d := -18.0
	while d <= 18.0:
		_side(z + d, 11.0, 1.6, Vector3(0.2, 3.3, 0.2), pole, true)
		d += 6.0
	_side(z, 10.0, 3.35, Vector3(5, 0.14, 40), Lib.tex("tin", 2.0, Color(0.6, 0.15, 0.1), Color(1.0, 0.45, 0.35), 0.5))
	_side(z, 16.0, 1.2, Vector3(5, 5.4, 24), Lib.tex("brick", 2.0, Color(0.8, 0.7, 0.5), Color(1.2, 1.05, 0.85)), true)
	d = -9.0
	while d <= 9.0:
		_side(z + d, 13.45, 1.3, Vector3(0.1, 1.6, 2.2), Lib.mat(Color(0.08, 0.13, 0.17), 0.1, 0.7))
		d += 4.5
	for i in 16:
		_person(Road.point(z + rng.randf_range(-17, 17), rng.randf_range(7.5, 11.5), -0.03))
	_sign(z + 24, 9.0, 4.2, title, Color(0, 0.35, 0.22), Color.WHITE, 8.0, 0.6)

func _toll() -> void:
	var white := Lib.mat(Color(0.85, 0.85, 0.83), 0.6)
	var blue := Lib.mat(Color(0.05, 0.18, 0.45), 0.4)
	for s in [-1.0, 1.0]:
		_side(TOLL_Z, s * 6.2, 2.7, Vector3(0.5, 5.6, 0.5), white, true)
		_side(TOLL_Z + 5, s * 6.8, 1.2, Vector3(2, 2.5, 2.5), blue, true)
	_side(TOLL_Z, 0.0, 5.7, Vector3(14, 0.9, 6), blue)
	Lib.label(self, "টোল প্লাজা  •  TOLL - STOP", Road.point(TOLL_Z - 3.05, 0, 5.7), 0.6, Color.WHITE, PI)
	barrier = Node3D.new()
	barrier.position = Road.point(TOLL_Z, 5.4, 1.1)
	add_child(barrier)
	for i in 6:
		Lib.box(barrier, Vector3(-0.45 - i * 0.88, 0, 0), Vector3(0.88, 0.13, 0.13), Lib.mat(Color(0.85, 0.05, 0.05) if i % 2 == 0 else Color(0.9, 0.9, 0.9), 0.5))
	var body := StaticBody3D.new()
	barrier_shape = CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(5.3, 0.14, 0.14)
	barrier_shape.shape = shape
	barrier_shape.position = Vector3(-2.65, 0, 0)
	body.add_child(barrier_shape)
	barrier.add_child(body)

func _house(z: float, lateral: float) -> void:
	var tints := [Color(1.1, 0.95, 0.7), Color(1.2, 1.2, 1.1), Color(0.7, 1.0, 1.1), Color(1.0, 0.8, 0.7)]
	var tint: Color = tints[rng.randi() % tints.size()]
	var wall := Lib.tex("concrete", 2.5, tint * 0.6, tint)
	var tin := Lib.tex("tin", 2.0, Color(0.45, 0.47, 0.5), Color.WHITE, 0.45)
	var a := Road.yaw(z)
	var w := rng.randf_range(4, 6)
	var l := rng.randf_range(5, 8)
	_side(z, lateral, Road.GROUND + 1.4, Vector3(w, 2.8, l), wall, true)
	var p := Road.point(z, lateral)
	p.y = Road.GROUND + 3.25
	for s in [-1.0, 1.0]:
		_block(p + Basis(Vector3.UP, a) * Vector3(s * w * 0.27, 0, 0), Vector3(w * 0.62, 0.07, l + 0.7), tin, a, false, -s * 0.38)
	var face := lateral - signf(lateral) * (w / 2 + 0.03)
	_side(z, face, Road.GROUND + 0.95, Vector3(0.06, 1.9, 0.9), Lib.mat(Color(0.18, 0.1, 0.05)))
	for d in [-l * 0.3, l * 0.3]:
		_side(z + d, face, Road.GROUND + 1.55, Vector3(0.06, 0.9, 0.9), Lib.mat(Color(0.07, 0.11, 0.14), 0.1, 0.6))

func _villages() -> void:
	for span in [Vector2(620, 1300), Vector2(1950, 2150), Vector2(2650, 2950), Vector2(180, 380)]:
		var z: float = span.x
		while z < span.y:
			for s in [-1.0, 1.0]:
				if rng.randf() < 0.7:
					_house(z + rng.randf_range(-5, 5), s * rng.randf_range(14, 26))
			z += 19.0

func _bazar() -> void:
	var names := ["ভাই ভাই স্টোর", "চা ঘর", "হোটেল ও রেস্তোরাঁ", "ফার্মেসী", "মোবাইল রিচার্জ", "মিষ্টান্ন ভাণ্ডার", "টায়ার মেরামত"]
	var awnings := [Color(0.75, 0.1, 0.07), Color(0.07, 0.3, 0.6), Color(0.85, 0.55, 0.03), Color(0.05, 0.4, 0.2)]
	var walls := [Lib.tex("brick", 2.0, Color(0.6, 0.3, 0.2)), Lib.tex("concrete", 2.5, Color(0.7, 0.65, 0.55), Color(1.2, 1.1, 0.9))]
	var n := 0
	var z := 2180.0
	while z < 2380.0:
		for s in [-1.0, 1.0]:
			var h := rng.randf_range(3.6, 6.8)
			_side(z, s * 12.5, Road.GROUND + h / 2, Vector3(4, h, 7.6), walls[n % 2], true)
			_side(z, s * 9.9, Road.GROUND + 2.75, Vector3(1.4, 0.08, 7.4), Lib.mat(awnings[n % 4], 0.7))
			_side(z, s * 10.47, Road.GROUND + 1.25, Vector3(0.05, 2.3, 6.4), Lib.mat(Color(0.1, 0.08, 0.07)))
			var p := Road.point(z, s * 10.42)
			p.y = Road.GROUND + 3.25
			_block(p + Vector3(s * 0.03, 0, 0), Vector3(0.04, 0.75, 6.6), Lib.mat(awnings[(n + 1) % 4], 0.5), Road.yaw(z))
			Lib.label(self, names[n % names.size()], p + Vector3(-s * 0.02, 0, 0), 0.5, Color.WHITE, Road.yaw(z) - s * PI / 2)
			if n % 2 == 0:
				var q := Road.point(z + rng.randf_range(-3, 3), s * 9.0)
				q.y = Road.GROUND
				_person(q)
			n += 1
		z += 9.0

func _fuel_station() -> void:
	var red := Lib.mat(Color(0.7, 0.05, 0.04), 0.35)
	_side(FUEL_Z, 11.5, -0.76, Vector3(12.6, 1.5, 30), Lib.tex("concrete", 3.0, Color(0.4, 0.4, 0.4)), true)
	for d in [-8.0, 8.0]:
		_side(FUEL_Z + d, 13.0, 2.2, Vector3(0.35, 4.5, 0.35), red, true)
	_side(FUEL_Z, 11.5, 4.6, Vector3(9, 0.4, 20), red)
	for d in [-4.0, 4.0]:
		_side(FUEL_Z + d, 13.0, 0.7, Vector3(0.7, 1.4, 1), Lib.mat(Color(0.88, 0.88, 0.88), 0.3, 0.3), true)
	_sign(FUEL_Z - 40, 8.0, 3.0, "ফুয়েল স্টেশন\nStop here to refuel", Color(0.6, 0.04, 0.04), Color.WHITE, 5.0, 0.45)

func _signs() -> void:
	var green := Color(0.02, 0.3, 0.16)
	var yellow := Color(0.95, 0.72, 0.05)
	_sign(110, 8.0, 2.6, "N1  চট্টগ্রাম\nCHATTOGRAM", green, Color.WHITE, 5.5, 0.5)
	_sign(330, 8.0, 2.6, "সামনে টোল প্লাজা", yellow, Color.BLACK, 5.0, 0.55)
	_sign(650, 8.0, 2.6, "গ্রাম এলাকা  ৪০", Color(0.9, 0.9, 0.9), Color.BLACK, 4.5, 0.55)
	_sign(Road.RIVER_A - 190, 9.0, 2.8, "মেঘনা সেতু\nMEGHNA BRIDGE", green, Color.WHITE, 5.0, 0.5)
	_sign(2080, 8.0, 2.6, "বাজার - ধীরে চালান", yellow, Color.BLACK, 5.5, 0.55)
	_sign(2900, 8.0, 2.6, "বাস স্টপ ২০০ মি.", green, Color.WHITE, 4.5, 0.55)
	_sign(260, -14.0, 5.0, "শাপলা চা", Color(0.45, 0.05, 0.3), Color.WHITE, 7.0, 1.1)

func _poles() -> void:
	var concrete := Lib.mat(Color(0.45, 0.44, 0.42), 0.9)
	var wire := Lib.mat(Color(0.04, 0.04, 0.04), 0.6)
	var z := 90.0
	while z < Road.END - 80:
		if not _in_river(z) and not _in_river(z + 35) and absf(z - TOLL_Z) > 40:
			var p := Road.point(z, -7.6 - Road.y(z))
			var q := Road.point(z + 35, -7.6 - Road.y(z + 35))
			_add(Lib.cyl_mesh(0.17, 9.5, 8, 0.11), Transform3D(Basis.IDENTITY, Vector3(p.x, 3.25, p.z)), concrete)
			_block(Vector3(p.x, 7.7, p.z), Vector3(1.5, 0.1, 0.1), concrete)
			for dx in [-0.65, 0.0, 0.65]:
				var mid := Vector3((p.x + q.x) / 2 + dx, 7.7, (p.z + q.z) / 2)
				_block(mid, Vector3(0.025, 0.025, 35.0), wire, atan2(q.x - p.x, q.z - p.z))
		z += 35.0

# ---------- vegetation ----------

func _leaf_material(color: Color, long_leaf: bool) -> StandardMaterial3D:
	var img := Image.create(256, 256, false, Image.FORMAT_RGBA8)
	img.fill(Color(color.r, color.g, color.b, 0.0))
	var r := RandomNumberGenerator.new()
	r.seed = 5
	if long_leaf:
		# A palm frond: stem along V with leaflets.
		for y in range(0, 256, 1):
			var half := int(110.0 * sin(PI * clampf(y / 255.0, 0.05, 0.97)))
			for dx in range(-half, half):
				if (y + absi(dx) / 2) % 11 < 7 or absi(dx) < 4:
					img.set_pixel(128 + dx, y, color.darkened(r.randf_range(0.0, 0.35)))
	else:
		for i in 520:
			var c := Vector2(128, 128) + Vector2.from_angle(r.randf() * TAU) * sqrt(r.randf()) * 112.0
			var dir := Vector2.from_angle(r.randf() * TAU)
			var shade := color.darkened(r.randf_range(0.0, 0.45)).lightened(r.randf_range(0.0, 0.18))
			for y in range(-11, 12):
				for x in range(-11, 12):
					var d := Vector2(x, y)
					var along := d.dot(dir) / 11.0
					var across := d.dot(dir.orthogonal()) / 5.0
					if along * along + across * across <= 1.0:
						var q := Vector2i(c + d)
						if q.x >= 0 and q.y >= 0 and q.x < 256 and q.y < 256:
							img.set_pixelv(q, shade)
	img.generate_mipmaps()
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.35
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.9
	m.backlight_enabled = true
	m.backlight = color * 0.5
	return m

func _card(st: SurfaceTool, base: Vector3, right: Vector3, up: Vector3) -> void:
	var uv := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
	var p := [base - right, base + right, base + right + up, base - right + up]
	for i in [0, 2, 1, 0, 3, 2]:
		st.set_uv(uv[i])
		# Normals point mostly upward so foliage is lit evenly.
		st.set_normal((p[i] * Vector3(0.15, 0.0, 0.15) + Vector3.UP).normalized())
		st.add_vertex(p[i])

func _foliage_kinds() -> Dictionary:
	var out := {}
	var r := RandomNumberGenerator.new()
	r.seed = 11
	for entry in [["tree", Color(0.17, 0.38, 0.09)], ["tree2", Color(0.27, 0.45, 0.1)]]:
		var st := Lib.begin()
		for i in 34:
			var dir := Vector3(r.randf_range(-1, 1), r.randf_range(-0.7, 1), r.randf_range(-1, 1)).normalized()
			var c := Vector3(0, 4.6, 0) + dir * Vector3(2.2, 1.7, 2.2) * r.randf_range(0.45, 1.0)
			var right := Vector3.RIGHT.rotated(Vector3.UP, r.randf() * TAU) * 1.05
			_card(st, c - Vector3(0, 1.0, 0), right, Vector3(r.randf_range(-0.5, 0.5), 2.0, r.randf_range(-0.5, 0.5)))
		var mesh := st.commit()
		mesh.surface_set_material(0, _leaf_material(entry[1], false))
		out[entry[0]] = mesh
	var palm := Lib.begin()
	for i in 10:
		var a := i * TAU / 10.0 + r.randf_range(-0.2, 0.2)
		var dir := Vector3(sin(a), 0, cos(a))
		var right := dir.cross(Vector3.UP) * 0.65
		_card(palm, Vector3(0, 7.5, 0), right, dir * 1.7 + Vector3(0, 0.8, 0))
		var tip := Vector3(0, 7.5, 0) + dir * 1.7 + Vector3(0, 0.8, 0)
		_card(palm, tip, right * 0.8, dir * 1.4 + Vector3(0, -0.7, 0))
	var pm := palm.commit()
	pm.surface_set_material(0, _leaf_material(Color(0.2, 0.42, 0.1), true))
	out["palm"] = pm
	var tuft := Lib.begin()
	for i in 3:
		_card(tuft, Vector3.ZERO, Vector3.RIGHT.rotated(Vector3.UP, i * PI / 3) * 0.45, Vector3(0, 0.55, 0))
	var tm := tuft.commit()
	tm.surface_set_material(0, _leaf_material(Color(0.28, 0.46, 0.1), true))
	out["tuft"] = tm
	return out

func _plant(kind: String, p: Vector3, scale_by: float) -> void:
	var key := [floori(p.z / 200.0), kind]
	if not foliage.has(key):
		foliage[key] = []
	foliage[key].append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * scale_by), p))

func _tree(p: Vector3, palm: bool) -> void:
	var trunk := Lib.mat(Color(0.23, 0.16, 0.09), 0.95)
	var s := rng.randf_range(0.8, 1.25)
	var h := (7.6 if palm else 3.8) * s
	_add(Lib.cyl_mesh(0.22 * s, h, 7, 0.12 * s), Transform3D(Basis.IDENTITY, p + Vector3(0, h / 2, 0)), trunk)
	_plant("palm" if palm else ("tree" if rng.randf() < 0.6 else "tree2"), p, s)

func _vegetation() -> void:
	var z := Road.START
	while z < Road.END:
		for s in [-1.0, 1.0]:
			var busy := _in_river(z) or absf(z - 40) < 35 or absf(z - TOLL_Z) < 20 or absf(z - FUEL_Z) < 45 \
				or absf(z - DEST_Z) < 35 or (z > 2170 and z < 2390)
			if busy:
				continue
			var p := Road.point(z + rng.randf_range(-4, 4), s * (rng.randf_range(8.8, 11.5) + Road.y(z)))
			p.y = Road.GROUND
			_tree(p, rng.randf() < 0.25)
			for i in 3:
				var far := Road.point(z + rng.randf_range(-6, 6), s * rng.randf_range(28, 130))
				far.y = Road.GROUND
				if rng.randf() < 0.55:
					_tree(far, rng.randf() < 0.45)
		z += 11.0
	z = Road.START
	while z < Road.END:
		if not _in_river(z) and absf(z - 40) > 25 and absf(z - TOLL_Z) > 12 and absf(z - FUEL_Z) > 20 and absf(z - DEST_Z) > 25:
			for s in [-1.0, 1.0]:
				for i in 3:
					var lat := rng.randf_range(0.15, 1.8)
					var p := Road.point(z + rng.randf_range(0, 2.5), s * (Road.HALF + lat))
					p.y = lerpf(Road.y(z), Road.GROUND, lat / (2.0 + Road.y(z))) - 0.08
					_plant("tuft", p, rng.randf_range(0.6, 1.2))
		z += 2.5

# ---------- gameplay ----------

func update_for(bus: Bus, delta: float) -> void:
	var to_toll := TOLL_Z - bus.global_position.z
	if bus.speed_kmh() < 1.0 and to_toll > 3.0 and to_toll < 18.0:
		barrier_target = -1.48
	elif to_toll < -12.0 or to_toll > 40.0:
		barrier_target = 0.0
	barrier.rotation.z = move_toward(barrier.rotation.z, barrier_target, delta * 0.9)

func refuelling(bus: Bus) -> bool:
	var p := bus.global_position
	return bus.speed_kmh() < 1.0 and absf(p.z - FUEL_Z) < 15.0 and p.x - Road.x(p.z) > 4.0 and bus.fuel < Bus.TANK

func arrived(bus: Bus) -> bool:
	return bus.speed_kmh() < 1.0 and absf(bus.global_position.z - DEST_Z) < 25.0
