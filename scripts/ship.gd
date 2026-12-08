class_name Ship
extends Node3D
# The player's vessel: engine order telegraph, rudder, thruster, anchor, autopilot, fuel.

signal message(key: String)

const ORDERS := [-0.5, -0.35, -0.2, 0.0, 0.18, 0.36, 0.62, 1.0]
const KN := 0.514444

var lon := 0.0
var lat := 0.0
var heading := 0.0        # radians, 0 = north, clockwise
var speed := 0.0          # m/s through the water
var order := 3            # index into ORDERS, 3 = STOP
var power := 0.0
var rudder_order := 0.0   # degrees, + = starboard
var rudder := 0.0
var turn := 0.0           # radians per second
var thruster := 0.0
var anchor := false
var autopilot := false
var lights := true
var spot := false
var fuel := 1.0           # fraction of bunker
var damage := 0.0
var route: Route
var progress := 0.0       # metres along the route
var cross_track := 0.0
var on_rail := false
var _railing := false
var _off := [0.0, 0.0]
var model: ShipModel
var type := "container"
var vmax := 11.0
var last_moved := Vector2.ZERO

func setup(kind: String) -> void:
	if model:
		model.queue_free()
	type = kind
	model = ShipModel.new(kind)
	add_child(model)
	vmax = ShipModel.TYPES[kind].speed * KN

func knots() -> float:
	return speed / KN

func forward() -> Vector2:
	return Vector2(sin(heading), -cos(heading))

func remaining() -> float:
	return maxf(0.0, route.length - progress) if route else 0.0

func toggle_autopilot() -> void:
	if autopilot:
		autopilot = false
		rudder_order = 0.0
		return
	if remaining() < 1500.0:
		message.emit("ap_close")
		return
	if cross_track > 5000.0:
		message.emit("ap_far")
		return
	autopilot = true
	anchor = false
	if order < 5:
		order = 7

func toggle_anchor() -> void:
	if not anchor and absf(knots()) > 4.0:
		message.emit("anchor_fast")
		return
	anchor = not anchor
	if anchor:
		autopilot = false
		order = 3

# Moves the ship by sim seconds.
func step(dt: float) -> void:
	var target := ORDERS[order] as float
	if fuel <= 0.0:
		target = 0.0
	power = move_toward(power, target, dt * 0.12)
	var want := power * vmax * lerpf(1.0, 0.55, damage / 100.0)
	speed += (want - speed) * minf(1.0, dt / 38.0) + signf(want - speed) * minf(absf(want - speed), dt * 0.025)
	if anchor:
		speed = move_toward(speed, 0.0, dt * 0.2)
	on_rail = false
	var slon := lon
	var slat := lat
	if route and not (autopilot and _railing):
		var near := route.nearest(lon, lat, progress)
		progress = near[0]
		cross_track = near[1]
	if autopilot:
		_pilot(dt)
	else:
		_railing = false
	if not on_rail:
		rudder = move_toward(rudder, rudder_order, dt * 3.5)
		var flow := speed / 11.0
		# A little rudder authority remains from propeller wash when nearly stopped.
		var wash := maxf(0.0, power) * 0.25
		var want_turn := deg_to_rad(2.0) * (rudder / 35.0) * clampf(flow * 1.15 + wash, -1.0, 1.3)
		want_turn += deg_to_rad(0.7) * thruster * clampf(1.0 - absf(speed) / 3.0, 0.0, 1.0)
		turn += (want_turn - turn) * minf(1.0, dt / 5.0)
		heading = fposmod(heading + turn * dt, TAU)
		var f := forward()
		lat += -f.y * speed * dt / Geo.M_LAT
		lon = Geo.wrap_lon(lon + f.x * speed * dt / (Geo.M_LON * cos(deg_to_rad(lat))))
	var o := Geo.offset(slon, slat, lon, lat)
	last_moved = Vector2(o.x, o.z)
	fuel = maxf(0.0, fuel - (pow(absf(power), 2.2) * 1.9e-7 + 1.0e-9) * dt)

func _pilot(dt: float) -> void:
	if remaining() < 1500.0:
		autopilot = false
		_railing = false
		on_rail = false
		rudder_order = 0.0
		order = 4
		message.emit("ap_end")
		return
	if not _railing:
		var aim := route.sample(progress + 450.0)
		var err := angle_difference(heading, Geo.bearing(lon, lat, aim[0], aim[1]))
		if cross_track < 120.0 and absf(err) < deg_to_rad(25.0):
			_railing = true
			var here := route.sample(progress)
			_off = [Geo.wrap_lon(lon - here[0]), lat - here[1]]
		else:
			rudder_order = clampf(rad_to_deg(err) * 1.6 - rad_to_deg(turn) * 12.0, -35.0, 35.0)
			return
	on_rail = true
	progress = minf(route.length - 1400.0, progress + maxf(0.0, speed) * dt)
	var decay := exp(-dt / 8.0)
	_off = [_off[0] * decay, _off[1] * decay]
	cross_track *= decay
	var p := route.sample(progress)
	lon = Geo.wrap_lon(p[0] + _off[0])
	lat = p[1] + _off[1]
	var look := route.sample(progress + clampf(speed * 25.0, 250.0, 900.0))
	var applied := angle_difference(heading, Geo.bearing(p[0], p[1], look[0], look[1])) * (1.0 - exp(-dt / 6.0))
	turn = applied / maxf(dt, 0.001)
	heading = fposmod(heading + applied, TAU)
	rudder = clampf(rad_to_deg(turn) * 22.0, -35.0, 35.0)
	rudder_order = rudder

# Heave, pitch and roll from the water under the hull.
func ride(delta: float, sea: Sea) -> void:
	var f := forward()
	var s := Vector2(-f.y, f.x)
	var hl := model.length * 0.38
	var hb := model.beam * 0.5
	var bow := sea.height(f.x * hl, f.y * hl)
	var stern := sea.height(-f.x * hl, -f.y * hl)
	var star := sea.height(s.x * hb, s.y * hb)
	var port := sea.height(-s.x * hb, -s.y * hb)
	var k := minf(1.0, delta * 0.9)
	position.y = lerpf(position.y, (bow + stern + star + port) * 0.18, k)
	var heel := rad_to_deg(turn) * speed * 0.35
	var swell := sin(sea.time * 0.55) * 0.9 * sea.scale_now
	rotation.x = lerp_angle(rotation.x, atan2(bow - stern, hl * 2.0) * 0.45, k)
	rotation.z = lerp_angle(rotation.z, atan2(port - star, hb * 2.0) * 0.22 + deg_to_rad(heel + swell), k)
	rotation.y = -heading
