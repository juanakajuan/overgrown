class_name SettingsMenu
extends Control
## Tabbed settings modal styled in Overgrown's paper, ink, and coral palette.

signal closed
signal title_pressed
signal quit_pressed
signal photo_mode_pressed

const CONTROLS_REF: Array[Array] = [
	["WASD / Arrows", "Drive"],
	["Hold Left Click", "Drive toward cursor"],
	["Scroll Wheel", "Zoom camera"],
	["R", "Return to dock"],
	["Space", "Leave dock"],
	["G", "Find Grass"],
	["J", "Garden Journal"],
	["P", "Photo Mode"],
	["F11", "Toggle fullscreen"],
	["Esc", "Settings / Pause"],
]

const GAMEPAD_CONTROLS_REF: Array[Array] = [
	["Left Stick / D-Pad", "Drive / Navigate UI"],
	["Right Stick", "Zoom camera"],
	["A / Cross", "Confirm / Start / Buy"],
	["B / Circle", "Cancel / Pause"],
	["X / Square", "Garden Journal"],
	["Y / Triangle", "Grass Finder / Secondary"],
	["LB / RB", "Cycle Shop & Menu Tabs"],
	["Back / Select", "Return to dock"],
]

var _active_tab := &"video"
var _card: PanelContainer
var _tab_buttons: Dictionary[StringName, Button] = {}
var _tab_lb: Label
var _tab_rb: Label
var _rows_box: VBoxContainer
var _widgets: Dictionary[StringName, Dictionary] = {}
var _syncing := false
var _title_btn: Button
var _photo_btn: Button
var _resume_btn: Button


func set_in_game(in_game: bool) -> void:
	if _title_btn:
		_title_btn.visible = in_game
	if _photo_btn:
		_photo_btn.visible = in_game
	if _resume_btn:
		_resume_btn.text = Accessibility.t("Resume" if in_game else "Done")


func setup() -> void:
	_build()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	Settings.changed.connect(_on_setting_changed)
	Gamepad.device_changed.connect(_on_device_changed)


func open() -> void:
	visible = true
	_select_tab(_active_tab)
	if Gamepad.using_gamepad():
		Gamepad.ensure_focus(self)


func select_tab(tab_id: StringName) -> void:
	_select_tab(tab_id)


func cycle_tab(step: int) -> void:
	var idx := 0
	for i in Settings.TABS.size():
		if Settings.TABS[i].id == _active_tab:
			idx = i
			break
	var next_id: StringName = Settings.TABS[(idx + step + Settings.TABS.size()) % Settings.TABS.size()].id
	Sfx.play("click", -18, 1.15)
	_select_tab(next_id)
	if visible and Gamepad.using_gamepad():
		Gamepad.ensure_focus(self)


func _on_device_changed(_gp: bool) -> void:
	var gp := Gamepad.using_gamepad()
	if _tab_lb: _tab_lb.visible = gp
	if _tab_rb: _tab_rb.visible = gp
	if visible and _active_tab == &"controls":
		_select_tab(&"controls")


func close() -> void:
	if not visible: return
	visible = false
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree(): return
	if event is InputEventKey and event.is_pressed() and not event.is_echo() and event.physical_keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_START:
		close()
		get_viewport().set_input_as_handled()
		return
	if Gamepad.handle_ui_button(event, self, close, cycle_tab):
		get_viewport().set_input_as_handled()


func _build() -> void:
	var backdrop := ColorRect.new()
	backdrop.color = Ui.SCRIM
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)

	var card := PanelContainer.new()
	_card = card
	card.add_theme_stylebox_override("panel", Ui.box(Ui.PAPER, Ui.R_PANEL, Vector2(30, 24), 36))
	add_child(card)
	card.anchor_left = 0.5
	card.anchor_right = 0.5
	card.anchor_top = 0.5
	card.anchor_bottom = 0.5
	apply_layout(get_viewport_rect().size)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 16)
	card.add_child(col)

	var header := HBoxContainer.new()
	col.add_child(header)
	var title := Ui.label(Accessibility.t("Settings"), Ui.display, Ui.TITLE, Ui.INK)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var close_btn := Ui.button("×", Ui.strong, Ui.SUBHEAD, Ui.PAPER_DIM, Ui.INK, Ui.R_CARD, Vector2.ZERO)
	close_btn.custom_minimum_size = Vector2(42, 42)
	close_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close_btn.pressed.connect(close)
	header.add_child(close_btn)

	var tab_bar := HBoxContainer.new()
	tab_bar.add_theme_constant_override("separation", 8)
	col.add_child(tab_bar)
	_tab_lb = Gamepad.make_bumper_badge("LB", Ui.strong)
	tab_bar.add_child(_tab_lb)
	for tab in Settings.TABS:
		var btn := Button.new()
		btn.text = Accessibility.t(tab.label)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size.y = 42
		btn.focus_mode = Control.FOCUS_NONE
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.add_theme_font_override("font", Ui.strong)
		btn.add_theme_font_size_override("font_size", Ui.SMALL)
		var tab_id: StringName = tab.id
		btn.pressed.connect(func() -> void:
			Sfx.play("click", -18, 1.15)
			_select_tab(tab_id))
		tab_bar.add_child(btn)
		_tab_buttons[tab_id] = btn
	_tab_rb = Gamepad.make_bumper_badge("RB", Ui.strong)
	tab_bar.add_child(_tab_rb)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)

	_rows_box = VBoxContainer.new()
	_rows_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rows_box.add_theme_constant_override("separation", 10)
	Ui.style_scrollbar(scroll)
	scroll.add_child(_rows_box)

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 12)
	col.add_child(footer)

	var reset_btn := Ui.button(Accessibility.t("Reset to Defaults"), Ui.strong, Ui.SMALL, Ui.PAPER_DIM, Ui.INK, Ui.R_CARD, Vector2(12, 8))
	reset_btn.custom_minimum_size = Vector2(160, 46)
	reset_btn.pressed.connect(func() -> void:
		Sfx.play("click", -14, 0.9)
		Settings.reset_defaults())
	footer.add_child(reset_btn)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(spacer)

	_photo_btn = Ui.button(Accessibility.t("Photo Mode"), Ui.strong, Ui.SMALL, Ui.LEAF, Ui.PAPER, Ui.R_CARD, Vector2(12, 8))
	_photo_btn.custom_minimum_size = Vector2(120, 46)
	_photo_btn.pressed.connect(func() -> void:
		Sfx.play("click", -14, 1.15)
		photo_mode_pressed.emit())
	footer.add_child(_photo_btn)

	_title_btn = Ui.button(Accessibility.t("Title Screen"), Ui.strong, Ui.SMALL, Ui.PAPER_DIM, Ui.INK, Ui.R_CARD, Vector2(12, 8))
	_title_btn.custom_minimum_size = Vector2(124, 46)
	_title_btn.pressed.connect(func() -> void:
		Sfx.play("click", -14, 1.0)
		title_pressed.emit())
	footer.add_child(_title_btn)

	var quit_btn := Ui.button(Accessibility.t("Quit Game"), Ui.strong, Ui.SMALL, Ui.PAPER_DIM, Ui.CORAL_TEXT, Ui.R_CARD, Vector2(12, 8))
	quit_btn.custom_minimum_size = Vector2(118, 46)
	quit_btn.pressed.connect(func() -> void:
		Sfx.play("click", -14, 0.85)
		quit_pressed.emit())
	footer.add_child(quit_btn)

	_resume_btn = Ui.button(Accessibility.t("Resume"), Ui.display, Ui.LEAD, Ui.CORAL, Ui.PAPER, Ui.R_CARD, Vector2(14, 8))
	_resume_btn.custom_minimum_size = Vector2(130, 46)
	_resume_btn.pressed.connect(func() -> void:
		Sfx.play("click", -16, 1.1)
		close())
	footer.add_child(_resume_btn)

	_select_tab(&"video")


func _select_tab(tab_id: StringName) -> void:
	_active_tab = tab_id
	for id in _tab_buttons:
		var btn: Button = _tab_buttons[id]
		var active := id == tab_id
		Ui.style_choice(btn, active)

	for child in _rows_box.get_children():
		child.queue_free()
	_widgets.clear()

	for entry in Settings.SCHEMA:
		if entry.tab == tab_id:
			_rows_box.add_child(_build_row(entry))

	if tab_id == &"controls":
		_rows_box.add_child(_build_controls_ref())
	Accessibility.apply_text_scale(self)
	Gamepad.prepare_focus_tree(self)
	if visible and Gamepad.using_gamepad():
		var row_focusables := Gamepad.collect_focusables(_rows_box)
		var pref: Control = row_focusables[0] if not row_focusables.is_empty() else _tab_buttons.get(tab_id, null)
		Gamepad.ensure_focus(self, pref)


func _build_row(entry: Dictionary) -> Control:
	var key: StringName = entry.key
	var row_panel := PanelContainer.new()
	row_panel.add_theme_stylebox_override("panel", Ui.box(Ui.CARD, Ui.R_CARD, Vector2(20, 12)))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	row_panel.add_child(row)

	var text_col := VBoxContainer.new()
	text_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_col.add_theme_constant_override("separation", 2)
	row.add_child(text_col)
	text_col.add_child(Ui.label(Accessibility.t(entry.label), Ui.strong, Ui.TEXT, Ui.INK))
	var desc := Ui.label(Accessibility.t(entry.desc), Ui.body, Ui.CAPTION, Ui.INK_SOFT)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_col.add_child(desc)

	match entry.kind:
		&"slider":
			var box := HBoxContainer.new()
			box.add_theme_constant_override("separation", 12)
			box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(box)

			var slider := HSlider.new()
			slider.min_value = float(entry.min)
			slider.max_value = float(entry.max)
			slider.step = float(entry.step)
			slider.custom_minimum_size = Vector2(180, 26)
			slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			slider.focus_mode = Control.FOCUS_NONE
			slider.add_theme_stylebox_override("slider", Ui.box(Ui.PAPER_DIM, 6, Vector2(0, 4)))
			slider.add_theme_stylebox_override("grabber_area", Ui.box(Ui.CORAL, 6, Vector2(0, 4)))
			slider.add_theme_stylebox_override("grabber_area_highlight", Ui.box(Ui.CORAL.lightened(0.1), 6, Vector2(0, 4)))
			box.add_child(slider)

			var val_label := Ui.label("", Ui.strong, Ui.TEXT, Ui.INK)
			val_label.custom_minimum_size.x = 54
			val_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			box.add_child(val_label)

			_widgets[key] = {kind = &"slider", slider = slider, label = val_label, suffix = entry.get("suffix", "")}
			_sync_widget(key, Settings.get_value(key))
			slider.value_changed.connect(func(v: float) -> void:
				if _syncing: return
				Settings.set_value(key, roundi(v)))

		&"toggle":
			var btn := Button.new()
			btn.custom_minimum_size = Vector2(88, 38)
			btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			btn.focus_mode = Control.FOCUS_NONE
			btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			btn.add_theme_font_override("font", Ui.strong)
			btn.add_theme_font_size_override("font_size", Ui.SMALL)
			row.add_child(btn)

			_widgets[key] = {kind = &"toggle", button = btn}
			_sync_widget(key, Settings.get_value(key))
			btn.pressed.connect(func() -> void:
				Sfx.play("click", -18, 1.2)
				Settings.set_value(key, not bool(Settings.get_value(key))))

		&"choice":
			var box := HBoxContainer.new()
			box.add_theme_constant_override("separation", 6)
			box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			row.add_child(box)

			var prev_btn := Ui.button("<", Ui.strong, Ui.TEXT, Ui.PAPER_DIM, Ui.INK, Ui.R_CONTROL)
			prev_btn.custom_minimum_size = Vector2(36, 36)
			var val_label := Ui.label("", Ui.strong, Ui.SMALL, Ui.INK)
			val_label.custom_minimum_size.x = 176
			val_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			var next_btn := Ui.button(">", Ui.strong, Ui.TEXT, Ui.PAPER_DIM, Ui.INK, Ui.R_CONTROL)
			next_btn.custom_minimum_size = Vector2(36, 36)
			box.add_child(prev_btn)
			box.add_child(val_label)
			box.add_child(next_btn)

			var options: Array = entry.options
			_widgets[key] = {kind = &"choice", label = val_label, options = options}
			_sync_widget(key, Settings.get_value(key))
			prev_btn.pressed.connect(func() -> void:
				Sfx.play("click", -18, 1.05)
				var cur := int(Settings.get_value(key))
				Settings.set_value(key, (cur - 1 + options.size()) % options.size()))
			next_btn.pressed.connect(func() -> void:
				Sfx.play("click", -18, 1.2)
				var cur := int(Settings.get_value(key))
				Settings.set_value(key, (cur + 1) % options.size()))

	return row_panel


func _build_controls_ref() -> Control:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Ui.box(Ui.PAPER_DIM, Ui.R_CARD, Vector2(20, 14)))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	panel.add_child(col)
	var gp := Gamepad.using_gamepad()
	col.add_child(Ui.label("Controller Controls" if gp else "Controls Reference", Ui.strong, Ui.TEXT, Ui.INK))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 24)
	grid.add_theme_constant_override("v_separation", 6)
	col.add_child(grid)
	for pair in (GAMEPAD_CONTROLS_REF if gp else CONTROLS_REF):
		var k := Ui.label(pair[0], Ui.strong, Ui.SMALL, Ui.INK)
		k.custom_minimum_size.x = 165
		grid.add_child(k)
		var v := Ui.label(pair[1], Ui.body, Ui.SMALL, Ui.INK_SOFT)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(v)
	return panel


func apply_layout(vp: Vector2) -> void:
	Accessibility.fit_settings_card(_card, vp)
	Accessibility.apply_text_scale(self)


func _on_setting_changed(key: StringName, value: Variant) -> void:
	if _widgets.has(key):
		_sync_widget(key, value)
	if key == &"ui_text_scale":
		apply_layout(get_viewport_rect().size)


func _sync_widget(key: StringName, value: Variant) -> void:
	var w := _widgets[key]
	_syncing = true
	match w.kind:
		&"slider":
			(w.slider as HSlider).value = float(value)
			(w.label as Label).text = "%d%s" % [int(value), w.suffix]
		&"toggle":
			var on := bool(value)
			var btn: Button = w.button
			btn.text = Accessibility.t("On" if on else "Off")
			Ui.fill_button(btn, Ui.LEAF if on else Ui.PAPER_DIM, Ui.PAPER if on else Ui.INK_SOFT)
		&"choice":
			var options: Array = w.options
			var idx := clampi(int(value), 0, options.size() - 1)
			(w.label as Label).text = Accessibility.t(str(options[idx]))
	_syncing = false
