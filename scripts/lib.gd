class_name Lib
# Materials, mesh helpers and static-geometry batching.

static var _cache := {}
static var _font: Font

static func mat(color: Color, rough := 0.8, metal := 0.0) -> StandardMaterial3D:
	var key := "%s_%s_%s" % [color.to_html(), rough, metal]
	if not _cache.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = rough
		m.metallic = metal
		_cache[key] = m
	return _cache[key]

# A downloaded texture, or null if the build could not fetch it.
static func tex(file: String) -> Texture2D:
	var path := "res://assets/dl/" + file
	return load(path) if ResourceLoader.exists(path) else null

# Weathered painted steel: grime, rust patches, rust streaks and plate seams.
static func worn(color: Color, size := 14.0, rough := 0.55, strength := 0.22) -> ShaderMaterial:
	var key := "worn_%s_%s_%s" % [color.to_html(), size, strength]
	if not _cache.has(key):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/steel.gdshader")
		m.set_shader_parameter("paint", color)
		m.set_shader_parameter("roughness_paint", rough)
		m.set_shader_parameter("wear", clampf(strength * 2.2, 0.15, 1.0))
		rust_maps(m)
		_cache[key] = m
	return _cache[key]

static func rust_maps(m: ShaderMaterial) -> void:
	if not _cache.has("grime"):
		_cache["grime"] = noise_tex(0.02, false, 512)
	m.set_shader_parameter("grime_noise", _cache["grime"])
	var t := tex("rust_diff.jpg")
	if t:
		m.set_shader_parameter("rust_map", t)
		m.set_shader_parameter("has_rust", true)

# A photographed surface projected in world metres.
static func pbr(name: String, tint: Color, size: float, rough := 0.85) -> StandardMaterial3D:
	var key := "pbr_%s_%s_%s" % [name, tint.to_html(), size]
	if not _cache.has(key):
		var m := StandardMaterial3D.new()
		m.roughness = rough
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE / size
		var d := tex(name + "_diff.jpg")
		if d:
			m.albedo_color = tint
			m.albedo_texture = d
			var n := tex(name + "_nor.jpg")
			if n:
				m.normal_enabled = true
				m.normal_texture = n
		else:
			m.albedo_color = tint * Color(0.55, 0.55, 0.53)
		_cache[key] = m
	return _cache[key]

static func noise_tex(freq: float, normal: bool, size := 512, bump := 6.0) -> NoiseTexture2D:
	var n := FastNoiseLite.new()
	n.frequency = freq
	n.fractal_octaves = 4
	var t := NoiseTexture2D.new()
	t.width = size
	t.height = size
	t.noise = n
	t.seamless = true
	t.as_normal_map = normal
	t.bump_strength = bump
	t.generate_mipmaps = true
	return t

static func lamp(color: Color, energy := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color.darkened(0.5)
	m.roughness = 0.2
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = energy
	return m

static func node(parent: Node, mesh: Mesh, m: Material, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi

static func box_mesh(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b

static func cyl_mesh(radius: float, height: float, sides := 20, top := -1.0) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.bottom_radius = radius
	c.top_radius = radius if top < 0.0 else top
	c.height = height
	c.radial_segments = sides
	c.rings = 1
	return c

# Merges many static pieces into one mesh per material.
class Batch:
	var tools := {}
	var unit := Lib.box_mesh(Vector3.ONE)

	func add(mesh: Mesh, xf: Transform3D, m: Material) -> void:
		if not tools.has(m):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			tools[m] = st
		tools[m].append_from(mesh, 0, xf)

	func box(pos: Vector3, size: Vector3, m: Material, rot := Vector3.ZERO) -> void:
		add(unit, Transform3D(Basis.from_euler(rot) * Basis.from_scale(size), pos), m)

	func cyl(pos: Vector3, radius: float, height: float, m: Material, rot := Vector3.ZERO, top := -1.0) -> void:
		add(Lib.cyl_mesh(radius, height, 14, top), Transform3D(Basis.from_euler(rot), pos), m)

	# A straight bar between two points.
	func beam(a: Vector3, b: Vector3, thick: float, m: Material) -> void:
		var d := b - a
		var up := Vector3.UP if absf(d.normalized().y) < 0.99 else Vector3.RIGHT
		var basis := Basis.looking_at(d.normalized(), up)
		add(unit, Transform3D(basis * Basis.from_scale(Vector3(thick, thick, d.length())), (a + b) / 2.0), m)

	func commit(parent: Node) -> void:
		for m in tools:
			var mi := MeshInstance3D.new()
			mi.mesh = tools[m].commit()
			mi.material_override = m
			parent.add_child(mi)

static func font() -> Font:
	if _font:
		return _font
	_font = ThemeDB.fallback_font
	var path := "res://assets/dl/bangla.ttf"
	if ResourceLoader.exists(path):
		_font = load(path)
		_font.fallbacks = [ThemeDB.fallback_font]
	return _font

static func label(parent: Node, text: String, pos: Vector3, height: float, color: Color, yaw := 0.0) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = font()
	l.font_size = 96
	l.pixel_size = height / 96.0
	l.modulate = color
	l.outline_size = 0
	l.double_sided = false
	l.position = pos
	l.rotation.y = yaw
	parent.add_child(l)
	return l
