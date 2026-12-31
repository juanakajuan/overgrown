extends Node
## Sound. One-shots share a small pool; the motor and ambience are always running.

const DIR := "res://assets/audio/"

var _pool: Array[AudioStreamPlayer] = []
var _next := 0
var _motor: AudioStreamPlayer
var _music: AudioStreamPlayer
var _music_filter: AudioEffectLowPassFilter
var _last_cut := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for i in 14:
		var p := AudioStreamPlayer.new()
		p.bus = &"SFX"
		add_child(p)
		_pool.append(p)
	_motor = _loop("motor_loop", -60, &"SFX")
	_loop("ambience", -13, &"Ambience")
	var bus := AudioServer.get_bus_index("Music")
	if bus == -1:
		bus = AudioServer.bus_count
		AudioServer.add_bus(bus)
		AudioServer.set_bus_name(bus, "Music")
	_music_filter = AudioEffectLowPassFilter.new()
	_music_filter.cutoff_hz = 20000
	AudioServer.add_bus_effect(bus, _music_filter)


func _loop(file: String, db: float, bus := &"Master") -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	var s: AudioStreamOggVorbis = load(DIR + file + ".ogg")
	s.loop = true
	p.stream = s
	p.volume_db = db
	p.bus = bus
	add_child(p)
	p.play()
	return p


func play(file: String, db := 0.0, pitch := 1.0) -> void:
	var p := _pool[_next]
	_next = (_next + 1) % _pool.size()
	p.stream = load(DIR + file + ".ogg")
	p.volume_db = db
	p.pitch_scale = pitch
	p.play()


func snip(intensity: float) -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last_cut < 0.085: return
	_last_cut = now
	play("cut_%d" % randi_range(1, 3), lerpf(-22, -13, intensity), randf_range(0.85, 1.25))


## Climbs a pentatonic scale as the flow builds.
func coin(flow: float) -> void:
	const SCALE := [0, 2, 4, 7, 9, 12, 14, 16, 19, 21, 24]
	var step: int = SCALE[clampi(int(flow * SCALE.size()), 0, SCALE.size() - 1)]
	play("coin", -17, 0.75 * pow(2.0, step / 12.0))


func motor(throttle: float, load_: float) -> void:
	_motor.volume_db = lerpf(_motor.volume_db, -60.0 if throttle < 0.02 else lerpf(-32, -20, throttle), 0.12)
	_motor.pitch_scale = lerpf(_motor.pitch_scale, 0.7 + 0.55 * throttle - 0.35 * load_, 0.1)


func start_music() -> void:
	if _music: return
	_music = _loop("music", -40, &"Music")
	create_tween().tween_property(_music, "volume_db", -15.0, 2.5)


## The boombox sounds far away while the shop is open.
func muffle(on: bool) -> void:
	create_tween().tween_property(_music_filter, "cutoff_hz", 900.0 if on else 20000.0, 0.6)
