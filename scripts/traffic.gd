class_name Traffic
extends Node3D
# Other merchant ships on their own courses.

var ships: Array = []      # {node, lon, lat, heading, speed}
var _wait := 4.0

func clear() -> void:
	for s in ships:
		s.node.queue_free()
	ships.clear()
	_wait = 4.0

func spawn(ship: Ship, coast: Coast, distance: float, angle: float, course: float) -> bool:
	var rel := Vector3(sin(angle), 0, -cos(angle)) * distance
	for k in 3:
		var ahead := rel + Vector3(sin(course), 0, -cos(course)) * k * 500.0
		if coast.is_land(ship.lon, ship.lat, ahead):
			return false
	var node := ShipModel.new(["container", "tanker", "bulk"][randi() % 3], false)
	add_child(node)
	ships.append({"node": node, "heading": course, "speed": randf_range(4.0, 8.0),
		"lat": ship.lat - rel.z / Geo.M_LAT, "lon": ship.lon + rel.x / (Geo.M_LON * cos(deg_to_rad(ship.lat)))})
	return true

# Returns true on collision with the player.
func update(delta: float, sim: float, ship: Ship, coast: Coast, sea: Sea, night: bool, busy: bool) -> bool:
	if busy:
		clear()
		return false
	_wait -= sim
	if _wait <= 0.0 and ships.size() < 4:
		_wait = 35.0
		var a := ship.heading + randf_range(-1.2, 1.2)
		spawn(ship, coast, randf_range(2200.0, 5200.0), a, ship.heading + (PI if randf() < 0.5 else 0.0) + randf_range(-0.5, 0.5))
	var hit := false
	for s in ships.duplicate():
		var v: Vector2 = Vector2(sin(s.heading), -cos(s.heading)) * s.speed * sim
		s.lat -= v.y / Geo.M_LAT
		s.lon += v.x / (Geo.M_LON * cos(deg_to_rad(s.lat)))
		var p := Geo.offset(ship.lon, ship.lat, s.lon, s.lat)
		var node: ShipModel = s.node
		if p.length() > 9000.0 or coast.is_land(ship.lon, ship.lat, p):
			node.queue_free()
			ships.erase(s)
			continue
		p.y = sea.height(p.x, p.z) * 0.4
		node.position = p
		node.rotation.y = -s.heading
		node.update(delta, 0.5, night, night, false)
		# Closest points of the two hull centre lines.
		if p.length() < 220.0:
			for i in range(-4, 5):
				var q := p + Vector3(sin(s.heading), 0, -cos(s.heading)) * node.length * i / 9.0
				var f := ship.forward()
				var along := clampf(q.x * f.x + q.z * f.y, -ship.model.length / 2.0, ship.model.length / 2.0)
				if Vector2(q.x - f.x * along, q.z - f.y * along).length() < ship.model.beam / 2.0 + node.beam / 2.0 - 3.0:
					hit = true
	return hit
