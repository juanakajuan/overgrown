extends Node
## Adaptive cozy music manager: per-lawn tracks, dual-deck crossfading,
## dock ducking, title softness, and mowing flow-streak warmth.

const BUS_NAME := &"Music"
const FALLBACK_PATH := "res://assets/audio/music.ogg"

const TRACK_PATHS: Dictionary[StringName, String] = {
	&"front": "res://assets/audio/music/front_lawn.ogg",
	&"orchard": "res://assets/audio/music/orchard.ogg",
	&"pond": "res://assets/audio/music/pond.ogg",
	&"greenhouse": "res://assets/audio/music/greenhouse.ogg",
	&"vineyard": "res://assets/audio/music/vineyard.ogg",
	&"estate": "res://assets/audio/music/estate.ogg",
}

const TRACK_LABELS: Dictionary[StringName, String] = {
	&"front": "Front Lawn",
	&"orchard": "The Orchard",
	&"pond": "The Pond",
	&"greenhouse": "The Greenhouse",
	&"vineyard": "The Vineyard",
	&"estate": "The Grand Estate",
}

const BASE_DB := -12.0
const SILENT_DB := -48.0
const TITLE_DUCK_DB := -3.0
const DOCK_DUCK_DB := -4.5
const FLOW_BOOST_DB := 2.8
const FLOW_PITCH_LIFT := 0.015

const CUTOFF_OPEN_HZ := 20000.0
const CUTOFF_TITLE_HZ := 6500.0
const CUTOFF_DOCK_HZ := 1150.0
const DEFAULT_FADE_SEC := 1.8

var current_track: StringName = &""
var track_override: StringName = &""
var title_mode := false
var docked := false
var flow_intensity := 0.0
var is_crossfading := false
var crossfade_count := 0
var current_cutoff_hz := CUTOFF_OPEN_HZ
var target_cutoff_hz := CUTOFF_OPEN_HZ
var current_mix_db := BASE_DB
var target_mix_db := BASE_DB

var _decks: Array[AudioStreamPlayer] = []
var _deck_weights: Array[float] = [0.0, 0.0]
var _active_deck := 0
var _requested_lawn: StringName = &"front"
var _streams: Dictionary[StringName, AudioStream] = {}
var _lowpass: AudioEffectLowPassFilter
var _fade_elapsed := 0.0
var _fade_duration := DEFAULT_FADE_SEC
var _started := false
var _shutting_down := false
var _dummy_audio := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_dummy_audio = AudioServer.get_driver_name() == "Dummy"
	_ensure_music_bus()
	for i in 2:
		var p := AudioStreamPlayer.new()
		p.bus = BUS_NAME
		p.volume_db = SILENT_DB
		add_child(p)
		_decks.append(p)


func _ensure_music_bus() -> void:
	var bus := AudioServer.get_bus_index(BUS_NAME)
	if bus == -1:
		bus = AudioServer.bus_count
		AudioServer.add_bus(bus)
		AudioServer.set_bus_name(bus, String(BUS_NAME))
		AudioServer.set_bus_send(bus, &"Master")
	if _lowpass == null:
		_lowpass = AudioEffectLowPassFilter.new()
		_lowpass.cutoff_hz = CUTOFF_OPEN_HZ
		AudioServer.add_bus_effect(bus, _lowpass)


func _resolve_track(lawn_id: StringName) -> StringName:
	if track_override != &"" and TRACK_PATHS.has(track_override):
		return track_override
	if TRACK_PATHS.has(lawn_id):
		return lawn_id
	return &"front"


func _load_track_stream(track_id: StringName) -> AudioStream:
	if _streams.has(track_id):
		return _streams[track_id]
	var path: String = TRACK_PATHS.get(track_id, FALLBACK_PATH)
	if not ResourceLoader.exists(path):
		path = FALLBACK_PATH
	var stream: AudioStream = load(path)
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	if stream:
		_streams[track_id] = stream
	return stream


func set_context(lawn_id: String, is_title: bool, is_docked: bool, fade_sec := DEFAULT_FADE_SEC) -> void:
	if _shutting_down: return
	_requested_lawn = StringName(lawn_id)
	title_mode = is_title
	docked = is_docked and not is_title
	_update_targets()
	play_track(_resolve_track(_requested_lawn), fade_sec)


func play_lawn(lawn_id: String, fade_sec := DEFAULT_FADE_SEC) -> void:
	if _shutting_down: return
	_requested_lawn = StringName(lawn_id)
	title_mode = false
	_update_targets()
	play_track(_resolve_track(_requested_lawn), fade_sec)


func set_title_mode(on: bool, lawn_id := "front", fade_sec := DEFAULT_FADE_SEC) -> void:
	if _shutting_down: return
	title_mode = on
	if on:
		docked = false
		flow_intensity = 0.0
	_requested_lawn = StringName(lawn_id)
	_update_targets()
	play_track(_resolve_track(_requested_lawn), fade_sec)


func set_docked(on: bool) -> void:
	if _shutting_down: return
	docked = on and not title_mode
	if docked:
		flow_intensity = 0.0
	_update_targets()


func set_flow(flow: float, max_flow := 1.0) -> void:
	if _shutting_down: return
	if docked or title_mode:
		flow_intensity = 0.0
	else:
		var frac := flow / maxf(max_flow, 0.001)
		flow_intensity = 0.0 if (is_nan(frac) or is_inf(frac)) else clampf(frac, 0.0, 1.0)
	_update_targets()


func set_track_override(track_id: StringName, fade_sec := 1.0) -> void:
	if _shutting_down: return
	track_override = track_id if TRACK_PATHS.has(track_id) else &""
	play_track(_resolve_track(_requested_lawn), fade_sec)


func play_track(track_id: StringName, fade_sec := DEFAULT_FADE_SEC) -> void:
	if _shutting_down or _decks.size() < 2: return
	var resolved := track_id if TRACK_PATHS.has(track_id) else &"front"
	if _started and current_track == resolved and _decks[_active_deck].stream != null:
		return
	var stream := _load_track_stream(resolved)
	if stream == null: return
	var next_deck := 1 - _active_deck
	var outgoing := _decks[_active_deck]
	var incoming := _decks[next_deck]
	incoming.stop()
	incoming.stream = stream
	incoming.volume_db = SILENT_DB
	if not _dummy_audio:
		incoming.play()
	_active_deck = next_deck
	var had_track := _started and current_track != &""
	current_track = resolved
	_started = true
	_fade_duration = maxf(fade_sec, 0.05)
	_fade_elapsed = 0.0
	if had_track and outgoing.stream != null:
		is_crossfading = true
		crossfade_count += 1
		_deck_weights[next_deck] = 0.0
		_deck_weights[1 - next_deck] = maxf(_deck_weights[1 - next_deck], 0.05)
	else:
		is_crossfading = true
		_deck_weights[next_deck] = 0.0
		_deck_weights[1 - next_deck] = 0.0
	_update_targets()
	_apply_deck_levels()


func _update_targets() -> void:
	if docked:
		target_cutoff_hz = CUTOFF_DOCK_HZ
		target_mix_db = BASE_DB + DOCK_DUCK_DB
	elif title_mode:
		target_cutoff_hz = CUTOFF_TITLE_HZ
		target_mix_db = BASE_DB + TITLE_DUCK_DB
	else:
		target_cutoff_hz = CUTOFF_OPEN_HZ
		target_mix_db = BASE_DB + FLOW_BOOST_DB * flow_intensity


func _process(dt: float) -> void:
	if _shutting_down or not _started: return
	var k_mix := 1.0 - exp(-dt * 4.5)
	current_cutoff_hz = lerpf(current_cutoff_hz, target_cutoff_hz, k_mix)
	current_mix_db = lerpf(current_mix_db, target_mix_db, k_mix)
	if _lowpass:
		_lowpass.cutoff_hz = current_cutoff_hz

	if is_crossfading:
		_fade_elapsed += dt
		var u := clampf(_fade_elapsed / _fade_duration, 0.0, 1.0)
		var out_deck := 1 - _active_deck
		# Equal-power crossfade curve
		_deck_weights[_active_deck] = sin(u * PI * 0.5)
		_deck_weights[out_deck] = cos(u * PI * 0.5) if _decks[out_deck].stream != null else 0.0
		if u >= 1.0:
			is_crossfading = false
			_deck_weights[_active_deck] = 1.0
			_deck_weights[out_deck] = 0.0
			_decks[out_deck].stop()
	_apply_deck_levels()


func _apply_deck_levels() -> void:
	var pitch := 1.0 + (FLOW_PITCH_LIFT * flow_intensity if (not docked and not title_mode) else 0.0)
	for i in _decks.size():
		var p := _decks[i]
		var w := _deck_weights[i]
		if w <= 0.001:
			p.volume_db = SILENT_DB
		else:
			p.volume_db = current_mix_db + linear_to_db(w)
		p.pitch_scale = lerpf(p.pitch_scale, pitch, 0.15)


func status_summary() -> String:
	var name: String = TRACK_LABELS.get(current_track, "None")
	var tag := "Auto" if track_override == &"" else "Override"
	var mode := "Docked" if docked else ("Title" if title_mode else ("Flow %d%%" % roundi(flow_intensity * 100.0)))
	return "%s (%s · %s)" % [name, tag, mode]


func active_player() -> AudioStreamPlayer:
	return _decks[_active_deck] if _decks.size() > _active_deck else null


func shutdown() -> void:
	if _shutting_down: return
	_shutting_down = true
	is_crossfading = false
	_started = false
	for p in _decks:
		if p:
			p.stop()
			p.stream = null
	var bus := AudioServer.get_bus_index(BUS_NAME)
	if bus != -1 and _lowpass:
		for i in range(AudioServer.get_bus_effect_count(bus) - 1, -1, -1):
			if AudioServer.get_bus_effect(bus, i) == _lowpass:
				AudioServer.remove_bus_effect(bus, i)
	_lowpass = null
	_streams.clear()
	flow_intensity = 0.0
	docked = false
	title_mode = false


func _exit_tree() -> void:
	shutdown()
