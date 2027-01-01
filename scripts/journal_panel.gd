class_name JournalPanel
extends Control
## Tabbed Garden Journal modal styled in Overgrown's paper, ink, and coral palette.

signal closed
signal claim_pressed(reward_id: StringName)

var _display: Font
var _body: Font
var _strong: Font
var _active_tab := &"treasures"
var _tab_buttons: Dictionary[StringName, Button] = {}
var _overall_label: Label
var _overall_bar: ProgressBar
var _content_box: VBoxContainer
var _claim_buttons: Dictionary[StringName, Button] = {}
var _tab_lb: Label
var _tab_rb: Label
var _footer_tip: Label
var _card: PanelContainer


## Circular colored emblem for discovered entries, or a dark silhouette for locked ones.
class EntryBadge extends Control:
	var discovered := false
	var tint := Color.WHITE
	var glyph := "?"
	var font: Font

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.46
		if discovered:
			draw_circle(c + Vector2(0, 2), r, Color(0.10, 0.12, 0.07, 0.18), true, -1, true)
			draw_circle(c, r, tint, true, -1, true)
			draw_arc(c, r - 2.0, 0.0, TAU, 28, Color(1, 1, 1, 0.55), 2.0, true)
			draw_circle(c - Vector2(r * 0.28, r * 0.28), r * 0.22, Color(1, 1, 1, 0.35), true, -1, true)
		else:
			draw_circle(c, r, Color("cfc2a8"), true, -1, true)
			draw_circle(c, r * 0.78, Color("5a5c4a"), true, -1, true)
			if font:
				var ts := font.get_string_size(glyph, HORIZONTAL_ALIGNMENT_CENTER, -1, 20)
				draw_string(font, c + Vector2(-ts.x * 0.5, ts.y * 0.34), glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Hud.PAPER_DIM)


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
	get_viewport().size_changed.connect(func() -> void: apply_layout(get_viewport_rect().size))


func apply_layout(vp: Vector2) -> void:
	if _card == null: return
	var w := clampf(vp.x - 56.0, 620.0, 930.0)
	var h := clampf(vp.y - 48.0, 480.0, 700.0)
	_card.offset_left = -w * 0.5
	_card.offset_right = w * 0.5
	_card.offset_top = -h * 0.5
	_card.offset_bottom = h * 0.5


func card_rect() -> Rect2:
	return _card.get_global_rect() if _card else Rect2()


func open(tab := &"") -> void:
	if tab != &"":
		_active_tab = tab
	Game.journal.mark_seen()
	visible = true
	_refresh_prompts(Gamepad.using_gamepad())
	refresh()
	if Gamepad.using_gamepad():
		Gamepad.ensure_focus(self)


func close() -> void:
	if not visible: return
	visible = false
	closed.emit()


func select_tab(tab_id: StringName) -> void:
	_active_tab = tab_id
	refresh()


func cycle_tab(step: int) -> void:
	var idx := 0
	for i in Journal.CATEGORIES.size():
		if Journal.CATEGORIES[i].id == _active_tab:
			idx = i
			break
	var next_id: StringName = Journal.CATEGORIES[(idx + step + Journal.CATEGORIES.size()) % Journal.CATEGORIES.size()].id
	Sfx.play("click", -18, 1.15)
	select_tab(next_id)
	if visible and Gamepad.using_gamepad():
		Gamepad.ensure_focus(self)


func _refresh_prompts(_gp: bool) -> void:
	var gp := Gamepad.using_gamepad()
	if _tab_lb: _tab_lb.visible = gp
	if _tab_rb: _tab_rb.visible = gp
	if _footer_tip: _footer_tip.text = Gamepad.journal_footer_text()


func get_active_tab() -> StringName:
	return _active_tab


func get_claim_button(reward_id: StringName) -> Button:
	return _claim_buttons.get(reward_id, null)


func _unhandled_input(event: InputEvent) -> void:
	if not visible: return
	if event is InputEventKey and event.is_pressed() and not event.is_echo():
		if event.physical_keycode in [KEY_ESCAPE, KEY_J]:
			close()
			get_viewport().set_input_as_handled()
		return
	if event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_X:
		close()
		get_viewport().set_input_as_handled()
		return
	if Gamepad.handle_ui_button(event, self, close, cycle_tab):
		get_viewport().set_input_as_handled()


func _build() -> void:
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.06, 0.06, 0.02, 0.58)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)

	var card := PanelContainer.new()
	_card = card
	card.add_theme_stylebox_override("panel", _box(Hud.PAPER, 32, Vector2(30, 22), 32))
	add_child(card)
	card.anchor_left = 0.5
	card.anchor_right = 0.5
	card.anchor_top = 0.5
	card.anchor_bottom = 0.5
	apply_layout(get_viewport_rect().size)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	card.add_child(col)

	# Header
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 14)
	col.add_child(header)
	var title_col := VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_col.add_theme_constant_override("separation", 4)
	header.add_child(title_col)
	title_col.add_child(_label("Garden Journal", _display, 42, Hud.INK))

	var prog_row := HBoxContainer.new()
	prog_row.add_theme_constant_override("separation", 12)
	title_col.add_child(prog_row)
	_overall_label = _label("", _strong, 16, Hud.LEAF)
	prog_row.add_child(_overall_label)
	_overall_bar = _progress_bar(240, 12, Hud.LEAF)
	_overall_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	prog_row.add_child(_overall_bar)

	var close_btn := _pill_button("×", _strong, 26, Hud.PAPER_DIM, Hud.INK, Hud.CORAL, Hud.PAPER, 21)
	close_btn.custom_minimum_size = Vector2(42, 42)
	close_btn.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	close_btn.pressed.connect(close)
	header.add_child(close_btn)

	# Category tabs
	var tab_bar := HBoxContainer.new()
	tab_bar.add_theme_constant_override("separation", 10)
	col.add_child(tab_bar)
	_tab_lb = Gamepad.make_bumper_badge("LB", _strong)
	tab_bar.add_child(_tab_lb)
	for cat in Journal.CATEGORIES:
		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size.y = 42
		btn.focus_mode = Control.FOCUS_NONE
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.add_theme_font_override("font", _strong)
		btn.add_theme_font_size_override("font_size", 17)
		var cat_id: StringName = cat.id
		btn.pressed.connect(func() -> void:
			Sfx.play("click", -18, 1.15)
			select_tab(cat_id))
		tab_bar.add_child(btn)
		_tab_buttons[cat_id] = btn
	_tab_rb = Gamepad.make_bumper_badge("RB", _strong)
	tab_bar.add_child(_tab_rb)

	# Scrollable content
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)

	_content_box = VBoxContainer.new()
	_content_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_box.add_theme_constant_override("separation", 12)
	scroll.add_child(_content_box)

	# Footer
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 12)
	col.add_child(footer)
	var tip := _label(Gamepad.journal_footer_text(), _body, 15, Hud.INK_SOFT)
	tip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	footer.add_child(tip)
	_footer_tip = tip
	var done_btn := _pill_button("Close", _display, 21, Hud.CORAL, Hud.PAPER, Hud.CORAL.lightened(0.10), Hud.PAPER, 18)
	done_btn.custom_minimum_size = Vector2(138, 44)
	done_btn.pressed.connect(func() -> void:
		Sfx.play("click", -16, 1.1)
		close())
	footer.add_child(done_btn)


func refresh() -> void:
	if _content_box == null: return
	var tot := Game.journal.total_progress()
	var pct := roundi(100.0 * float(tot.x) / float(maxi(1, tot.y)))
	var claimable := Game.journal.claimable_count()
	var suffix := ("  ·  %d reward%s ready!" % [claimable, "" if claimable == 1 else "s"]) if claimable > 0 else ""
	_overall_label.text = "%d / %d discovered (%d%%)%s" % [tot.x, tot.y, pct, suffix]
	_overall_bar.max_value = float(maxi(1, tot.y))
	_overall_bar.value = float(tot.x)

	for cat in Journal.CATEGORIES:
		var id: StringName = cat.id
		var btn: Button = _tab_buttons[id]
		var cp := Game.journal.category_progress(id)
		var cat_ready := false
		for reward in Game.journal.rewards_for_category(id):
			if Game.journal.can_claim(reward.id):
				cat_ready = true
				break
		btn.text = "%s  %d/%d%s" % [cat.label, cp.x, cp.y, "  ★" if cat_ready else ""]
		var active := id == _active_tab
		var bg := Hud.CORAL if active else (Hud.GOLD.lightened(0.22) if cat_ready else Hud.PAPER_DIM)
		var fg := Hud.PAPER if active else Hud.INK
		var hover_bg := bg.lightened(0.08) if active else bg.darkened(0.06)
		btn.add_theme_stylebox_override("normal", _box(bg, 18, Vector2(12, 8)))
		btn.add_theme_stylebox_override("hover", _box(hover_bg, 18, Vector2(12, 8)))
		btn.add_theme_stylebox_override("pressed", _box(bg.darkened(0.10), 18, Vector2(12, 8)))
		for s: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			btn.add_theme_color_override(s, fg)

	for child in _content_box.get_children():
		child.queue_free()
	_claim_buttons.clear()

	# Completion Rewards section for this tab
	var rewards := Game.journal.rewards_for_category(_active_tab)
	if not rewards.is_empty():
		_content_box.add_child(_label("Completion Rewards", _strong, 17, Hud.INK))
		for reward in rewards:
			_content_box.add_child(_build_reward_row(reward))

	# Entries Grid
	var entries := Game.journal.entries_for_category(_active_tab)
	_content_box.add_child(_label("Discoveries", _strong, 17, Hud.INK))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	_content_box.add_child(grid)
	for entry in entries:
		grid.add_child(_build_entry_card(entry))
	Gamepad.prepare_focus_tree(self)
	if visible and Gamepad.using_gamepad():
		Gamepad.ensure_focus(self)


func _build_reward_row(reward: Dictionary) -> Control:
	var id: StringName = reward.id
	var prog := Game.journal.reward_progress(id)
	var claimed := Game.journal.is_claimed(id)
	var ready := Game.journal.can_claim(id)

	var panel := PanelContainer.new()
	var bg := Color("fff8e1") if ready else (Color("f0f5e6") if claimed else Color("fffaf0"))
	var box := _box(bg, 18, Vector2(18, 12))
	if ready:
		box.set_border_width_all(2)
		box.border_color = Hud.GOLD.darkened(0.15)
	panel.add_theme_stylebox_override("panel", box)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	panel.add_child(row)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 4)
	row.add_child(info)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	info.add_child(top)
	top.add_child(_label(reward.name, _strong, 18, Hud.INK))
	var prize_parts: Array[String] = []
	if int(reward.coins) > 0: prize_parts.append("+%d coins" % int(reward.coins))
	if int(reward.seeds) > 0: prize_parts.append("+%d %s" % [int(reward.seeds), "seed" if int(reward.seeds) == 1 else "seeds"])
	var prize := _label("  ·  ".join(prize_parts), _strong, 14, Hud.CORAL if ready else Hud.LEAF)
	prize.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(prize)

	var desc_row := HBoxContainer.new()
	desc_row.add_theme_constant_override("separation", 12)
	info.add_child(desc_row)
	var desc := _label(reward.desc, _body, 14, Hud.INK_SOFT)
	desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	desc_row.add_child(desc)
	var bar := _progress_bar(140, 10, Hud.GOLD.darkened(0.12) if ready else Hud.LEAF)
	bar.max_value = float(maxi(1, prog.y))
	bar.value = float(prog.x)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	desc_row.add_child(bar)

	if ready:
		var btn := _pill_button("Claim", _strong, 17, Hud.CORAL, Hud.PAPER, Hud.CORAL.lightened(0.10), Hud.PAPER, 16)
		btn.custom_minimum_size = Vector2(114, 40)
		btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		btn.pressed.connect(func() -> void:
			claim_pressed.emit(id)
			refresh())
		row.add_child(btn)
		_claim_buttons[id] = btn
	elif claimed:
		var tag := _label("Claimed", _strong, 15, Hud.PAPER)
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tag.custom_minimum_size = Vector2(114, 34)
		tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tag.add_theme_stylebox_override("normal", _box(Hud.LEAF, 15, Vector2(12, 6)))
		row.add_child(tag)
	else:
		var tag := _label("%d / %d" % [prog.x, prog.y], _strong, 15, Hud.INK_SOFT)
		tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tag.custom_minimum_size = Vector2(114, 34)
		tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tag.add_theme_stylebox_override("normal", _box(Hud.PAPER_DIM, 15, Vector2(12, 6)))
		row.add_child(tag)

	return panel


func _build_entry_card(entry: Dictionary) -> Control:
	var disc := Game.journal.is_discovered(entry.id)
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", _box(Color("fffaf0") if disc else Hud.PAPER_DIM, 18, Vector2(16, 12)))

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	panel.add_child(row)

	var badge := EntryBadge.new()
	badge.custom_minimum_size = Vector2(44, 44)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge.discovered = disc
	badge.tint = entry.get("color", Hud.LEAF)
	badge.font = _strong
	row.add_child(badge)

	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 3)
	row.add_child(col)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	col.add_child(head)

	var name_lbl := _label(entry.name if disc else "???", _strong, 17, Hud.INK if disc else Hud.INK_SOFT)
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(name_lbl)

	var lawn_tag := _lawn_tag_text(str(entry.lawn))
	var tag_bg := _lawn_tag_color(str(entry.lawn), disc)
	var tag := _label(lawn_tag, _strong, 12, Hud.INK if disc else Hud.INK_SOFT)
	tag.add_theme_stylebox_override("normal", _box(tag_bg, 9, Vector2(8, 2)))
	head.add_child(tag)

	var line := _label(entry.desc if disc else entry.hint, _body, 14, Hud.INK_SOFT)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(line)

	return panel


func _lawn_tag_text(lawn_id: String) -> String:
	match lawn_id:
		"front": return "Front Lawn"
		"orchard": return "Orchard"
		"pond": return "The Pond"
		_: return "Season"


func _lawn_tag_color(lawn_id: String, disc: bool) -> Color:
	if not disc: return Color("dcd0b4")
	match lawn_id:
		"front": return Color("e2f0cb")
		"orchard": return Color("ffe8b8")
		"pond": return Color("ccf2ed")
		_: return Color("f4d9ce")


func _progress_bar(width: float, height: float, fill: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(width, height)
	bar.add_theme_stylebox_override("background", _box(Hud.PAPER_DIM, int(height * 0.5), Vector2.ZERO))
	bar.add_theme_stylebox_override("fill", _box(fill, int(height * 0.5), Vector2.ZERO))
	return bar


func _label(text: String, font: Font, size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	var s := LabelSettings.new()
	s.font = font
	s.font_size = size
	s.font_color = color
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
		b.shadow_color = Color(0.05, 0.05, 0.02, 0.34)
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
