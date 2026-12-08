class_name Geo
# Real-world geography: coastline (Natural Earth), ports and shipping lanes (searoute).

const M_LAT := 110540.0
const M_LON := 111320.0
const NM := 1852.0

static var ports: Array = []
static var routes := {}
static var _edges := PackedFloat64Array()      # x1, y1, x2, y2
static var _bands: Array = []                  # one PackedInt32Array per 0.25 degree of latitude

static func load_data() -> void:
	if not ports.is_empty():
		return
	var j: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/ports.json"))
	ports = j.ports
	routes = j.routes
	var f := FileAccess.open("res://data/land.bin", FileAccess.READ)
	var rings := f.get_32()
	var lists: Array = []
	lists.resize(720)
	for i in 720:
		lists[i] = []
	var e := 0
	for r in rings:
		var n := f.get_32()
		var raw := f.get_buffer(n * 8).to_int32_array()
		for k in n - 1:
			var y1 := raw[k * 2 + 1] / 1000.0
			var y2 := raw[k * 2 + 3] / 1000.0
			if y1 == y2:
				continue
			_edges.append_array(PackedFloat64Array([raw[k * 2] / 1000.0, y1, raw[k * 2 + 2] / 1000.0, y2]))
			for b in range(_band(minf(y1, y2)), _band(maxf(y1, y2)) + 1):
				lists[b].append(e)
			e += 1
	for i in 720:
		_bands.append(PackedInt32Array(lists[i]))

static func _band(lat: float) -> int:
	return clampi(int((lat + 90.0) * 4.0), 0, 719)

# Sorted longitudes where the coastline crosses a given latitude.
static func crossings(lat: float) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	for e in _bands[_band(lat)]:
		var y1 := _edges[e * 4 + 1]
		var y2 := _edges[e * 4 + 3]
		if (y1 > lat) != (y2 > lat):
			var x1 := _edges[e * 4]
			out.append(x1 + (lat - y1) / (y2 - y1) * (_edges[e * 4 + 2] - x1))
	out.sort()
	return out

static func raw_land(lon: float, lat: float) -> bool:
	return crossings(lat).bsearch(wrap_lon(lon)) % 2 == 1

static func wrap_lon(l: float) -> float:
	return fposmod(l + 180.0, 360.0) - 180.0

# Metres east (x) and south (z) of the origin.
static func offset(lon0: float, lat0: float, lon: float, lat: float) -> Vector3:
	return Vector3(wrap_lon(lon - lon0) * M_LON * cos(deg_to_rad(lat0)), 0.0, -(lat - lat0) * M_LAT)

static func distance(lon0: float, lat0: float, lon1: float, lat1: float) -> float:
	var a := sin(deg_to_rad(lat1 - lat0) / 2.0)
	var b := sin(deg_to_rad(wrap_lon(lon1 - lon0)) / 2.0)
	var h := a * a + cos(deg_to_rad(lat0)) * cos(deg_to_rad(lat1)) * b * b
	return 2.0 * 6371000.0 * asin(minf(1.0, sqrt(h)))

# Compass bearing in radians, 0 = north, clockwise.
static func bearing(lon0: float, lat0: float, lon1: float, lat1: float) -> float:
	var o := offset(lon0, (lat0 + lat1) / 2.0, lon1, lat1)
	o.z = -(lat1 - lat0) * M_LAT
	return fposmod(atan2(o.x, -o.z), TAU)

static func port(id: String) -> Dictionary:
	for p in ports:
		if p.id == id:
			return p
	return ports[0]

static func route(from: String, to: String) -> Route:
	var pts: Array
	if routes.has(from + ">" + to):
		pts = routes[from + ">" + to]
	else:
		pts = routes[to + ">" + from].duplicate()
		pts.reverse()
	return Route.new(pts)
