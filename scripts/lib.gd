class_name Lib
# Small helpers: cached materials, primitive meshes, hashing, the Bengali font.

static var _cache := {}

static func mat(color: Color, rough := 0.8, metal := 0.0) -> StandardMaterial3D:
	var key := "%s_%s_%s" % [color.to_html(), rough, metal]
	if not _cache.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.roughness = rough
		m.metallic = metal
		_cache[key] = m
	return _cache[key]

static func glass() -> StandardMaterial3D:
	if not _cache.has("glass"):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.12, 0.2, 0.28, 0.32)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 0.05
		m.metallic = 0.3
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_cache["glass"] = m
	return _cache["glass"]

static func glow(color: Color, energy := 2.0) -> StandardMaterial3D:
	var key := "glow_%s_%s" % [color.to_html(), energy]
	if not _cache.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = color
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = energy
		_cache[key] = m
	return _cache[key]

static func box(parent: Node3D, size: Vector3, pos: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.position = pos
	mi.material_override = m
	parent.add_child(mi)
	return mi

# Cylinder whose axis points along X (a wheel) when axis_x is true, else along Y.
static func cyl(parent: Node3D, radius: float, height: float, pos: Vector3, m: Material, axis_x := false, seg := 16) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = seg
	cm.rings = 1
	mi.mesh = cm
	mi.position = pos
	if axis_x:
		mi.rotation.z = PI * 0.5
	mi.material_override = m
	parent.add_child(mi)
	return mi

static func hash2(x: float, z: float) -> float:
	return fposmod(sin(x * 12.9898 + z * 78.233) * 43758.5453, 1.0)

static func font() -> Font:
	if not _cache.has("font"):
		var f: Font = null
		var path := "res://assets/dl/bangla.ttf"
		if ResourceLoader.exists(path):
			f = load(path)
		_cache["font"] = f if f else ThemeDB.fallback_font
	return _cache["font"]
