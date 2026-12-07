class_name Hud
extends Control
# One full-screen control that draws the HUD and menus and handles multi-touch itself.

signal action(id: String)

const TEXT := {
	"en": {"title": "BANGLADESH BUS SIMULATOR 3D", "drive": "FREE DRIVE", "resume": "RESUME", "quit": "QUIT",
		"menu": "MAIN MENU", "reset": "PUT BUS BACK ON ROAD", "steering": "STEERING", "wheel": "WHEEL", "arrows": "ARROWS",
		"quality": "GRAPHICS", "language": "ভাষা: বাংলায় দেখুন", "gas": "GAS", "brake": "BRAKE", "horn": "HORN",
		"hand": "P BRAKE", "door": "DOOR", "lights": "LIGHTS", "cabin": "CABIN", "hazard": "HAZARD", "camera": "CAMERA",
		"pause": "PAUSE", "fuel": "Fuel", "damage": "Damage", "left": "Remaining", "route": "Dhaka - Chattogram",
		"stop_first": "Stop the bus first", "arrived": "Arrived safely!", "refuel": "Refuelling...",
		"crash": "Collision!", "start_hint": "Release P BRAKE, then hold GAS",
		"note": "Fictional, compressed road - not map data. Drive safely in real life."},
	"bn": {"title": "বাংলাদেশ বাস সিমুলেটর ৩ডি", "drive": "গাড়ি চালান", "resume": "চালিয়ে যান", "quit": "বন্ধ করুন",
		"menu": "মূল মেনু", "reset": "বাস রাস্তায় ফিরিয়ে আনুন", "steering": "স্টিয়ারিং", "wheel": "চাকা", "arrows": "তীর বোতাম",
		"quality": "গ্রাফিক্স", "language": "Language: English", "gas": "গ্যাস", "brake": "ব্রেক", "horn": "হর্ন",
		"hand": "হ্যান্ড ব্রেক", "door": "দরজা", "lights": "বাতি", "cabin": "ভেতরের বাতি", "hazard": "হ্যাজার্ড", "camera": "ক্যামেরা",
		"pause": "বিরতি", "fuel": "জ্বালানি", "damage": "ক্ষতি", "left": "বাকি", "route": "ঢাকা - চট্টগ্রাম",
		"stop_first": "আগে বাস থামান", "arrived": "নিরাপদে পৌঁছেছেন!", "refuel": "তেল ভরা হচ্ছে...",
		"crash": "ধাক্কা লেগেছে!", "start_hint": "হ্যান্ড ব্রেক ছাড়ুন, তারপর গ্যাস চেপে ধরুন",
		"note": "কাল্পনিক ও সংক্ষিপ্ত রাস্তা, আসল ম্যাপ নয়। বাস্তবে সাবধানে চালান।"},
}
const QUALITY := ["LOW", "MEDIUM", "HIGH"]

var bus: Bus
var rig: CameraRig
var screen := "start"
var lang := "bn"
var arrows := false
var quality := 1
var toast_key := ""
var toast_time := 0.0
var trip := 0.0
var wheel_angle := 0.0
var font: Font
var _buttons := {}       # id -> Rect2, rebuilt on every draw
var _touches := {}       # finger -> [id, last position]

func _ready() -> void:
	font = Lib.font()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func t(key: String) -> String:
	return TEXT[lang].get(key, key)

func toast(key: String) -> void:
	toast_key = key
	toast_time = 3.0

func held(id: String) -> bool:
	for f in _touches.values():
		if f[0] == id:
			return true
	return false

func release_all() -> void:
	_touches.clear()
	wheel_angle = 0.0

func _wheel_centre() -> Vector2:
	return Vector2(250, size.y - 250)

func _angle(p: Vector2) -> float:
	var d := p - _wheel_centre()
	return atan2(d.x, -d.y)

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var p: Vector2 = event.position
		if not event.pressed:
			_touches.erase(event.index)
			return
		var id := "look"
		if screen == "drive" and not arrows and p.distance_to(_wheel_centre()) < 230.0:
			id = "wheel"
		for key in _buttons:
			if _buttons[key].has_point(p):
				id = key
		_touches[event.index] = [id, p]
		if not id in ["look", "wheel", "gas", "brake", "horn", "al", "ar"]:
			action.emit(id)
	elif event is InputEventScreenDrag and _touches.has(event.index):
		var f: Array = _touches[event.index]
		var p: Vector2 = event.position
		if f[0] == "wheel":
			wheel_angle = clampf(wheel_angle + wrapf(_angle(p) - _angle(f[1]), -PI, PI), -2.35, 2.35)
		elif f[0] == "look" and screen == "drive":
			var other: Variant = null
			for k in _touches:
				if k != event.index and _touches[k][0] == "look":
					other = _touches[k][1]
			if other == null:
				rig.look(p - f[1])
			else:
				rig.zoom(p.distance_to(other) - (f[1] as Vector2).distance_to(other))
		f[1] = p

func steer_value() -> float:
	if arrows:
		return (1.0 if held("ar") else 0.0) - (1.0 if held("al") else 0.0)
	return wheel_angle / 2.35

func _process(delta: float) -> void:
	toast_time -= delta
	if not held("wheel"):
		wheel_angle = move_toward(wheel_angle, 0.0, delta * 4.0)
	queue_redraw()

func _text(s: String, at: Vector2, px: int, color := Color.WHITE, centred := true) -> void:
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var p := at + Vector2(-w / 2 if centred else 0.0, px * 0.35)
	draw_string_outline(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 6, Color(0, 0, 0, 0.6))
	draw_string(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)

func _button(id: String, rect: Rect2, label: String, color := Color(0, 0, 0, 0.42), px := 28, lit := false) -> void:
	_buttons[id] = rect
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.95, 0.62, 0.05, 0.9) if lit else color
	if held(id):
		box.bg_color = box.bg_color.lightened(0.25)
	box.set_corner_radius_all(22)
	box.set_border_width_all(2)
	box.border_color = Color(1, 1, 1, 0.35)
	draw_style_box(box, rect)
	_text(label, rect.get_center(), px)

func _draw() -> void:
	_buttons.clear()
	if screen == "drive":
		_draw_drive()
	else:
		_draw_menu()

func _draw_menu() -> void:
	var c := size / 2
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.0, 0.14, 0.1, 0.62 if screen == "start" else 0.8))
	draw_circle(Vector2(c.x, c.y - 390), 75, Color(0.9, 0.1, 0.18))
	_text(t("title"), Vector2(c.x, c.y - 255), 66)
	var items := []
	if screen == "start":
		items = [["start", t("drive")], ["language", t("language")], ["quit", t("quit")]]
	else:
		items = [["resume", t("resume")],
			["steering", "%s: %s" % [t("steering"), t("arrows" if arrows else "wheel")]],
			["quality", "%s: %s" % [t("quality"), QUALITY[quality]]],
			["language", t("language")], ["reset", t("reset")], ["menu", t("menu")]]
	var y := c.y - 160
	for item in items:
		var main_button: bool = item[0] == "start" or item[0] == "resume"
		_button(item[0], Rect2(c.x - 360, y, 720, 88), item[1], Color(0.82, 0.07, 0.15, 0.95) if main_button else Color(0, 0, 0, 0.55), 36)
		y += 102
	_text(t("note"), Vector2(c.x, size.y - 40), 26, Color(0.85, 0.9, 0.88))

func _draw_drive() -> void:
	var w := size.x
	var h := size.y
	# Information.
	var left_km := maxf(0.0, World.DEST_Z - bus.global_position.z) / 1000.0
	draw_rect(Rect2(20, 20, 440, 110), Color(0, 0, 0, 0.4))
	_text(t("route"), Vector2(40, 50), 32, Color.WHITE, false)
	_text("%s: %.1f km   %02d:%02d" % [t("left"), left_km, int(trip) / 60, int(trip) % 60], Vector2(40, 100), 28, Color(0.8, 0.95, 0.85), false)
	var c := Vector2(w / 2 - 40, h - 120)
	draw_circle(c, 105, Color(0, 0, 0, 0.5))
	draw_arc(c, 95, 0.75 * PI, 2.25 * PI, 48, Color(1, 1, 1, 0.2), 10, true)
	draw_arc(c, 95, 0.75 * PI, 0.75 * PI + 1.5 * PI * clampf(bus.rpm / 2600.0, 0, 1), 48, Color(0.95, 0.62, 0.05), 10, true)
	_text("%d" % int(bus.speed_kmh()), c + Vector2(0, -20), 68)
	var gear := "R" if bus.selector < 0 else ("N" if bus.selector == 0 else "D%d" % bus.gear)
	_text("km/h  •  %s" % gear, c + Vector2(0, 40), 26)
	_text("%s %d L    %s %d%%" % [t("fuel"), int(bus.fuel), t("damage"), int(bus.damage)], Vector2(c.x, h - 245), 28)
	if toast_time > 0.0:
		_text(t(toast_key), Vector2(w / 2, 190), 40, Color(1.0, 0.85, 0.3))
	# Buttons.
	_button("pause", Rect2(w - 160, 20, 140, 78), t("pause"))
	_button("camera", Rect2(w - 330, 20, 155, 78), t("camera"))
	var blink_l := bus.blink and (bus.indicator == -1 or bus.indicator == 2)
	var blink_r := bus.blink and (bus.indicator == 1 or bus.indicator == 2)
	_button("il", Rect2(20, 150, 140, 74), "◀", Color(0, 0, 0, 0.42), 34, blink_l)
	_button("ir", Rect2(170, 150, 140, 74), "▶", Color(0, 0, 0, 0.42), 34, blink_r)
	_button("hazard", Rect2(20, 234, 140, 74), t("hazard"), Color(0, 0, 0, 0.42), 24, bus.indicator == 2)
	_button("lights", Rect2(170, 234, 140, 74), t("lights"), Color(0, 0, 0, 0.42), 26, bus.headlights)
	_button("cabin", Rect2(20, 318, 140, 74), t("cabin"), Color(0, 0, 0, 0.42), 22, bus.cabin)
	_button("door", Rect2(170, 318, 140, 74), t("door"), Color(0, 0, 0, 0.42), 26, bus.door_open)
	var i := 0
	for g in [["gr", "R", -1], ["gn", "N", 0], ["gd", "D", 1]]:
		_button(g[0], Rect2(w - 130, 120 + i * 88, 110, 78), g[1], Color(0, 0, 0, 0.42), 36, bus.selector == g[2])
		i += 1
	_button("hand", Rect2(w - 190, 390, 170, 90), t("hand"), Color(0, 0, 0, 0.42), 24, bus.handbrake)
	_button("gas", Rect2(w - 200, h - 370, 170, 340), t("gas"), Color(0.0, 0.42, 0.3, 0.75), 38)
	_button("brake", Rect2(w - 430, h - 260, 200, 230), t("brake"), Color(0.8, 0.07, 0.15, 0.75), 38)
	_button("horn", Rect2(w - 610, h - 170, 150, 140), t("horn"), Color(0, 0, 0, 0.42), 32)
	if arrows:
		_button("al", Rect2(30, h - 260, 210, 230), "◀", Color(0, 0, 0, 0.42), 64)
		_button("ar", Rect2(260, h - 260, 210, 230), "▶", Color(0, 0, 0, 0.42), 64)
	else:
		var o := _wheel_centre()
		draw_set_transform(o, wheel_angle)
		draw_arc(Vector2.ZERO, 175, 0, TAU, 72, Color(0.05, 0.05, 0.06, 0.9), 46, true)
		draw_arc(Vector2.ZERO, 198, 0, TAU, 72, Color(1, 1, 1, 0.3), 3, true)
		draw_line(Vector2(-160, 0), Vector2(160, 0), Color(0.05, 0.05, 0.06, 0.9), 30)
		draw_line(Vector2(0, 0), Vector2(0, 160), Color(0.05, 0.05, 0.06, 0.9), 30)
		draw_circle(Vector2.ZERO, 62, Color(0.1, 0.1, 0.12))
		draw_rect(Rect2(-13, -198, 26, 46), Color(0.95, 0.62, 0.05))
		draw_set_transform(Vector2.ZERO, 0.0)
