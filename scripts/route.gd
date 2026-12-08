class_name Route
# A shipping lane as a polyline, addressed by metres from the start.

var lon := PackedFloat64Array()
var lat := PackedFloat64Array()
var at := PackedFloat64Array()
var length := 0.0

func _init(points: Array) -> void:
	for p in points:
		if not lon.is_empty():
			var d := Geo.distance(lon[-1], lat[-1], p[0], p[1])
			if d < 1.0:
				continue
			length += d
		lon.append(p[0])
		lat.append(p[1])
		at.append(length)

func segment(s: float) -> int:
	return clampi(at.bsearch(s, false) - 1, 0, at.size() - 2)

# [lon, lat, bearing]
func sample(s: float) -> Array:
	s = clampf(s, 0.0, length)
	var i := segment(s)
	var t := (s - at[i]) / maxf(1.0, at[i + 1] - at[i])
	return [Geo.wrap_lon(lon[i] + Geo.wrap_lon(lon[i + 1] - lon[i]) * t), lerpf(lat[i], lat[i + 1], t),
		Geo.bearing(lon[i], lat[i], lon[i + 1], lat[i + 1])]

# Nearest point near the hint distance: [distance along, cross-track metres]
func nearest(plon: float, plat: float, hint: float) -> Array:
	var best := [hint, INF]
	var first := maxi(0, segment(hint) - 3)
	for i in range(first, mini(first + 9, at.size() - 1)):
		var a := Geo.offset(plon, plat, lon[i], lat[i])
		var ab := Geo.offset(plon, plat, lon[i + 1], lat[i + 1]) - a
		var t := clampf(-a.dot(ab) / maxf(1.0, ab.length_squared()), 0.0, 1.0)
		var d := (a + ab * t).length()
		if d < best[1]:
			best = [lerpf(at[i], at[i + 1], t), d]
	return best
