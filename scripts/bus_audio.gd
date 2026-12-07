class_name BusAudio
extends Node
# All sounds are synthesised in code, so there are no audio licences to track.

const RATE := 22050
var bus: Bus
var horn_on := false
var _engine: AudioStreamPlayer
var _horn: AudioStreamPlayer
var _clips := {}
var _noise := RandomNumberGenerator.new()
var _was_blink := false
var _was_door := false

func _ready() -> void:
	_noise.seed = 7
	_engine = _player(_clip(1.0, func(t: float) -> float:
		return (0.5 * _s(45, t) + 0.25 * _s(90, t) + 0.15 * _s(135, t) + 0.08 * _s(225, t)) * (0.8 + 0.2 * _s(15, t)) + 0.04 * _n(), true))
	_horn = _player(_clip(1.0, func(t: float) -> float: return 0.3 * signf(_s(350, t)) + 0.3 * signf(_s(440, t)), true))
	_clips["air"] = _clip(0.7, func(t: float) -> float: return _n() * exp(-5.0 * t) * 0.5)
	_clips["tick"] = _clip(0.04, func(t: float) -> float: return _s(1800, t) * exp(-120.0 * t))
	_clips["clunk"] = _clip(0.15, func(t: float) -> float: return (_s(110, t) + 0.5 * _n()) * exp(-30.0 * t))
	_clips["door"] = _clip(1.1, func(t: float) -> float: return _n() * 0.25 * exp(-3.0 * t) + (_s(90, t) * 0.6 if t > 0.9 else 0.0))
	_clips["crash"] = _clip(0.8, func(t: float) -> float: return (_n() + _s(60, t)) * 0.5 * exp(-6.0 * t))
	_engine.play()
	bus.gear_changed.connect(func(): play("clunk"))
	bus.brake_released.connect(func(): play("air"))
	bus.crashed.connect(func(_v): play("crash"))

func _s(hz: float, t: float) -> float:
	return sin(TAU * hz * t)

func _n() -> float:
	return _noise.randf_range(-1.0, 1.0)

func _clip(seconds: float, wave: Callable, loop := false) -> AudioStreamWAV:
	var count := int(RATE * seconds)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		var v: float = wave.call(float(i) / RATE)
		data.encode_s16(i * 2, int(clampf(v, -1.0, 1.0) * 32000))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = data
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = count
	return w

func _player(stream: AudioStream) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	add_child(p)
	return p

func play(name: String) -> void:
	var p := _player(_clips[name])
	p.finished.connect(p.queue_free)
	p.play()

func _process(_delta: float) -> void:
	_engine.pitch_scale = maxf(0.05, bus.rpm / 900.0)
	_engine.volume_db = linear_to_db(0.25 + 0.35 * bus.throttle) if bus.fuel > 0.0 else -80.0
	if horn_on and not _horn.playing:
		_horn.play()
	elif not horn_on and _horn.playing:
		_horn.stop()
	if bus.blink != _was_blink:
		_was_blink = bus.blink
		play("tick")
	if bus.door_open != _was_door:
		_was_door = bus.door_open
		play("door")
