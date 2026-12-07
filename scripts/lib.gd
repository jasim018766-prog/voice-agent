class_name Lib
# Materials, textures and mesh helpers.

static var _cache := {}

static func mat(color: Color, rough := 0.85, metal := 0.0) -> StandardMaterial3D:
	var key := "%s_%s_%s" % [color.to_html(), rough, metal]
	if not _cache.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = rough
		m.metallic = metal
		_cache[key] = m
	return _cache[key]

# Photo texture mapped in world space. `size` is the width in metres of one tile.
static func tex(name: String, size: float, fallback: Color, tint := Color.WHITE, rough := 0.9) -> StandardMaterial3D:
	var key := "tex_%s_%s_%s" % [name, size, tint.to_html()]
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.roughness = rough
	var diff := "res://assets/dl/%s_diff.jpg" % name
	if ResourceLoader.exists(diff):
		m.albedo_texture = load(diff)
		m.albedo_color = tint
		var nor := "res://assets/dl/%s_nor.jpg" % name
		if ResourceLoader.exists(nor):
			m.normal_enabled = true
			m.normal_texture = load(nor)
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3.ONE / size
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	else:
		m.albedo_color = fallback
	_cache[key] = m
	return m

static func paint(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = 0.35
	m.roughness = 0.28
	m.clearcoat_enabled = true
	m.clearcoat_roughness = 0.05
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

static func glass(alpha: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.12, 0.2, 0.24, alpha)
	m.metallic = 0.6
	m.roughness = 0.04
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

static func lamp(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color.darkened(0.45)
	m.roughness = 0.15
	m.emission_enabled = true
	m.emission = color
	m.emission_energy_multiplier = 0.0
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

static func cyl_mesh(radius: float, height: float, sides := 24, top := -1.0) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.bottom_radius = radius
	c.top_radius = radius if top < 0.0 else top
	c.height = height
	c.radial_segments = sides
	c.rings = 1
	return c

static func box(parent: Node, pos: Vector3, size: Vector3, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	return node(parent, box_mesh(size), m, pos, rot)

# Adds a triangle whose visible side faces `out`.
static func tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, out: Vector3) -> void:
	if (b - a).cross(c - a).dot(out) > 0.0:
		var t := b
		b = c
		c = t
	for p in [a, b, c]:
		st.add_vertex(p)

static func quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, out: Vector3) -> void:
	tri(st, a, b, c, out)
	tri(st, a, c, d, out)

static func finish(st: SurfaceTool) -> ArrayMesh:
	st.generate_normals()
	return st.commit()

static func begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st

static func font() -> Font:
	var path := "res://assets/dl/bangla.ttf"
	if ResourceLoader.exists(path):
		var f: Font = load(path)
		f.fallbacks = [ThemeDB.fallback_font]
		return f
	return ThemeDB.fallback_font

static func label(parent: Node, text: String, pos: Vector3, height: float, color: Color, yaw_angle: float) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = font()
	l.font_size = 96
	l.pixel_size = height / 96.0
	l.modulate = color
	l.outline_size = 0
	l.double_sided = false
	l.position = pos
	l.rotation.y = yaw_angle
	parent.add_child(l)
	return l
