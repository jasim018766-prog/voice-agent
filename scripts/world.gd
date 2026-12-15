class_name World
extends Node3D
# Builds Dhaka from data/dhaka.json: ground, roads, buildings, trees. Also answers route and collision queries.

const CELL := 40.0
const ROAD_Y := {"p": 0.05, "s": 0.04, "t": 0.03, "r": 0.02, "v": 0.01}

var route := PackedVector2Array()
var route_cum := PackedFloat32Array()
var route_len := 0.0
var stops: Array = []
var roads: Array = []          # {k, w, m, n, p: PackedVector2Array}
var building_count := 0
var _grid := {}                # Vector2i -> Array of building records [poly, minx, minz, maxx, maxz]
var _hint := 0
var credit := ""

func load_data() -> bool:
	var f := FileAccess.open("res://data/dhaka.json", FileAccess.READ)
	if f == null:
		return false
	var d = JSON.parse_string(f.get_as_text())
	if typeof(d) != TYPE_DICTIONARY:
		return false
	credit = str(d.get("credit", ""))
	for p in d["route"]:
		route.append(Vector2(p[0], p[1]))
	route_cum.append(0.0)
	for i in range(1, route.size()):
		route_cum.append(route_cum[i - 1] + route[i - 1].distance_to(route[i]))
	route_len = route_cum[route_cum.size() - 1]
	for s in d["stops"]:
		stops.append({"name": str(s["name"]), "s": float(s["s"]), "pos": Vector2(s["x"], s["z"])})
	for r in d["roads"]:
		var pts := PackedVector2Array()
		for p in r["p"]:
			var v := Vector2(p[0], p[1])
			if pts.is_empty() or pts[pts.size() - 1].distance_to(v) > 0.3:
				pts.append(v)
		if pts.size() >= 2:
			roads.append({"k": r["k"], "w": float(r["w"]), "m": int(r["m"]), "n": str(r["n"]), "p": pts})
	_buildings = d["bld"]
	return route.size() >= 2

var _buildings: Array = []

func build() -> void:
	_ground()
	_build_roads()
	_build_buildings()
	_build_trees()
	_buildings = []

func _ground() -> void:
	var mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(14000, 14000)
	mi.mesh = pm
	mi.material_override = Lib.mat(Color(0.43, 0.42, 0.35), 1.0)
	mi.position.y = -0.02
	add_child(mi)

# --- roads ---------------------------------------------------------------------------------

func _build_roads() -> void:
	var by := {}   # "k_mode" -> [SurfaceTool, vertex count, half width]
	for r in roads:
		var key := "%s_%d_%d" % [r["k"], r["m"], int(round(r["w"] * 2.0))]
		if not by.has(key):
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			by[key] = {"st": st, "n": 0, "w": r["w"], "m": r["m"]}
		var rec: Dictionary = by[key]
		rec["n"] = _ribbon(rec["st"], rec["n"], r["p"], r["w"], ROAD_Y[r["k"]])
	var sh: Shader = load("res://shaders/road.gdshader")
	for key in by:
		var rec: Dictionary = by[key]
		var mesh: ArrayMesh = (rec["st"] as SurfaceTool).commit()
		var m := ShaderMaterial.new()
		m.shader = sh
		m.set_shader_parameter("half_w", rec["w"] * 0.5)
		m.set_shader_parameter("mode", rec["m"])
		mesh.surface_set_material(0, m)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)

func _ribbon(st: SurfaceTool, base: int, pts: PackedVector2Array, w: float, y: float) -> int:
	var n := pts.size()
	var dist := 0.0
	var count := 0
	for i in n:
		var d: Vector2
		if i == 0:
			d = pts[1] - pts[0]
		elif i == n - 1:
			d = pts[i] - pts[i - 1]
		else:
			d = (pts[i] - pts[i - 1]).normalized() + (pts[i + 1] - pts[i]).normalized()
		d = d.normalized()
		var nrm := Vector2(-d.y, d.x)
		var hw := w * 0.5
		if i > 0:
			dist += pts[i].distance_to(pts[i - 1])
		var l := pts[i] + nrm * hw
		var r := pts[i] - nrm * hw
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(-hw, dist))
		st.add_vertex(Vector3(l.x, y, l.y))
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(hw, dist))
		st.add_vertex(Vector3(r.x, y, r.y))
		count += 2
		if i > 0:
			var o := base + (i - 1) * 2
			st.add_index(o)
			st.add_index(o + 1)
			st.add_index(o + 2)
			st.add_index(o + 1)
			st.add_index(o + 3)
			st.add_index(o + 2)
	return base + count

# --- buildings -----------------------------------------------------------------------------

const PALETTE := [
	Color(0.86, 0.80, 0.66), Color(0.80, 0.55, 0.45), Color(0.72, 0.74, 0.70), Color(0.88, 0.86, 0.80),
	Color(0.78, 0.66, 0.50), Color(0.62, 0.66, 0.72), Color(0.90, 0.78, 0.70), Color(0.66, 0.60, 0.52),
	Color(0.82, 0.82, 0.76), Color(0.70, 0.50, 0.40),
]

func _build_buildings() -> void:
	var chunks := {}
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/facade.gdshader")
	_index_roads()
	for b in _buildings:
		var pts := PackedVector2Array()
		for p in b["p"]:
			pts.append(Vector2(p[0], p[1]))
		if pts.size() >= 3:
			_add_building(chunks, pts, b["h"])
	var osm := building_count
	_fill_city(chunks)
	print("buildings: %d from OpenStreetMap, %d generated to fill the gaps" % [osm, building_count - osm])
	for key in chunks:
		var mesh: ArrayMesh = (chunks[key]["st"] as SurfaceTool).commit()
		mesh.surface_set_material(0, mat)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.visibility_range_end = 700.0
		add_child(mi)

func _add_building(chunks: Dictionary, pts: PackedVector2Array, h: float) -> void:
	var c := pts[0]
	var key := Vector2i(int(floor(c.x / 250.0)), int(floor(c.y / 250.0)))
	if not chunks.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		chunks[key] = {"st": st, "n": 0}
	var rec: Dictionary = chunks[key]
	var col: Color = PALETTE[int(Lib.hash2(c.x, c.y) * PALETTE.size()) % PALETTE.size()]
	rec["n"] = _extrude(rec["st"], rec["n"], pts, h, col)
	_register(pts)
	building_count += 1

# --- road index (for placing generated buildings clear of roads) ---------------------------
var _road_grid := {}

func _index_roads() -> void:
	for r in roads:
		var pts: PackedVector2Array = r["p"]
		var hw: float = r["w"] * 0.5
		for i in range(pts.size() - 1):
			var a := pts[i]
			var b := pts[i + 1]
			var rec := [a, b, hw]
			var mn := Vector2(minf(a.x, b.x), minf(a.y, b.y)) - Vector2(hw, hw)
			var mx := Vector2(maxf(a.x, b.x), maxf(a.y, b.y)) + Vector2(hw, hw)
			for cx in range(int(floor(mn.x / CELL)), int(floor(mx.x / CELL)) + 1):
				for cz in range(int(floor(mn.y / CELL)), int(floor(mx.y / CELL)) + 1):
					var k := Vector2i(cx, cz)
					if not _road_grid.has(k):
						_road_grid[k] = []
					_road_grid[k].append(rec)

func road_clear(p: Vector2, margin: float) -> bool:
	var k := Vector2i(int(floor(p.x / CELL)), int(floor(p.y / CELL)))
	if not _road_grid.has(k):
		return true
	for rec in _road_grid[k]:
		var a: Vector2 = rec[0]
		var ab: Vector2 = rec[1] - a
		var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
		if p.distance_to(a + ab * t) < float(rec[2]) + margin:
			return false
	return true

func _near_route(p: Vector2, limit: float) -> bool:
	for i in range(0, route.size(), 1):
		if p.distance_squared_to(route[i]) < limit * limit:
			return true
	return false

# OpenStreetMap has few buildings here, so add blocks along the streets the way Dhaka really is: dense mid-rises.
func _fill_city(chunks: Dictionary) -> void:
	var made := 0
	for r in roads:
		if made >= 7000:
			break
		var kind: String = r["k"]
		if kind == "v":
			continue
		var pts: PackedVector2Array = r["p"]
		var hw: float = r["w"] * 0.5
		for i in range(pts.size() - 1):
			var a := pts[i]
			var b := pts[i + 1]
			var seg := a.distance_to(b)
			if seg < 1.0:
				continue
			var d := (b - a) / seg
			var nrm := Vector2(-d.y, d.x)
			var t := 3.0
			while t < seg:
				var base := a + d * t
				var lot := 13.0 + Lib.hash2(base.x * 1.3, base.y) * 12.0
				var depth := 14.0 + Lib.hash2(base.y, base.x * 0.7) * 10.0
				if _near_route(base, 260.0):
					for side in [-1.0, 1.0]:
						var setback := 3.5 + Lib.hash2(base.x + side, base.y) * 4.0
						var c: Vector2 = base + nrm * side * (hw + setback + depth * 0.5)
						var hx := d * (lot * 0.46)
						var hz := nrm * (depth * 0.5)
						var quad := PackedVector2Array([c - hx - hz, c + hx - hz, c + hx + hz, c - hx + hz])
						var ok := Lib.hash2(c.x, c.y * 1.7) < 0.9
						if ok:
							for q in quad:
								if blocked(q) or not road_clear(q, 1.5):
									ok = false
									break
						if ok and not blocked(c):
							var hv := Lib.hash2(c.x * 0.37, c.y * 0.91)
							var h := 9.0 + hv * hv * (36.0 if kind != "r" else 18.0)
							_add_building(chunks, quad, h)
							made += 1
				t += lot
	
func _extrude(st: SurfaceTool, base: int, pts: PackedVector2Array, h: float, col: Color) -> int:
	var n := pts.size()
	var area := 0.0
	for i in n:
		var a := pts[i]
		var b := pts[(i + 1) % n]
		area += a.x * b.y - b.x * a.y
	var ring := pts
	if area < 0.0:
		ring = PackedVector2Array()
		for i in range(n - 1, -1, -1):
			ring.append(pts[i])
	var count := 0
	for i in n:
		var a := ring[i]
		var b := ring[(i + 1) % n]
		var e := b - a
		var elen := e.length()
		if elen < 0.05:
			continue
		var nrm := Vector3(e.y, 0.0, -e.x).normalized()
		var corners := [Vector3(a.x, 0.0, a.y), Vector3(b.x, 0.0, b.y), Vector3(b.x, h, b.y), Vector3(a.x, h, a.y)]
		var uvs := [Vector2(0, 0), Vector2(elen, 0), Vector2(elen, h), Vector2(0, h)]
		for k in 4:
			st.set_color(col)
			st.set_normal(nrm)
			st.set_uv(uvs[k])
			st.add_vertex(corners[k])
		var o := base + count
		st.add_index(o)
		st.add_index(o + 1)
		st.add_index(o + 2)
		st.add_index(o)
		st.add_index(o + 2)
		st.add_index(o + 3)
		count += 4
	var tri := Geometry2D.triangulate_polygon(ring)
	if tri.size() >= 3:
		for p in ring:
			st.set_color(col)
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(0, -1))
			st.add_vertex(Vector3(p.x, h, p.y))
		for t in tri:
			st.add_index(base + count + t)
		count += ring.size()
	return base + count

func _register(pts: PackedVector2Array) -> void:
	var mn := pts[0]
	var mx := pts[0]
	for p in pts:
		mn = Vector2(minf(mn.x, p.x), minf(mn.y, p.y))
		mx = Vector2(maxf(mx.x, p.x), maxf(mx.y, p.y))
	var rec := [pts, mn.x, mn.y, mx.x, mx.y]
	for cx in range(int(floor(mn.x / CELL)), int(floor(mx.x / CELL)) + 1):
		for cz in range(int(floor(mn.y / CELL)), int(floor(mx.y / CELL)) + 1):
			var k := Vector2i(cx, cz)
			if not _grid.has(k):
				_grid[k] = []
			_grid[k].append(rec)

# True if the point lies inside a building footprint.
func blocked(p: Vector2) -> bool:
	var k := Vector2i(int(floor(p.x / CELL)), int(floor(p.y / CELL)))
	if not _grid.has(k):
		return false
	for rec in _grid[k]:
		if p.x < rec[1] or p.x > rec[3] or p.y < rec[2] or p.y > rec[4]:
			continue
		if Geometry2D.is_point_in_polygon(p, rec[0]):
			return true
	return false

# --- trees ---------------------------------------------------------------------------------

func _build_trees() -> void:
	var xf: Array = []
	for r in roads:
		if r["k"] == "v":
			continue
		var pts: PackedVector2Array = r["p"]
		var off: float = r["w"] * 0.5 + 2.6
		var acc := 12.0
		for i in range(pts.size() - 1):
			var a := pts[i]
			var b := pts[i + 1]
			var seg := a.distance_to(b)
			var d := (b - a) / maxf(seg, 0.001)
			var nrm := Vector2(-d.y, d.x)
			var t := acc
			while t < seg:
				var base := a + d * t
				for side in [-1.0, 1.0]:
					var q: Vector2 = base + nrm * off * side
					var hsh := Lib.hash2(q.x, q.y)
					if hsh < 0.38 and not blocked(q):
						xf.append(Vector3(q.x, 0.8 + hsh * 0.8, q.y))
				t += 22.0 + Lib.hash2(base.x, base.y) * 18.0
			acc = t - seg
	if xf.size() > 3500:
		xf.resize(3500)
	if xf.is_empty():
		return
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.16
	trunk.bottom_radius = 0.24
	trunk.height = 3.0
	trunk.radial_segments = 6
	trunk.rings = 1
	var crown := SphereMesh.new()
	crown.radius = 2.1
	crown.height = 3.8
	crown.radial_segments = 8
	crown.rings = 4
	var mt := MultiMesh.new()
	mt.transform_format = MultiMesh.TRANSFORM_3D
	mt.mesh = trunk
	mt.instance_count = xf.size()
	var mc := MultiMesh.new()
	mc.transform_format = MultiMesh.TRANSFORM_3D
	mc.mesh = crown
	mc.instance_count = xf.size()
	for i in xf.size():
		var v: Vector3 = xf[i]
		var s := v.y
		mt.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(s, s, s)), Vector3(v.x, 1.5 * s, v.z)))
		mc.set_instance_transform(i, Transform3D(Basis().scaled(Vector3(s, s * 0.9, s)), Vector3(v.x, 4.4 * s, v.z)))
	var mit := MultiMeshInstance3D.new()
	mit.multimesh = mt
	mit.material_override = Lib.mat(Color(0.30, 0.22, 0.15), 1.0)
	mit.visibility_range_end = 400.0
	add_child(mit)
	var mic := MultiMeshInstance3D.new()
	mic.multimesh = mc
	mic.material_override = Lib.mat(Color(0.20, 0.40, 0.16), 1.0)
	mic.visibility_range_end = 400.0
	add_child(mic)

# --- route queries -------------------------------------------------------------------------

# Returns [position Vector2, direction Vector2] at distance s along the route.
func sample(s: float) -> Array:
	s = clampf(s, 0.0, route_len - 0.01)
	var lo := 0
	var hi := route_cum.size() - 1
	while hi - lo > 1:
		var mid := (lo + hi) / 2
		if route_cum[mid] <= s:
			lo = mid
		else:
			hi = mid
	var a := route[lo]
	var b := route[lo + 1]
	var seg := route_cum[lo + 1] - route_cum[lo]
	var t := (s - route_cum[lo]) / maxf(seg, 0.001)
	return [a.lerp(b, t), (b - a).normalized()]

# Distance along the route of the point nearest to p.
func nearest_s(p: Vector2) -> float:
	var best := 1e18
	var best_s := 0.0
	var best_i := _hint
	var lo := maxi(0, _hint - 30)
	var hi := mini(route.size() - 2, _hint + 60)
	for pass_i in 2:
		for i in range(lo, hi + 1):
			var a := route[i]
			var b := route[i + 1]
			var ab := b - a
			var t := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 0.0001), 0.0, 1.0)
			var d := p.distance_to(a + ab * t)
			if d < best:
				best = d
				best_s = route_cum[i] + ab.length() * t
				best_i = i
		if best < 80.0:
			break
		lo = 0
		hi = route.size() - 2
	_hint = best_i
	return best_s

func reset_hint() -> void:
	_hint = 0
