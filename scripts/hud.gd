class_name Hud
extends Control
# Bridge console, instruments and menus in one multi-touch control.

signal action(id: String)

const TEXT := {
	"en": {"title": "SEA TRADER", "sub": "International Cargo Ship Simulator", "continue": "CONTINUE VOYAGE", "office": "CARGO OFFICE", "quit": "QUIT",
		"quality": "GRAPHICS", "language": "ভাষা: বাংলা", "sound": "SOUND", "on": "ON", "off": "OFF", "resume": "RESUME", "menu": "SAVE & MAIN MENU",
		"abandon": "CANCEL CONTRACT ($5,000)", "back": "BACK", "castoff": "ACCEPT & SAIL", "contracts": "CARGO CONTRACTS", "at": "Your ship is at",
		"tap_port": "Tap a port on the map to move your office there", "tons": "t", "container": "Container ship", "tanker": "Oil tanker", "bulk": "Bulk carrier",
		"SOG": "SPEED  kn", "HDG": "HEADING", "DEPTH": "DEPTH  m", "RPM": "ENGINE RPM", "FUEL": "BUNKER", "HULL": "HULL",
		"ap": "AUTO PILOT", "anchor": "ANCHOR", "navl": "NAV LIGHTS", "search": "SEARCH LIGHT", "horn": "HORN", "tl": "◀ BOW", "tr": "BOW ▶",
		"mid": "MIDSHIPS", "rudder": "RUDDER", "telegraph": "ENGINE TELEGRAPH", "camera": "CAMERA", "radar": "RADAR", "chart": "ECDIS CHART",
		"o0": "FULL ASTERN", "o1": "HALF ASTERN", "o2": "SLOW ASTERN", "o3": "STOP", "o4": "DEAD SLOW", "o5": "SLOW AHEAD", "o6": "HALF AHEAD", "o7": "FULL AHEAD",
		"calm": "Calm", "moderate": "Moderate", "rough": "Rough", "storm": "Storm", "dock": "CALL PILOT TUG TO DOCK ($1,500)",
		"hint": "Set the telegraph AHEAD and steer out. AUTO PILOT then follows the shipping lane; use ▶▶ to speed up time.",
		"ap_far": "Too far from the shipping lane for autopilot", "ap_close": "Too close to port: steer manually", "ap_end": "Port ahead - take the helm",
		"anchor_fast": "Slow below 4 knots before anchoring", "ground": "RUN AGROUND!", "collide": "COLLISION!", "quay": "Hit the quay!",
		"slow_time": "High time speed needs AUTO PILOT in open water", "docking": "Pilot tug is berthing the ship…", "nofuel": "Out of fuel",
		"arrived": "VOYAGE COMPLETE", "freight": "Freight payment", "bunker": "Fuel used", "repair": "Hull repairs", "tug": "Pilot tug", "bonus": "Manual docking bonus", "total": "Net earnings", "ok": "NEXT CONTRACT",
		"note": "Coastline: Natural Earth. Lanes: searoute. Not for real navigation."},
	"bn": {"title": "সমুদ্র বাণিজ্য", "sub": "আন্তর্জাতিক কার্গো জাহাজ সিমুলেটর", "continue": "যাত্রা চালিয়ে যান", "office": "কার্গো অফিস", "quit": "বন্ধ করুন",
		"quality": "গ্রাফিক্স", "language": "Language: English", "sound": "শব্দ", "on": "চালু", "off": "বন্ধ", "resume": "চালিয়ে যান", "menu": "সেভ করে মূল মেনু",
		"abandon": "চুক্তি বাতিল ($5,000)", "back": "ফিরে যান", "castoff": "চুক্তি নিয়ে রওনা দিন", "contracts": "পণ্য পরিবহন চুক্তি", "at": "আপনার জাহাজ আছে",
		"tap_port": "অন্য বন্দরে যেতে ম্যাপে বন্দরের উপর চাপুন", "tons": "টন", "container": "কনটেইনার জাহাজ", "tanker": "তেলবাহী ট্যাঙ্কার", "bulk": "বাল্ক ক্যারিয়ার",
		"SOG": "গতি  নট", "HDG": "দিক", "DEPTH": "গভীরতা  মি", "RPM": "ইঞ্জিন RPM", "FUEL": "জ্বালানি", "HULL": "জাহাজের অবস্থা",
		"ap": "অটো পাইলট", "anchor": "নোঙর", "navl": "নেভ বাতি", "search": "সার্চ লাইট", "horn": "হর্ন", "tl": "◀ বো", "tr": "বো ▶",
		"mid": "সোজা করুন", "rudder": "রাডার (হাল)", "telegraph": "ইঞ্জিন টেলিগ্রাফ", "camera": "ক্যামেরা", "radar": "রাডার", "chart": "ইলেকট্রনিক চার্ট",
		"o0": "পূর্ণ পেছনে", "o1": "অর্ধ পেছনে", "o2": "ধীরে পেছনে", "o3": "থামুন", "o4": "অতি ধীরে", "o5": "ধীরে সামনে", "o6": "অর্ধ সামনে", "o7": "পূর্ণ সামনে",
		"calm": "শান্ত", "moderate": "মাঝারি ঢেউ", "rough": "উত্তাল", "storm": "ঝড়", "dock": "পাইলট টাগ ডেকে ভেড়ান ($1,500)",
		"hint": "টেলিগ্রাফ সামনে দিন, হুইল ঘুরিয়ে বের হন। তারপর অটো পাইলট চালু করে ▶▶ দিয়ে সময় দ্রুত করুন।",
		"ap_far": "শিপিং লেন থেকে অনেক দূরে, অটো পাইলট চলবে না", "ap_close": "বন্দর খুব কাছে: নিজে চালান", "ap_end": "সামনে বন্দর, হাল নিজে ধরুন",
		"anchor_fast": "নোঙর ফেলতে গতি ৪ নটের নিচে আনুন", "ground": "জাহাজ চরে আটকেছে!", "collide": "সংঘর্ষ!", "quay": "জেটিতে ধাক্কা!",
		"slow_time": "সময় বেশি দ্রুত করতে খোলা সাগরে অটো পাইলট লাগবে", "docking": "পাইলট টাগ জাহাজ ভেড়াচ্ছে…", "nofuel": "জ্বালানি শেষ",
		"arrived": "যাত্রা সম্পন্ন", "freight": "ভাড়া বাবদ আয়", "bunker": "জ্বালানি খরচ", "repair": "মেরামত খরচ", "tug": "পাইলট টাগ", "bonus": "নিজে ভেড়ানোর বোনাস", "total": "নিট আয়", "ok": "পরের চুক্তি",
		"note": "উপকূল: Natural Earth · সমুদ্রপথ: searoute · আসল নেভিগেশনের জন্য নয়"},
}
const QUALITY := ["LOW", "MEDIUM", "HIGH"]
const SCALES := [1, 5, 10, 60, 300, 1000, 3000]
const RANGES := [0.75, 1.5, 3.0, 6.0]
const HOLD := ["horn", "tl", "tr"]
const AMBER := Color(1.0, 0.66, 0.16)
const GREEN := Color(0.35, 0.9, 0.55)
const INK := Color(0.84, 0.87, 0.9)
const ACCENT := Color(0.55, 0.74, 0.86)
const MUTED := Color(0.5, 0.57, 0.63)
const STEEL := Color(0.66, 0.69, 0.72)

var main: Node
var screen := "menu"
var lang := "bn"
var quality := 1
var sound := true
var range_index := 2
var toast_key := ""
var toast_time := 0.0
var offers: Array = []
var selected := 0
var summary: Array = []
var chart_lon := 90.0
var chart_lat := 15.0
var chart_span := 90.0
var font: Font
var _buttons := {}
var _touches := {}       # finger -> [id, last position]
var _boxes := {}
var _sweep := 0.0

func _ready() -> void:
	font = Lib.font()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_make_layers()

func t(key: String) -> String:
	return TEXT[lang].get(key, key)

func port_name(id: String) -> String:
	return Geo.port(id)["bn" if lang == "bn" else "en"]

func toast(key: String) -> void:
	toast_key = key
	toast_time = 3.5

func held(id: String) -> bool:
	for f in _touches.values():
		if f[0] == id:
			return true
	return false

func release_all() -> void:
	_touches.clear()

# ---------- input ----------

func _wheel_centre() -> Vector2:
	return Vector2(165, size.y - 150)

func _tele_rect() -> Rect2:
	return Rect2(size.x - 330, size.y - 520, 330, 520)

func _tele(p: Vector2) -> void:
	var r := _tele_rect()
	var slot := clampi(7 - int((p.y - r.position.y - 46) / 58.0), 0, 7)
	if slot != main.ship.order:
		action.emit("order:%d" % slot)

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var p: Vector2 = event.position
		if not event.pressed:
			_touches.erase(event.index)
			return
		var id := "look"
		if screen == "sail" and p.distance_to(_wheel_centre()) < 160.0:
			id = "wheel"
		elif screen == "sail" and _tele_rect().has_point(p):
			id = "tele"
		for key in _buttons:
			if _buttons[key].has_point(p):
				id = key
		_touches[event.index] = [id, p]
		if id == "tele":
			_tele(p)
		elif not id in ["look", "wheel"] and not id in HOLD:
			action.emit(id)
	elif event is InputEventScreenDrag and _touches.has(event.index):
		var f: Array = _touches[event.index]
		var p: Vector2 = event.position
		if f[0] == "wheel":
			var a: Vector2 = p - _wheel_centre()
			var b: Vector2 = f[1] - _wheel_centre()
			main.turn_wheel(rad_to_deg(b.angle_to(a)) / 6.0)
		elif f[0] == "tele":
			_tele(p)
		elif f[0] == "look" or str(f[0]).begins_with("port:"):
			var other: Variant = null
			for k in _touches:
				if k != event.index and _touches[k][0] == "look":
					other = _touches[k][1]
			var pinch := 0.0
			if other != null:
				pinch = p.distance_to(other) - (f[1] as Vector2).distance_to(other)
			if screen == "sail":
				if other == null:
					main.rig.look(p - f[1])
				else:
					main.rig.zoom(pinch)
			elif screen == "chart":
				if other == null:
					var d: Vector2 = (p - f[1]) * chart_span / size.x
					chart_lon = Geo.wrap_lon(chart_lon - d.x)
					chart_lat = clampf(chart_lat + d.y, -75.0, 80.0)
				else:
					chart_span = clampf(chart_span * (1.0 - pinch * 0.003), 8.0, 360.0)
		f[1] = p

# ---------- drawing primitives ----------

func _box(rect: Rect2, bg: Color, radius := 5, border := Color(1, 1, 1, 0.14), width := 2) -> void:
	var key := [bg, radius, border, width]
	if not _boxes.has(key):
		var b := StyleBoxFlat.new()
		b.bg_color = bg
		b.set_corner_radius_all(radius)
		b.set_border_width_all(mini(width, 1) if width < 3 else width)
		b.border_color = border
		b.shadow_color = Color(0, 0, 0, 0.35)
		b.shadow_size = 3
		_boxes[key] = b
	draw_style_box(_boxes[key], rect)

# Vertical gradient fill.
func _shade(rect: Rect2, top: Color, bottom: Color) -> void:
	draw_polygon(PackedVector2Array([rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]),
		PackedColorArray([top, top, bottom, bottom]))

# Black glass over a brushed-metal edge, as on an integrated bridge system.
func _panel(rect: Rect2) -> void:
	_shade(rect, Color(0.09, 0.1, 0.115, 0.96), Color(0.028, 0.032, 0.038, 0.98))
	_shade(Rect2(rect.position, Vector2(rect.size.x, 4)), Color(0.62, 0.65, 0.68), Color(0.2, 0.22, 0.24))
	draw_rect(rect, Color(0, 0, 0, 0.9), false, 2.0)

func _text(s: String, at: Vector2, px: int, color := INK, align := 0, max_width := -1.0) -> void:
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	if max_width > 0.0 and w > max_width:
		px = int(px * max_width / w)
		w = font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var p := at + Vector2(-w * [0.5, 0.0, 1.0][align], px * 0.36)
	draw_string(font, p + Vector2(1, 2), s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color(0, 0, 0, 0.65))
	draw_string(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)

func _button(id: String, rect: Rect2, label: String, px := 26, lit := false, accent := AMBER, base := Color(0.11, 0.125, 0.145, 0.96)) -> void:
	_buttons[id] = rect
	var down := held(id)
	_shade(rect, base.lightened(0.2 if down else 0.07), base.darkened(0.25))
	if lit:
		_shade(Rect2(rect.position.x, rect.end.y - rect.size.y * 0.5, rect.size.x, rect.size.y * 0.5), Color(accent, 0.0), Color(accent, 0.16))
		draw_rect(Rect2(rect.position.x, rect.end.y - 4, rect.size.x, 4), accent)
	draw_rect(rect, Color(0, 0, 0, 0.85), false, 2.0)
	draw_rect(rect.grow(-1.5), Color(1, 1, 1, 0.13), false, 1.0)
	draw_circle(rect.position + Vector2(10, 10), 3.5, accent if lit else Color(0.2, 0.23, 0.26))
	_text(label, rect.get_center(), px, Color.WHITE if lit else INK, 0, rect.size.x - 14)

# A numeric readout on a display.
func _lcd(rect: Rect2, label: String, value: String, color := INK) -> void:
	_shade(rect, Color(0.012, 0.02, 0.028, 0.97), Color(0.02, 0.032, 0.042, 0.97))
	draw_rect(rect, Color(0.2, 0.25, 0.3, 0.9), false, 1.0)
	_text(label, rect.position + Vector2(10, 15), 17, MUTED, 1, rect.size.x - 20)
	_text(value, Vector2(rect.end.x - 12, rect.position.y + 47), 40, color, 2, rect.size.x - 24)

func _money(v: int) -> String:
	var s := str(absi(v))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-$" if v < 0 else "$") + s + out

func _duration(seconds: float) -> String:
	var m := int(seconds / 60.0)
	if m >= 1440:
		return "%dd %dh" % [m / 1440, (m % 1440) / 60]
	return "%dh %02dm" % [m / 60, m % 60]

# ---------- screens ----------

func _process(delta: float) -> void:
	toast_time -= delta
	_sweep = fposmod(_sweep + delta * 1.8, TAU)
	queue_redraw()

func _draw() -> void:
	_buttons.clear()
	for node in _layers:
		RenderingServer.canvas_item_clear(node.get_canvas_item())
	match screen:
		"sail": _draw_sail()
		"menu": _draw_menu()
		"pause": _draw_pause()
		"office": _draw_office()
		"chart": _draw_chart()
		"arrived": _draw_arrived()
	if toast_time > 0.0 and toast_key != "":
		var w := minf(size.x - 700.0, 1040.0)
		var r := Rect2((size.x - w) / 2.0, 200, w, 70)
		_box(r, Color(0.05, 0.06, 0.08, 0.88), 14, AMBER)
		_text(t(toast_key), r.get_center(), 30, Color(1.0, 0.9, 0.65), 0, w - 30.0)

func _draw_menu() -> void:
	draw_rect(Rect2(0, 0, 700, size.y), Color(0.02, 0.05, 0.09, 0.72))
	draw_rect(Rect2(700, 0, 3, size.y), ACCENT)
	_text(t("title"), Vector2(70, 150), 92, Color.WHITE, 1, 580)
	_text(t("sub"), Vector2(70, 235), 34, ACCENT, 1, 580)
	_text("%s: %s    %s" % [t("at"), port_name(main.career.port), _money(main.career.money)], Vector2(70, 310), 28, INK, 1, 580)
	var items := []
	if not main.career.voyage.is_empty():
		items.append(["continue", t("continue")])
	else:
		items.append(["office", t("office")])
	items.append_array([["quality", "%s: %s" % [t("quality"), QUALITY[quality]]],
		["sound", "%s: %s" % [t("sound"), t("on" if sound else "off")]], ["language", t("language")], ["quit", t("quit")]])
	var y := 380.0
	for i in items.size():
		_button(items[i][0], Rect2(70, y, 560, 90), items[i][1], 34, i == 0)
		y += 106.0
	_text(t("note"), Vector2(70, size.y - 40), 20, Color(0.7, 0.78, 0.85), 1, 580)

func _draw_pause() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.03, 0.06, 0.62))
	var c := size.x / 2.0
	var r := Rect2(c - 360, 130, 720, 800)
	_panel(r)
	var items := [["resume", t("resume")], ["quality", "%s: %s" % [t("quality"), QUALITY[quality]]],
		["sound", "%s: %s" % [t("sound"), t("on" if sound else "off")]], ["language", t("language")],
		["menu", t("menu")], ["abandon", t("abandon")]]
	var y := 180.0
	for i in items.size():
		_button(items[i][0], Rect2(c - 300, y, 600, 96), items[i][1], 34, i == 0)
		y += 118.0

func _draw_office() -> void:
	var map := Rect2(0, 0, size.x, size.y)
	var offer: Dictionary = offers[selected]
	var r: Route = main.preview
	var home: Dictionary = Geo.port(main.career.port)
	var dest: Dictionary = Geo.port(offer.to)
	# Frame the whole route in the area to the right of the list.
	var lo := 0.0
	var hi := 0.0
	var south := 90.0
	var north := -90.0
	var run := 0.0
	for i in r.lon.size():
		if i > 0:
			run += Geo.wrap_lon(r.lon[i] - r.lon[i - 1])
		lo = minf(lo, run)
		hi = maxf(hi, run)
		south = minf(south, r.lat[i])
		north = maxf(north, r.lat[i])
	var free := size.x - 660.0
	var span := clampf(maxf((hi - lo) * size.x / (free * 0.82), (north - south) * size.x / (size.y * 0.7)), 48.0, 360.0)
	var clon := Geo.wrap_lon(r.lon[0] + (lo + hi) / 2.0 - 330.0 * span / size.x)
	var clat := clampf((south + north) / 2.0, -55.0, 60.0)
	Chart.world(self, map, clon, clat, span)
	Chart.route(self, map, clon, clat, span, r, AMBER, 5.0)
	for p in Geo.ports:
		var s := Chart.to_screen(map, clon, clat, span, p.lon, p.lat)
		if s.x < 670.0 or s.x > size.x - 20.0 or s.y < 20.0 or s.y > size.y - 20.0:
			continue
		var big: bool = p.id == home.id or p.id == dest.id
		draw_circle(s, 11.0 if big else 7.0, GREEN if p.id == home.id else (AMBER if p.id == dest.id else Color.WHITE))
		draw_arc(s, 11.0 if big else 7.0, 0, TAU, 24, Color(0, 0, 0, 0.7), 2.0)
		if big or span < 130.0:
			_text(port_name(p.id), s + Vector2(0, -24), 24 if big else 19)
		_buttons["port:" + p.id] = Rect2(s - Vector2(28, 28), Vector2(56, 56))
	draw_rect(Rect2(0, 0, 640, size.y), Color(0.03, 0.06, 0.1, 0.94))
	draw_rect(Rect2(640, 0, 3, size.y), ACCENT)
	_button("back", Rect2(24, 24, 140, 70), t("back"), 28)
	_text(t("contracts"), Vector2(190, 60), 38, Color.WHITE, 1, 430)
	_text("%s: %s   ·   %s" % [t("at"), port_name(home.id), _money(main.career.money)], Vector2(30, 128), 26, ACCENT, 1, 590)
	var y := 158.0
	for i in offers.size():
		var o: Dictionary = offers[i]
		var c := Career.cargo(o.cargo)
		var card := Rect2(24, y, 592, 142)
		_buttons["offer:%d" % i] = card
		_box(card, Color(0.1, 0.17, 0.25) if i == selected else Color(0.08, 0.1, 0.13), 12, AMBER if i == selected else Color(1, 1, 1, 0.15))
		_text(port_name(o.to), card.position + Vector2(20, 32), 32, Color.WHITE, 1, 370)
		_text(_money(o.pay), Vector2(card.end.x - 20, y + 32), 34, GREEN, 2)
		_text("%s · %d %s" % [c[2] if lang == "bn" else c[1], o.tons, t("tons")], card.position + Vector2(20, 76), 25, INK, 1, 550)
		_text("%s · %d NM" % [t(o.kind), int(o.nm)], card.position + Vector2(20, 114), 23, Color(0.65, 0.75, 0.85), 1, 550)
		y += 152.0
	_button("castoff", Rect2(24, size.y - 128, 592, 100), t("castoff"), 36, true, GREEN, Color(0.04, 0.32, 0.2))
	_text(t("tap_port"), Vector2(660 + free / 2.0, size.y - 30), 24, INK, 0, free - 40)

func _draw_chart() -> void:
	var map := Rect2(Vector2.ZERO, size)
	var ship: Ship = main.ship
	Chart.world(self, map, chart_lon, chart_lat, chart_span)
	Chart.route(self, map, chart_lon, chart_lat, chart_span, ship.route, AMBER, 4.0)
	for p in Geo.ports:
		var s := Chart.to_screen(map, chart_lon, chart_lat, chart_span, p.lon, p.lat)
		if map.has_point(s):
			draw_circle(s, 6.0, Color.WHITE)
			if chart_span < 150.0:
				_text(port_name(p.id), s + Vector2(0, -20), 20)
	var at := Chart.to_screen(map, chart_lon, chart_lat, chart_span, ship.lon, ship.lat)
	var f := ship.forward()
	var side := Vector2(-f.y, f.x)
	draw_colored_polygon(PackedVector2Array([at + f * 22.0, at - f * 14.0 + side * 12.0, at - f * 14.0 - side * 12.0]), GREEN)
	_button("close", Rect2(24, 24, 160, 78), t("back"), 28)
	_button("zin", Rect2(size.x - 130, 24, 106, 90), "+", 52)
	_button("zout", Rect2(size.x - 130, 126, 106, 90), "−", 52)
	var r := Rect2(24, size.y - 110, 760, 86)
	_panel(r)
	_text("%s  %s   ·   %.2f°%s  %.2f°%s" % [port_name(main.voyage.to), "%d NM" % int(ship.remaining() / Geo.NM), absf(ship.lat), "N" if ship.lat >= 0 else "S", absf(ship.lon), "E" if ship.lon >= 0 else "W"], r.get_center(), 28, INK, 0, 720)

func _draw_arrived() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.01, 0.03, 0.06, 0.55))
	var c := size.x / 2.0
	_panel(Rect2(c - 420, 120, 840, 840))
	_text(t("arrived"), Vector2(c, 200), 58, ACCENT)
	_text("%s → %s" % [port_name(main.voyage.from), port_name(main.voyage.to)], Vector2(c, 285), 34, INK, 0, 780)
	var y := 380.0
	for line in summary:
		var total: bool = line[0] == "total"
		if total:
			draw_line(Vector2(c - 360, y - 30), Vector2(c + 360, y - 30), ACCENT, 3)
			y += 14.0
		_text(t(line[0]), Vector2(c - 350, y), 38 if total else 32, INK, 1)
		_text(_money(line[1]), Vector2(c + 350, y), 40 if total else 32, GREEN if line[1] >= 0 else Color(1, 0.45, 0.35), 2)
		y += 64.0
	_button("ok", Rect2(c - 300, 840, 600, 96), t("ok"), 36, true, GREEN)

# ---------- the bridge ----------

func _draw_sail() -> void:
	var w := size.x
	var h := size.y
	var ship: Ship = main.ship
	if main.rig.view == CameraRig.View.BRIDGE:
		_window_frames()
	_top_bar(ship)
	_mini_chart(ship)
	_radar(ship)
	_button("camera", Rect2(w - 486, 100, 140, 74), t("camera"), 24)
	var scale: int = SCALES[main.time_index]
	_lcd(Rect2(w - 486, 184, 140, 72), "TIME", "×%d" % scale, AMBER if scale > 1 else GREEN)
	_button("slower", Rect2(w - 486, 264, 66, 66), "◀◀", 24)
	_button("faster", Rect2(w - 412, 264, 66, 66), "▶▶", 24)
	if main.can_assist():
		_button("assist", Rect2(w / 2 - 330, 280, 660, 82), t("dock"), 30, true, GREEN, Color(0.04, 0.3, 0.2, 0.95))
	var y0 := h - 300.0
	_panel(Rect2(0, y0, 332, 300))
	_ship_wheel(ship)
	_panel(Rect2(338, y0, w - 674, 300))
	_rudder_gauge(Vector2(498, y0 + 160), ship)
	_button("mid", Rect2(408, y0 + 214, 180, 68), t("mid"), 24)
	var x0 := 664.0
	var cw := (w - 352.0 - x0) / 3.0
	var rpm := int(ship.power * 118.0)
	var values := [["SOG", "%.1f" % ship.knots(), INK], ["HDG", "%03d°" % (int(round(rad_to_deg(ship.heading))) % 360), INK],
		["DEPTH", "%d" % int(main.depth), AMBER if main.depth < 20.0 else INK], ["RPM", "%d" % rpm, INK],
		["FUEL", "%d%%" % int(ceil(ship.fuel * 100.0)), AMBER if ship.fuel < 0.2 else INK],
		["HULL", "%d%%" % int(100.0 - ship.damage), AMBER if ship.damage > 30.0 else INK]]
	for i in 6:
		_lcd(Rect2(x0 + (i % 3) * cw, y0 + 14 + (i / 3) * 80, cw - 8, 72), t(values[i][0]), values[i][1], values[i][2])
	var switches := [["ap", ship.autopilot, GREEN], ["anchor", ship.anchor, AMBER], ["navl", ship.lights, GREEN],
		["search", ship.spot, AMBER], ["horn", held("horn"), AMBER], ["tl", held("tl"), AMBER], ["tr", held("tr"), AMBER]]
	var sw := (w - 352.0 - x0) / switches.size()
	for i in switches.size():
		_button(switches[i][0], Rect2(x0 + i * sw, y0 + 182, sw - 8, 102), t(switches[i][0]), 22, switches[i][1], switches[i][2])
	_telegraph(ship)

func _window_frames() -> void:
	var dark := Color(0.035, 0.04, 0.05, 0.96)
	var w := size.x
	draw_rect(Rect2(0, 0, w, 96), dark)
	for i in 6:
		var x := w * i / 5.0
		var lean := (x - w / 2.0) * 0.05
		draw_colored_polygon(PackedVector2Array([Vector2(x - 11 + lean, 94), Vector2(x + 11 + lean, 94),
			Vector2(x + 11 - lean, size.y - 300), Vector2(x - 11 - lean, size.y - 300)]), dark)
	draw_rect(Rect2(0, size.y - 326, w, 26), dark)

func _top_bar(ship: Ship) -> void:
	var w := size.x
	_box(Rect2(0, 0, w, 88), Color(0.04, 0.055, 0.075, 0.88), 0, Color(0.5, 0.55, 0.6, 0.4), 1)
	_button("pause", Rect2(14, 10, 96, 68), "II", 34)
	_text("%s → %s" % [port_name(main.voyage.from), port_name(main.voyage.to)], Vector2(130, 28), 28, Color.WHITE, 1, w / 2 - 450)
	var eta := "--"
	if ship.speed > 0.5:
		eta = _duration(ship.remaining() / ship.speed)
	_text("%.1f NM  ·  ETA %s" % [ship.remaining() / Geo.NM, eta], Vector2(130, 64), 24, AMBER, 1, w / 2 - 450)
	# Compass tape.
	var c := Rect2(w / 2 - 300, 8, 600, 72)
	_box(c, Color(0.01, 0.03, 0.04, 0.95), 8, Color(0.4, 0.45, 0.5))
	var hdg := rad_to_deg(ship.heading)
	var first := int(floor((hdg - 45.0) / 5.0)) * 5
	for d in range(first, first + 100, 5):
		var x := c.get_center().x + (d - hdg) * 6.4
		if x < c.position.x + 14 or x > c.end.x - 14:
			continue
		var n := posmod(d, 360)
		draw_line(Vector2(x, 12), Vector2(x, 28 if n % 15 == 0 else 20), INK, 2)
		if n % 15 == 0:
			var names := {0: "N", 45: "NE", 90: "E", 135: "SE", 180: "S", 225: "SW", 270: "W", 315: "NW"}
			_text(names.get(n, "%03d" % n), Vector2(x, 52), 26 if names.has(n) else 18, AMBER if names.has(n) else INK)
	draw_colored_polygon(PackedVector2Array([Vector2(w / 2 - 11, 6), Vector2(w / 2 + 11, 6), Vector2(w / 2, 30)]), Color(1, 0.3, 0.2))
	var unix: float = main.unix_time()
	var local := Time.get_datetime_dict_from_unix_time(int(unix + round(ship.lon / 15.0) * 3600.0))
	_text("%s   %s" % [_money(main.career.money), t(Weather.STATES[main.weather.state][0])], Vector2(w - 20, 28), 28, GREEN, 2, w / 2 - 340)
	_text("LT %02d:%02d  ·  %02d/%02d" % [local.hour, local.minute, local.day, local.month], Vector2(w - 20, 64), 24, INK, 2, w / 2 - 340)

# Child canvas items, drawn over the console in this order: chart land, radar land, symbols.
var _layers: Array[Control] = []

func _make_layers() -> void:
	for color in [Color(0.66, 0.58, 0.38), Color(0.5, 0.75, 0.15, 0.85), Color.TRANSPARENT]:
		var node := Control.new()
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if color.a > 0.0:
			# Turns the black/white land mask into transparent/colour.
			var sh := Shader.new()
			sh.code = "shader_type canvas_item;\nuniform vec4 tint : source_color;\nvoid fragment() { float m = texture(TEXTURE, UV).r; float inside = step(0.0, UV.x) * step(UV.x, 1.0) * step(0.0, UV.y) * step(UV.y, 1.0); COLOR = vec4(tint.rgb, tint.a * smoothstep(0.35, 0.65, m) * inside); }"
			var mat := ShaderMaterial.new()
			mat.shader = sh
			mat.set_shader_parameter("tint", color)
			node.material = mat
		add_child(node)
		_layers.append(node)

func _overlay() -> RID:
	return _layers[2].get_canvas_item()

# Fills a polygon with the land mask on one of the land layers.
func _land(layer: int, points: PackedVector2Array, centre: Vector2, metres_per_px: float) -> void:
	var coast: Coast = main.coast
	if not coast.texture:
		return
	var off := Geo.offset(coast.lon, coast.lat, main.ship.lon, main.ship.lat)
	var uvs := PackedVector2Array()
	for p in points:
		var m := (p - centre) * metres_per_px + Vector2(off.x, off.z)
		uvs.append(m / Coast.SPAN + Vector2(0.5, 0.5))
	RenderingServer.canvas_item_add_polygon(_layers[layer].get_canvas_item(), points, PackedColorArray([Color.WHITE]), uvs, coast.texture.get_rid())

func _mini_chart(ship: Ship) -> void:
	var r := Rect2(14, 100, 360, 270)
	_buttons["chart"] = r
	_box(r, Color(0.05, 0.16, 0.27, 0.95), 10, Color(0.5, 0.6, 0.65))
	var centre := r.get_center()
	var mpp := 22.0
	var inner := r.grow(-4)
	var pts := PackedVector2Array([inner.position, Vector2(inner.end.x, inner.position.y), inner.end, Vector2(inner.position.x, inner.end.y)])
	_land(0, pts, centre, mpp)
	var o := _overlay()
	var line := PackedVector2Array()
	for i in range(-6, 24):
		var p := ship.route.sample(ship.progress + i * 450.0)
		var q := Geo.offset(ship.lon, ship.lat, p[0], p[1])
		var s := centre + Vector2(q.x, q.z) / mpp
		if inner.has_point(s):
			line.append(s)
	if line.size() > 1:
		RenderingServer.canvas_item_add_polyline(o, line, PackedColorArray([AMBER]), 3.0, true)
	var dest: Dictionary = Geo.port(main.voyage.to)
	var q := Geo.offset(ship.lon, ship.lat, dest.lon, dest.lat)
	var s := centre + Vector2(q.x, q.z) / mpp
	if inner.has_point(s):
		RenderingServer.canvas_item_add_circle(o, s, 8.0, GREEN)
	var f := ship.forward()
	var side := Vector2(-f.y, f.x)
	RenderingServer.canvas_item_add_polygon(o, PackedVector2Array([centre + f * 15.0, centre - f * 10.0 + side * 8.0, centre - f * 10.0 - side * 8.0]), PackedColorArray([Color.WHITE]))
	RenderingServer.canvas_item_add_rect(o, Rect2(r.position + Vector2(6, 6), Vector2(190, 30)), Color(0, 0, 0, 0.6))
	font.draw_string(o, r.position + Vector2(14, 28), t("chart"), HORIZONTAL_ALIGNMENT_LEFT, 180, 19, INK)

func _radar(ship: Ship) -> void:
	var c := Vector2(size.x - 172, 262)
	var rad := 152.0
	var o := _overlay()
	var range_m: float = RANGES[range_index] * Geo.NM
	draw_circle(c, rad + 14, Color(0.09, 0.1, 0.12))
	draw_arc(c, rad + 12, 0, TAU, 72, Color(0.5, 0.53, 0.57), 3, true)
	draw_circle(c, rad, Color(0.005, 0.06, 0.035))
	var pts := PackedVector2Array()
	for i in 56:
		pts.append(c + Vector2.from_angle(TAU * i / 56.0) * (rad - 2))
	_land(1, pts, c, range_m / rad)
	for i in range(1, 4):
		RenderingServer.canvas_item_add_polyline(o, _circle(c, rad * i / 3.0), PackedColorArray([Color(0.2, 0.9, 0.45, 0.28)]), 1.5)
	for k in 14:
		var a := _sweep - k * 0.045
		RenderingServer.canvas_item_add_line(o, c, c + Vector2.from_angle(a) * rad, Color(0.3, 1.0, 0.5, 0.55 * (1.0 - k / 14.0)), 3.0)
	var f := ship.forward()
	RenderingServer.canvas_item_add_line(o, c, c + f * rad, Color(1, 1, 1, 0.75), 2.0)
	var targets: Array = []
	for s in main.traffic.ships:
		targets.append([s.node.position, Color(1.0, 0.95, 0.4)])
	var dest: Dictionary = Geo.port(main.voyage.to)
	targets.append([Geo.offset(ship.lon, ship.lat, dest.lon, dest.lat), Color(0.35, 0.8, 1.0)])
	for g in targets:
		var p := Vector2(g[0].x, g[0].z) / range_m * rad
		if p.length() < rad - 6:
			RenderingServer.canvas_item_add_circle(o, c + p, 6.0, g[1])
	RenderingServer.canvas_item_add_circle(o, c, 4.0, Color.WHITE)
	_button("range", Rect2(c.x - 75, c.y + rad + 18, 150, 50), "%s %s NM" % [t("radar"), str(RANGES[range_index])], 21)

func _circle(c: Vector2, r: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 49:
		out.append(c + Vector2.from_angle(TAU * i / 48.0) * r)
	return out

# Modern helm: leather rim on three brushed-steel spokes.
func _ship_wheel(ship: Ship) -> void:
	var c := _wheel_centre()
	draw_circle(c, 143, Color(0.015, 0.018, 0.022))
	draw_arc(c, 141, 0, TAU, 96, Color(0.3, 0.33, 0.36), 2, true)
	for d in range(-210, 211, 30):
		var v := Vector2.from_angle(-PI / 2.0 + deg_to_rad(d))
		draw_line(c + v * 132, c + v * 139, STEEL if d == 0 else MUTED, 3 if d == 0 else 1.5, true)
	draw_circle(c + Vector2(0, 6), 122, Color(0, 0, 0, 0.45))
	draw_set_transform(c, deg_to_rad(ship.rudder_order * 6.0))
	for a in [0.0, PI / 2.0, PI]:
		var d := Vector2.from_angle(a)
		var n := d.orthogonal()
		draw_polygon(PackedVector2Array([n * 24, d * 108 + n * 13, d * 108 - n * 13, -n * 24]),
			PackedColorArray([Color(0.42, 0.45, 0.48), Color(0.7, 0.73, 0.76), Color(0.34, 0.37, 0.4), Color(0.24, 0.26, 0.29)]))
	draw_arc(Vector2.ZERO, 112, 0, TAU, 96, Color(0.055, 0.058, 0.064), 27, true)
	draw_arc(Vector2.ZERO, 119, 0, TAU, 96, Color(0.19, 0.2, 0.22), 5, true)
	draw_arc(Vector2.ZERO, 99, 0, TAU, 96, Color(0.015, 0.015, 0.02), 3, true)
	draw_arc(Vector2.ZERO, 112, -PI / 2.0 - 0.09, -PI / 2.0 + 0.09, 8, AMBER, 28, true)
	draw_circle(Vector2.ZERO, 45, Color(0.5, 0.53, 0.56))
	draw_circle(Vector2.ZERO, 41, Color(0.045, 0.05, 0.058))
	draw_set_transform(Vector2.ZERO)
	var side := "P " if ship.rudder_order < -0.5 else ("S " if ship.rudder_order > 0.5 else "")
	_text("%s%d°" % [side, int(round(absf(ship.rudder_order)))], c, 24, INK)

func _rudder_gauge(c: Vector2, ship: Ship) -> void:
	var rad := 118.0
	_box(Rect2(c.x - 142, c.y - 146, 284, 190), Color(0.012, 0.035, 0.045), 12, Color(0.3, 0.36, 0.4))
	draw_arc(c, rad, PI * 1.18, PI * 1.5, 24, Color(0.85, 0.15, 0.12), 12, true)
	draw_arc(c, rad, PI * 1.5, PI * 1.82, 24, Color(0.1, 0.7, 0.3), 12, true)
	for d in range(-35, 36, 5):
		var v := Vector2.from_angle(-PI / 2.0 + deg_to_rad(d * 1.65))
		draw_line(c + v * (rad - 12), c + v * (rad - (24 if d % 10 == 0 else 17)), INK, 2)
		if d % 15 == 0 or absi(d) == 35:
			if absi(d) != 30:
				_text(str(absi(d)), c + v * (rad - 40), 18)
	var ordered := Vector2.from_angle(-PI / 2.0 + deg_to_rad(ship.rudder_order * 1.65))
	draw_circle(c + ordered * (rad + 14), 6, AMBER)
	var v := Vector2.from_angle(-PI / 2.0 + deg_to_rad(ship.rudder * 1.65))
	draw_line(c, c + v * (rad - 6), Color(1.0, 0.95, 0.9), 5, true)
	draw_circle(c, 12, STEEL)
	_text(t("rudder"), c + Vector2(0, 26), 19, Color(0.65, 0.75, 0.75), 0, 190)

func _telegraph(ship: Ship) -> void:
	var r := _tele_rect()
	_panel(r)
	_text(t("telegraph"), Vector2(r.get_center().x, r.position.y + 26), 21, MUTED, 0, 300)
	var plate := Rect2(r.position.x + 22, r.position.y + 46, 286, 464)
	_shade(plate, Color(0.02, 0.024, 0.03), Color(0.045, 0.052, 0.062))
	draw_rect(plate, Color(0.25, 0.28, 0.32), false, 1.0)
	for slot in 8:
		var row := Rect2(plate.position.x + 6, plate.position.y + (7 - slot) * 58 + 4, 196, 50)
		var on := ship.order == slot
		var tone := GREEN if slot > 3 else (Color(1.0, 0.36, 0.28) if slot < 3 else AMBER)
		if on:
			_shade(row, Color(tone, 0.3), Color(tone, 0.14))
		draw_rect(Rect2(row.position, Vector2(5, row.size.y)), Color(tone, 1.0 if on else 0.35))
		_text(t("o%d" % slot), row.position + Vector2(18, 25), 22, Color.WHITE if on else INK.darkened(0.12), 1, 170)
	# Lever in a machined slot.
	var x := plate.end.x - 42
	_box(Rect2(x - 9, plate.position.y + 14, 18, plate.size.y - 28), Color(0.0, 0.0, 0.0), 9, Color(0.35, 0.38, 0.42), 1)
	for k in 8:
		draw_line(Vector2(x - 24, plate.position.y + k * 58 + 29), Vector2(x - 13, plate.position.y + k * 58 + 29), MUTED, 2)
	var ky := plate.position.y + (7 - ship.order) * 58 + 29
	var actual := plate.position.y + 29 + (remap(ship.power, -0.5, 0.0, 7 * 58, 4 * 58) if ship.power < 0.0 else _slot_of(ship.power) * 58)
	draw_colored_polygon(PackedVector2Array([Vector2(x + 18, actual), Vector2(x + 32, actual - 8), Vector2(x + 32, actual + 8)]), GREEN)
	var knob := Rect2(x - 30, ky - 20, 60, 40)
	draw_rect(Rect2(knob.position + Vector2(3, 7), knob.size), Color(0, 0, 0, 0.5))
	_shade(Rect2(knob.position, Vector2(60, 20)), Color(0.42, 0.45, 0.48), Color(0.88, 0.9, 0.92))
	_shade(Rect2(knob.position + Vector2(0, 20), Vector2(60, 20)), Color(0.6, 0.63, 0.66), Color(0.2, 0.22, 0.25))
	for k in 4:
		draw_line(Vector2(x - 24, ky - 9 + k * 6), Vector2(x + 24, ky - 9 + k * 6), Color(0.18, 0.2, 0.22, 0.8), 1.5)
	draw_line(Vector2(x - 30, ky), Vector2(x + 30, ky), Color(0.95, 0.2, 0.12), 3)

# Row (0 = top) that matches the engine's present output.
func _slot_of(power: float) -> float:
	for i in range(3, 7):
		if power <= Ship.ORDERS[i + 1]:
			return 7.0 - i - inverse_lerp(Ship.ORDERS[i], Ship.ORDERS[i + 1], power) if power >= 0.0 else 4.0
	return 0.0
