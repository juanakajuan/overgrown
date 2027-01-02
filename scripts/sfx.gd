extends Node
## Sound. One-shots share a small pool; the motor and ambience are always running.

const DIR := "res://assets/audio/"
const SAMPLE_RATE := 22050
const FLOW_TIERS: Array[float] = [0.25, 0.50, 0.75, 0.99]
const FLOW_HYSTERESIS := 0.08

var _pool: Array[AudioStreamPlayer] = []
var _next := 0
var _motor: AudioStreamPlayer
var _last_cut := 0.0

var _amb_pool: Array[AudioStreamPlayer] = []
var _amb_next := 0
var _ambience_base: AudioStreamPlayer
var _breeze_player: AudioStreamPlayer
var _water_amb_player: AudioStreamPlayer
var _rain_player: AudioStreamPlayer
var _proc_streams: Dictionary[StringName, AudioStreamWAV] = {}
var _tweens: Array[Tween] = []
var _shutting_down := false
var _dummy_audio := false
var _last_bramble := -1.0
var _last_reed := -1.0
var _last_vine := -1.0
var _last_solar := -1.0
var _last_splash := -1.0
var _last_apple := -1.0
var _last_flow_chime := -1.0

var flow_tier := 0
var ambient_lawn := "front"
var ambient_restoration := 0.0
var ambient_bird_gain := 0.0
var ambient_frog_gain := 0.0
var ambient_water_db := -60.0
var ambient_breeze_db := -26.0
var ambient_rain_db := -60.0
var _weather_rain := 0.0
var sfx_counts: Dictionary[StringName, int] = {}
var _bird_timer := 8.5
var _frog_timer := 3.2
var _amb_time := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_dummy_audio = AudioServer.get_driver_name() == "Dummy"
	for i in 14:
		var p := AudioStreamPlayer.new()
		p.bus = &"SFX"
		add_child(p)
		_pool.append(p)
	for i in 3:
		var ap := AudioStreamPlayer.new()
		ap.bus = &"Ambience"
		add_child(ap)
		_amb_pool.append(ap)
	_motor = _loop("motor_loop", -60, &"SFX")
	_ambience_base = _loop("ambience", -15.5, &"Ambience")
	_build_procedural_streams()
	_breeze_player = _loop_wav(_proc_streams[&"breeze"], -26.0, &"Ambience")
	_water_amb_player = _loop_wav(_proc_streams[&"water_lap"], -60.0, &"Ambience")
	_rain_player = _loop_wav(_proc_streams[&"rain"], -60.0, &"Ambience")
	set_ambient_state("front", 0.0)


func _loop(file: String, db: float, bus := &"Master") -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	var s: AudioStreamOggVorbis = load(DIR + file + ".ogg")
	s.loop = true
	p.stream = s
	p.volume_db = db
	p.bus = bus
	add_child(p)
	if not _dummy_audio: p.play()
	return p


func _loop_wav(stream: AudioStreamWAV, db: float, bus: StringName) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = db
	p.bus = bus
	add_child(p)
	if not _dummy_audio: p.play()
	return p


func _make_wav(samples: PackedFloat32Array, loop := false) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	var pcm := PackedByteArray()
	pcm.resize(samples.size() * 2)
	for i in samples.size():
		pcm.encode_s16(i * 2, clampi(int(samples[i] * 32767.0), -32768, 32767))
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = pcm
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = samples.size()
	return wav


func _crossfade_loop(samples: PackedFloat32Array, fade_frac := 0.12) -> void:
	var n_fade := int(samples.size() * fade_frac)
	if n_fade <= 1 or n_fade > samples.size():
		return
	var tail := samples.size() - n_fade
	for i in n_fade:
		var k := float(i) / float(n_fade)
		samples[i] = lerpf(samples[tail + i], samples[i], k)


func _normalize(samples: PackedFloat32Array, peak: float) -> PackedFloat32Array:
	var m := 0.0
	for v in samples:
		m = maxf(m, absf(v))
	if m <= 0.00001:
		return samples
	var s := peak / m
	for i in samples.size():
		samples[i] *= s
	return samples


func _build_procedural_streams() -> void:
	_proc_streams[&"bramble_crunch"] = _make_wav(_synth_bramble(0.19), false)
	_proc_streams[&"reed_slice"] = _make_wav(_synth_reed(0.20), false)
	_proc_streams[&"water_splash"] = _make_wav(_synth_splash(0.26), false)
	_proc_streams[&"apple_squish"] = _make_wav(_synth_apple(0.19), false)
	_proc_streams[&"upgrade_fanfare"] = _make_wav(_synth_fanfare(0.62), false)
	_proc_streams[&"flow_tier_1"] = _make_wav(_synth_flow_chime([261.63, 392.00], 0.045, 0.34), false)
	_proc_streams[&"flow_tier_2"] = _make_wav(_synth_flow_chime([293.66, 440.00, 587.33], 0.045, 0.40), false)
	_proc_streams[&"flow_tier_3"] = _make_wav(_synth_flow_chime([329.63, 493.88, 659.25], 0.042, 0.44), false)
	_proc_streams[&"flow_tier_4"] = _make_wav(_synth_flow_chime([392.00, 493.88, 587.33, 783.99], 0.040, 0.56), false)
	_proc_streams[&"flow_drop"] = _make_wav(_synth_flow_chime([392.00, 293.66], 0.060, 0.32), false)
	_proc_streams[&"breeze"] = _make_wav(_synth_breeze(3.0), true)
	_proc_streams[&"water_lap"] = _make_wav(_synth_water_lap(3.0), true)
	_proc_streams[&"rain"] = _make_wav(_synth_rain(3.0), true)
	_proc_streams[&"bird_0"] = _make_wav(_synth_bird(0.28, 0, [[0.0, 0.08, 3900.0, 3200.0], [0.10, 0.12, 2900.0, 3600.0]]), false)
	_proc_streams[&"bird_1"] = _make_wav(_synth_bird(0.34, 1, [[0.0, 0.07, 3200.0, 4100.0], [0.09, 0.08, 4100.0, 3000.0], [0.19, 0.11, 2800.0, 3400.0]]), false)
	_proc_streams[&"bird_2"] = _make_wav(_synth_bird(0.38, 2, [[0.0, 0.09, 2700.0, 3400.0], [0.11, 0.09, 3500.0, 4100.0], [0.22, 0.12, 3900.0, 2800.0]]), false)
	_proc_streams[&"frog_0"] = _make_wav(_synth_frog(0.26, 3, 185.0, 235.0, 32.0), false)
	_proc_streams[&"frog_1"] = _make_wav(_synth_frog(0.30, 4, 225.0, 315.0, 29.0), false)


func _synth_bramble(duration: float) -> PackedFloat32Array:
	var n := int(SAMPLE_RATE * duration)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1101
	var starts: Array[float] = [0.0, 0.038, 0.079, 0.118]
	var prev := 0.0
	var hp := 0.0
	for start in starts:
		var start_i := int(start * SAMPLE_RATE)
		var phase := 0.0
		var end_i := mini(start_i + int(0.075 * SAMPLE_RATE), n)
		for i in range(start_i, end_i):
			var lt := float(i - start_i) / SAMPLE_RATE
			var white := rng.randf_range(-1.0, 1.0)
			hp = 0.88 * (hp + white - prev)
			prev = white
			var crack := hp * exp(-lt * 78.0)
			var f := lerpf(145.0, 80.0, clampf(lt / 0.075, 0.0, 1.0))
			phase += TAU * f / SAMPLE_RATE
			var thud := sin(phase) * exp(-lt * 52.0) * 0.85
			buf[i] += crack * 0.9 + thud
	return _normalize(buf, 0.85)


func _synth_reed(duration: float) -> PackedFloat32Array:
	var n := int(SAMPLE_RATE * duration)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1202
	var x1 := 0.0
	var x2 := 0.0
	var y1 := 0.0
	var y2 := 0.0
	var snap_phase := 0.0
	for i in n:
		var t := float(i) / SAMPLE_RATE
		var u := clampf(t / 0.16, 0.0, 1.0)
		var fc := lerpf(1600.0, 3800.0, u)
		var w0 := TAU * fc / SAMPLE_RATE
		var alpha := sin(w0) / (2.0 * 2.2)
		var b0 := alpha
		var b2 := -alpha
		var a0 := 1.0 + alpha
		var a1 := -2.0 * cos(w0)
		var a2 := 1.0 - alpha
		var x := rng.randf_range(-1.0, 1.0)
		var y := (b0 * x + b2 * x2 - a1 * y1 - a2 * y2) / a0
		x2 = x1
		x1 = x
		y2 = y1
		y1 = y
		var attack := minf(t / 0.008, 1.0)
		var decay := exp(-maxf(t - 0.008, 0.0) * 22.0)
		var swish := y * attack * decay * 1.4
		var f := lerpf(520.0, 240.0, clampf(t / 0.06, 0.0, 1.0))
		snap_phase += TAU * f / SAMPLE_RATE
		var snap := sin(snap_phase) * exp(-t / 0.045) * 0.7
		buf[i] = swish + snap
	return _normalize(buf, 0.82)


func _synth_splash(duration: float) -> PackedFloat32Array:
	var n := int(SAMPLE_RATE * duration)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1303
	var x1 := 0.0
	var x2 := 0.0
	var y1 := 0.0
	var y2 := 0.0
	for i in n:
		var t := float(i) / SAMPLE_RATE
		var fc := lerpf(550.0, 2200.0, clampf(t / 0.18, 0.0, 1.0))
		var w0 := TAU * fc / SAMPLE_RATE
		var alpha := sin(w0) / (2.0 * 1.1)
		var b0 := alpha
		var b2 := -alpha
		var a0 := 1.0 + alpha
		var a1 := -2.0 * cos(w0)
		var a2 := 1.0 - alpha
		var x := rng.randf_range(-1.0, 1.0)
		var y := (b0 * x + b2 * x2 - a1 * y1 - a2 * y2) / a0
		x2 = x1
		x1 = x
		y2 = y1
		y1 = y
		var wobble := 0.78 + 0.22 * sin(TAU * 18.0 * t)
		var env := minf(t / 0.01, 1.0) * exp(-t * 9.0)
		buf[i] = y * wobble * env * 2.0
	var bubbles: Array[Vector4] = [
		Vector4(0.035, 0.085, 420.0, 880.0),
		Vector4(0.095, 0.085, 520.0, 1040.0),
		Vector4(0.155, 0.085, 610.0, 1180.0),
	]
	for b in bubbles:
		var start_i := int(b.x * SAMPLE_RATE)
		var dur := b.y
		var phase := 0.0
		var end_i := mini(start_i + int(dur * SAMPLE_RATE), n)
		for i in range(start_i, end_i):
			var lt := float(i - start_i) / SAMPLE_RATE
			var u := clampf(lt / dur, 0.0, 1.0)
			var f := lerpf(b.z, b.w, u)
			phase += TAU * f / SAMPLE_RATE
			var env := sin(PI * u)
			buf[i] += sin(phase) * env * 0.28
	return _normalize(buf, 0.80)


func _synth_apple(duration: float) -> PackedFloat32Array:
	var n := int(SAMPLE_RATE * duration)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1404
	var x1 := 0.0
	var x2 := 0.0
	var y1 := 0.0
	var y2 := 0.0
	var pop_phase := 0.0
	for i in n:
		var t := float(i) / SAMPLE_RATE
		var white := rng.randf_range(-1.0, 1.0)
		var transient := 0.0
		if t < 0.022:
			transient = white * exp(-t * 190.0) * 1.2
		var fc := lerpf(1300.0, 2600.0, clampf(t / 0.15, 0.0, 1.0))
		var w0 := TAU * fc / SAMPLE_RATE
		var alpha := sin(w0) / (2.0 * 1.3)
		var b0 := alpha
		var b2 := -alpha
		var a0 := 1.0 + alpha
		var a1 := -2.0 * cos(w0)
		var a2 := 1.0 - alpha
		var y := (b0 * white + b2 * x2 - a1 * y1 - a2 * y2) / a0
		x2 = x1
		x1 = white
		y2 = y1
		y1 = y
		var wet := y * minf(t / 0.006, 1.0) * exp(-maxf(t - 0.006, 0.0) * 21.0) * 2.2
		var f := lerpf(310.0, 760.0, clampf(t / 0.09, 0.0, 1.0))
		pop_phase += TAU * f / SAMPLE_RATE
		var pop := sin(pop_phase) * minf(t / 0.005, 1.0) * exp(-t * 28.0) * 0.6
		buf[i] = transient + wet + pop
	return _normalize(buf, 0.84)


func _synth_fanfare(duration: float) -> PackedFloat32Array:
	var n := int(SAMPLE_RATE * duration)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var notes: Array[float] = [523.25, 659.25, 783.99, 987.77, 1174.66]
	for k in notes.size():
		var start_i := int(k * 0.055 * SAMPLE_RATE)
		var f := notes[k]
		var end_i := mini(start_i + int(0.42 * SAMPLE_RATE), n)
		for i in range(start_i, end_i):
			var lt := float(i - start_i) / SAMPLE_RATE
			var env := minf(lt / 0.006, 1.0) * exp(-lt * 6.5)
			var ph := TAU * f * lt
			var s := sin(ph) + 0.28 * sin(2.0 * ph) + 0.12 * sin(3.0 * ph)
			buf[i] += s * env
	return _normalize(buf, 0.80)


func _synth_flow_chime(notes: Array[float], step_delay: float, duration: float) -> PackedFloat32Array:
	var n := int(SAMPLE_RATE * duration)
	var buf := PackedFloat32Array()
	buf.resize(n)
	for k in notes.size():
		var start_i := int(k * step_delay * SAMPLE_RATE)
		var f := notes[k]
		var end_i := mini(start_i + int(0.36 * SAMPLE_RATE), n)
		for i in range(start_i, end_i):
			var lt := float(i - start_i) / SAMPLE_RATE
			var env := minf(lt / 0.016, 1.0) * exp(-lt * 7.2)
			var ph := TAU * f * lt
			var s := sin(ph) + 0.14 * sin(2.0 * ph)
			buf[i] += s * env
	return _normalize(buf, 0.72)


func _synth_breeze(duration: float) -> PackedFloat32Array:
	var n := int(SAMPLE_RATE * duration)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1505
	var lp1 := 0.0
	var lp2 := 0.0
	var a := 0.09
	for i in n:
		var t := float(i) / SAMPLE_RATE
		var x := rng.randf_range(-1.0, 1.0)
		lp1 += (x - lp1) * a
		lp2 += (lp1 - lp2) * a
		var und := 0.85 + 0.15 * sin(TAU * t / 3.0)
		buf[i] = lp2 * und
	_crossfade_loop(buf, 0.12)
	return _normalize(buf, 0.28)


func _synth_water_lap(duration: float) -> PackedFloat32Array:
	var n := int(SAMPLE_RATE * duration)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1606
	var lp1 := 0.0
	var lp2 := 0.0
	var bp1 := 0.0
	var bp2 := 0.0
	var tr1 := 0.0
	var prev := 0.0
	var a := 0.11
	for i in n:
		var t := float(i) / SAMPLE_RATE
		var x := rng.randf_range(-1.0, 1.0)
		lp1 += (x - lp1) * a
		lp2 += (lp1 - lp2) * a
		bp1 += (x - bp1) * 0.35
		bp2 += (bp1 - bp2) * 0.35
		var band := bp1 - bp2
		tr1 = 0.7 * (tr1 + x - prev)
		prev = x
		var wave := 0.55 + 0.30 * sin(TAU * 0.33 * t) + 0.15 * sin(TAU * 0.67 * t + 1.1)
		var trickle := tr1 * (0.14 + 0.08 * sin(TAU * 0.67 * t + 0.4))
		buf[i] = (lp2 * 1.6 + band * 0.55) * wave + trickle * 0.35
	_crossfade_loop(buf, 0.12)
	return _normalize(buf, 0.32)


func _synth_rain(duration: float) -> PackedFloat32Array:
	var n := int(SAMPLE_RATE * duration)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1660
	var lp1 := 0.0
	var lp2 := 0.0
	var hp := 0.0
	var prev := 0.0
	for i in n:
		var x := rng.randf_range(-1.0, 1.0)
		lp1 += (x - lp1) * 0.22
		lp2 += (lp1 - lp2) * 0.16
		hp = 0.78 * (hp + x - prev)
		prev = x
		var patter := hp * (0.28 if rng.randf() < 0.015 else 0.05)
		buf[i] = lp2 * 0.85 + patter
	_crossfade_loop(buf, 0.12)
	return _normalize(buf, 0.30)


func _synth_bird(duration: float, seed_val: int, syllables: Array) -> PackedFloat32Array:
	var n := int(SAMPLE_RATE * duration)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1700 + seed_val
	var jitter := rng.randf_range(0.985, 1.015)
	for syl in syllables:
		var start := float(syl[0])
		var dur := float(syl[1])
		var f0 := float(syl[2]) * jitter
		var f1 := float(syl[3]) * jitter
		var start_i := int(start * SAMPLE_RATE)
		var end_i := mini(start_i + int(dur * SAMPLE_RATE), n)
		var phase := 0.0
		for i in range(start_i, end_i):
			var lt := float(i - start_i) / SAMPLE_RATE
			var u := clampf(lt / dur, 0.0, 1.0)
			var f := lerpf(f0, f1, u)
			phase += TAU * f / SAMPLE_RATE
			var env := 0.5 - 0.5 * cos(TAU * u)
			var s := sin(phase) + 0.18 * sin(2.0 * phase)
			buf[i] += s * env
	return _normalize(buf, 0.55)


func _synth_frog(duration: float, seed_val: int, f_start: float, f_end: float, pulse_rate: float) -> PackedFloat32Array:
	var n := int(SAMPLE_RATE * duration)
	var buf := PackedFloat32Array()
	buf.resize(n)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1800 + seed_val
	var jitter := rng.randf_range(0.98, 1.02)
	var phase := 0.0
	for i in n:
		var t := float(i) / SAMPLE_RATE
		var u := clampf(t / duration, 0.0, 1.0)
		var f := lerpf(f_start, f_end, u * u)
		phase += TAU * f * jitter / SAMPLE_RATE
		var env := sin(PI * u)
		var pulse := 0.5 + 0.5 * sin(TAU * pulse_rate * t)
		var tone := sin(phase) + 0.22 * sin(2.0 * phase)
		buf[i] = tone * env * pulse
	return _normalize(buf, 0.55)


func _play_wav(stream: AudioStreamWAV, db: float, pitch: float) -> void:
	if _pool.is_empty():
		return
	var p := _pool[_next]
	_next = (_next + 1) % _pool.size()
	p.stream = stream
	p.volume_db = db
	p.pitch_scale = pitch
	if not _dummy_audio: p.play()


func _play_amb(stream: AudioStreamWAV, db: float, pitch: float) -> void:
	if _amb_pool.is_empty():
		return
	var p := _amb_pool[_amb_next]
	_amb_next = (_amb_next + 1) % _amb_pool.size()
	p.stream = stream
	p.volume_db = db
	p.pitch_scale = pitch
	if not _dummy_audio: p.play()


func play_bramble_crunch(intensity := 1.0) -> void:
	if _shutting_down: return
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last_bramble < 0.11: return
	_last_bramble = now
	sfx_counts[&"bramble_crunch"] = sfx_counts.get(&"bramble_crunch", 0) + 1
	var db := lerpf(-16.0, -9.0, clampf(intensity, 0.0, 1.0))
	var pitch := randf_range(0.86, 1.16)
	if ResourceLoader.exists(DIR + "bramble_crunch.ogg"):
		play("bramble_crunch", db, pitch)
	else:
		_play_wav(_proc_streams[&"bramble_crunch"], db, pitch)


func play_reed_slice(intensity := 1.0) -> void:
	if _shutting_down: return
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last_reed < 0.09: return
	_last_reed = now
	sfx_counts[&"reed_slice"] = sfx_counts.get(&"reed_slice", 0) + 1
	var db := lerpf(-15.0, -8.0, clampf(intensity, 0.0, 1.0))
	var pitch := randf_range(0.90, 1.18)
	if ResourceLoader.exists(DIR + "reed_slice.ogg"):
		play("reed_slice", db, pitch)
	else:
		_play_wav(_proc_streams[&"reed_slice"], db, pitch)


func play_vine_snip(intensity := 1.0) -> void:
	if _shutting_down: return
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last_vine < 0.09: return
	_last_vine = now
	sfx_counts[&"vine_snip"] = sfx_counts.get(&"vine_snip", 0) + 1
	var db := lerpf(-14.5, -7.5, clampf(intensity, 0.0, 1.0))
	var pitch := randf_range(1.06, 1.32)
	if ResourceLoader.exists(DIR + "reed_slice.ogg"):
		play("reed_slice", db, pitch)
	else:
		_play_wav(_proc_streams[&"reed_slice"], db, pitch)


func play_solar_charge() -> void:
	if _shutting_down: return
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last_solar < 0.45: return
	_last_solar = now
	sfx_counts[&"solar_charge"] = sfx_counts.get(&"solar_charge", 0) + 1
	var stream: AudioStreamWAV = _proc_streams.get(&"flow_tier_2")
	if stream:
		_play_wav(stream, -15.0, randf_range(1.12, 1.24))


func play_water_splash(intensity := 1.0) -> void:
	if _shutting_down: return
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last_splash < 0.16: return
	_last_splash = now
	sfx_counts[&"water_splash"] = sfx_counts.get(&"water_splash", 0) + 1
	var db := lerpf(-19.0, -11.0, clampf(intensity, 0.0, 1.0))
	var pitch := randf_range(0.88, 1.22)
	if ResourceLoader.exists(DIR + "water_splash.ogg"):
		play("water_splash", db, pitch)
	else:
		_play_wav(_proc_streams[&"water_splash"], db, pitch)


func play_apple_squish(flow := 0.0) -> void:
	if _shutting_down: return
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last_apple < 0.06: return
	_last_apple = now
	sfx_counts[&"apple_squish"] = sfx_counts.get(&"apple_squish", 0) + 1
	var pitch := clampf(0.88 + flow * 0.35 + randf_range(-0.04, 0.04), 0.82, 1.38)
	if ResourceLoader.exists(DIR + "apple_squish.ogg"):
		play("apple_squish", -9.0, pitch)
	else:
		_play_wav(_proc_streams[&"apple_squish"], -9.0, pitch)


func play_upgrade_fanfare() -> void:
	if _shutting_down: return
	sfx_counts[&"upgrade_fanfare"] = sfx_counts.get(&"upgrade_fanfare", 0) + 1
	if ResourceLoader.exists(DIR + "upgrade_chime.ogg"):
		play("upgrade_chime", -7.0, randf_range(0.98, 1.03))
	else:
		_play_wav(_proc_streams[&"upgrade_fanfare"], -8.0, randf_range(0.98, 1.03))
		play("upgrade", -12.0, randf_range(0.97, 1.04))


func play_treasure_jingle() -> void:
	if _shutting_down: return
	sfx_counts[&"treasure_jingle"] = sfx_counts.get(&"treasure_jingle", 0) + 1
	if ResourceLoader.exists(DIR + "treasure_jingle.ogg"):
		play("treasure_jingle", -5.0, randf_range(0.98, 1.02))
	else:
		play("find", -5.0)


func set_ambient_state(lawn_id: String, restoration: float) -> void:
	ambient_lawn = lawn_id
	ambient_restoration = 0.0 if (is_nan(restoration) or is_inf(restoration)) else clampf(restoration, 0.0, 1.0)
	ambient_breeze_db = lerpf(-26.0, -21.0, ambient_restoration)
	if lawn_id == "pond":
		ambient_water_db = lerpf(-22.0, -15.0, ambient_restoration)
		ambient_frog_gain = clampf(remap(ambient_restoration, 0.08, 0.95, 0.15, 1.0), 0.0, 1.0)
		ambient_bird_gain = clampf(remap(ambient_restoration, 0.45, 0.95, 0.0, 0.45), 0.0, 0.45)
	elif lawn_id in ["greenhouse", "vineyard"]:
		ambient_water_db = -60.0
		ambient_frog_gain = 0.0
		ambient_bird_gain = clampf(remap(ambient_restoration, 0.05, 0.95, 0.18, 1.0), 0.0, 1.0)
	elif lawn_id == "estate":
		ambient_water_db = lerpf(-26.0, -18.0, ambient_restoration)
		ambient_frog_gain = 0.0
		ambient_bird_gain = clampf(remap(ambient_restoration, 0.05, 0.95, 0.22, 1.0), 0.0, 1.0)
	else:
		ambient_water_db = -60.0
		ambient_frog_gain = 0.0
		ambient_bird_gain = clampf(remap(ambient_restoration, 0.10, 0.95, 0.05, 1.0), 0.0, 1.0)


func set_weather_rain(intensity: float) -> void:
	_weather_rain = clampf(intensity, 0.0, 1.0)
	ambient_rain_db = -60.0 if _weather_rain <= 0.01 else lerpf(-34.0, -15.5, _weather_rain)


func _process(dt: float) -> void:
	if _shutting_down: return
	_amb_time += dt
	if _motor and get_tree().paused:
		_motor.volume_db = lerpf(_motor.volume_db, -60.0, 1.0 - exp(-dt * 12.0))
	if _breeze_player:
		_breeze_player.volume_db = lerpf(_breeze_player.volume_db, ambient_breeze_db + sin(_amb_time * 0.45) * 1.4, 1.0 - exp(-dt * 2.5))
	if _water_amb_player:
		_water_amb_player.volume_db = lerpf(_water_amb_player.volume_db, ambient_water_db, 1.0 - exp(-dt * 3.0))
	if _rain_player:
		_rain_player.volume_db = lerpf(_rain_player.volume_db, ambient_rain_db, 1.0 - exp(-dt * 2.8))
	if ambient_bird_gain > 0.02:
		_bird_timer -= dt
		if _bird_timer <= 0.0:
			var stream: AudioStreamWAV = _proc_streams.get(StringName("bird_%d" % randi_range(0, 2)))
			if stream:
				_play_amb(stream, lerpf(-30.0, -19.0, ambient_bird_gain), randf_range(0.92, 1.12))
			_bird_timer = lerpf(20.0, 10.0, ambient_bird_gain) * randf_range(0.85, 1.45)
	if ambient_frog_gain > 0.02:
		_frog_timer -= dt
		if _frog_timer <= 0.0:
			var stream: AudioStreamWAV = _proc_streams.get(StringName("frog_%d" % randi_range(0, 1)))
			if stream:
				_play_amb(stream, lerpf(-27.0, -14.0, ambient_frog_gain), randf_range(0.88, 1.14))
			_frog_timer = lerpf(7.5, 2.4, ambient_frog_gain) * randf_range(0.75, 1.35)


func _track_tween(tw: Tween) -> void:
	var alive: Array[Tween] = []
	for t in _tweens:
		if t and t.is_valid():
			alive.append(t)
	_tweens = alive
	_tweens.append(tw)


func play(file: String, db := 0.0, pitch := 1.0) -> void:
	if _shutting_down: return
	var p := _pool[_next]
	_next = (_next + 1) % _pool.size()
	p.stream = load(DIR + file + ".ogg")
	p.volume_db = db
	p.pitch_scale = pitch
	if not _dummy_audio: p.play()


func snip(intensity: float) -> void:
	if _shutting_down: return
	var now := Time.get_ticks_msec() / 1000.0
	if now - _last_cut < 0.085: return
	_last_cut = now
	play("cut_%d" % randi_range(1, 3), lerpf(-16.5, -9.5, clampf(intensity, 0.0, 1.0)), randf_range(0.88, 1.22))


## Quiet flat-pitched coin tick; flow state is signaled by milestone chimes instead.
func coin(_flow := 0.0) -> void:
	if _shutting_down: return
	play("coin", -24.0, randf_range(0.78, 0.86))


func update_flow(flow: float, max_flow := 1.0) -> void:
	if _shutting_down: return
	var frac := clampf(flow / maxf(max_flow, 0.001), 0.0, 1.0)
	if frac <= 0.01:
		if flow_tier >= 1:
			flow_tier = 0
			sfx_counts[&"flow_drop"] = sfx_counts.get(&"flow_drop", 0) + 1
			_play_wav(_proc_streams[&"flow_drop"], -20.0, 1.0)
		return
	var target := 0
	for i in FLOW_TIERS.size():
		if frac >= FLOW_TIERS[i]:
			target = i + 1
	if target > flow_tier:
		flow_tier = target
		var now := Time.get_ticks_msec() / 1000.0
		if _last_flow_chime < 0.0 or now - _last_flow_chime >= 0.30:
			_last_flow_chime = now
			sfx_counts[&"flow_tier"] = sfx_counts.get(&"flow_tier", 0) + 1
			var stream: AudioStreamWAV = _proc_streams.get(StringName("flow_tier_%d" % flow_tier))
			if stream:
				_play_wav(stream, lerpf(-15.5, -12.5, float(flow_tier - 1) / 3.0), 1.0)
	elif target < flow_tier:
		while flow_tier > target and frac < FLOW_TIERS[flow_tier - 1] - FLOW_HYSTERESIS:
			flow_tier -= 1


func reset_flow() -> void:
	flow_tier = 0


func motor(throttle: float, load_: float) -> void:
	if _shutting_down: return
	_motor.volume_db = lerpf(_motor.volume_db, -60.0 if throttle < 0.02 else lerpf(-32, -20, throttle), 0.12)
	_motor.pitch_scale = lerpf(_motor.pitch_scale, 0.7 + 0.55 * throttle - 0.35 * load_, 0.1)


func start_music() -> void:
	if _shutting_down: return
	Music.play_lawn(Game.lawn_id)


## The soundtrack softens while the shop is open.
func muffle(on: bool) -> void:
	if _shutting_down: return
	Music.set_docked(on)


func shutdown() -> void:
	if _shutting_down: return
	_shutting_down = true
	for t in _tweens:
		if t and t.is_valid():
			t.kill()
	_tweens.clear()
	for p in _pool:
		if p:
			p.stop()
			p.stream = null
	for p in _amb_pool:
		if p:
			p.stop()
			p.stream = null
	for p in [_motor, _ambience_base, _breeze_player, _water_amb_player, _rain_player]:
		if p:
			p.stop()
			p.stream = null
	_proc_streams.clear()
	flow_tier = 0


func _exit_tree() -> void:
	shutdown()
