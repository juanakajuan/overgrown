class_name BuddyPanel
extends PanelContainer

signal selected(index: int, mode: String)

var _rows: Array[HBoxContainer] = []
var _buttons: Array[Button] = []
var _hud: Hud


func setup(hud: Hud) -> void:
	_hud = hud
	add_theme_stylebox_override("panel", Ui.box(Ui.PAPER, Ui.R_PANEL, Vector2(24, 20), 28))
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 10)
	add_child(layout)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	layout.add_child(header)
	var title := Ui.label("Little friends", Ui.display, Ui.HEADING, Ui.INK)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var toggle := Button.new()
	toggle.text = "Hide controls"
	Ui.style_button(toggle, Ui.strong, Ui.SMALL, Ui.PAPER_DIM, Ui.INK)
	header.add_child(toggle)
	var col := VBoxContainer.new()
	toggle.pressed.connect(func() -> void:
		col.visible = not col.visible
		toggle.text = "Hide controls" if col.visible else "Show controls"
		set_deferred("size", Vector2(size.x, 0)))
	col.add_theme_constant_override("separation", 10)
	layout.add_child(col)
	var tip := Ui.label("Roam cuts nearby grass. Edges starts at the fence, then roams.", Ui.body, Ui.SMALL, Ui.INK_SOFT)
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(tip)
	for index in Game.buddy_modes.size():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		col.add_child(row)
		_rows.append(row)
		var number := Ui.label("Buddy %d" % (index + 1), Ui.strong, Ui.TEXT, Ui.INK)
		number.custom_minimum_size.x = 92
		row.add_child(number)
		for mode: String in Game.BUDDY_MODES:
			var button := Button.new()
			button.text = mode
			button.focus_mode = Control.FOCUS_NONE
			button.custom_minimum_size.y = 40
			button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			button.add_theme_font_override("font", Ui.strong)
			button.add_theme_font_size_override("font_size", Ui.TEXT)
			button.pressed.connect(_select.bind(index, mode))
			row.add_child(button)
			_buttons.append(button)
	col.add_child(Ui.label("Shared upgrades", Ui.strong, Ui.TEXT, Ui.INK))
	var parts := HBoxContainer.new()
	parts.add_theme_constant_override("separation", 10)
	parts.custom_minimum_size.y = 114
	col.add_child(parts)
	for id in Game.BUDDY_PARTS: parts.add_child(hud._card(id))


func _select(index: int, mode: String) -> void:
	if Game.buddy_modes[index] == mode: return
	selected.emit(index, mode)
	Sfx.play("click", -10)
	refresh()


func refresh() -> void:
	visible = Game.levels[&"buddy"] > 0
	for i in _rows.size():
		_rows[i].visible = i < Game.levels[&"buddy"]
		for j in Game.BUDDY_MODES.size():
			var button := _buttons[i * Game.BUDDY_MODES.size() + j]
			var chosen := Game.buddy_modes[i] == button.text
			Ui.style_choice(button, chosen)
