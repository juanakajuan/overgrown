class_name BuddyPanel
extends PanelContainer

signal selected(index: int, mode: String)
signal style_changed(index: int, paint_id: StringName, hat_id: StringName)

var _rows: Array[VBoxContainer] = []
var _buttons: Array[Button] = []
var _paint_buttons: Array[Button] = []
var _paint_swatches: Array[ColorRect] = []
var _hat_buttons: Array[Button] = []
var _hud: Hud


func setup(hud: Hud) -> void:
	_hud = hud
	add_theme_stylebox_override("panel", Ui.box(Ui.PAPER, Ui.R_PANEL, Vector2(20, 16), 28))
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 8)
	add_child(layout)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	layout.add_child(header)
	var title := Ui.label("Little friends", Ui.display, Ui.SUBHEAD, Ui.INK)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var toggle := Button.new()
	toggle.text = "Hide controls"
	Ui.style_button(toggle, Ui.strong, Ui.CAPTION, Ui.PAPER_DIM, Ui.INK, Ui.R_CONTROL, Vector2(12, 6))
	header.add_child(toggle)
	var col := VBoxContainer.new()
	toggle.pressed.connect(func() -> void:
		col.visible = not col.visible
		toggle.text = "Hide controls" if col.visible else "Show controls"
		set_deferred("size", Vector2(size.x, 0)))
	col.add_theme_constant_override("separation", 8)
	layout.add_child(col)
	var tip := Ui.label(BuddyRoles.MODE_SUMMARY, Ui.body, Ui.CAPTION, Ui.INK_SOFT)
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(tip)
	for index in Game.buddy_modes.size():
		var row := VBoxContainer.new()
		row.add_theme_constant_override("separation", 5)
		col.add_child(row)
		_rows.append(row)

		var top := HBoxContainer.new()
		top.add_theme_constant_override("separation", 6)
		row.add_child(top)
		var number := Ui.label("Buddy %d" % (index + 1), Ui.strong, Ui.SMALL, Ui.INK)
		number.custom_minimum_size.x = 68
		top.add_child(number)

		var swatch := ColorRect.new()
		swatch.custom_minimum_size = Vector2(16, 16)
		swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		top.add_child(swatch)
		_paint_swatches.append(swatch)

		var paint_btn := Button.new()
		paint_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		paint_btn.custom_minimum_size.y = 30
		Ui.style_button(paint_btn, Ui.strong, Ui.CAPTION, Ui.CARD, Ui.INK, Ui.R_TAG, Vector2(8, 4))
		paint_btn.pressed.connect(_cycle_paint.bind(index))
		top.add_child(paint_btn)
		_paint_buttons.append(paint_btn)

		var hat_btn := Button.new()
		hat_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hat_btn.custom_minimum_size.y = 30
		Ui.style_button(hat_btn, Ui.strong, Ui.CAPTION, Ui.CARD, Ui.INK, Ui.R_TAG, Vector2(8, 4))
		hat_btn.pressed.connect(_cycle_hat.bind(index))
		top.add_child(hat_btn)
		_hat_buttons.append(hat_btn)

		var modes_row := HBoxContainer.new()
		modes_row.add_theme_constant_override("separation", 5)
		row.add_child(modes_row)
		for mode: String in Game.BUDDY_MODES:
			var button := Button.new()
			button.text = mode
			button.focus_mode = Control.FOCUS_NONE
			button.custom_minimum_size.y = 32
			button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			button.add_theme_font_override("font", Ui.strong)
			button.add_theme_font_size_override("font_size", Ui.CAPTION)
			button.pressed.connect(_select.bind(index, mode))
			modes_row.add_child(button)
			_buttons.append(button)
	col.add_child(Ui.label("Shared upgrades", Ui.strong, Ui.SMALL, Ui.INK))
	var parts := HBoxContainer.new()
	parts.add_theme_constant_override("separation", 10)
	parts.custom_minimum_size.y = 104
	col.add_child(parts)
	for id in Game.BUDDY_PARTS: parts.add_child(hud._card(id))


func _select(index: int, mode: String) -> void:
	if Game.buddy_modes[index] == mode: return
	selected.emit(index, mode)
	Sfx.play("click", -10)
	refresh()


func _cycle_paint(index: int) -> void:
	var cur := Game.buddy_style(index)
	var next_p := BuddyRoles.next_paint(cur.get("paint", &"sky_blue"))
	style_changed.emit(index, next_p, cur.get("hat", &"none"))
	Sfx.play("click", -10, 1.08)
	refresh()


func _cycle_hat(index: int) -> void:
	var cur := Game.buddy_style(index)
	var next_h := BuddyRoles.next_hat(cur.get("hat", &"none"))
	style_changed.emit(index, cur.get("paint", &"sky_blue"), next_h)
	Sfx.play("click", -10, 1.14)
	refresh()


func mode_button(index: int, mode: String) -> Button:
	var j := Game.BUDDY_MODES.find(mode)
	if index < 0 or j < 0: return null
	return _buttons[index * Game.BUDDY_MODES.size() + j]


func refresh() -> void:
	visible = Game.levels[&"buddy"] > 0
	for i in _rows.size():
		_rows[i].visible = i < Game.levels[&"buddy"]
		var style := Game.buddy_style(i)
		var paint_id: StringName = style.get("paint", &"sky_blue")
		var hat_id: StringName = style.get("hat", &"none")
		var pinfo := BuddyRoles.resolve_paint(paint_id)
		_paint_swatches[i].color = pinfo.get("swatch", Color("9edbf2"))
		_paint_buttons[i].text = "Paint: %s" % BuddyRoles.paint_name(paint_id)
		_hat_buttons[i].text = "Hat: %s" % BuddyRoles.hat_name(hat_id)
		for j in Game.BUDDY_MODES.size():
			var button := _buttons[i * Game.BUDDY_MODES.size() + j]
			var chosen := Game.buddy_modes[i] == button.text
			Ui.style_choice(button, chosen, Ui.PAPER_DIM, Vector2(6, 4))
	set_deferred("size", Vector2(size.x, 0))
