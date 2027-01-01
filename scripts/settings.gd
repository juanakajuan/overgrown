extends Node
## Persistent user settings, separate from save-game progress.

signal changed(key: StringName, value: Variant)

const TABS: Array[Dictionary] = [
	{id = &"video", label = "Video"},
	{id = &"graphics", label = "Graphics"},
	{id = &"audio", label = "Audio"},
	{id = &"camera", label = "Camera"},
	{id = &"controls", label = "Controls"},
]

const SCHEMA: Array[Dictionary] = [
	{key = &"window_mode", tab = &"video", label = "Window Mode", desc = "Fullscreen, windowed, or borderless window", kind = &"choice", options = ["Fullscreen", "Windowed", "Borderless"], default = 0},
	{key = &"vsync", tab = &"video", label = "VSync", desc = "Sync frame rate to display refresh rate", kind = &"toggle", default = false},
	{key = &"fps_limit", tab = &"video", label = "FPS Limit", desc = "Cap maximum frame rate", kind = &"choice", options = ["Unlimited", "60", "120", "144", "240"], default = 0},
	{key = &"msaa", tab = &"video", label = "Anti-Aliasing (MSAA)", desc = "Smooth jagged 3D edges", kind = &"choice", options = ["Off", "2x", "4x"], default = 0},
	{key = &"shadows", tab = &"graphics", label = "Shadows", desc = "Sunlight shadows across the garden", kind = &"toggle", default = true},
	{key = &"shadow_quality", tab = &"graphics", label = "Shadow Detail", desc = "Resolution and softness of sun shadows", kind = &"choice", options = ["Low", "Medium", "High"], default = 2},
	{key = &"ambient_occlusion", tab = &"graphics", label = "Ground Shading", desc = "Soft contact shadows around tall grass and mowers", kind = &"toggle", default = true},
	{key = &"grass_detail", tab = &"graphics", label = "Grass Detail", desc = "Blade density and curvature on the lawn", kind = &"choice", options = ["Low", "Medium", "High"], default = 2},
	{key = &"dof", tab = &"graphics", label = "Depth of Field", desc = "Soft background blur in close-up views", kind = &"toggle", default = true},
	{key = &"show_fps", tab = &"video", label = "Show FPS", desc = "Display frame rate counter in the corner", kind = &"toggle", default = true},

	{key = &"master_volume", tab = &"audio", label = "Master Volume", desc = "Overall game volume", kind = &"slider", min = 0, max = 100, step = 5, suffix = "%", default = 50},
	{key = &"sfx_volume", tab = &"audio", label = "Sound Effects", desc = "Mower motor, grass cutting, coins, and UI", kind = &"slider", min = 0, max = 100, step = 5, suffix = "%", default = 100},
	{key = &"music_volume", tab = &"audio", label = "Music", desc = "Boombox soundtrack volume", kind = &"slider", min = 0, max = 100, step = 5, suffix = "%", default = 100},
	{key = &"ambience_volume", tab = &"audio", label = "Ambience", desc = "Birds, breeze, and garden atmosphere", kind = &"slider", min = 0, max = 100, step = 5, suffix = "%", default = 100},

	{key = &"camera_shake", tab = &"camera", label = "Camera Shake", desc = "Camera lead, sway, and speed zoom while driving", kind = &"slider", min = 0, max = 100, step = 5, suffix = "%", default = 100},
	{key = &"camera_zoom", tab = &"camera", label = "Camera Zoom", desc = "Distance from the mower while driving", kind = &"slider", min = 60, max = 160, step = 5, suffix = "%", default = 100},
	{key = &"pollen", tab = &"camera", label = "Pollen Particles", desc = "Floating pollen motes in the garden air", kind = &"toggle", default = true},

	{key = &"mouse_drive", tab = &"controls", label = "Hold Mouse to Drive", desc = "Steer toward the cursor while holding left click", kind = &"toggle", default = true},
	{key = &"invert_zoom", tab = &"controls", label = "Invert Scroll Zoom", desc = "Reverse mouse wheel zoom direction", kind = &"toggle", default = false},
]

const FPS_LIMITS: Array[int] = [0, 60, 120, 144, 240]
const MSAA_MODES: Array[Viewport.MSAA] = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X]
const AUDIO_BUSES: Dictionary[StringName, String] = {
	&"master_volume": "Master",
	&"sfx_volume": "SFX",
	&"music_volume": "Music",
	&"ambience_volume": "Ambience",
}

const UNFOCUSED_FPS := 30

var config_path := "user://settings.cfg"
var persist := true

var _by_key: Dictionary[StringName, Dictionary] = {}
var _values: Dictionary[StringName, Variant] = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for entry in SCHEMA:
		_by_key[entry.key] = entry
		_values[entry.key] = entry.default
	_ensure_audio_buses()
	if "--check" in OS.get_cmdline_user_args():
		config_path = "user://check_settings.cfg"
		DirAccess.remove_absolute(config_path)
	load_settings()
	apply_all()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_FOCUS_OUT: Engine.max_fps = UNFOCUSED_FPS
		NOTIFICATION_APPLICATION_FOCUS_IN: _apply_key(&"fps_limit")


func _ensure_audio_buses() -> void:
	for bus_name: String in ["SFX", "Music", "Ambience"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			var idx := AudioServer.bus_count
			AudioServer.add_bus(idx)
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, &"Master")


func get_value(key: StringName) -> Variant:
	return _values.get(key)


func set_value(key: StringName, value: Variant, save := true) -> void:
	if not _by_key.has(key): return
	var coerced: Variant = _coerce(_by_key[key], value)
	if _values.get(key) == coerced: return
	_values[key] = coerced
	_apply_key(key)
	changed.emit(key, coerced)
	if save: save_settings()


func reset_defaults() -> void:
	for entry in SCHEMA:
		set_value(entry.key, entry.default, false)
	save_settings()


func apply_all() -> void:
	for entry in SCHEMA:
		_apply_key(entry.key)


func apply_audio() -> void:
	for key in AUDIO_BUSES:
		_apply_key(key)


# Graphics controls used to share the Video tab. Preserve existing configs.
func _section(entry: Dictionary) -> String:
	return "video" if entry.tab == &"graphics" else String(entry.tab)


func save_settings() -> void:
	if not persist: return
	var cfg := ConfigFile.new()
	for entry in SCHEMA:
		cfg.set_value(_section(entry), String(entry.key), _values[entry.key])
	cfg.save(config_path)


func load_settings() -> void:
	for entry in SCHEMA:
		_values[entry.key] = entry.default
	var cfg := ConfigFile.new()
	if cfg.load(config_path) != OK: return
	for entry in SCHEMA:
		var sec := _section(entry)
		var k := String(entry.key)
		if cfg.has_section_key(sec, k):
			_values[entry.key] = _coerce(entry, cfg.get_value(sec, k, entry.default))
	apply_all()


func _coerce(entry: Dictionary, value: Variant) -> Variant:
	match entry.kind:
		&"slider":
			return clampi(roundi(float(value)), int(entry.min), int(entry.max))
		&"toggle":
			return bool(value)
		&"choice":
			return clampi(int(value), 0, (entry.options as Array).size() - 1)
	return value


func _apply_key(key: StringName) -> void:
	var val: Variant = _values[key]
	if AUDIO_BUSES.has(key):
		var bus_idx := AudioServer.get_bus_index(AUDIO_BUSES[key])
		if bus_idx != -1:
			var linear := clampf(float(val) / 100.0, 0.0, 1.0)
			AudioServer.set_bus_mute(bus_idx, linear <= 0.001)
			AudioServer.set_bus_volume_db(bus_idx, linear_to_db(maxf(linear, 0.0001)))
		return
	var headless := DisplayServer.get_name() == "headless"
	match key:
		&"window_mode":
			if headless: return
			match int(val):
				0:
					DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
					DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
				1:
					DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
					DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
				2:
					DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
					DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
		&"vsync":
			if headless: return
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if bool(val) else DisplayServer.VSYNC_DISABLED)
		&"fps_limit":
			Engine.max_fps = FPS_LIMITS[int(val)]
		&"msaa":
			var vp := get_viewport()
			if vp != null: vp.msaa_3d = MSAA_MODES[int(val)]
		&"shadow_quality":
			if headless: return
			RenderingServer.directional_shadow_atlas_set_size(1024 << int(val), false)
			var filters := [RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, RenderingServer.SHADOW_QUALITY_SOFT_LOW]
			RenderingServer.directional_soft_shadow_filter_set_quality(filters[int(val)])
