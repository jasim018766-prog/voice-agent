class_name Road
# Centre line of the road, parameterised by z. Fictional and compressed, not map data.
# Travel is toward +Z, so the driver's LEFT is +X (Bangladesh drives on the left).

const START := -60.0
const END := 3200.0
const HALF := 5.25
const RIVER_A := 1500.0
const RIVER_B := 1780.0
const GROUND := -1.5

static func _bend(z: float, a: float, b: float, amount: float) -> float:
	if z <= a or z >= b:
		return 0.0
	var s := sin((z - a) / (b - a) * PI)
	return amount * s * s

static func x(z: float) -> float:
	return _bend(z, 600.0, 1400.0, 45.0) + _bend(z, 1900.0, 2800.0, -60.0)

static func y(z: float) -> float:
	var up := smoothstep(RIVER_A - 150.0, RIVER_A + 40.0, z)
	var down := smoothstep(RIVER_B - 40.0, RIVER_B + 150.0, z)
	return 5.0 * (up - down)

static func yaw(z: float) -> float:
	return atan2(x(z + 1.0) - x(z - 1.0), 2.0)

# lateral > 0 is to the driver's left.
static func point(z: float, lateral := 0.0, height := 0.0) -> Vector3:
	var a := yaw(z)
	return Vector3(x(z) + cos(a) * lateral, y(z) + height, z - sin(a) * lateral)
