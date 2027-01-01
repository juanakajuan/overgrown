extends Node
## Persistent user settings, separate from save-game progress.

signal changed(key: StringName, value: Variant)

const TABS: Array[Dictionary] = [
	{id = &"video", label = "Video"},
	{id = &"graphics", label = "Graphics"},
	{id = &"audio", label = "Audio"},
	{id = &"camera", label = "Camera"},
	{id = &"controls", label = "Controls"},
	{id = &"accessibility", label = "Accessibility"},
]

const SCHEMA: Array[Dictionary] = [
	{key = &"window_mode", tab = &"video", label = "Window Mode", desc = "Fullscreen, windowed, or borderless window", kind = &"choice", options = ["Fullscreen", "Windowed", "Borderless"], default = 0},
	{key = &"vsync", tab = &"video", label = "VSync", desc = "Sync frame rate to display refresh rate", kind = &"toggle", default = false},
	{key = &"fps_limit", tab = &"video", label = "FPS Limit", desc = "Cap maximum frame rate", kind = &"choice", options = ["Unlimited", "60", "120", "144", "240"], default = 0},
	{key = &"msaa", tab = &"video", label = "Anti-Aliasing (MSAA)", desc = "Smooth jagged 3D edges", kind = &"choice", options = ["Off", "2x", "4x"], default = 0},
	{key = &"shadows", tab = &"graphics", label = "Shadows", desc = "Sunlight shadows across the garden", kind = &"toggle", default = true},
	{key = &"shadow_quality", tab = &"graphics", label = "Shadow Detail", desc = "Ultra adds moving shadows from nearby grass", kind = &"choice", options = ["Low", "Medium", "High", "Ultra"], default = 2},
	{key = &"ambient_occlusion", tab = &"graphics", label = "Ground Shading", desc = "Soft contact shadows around tall grass and mowers", kind = &"toggle", default = true},
	{key = &"grass_detail", tab = &"graphics", label = "Grass Detail", desc = "Ultra adds broad leaves, clover and wildflowers", kind = &"choice", options = ["Low", "Medium", "High", "Ultra"], default = 2},
	{key = &"ground_detail", tab = &"graphics", label = "Ground Detail", desc = "Exposed soil, patchy turf and scattered clippings", kind = &"toggle", default = true},
	{key = &"sunlight", tab = &"graphics", label = "Sunlight", desc = "Warm highlights and soft atmospheric light", kind = &"toggle", default = true},
	{key = &"layered_wind", tab = &"graphics", label = "Layered Wind", desc = "Rolling gusts across the grass and flowers", kind = &"toggle", default = true},
	{key = &"dof", tab = &"graphics", label = "Depth of Field", desc = "Soft background blur in close-up views", kind = &"toggle", default = true},
	{key = &"show_fps", tab = &"video", label = "Show FPS", desc = "Display frame rate counter in the corner", kind = &"toggle", default = true},

	{key = &"master_volume", tab = &"audio", label = "Master Volume", desc = "Overall game volume", kind = &"slider", min = 0, max = 100, step = 5, suffix = "%", default = 50},
	{key = &"sfx_volume", tab = &"audio", label = "Sound Effects", desc = "Mower motor, grass cutting, coins, and UI", kind = &"slider", min = 0, max = 100, step = 5, suffix = "%", default = 100},
	{key = &"music_volume", tab = &"audio", label = "Music Volume", desc = "Adaptive garden soundtrack volume", kind = &"slider", min = 0, max = 100, step = 5, suffix = "%", default = 100},
	{key = &"ambience_volume", tab = &"audio", label = "Ambience", desc = "Birds, breeze, and garden atmosphere", kind = &"slider", min = 0, max = 100, step = 5, suffix = "%", default = 100},

	{key = &"camera_shake", tab = &"camera", label = "Camera Shake", desc = "Camera lead, sway, and speed zoom while driving", kind = &"slider", min = 0, max = 100, step = 5, suffix = "%", default = 100},
	{key = &"camera_zoom", tab = &"camera", label = "Camera Zoom", desc = "Distance from the mower while driving", kind = &"slider", min = 60, max = 160, step = 5, suffix = "%", default = 100},
	{key = &"pollen", tab = &"camera", label = "Pollen Particles", desc = "Floating pollen motes in the garden air", kind = &"toggle", default = true},

	{key = &"mouse_drive", tab = &"controls", label = "Hold Mouse to Drive", desc = "Steer toward the cursor while holding left click", kind = &"toggle", default = true},
	{key = &"invert_zoom", tab = &"controls", label = "Invert Scroll Zoom", desc = "Reverse mouse wheel zoom direction", kind = &"toggle", default = false},
	{key = &"rumble", tab = &"controls", label = "Controller Rumble", desc = "Subtle vibration pulses on brush, reeds, treasures, and upgrades", kind = &"toggle", default = true},
	{key = &"cursor", tab = &"controls", label = "Cursor", desc = "Custom mouse pointer style", kind = &"choice", options = ["Paper Pointer", "Leaf Tip", "Mini Mower", "Garden Trowel", "Pruning Shears", "System"], default = 0},
	{key = &"cursor_size", tab = &"controls", label = "Cursor Size", desc = "Scale the custom cursor relative to screen resolution", kind = &"slider", min = 50, max = 200, step = 10, suffix = "%", default = 100},

	{key = &"ui_text_scale", tab = &"accessibility", label = "UI Text Scale", desc = "Scale HUD and menu typography for handheld and Steam Deck readability", kind = &"choice", options = ["100% (Default)", "115% (Large)", "130% (Steam Deck)"], default = 0},
	{key = &"reduced_motion", tab = &"accessibility", label = "Reduced Motion", desc = "Disable camera shake, soften transitions, and calm UI and burst motion", kind = &"toggle", default = false},
	{key = &"particle_density", tab = &"accessibility", label = "Weather & Particle Density", desc = "Scale rain, dew sparkles, grass clippings, and celebration particles", kind = &"choice", options = ["Full", "Reduced", "Minimal"], default = 0},
	{key = &"high_contrast_finder", tab = &"accessibility", label = "High-Contrast Grass Finder", desc = "Boost beacon thickness, contrast halo, and HUD directional arrow", kind = &"toggle", default = false},
]

const CURSOR_BASE_PX := 32.0
const CURSOR_REF_WIDTH := 1600.0
const CURSOR_REF_HEIGHT := 900.0
const CURSOR_MIN_PX := 16
const CURSOR_MAX_PX := 256

const CURSORS: Array[Dictionary] = [
	{id = "paper_pointer", hotspot = Vector2(4, 3)},
	{id = "leaf_tip", hotspot = Vector2(4, 4)},
	{id = "mini_mower", hotspot = Vector2(7, 7)},
	{id = "garden_trowel", hotspot = Vector2(4, 4)},
	{id = "pruning_shears", hotspot = Vector2(4, 4)},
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
var _cursor_sources: Dictionary[String, Texture2D] = {}
var _cursor_cache: Dictionary[String, Texture2D] = {}
var _applied_cursor_px := -1
var _applied_cursor_idx := -1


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
	if get_tree() != null and get_tree().root != null:
		get_tree().root.size_changed.connect(_on_window_resized)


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
			call_deferred(&"_on_window_resized")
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
			RenderingServer.directional_shadow_atlas_set_size(1024 << mini(int(val), 2), false)
			var filters := [RenderingServer.SHADOW_QUALITY_HARD, RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM]
			RenderingServer.directional_soft_shadow_filter_set_quality(filters[int(val)])
		&"cursor", &"cursor_size":
			if headless: return
			_apply_cursor(int(_values[&"cursor"]))


func _on_window_resized() -> void:
	if DisplayServer.get_name() == "headless": return
	_apply_cursor(int(_values.get(&"cursor", 0)))


func cursor_pixel_size(win_size := Vector2i.ZERO, size_pct := -1) -> int:
	var sz := win_size
	if sz.x <= 0 or sz.y <= 0:
		if DisplayServer.get_name() != "headless":
			sz = DisplayServer.window_get_size()
		if sz.x <= 0 or sz.y <= 0:
			sz = Vector2i(int(CURSOR_REF_WIDTH), int(CURSOR_REF_HEIGHT))
	var pct := int(_values.get(&"cursor_size", 100)) if size_pct < 0 else size_pct
	var res_scale := minf(float(sz.x) / CURSOR_REF_WIDTH, float(sz.y) / CURSOR_REF_HEIGHT)
	return clampi(roundi(CURSOR_BASE_PX * maxf(res_scale, 0.5) * (float(pct) / 100.0)), CURSOR_MIN_PX, CURSOR_MAX_PX)


func cursor_texture(id: String, state: String, px := -1) -> Texture2D:
	var target_px := cursor_pixel_size() if px <= 0 else clampi(px, CURSOR_MIN_PX, CURSOR_MAX_PX)
	var key := "%s_%s_%d" % [id, state, target_px]
	if _cursor_cache.has(key):
		return _cursor_cache[key]
	var path := "res://assets/cursors/%s_%s.svg" % [id, state]
	if not _cursor_sources.has(path):
		_cursor_sources[path] = load(path) as Texture2D
	var src: Texture2D = _cursor_sources[path]
	if src == null:
		return null
	var img := src.get_image()
	if img == null:
		return src
	if img.get_width() != target_px or img.get_height() != target_px:
		img.resize(target_px, target_px, Image.INTERPOLATE_LANCZOS)
	var tex := ImageTexture.create_from_image(img)
	_cursor_cache[key] = tex
	return tex


func _apply_cursor(index: int) -> void:
	if index < 0 or index >= CURSORS.size():
		if _applied_cursor_idx == index: return
		_applied_cursor_idx = index
		_applied_cursor_px = -1
		Input.set_custom_mouse_cursor(null, Input.CURSOR_ARROW)
		Input.set_custom_mouse_cursor(null, Input.CURSOR_POINTING_HAND)
		return
	var px := cursor_pixel_size()
	if _applied_cursor_idx == index and _applied_cursor_px == px:
		return
	_applied_cursor_idx = index
	_applied_cursor_px = px
	var spec: Dictionary = CURSORS[index]
	var id: String = spec.id
	var hotspot: Vector2 = (spec.hotspot as Vector2) * (float(px) / CURSOR_BASE_PX)
	var arrow_tex := cursor_texture(id, "default", px)
	var hand_tex := cursor_texture(id, "hover", px)
	if arrow_tex != null:
		Input.set_custom_mouse_cursor(arrow_tex, Input.CURSOR_ARROW, hotspot)
	if hand_tex != null:
		Input.set_custom_mouse_cursor(hand_tex, Input.CURSOR_POINTING_HAND, hotspot)
