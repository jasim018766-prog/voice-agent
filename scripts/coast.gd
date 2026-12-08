class_name Coast
extends Node3D
# 3D terrain around the ship, rasterised from the real coastline on a worker thread.
# The same grid feeds the radar and the electronic chart.

const N := 160
const CELL := 180.0
const SPAN := N * CELL

var lon := 999.0          # centre of the current window
var lat := 999.0
var land := PackedByteArray()
var dist := PackedInt32Array()   # cells to the nearest water
var texture: ImageTexture        # land mask, north up
var route: Route
var keep_clear: Array = []       # [lon, lat] harbour positions
var _task := -1
var _result := {}
var _mesh := MeshInstance3D.new()
var _trees := MultiMeshInstance3D.new()
var _mat := ShaderMaterial.new()
var _tree_mesh: ArrayMesh
var _stale := false

func _ready() -> void:
	_mat.shader = load("res://shaders/terrain.gdshader")
	_mat.set_shader_parameter("grime_noise", Lib.noise_tex(0.016, false, 512))
	if Lib.tex("grass_diff.jpg") and Lib.tex("sand_diff.jpg") and Lib.tex("rock_diff.jpg"):
		for k in ["grass", "sand", "rock"]:
			_mat.set_shader_parameter(k, Lib.tex(k + "_diff.jpg"))
		_mat.set_shader_parameter("photo", true)
	_tree_mesh = _canopy()
	add_child(_mesh)
	add_child(_trees)

# A ragged clump of foliage rather than a smooth ball.
func _canopy() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 70:
		var c := Vector3(rng.randfn(), rng.randfn() * 0.7, rng.randfn()).limit_length(2.0) * 2.8
		var out := (c + Vector3(0, 2.0, 0)).normalized()
		var a := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized() * rng.randf_range(1.4, 2.4)
		var b := a.cross(out).normalized() * rng.randf_range(1.2, 2.0)
		var shade := clampf(0.55 + c.y * 0.12 + rng.randf_range(-0.15, 0.15), 0.25, 1.0)
		for v in [c + a, c + b, c - a * 0.6 - b * 0.7]:
			st.set_color(Color(shade, shade, shade))
			st.set_normal(out)
			st.add_vertex(v)
	return st.commit()

func invalidate() -> void:
	_stale = true

func busy() -> bool:
	return _task >= 0

func update(slon: float, slat: float) -> void:
	if _task >= 0 and WorkerThreadPool.is_task_completed(_task):
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_apply()
	var moved := Geo.offset(lon, lat, slon, slat).length() if lon < 900.0 else INF
	if _task < 0 and (moved > 2800.0 or _stale):
		_stale = false
		_task = WorkerThreadPool.add_task(_build.bind(slon, slat))
	if lon < 900.0:
		position = Geo.offset(slon, slat, lon, lat)
		visible = position.length() < SPAN

func _exit_tree() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1

func _build(clon: float, clat: float) -> void:
	var mlon := Geo.M_LON * cos(deg_to_rad(clat))
	var mask := PackedByteArray()
	mask.resize(N * N)
	var half := SPAN / 2.0
	for j in N:
		var y := clat + (half - (j + 0.5) * CELL) / Geo.M_LAT
		var cross := Geo.crossings(clampf(y, -89.9, 89.9))
		var k := 0
		var x0 := clon - half / mlon
		k = cross.bsearch(Geo.wrap_lon(x0))
		var prev := Geo.wrap_lon(x0)
		for i in N:
			var x := Geo.wrap_lon(clon + (-half + (i + 0.5) * CELL) / mlon)
			if x < prev:
				k = 0
			prev = x
			while k < cross.size() and cross[k] < x:
				k += 1
			mask[j * N + i] = k % 2
	# Keep the shipping lane and harbours navigable (canals and rivers are narrower than the data).
	if route:
		for s in route.at.size() - 1:
			var a := Geo.offset(clon, clat, route.lon[s], route.lat[s])
			var b := Geo.offset(clon, clat, route.lon[s + 1], route.lat[s + 1])
			if minf(a.x, b.x) > half or maxf(a.x, b.x) < -half or minf(a.z, b.z) > half or maxf(a.z, b.z) < -half:
				continue
			var steps := int(a.distance_to(b) / 150.0) + 1
			for q in steps + 1:
				_clear(mask, a.lerp(b, float(q) / steps), 330.0)
	for p in keep_clear:
		var o := Geo.offset(clon, clat, p[0], p[1])
		if absf(o.x) < half + 900.0 and absf(o.z) < half + 900.0:
			_clear(mask, o, 750.0)
	# Distance inland, two-pass.
	var d := PackedInt32Array()
	d.resize(N * N)
	for c in N * N:
		d[c] = 99 if mask[c] else 0
	for j in N:
		for i in N:
			var c := j * N + i
			if i > 0: d[c] = mini(d[c], d[c - 1] + 1)
			if j > 0: d[c] = mini(d[c], d[c - N] + 1)
	for j in range(N - 1, -1, -1):
		for i in range(N - 1, -1, -1):
			var c := j * N + i
			if i < N - 1: d[c] = mini(d[c], d[c + 1] + 1)
			if j < N - 1: d[c] = mini(d[c], d[c + N] + 1)
	var noise := FastNoiseLite.new()
	noise.seed = 11
	noise.frequency = 0.0009
	noise.fractal_octaves = 4
	var ox := fposmod(clon * mlon, 100000.0)
	var oz := fposmod(-clat * Geo.M_LAT, 100000.0)
	var arid := (clon > 30.0 and clon < 66.0 and clat > 11.0 and clat < 34.0) or (clon > -20.0 and clon < 35.0 and clat > 15.0 and clat < 33.0)
	var h := PackedFloat32Array()
	h.resize(N * N)
	var col := PackedColorArray()
	col.resize(N * N)
	var trees: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2(snappedf(clon, 0.01), snappedf(clat, 0.01)))
	for j in N:
		for i in N:
			var c := j * N + i
			var x := -half + (i + 0.5) * CELL
			var z := -half + (j + 0.5) * CELL
			var nz := noise.get_noise_2d(ox + x, oz + z)
			if mask[c] == 0:
				h[c] = -7.0
				col[c] = Color(0.5, 0.44, 0.31, 1.0)
				continue
			var inland := mini(d[c], 14)
			h[c] = 3.0 + maxf(0.0, inland - 1) * 9.0 * clampf(0.45 + nz * 1.6, 0.0, 1.4)
			var green := Color(0.17, 0.3, 0.12).lerp(Color(0.36, 0.43, 0.18), clampf(nz * 2.0 + 0.5, 0.0, 1.0))
			if arid:
				green = Color(0.62, 0.5, 0.32).lerp(Color(0.75, 0.64, 0.45), clampf(nz * 2.0 + 0.5, 0.0, 1.0))
			if d[c] <= 1:
				col[c] = Color(0.72, 0.64, 0.45).lerp(green, 0.25)
			else:
				col[c] = green.lerp(Color(0.38, 0.34, 0.28), clampf((h[c] - 70.0) / 70.0, 0.0, 1.0))
			col[c].a = 1.0 if (arid or d[c] <= 1) else 0.0
			if abs(float(clat)) > 66.0:
				col[c] = Color(0.85, 0.88, 0.9, 1.0)
			if not arid and d[c] >= 1 and d[c] < 9 and Vector2(x, z).length() < 6500.0:
				for t in 5:
					if rng.randf() < 0.55 + nz:
						var s := rng.randf_range(0.7, 1.5)
						trees.append(Transform3D(Basis.from_scale(Vector3(s, s * rng.randf_range(0.8, 1.4), s)),
							Vector3(x + rng.randf_range(-85, 85), h[c] + 3.0 * s - 1.0, z + rng.randf_range(-85, 85))))
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var idx := PackedInt32Array()
	for j in N:
		for i in N:
			var c := j * N + i
			var l := h[j * N + maxi(i - 1, 0)]
			var r := h[j * N + mini(i + 1, N - 1)]
			var u := h[maxi(j - 1, 0) * N + i]
			var v := h[mini(j + 1, N - 1) * N + i]
			verts.append(Vector3(-half + (i + 0.5) * CELL, h[c], -half + (j + 0.5) * CELL))
			normals.append(Vector3(l - r, 2.0 * CELL * 0.6, u - v).normalized())
			colors.append(col[c])
	for j in N - 1:
		for i in N - 1:
			var a := j * N + i
			if mask[a] or mask[a + 1] or mask[a + N] or mask[a + N + 1]:
				idx.append_array(PackedInt32Array([a, a + 1, a + N + 1, a, a + N + 1, a + N]))
	var img_data := PackedByteArray()
	img_data.resize(N * N)
	for c in N * N:
		img_data[c] = 255 if mask[c] else 0
	_result = {"lon": clon, "lat": clat, "mask": mask, "dist": d, "verts": verts, "normals": normals,
		"colors": colors, "idx": idx, "trees": trees, "img": img_data}

func _clear(mask: PackedByteArray, at: Vector3, radius: float) -> void:
	var half := SPAN / 2.0
	var i0 := int((at.x + half - radius) / CELL)
	var i1 := int((at.x + half + radius) / CELL)
	var j0 := int((at.z + half - radius) / CELL)
	var j1 := int((at.z + half + radius) / CELL)
	for j in range(maxi(j0, 0), mini(j1 + 1, N)):
		for i in range(maxi(i0, 0), mini(i1 + 1, N)):
			var p := Vector2(-half + (i + 0.5) * CELL - at.x, -half + (j + 0.5) * CELL - at.z)
			if p.length() < radius:
				mask[j * N + i] = 0

func _apply() -> void:
	var r := _result
	lon = r.lon
	lat = r.lat
	land = r.mask
	dist = r.dist
	texture = ImageTexture.create_from_image(Image.create_from_data(N, N, false, Image.FORMAT_L8, r.img))
	if r.idx.is_empty():
		_mesh.mesh = null
	else:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = r.verts
		arrays[Mesh.ARRAY_NORMAL] = r.normals
		arrays[Mesh.ARRAY_COLOR] = r.colors
		arrays[Mesh.ARRAY_INDEX] = r.idx
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		_mesh.mesh = m
		_mesh.material_override = _mat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	var leaves := StandardMaterial3D.new()
	leaves.vertex_color_use_as_albedo = true
	leaves.cull_mode = BaseMaterial3D.CULL_DISABLED
	leaves.roughness = 0.95
	_tree_mesh.surface_set_material(0, leaves)
	mm.mesh = _tree_mesh
	mm.instance_count = r.trees.size()
	for i in r.trees.size():
		mm.set_instance_transform(i, r.trees[i])
		var v := fposmod(i * 0.618034, 1.0)
		mm.set_instance_color(i, Color(0.05, 0.11, 0.04).lerp(Color(0.15, 0.19, 0.07), v))
	_trees.multimesh = mm
	_result = {}

# Grid cell under a point given relative to the ship; -1 outside the window.
func cell(slon: float, slat: float, rel: Vector3) -> int:
	if lon > 900.0:
		return -1
	var p := rel - Geo.offset(slon, slat, lon, lat)
	var i := floori((p.x + SPAN / 2.0) / CELL)
	var j := floori((p.z + SPAN / 2.0) / CELL)
	if i < 0 or j < 0 or i >= N or j >= N:
		return -1
	return j * N + i

func is_land(slon: float, slat: float, rel: Vector3) -> bool:
	var c := cell(slon, slat, rel)
	return c >= 0 and land[c] == 1

# Simulated echo sounder: deeper further from the coast.
func depth(slon: float, slat: float) -> float:
	var c := cell(slon, slat, Vector3.ZERO)
	if c < 0:
		return 200.0
	for ring in range(1, 14):
		for k in 16:
			var a := TAU * k / 16.0
			if is_land(slon, slat, Vector3(cos(a), 0, sin(a)) * ring * CELL):
				return 11.0 + ring * ring * 1.3
	return 240.0
