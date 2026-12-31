extends CanvasLayer
## Only instantiated in a disposable --preview process.

var main: Node3D
var unlimited := false
var flying := false
var panel := PanelContainer.new()
var lawn_choice := OptionButton.new()
var progress := HSlider.new()
var upgrades: Dictionary[StringName, HSlider] = {}
var battery := CheckBox.new()
var fly := CheckBox.new()
var badge: Label


func _ready() -> void:
	main = get_parent()
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 20
	var hud: Hud = main.hud
	DisplayServer.window_set_title("Overgrown · Developer preview")
	main._move_camera(0.0)
	hud._intro.hide()
	badge = hud._label("PREVIEW   ·   F3 menu", hud._strong, 18, Hud.GOLD, 4)
	add_child(badge)
	badge.position = Vector2(46, 138)
	var cover := Control.new()
	add_child(cover)
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cover.add_child(panel)
	panel.position = Vector2(42, 40)
	panel.add_theme_stylebox_override("panel", hud._box(Hud.PAPER, 26, Vector2(30, 23), 16))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 11)
	panel.add_child(box)
	box.add_child(hud._label("Developer preview", hud._display, 38, Hud.INK))
	box.add_child(hud._label("Temporary session   ·   Saving disabled", hud._strong, 19, Hud.LEAF))
	lawn_choice.add_item("Front lawn")
	lawn_choice.add_item("Orchard")
	box.add_child(lawn_choice)
	_slider(box, "Restoration", progress, 100)
	box.add_child(HSeparator.new())
	for id in Game.UPGRADES:
		var slider := HSlider.new()
		upgrades[id] = slider
		_slider(box, Game.UPGRADES[id].name, slider, Game.UPGRADES[id].cap)
	for toggle in [battery, fly]:
		toggle.text = "Unlimited battery" if toggle == battery else "Free camera"
		toggle.add_theme_font_override("font", hud._strong)
		toggle.add_theme_font_size_override("font_size", 21)
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
			toggle.add_theme_color_override(state, Hud.INK)
		box.add_child(toggle)
	box.add_child(hud._label("WASD move   ·   Q/E down/up   ·   Right drag look", hud._body, 18, Hud.INK_SOFT))
	var actions := HBoxContainer.new()
	box.add_child(actions)
	for title in ["Apply & restart", "Exit preview"]:
		var button := Button.new()
		button.text = title
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_override("font", hud._strong)
		button.add_theme_font_size_override("font_size", 21)
		var color := Hud.CORAL if title == "Apply & restart" else Hud.INK
		for style in ["normal", "hover", "pressed"]:
			button.add_theme_stylebox_override(style, hud._box(color if style == "normal" else color.lightened(0.14), 16, Vector2(14, 12)))
		actions.add_child(button)
		if title == "Apply & restart": button.pressed.connect(_apply)
		else: button.pressed.connect(main._quit)
	_toggle(true)
	_start_from_args.call_deferred()


func _start_from_args() -> void:
	var args := OS.get_cmdline_user_args()
	if "--check-preview" in args: return
	var configured := false
	var screenshot := ""
	if "--max-upgrades" in args:
		for slider in upgrades.values(): slider.value = slider.max_value
	for arg in args:
		if arg in ["--preview", "--fresh"]: continue
		configured = true
		var option := arg.get_slice("=", 0)
		var value := arg.trim_prefix(option + "=")
		match option:
			"--lawn" when value in ["front", "orchard"]:
				lawn_choice.selected = int(value == "orchard")
			"--progress" when value.is_valid_int() and int(value) >= 0 and int(value) <= 100:
				progress.value = int(value)
			"--max-upgrades" when arg == option:
				pass
			"--free-camera" when arg == option:
				fly.button_pressed = true
			"--unlimited-battery" when arg == option:
				battery.button_pressed = true
			"--screenshot" when value.is_absolute_path() and value.ends_with(".png") and DisplayServer.get_name() != "headless":
				screenshot = value
			_:
				var id := StringName(option.trim_prefix("--"))
				if option == "--buddies": id = &"buddy"
				if not option.begins_with("--") or not upgrades.has(id) or not value.is_valid_int() or int(value) < 0 or int(value) > upgrades[id].max_value:
					printerr("Invalid preview option: ", arg, ". See Developer preview in README.md.")
					get_tree().quit(2)
					return
				upgrades[id].value = int(value)
	if not configured: return
	_apply()
	print("PREVIEW lawn=", "orchard" if Game.orchard else "front", " progress=", roundi(main.lawn.progress() * 100),
		" free_camera=", flying, " unlimited_battery=", unlimited, " levels=", Game.levels)
	if screenshot.is_empty(): return
	await get_tree().create_timer(4.5).timeout
	await RenderingServer.frame_post_draw
	var error := get_viewport().get_texture().get_image().save_png(screenshot)
	if error != OK: printerr("Preview capture failed: ", error_string(error))
	get_tree().quit(0 if error == OK else 1)


func _slider(box: VBoxContainer, title: String, slider: HSlider, cap: int) -> void:
	var hud: Hud = main.hud
	var row := HBoxContainer.new()
	box.add_child(row)
	var label := hud._label(title, hud._strong, 21, Hud.INK)
	label.custom_minimum_size.x = 176
	row.add_child(label)
	slider.max_value = cap
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.add_theme_stylebox_override("slider", hud._box(Color("c9bea7"), 4, Vector2(0, 4)))
	slider.add_theme_stylebox_override("grabber_area", hud._box(Hud.LEAF, 4, Vector2(0, 4)))
	row.add_child(slider)
	var value := hud._label("", hud._strong, 20, Hud.INK)
	value.custom_minimum_size.x = 56
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value)
	var update := func(n: float) -> void: value.text = str(int(n)) + ("%" if cap == 100 else "")
	slider.value_changed.connect(update)
	update.call(0)


func _toggle(open: bool) -> void:
	panel.get_parent().visible = open
	badge.visible = not open
	get_tree().paused = open
	if not open:
		if main.state == main.State.INTRO: main.launch()
		return
	lawn_choice.selected = int(Game.orchard)
	progress.value = roundf(main.lawn.progress() * 100)
	for id in upgrades: upgrades[id].value = Game.levels[id]
	battery.button_pressed = unlimited
	fly.button_pressed = flying


func _apply() -> void:
	Game.reset()
	Game.orchard = lawn_choice.selected == 1
	for id in upgrades: Game.levels[id] = int(upgrades[id].value)
	unlimited = battery.button_pressed
	flying = fly.button_pressed
	for buddy in main.buddies: buddy.free()
	main.buddies.clear()
	main._build_lawn(int(progress.value))
	main.mower.place(main.lawn.dock, 0)
	main._pending = 0
	main._grace = 0
	main.hud._banner.modulate.a = 0
	Game.upgraded.emit(&"blades")
	for i in Game.levels[&"buddy"]: main._add_buddy()
	main.state = main.State.DOCKED
	main.launch()
	main._snap_camera()
	main._move_camera(0.0)
	main.hud.hint_done()
	_toggle(false)


func _input(event: InputEvent) -> void:
	if main.hud.is_settings_open() or main.state in [main.State.DYING, main.State.TRAVEL]: return
	if event is InputEventKey and event.pressed and not event.echo:
		var open: bool = panel.get_parent().visible
		if event.physical_keycode == KEY_F3 or (open and event.physical_keycode == KEY_ESCAPE):
			_toggle(not open)
			get_viewport().set_input_as_handled()
	if flying and not get_tree().paused and event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
		var cam: Camera3D = main.camera
		cam.rotation.y -= event.relative.x * 0.004
		cam.rotation.x = clampf(cam.rotation.x - event.relative.y * 0.004, -1.55, 1.55)


func move_camera(dt: float) -> void:
	var cam: Camera3D = main.camera
	var drive := Vector3(
		int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A)),
		0, int(Input.is_physical_key_pressed(KEY_S)) - int(Input.is_physical_key_pressed(KEY_W)))
	var lift := int(Input.is_physical_key_pressed(KEY_E)) - int(Input.is_physical_key_pressed(KEY_Q))
	cam.position += (cam.basis * drive + Vector3.UP * lift).limit_length() * dt * 6.0
