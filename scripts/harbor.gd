class_name Harbor
extends Node3D
# A container terminal beside the berth. Local -Z is the berth heading; the quay is to starboard (+X).

const QUAY_X := 24.0
const HALF := 270.0

var lon := 0.0
var lat := 0.0
var heading := 0.0
var id := ""
var lamps := Lib.lamp(Color(1.0, 0.85, 0.55))
var beacon := Lib.lamp(Color(1.0, 0.95, 0.8))
var _facades: Array = []
var _time := 0.0

# approach: -1 puts the buoyed channel ahead of the berth (departure), 1 astern (arrival).
func setup(port: Dictionary, bear: float, approach: float) -> void:
	id = port.id
	lon = port.lon
	lat = port.lat
	heading = bear
	rotation.y = -bear
	var b := Lib.Batch.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)
	var concrete := Lib.pbr("concrete", Color(0.82, 0.8, 0.76), 7.0)
	var dark := Lib.mat(Color(0.05, 0.05, 0.055), 0.8)
	var yellow := Lib.mat(Color(0.9, 0.65, 0.03), 0.6)
	var steel := Lib.worn(Color(0.09, 0.17, 0.3), 8.0, 0.5, 0.35)
	var red := Lib.worn(Color(0.4, 0.1, 0.07), 8.0, 0.5, 0.35)
	var white := Lib.mat(Color(0.82, 0.82, 0.8), 0.6)
	var x0 := QUAY_X
	# Quay, fenders, bollards.
	b.box(Vector3(x0 + 150.0, -4.0, 0), Vector3(300, 15, HALF * 2), concrete)
	b.box(Vector3(x0 + 0.8, 3.55, 0), Vector3(1.4, 0.2, HALF * 2), yellow)
	var z := -HALF + 8.0
	while z < HALF:
		b.cyl(Vector3(x0 - 0.5, 1.4, z), 1.1, 3.2, dark)
		b.cyl(Vector3(x0 + 2.5, 4.0, z + 6.0), 0.45, 1.1, dark)
		z += 16.0
	# Ship-to-shore gantry cranes with booms raised.
	var colour: Material = steel if rng.randf() < 0.5 else red
	for cz in [-150.0, -45.0, 75.0, 180.0]:
		for dz in [-11.0, 11.0]:
			for dx in [7.0, 33.0]:
				b.box(Vector3(x0 + dx, 24.0, cz + dz), Vector3(1.8, 41.0, 1.8), colour)
			b.beam(Vector3(x0 + 7.0, 16.0, cz + dz), Vector3(x0 + 33.0, 36.0, cz + dz), 0.9, colour)
			b.box(Vector3(x0 + 20.0, 43.0, cz + dz), Vector3(30.0, 2.2, 1.8), colour)
			b.box(Vector3(x0 + 20.0, 14.0, cz + dz), Vector3(28.0, 1.2, 1.2), colour)
		b.box(Vector3(x0 + 30.0, 45.5, cz), Vector3(34.0, 3.0, 5.0), colour)
		b.box(Vector3(x0 + 36.0, 49.0, cz), Vector3(9.0, 4.5, 8.0), white)
		b.beam(Vector3(x0 + 12.0, 45.5, cz), Vector3(x0 - 8.0, 80.0, cz), 2.4, colour)
		b.box(Vector3(x0 + 16.0, 58.0, cz), Vector3(1.2, 24.0, 1.2), colour)
		b.beam(Vector3(x0 + 16.0, 70.0, cz), Vector3(x0 - 5.0, 75.0, cz), 0.3, dark)
		b.beam(Vector3(x0 + 16.0, 70.0, cz), Vector3(x0 + 46.0, 47.0, cz), 0.3, dark)
		b.box(Vector3(x0 + 20.0, 41.5, cz), Vector3(3.0, 1.0, 3.0), lamps)
	# Container yard.
	var boxes := Lib.box_mesh(Vector3(12.1, 2.54, 2.38))
	var mats: Array = []
	for c in ShipModel.BOXES:
		mats.append(Lib.worn(c.darkened(0.28).lerp(Color(0.28, 0.27, 0.26), 0.2), 3.0, 0.6, 0.35))
	z = -HALF + 20.0
	while z < HALF - 20.0:
		for col in 4:
			for row in 3:
				var tiers := rng.randi_range(0, 4)
				for k in tiers:
					b.add(boxes, Transform3D(Basis(), Vector3(x0 + 62.0 + col * 15.0, 4.8 + k * 2.6, z + row * 3.0)), mats[rng.randi() % mats.size()])
		z += 17.0
	# Warehouses, tanks, light masts.
	var roof := Lib.pbr("tin", Color(0.75, 0.5, 0.42), 5.0, 0.55)
	var wall := Lib.pbr("tin", Color(0.85, 0.86, 0.84), 5.0, 0.6)
	for i in 6:
		var wz := -220.0 + i * 88.0
		b.box(Vector3(x0 + 160.0, 10.0, wz), Vector3(46, 13, 66), wall)
		b.box(Vector3(x0 + 148.5, 17.8, wz), Vector3(25, 0.8, 68), roof, Vector3(0, 0, 0.18))
		b.box(Vector3(x0 + 171.5, 17.8, wz), Vector3(25, 0.8, 68), roof, Vector3(0, 0, -0.18))
	for i in 5:
		b.cyl(Vector3(x0 + 225.0 + (i % 2) * 40.0, 12.0, 40.0 + i * 42.0), 15.0, 17.0, white)
	for mz in [-240.0, -90.0, 30.0, 135.0, 250.0]:
		b.cyl(Vector3(x0 + 50.0, 19.0, mz), 0.4, 31.0, white)
		b.box(Vector3(x0 + 50.0, 35.0, mz), Vector3(3.6, 1.0, 3.6), lamps)
	# City behind the terminal.
	var grime := Lib.noise_tex(0.02, false, 256)
	var facades: Array = []
	for spec in [[Color(0.62, 0.59, 0.52), 0.3], [Color(0.22, 0.27, 0.32), 0.47], [Color(0.5, 0.32, 0.24), 0.26], [Color(0.7, 0.7, 0.72), 0.38]]:
		var fm := ShaderMaterial.new()
		fm.shader = load("res://shaders/facade.gdshader")
		fm.set_shader_parameter("wall", spec[0])
		fm.set_shader_parameter("glassy", spec[1])
		fm.set_shader_parameter("grime_noise", grime)
		facades.append(fm)
	_facades = facades
	for i in 170:
		var p := Vector3(x0 + rng.randf_range(300.0, 750.0), 0, rng.randf_range(-600.0, 600.0))
		var h := rng.randf_range(10.0, 38.0) if rng.randf() < 0.88 else rng.randf_range(50.0, 120.0)
		var w := rng.randf_range(14.0, 30.0)
		b.box(p + Vector3(0, h / 2.0, 0), Vector3(w, h, w), facades[rng.randi() % facades.size()])
		# Roof plant and parapet.
		b.box(p + Vector3(0, h + 0.4, 0), Vector3(w + 0.5, 0.8, w + 0.5), concrete)
		b.box(p + Vector3(rng.randf_range(-3, 3), h + 2.0, rng.randf_range(-3, 3)), Vector3(w * 0.3, 2.6, w * 0.25), concrete)
	b.box(Vector3(x0 + 540.0, -2.0, 0), Vector3(480, 8, 1250), concrete)
	# Breakwater and lighthouse.
	for i in 26:
		var r := rng.randf_range(6.0, 11.0)
		b.box(Vector3(x0 + 260.0 - i * 9.0, 0.0, -HALF - 90.0), Vector3(r * 1.4, r, r * 1.3), concrete, Vector3(rng.randf(), rng.randf(), rng.randf()))
	var lx := x0 + 20.0
	for i in 6:
		b.cyl(Vector3(lx, 6.0 + i * 5.0, -HALF - 90.0), 4.2 - i * 0.32, 5.0, red if i % 2 == 0 else white, Vector3.ZERO, 3.9 - i * 0.32)
	b.cyl(Vector3(lx, 35.0, -HALF - 90.0), 2.0, 3.0, beacon)
	b.cyl(Vector3(lx, 37.2, -HALF - 90.0), 2.4, 1.4, dark, Vector3.ZERO, 0.2)
	b.commit(self)
	# Lateral buoys along the approach (IALA region B swaps the colours).
	var region_b: bool = port.cc in ["US", "BR", "JP", "KR"]
	var port_colour := Color(0.0, 0.45, 0.12) if region_b else Color(0.75, 0.03, 0.03)
	var star_colour := Color(0.75, 0.03, 0.03) if region_b else Color(0.0, 0.45, 0.12)
	var buoys := Lib.Batch.new()
	for i in 6:
		for side in [-1.0, 1.0]:
			var at := Vector3(side * 70.0 - 20.0, 0, approach * (420.0 + i * 330.0))
			var c: Color = port_colour if side < 0.0 else star_colour
			var m := Lib.mat(c, 0.5)
			buoys.cyl(at + Vector3(0, 0.8, 0), 1.8, 2.4, m)
			buoys.cyl(at + Vector3(0, 3.6, 0), 0.9, 3.4, m, Vector3.ZERO, 0.2 if side > 0.0 else 0.9)
			buoys.box(at + Vector3(0, 5.8, 0), Vector3(0.5, 0.5, 0.5), Lib.lamp(c.lightened(0.2), 4.0))
	buoys.commit(self)
	for wz in [-120.0, 120.0]:
		Lib.label(self, "%s PORT" % port.en.to_upper(), Vector3(x0 - 1.75, 2.1, wz), 2.6, Color.WHITE, -PI / 2)
	# Berth marker on the water.
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.2, 1.0, 0.45, 0.28)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var frame := Lib.Batch.new()
	for side in [-20.0, 20.0]:
		frame.box(Vector3(side, 3.0, 0), Vector3(0.9, 0.9, 210.0), m)
	for end in [-105.0, 105.0]:
		frame.box(Vector3(0, 3.0, end), Vector3(40.0, 0.9, 0.9), m)
	var holder := Node3D.new()
	add_child(holder)
	frame.commit(holder)
	holder.name = "berth"

func show_berth(on: bool) -> void:
	var n := get_node_or_null("berth")
	if n:
		n.visible = on

func update(delta: float, slon: float, slat: float, night: bool) -> void:
	_time += delta
	position = Geo.offset(slon, slat, lon, lat)
	visible = position.length() < 20000.0
	lamps.emission_energy_multiplier = 3.0 if night else 0.0
	for fm in _facades:
		fm.set_shader_parameter("night", 1.0 if night else 0.0)
	beacon.emission_energy_multiplier = (12.0 if fposmod(_time, 5.0) < 0.6 else 0.3) if night else 0.0

# True if the hull touches the quay face.
func hits(heading_ship: float, half_length: float, half_beam: float) -> bool:
	if position.length() > 600.0:
		return false
	var to_local := Basis(Vector3.UP, heading)    # world -> harbour
	var ship := to_local * -position
	var f := to_local * Vector3(sin(heading_ship), 0, -cos(heading_ship))
	var s := Vector3(-f.z, 0, f.x)
	for p in [f * half_length, -f * half_length * 0.95, s * half_beam + f * half_length * 0.4, -s * half_beam + f * half_length * 0.4,
			s * half_beam - f * half_length * 0.6, -s * half_beam - f * half_length * 0.6]:
		var q: Vector3 = ship + p
		if q.x > QUAY_X - 0.5 and q.x < QUAY_X + 300.0 and absf(q.z) < HALF:
			return true
	return false
