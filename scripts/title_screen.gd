class_name TitleScreen
extends Control
## Animated Title Screen over the 3D lawn with 3 Save Slots picker and delete confirmation.

signal play_slot_requested(slot: int, is_new: bool)
signal settings_requested
signal quit_requested

var _display: Font
var _body: Font
var _strong: Font

var _main_view: Control
var _play_btn: Button
var _play_meta: Label
var _slots_overlay: Control
var _slots_row: HBoxContainer
var _confirm_modal: Control
var _confirm_title: Label
var _confirm_body: Label
var _confirm_action_btn: Button
var _pending_slot := 0
var _pending_mode := ""   ## "delete" or "overwrite"
var _summaries: Array[Dictionary] = []
var _slot_cards: Dictionary[int, Dictionary] = {}
var _emblem: Control
var _prompt_label: Label
var _time := 0.0


## Drawn Overgrown emblem: warm paper medallion with a coral mower and leaf blades.
class Emblem extends Control:
	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.46
		draw_circle(c + Vector2(0, 4), r, Color(0.05, 0.06, 0.02, 0.34), true, -1, true)
		draw_circle(c, r, Hud.PAPER, true, -1, true)
		draw_arc(c, r - 3.0, 0.0, TAU, 48, Hud.LEAF, 4.0, true)
		# Grass blades at bottom
		var base_y := c.y + r * 0.36
		for i in range(-3, 4):
			var bx := c.x + i * r * 0.17
			var lean := i * 3.0
			var h := r * (0.34 if i % 2 == 0 else 0.26)
			draw_line(Vector2(bx, base_y), Vector2(bx + lean, base_y - h), Hud.LEAF, 4.0, true)
		# Little coral robot mower silhouette
		var body_rect := Rect2(c + Vector2(-r * 0.40, -r * 0.22), Vector2(r * 0.80, r * 0.44))
		var sb := StyleBoxFlat.new()
		sb.bg_color = Hud.CORAL
		sb.set_corner_radius_all(int(r * 0.22))
		draw_style_box(sb, body_rect)
		# Mower headlight / eye
		draw_circle(c + Vector2(r * 0.18, -r * 0.02), r * 0.09, Hud.GOLD, true, -1, true)
		draw_circle(c + Vector2(r * 0.18, -r * 0.02), r * 0.045, Hud.PAPER, true, -1, true)


## Slow cinematic aerial flyover over the swaying 3D front lawn.
static func camera_shot(t: float) -> Array:
	var angle := t * 0.085 + 0.62
	var cam_pos := Vector3(
		sin(angle) * 9.2,
		3.15 + sin(t * 0.16) * 0.48,
		cos(angle) * 8.4 + 1.4
	)
	var look_at := Vector3(
		sin(angle * 0.5) * 2.0,
		0.32,
		cos(angle * 0.5) * 1.6 + 0.4
	)
	return [cam_pos, look_at, 42.0, 0.0]


func setup(display_font: Font, body_font: Font, strong_font: Font) -> void:
	_display = display_font
	_body = body_font
	_strong = strong_font
	_build()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	Gamepad.device_changed.connect(_refresh_prompts)


func _process(dt: float) -> void:
	if not visible: return
	_time += dt
	if _emblem:
		_emblem.position.y = sin(_time * 1.6) * 3.0


func open() -> void:
	refresh()
	visible = true
	modulate.a = 1.0
	_main_view.visible = true
	_slots_overlay.visible = false
	_confirm_modal.visible = false
	_refresh_prompts(Gamepad.using_gamepad())
	Gamepad.prepare_focus_tree(_main_view)
	if Gamepad.using_gamepad():
		Gamepad.ensure_focus(_main_view, _play_btn)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--title-shots="):
			_capture_shots(arg.trim_prefix("--title-shots="))
			break


func _capture_shots(out_dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	# Seed realistic populated + empty slots in isolated XDG_DATA_HOME.
	var s1 := FileAccess.open(SaveSlots.slot_path(1), FileAccess.WRITE)
	s1.store_string(JSON.stringify({
		coins = 1240.0, levels = {blades = 4, motor = 3, battery = 2}, found = ["gnome", "duck"],
		runs = 8, lawn = "front", unlocked = ["front"],
		prestige = {season = 2, tokens = 3, total_tokens_earned = 3, completed_lawns = [], perks = {}},
		lawn_progress = {front = 0.64, orchard = 0.0, pond = 0.0}, updated_at = 2000,
	}))
	s1.close()
	var s2 := FileAccess.open(SaveSlots.slot_path(2), FileAccess.WRITE)
	s2.store_string(JSON.stringify({
		coins = 4850.0, levels = {blades = 6, motor = 5, bramble = 1}, found = ["gnome", "boombox"],
		runs = 14, lawn = "orchard", unlocked = ["front", "orchard"], orchard = true, orchard_unlocked = true,
		prestige = {season = 1, tokens = 0, total_tokens_earned = 0, completed_lawns = ["front"], perks = {}},
		lawn_progress = {front = 0.98, orchard = 0.82, pond = 0.0}, updated_at = 1500,
	}))
	s2.close()
	SaveSlots.delete_slot(3)
	refresh()
	var hud := get_parent().get_parent() as Hud
	await get_tree().create_timer(2.3).timeout
	if hud and hud._fade: hud._fade.modulate.a = 0.0
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir.path_join("title_screen.png"))
	show_slots_picker()
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir.path_join("save_slots.png"))
	open_delete_confirm(2)
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir.path_join("delete_confirm.png"))
	close_confirm()
	play_slot_requested.emit(1, false)
	await get_tree().create_timer(1.6).timeout
	if hud: hud.open_settings()
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out_dir.path_join("settings_return_to_title.png"))
	get_tree().paused = false
	Sfx.shutdown()
	Music.shutdown()
	get_tree().quit(0)


func close(instant := false) -> void:
	_slots_overlay.visible = false
	_confirm_modal.visible = false
	if instant or not visible:
		visible = false
		modulate.a = 0.0
		return
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.45)
	tw.tween_callback(func() -> void: visible = false)


func is_open() -> bool:
	return visible


func is_slots_open() -> bool:
	return visible and _slots_overlay.visible


func is_confirm_open() -> bool:
	return visible and _confirm_modal.visible


func show_slots_picker() -> void:
	refresh()
	_slots_overlay.visible = true
	_confirm_modal.visible = false
	Gamepad.prepare_focus_tree(_slots_overlay)
	if Gamepad.using_gamepad():
		Gamepad.ensure_focus(_slots_overlay)


func hide_slots_picker() -> void:
	_confirm_modal.visible = false
	_slots_overlay.visible = false
	if visible and Gamepad.using_gamepad():
		Gamepad.ensure_focus(_main_view, _play_btn)


func open_delete_confirm(slot: int) -> void:
	_open_confirm(slot, "delete")


func open_overwrite_confirm(slot: int) -> void:
	_open_confirm(slot, "overwrite")


func close_confirm() -> void:
	_confirm_modal.visible = false
	_pending_slot = 0
	_pending_mode = ""
	if visible and Gamepad.using_gamepad():
		Gamepad.ensure_focus(active_focus_root())


func active_focus_root() -> Control:
	if _confirm_modal and _confirm_modal.visible: return _confirm_modal
	if _slots_overlay and _slots_overlay.visible: return _slots_overlay
	return _main_view


func _refresh_prompts(_gp: bool) -> void:
	if _prompt_label:
		_prompt_label.text = Gamepad.title_prompts_text()
	if visible and Gamepad.using_gamepad():
		Gamepad.ensure_focus(active_focus_root(), _play_btn if active_focus_root() == _main_view else null)


func _unhandled_input(event: InputEvent) -> void:
	if not visible: return
	if event is InputEventKey and event.is_pressed() and not event.is_echo() and event.physical_keycode == KEY_ESCAPE:
		if _confirm_modal.visible:
			close_confirm()
			get_viewport().set_input_as_handled()
		elif _slots_overlay.visible:
			hide_slots_picker()
			get_viewport().set_input_as_handled()
		return
	var cancel_cb := Callable()
	if _confirm_modal.visible: cancel_cb = close_confirm
	elif _slots_overlay.visible: cancel_cb = hide_slots_picker
	if Gamepad.handle_ui_button(event, active_focus_root(), cancel_cb):
		get_viewport().set_input_as_handled()


func refresh() -> void:
	_summaries = SaveSlots.all_summaries()
	var has_any := false
	for s in _summaries:
		if s.exists:
			has_any = true
			break
	if has_any:
		var recent := SaveSlots.most_recent_slot()
		var s: Dictionary = _summaries[recent - 1]
		_play_btn.text = "Continue"
		_play_meta.text = "Slot %d  ·  %s %s  ·  Season %d" % [
			recent, s.lawn_title, SaveSlots.format_progress(float(s.progress)), int(s.season)
		]
		_play_meta.visible = true
	else:
		_play_btn.text = "Play"
		_play_meta.text = "Start a fresh garden in Slot 1"
		_play_meta.visible = true
	_rebuild_slot_cards()


func _build() -> void:
	_main_view = Control.new()
	_main_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_main_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_main_view)

	# Warm dark vignette on the left so the menu stays legible over sunlit grass.
	var shade := TextureRect.new()
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(0.06, 0.07, 0.03, 0.74), Color(0.06, 0.07, 0.03, 0.28), Color(0.06, 0.07, 0.03, 0.0)])
	g.offsets = PackedFloat32Array([0.0, 0.52, 1.0])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_to = Vector2(1, 0)
	shade.texture = gt
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.anchor_right = 0.62
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_main_view.add_child(shade)

	var left_col := VBoxContainer.new()
	left_col.anchor_left = 0.0
	left_col.anchor_right = 0.0
	left_col.anchor_top = 0.5
	left_col.anchor_bottom = 0.5
	left_col.offset_left = 84
	left_col.offset_right = 760
	left_col.offset_top = -280
	left_col.offset_bottom = 290
	left_col.add_theme_constant_override("separation", 18)
	_main_view.add_child(left_col)

	var brand_row := HBoxContainer.new()
	brand_row.add_theme_constant_override("separation", 22)
	brand_row.alignment = BoxContainer.ALIGNMENT_BEGIN
	left_col.add_child(brand_row)

	var emblem_wrap := Control.new()
	emblem_wrap.custom_minimum_size = Vector2(96, 96)
	emblem_wrap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	brand_row.add_child(emblem_wrap)

	_emblem = Emblem.new()
	_emblem.size = Vector2(96, 96)
	emblem_wrap.add_child(_emblem)

	var title := _label("Overgrown", _display, 114, Hud.PAPER, 22)
	brand_row.add_child(title)

	var subtitle := _label("A small robot mower in a garden nobody has cut in years.", _body, 23, Hud.PAPER, 8)
	subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	left_col.add_child(subtitle)

	var spacer := Control.new()
	spacer.custom_minimum_size.y = 14
	left_col.add_child(spacer)

	var btn_col := VBoxContainer.new()
	btn_col.custom_minimum_size.x = 320
	btn_col.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	btn_col.add_theme_constant_override("separation", 12)
	left_col.add_child(btn_col)

	_play_btn = _pill_button("Play", _display, 28, Hud.CORAL, Hud.PAPER, Hud.CORAL.lightened(0.10), Hud.PAPER, 24)
	_play_btn.custom_minimum_size = Vector2(320, 64)
	_play_btn.pressed.connect(func() -> void:
		Sfx.play("click", -14, 1.1)
		var slot := SaveSlots.most_recent_slot()
		var is_new := not SaveSlots.slot_exists(slot)
		play_slot_requested.emit(slot, is_new))
	btn_col.add_child(_play_btn)

	_play_meta = _label("", _strong, 15, Hud.GOLD, 5)
	btn_col.add_child(_play_meta)

	var slots_btn := _pill_button("Save Slots", _strong, 20, Hud.PAPER, Hud.INK, Color("fffaf0"), Hud.CORAL, 20)
	slots_btn.custom_minimum_size = Vector2(320, 52)
	slots_btn.pressed.connect(func() -> void:
		Sfx.play("click", -16, 1.15)
		show_slots_picker())
	btn_col.add_child(slots_btn)

	var settings_btn := _pill_button("Settings", _strong, 20, Hud.PAPER_DIM, Hud.INK, Hud.PAPER, Hud.INK, 20)
	settings_btn.custom_minimum_size = Vector2(320, 52)
	settings_btn.pressed.connect(func() -> void:
		Sfx.play("click", -16, 1.1)
		settings_requested.emit())
	btn_col.add_child(settings_btn)

	var quit_btn := _pill_button("Quit", _strong, 19, Color(0.10, 0.12, 0.07, 0.72), Hud.PAPER, Hud.CORAL, Hud.PAPER, 20)
	quit_btn.custom_minimum_size = Vector2(320, 48)
	quit_btn.pressed.connect(func() -> void:
		Sfx.play("click", -14, 0.85)
		quit_requested.emit())
	btn_col.add_child(quit_btn)

	_build_slots_overlay()
	_build_confirm_modal()
	_prompt_label = _label(Gamepad.title_prompts_text(), _strong, 15, Hud.PAPER)
	_prompt_label.add_theme_stylebox_override("normal", _box(Hud.NIGHT, 16, Vector2(16, 7)))
	_prompt_label.anchor_left = 0.0
	_prompt_label.anchor_right = 0.0
	_prompt_label.anchor_top = 1.0
	_prompt_label.anchor_bottom = 1.0
	_prompt_label.offset_left = 84
	_prompt_label.offset_right = 520
	_prompt_label.offset_top = -62
	_prompt_label.offset_bottom = -26
	_main_view.add_child(_prompt_label)


func _build_slots_overlay() -> void:
	_slots_overlay = Control.new()
	_slots_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_slots_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_slots_overlay.visible = false
	add_child(_slots_overlay)

	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.06, 0.03, 0.64)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_slots_overlay.add_child(dim)

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _box(Hud.PAPER, 32, Vector2(36, 30), 36))
	_slots_overlay.add_child(card)
	card.anchor_left = 0.5
	card.anchor_right = 0.5
	card.anchor_top = 0.5
	card.anchor_bottom = 0.5
	card.offset_left = -540
	card.offset_right = 540
	card.offset_top = -275
	card.offset_bottom = 275

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 18)
	card.add_child(col)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 16)
	col.add_child(header)

	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_box.add_theme_constant_override("separation", 2)
	header.add_child(title_box)
	title_box.add_child(_label("Save Slots", _display, 44, Hud.INK))
	title_box.add_child(_label("Each slot keeps its own lawns, upgrades, coins, and season.", _body, 17, Hud.INK_SOFT))

	var back_btn := _pill_button("Back", _strong, 18, Hud.PAPER_DIM, Hud.INK, Hud.CORAL, Hud.PAPER, 18)
	back_btn.custom_minimum_size = Vector2(110, 44)
	back_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	back_btn.pressed.connect(func() -> void:
		Sfx.play("click", -16, 1.0)
		hide_slots_picker())
	header.add_child(back_btn)

	_slots_row = HBoxContainer.new()
	_slots_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_slots_row.add_theme_constant_override("separation", 18)
	col.add_child(_slots_row)


func _rebuild_slot_cards() -> void:
	for child in _slots_row.get_children():
		child.queue_free()
	_slot_cards.clear()

	for s in _summaries:
		var slot: int = int(s.slot)
		var exists: bool = bool(s.exists)
		var panel := PanelContainer.new()
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var bg := Color("fffaf0") if exists else Hud.PAPER_DIM
		panel.add_theme_stylebox_override("panel", _box(bg, 22, Vector2(22, 20), 10 if exists else 0))
		_slots_row.add_child(panel)

		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 10)
		panel.add_child(col)

		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 8)
		col.add_child(top)
		var slot_lbl := _label("Slot %d" % slot, _display, 30, Hud.INK)
		slot_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(slot_lbl)

		var badge_text := "Season %d" % int(s.season) if exists else "Empty"
		var badge_bg := Hud.GOLD if (exists and int(s.season) > 1) else (Hud.LEAF if exists else Hud.PAPER)
		var badge_fg := Hud.INK if (not exists or int(s.season) > 1) else Hud.PAPER
		var badge := _label(badge_text, _strong, 14, badge_fg)
		badge.add_theme_stylebox_override("normal", _box(badge_bg, 10, Vector2(10, 4)))
		badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top.add_child(badge)

		var widgets := {panel = panel}
		if exists:
			var pct_str := SaveSlots.format_progress(float(s.progress))
			var lawn_row := HBoxContainer.new()
			col.add_child(lawn_row)
			var lawn_lbl := _label(str(s.lawn_title), _strong, 20, Hud.INK)
			lawn_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lawn_row.add_child(lawn_lbl)
			lawn_row.add_child(_label(pct_str, _strong, 20, Hud.LEAF))

			var bar := Hud.Bar.new()
			bar.custom_minimum_size = Vector2(0, 14)
			bar.color = Color("86b83e")
			bar.track = Hud.PAPER_DIM
			bar.value = float(s.progress)
			bar._shown = float(s.progress)
			col.add_child(bar)

			var stats := VBoxContainer.new()
			stats.add_theme_constant_override("separation", 6)
			col.add_child(stats)
			stats.add_child(_stat_row("Coins", str(floori(float(s.coins)))))
			stats.add_child(_stat_row("Season", "Season %d" % int(s.season)))
			stats.add_child(_stat_row("Runs", "%d %s" % [int(s.runs), "run" if int(s.runs) == 1 else "runs"]))

			var gap := Control.new()
			gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
			col.add_child(gap)

			var play_btn := _pill_button("Play", _display, 23, Hud.CORAL, Hud.PAPER, Hud.CORAL.lightened(0.10), Hud.PAPER, 18)
			play_btn.custom_minimum_size.y = 48
			play_btn.pressed.connect(func() -> void:
				Sfx.play("click", -14, 1.1)
				play_slot_requested.emit(slot, false))
			col.add_child(play_btn)

			var sub_row := HBoxContainer.new()
			sub_row.add_theme_constant_override("separation", 8)
			col.add_child(sub_row)

			var new_btn := _pill_button("New Game", _strong, 15, Hud.PAPER_DIM, Hud.INK, Hud.PAPER_DIM.darkened(0.08), Hud.INK, 14)
			new_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			new_btn.custom_minimum_size.y = 38
			new_btn.pressed.connect(func() -> void:
				Sfx.play("click", -16, 1.0)
				open_overwrite_confirm(slot))
			sub_row.add_child(new_btn)

			var del_btn := _pill_button("Delete", _strong, 15, Hud.PAPER_DIM, Hud.CORAL, Hud.CORAL, Hud.PAPER, 14)
			del_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			del_btn.custom_minimum_size.y = 38
			del_btn.pressed.connect(func() -> void:
				Sfx.play("click", -16, 0.9)
				open_delete_confirm(slot))
			sub_row.add_child(del_btn)

			widgets.play_btn = play_btn
			widgets.new_btn = new_btn
			widgets.delete_btn = del_btn
		else:
			var empty_desc := _label("An untouched lawn waiting for its first pass.", _body, 17, Hud.INK_SOFT)
			empty_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			col.add_child(empty_desc)

			var gap := Control.new()
			gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
			col.add_child(gap)

			var new_btn := _pill_button("New Game", _display, 23, Hud.LEAF, Hud.PAPER, Hud.LEAF.lightened(0.10), Hud.PAPER, 18)
			new_btn.custom_minimum_size.y = 48
			new_btn.pressed.connect(func() -> void:
				Sfx.play("click", -14, 1.1)
				play_slot_requested.emit(slot, true))
			col.add_child(new_btn)
			widgets.new_btn = new_btn

		_slot_cards[slot] = widgets


func _stat_row(k: String, v: String) -> HBoxContainer:
	var r := HBoxContainer.new()
	var kl := _label(k, _body, 16, Hud.INK_SOFT)
	kl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_child(kl)
	r.add_child(_label(v, _strong, 16, Hud.INK))
	return r


func _build_confirm_modal() -> void:
	_confirm_modal = Control.new()
	_confirm_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_confirm_modal.mouse_filter = Control.MOUSE_FILTER_STOP
	_confirm_modal.visible = false
	add_child(_confirm_modal)

	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.05, 0.02, 0.65)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_confirm_modal.add_child(dim)

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _box(Hud.PAPER, 28, Vector2(32, 26), 28))
	_confirm_modal.add_child(card)
	card.anchor_left = 0.5
	card.anchor_right = 0.5
	card.anchor_top = 0.5
	card.anchor_bottom = 0.5
	card.offset_left = -270
	card.offset_right = 270
	card.offset_top = -155
	card.offset_bottom = 155

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	card.add_child(col)

	_confirm_title = _label("", _display, 34, Hud.INK)
	col.add_child(_confirm_title)

	_confirm_body = _label("", _body, 18, Hud.INK_SOFT)
	_confirm_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_confirm_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(_confirm_body)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	col.add_child(row)

	var cancel := _pill_button("Cancel", _strong, 18, Hud.PAPER_DIM, Hud.INK, Hud.PAPER_DIM.darkened(0.08), Hud.INK, 18)
	cancel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cancel.custom_minimum_size.y = 48
	cancel.pressed.connect(func() -> void:
		Sfx.play("click", -16, 1.0)
		close_confirm())
	row.add_child(cancel)

	_confirm_action_btn = _pill_button("Delete Slot", _display, 21, Hud.CORAL, Hud.PAPER, Hud.CORAL.lightened(0.10), Hud.PAPER, 18)
	_confirm_action_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_confirm_action_btn.custom_minimum_size.y = 48
	_confirm_action_btn.pressed.connect(_on_confirm_accepted)
	row.add_child(_confirm_action_btn)


func _open_confirm(slot: int, mode: String) -> void:
	_pending_slot = slot
	_pending_mode = mode
	var s := SaveSlots.get_summary(slot)
	var detail := "%s · %s · %d coins · Season %d · %d runs" % [
		s.lawn_title, SaveSlots.format_progress(float(s.progress)), floori(float(s.coins)), int(s.season), int(s.runs)
	]
	if mode == "delete":
		_confirm_title.text = "Delete Slot %d?" % slot
		_confirm_body.text = "%s\n\nThis permanently removes the saved garden in Slot %d." % [detail, slot]
		_confirm_action_btn.text = "Delete Slot"
	else:
		_confirm_title.text = "Overwrite Slot %d?" % slot
		_confirm_body.text = "%s\n\nStarting a new game replaces the saved garden in Slot %d." % [detail, slot]
		_confirm_action_btn.text = "Start New"
	_confirm_modal.visible = true
	Gamepad.prepare_focus_tree(_confirm_modal)
	if Gamepad.using_gamepad():
		Gamepad.ensure_focus(_confirm_modal, _confirm_action_btn)


func _on_confirm_accepted() -> void:
	var slot := _pending_slot
	var mode := _pending_mode
	close_confirm()
	if slot < 1 or slot > SaveSlots.SLOT_COUNT:
		return
	Sfx.play("click", -14, 0.9)
	if mode == "delete":
		SaveSlots.delete_slot(slot)
		refresh()
	elif mode == "overwrite":
		SaveSlots.delete_slot(slot)
		play_slot_requested.emit(slot, true)


func _label(text: String, font: Font, size: int, color: Color, outline := 0) -> Label:
	var l := Label.new()
	l.text = text
	var s := LabelSettings.new()
	s.font = font
	s.font_size = size
	s.font_color = color
	if outline:
		for i in 3:
			s.add_stacked_shadow(i)
			s.set_stacked_shadow_color(i, Color(0.07, 0.08, 0.03, [0.34, 0.14, 0.07][i]))
			s.set_stacked_shadow_offset(i, Vector2(0, 2 + i))
			s.set_stacked_shadow_outline_size(i, [2, outline, outline * 2][i])
	l.label_settings = s
	return l


func _box(color: Color, radius: int, pad: Vector2, shadow := 0) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = color
	b.set_corner_radius_all(radius)
	b.corner_detail = 12
	b.content_margin_left = pad.x
	b.content_margin_right = pad.x
	b.content_margin_top = pad.y
	b.content_margin_bottom = pad.y
	if shadow:
		b.shadow_color = Color(0.05, 0.05, 0.02, 0.32)
		b.shadow_size = shadow
		b.shadow_offset = Vector2(0, shadow * 0.35)
	return b


func _pill_button(text: String, font: Font, size: int, bg: Color, fg: Color, hover_bg: Color, hover_fg: Color, radius: int) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_color_override("font_color", fg)
	b.add_theme_color_override("font_focus_color", fg)
	b.add_theme_color_override("font_hover_color", hover_fg)
	b.add_theme_color_override("font_pressed_color", hover_fg)
	b.add_theme_stylebox_override("normal", _box(bg, radius, Vector2(14, 6)))
	b.add_theme_stylebox_override("hover", _box(hover_bg, radius, Vector2(14, 6)))
	b.add_theme_stylebox_override("pressed", _box(hover_bg.darkened(0.10), radius, Vector2(14, 6)))
	return b
