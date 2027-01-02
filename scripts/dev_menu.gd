extends CanvasLayer
## In-place developer menu (F3) and standalone --preview controller.

var main: Node3D
var standalone := false
var dirty := false
var unlimited := false
var flying := false
var panel := PanelContainer.new()
var lawn_choice := OptionButton.new()
var progress := HSlider.new()
var upgrades: Dictionary[StringName, HSlider] = {}
var season_slider := HSlider.new()
var tokens_slider := HSlider.new()
var perks: Dictionary[StringName, HSlider] = {}
var unlock_prestige_btn := Button.new()
var contract_choice := OptionButton.new()
var contract_complete_btn := Button.new()
var contract_rotate_btn := Button.new()
var journal_status: Label
var journal_open_btn := Button.new()
var journal_fill_btn := Button.new()
var journal_reset_btn := Button.new()
var ach_status: Label
var ach_sample_btn := Button.new()
var ach_all_btn := Button.new()
var ach_reset_btn := Button.new()
var cosmetic_choices: Dictionary[StringName, OptionButton] = {}
var unlock_cosmetics := CheckBox.new()
var buddy_mode_choices: Array[OptionButton] = []
var buddy_paint_choices: Array[OptionButton] = []
var buddy_hat_choices: Array[OptionButton] = []
var weather_choice := OptionButton.new()
var golden_slider := HSlider.new()
var music_choice := OptionButton.new()
var music_status: Label
var battery := CheckBox.new()
var fly := CheckBox.new()
var photo_mode_btn := Button.new()
var timelapse_btn := Button.new()
var gamepad_prompts := CheckBox.new()
var badge: Label

var _status: Label
var _secondary_btn: Button
var _syncing := false
var _dragging_progress := false
var _snapshot: Dictionary = {}


func _ready() -> void:
	main = get_parent()
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 20
	var hud: Hud = main.hud
	if standalone:
		DisplayServer.window_set_title("Overgrown · Developer preview")
		main._move_camera(0.0)
		hud._intro.hide()
	badge = Ui.label("PREVIEW   ·   F3 menu" if standalone else "DEV MODE   ·   F3 menu", Ui.strong, Ui.TEXT, Ui.GOLD, 4)
	add_child(badge)
	badge.position = Vector2(46, 138)
	var cover := Control.new()
	add_child(cover)
	cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cover.add_child(panel)
	panel.position = Vector2(42, 40)
	panel.add_theme_stylebox_override("panel", Ui.box(Ui.PAPER, Ui.R_PANEL, Vector2(30, 23), 16))
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 7)
	panel.add_child(box)
	box.add_child(Ui.label("Developer preview" if standalone else "Developer menu", Ui.display, Ui.TITLE, Ui.INK))
	_status = Ui.label("", Ui.strong, Ui.TEXT, Ui.LEAF)
	box.add_child(_status)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 24)
	box.add_child(body)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 390
	left.add_theme_constant_override("separation", 7)
	body.add_child(left)
	var mid := VBoxContainer.new()
	mid.custom_minimum_size.x = 370
	mid.add_theme_constant_override("separation", 9)
	body.add_child(mid)
	var right := VBoxContainer.new()
	right.custom_minimum_size.x = 370
	right.add_theme_constant_override("separation", 9)
	body.add_child(right)
	lawn_choice.add_item("Front lawn")
	lawn_choice.add_item("Orchard")
	lawn_choice.add_item("The Pond")
	lawn_choice.add_item("The Greenhouse")
	lawn_choice.add_item("The Grand Estate")
	lawn_choice.item_selected.connect(_on_lawn_selected)
	left.add_child(lawn_choice)
	_slider(left, "Restoration", progress, 100)
	progress.drag_started.connect(func() -> void: _dragging_progress = true)
	progress.drag_ended.connect(func(_changed: bool) -> void:
		_dragging_progress = false
		if not _syncing: _apply_progress(int(progress.value)))
	progress.value_changed.connect(func(val: float) -> void:
		if not _syncing and not _dragging_progress: _apply_progress(int(val)))
	left.add_child(HSeparator.new())
	for id in Game.UPGRADES:
		var slider := HSlider.new()
		upgrades[id] = slider
		_slider(left, Game.UPGRADES[id].name, slider, Game.max_cap(id))
		slider.value_changed.connect(_on_upgrade_changed.bind(id))
	left.add_child(HSeparator.new())
	left.add_child(Ui.label("Garden Journal", Ui.strong, Ui.LEAD, Ui.INK))
	journal_status = Ui.label("", Ui.body, Ui.TEXT, Ui.INK_SOFT)
	left.add_child(journal_status)
	var j_row := HBoxContainer.new()
	j_row.add_theme_constant_override("separation", 8)
	left.add_child(j_row)
	for spec: Array in [[journal_open_btn, "Open", Ui.LEAF], [journal_fill_btn, "Discover All", Ui.GOLD.darkened(0.18)], [journal_reset_btn, "Reset", Ui.INK_SOFT]]:
		var btn: Button = spec[0]
		var col: Color = spec[2]
		btn.text = spec[1]
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_override("font", Ui.strong)
		btn.add_theme_font_size_override("font_size", Ui.TEXT)
		for st: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			btn.add_theme_color_override(st, Ui.PAPER)
		for style: String in ["normal", "hover", "pressed"]:
			btn.add_theme_stylebox_override(style, Ui.box(col if style == "normal" else col.lightened(0.12), Ui.R_CONTROL, Vector2(10, 8)))
		j_row.add_child(btn)
	journal_open_btn.pressed.connect(_on_journal_open)
	journal_fill_btn.pressed.connect(_on_journal_fill)
	journal_reset_btn.pressed.connect(_on_journal_reset)
	mid.add_child(HSeparator.new())
	mid.add_child(Ui.label("Achievements & Trophies", Ui.strong, Ui.LEAD, Ui.INK))
	ach_status = Ui.label("", Ui.body, Ui.TEXT, Ui.INK_SOFT)
	mid.add_child(ach_status)
	var a_row := HBoxContainer.new()
	a_row.add_theme_constant_override("separation", 8)
	mid.add_child(a_row)
	for spec: Array in [[ach_sample_btn, "Unlock Sample", Ui.LEAF], [ach_all_btn, "Unlock All", Ui.GOLD.darkened(0.18)], [ach_reset_btn, "Reset Trophies", Ui.INK_SOFT]]:
		var btn: Button = spec[0]
		var col: Color = spec[2]
		btn.text = spec[1]
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_override("font", Ui.strong)
		btn.add_theme_font_size_override("font_size", Ui.CAPTION)
		for st: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			btn.add_theme_color_override(st, Ui.PAPER)
		for style: String in ["normal", "hover", "pressed"]:
			btn.add_theme_stylebox_override(style, Ui.box(col if style == "normal" else col.lightened(0.12), Ui.R_CONTROL, Vector2(8, 7)))
		a_row.add_child(btn)
	ach_sample_btn.pressed.connect(_on_ach_sample)
	ach_all_btn.pressed.connect(_on_ach_all)
	ach_reset_btn.pressed.connect(_on_ach_reset)
	mid.add_child(Ui.label("Seasonal Prestige", Ui.strong, Ui.LEAD, Ui.INK))
	_slider(mid, "Season", season_slider, 10)
	season_slider.min_value = 1
	season_slider.value_changed.connect(_on_season_changed)
	_slider(mid, "Season Seeds", tokens_slider, 30)
	tokens_slider.value_changed.connect(_on_tokens_changed)
	for id in Prestige.PERKS:
		var perk := HSlider.new()
		perks[id] = perk
		_slider(mid, Prestige.PERKS[id].name, perk, int(Prestige.PERKS[id].cap))
		perk.value_changed.connect(_on_perk_changed.bind(id))
	unlock_prestige_btn.text = "Unlock Next Season"
	unlock_prestige_btn.focus_mode = Control.FOCUS_NONE
	unlock_prestige_btn.add_theme_font_override("font", Ui.strong)
	unlock_prestige_btn.add_theme_font_size_override("font_size", Ui.LEAD)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		unlock_prestige_btn.add_theme_color_override(state, Ui.PAPER)
	for style in ["normal", "hover", "pressed"]:
		unlock_prestige_btn.add_theme_stylebox_override(style, Ui.box(Ui.LEAF if style == "normal" else Ui.LEAF.lightened(0.14), Ui.R_CONTROL, Vector2(14, 9)))
	unlock_prestige_btn.pressed.connect(_on_unlock_prestige)
	mid.add_child(unlock_prestige_btn)
	mid.add_child(HSeparator.new())
	mid.add_child(Ui.label("Mowing Contracts", Ui.strong, Ui.LEAD, Ui.INK))
	contract_choice.item_selected.connect(_on_contract_selected)
	mid.add_child(contract_choice)
	var contract_row := HBoxContainer.new()
	contract_row.add_theme_constant_override("separation", 8)
	mid.add_child(contract_row)
	for pair: Array in [[contract_complete_btn, "Complete active", _on_contract_complete], [contract_rotate_btn, "Rotate board", _on_contract_rotate]]:
		var btn: Button = pair[0]
		btn.text = pair[1]
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_override("font", Ui.strong)
		btn.add_theme_font_size_override("font_size", Ui.TEXT)
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			btn.add_theme_color_override(state, Ui.PAPER)
		for style in ["normal", "hover", "pressed"]:
			btn.add_theme_stylebox_override(style, Ui.box(Ui.LEAF if style == "normal" else Ui.LEAF.lightened(0.14), Ui.R_CONTROL, Vector2(10, 7)))
		btn.pressed.connect(pair[2])
		contract_row.add_child(btn)
	mid.add_child(HSeparator.new())
	mid.add_child(Ui.label("Buddy Roles & Style", Ui.strong, Ui.LEAD, Ui.INK))
	for b_idx in Game.buddy_modes.size():
		var b_row := HBoxContainer.new()
		b_row.add_theme_constant_override("separation", 6)
		mid.add_child(b_row)
		var b_lbl := Ui.label("B%d" % (b_idx + 1), Ui.strong, Ui.SMALL, Ui.INK)
		b_lbl.custom_minimum_size.x = 24
		b_row.add_child(b_lbl)
		var m_opt := OptionButton.new()
		m_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for mode_name in BuddyRoles.MODES: m_opt.add_item(mode_name)
		m_opt.item_selected.connect(_on_buddy_mode_selected.bind(b_idx))
		b_row.add_child(m_opt)
		buddy_mode_choices.append(m_opt)
		var p_opt := OptionButton.new()
		p_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for pid in BuddyRoles.PAINT_IDS: p_opt.add_item(BuddyRoles.paint_name(pid))
		p_opt.item_selected.connect(_on_buddy_paint_selected.bind(b_idx))
		b_row.add_child(p_opt)
		buddy_paint_choices.append(p_opt)
		var h_opt := OptionButton.new()
		h_opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for hid in BuddyRoles.HAT_IDS: h_opt.add_item(BuddyRoles.hat_name(hid))
		h_opt.item_selected.connect(_on_buddy_hat_selected.bind(b_idx))
		b_row.add_child(h_opt)
		buddy_hat_choices.append(h_opt)
	right.add_child(Ui.label("Mower Cosmetics", Ui.strong, Ui.LEAD, Ui.INK))
	var cos_grid := GridContainer.new()
	cos_grid.columns = 2
	cos_grid.add_theme_constant_override("h_separation", 8)
	cos_grid.add_theme_constant_override("v_separation", 6)
	right.add_child(cos_grid)
	for slot in Cosmetics.SLOTS:
		var opt := OptionButton.new()
		opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for id in Game.cosmetics.slot_ids(slot):
			opt.add_item("%s: %s" % [Cosmetics.SLOT_NAMES[slot], str(Cosmetics.CATALOG[slot][id].name)])
		opt.item_selected.connect(_on_cosmetic_selected.bind(slot))
		cos_grid.add_child(opt)
		cosmetic_choices[slot] = opt
	unlock_cosmetics.text = "Unlock all cosmetics"
	unlock_cosmetics.add_theme_font_override("font", Ui.strong)
	unlock_cosmetics.add_theme_font_size_override("font_size", Ui.TEXT)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		unlock_cosmetics.add_theme_color_override(state, Ui.INK)
	unlock_cosmetics.toggled.connect(_on_unlock_cosmetics_toggled)
	right.add_child(unlock_cosmetics)
	right.add_child(HSeparator.new())
	right.add_child(Ui.label("Weather & Time of Day", Ui.strong, Ui.LEAD, Ui.INK))
	for item in ["Auto (Cycle)", "Clear / Sunbeams", "Morning Dew", "Gentle Rain"]:
		weather_choice.add_item(item)
	weather_choice.item_selected.connect(_on_weather_selected)
	right.add_child(weather_choice)
	_slider_auto(right, "Golden Hour", golden_slider)
	golden_slider.value_changed.connect(_on_golden_changed)
	right.add_child(HSeparator.new())
	right.add_child(Ui.label("Adaptive Music", Ui.strong, Ui.LEAD, Ui.INK))
	for item in ["Auto (By Lawn)", "Front Lawn", "The Orchard", "The Pond", "The Greenhouse", "The Grand Estate"]:
		music_choice.add_item(item)
	music_choice.item_selected.connect(_on_music_selected)
	right.add_child(music_choice)
	music_status = Ui.label("", Ui.body, Ui.SMALL, Ui.INK_SOFT)
	right.add_child(music_status)
	right.add_child(HSeparator.new())
	for toggle in [battery, fly, gamepad_prompts]:
		toggle.text = "Unlimited battery" if toggle == battery else ("Free camera" if toggle == fly else "Gamepad prompts")
		toggle.add_theme_font_override("font", Ui.strong)
		toggle.add_theme_font_size_override("font_size", Ui.LEAD)
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
			toggle.add_theme_color_override(state, Ui.INK)
		right.add_child(toggle)
	battery.toggled.connect(_on_battery_toggled)
	fly.toggled.connect(_on_fly_toggled)
	gamepad_prompts.toggled.connect(func(on: bool) -> void:
		if not _syncing: Gamepad.set_prompt_override(1 if on else 0))
	right.add_child(Ui.label("WASD move   ·   Q/E down/up   ·   Right drag look", Ui.body, Ui.TEXT, Ui.INK_SOFT))
	var showcase_row := HBoxContainer.new()
	showcase_row.add_theme_constant_override("separation", 8)
	right.add_child(showcase_row)
	for spec: Array in [[photo_mode_btn, "Photo Mode", Ui.LEAF, _on_photo_mode], [timelapse_btn, "Timelapse", Ui.GOLD.darkened(0.20), _on_timelapse]]:
		var btn: Button = spec[0]
		var col: Color = spec[2]
		btn.text = spec[1]
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_override("font", Ui.strong)
		btn.add_theme_font_size_override("font_size", Ui.TEXT)
		for st: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			btn.add_theme_color_override(st, Ui.PAPER)
		for style: String in ["normal", "hover", "pressed"]:
			btn.add_theme_stylebox_override(style, Ui.box(col if style == "normal" else col.lightened(0.12), Ui.R_CONTROL, Vector2(12, 8)))
		btn.pressed.connect(spec[3])
		showcase_row.add_child(btn)
	var actions := HBoxContainer.new()
	right.add_child(actions)
	var secondary_title := "Exit preview" if standalone else "Restore run"
	for title in ["Close", secondary_title]:
		var button := Button.new()
		button.text = title
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_font_override("font", Ui.strong)
		button.add_theme_font_size_override("font_size", Ui.LEAD)
		var color := Ui.CORAL if title == "Close" else Ui.INK
		for style in ["normal", "hover", "pressed"]:
			button.add_theme_stylebox_override(style, Ui.box(color if style == "normal" else color.lightened(0.14), Ui.R_CONTROL, Vector2(14, 12)))
		button.add_theme_stylebox_override("disabled", Ui.box(Ui.INK_SOFT, Ui.R_CONTROL, Vector2(14, 12)))
		actions.add_child(button)
		if title == "Close":
			button.pressed.connect(_toggle.bind(false))
		else:
			_secondary_btn = button
			button.pressed.connect(main._quit if standalone else _restore_run)
	var choices: Array = [lawn_choice, contract_choice, weather_choice, music_choice]
	choices.append_array(cosmetic_choices.values())
	choices.append_array(buddy_mode_choices)
	choices.append_array(buddy_paint_choices)
	choices.append_array(buddy_hat_choices)
	for choice: OptionButton in choices:
		Ui.style_button(choice, Ui.strong, Ui.SMALL, Ui.PAPER_DIM, Ui.INK, Ui.R_TAG, Vector2(10, 5))
		choice.add_theme_color_override("arrow_modulate", Ui.INK)
		choice.add_theme_constant_override("modulate_arrow", 1)
	panel.resized.connect(_fit_panel)
	get_viewport().size_changed.connect(_fit_panel)
	_update_status()
	_toggle(true)
	if standalone: _start_from_args.call_deferred()


func _fit_panel() -> void:
	var room := panel.get_viewport_rect().size - panel.position * 2.0
	panel.scale = Vector2.ONE * minf(1.0, minf(room.x / panel.size.x, room.y / panel.size.y))


func _update_status() -> void:
	if standalone:
		_status.text = "Temporary session   ·   Saving disabled"
	elif dirty:
		_status.text = "Temporary changes   ·   Saving paused"
	else:
		_status.text = "Live edit   ·   Changes apply immediately"
	if _secondary_btn and not standalone:
		_secondary_btn.disabled = not dirty


func _capture_snapshot() -> void:
	var saved_masks := {}
	for id: String in Game.masks:
		saved_masks[id] = (Game.masks[id] as PackedByteArray).duplicate()
	saved_masks[Game.lawn_id] = main.lawn.cut_data.duplicate()
	var buddy_states: Array[Dictionary] = []
	for b in main.buddies:
		buddy_states.append({pos = b.ground(), heading = b._heading, active = b.active})
	_snapshot = {
		lawn_id = Game.lawn_id,
		unlocked = Game.unlocked.duplicate(),
		orchard_unlocked = Game.orchard_unlocked,
		pond_unlocked = Game.pond_unlocked,
		greenhouse_unlocked = Game.greenhouse_unlocked,
		estate_unlocked = Game.estate_unlocked,
		masks = saved_masks,
		coins = Game.coins,
		levels = Game.levels.duplicate(),
		found = Game.found.duplicate(),
		runs = Game.runs,
		buddy_modes = Game.buddy_modes.duplicate(),
		buddy_styles = BuddyRoles.styles_to_json(Game.buddy_styles),
		prestige = Game.prestige.to_dict(),
		contracts = Game.contracts.to_dict(),
		journal = Game.journal.to_dict(),
		achievements = Game.achievements.to_dict(),
		cosmetics = Game.cosmetics.to_dict(),
		cosmetics_unlock_all = Game.cosmetics.unlock_all,
		game_persist = Game.persist,
		settings_persist = Settings.persist,
		state = main.state,
		battery = main._battery,
		flow = main.flow,
		trip = main.trip.duplicate(),
		pending = main._pending,
		grace = main._grace,
		mower_pos = main.mower.ground(),
		mower_heading = main.mower._heading,
		mower_active = main.mower.active,
		buddies = buddy_states,
		weather_override = main.weather.override_state,
		weather_golden = main.weather.golden_override,
		weather_state = main.weather.state,
		music_override = Music.track_override,
	}


func _mark_dirty() -> void:
	if standalone or dirty: return
	_capture_snapshot()
	dirty = true
	Game.persist = false
	Settings.persist = false
	_update_status()


func _sync_buddies() -> void:
	var want := Game.levels[&"buddy"]
	while main.buddies.size() > want:
		var b: Mower = main.buddies.pop_back()
		main.lawn.push(b.slot, Vector3(0, -9, 0), 0.01)
		b.free()
	while main.buddies.size() < want:
		main._add_buddy()


func _on_lawn_selected(idx: int) -> void:
	if _syncing: return
	var next_lawn: String = Game.LAWNS[clampi(idx, 0, Game.LAWNS.size() - 1)]
	if Game.lawn_id == next_lawn: return
	_mark_dirty()
	Game.masks[Game.lawn_id] = main.lawn.cut_data.duplicate()
	Game.lawn_id = next_lawn
	if next_lawn == "estate":
		Game.unlock_estate()
	elif next_lawn == "greenhouse":
		Game.unlock_greenhouse()
	elif next_lawn == "pond":
		Game.unlock_pond()
	else:
		Game.unlock_lawn(next_lawn)
	main._build_lawn()
	main.mower.place(main.lawn.dock, 0)
	main._snap_camera()
	main._move_camera(0.0)
	_syncing = true
	progress.value = roundf(main.lawn.progress() * 100)
	_syncing = false
	if main.state == main.State.DOCKED:
		main.hud.show_shop(main.trip, main.lawn.progress())


func _apply_progress(pct: int) -> void:
	_mark_dirty()
	Game.masks[Game.lawn_id] = PackedByteArray()
	for item in Garden.treasures():
		Game.found.erase(item.id)
	main._build_lawn(pct)
	main.hud._banner.modulate.a = 0
	if main.state == main.State.DOCKED:
		main.hud.show_shop(main.trip, main.lawn.progress())


func _on_upgrade_changed(val: float, id: StringName) -> void:
	if _syncing: return
	var level := int(val)
	if Game.levels[id] == level: return
	_mark_dirty()
	Game.levels[id] = level
	var u := Game.UPGRADES[id]
	var tier := int(u.get("tier", 1))
	var t2_cap := int(u.get("t2_cap", u.cap))
	var t3_cap := int(u.get("t3_cap", t2_cap))
	var t4_cap := int(u.get("t4_cap", t3_cap))
	if (tier >= 6 and level > 0) or (u.has("t6_cap") and level > t4_cap):
		Game.unlock_estate()
	elif (tier >= 4 and level > 0) or (u.has("t4_cap") and level > t3_cap):
		Game.unlock_greenhouse()
	elif (tier >= 3 and level > 0) or (u.has("t3_cap") and level > t2_cap):
		Game.unlock_pond()
	elif (tier >= 2 and level > 0) or (u.has("t2_cap") and level > int(u.cap)):
		Game.unlock_orchard()
	if id == &"buddy":
		_sync_buddies()
	elif id in Game.BUDDY_PARTS:
		for b in main.buddies: b.configure_buddy()
	Game.upgraded.emit(id)
	if main.state == main.State.DOCKED:
		main.hud.refresh_shop()


func _on_season_changed(val: float) -> void:
	if _syncing: return
	var season := maxi(1, int(val))
	if Game.prestige.season == season: return
	_mark_dirty()
	Game.prestige.season = season
	Game.prestige_changed.emit()
	if main.state == main.State.DOCKED:
		main.hud.refresh_shop()


func _on_tokens_changed(val: float) -> void:
	if _syncing: return
	var tokens := maxi(0, int(val))
	if Game.prestige.tokens == tokens: return
	_mark_dirty()
	Game.prestige.tokens = tokens
	Game.prestige.total_tokens_earned = maxi(Game.prestige.total_tokens_earned, tokens)
	Game.prestige_changed.emit()
	if main.state == main.State.DOCKED:
		main.hud.refresh_shop()


func _on_perk_changed(val: float, id: StringName) -> void:
	if _syncing: return
	var level := clampi(int(val), 0, int(Prestige.PERKS[id].cap))
	if Game.prestige.perk_level(id) == level: return
	_mark_dirty()
	Game.prestige.perks[id] = level
	if id == &"buddy_turbo":
		for b in main.buddies: b.configure_buddy()
	Game.prestige_changed.emit()
	if main.state == main.State.DOCKED:
		main.hud.refresh_shop()


func _on_unlock_prestige() -> void:
	_mark_dirty()
	Game.prestige.unlock_all_for_prestige()
	Game.prestige_changed.emit()
	if main.state == main.State.DOCKED:
		main.hud.refresh_shop()


func _sync_contract_controls() -> void:
	Game.contracts.ensure_board(Game.lawn_id, main.lawn.progress())
	contract_choice.clear()
	contract_choice.add_item("Contract: None")
	var selected := 0
	for i in Game.contracts.board.size():
		var c: Dictionary = Game.contracts.board[i]
		var tag := " ✓" if bool(c.get("completed", false)) else ""
		contract_choice.add_item("%d. %s%s" % [i + 1, str(c.get("title", "")), tag])
		if str(c.get("id", "")) == Game.contracts.active_id:
			selected = i + 1
	contract_choice.selected = selected


func _on_contract_selected(idx: int) -> void:
	if _syncing: return
	_mark_dirty()
	if idx <= 0:
		Game.contracts.clear_active()
	else:
		Game.contracts.accept_index(idx - 1)
	Game.contracts_changed.emit()
	Contracts.update_hud_tracker(main.hud._contract_hud)
	if main.state == main.State.DOCKED:
		main.hud.refresh_shop()


func _on_contract_complete() -> void:
	_mark_dirty()
	Game.contracts.ensure_board(Game.lawn_id, main.lawn.progress())
	if not Game.contracts.has_active():
		for i in Game.contracts.board.size():
			if not bool(Game.contracts.board[i].get("completed", false)):
				Game.contracts.accept_index(i)
				break
	var done := Game.contracts.complete_active()
	if not done.is_empty():
		main._on_contract_completed(done)
	_syncing = true
	_sync_contract_controls()
	_syncing = false
	if main.state == main.State.DOCKED:
		main.hud.refresh_shop()


func _on_contract_rotate() -> void:
	_mark_dirty()
	Game.contracts.rotate_board(Game.lawn_id, main.lawn.progress())
	Game.contracts_changed.emit()
	_syncing = true
	_sync_contract_controls()
	_syncing = false
	Contracts.update_hud_tracker(main.hud._contract_hud)
	if main.state == main.State.DOCKED:
		main.hud.refresh_shop()


func _refresh_journal_status() -> void:
	if journal_status == null: return
	var p := Game.journal.total_progress()
	journal_status.text = "Discovered %d / %d  ·  %d reward%s ready" % [p.x, p.y, Game.journal.claimable_count(), "" if Game.journal.claimable_count() == 1 else "s"]


func _on_journal_open() -> void:
	_toggle(false)
	main.hud.open_journal()


func _on_journal_fill() -> void:
	_mark_dirty()
	Game.journal.discover_all(false)
	Game.journal_changed.emit()
	_refresh_journal_status()


func _on_journal_reset() -> void:
	_mark_dirty()
	Game.journal.reset()
	Game.journal_changed.emit()
	_refresh_journal_status()


func _refresh_ach_status() -> void:
	if ach_status == null: return
	var tp := Game.achievements.total_progress()
	ach_status.text = "Unlocked %d / %d trophies" % [tp.x, tp.y]


func _on_ach_sample() -> void:
	_mark_dirty()
	var picked := &"first_cut"
	for entry in Achievements.CATALOG:
		if not Game.achievements.is_unlocked(entry.id):
			picked = entry.id
			break
	if not Game.achievements.unlock_entry(picked, false):
		main.hud._achievement_toast.enqueue(picked)
	_refresh_ach_status()


func _on_ach_all() -> void:
	_mark_dirty()
	Game.achievements.unlock_all(true)
	_refresh_ach_status()


func _on_ach_reset() -> void:
	_mark_dirty()
	Game.achievements.reset()
	Game.achievements_changed.emit()
	main.hud._achievement_toast.hide_now()
	_refresh_ach_status()


func _on_cosmetic_selected(idx: int, slot: StringName) -> void:
	if _syncing: return
	var ids := Game.cosmetics.slot_ids(slot)
	if idx < 0 or idx >= ids.size(): return
	var id := ids[idx]
	if Game.cosmetics.equipped_id(slot) == id: return
	_mark_dirty()
	Game.cosmetics.equipped[slot] = id
	Game.cosmetics_changed.emit()
	if main.state == main.State.DOCKED:
		main.hud.refresh_shop()


func _on_unlock_cosmetics_toggled(on: bool) -> void:
	if _syncing: return
	_mark_dirty()
	Game.cosmetics.unlock_all = on
	Game.cosmetics_changed.emit()
	if main.state == main.State.DOCKED:
		main.hud.refresh_shop()


func _on_weather_selected(idx: int) -> void:
	if _syncing or not main.weather: return
	_mark_dirty()
	main.weather.set_override(idx - 1)
	main.weather.update(0.0, main.garden, main.lawn, main._cam_look)


func _on_golden_changed(val: float) -> void:
	if _syncing or not main.weather: return
	_mark_dirty()
	var g := -1.0 if int(val) < 0 else clampf(val / 100.0, 0.0, 1.0)
	main.weather.set_golden_override(g)
	main.weather.update(0.0, main.garden, main.lawn, main._cam_look)


func _on_music_selected(idx: int) -> void:
	if _syncing: return
	_mark_dirty()
	var ids: Array[StringName] = [&"", &"front", &"orchard", &"pond", &"greenhouse", &"estate"]
	Music.set_track_override(ids[clampi(idx, 0, ids.size() - 1)], 0.6)
	if music_status:
		music_status.text = Music.status_summary()


func _on_battery_toggled(on: bool) -> void:
	if _syncing: return
	_mark_dirty()
	unlimited = on
	if on:
		main._battery = 1.0
		main.mower.charge = 1.0


func _on_fly_toggled(on: bool) -> void:
	if _syncing: return
	_mark_dirty()
	flying = on
	if not on:
		main._snap_camera()
		main._move_camera(0.0)


func _on_photo_mode() -> void:
	_toggle(false)
	if main.photo_mode: main.photo_mode.enter()


func _on_buddy_mode_selected(idx: int, buddy_idx: int) -> void:
	if _syncing: return
	_mark_dirty()
	var mode := BuddyRoles.MODES[clampi(idx, 0, BuddyRoles.MODES.size() - 1)]
	Game.buddy_modes[buddy_idx] = mode
	if buddy_idx < main.buddies.size():
		main.buddies[buddy_idx].configure_buddy()
	main.hud.buddy_panel.refresh()


func _on_buddy_paint_selected(idx: int, buddy_idx: int) -> void:
	if _syncing: return
	_mark_dirty()
	var pid := BuddyRoles.PAINT_IDS[clampi(idx, 0, BuddyRoles.PAINT_IDS.size() - 1)]
	var cur := Game.buddy_style(buddy_idx)
	Game.set_buddy_style(buddy_idx, pid, cur.get("hat", &"none"))
	main.hud.buddy_panel.refresh()


func _on_buddy_hat_selected(idx: int, buddy_idx: int) -> void:
	if _syncing: return
	_mark_dirty()
	var hid := BuddyRoles.HAT_IDS[clampi(idx, 0, BuddyRoles.HAT_IDS.size() - 1)]
	var cur := Game.buddy_style(buddy_idx)
	Game.set_buddy_style(buddy_idx, cur.get("paint", &"sky_blue"), hid)
	main.hud.buddy_panel.refresh()


func _on_timelapse() -> void:
	_toggle(false)
	if main.timelapse: main.timelapse.play()


func _parse_and_apply(args: Array[String]) -> Dictionary:
	var configured := false
	var screenshot := ""
	var open_menu := false
	var open_shop := false
	var wait_sec := 0.0
	var cam_override: Array[float] = []
	var unlock_prestige := false
	var open_dock := false
	var shop_tab := "upgrades"
	var open_prompt := false
	var contract_idx := -1
	var contract_progress := -1
	var contract_complete := false
	var open_journal := false
	var journal_tab := &""
	var journal_discover := ""
	var journal_claim := &""
	var ach_preset := ""
	var ach_toast := &""
	var open_settings := false
	var settings_tab := &""
	var open_title := false
	var gp_override := -99
	var pulse_finder := false
	var preview_hint := ""
	var viewport_override := Vector2i.ZERO
	var mower_override := Vector2.INF
	var cos_overrides: Dictionary[StringName, StringName] = {}
	var unlock_all_cos := false
	var buddy_mode_overrides: Dictionary[int, String] = {}
	var buddy_paint_overrides: Dictionary[int, StringName] = {}
	var buddy_hat_overrides: Dictionary[int, StringName] = {}
	var buddy_pos_overrides: Dictionary[int, Vector2] = {}
	var open_photo_mode := false
	var photo_filter := &""
	var photo_hide_ui := false
	var open_timelapse := false
	var timelapse_at := -1
	var show_completion_banner := false
	var a11y_text_scale := -1
	var a11y_reduced_motion := -1
	var a11y_particle_density := -1
	var a11y_high_contrast := -1
	var zen_template := &""
	var zen_toolbar := ""
	var zen_preset := &""
	var zen_stripes := false
	_syncing = true
	lawn_choice.selected = 0
	progress.value = 0
	for slider in upgrades.values(): slider.value = 0
	season_slider.value = 1
	tokens_slider.value = 0
	for slider in perks.values(): slider.value = 0
	weather_choice.selected = 0
	golden_slider.value = -1
	fly.button_pressed = false
	battery.button_pressed = false
	if "--max-upgrades" in args:
		for slider in upgrades.values(): slider.value = slider.max_value
	for arg in args:
		if arg in ["--preview", "--fresh"]: continue
		configured = true
		var option := arg.get_slice("=", 0)
		var value := arg.trim_prefix(option + "=")
		match option:
			"--lawn" when value in Game.LAWNS:
				lawn_choice.selected = Game.LAWNS.find(value)
			"--progress" when value.is_valid_int() and int(value) >= 0 and int(value) <= 100:
				progress.value = int(value)
			"--max-upgrades" when arg == option:
				pass
			"--free-camera" when arg == option:
				fly.button_pressed = true
			"--unlimited-battery" when arg == option:
				battery.button_pressed = true
			"--menu" when arg == option:
				open_menu = true
			"--shop" when arg == option:
				open_shop = true
			"--season" when value.is_valid_int() and int(value) >= 1 and int(value) <= 10:
				season_slider.value = int(value)
			"--tokens" when value.is_valid_int() and int(value) >= 0 and int(value) <= 30:
				tokens_slider.value = int(value)
			"--unlock-prestige" when arg == option:
				unlock_prestige = true
			"--dock" when arg == option:
				open_dock = true
			"--shop-tab" when value in ["upgrades", "contracts", "style", "perks"]:
				shop_tab = value
			"--contract" when value.is_valid_int() and int(value) >= 0 and int(value) < Contracts.BOARD_SIZE:
				contract_idx = int(value)
			"--contract-progress" when value.is_valid_int() and int(value) >= 0 and int(value) <= 100:
				contract_progress = int(value)
			"--contract-complete" when arg == option:
				contract_complete = true
			"--unlock-cosmetics" when arg == option:
				unlock_all_cos = true
			"--paint" when Cosmetics.CATALOG[&"paint"].has(StringName(value)):
				cos_overrides[&"paint"] = StringName(value)
			"--decal" when Cosmetics.CATALOG[&"decal"].has(StringName(value)):
				cos_overrides[&"decal"] = StringName(value)
			"--headlight" when Cosmetics.CATALOG[&"headlight"].has(StringName(value)):
				cos_overrides[&"headlight"] = StringName(value)
			"--topper" when Cosmetics.CATALOG[&"topper"].has(StringName(value)):
				cos_overrides[&"topper"] = StringName(value)
			"--buddy1-mode", "--buddy2-mode":
				var b_idx := 0 if option == "--buddy1-mode" else 1
				var matched := ""
				for m in BuddyRoles.MODES:
					if m.to_lower() == value.to_lower():
						matched = m
						break
				if matched.is_empty():
					printerr("Invalid buddy mode: ", value)
					return {ok = false}
				buddy_mode_overrides[b_idx] = matched
			"--buddy1-paint", "--buddy2-paint":
				var b_idx := 0 if option == "--buddy1-paint" else 1
				var pid := StringName(value)
				if not BuddyRoles.PAINTS.has(pid):
					printerr("Invalid buddy paint: ", value)
					return {ok = false}
				buddy_paint_overrides[b_idx] = pid
			"--buddy1-hat", "--buddy2-hat":
				var b_idx := 0 if option == "--buddy1-hat" else 1
				var hid := StringName(value)
				if not BuddyRoles.HATS.has(hid):
					printerr("Invalid buddy hat: ", value)
					return {ok = false}
				buddy_hat_overrides[b_idx] = hid
			"--buddy1-pos", "--buddy2-pos" when value.split(",").size() == 2 and value.split(",")[0].is_valid_float() and value.split(",")[1].is_valid_float():
				var b_idx := 0 if option == "--buddy1-pos" else 1
				var bp := value.split(",")
				buddy_pos_overrides[b_idx] = Vector2(float(bp[0]), float(bp[1]))
			"--weather" when value == "auto" or value in Weather.IDS:
				weather_choice.selected = 0 if value == "auto" else Weather.IDS.find(value) + 1
			"--golden" when value == "auto" or (value.is_valid_int() and int(value) >= 0 and int(value) <= 100):
				golden_slider.value = -1 if value == "auto" else int(value)
			"--prestige-prompt" when arg == option:
				open_prompt = true
				open_dock = true
			"--journal" when arg == option:
				open_journal = true
			"--journal-tab" when value in ["treasures", "wildlife", "botanicals", "milestones", "trophies"]:
				journal_tab = StringName(value)
			"--journal-discover" when value in ["all", "partial"]:
				journal_discover = value
			"--journal-claim" when not value.is_empty():
				journal_claim = StringName(value)
			"--achievements" when value in ["all", "partial", "sample", "reset"]:
				ach_preset = value
			"--achievement-toast" when Achievements.has_entry(StringName(value)):
				ach_toast = StringName(value)
			"--photo-mode" when arg == option:
				open_photo_mode = true
			"--photo-filter" when not value.is_empty():
				photo_filter = StringName(value)
			"--photo-hide-ui" when arg == option:
				photo_hide_ui = true
			"--timelapse" when arg == option:
				open_timelapse = true
			"--timelapse-at" when value.is_valid_int() and int(value) >= 0 and int(value) <= 100:
				open_timelapse = true
				timelapse_at = int(value)
			"--completion-banner" when arg == option:
				show_completion_banner = true
			"--gamepad-prompts" when arg == option or value in ["on", "off", "true", "false", "auto"]:
				if arg == option or value in ["on", "true"]: gp_override = 1
				elif value in ["off", "false"]: gp_override = -1
				else: gp_override = 0
			"--settings" when arg == option:
				open_settings = true
			"--settings-tab" when value in ["video", "graphics", "audio", "camera", "controls", "accessibility"]:
				settings_tab = StringName(value)
				open_settings = true
			"--text-scale" when value in ["100", "115", "130"]:
				a11y_text_scale = ["100", "115", "130"].find(value)
			"--reduced-motion" when arg == option or value in ["on", "off", "true", "false"]:
				a11y_reduced_motion = 1 if (arg == option or value in ["on", "true"]) else 0
			"--particle-density" when value in ["full", "reduced", "minimal"]:
				a11y_particle_density = ["full", "reduced", "minimal"].find(value)
			"--high-contrast-finder" when arg == option or value in ["on", "off", "true", "false"]:
				a11y_high_contrast = 1 if (arg == option or value in ["on", "true"]) else 0
			"--title" when arg == option:
				open_title = true
			"--zen" when ZenMode.is_valid_template(StringName(value)):
				zen_template = StringName(value)
			"--zen-toolbar" when value in ["open", "closed"]:
				zen_toolbar = value
			"--zen-preset" when value in ["cozy", "wide", "turbo"]:
				zen_preset = StringName(value)
			"--zen-stripes" when arg == option:
				zen_stripes = true
			"--grass-finder" when arg == option:
				pulse_finder = true
			"--hint" when value in ["move", "low_battery", "first_upgrade", "grass_finder"]:
				preview_hint = value
			"--viewport" when value.split("x").size() == 2 and value.split("x")[0].is_valid_int() and value.split("x")[1].is_valid_int():
				var parts := value.split("x")
				viewport_override = Vector2i(int(parts[0]), int(parts[1]))
			"--mower" when value.split(",").size() == 2 and value.split(",")[0].is_valid_float() and value.split(",")[1].is_valid_float():
				var mp := value.split(",")
				mower_override = Vector2(float(mp[0]), float(mp[1]))
			"--wait" when value.is_valid_float() and float(value) >= 0.0:
				wait_sec = float(value)
			"--camera" when value.split(",").size() == 6:
				cam_override.clear()
				for part in value.split(","): cam_override.append(float(part))
				fly.button_pressed = true
			"--screenshot" when value.is_absolute_path() and value.ends_with(".png") and DisplayServer.get_name() != "headless":
				screenshot = value
			_:
				var id := StringName(option.trim_prefix("--"))
				if option == "--buddies": id = &"buddy"
				if option.begins_with("--perk_"): id = StringName(option.trim_prefix("--perk_"))
				if perks.has(id) and value.is_valid_int() and int(value) >= 0 and int(value) <= int(perks[id].max_value):
					perks[id].value = int(value)
				elif not option.begins_with("--") or not upgrades.has(id) or not value.is_valid_int() or int(value) < 0 or int(value) > upgrades[id].max_value:
					printerr("Invalid preview option: ", arg, ". See Developer preview in README.md.")
					return {ok = false}
				else:
					upgrades[id].value = int(value)
	_syncing = false
	if not configured: return {ok = true, configured = false}
	_apply_configured()
	Game.prestige.season = maxi(1, int(season_slider.value))
	Game.prestige.tokens = maxi(0, int(tokens_slider.value))
	Game.prestige.total_tokens_earned = maxi(Game.prestige.total_tokens_earned, Game.prestige.tokens)
	for id in perks:
		Game.prestige.perks[id] = int(perks[id].value)
	if unlock_prestige: Game.prestige.unlock_all_for_prestige()
	if journal_discover == "all":
		Game.journal.discover_all(true)
	elif journal_discover == "partial":
		for id: StringName in [&"gnome", &"duck", &"boombox", &"can", &"ball", &"cat", &"chest", &"pail", &"wildlife_front_butterfly", &"wildlife_front_songbird", &"wildlife_orchard_butterfly", &"wildlife_pond_dragonfly", &"botanical_front_daisy", &"botanical_jacaranda", &"botanical_pond_lily_pad", &"milestone_first_cut", &"milestone_front_restored"]:
			Game.journal.discover(id, true)
	Game.journal_changed.emit()
	if ach_preset == "all":
		Game.achievements.unlock_all(true)
	elif ach_preset == "partial":
		Game.achievements.reset()
		Game.prestige.completed_lawns = ["front", "orchard"]
		for id: StringName in [&"first_cut", &"front_restored", &"orchard_harvest", &"zero_bump_trip", &"flow_master", &"weatherproof", &"shutterbug"]:
			Game.achievements.unlock_entry(id, true)
		Game.achievements.counters[&"brambles"] = 3
		Game.achievements.counters[&"reeds"] = 2
		Game.contracts.completed_count = 2
	elif ach_preset == "sample":
		Game.achievements.unlock_entry(&"front_restored", true)
	elif ach_preset == "reset":
		Game.achievements.reset()
	Game.achievements_changed.emit()
	if ach_toast != &"":
		Game.achievements.unlock_entry(ach_toast, true)
		main.hud._play.modulate.a = 1.0
		main.hud._hint.visible = false
		main.hud._achievement_toast.force_show(ach_toast)
	elif main.hud._achievement_toast:
		main.hud._achievement_toast.hide_now()
	Game.prestige_changed.emit()
	Game.contracts.ensure_board(Game.lawn_id, main.lawn.progress())
	if contract_idx >= 0:
		Game.contracts.accept_index(contract_idx)
	if contract_progress >= 0:
		Game.contracts.force_preview_progress(contract_progress)
		main.hud._play.modulate.a = 1.0
		main.hud._hint.visible = false
	if contract_complete:
		if not Game.contracts.has_active(): Game.contracts.accept_index(0)
		var done := Game.contracts.complete_active()
		if not done.is_empty(): main._on_contract_completed(done)
		main.hud._play.modulate.a = 1.0
		main.hud._hint.visible = false
	Contracts.update_hud_tracker(main.hud._contract_hud)
	Game.cosmetics.unlock_all = unlock_all_cos
	for slot in cos_overrides:
		Game.cosmetics.equipped[slot] = cos_overrides[slot]
	if unlock_all_cos or not cos_overrides.is_empty():
		Game.cosmetics_changed.emit()
	for b_idx: int in buddy_mode_overrides:
		Game.buddy_modes[b_idx] = buddy_mode_overrides[b_idx]
		if b_idx < main.buddies.size():
			main.buddies[b_idx].configure_buddy()
	for b_idx in Game.buddy_modes.size():
		if buddy_paint_overrides.has(b_idx) or buddy_hat_overrides.has(b_idx):
			var cur := Game.buddy_style(b_idx)
			var pid: StringName = buddy_paint_overrides.get(b_idx, cur.get("paint", &"sky_blue"))
			var hid: StringName = buddy_hat_overrides.get(b_idx, cur.get("hat", &"none"))
			Game.set_buddy_style(b_idx, pid, hid)
	for b_idx: int in buddy_pos_overrides:
		if b_idx < main.buddies.size():
			main.buddies[b_idx].place(buddy_pos_overrides[b_idx], 0.0)
	main.hud.buddy_panel.refresh()
	if a11y_text_scale >= 0:
		Settings.set_value(&"ui_text_scale", a11y_text_scale, false)
	if a11y_reduced_motion >= 0:
		Settings.set_value(&"reduced_motion", a11y_reduced_motion == 1, false)
	if a11y_particle_density >= 0:
		Settings.set_value(&"particle_density", a11y_particle_density, false)
	if a11y_high_contrast >= 0:
		Settings.set_value(&"high_contrast_finder", a11y_high_contrast == 1, false)
	if main.weather:
		main.weather.set_override(weather_choice.selected - 1)
		main.weather.set_golden_override(-1.0 if int(golden_slider.value) < 0 else golden_slider.value / 100.0)
		main.weather.update(0.0, main.garden, main.lawn, main._cam_look)
	if gp_override != -99:
		Gamepad.set_prompt_override(gp_override)
		gamepad_prompts.button_pressed = gp_override > 0
	if viewport_override.x > 0 and viewport_override.y > 0:
		get_window().content_scale_size = viewport_override
		main.hud.apply_layout(Vector2(viewport_override))
	if open_dock:
		if main.hud._banner_tween: main.hud._banner_tween.kill()
		main.hud._banner.modulate.a = 0.0
		main.mower.place(main.lawn.dock, 0)
		main.state = main.State.DOCKED
		main.mower.active = false
		main.hud.show_shop(main.trip, main.lawn.progress())
		main.hud.set_shop_tab(shop_tab)
		main._snap_camera()
		main._move_camera(0.0)
		if open_prompt: main.hud.open_prestige_prompt()
		if Gamepad.using_gamepad():
			Gamepad.ensure_focus(main.hud._shop)
	if mower_override.is_finite():
		main.mower.place(mower_override, 0.0)
		main._snap_camera()
		main._move_camera(0.0)
	if pulse_finder and main.state == main.State.MOWING:
		main.hud._play.modulate.a = 1.0
		main.hud.hide_onboarding_hint()
		main.trigger_grass_finder()
		if main.grass_finder:
			main.grass_finder.tick(0.28, main.lawn, main.mower.ground(), true)
		main._update_guide(0.0)
	if not preview_hint.is_empty():
		Game.hints_done.erase(StringName(preview_hint))
		main.hud._play.modulate.a = 1.0 if not open_dock else 0.0
		match preview_hint:
			"move":
				main.hud.show_onboarding_hint(&"move", "WASD or hold left-click to drive", false)
			"low_battery":
				main._battery = 0.18
				main.hud.show_onboarding_hint(&"low_battery", "Battery low · press R to return to dock early", false)
			"first_upgrade":
				main.hud.show_onboarding_hint(&"first_upgrade", "Pick an upgrade on the right, then press Space to mow again", true)
			"grass_finder":
				main.hud.show_onboarding_hint(&"grass_finder", "Almost spotless · press G to pulse the Grass Finder", false)
		if main.hud._onboarding_tween: main.hud._onboarding_tween.kill()
		main.hud._hint.modulate.a = 1.0
		main.hud._hint.visible = true
	if cam_override.size() == 6:
		main.camera.look_at_from_position(Vector3(cam_override[0], cam_override[1], cam_override[2]), Vector3(cam_override[3], cam_override[4], cam_override[5]))
	main.hud._fade.visible = false
	if zen_template != &"" and main.zen_mode:
		badge.visible = false
		main.enter_zen_mode(zen_template)
		if int(progress.value) > 0:
			main.lawn._preview_stripes(int(progress.value))
			main.lawn.flush_cut_texture()
		if zen_stripes:
			ZenMode.paint_demo_stripes(main.lawn)
		if zen_preset != &"":
			main.zen_mode.set_preset_by_id(zen_preset)
		if weather_choice.selected > 0:
			main.zen_mode.set_weather(weather_choice.selected - 1)
		if int(golden_slider.value) >= 0:
			main.zen_mode.set_golden(golden_slider.value / 100.0)
		if not zen_toolbar.is_empty():
			main.zen_mode.set_toolbar_open(zen_toolbar == "open")
		if mower_override.is_finite():
			main.mower.place(mower_override, 0.0)
			main._snap_camera()
			main._move_camera(0.0)
		if cam_override.size() == 6:
			main.camera.look_at_from_position(Vector3(cam_override[0], cam_override[1], cam_override[2]), Vector3(cam_override[3], cam_override[4], cam_override[5]))
		main.hud._play.modulate.a = 1.0
		main.hud._fade.visible = false
	elif open_photo_mode and main.photo_mode:
		badge.visible = false
		main.photo_mode.enter()
		if photo_filter != &"": main.photo_mode.set_preset_by_id(photo_filter)
		if photo_hide_ui: main.photo_mode.set_ui_hidden(true)
		if cam_override.size() == 6:
			main.camera.look_at_from_position(Vector3(cam_override[0], cam_override[1], cam_override[2]), Vector3(cam_override[3], cam_override[4], cam_override[5]))
	elif open_timelapse and main.timelapse:
		badge.visible = false
		main.timelapse.play()
		if timelapse_at >= 0:
			main.timelapse.seek_fraction(float(timelapse_at) / 100.0)
	elif show_completion_banner:
		badge.visible = false
		main.hud._play.modulate.a = 1.0
		main.hud._hint.visible = false
		if Game.is_estate():
			main.hud.announce("Grand Finale: Estate Restored!", "The Manor Courtyard gleams · Next Season unlocked at the dock!", "+12000", true)
		else:
			main.hud.announce("The Orchard is open", "97% restored · Follow the stone path or visit from the dock.", "", true)
		if main.hud._banner_tween: main.hud._banner_tween.kill()
		main.hud._banner.modulate.a = 1.0
		main.hud._banner.scale = Vector2.ONE
	elif open_title:
		badge.visible = false
		main.return_to_title()
		main._snap_camera()
		main._move_camera(0.0)
		if Gamepad.using_gamepad():
			Gamepad.ensure_focus(main.hud.title_screen.active_focus_root(), main.hud.title_screen._play_btn)
	elif open_settings:
		badge.visible = false
		if main.hud._banner_tween: main.hud._banner_tween.kill()
		main.hud._banner.modulate.a = 0.0
		main.hud.open_settings()
		if settings_tab != &"":
			main.hud._settings_menu.select_tab(settings_tab)
		if Gamepad.using_gamepad():
			Gamepad.ensure_focus(main.hud._settings_menu)
	elif open_menu:
		if not contract_complete:
			if main.hud._banner_tween: main.hud._banner_tween.kill()
			main.hud._banner.modulate.a = 0.0
		_toggle(true)
	elif open_journal:
		if main.hud._banner_tween: main.hud._banner_tween.kill()
		main.hud._banner.modulate.a = 0.0
		main.hud.open_journal(journal_tab)
		if journal_claim != &"":
			main._claim_journal_reward(journal_claim)
	elif open_shop:
		if main.hud._banner_tween: main.hud._banner_tween.kill()
		main.hud._banner.modulate.a = 0.0
		Game.coins = 50000.0
		main.mower.active = false
		main.mower.place(main.lawn.dock, 0)
		main.state = main.State.DOCKED
		main._snap_camera()
		main._move_camera(0.0)
		main.hud.show_shop(main.trip, main.lawn.progress())
	print("PREVIEW lawn=", Game.lawn_id, " progress=", roundi(main.lawn.progress() * 100),
		" free_camera=", flying, " unlimited_battery=", unlimited, " levels=", Game.levels)
	return {ok = true, configured = true, screenshot = screenshot, open_menu = open_menu, wait_sec = wait_sec}


func _capture_png(path: String, open_menu: bool, wait_sec: float) -> Error:
	if not open_menu: badge.visible = false
	if wait_sec > 0.0:
		await get_tree().create_timer(wait_sec).timeout
	else:
		var frames := 2 if open_menu else 3
		for _i in frames:
			await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var error := get_viewport().get_texture().get_image().save_png(path)
	if error != OK: printerr("Preview capture failed: ", error_string(error))
	return error


func _start_from_args() -> void:
	var raw_args := OS.get_cmdline_user_args()
	if "--check-preview" in raw_args: return
	var shots_file := ""
	for arg in raw_args:
		if arg.begins_with("--shots-file="):
			shots_file = arg.trim_prefix("--shots-file=")
	if not shots_file.is_empty():
		if DisplayServer.get_name() == "headless" or not FileAccess.file_exists(shots_file):
			printerr("Batch shots require a display server and readable --shots-file: ", shots_file)
			get_tree().quit(2)
			return
		var file := FileAccess.open(shots_file, FileAccess.READ)
		var failed := false
		while not file.eof_reached():
			var line := file.get_line().strip_edges()
			if line.is_empty() or line.begins_with("#"): continue
			var tokens := line.split(" ", false)
			var spec: Array[String] = ["--screenshot=" + tokens[0]]
			for i in range(1, tokens.size()): spec.append(tokens[i])
			var res := _parse_and_apply(spec)
			if not res.ok:
				get_tree().quit(2)
				return
			var err := await _capture_png(res.screenshot, res.open_menu, res.wait_sec)
			if err != OK: failed = true
		get_tree().quit(1 if failed else 0)
		return
	var args: Array[String] = []
	for a in raw_args: args.append(a)
	var res := _parse_and_apply(args)
	if not res.ok:
		get_tree().quit(2)
		return
	if not res.configured or (res.screenshot as String).is_empty(): return
	var error := await _capture_png(res.screenshot, res.open_menu, res.wait_sec)
	get_tree().quit(0 if error == OK else 1)


func _apply_configured() -> void:
	Game.reset()
	Game.lawn_id = Game.LAWNS[clampi(lawn_choice.selected, 0, Game.LAWNS.size() - 1)]
	Game.unlock_lawn(Game.lawn_id)
	if Game.is_estate(): Game.unlock_estate()
	elif Game.is_greenhouse(): Game.unlock_greenhouse()
	elif Game.is_pond(): Game.unlock_pond()
	for id in upgrades:
		var lvl := int(upgrades[id].value)
		Game.levels[id] = lvl
		var u := Game.UPGRADES[id]
		var tier := int(u.get("tier", 1))
		var t2_cap := int(u.get("t2_cap", u.cap))
		var t3_cap := int(u.get("t3_cap", t2_cap))
		var t4_cap := int(u.get("t4_cap", t3_cap))
		if (tier >= 6 and lvl > 0) or (u.has("t6_cap") and lvl > t4_cap):
			Game.unlock_estate()
		elif (tier >= 4 and lvl > 0) or (u.has("t4_cap") and lvl > t3_cap):
			Game.unlock_greenhouse()
		elif (tier >= 3 and lvl > 0) or (u.has("t3_cap") and lvl > t2_cap):
			Game.unlock_pond()
		elif (tier >= 2 and lvl > 0) or (u.has("t2_cap") and lvl > int(u.cap)):
			Game.unlock_orchard()
	unlimited = battery.button_pressed
	flying = fly.button_pressed
	for buddy in main.buddies: buddy.free()
	main.buddies.clear()
	main._build_lawn(int(progress.value))
	main.mower.place(main.lawn.dock, 0)
	main._pending = 0
	main._grace = 0
	main.hud.close_settings()
	main.hud.close_journal()
	main.hud._banner.modulate.a = 0
	Game.upgraded.emit(&"blades")
	for i in Game.levels[&"buddy"]: main._add_buddy()
	main.state = main.State.DOCKED
	main.launch()
	main._snap_camera()
	main._move_camera(0.0)
	main.hud.hint_done()
	_toggle(false)


func _slider(box: VBoxContainer, title: String, slider: HSlider, cap: int) -> void:
	var hud: Hud = main.hud
	var row := HBoxContainer.new()
	box.add_child(row)
	var label := Ui.label(title, Ui.strong, Ui.LEAD, Ui.INK)
	label.custom_minimum_size.x = 176
	row.add_child(label)
	slider.max_value = cap
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.add_theme_stylebox_override("slider", Ui.box(Color("c9bea7"), 4, Vector2(0, 4)))
	slider.add_theme_stylebox_override("grabber_area", Ui.box(Ui.LEAF, 4, Vector2(0, 4)))
	row.add_child(slider)
	var value := Ui.label("", Ui.strong, Ui.LEAD, Ui.INK)
	value.custom_minimum_size.x = 56
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value)
	var update := func(n: float) -> void: value.text = str(int(n)) + ("%" if cap == 100 else "")
	slider.value_changed.connect(update)
	update.call(0)


func _slider_auto(box: VBoxContainer, title: String, slider: HSlider) -> void:
	var hud: Hud = main.hud
	var row := HBoxContainer.new()
	box.add_child(row)
	var label := Ui.label(title, Ui.strong, Ui.LEAD, Ui.INK)
	label.custom_minimum_size.x = 176
	row.add_child(label)
	slider.min_value = -1
	slider.max_value = 100
	slider.value = -1
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.add_theme_stylebox_override("slider", Ui.box(Color("c9bea7"), 4, Vector2(0, 4)))
	slider.add_theme_stylebox_override("grabber_area", Ui.box(Ui.LEAF, 4, Vector2(0, 4)))
	row.add_child(slider)
	var value := Ui.label("Auto", Ui.strong, Ui.LEAD, Ui.INK)
	value.custom_minimum_size.x = 56
	value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(value)
	var update := func(n: float) -> void: value.text = "Auto" if int(n) < 0 else ("%d%%" % int(n))
	slider.value_changed.connect(update)
	update.call(-1)


func _toggle(open: bool) -> void:
	if not open and _dragging_progress:
		_dragging_progress = false
		_apply_progress(int(progress.value))
	panel.get_parent().visible = open
	badge.visible = not open and (standalone or dirty)
	get_tree().paused = open
	if not open:
		if main.state == main.State.INTRO and (standalone or dirty):
			main.mower.place(main.lawn.dock, 0)
			main.launch()
			main._snap_camera()
			main._move_camera(0.0)
			main.hud.hint_done()
		return
	_syncing = true
	lawn_choice.selected = maxi(0, Game.LAWNS.find(Game.lawn_id))
	progress.value = roundf(main.lawn.progress() * 100)
	for id in upgrades: upgrades[id].value = Game.levels[id]
	season_slider.value = Game.prestige.season
	tokens_slider.value = Game.prestige.tokens
	for id in perks: perks[id].value = Game.prestige.perk_level(id)
	_sync_contract_controls()
	for slot in Cosmetics.SLOTS:
		var ids := Game.cosmetics.slot_ids(slot)
		cosmetic_choices[slot].selected = maxi(0, ids.find(Game.cosmetics.equipped_id(slot)))
	unlock_cosmetics.button_pressed = Game.cosmetics.unlock_all
	for b_idx in Game.buddy_modes.size():
		buddy_mode_choices[b_idx].selected = maxi(0, BuddyRoles.MODES.find(Game.buddy_modes[b_idx]))
		var st := Game.buddy_style(b_idx)
		buddy_paint_choices[b_idx].selected = maxi(0, BuddyRoles.PAINT_IDS.find(st.get("paint", &"sky_blue")))
		buddy_hat_choices[b_idx].selected = maxi(0, BuddyRoles.HAT_IDS.find(st.get("hat", &"none")))
	if main.weather:
		weather_choice.selected = main.weather.override_state + 1
		golden_slider.value = -1 if main.weather.golden_override < 0.0 else roundi(main.weather.golden_override * 100.0)
	var m_ids: Array[StringName] = [&"", &"front", &"orchard", &"pond", &"greenhouse", &"estate"]
	music_choice.selected = maxi(0, m_ids.find(Music.track_override))
	if music_status:
		music_status.text = Music.status_summary()
	battery.button_pressed = unlimited
	fly.button_pressed = flying
	gamepad_prompts.button_pressed = Gamepad.prompt_override > 0
	_syncing = false
	_refresh_journal_status()
	_refresh_ach_status()
	_update_status()


func _restore_run() -> void:
	if _snapshot.is_empty():
		_toggle(false)
		return
	unlimited = false
	flying = false
	Game.lawn_id = _snapshot.lawn_id
	Game.unlocked.assign(_snapshot.unlocked)
	Game.orchard_unlocked = _snapshot.orchard_unlocked
	Game.pond_unlocked = _snapshot.pond_unlocked
	Game.greenhouse_unlocked = _snapshot.greenhouse_unlocked
	Game.estate_unlocked = _snapshot.estate_unlocked
	for id: String in Game.masks:
		Game.masks[id] = (_snapshot.masks[id] as PackedByteArray).duplicate()
	Game.coins = _snapshot.coins
	Game.levels = (_snapshot.levels as Dictionary).duplicate()
	Game.found.assign(_snapshot.found)
	Game.runs = _snapshot.runs
	Game.buddy_modes.assign(_snapshot.buddy_modes)
	Game.buddy_styles = BuddyRoles.sanitize_styles(_snapshot.get("buddy_styles", null), Game.buddy_modes.size())
	Game.buddy_styles_changed.emit()
	Game.prestige.from_dict(_snapshot.prestige)
	Game.journal.from_dict(_snapshot.get("journal", null))
	Game.journal_changed.emit()
	Game.achievements.from_dict(_snapshot.get("achievements", null))
	Game.achievements_changed.emit()
	if main.hud._achievement_toast: main.hud._achievement_toast.hide_now()
	Game.prestige_changed.emit()
	Game.contracts.from_dict(_snapshot.contracts)
	Game.contracts_changed.emit()
	Contracts.update_hud_tracker(main.hud._contract_hud)
	Game.cosmetics.from_dict(_snapshot.cosmetics)
	Game.cosmetics.unlock_all = _snapshot.cosmetics_unlock_all
	Game.cosmetics_changed.emit()
	Game.persist = _snapshot.game_persist
	Settings.persist = _snapshot.settings_persist
	for buddy in main.buddies: buddy.free()
	main.buddies.clear()
	main._build_lawn()
	main.mower.place(_snapshot.mower_pos, _snapshot.mower_heading)
	main.mower.active = _snapshot.mower_active
	main._battery = _snapshot.battery
	main.mower.charge = _snapshot.battery
	main.flow = _snapshot.flow
	main.trip = (_snapshot.trip as Dictionary).duplicate()
	main._pending = _snapshot.pending
	main._grace = _snapshot.grace
	main.state = _snapshot.state
	Game.upgraded.emit(&"blades")
	Game.coins_changed.emit(Game.coins)
	for b_state in _snapshot.buddies:
		main._add_buddy()
		var b: Mower = main.buddies.back()
		b.place(b_state.pos, b_state.heading)
		b.active = b_state.active
	match main.state:
		main.State.INTRO:
			main.hud._intro.show()
			main.hud._intro.modulate.a = 1.0
			main.hud._play.modulate.a = 0.0
			main.hud._shop.visible = false
		main.State.DOCKED:
			main.hud._intro.hide()
			main.hud.show_shop(main.trip, main.lawn.progress())
		main.State.MOWING:
			main.hud._intro.hide()
			main.hud._shop.visible = false
			main.hud._play.modulate.a = 1.0
	main._snap_camera()
	main._move_camera(0.0)
	if main.weather:
		main.weather.override_state = _snapshot.weather_override
		main.weather.golden_override = _snapshot.weather_golden
		main.weather.state = _snapshot.weather_state
		main.weather._snap_weights()
		main.weather.update(0.0, main.garden, main.lawn, main._cam_look)
	Music.set_track_override(_snapshot.get("music_override", &""), 0.25)
	Music.set_context(Game.lawn_id, main.state == main.State.TITLE, main.state == main.State.DOCKED, 0.25)
	_snapshot.clear()
	dirty = false
	_update_status()
	_toggle(false)


func _input(event: InputEvent) -> void:
	if main.hud.is_settings_open() or main.hud.is_journal_open() or (main.photo_mode and main.photo_mode.active) or (main.timelapse and main.timelapse.active) or main.state in [main.State.DYING, main.State.TRAVEL]: return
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
