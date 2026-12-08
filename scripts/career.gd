class_name Career
# Company money, current port, cargo contracts and the saved voyage.

# id, English, Bangla, vessel, dollars per nautical mile
const CARGO := [["garments", "Ready-made garments", "তৈরি পোশাক", "container", 98.0],
	["jute", "Jute goods", "পাটজাত পণ্য", "container", 82.0],
	["electronics", "Electronics", "ইলেকট্রনিক্স", "container", 112.0],
	["tea", "Tea and spices", "চা ও মসলা", "container", 88.0],
	["crude", "Crude oil", "অপরিশোধিত তেল", "tanker", 104.0],
	["diesel", "Diesel", "ডিজেল", "tanker", 93.0],
	["grain", "Wheat", "গম", "bulk", 76.0],
	["clinker", "Cement clinker", "সিমেন্ট ক্লিংকার", "bulk", 70.0],
	["ore", "Iron ore", "লৌহ আকরিক", "bulk", 79.0]]
const PATH := "user://career.cfg"

var money := 50000
var port := "chattogram"
var trips := 0
var voyage := {}

func load_save() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	money = cfg.get_value("c", "money", money)
	port = cfg.get_value("c", "port", port)
	trips = cfg.get_value("c", "trips", 0)
	voyage = cfg.get_value("c", "voyage", {})

func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("c", "money", money)
	cfg.set_value("c", "port", port)
	cfg.set_value("c", "trips", trips)
	cfg.set_value("c", "voyage", voyage)
	cfg.save(PATH)

static func cargo(id: String) -> Array:
	for c in CARGO:
		if c[0] == id:
			return c
	return CARGO[0]

func offers() -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(port) + trips * 977
	var others: Array = []
	for p in Geo.ports:
		if p.id != port:
			others.append([Geo.route(port, p.id).length / Geo.NM, p.id])
	others.sort_custom(func(a, b): return a[0] < b[0])
	# Two short hops, then longer voyages.
	var picks: Array = [others.pop_at(rng.randi_range(0, 1)), others.pop_at(rng.randi_range(0, 2))]
	while picks.size() < 5:
		picks.append(others.pop_at(rng.randi_range(0, others.size() - 1)))
	var out: Array = []
	for i in picks.size():
		var c: Array = CARGO[rng.randi() % CARGO.size()]
		out.append({"to": picks[i][1], "nm": picks[i][0], "cargo": c[0], "kind": c[3],
			"tons": rng.randi_range(12, 48) * 1000, "pay": int(round((6000.0 + picks[i][0] * c[4]) / 100.0)) * 100})
	return out
