class_name Traffic
extends Node3D
# Cars, CNG three-wheelers, rickshaws, trucks and buses that drive along the real roads (on the left).

const COUNT := 40
const KEEP := 380.0

var world: World
var bus: Bus
var _cars: Array = []   # {node, pts, i, t, dir, speed, base, off, wait}
var _rng := RandomNumberGenerator.new()
var _roads: Array = []
var _recycle := 0.0

func populate() -> void:
	_rng.seed = 7
	for r in world.roads:
		if r["k"] != "v":
			_roads.append(r)
	for i in COUNT:
		var c := _make(i)
		_cars.append(c)
		_respawn(c)

func _make(i: int) -> Dictionary:
	var kind := i % 6
	var n := Node3D.new()
	add_child(n)
	var speed := 8.0
	match kind:
		0, 1:  # car
			var col := Color.from_hsv(_rng.randf(), _rng.randf_range(0.1, 0.7), _rng.randf_range(0.5, 0.95))
			Lib.box(n, Vector3(1.8, 0.7, 4.2), Vector3(0, 0.6, 0), Lib.mat(col, 0.35, 0.3))
			Lib.box(n, Vector3(1.6, 0.6, 2.2), Vector3(0, 1.25, 0.2), Lib.mat(Color(0.08, 0.1, 0.13), 0.1, 0.5))
			speed = _rng.randf_range(6.0, 11.0)
		2:  # CNG auto-rickshaw
			Lib.box(n, Vector3(1.3, 1.2, 2.2), Vector3(0, 0.95, 0), Lib.mat(Color(0.05, 0.45, 0.22), 0.5))
			Lib.box(n, Vector3(1.35, 0.12, 2.0), Vector3(0, 1.62, 0.05), Lib.mat(Color(0.1, 0.1, 0.1), 0.6))
			speed = _rng.randf_range(5.0, 8.0)
		3:  # rickshaw
			Lib.box(n, Vector3(0.9, 0.9, 1.8), Vector3(0, 0.8, 0), Lib.mat(Color.from_hsv(_rng.randf(), 0.8, 0.9), 0.6))
			Lib.box(n, Vector3(0.9, 0.1, 1.0), Vector3(0, 1.6, 0.3), Lib.mat(Color(0.9, 0.2, 0.15), 0.6))
			speed = _rng.randf_range(2.0, 3.2)
		4:  # truck
			Lib.box(n, Vector3(2.3, 2.0, 2.0), Vector3(0, 1.3, -2.4), Lib.mat(Color(0.12, 0.3, 0.55), 0.5))
			Lib.box(n, Vector3(2.4, 2.2, 4.6), Vector3(0, 1.5, 1.4), Lib.mat(Color(0.7, 0.62, 0.45), 0.7))
			speed = _rng.randf_range(5.0, 8.0)
		_:  # other bus
			var col2 := Color.from_hsv(_rng.randf(), 0.65, 0.85)
			Lib.box(n, Vector3(2.5, 2.7, 9.5), Vector3(0, 1.8, 0), Lib.mat(col2, 0.5, 0.1))
			Lib.box(n, Vector3(2.52, 0.8, 8.2), Vector3(0, 2.1, 0.3), Lib.mat(Color(0.1, 0.15, 0.2), 0.1, 0.5))
			speed = _rng.randf_range(6.0, 10.0)
	return {"node": n, "kind": kind, "pts": PackedVector2Array(), "i": 0, "t": 0.0, "dir": 1, "speed": speed, "base": speed, "off": 2.0, "wait": 0.0, "stuck": 0.0, "ghost": 0.0, "rad": 2.5 if kind != 5 else 5.5}

func _respawn(c: Dictionary) -> void:
	var center := bus.pos2()
	for attempt in 60:
		var r: Dictionary = _roads[_rng.randi() % _roads.size()]
		var pts: PackedVector2Array = r["p"]
		var i := _rng.randi() % (pts.size() - 1)
		var d := pts[i].distance_to(center)
		var lo := 40.0 if attempt < 40 else 15.0
		if d < lo or d > KEEP * 0.75:
			continue
		c["pts"] = pts
		c["i"] = i
		c["t"] = _rng.randf()
		c["dir"] = 1 if _rng.randf() < 0.5 else -1
		c["off"] = minf(r["w"] * 0.25, 3.0) + 0.4
		_place(c)
		return
	c["node"].visible = false
	c["pts"] = PackedVector2Array()

func _place(c: Dictionary) -> void:
	var pts: PackedVector2Array = c["pts"]
	var i: int = c["i"]
	var a := pts[i]
	var b := pts[i + 1]
	var dv := (b - a).normalized()
	if c["dir"] < 0:
		dv = -dv
	var p := a.lerp(b, c["t"])
	var f := Vector3(dv.x, 0.0, dv.y)
	var left := Vector3.UP.cross(f)
	var off: float = c["off"]
	var pos := Vector3(p.x, 0.0, p.y) + left * off
	var n: Node3D = c["node"]
	n.visible = true
	n.position = pos
	n.rotation.y = atan2(-dv.x, -dv.y)

func _physics_process(dt: float) -> void:
	if bus == null or _roads.is_empty():
		return
	var bp := bus.pos2()
	var bf := Vector2(bus.forward().x, bus.forward().z)
	_recycle += dt
	for c in _cars:
		var pts: PackedVector2Array = c["pts"]
		var n: Node3D = c["node"]
		if pts.size() < 2:
			if _recycle > 1.0:
				_respawn(c)
			continue
		var p2 := Vector2(n.position.x, n.position.z)
		var dist := p2.distance_to(bp)
		if dist > KEEP:
			_respawn(c)
			continue
		# slow down for the player's bus or anything directly ahead
		var spd: float = c["base"]
		var dv := Vector2(-sin(n.rotation.y), -cos(n.rotation.y))
		var rel := bp - p2
		c["ghost"] = maxf(0.0, c["ghost"] - dt)
		var yielding: bool = dist < 16.0 and rel.dot(dv) > 0.0 and absf(rel.cross(dv)) < 3.2 and c["ghost"] <= 0.0
		if yielding:
			spd = 0.0
			c["stuck"] += dt
			if c["stuck"] > 3.0:   # never block the player for long: drive through for a while
				c["ghost"] = 6.0
				c["stuck"] = 0.0
		else:
			c["stuck"] = 0.0
		c["speed"] = move_toward(c["speed"], spd, 8.0 * dt)
		c["wait"] = maxf(0.0, c["wait"] - dt)
		var step: float = c["speed"] * dt * (0.0 if c["wait"] > 0.0 else 1.0)
		var i: int = c["i"]
		var seg := pts[i].distance_to(pts[i + 1])
		c["t"] += step / maxf(seg, 0.5) * c["dir"]
		if c["t"] >= 1.0:
			if i + 2 < pts.size():
				c["i"] = i + 1
				c["t"] -= 1.0
			else:
				c["dir"] = -1
				c["t"] = 1.0
		elif c["t"] <= 0.0:
			if i > 0:
				c["i"] = i - 1
				c["t"] += 1.0
			else:
				c["dir"] = 1
				c["t"] = 0.0
		_place(c)
		# bump with the player's bus
		if dist < 9.0 and c["ghost"] <= 0.0 and c["wait"] <= 0.0:
			var local := bus.global_transform.affine_inverse() * n.global_position
			if absf(local.x) < 1.25 + 1.0 and absf(local.z) < Bus.BUS_LEN * 0.5 + float(c["rad"]) * 0.5:
				bus.speed *= 0.7
				c["wait"] = 1.0
				c["ghost"] = 2.5
