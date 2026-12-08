class_name SeaAudio
extends Node
# All sounds are synthesised at start-up; no audio files.

const RATE := 22050

var engine := AudioStreamPlayer.new()
var water := AudioStreamPlayer.new()
var horn := AudioStreamPlayer.new()
var tick := AudioStreamPlayer.new()
var bell := AudioStreamPlayer.new()
var horn_on := false

func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	engine.stream = _wave(2.0, true, func(t: float, _s: Array) -> float:
		var thump := 0.65 + 0.35 * sin(TAU * 7.0 * t)
		return (sin(TAU * 42.0 * t) * 0.5 + sin(TAU * 84.0 * t) * 0.25 + sin(TAU * 21.0 * t) * 0.3 + rng.randf_range(-0.08, 0.08)) * thump)
	water.stream = _wave(6.0, true, func(t: float, s: Array) -> float:
		s[0] = s[0] * 0.9 + rng.randf_range(-1.0, 1.0) * 0.1
		return s[0] * (0.9 + 0.7 * sin(TAU * t / 6.0 * 2.0)))
	horn.stream = _wave(1.0, true, func(t: float, _s: Array) -> float:
		var a := 0.0
		for k in range(1, 7):
			a += sin(TAU * 98.0 * k * t) / k + sin(TAU * 131.0 * k * t) / k * 0.6
		return a * 0.3)
	tick.stream = _wave(0.05, false, func(t: float, _s: Array) -> float:
		return rng.randf_range(-1.0, 1.0) * exp(-t * 130.0) * 0.5)
	bell.stream = _wave(1.2, false, func(t: float, _s: Array) -> float:
		return (sin(TAU * 880.0 * t) + 0.6 * sin(TAU * 1320.0 * t)) * exp(-t * 4.0) * 0.4)
	for p in [engine, water, horn, tick, bell]:
		add_child(p)
	engine.volume_db = -14.0
	water.volume_db = -12.0
	horn.volume_db = -3.0
	engine.play()
	water.play()

func _wave(seconds: float, loop: bool, f: Callable) -> AudioStreamWAV:
	var n := int(seconds * RATE)
	var data := PackedByteArray()
	data.resize(n * 2)
	var state := [0.0]
	for i in n:
		data.encode_s16(i * 2, int(clampf(f.call(float(i) / RATE, state), -1.0, 1.0) * 28000.0))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = RATE
	s.data = data
	if loop:
		s.loop_mode = AudioStreamWAV.LOOP_FORWARD
		s.loop_end = n
	return s

func play(what: String) -> void:
	(bell if what == "bell" else tick).play()

func update(power: float, speed: float, sea_scale: float, inside: bool) -> void:
	engine.pitch_scale = 0.7 + absf(power) * 0.7
	engine.volume_db = -18.0 + absf(power) * 9.0 - (4.0 if inside else 0.0)
	water.volume_db = -17.0 + sea_scale * 4.0 + absf(speed) * 0.4 - (7.0 if inside else 0.0)
	if horn_on and not horn.playing:
		horn.play()
	elif not horn_on and horn.playing:
		horn.stop()
