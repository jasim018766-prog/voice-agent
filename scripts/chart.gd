class_name Chart
# Draws the world chart and positions on it.

static var texture: Texture2D

static func to_screen(rect: Rect2, clon: float, clat: float, span: float, lon: float, lat: float) -> Vector2:
	var ppd := rect.size.x / span
	return rect.get_center() + Vector2(Geo.wrap_lon(lon - clon) * ppd, -(lat - clat) * ppd)

static func world(ci: CanvasItem, rect: Rect2, clon: float, clat: float, span: float) -> void:
	if not texture:
		texture = load("res://data/chart.png")
	ci.draw_rect(rect, Color(0.05, 0.12, 0.2))
	var ppd := rect.size.x / span
	var tall := rect.size.y / ppd
	var tx := texture.get_width() / 360.0
	var ty := texture.get_height() / 180.0
	var top := minf(90.0, clat + tall / 2.0)
	var bottom := maxf(-90.0, clat - tall / 2.0)
	for k in [-360.0, 0.0, 360.0]:
		var a := maxf(clon - span / 2.0, -180.0 + k)
		var b := minf(clon + span / 2.0, 180.0 + k)
		if b <= a:
			continue
		var dst := Rect2(rect.get_center().x + (a - clon) * ppd, rect.get_center().y - (top - clat) * ppd, (b - a) * ppd, (top - bottom) * ppd)
		ci.draw_texture_rect_region(texture, dst, Rect2((a - k + 180.0) * tx, (90.0 - top) * ty, (b - a) * tx, (top - bottom) * ty))

static func route(ci: CanvasItem, rect: Rect2, clon: float, clat: float, span: float, r: Route, color: Color, width: float) -> void:
	var frame := PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)])
	var prev := to_screen(rect, clon, clat, span, r.lon[0], r.lat[0])
	for i in range(1, r.lon.size()):
		var p := to_screen(rect, clon, clat, span, r.lon[i], r.lat[i])
		if absf(p.x - prev.x) < rect.size.x * 180.0 / span:
			for piece in Geometry2D.intersect_polyline_with_polygon(PackedVector2Array([prev, p]), frame):
				ci.draw_polyline(piece, color, width, true)
		prev = p
