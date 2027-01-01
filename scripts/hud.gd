class_name Hud
extends CanvasLayer
## All screen furniture. Warm paper, dark ink, one coral accent, same as the mower.

signal travel_pressed(target: String)
signal launch_pressed
signal buy_pressed(id: StringName)
signal reset_pressed
signal quit_pressed

const PAPER := Color("f6ecd6")
const PAPER_DIM := Color("e8dabd")
const INK := Color("2b3022")
const INK_SOFT := Color("6d6e56")
const CORAL := Color("e2592e")
const GOLD := Color("ffd069")
const LEAF := Color("5f8a2c")
const AQUA := Color("5be0c8")
const NIGHT := Color(0.10, 0.12, 0.07, 0.62)

var _display := FontVariation.new()
var _body := FontVariation.new()
var _strong := FontVariation.new()

var _root: Control
var _play: Control
var _intro: Control
var _travel := Button.new()
var _travel_alt := Button.new()
var _travel_target := ""
var _travel_alt_target := ""
var _shop: Control
var buddy_panel := BuddyPanel.new()
var _fade: ColorRect
var _coin_label: Label
var _coin_icon: Control
var _flow_label: Label
var _flow_bar: Bar
var _battery_bar: Bar
var _battery_icon: TextureRect
var _progress_bar: Bar
var _progress_label: Label
var _found_label: Label
var _fps_label: Label
var _settings_btn: Button
var _settings_menu: SettingsMenu
var _banner: PanelContainer
var _banner_title: Label
var _banner_line: Label
var _banner_reward: Label
var _banner_tween: Tween
var _hint: Control
var _route_hint: Label
var _hint_time := 0.0
var _hint_done := false
var _patch_pointer: PatchPointer
var _cards: Dictionary[StringName, Dictionary] = {}
var _summary: Label
var _next_price := INF
var _shown_coins := 0.0
var _time := 0.0


## A rounded meter that eases toward its value.
class Bar extends Control:
	var value := 0.0
	var color := Color.WHITE
	var track := Color(0.10, 0.12, 0.07, 0.55)
	var _shown := 0.0
	var _track_box := StyleBoxFlat.new()
	var _fill_box := StyleBoxFlat.new()

	func _process(dt: float) -> void:
		var next := lerpf(_shown, value, 1.0 - exp(-dt * 10.0))
		if absf(next - _shown) > 0.0005:
			_shown = next
			queue_redraw()

	func _draw() -> void:
		_track_box.set_corner_radius_all(int(size.y / 2))
		_track_box.bg_color = track
		draw_style_box(_track_box, Rect2(Vector2.ZERO, size))
		var w := (size.x - 6) * clampf(_shown, 0, 1)
		if w > size.y - 6:
			_fill_box.set_corner_radius_all(int((size.y - 6) / 2))
			_fill_box.bg_color = color
			draw_style_box(_fill_box, Rect2(3, 3, w, size.y - 6))


## The coin: drawn, so it stays crisp at any size.
class Coin extends Control:
	func _draw() -> void:
		var c := size / 2
		var r := size.x / 2
		draw_circle(c + Vector2(0, r * 0.10), r, Color("a8641c"), true, -1, true)
		draw_circle(c, r, Color("f0a834"), true, -1, true)
		draw_circle(c, r * 0.80, Color("ffd069"), true, -1, true)
		draw_arc(c, r * 0.66, PI * 1.05, PI * 1.6, 16, Color(1, 1, 1, 0.75), r * 0.12, true)
		var leaf := PackedVector2Array()
		for i in 17:
			var t := i / 16.0
			leaf.append(c + Vector2(sin(t * PI) * 0.26, 0.42 - t * 0.84).rotated(0.5) * r)
		for i in 17:
			var t := 1.0 - i / 16.0
			leaf.append(c + Vector2(-sin(t * PI) * 0.26, 0.42 - t * 0.84).rotated(0.5) * r)
		draw_colored_polygon(leaf.slice(0, 16) + leaf.slice(17, 33), Color("c07a20"))


## Points toward the nearest uncut patch when the lawn is almost spotless.
class PatchPointer extends Control:
	const MARGIN := 56.0
	var font: Font
	var _screen_pos := Vector2.ZERO
	var _in_front := true
	var _distance := 0.0
	var _on_screen := false
	var _time := 0.0
	var _badge_box := StyleBoxFlat.new()

	func _init() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		visible = false
		_badge_box.bg_color = PAPER
		_badge_box.set_corner_radius_all(17)
		_badge_box.set_border_width_all(2)
		_badge_box.border_color = CORAL
		_badge_box.shadow_color = Color(0.05, 0.05, 0.02, 0.28)
		_badge_box.shadow_size = 8
		_badge_box.shadow_offset = Vector2(0, 3)

	func update_guide(active: bool, screen_pos: Vector2, in_front: bool, distance_m: float) -> void:
		if not active:
			visible = false
			return
		var vp := get_viewport_rect().size
		_screen_pos = screen_pos
		_in_front = in_front
		_distance = distance_m
		_on_screen = in_front and screen_pos.x >= MARGIN and screen_pos.x <= vp.x - MARGIN and screen_pos.y >= MARGIN and screen_pos.y <= vp.y - MARGIN
		if _on_screen and distance_m < 1.0:
			visible = false
			return
		visible = true
		queue_redraw()

	func _process(dt: float) -> void:
		if not visible: return
		_time += dt
		queue_redraw()

	func _draw() -> void:
		var pulse := 0.5 + 0.5 * sin(_time * 4.2)
		if _on_screen:
			var p := _screen_pos + Vector2(0, -18.0 - pulse * 5.0)
			draw_arc(p, 14.0 + pulse * 3.0, 0.0, TAU, 28, Color(GOLD, 0.45 + 0.35 * pulse), 2.5, true)
			draw_arc(p, 8.5, 0.0, TAU, 24, Color(CORAL, 0.9), 2.5, true)
			var chev := PackedVector2Array([p + Vector2(-6, 13), p + Vector2(0, 20), p + Vector2(6, 13)])
			draw_polyline(chev, CORAL, 2.5, true)
			return
		var vp := get_viewport_rect().size
		var center := vp * 0.5
		var target := _screen_pos if _in_front else center - (_screen_pos - center)
		var dir := target - center
		dir = dir.normalized() if dir.length_squared() > 0.001 else Vector2.DOWN
		var half := vp * 0.5 - Vector2(MARGIN, MARGIN)
		var sx := half.x / absf(dir.x) if absf(dir.x) > 0.0001 else INF
		var sy := half.y / absf(dir.y) if absf(dir.y) > 0.0001 else INF
		var pos := center + dir * minf(sx, sy)
		var badge := Vector2(68, 34)
		draw_style_box(_badge_box, Rect2(pos - badge * 0.5, badge))
		var tip := pos + Vector2(dir.x * (badge.x * 0.5 + 14.0), dir.y * (badge.y * 0.5 + 14.0))
		var perp := Vector2(-dir.y, dir.x)
		draw_colored_polygon(PackedVector2Array([tip, tip - dir * 11.0 + perp * 7.0, tip - dir * 11.0 - perp * 7.0]), CORAL)
		if font:
			var text := "%d m" % maxi(1, roundi(_distance))
			var ts := font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, 16)
			draw_string(font, pos + Vector2(-ts.x * 0.5, ts.y * 0.32), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, INK)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_display.base_font = load("res://assets/fonts/Fraunces.ttf")
	_display.variation_opentype = _axes({wght = 620, SOFT = 100, opsz = 72, WONK = 0})
	_body.base_font = load("res://assets/fonts/Figtree.ttf")
	_body.variation_opentype = _axes({wght = 500})
	_strong.base_font = load("res://assets/fonts/Figtree.ttf")
	_strong.variation_opentype = _axes({wght = 720})
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_build_play()
	_build_intro()
	_build_shop()
	_build_banner()
	_fps_label = _label("", _strong, 17, PAPER, 6)
	_fps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_fps_label.visible = bool(Settings.get_value(&"show_fps"))
	_pin(_fps_label, _root, Vector2(1, 0), Vector2(-274, 14), Vector2(124, 24))
	_build_settings_button()
	_settings_menu = SettingsMenu.new()
	_root.add_child(_settings_menu)
	_settings_menu.setup(_display, _body, _strong)
	_settings_menu.closed.connect(_on_settings_closed)
	_settings_menu.quit_pressed.connect(quit_pressed.emit)
	Settings.changed.connect(_on_setting_changed)
	_fade = ColorRect.new()
	_fade.color = Color(0.05, 0.045, 0.03)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_fade)
	create_tween().tween_property(_fade, "modulate:a", 0.0, 1.6).from(1.0).set_delay(0.35)


# ---------------------------------------------------------------- pieces

func _axes(axes: Dictionary) -> Dictionary:
	var out := {}
	for k: String in axes: out[TextServerManager.get_primary_interface().name_to_tag(k)] = axes[k]
	return out


func _label(text: String, font: Font, size: int, color: Color, outline := 0) -> Label:
	var l := Label.new()
	l.text = text
	var s := LabelSettings.new()
	s.font = font
	s.font_size = size
	s.font_color = color
	if outline:
		# stacked shadows: one tight for contrast, soft ones for glow-free depth
		for i in 3:
			s.add_stacked_shadow(i)
			s.set_stacked_shadow_color(i, Color(0.07, 0.08, 0.03, [0.34, 0.14, 0.07][i]))
			s.set_stacked_shadow_offset(i, Vector2(0, 2 + i))
			s.set_stacked_shadow_outline_size(i, [2, outline, outline * 2][i])
	l.label_settings = s
	return l


func _icon(name_: String, size: float, color: Color) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load("res://assets/icons/%s.svg" % name_)
	t.custom_minimum_size = Vector2(size, size)
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.modulate = color
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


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
		b.shadow_color = Color(0.05, 0.05, 0.02, 0.30)
		b.shadow_size = shadow
		b.shadow_offset = Vector2(0, shadow * 0.35)
	return b


func _group() -> Control:
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(c)
	return c


func _pin(c: Control, parent: Control, anchor: Vector2, offset: Vector2, size: Vector2) -> void:
	parent.add_child(c)
	c.anchor_left = anchor.x
	c.anchor_right = anchor.x
	c.anchor_top = anchor.y
	c.anchor_bottom = anchor.y
	c.offset_left = offset.x
	c.offset_top = offset.y
	c.offset_right = offset.x + size.x
	c.offset_bottom = offset.y + size.y
	c.pivot_offset = size / 2


# ---------------------------------------------------------------- play screen

func _build_play() -> void:
	_play = _group()
	_coin_icon = Coin.new()
	_pin(_coin_icon, _play, Vector2.ZERO, Vector2(44, 38), Vector2(50, 50))
	_coin_label = _label("0", _display, 52, PAPER, 10)
	_pin(_coin_label, _play, Vector2.ZERO, Vector2(108, 28), Vector2(300, 70))
	_coin_label.pivot_offset = Vector2(0, 35)
	_flow_bar = Bar.new()
	_flow_bar.color = GOLD
	_pin(_flow_bar, _play, Vector2.ZERO, Vector2(46, 108), Vector2(170, 13))
	_flow_label = _label("", _strong, 20, GOLD, 8)
	_pin(_flow_label, _play, Vector2.ZERO, Vector2(228, 100), Vector2(120, 28))

	_progress_label = _label("Front lawn", _strong, 19, PAPER, 8)
	_progress_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pin(_progress_label, _play, Vector2(0.5, 0), Vector2(-200, 32), Vector2(400, 28))
	_progress_bar = Bar.new()
	_progress_bar.color = Color("a9cf4e")
	_pin(_progress_bar, _play, Vector2(0.5, 0), Vector2(-170, 66), Vector2(340, 14))

	_found_label = _label("", _strong, 21, PAPER, 8)
	_found_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_pin(_found_label, _play, Vector2(1, 0), Vector2(-344, 48), Vector2(300, 30))

	_battery_bar = Bar.new()
	_pin(_battery_bar, _play, Vector2(0.5, 1), Vector2(-150, -62), Vector2(330, 20))
	_battery_icon = _icon("lightning", 34, PAPER)
	_pin(_battery_icon, _play, Vector2(0.5, 1), Vector2(-192, -69), Vector2(34, 34))

	_hint = PanelContainer.new()
	_hint.add_theme_stylebox_override("panel", _box(NIGHT, 22, Vector2(26, 13)))
	_pin(_hint, _play, Vector2(0.5, 1), Vector2(-230, -150), Vector2(460, 50))
	var h := _label("WASD, or hold the mouse, to drive", _strong, 22, PAPER)
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_child(h)
	_route_hint = _label("", _strong, 21, GOLD, 5)
	_route_hint.add_theme_stylebox_override("normal", _box(NIGHT, 19, Vector2(14, 7)))
	_route_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pin(_route_hint, _play, Vector2(0.5, 1), Vector2(-160, -134), Vector2(320, 40))
	_patch_pointer = PatchPointer.new()
	_patch_pointer.font = _strong
	_play.add_child(_patch_pointer)
	_play.modulate.a = 0


func _build_intro() -> void:
	_intro = _group()
	var shade := TextureRect.new()
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(0.06, 0.06, 0.02, 0.62), Color(0.06, 0.06, 0.02, 0.0)])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_to = Vector2(1, 0)
	shade.texture = gt
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.anchor_right = 0.72
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_intro.add_child(shade)
	var title := _label("Overgrown", _display, 148, PAPER, 26)
	_pin(title, _intro, Vector2(0, 0.5), Vector2(96, -190), Vector2(900, 180))
	var sub := _label("Nobody has cut this grass in years.", _body, 27, PAPER, 10)
	_pin(sub, _intro, Vector2(0, 0.5), Vector2(104, 0), Vector2(700, 48))
	var go := _label("Press any key", _strong, 25, GOLD, 10)
	go.name = "Go"
	_pin(go, _intro, Vector2(0, 0.5), Vector2(104, 72), Vector2(500, 40))


func _build_banner() -> void:
	_banner = PanelContainer.new()
	_banner.add_theme_stylebox_override("panel", _box(PAPER, 26, Vector2(34, 20), 22))
	_pin(_banner, _root, Vector2(0.5, 1), Vector2(-310, -238), Vector2(620, 118))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	_banner.add_child(row)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(col)
	_banner_title = _label("", _display, 34, INK)
	_banner_line = _label("", _body, 20, INK_SOFT)
	_banner_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_banner_title)
	col.add_child(_banner_line)
	_banner_reward = _label("", _display, 42, CORAL)
	row.add_child(_banner_reward)
	_banner.modulate.a = 0
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE


func announce(title: String, line: String, reward: String) -> void:
	_banner_title.text = title
	_banner_line.text = line
	_banner_reward.text = reward
	_banner.scale = Vector2(0.85, 0.85)
	if _banner_tween: _banner_tween.kill()
	_banner_tween = create_tween()
	_banner_tween.tween_property(_banner, "modulate:a", 1.0, 0.18)
	_banner_tween.parallel().tween_property(_banner, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_banner_tween.tween_interval(3.4)
	_banner_tween.tween_property(_banner, "modulate:a", 0.0, 0.5)


func pop_coins(amount: float, at: Vector2) -> void:
	var l := _label("+%d" % maxi(1, roundi(amount)), _display, 27 + mini(int(amount / 4), 16), GOLD, 7)
	_play.add_child(l)
	l.position = at + Vector2(randf_range(-46, 30), -46)
	var t := create_tween()
	t.tween_property(l, "position:y", l.position.y - 62, 0.8).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(l, "modulate:a", 0.0, 0.35).set_delay(0.45)
	t.tween_callback(l.queue_free)
	_coin_label.scale = Vector2.ONE * 1.09
	_coin_icon.scale = Vector2.ONE * 1.16


func route_hint(message: String, dt: float) -> void:
	_hint_time -= dt
	if message != "":
		_route_hint.text = message
		_hint_time = 0.45
	_route_hint.visible = _hint_time > 0 and (not _hint.visible or _hint.modulate.a < 0.1)


func hint_done() -> void:
	if _hint_done: return
	_hint_done = true
	create_tween().tween_property(_hint, "modulate:a", 0.0, 0.8).set_delay(1.8)


func battery_dead() -> void:
	announce("Out of juice", "Someone carries you back to the dock. Probably.", "")


func fade(out: bool) -> void:
	var t := create_tween()
	t.tween_property(_fade, "modulate:a", 1.0 if out else 0.0, 0.45)
	await t.finished


# ---------------------------------------------------------------- shop

func _build_shop() -> void:
	_shop = _group()
	_shop.visible = false
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _box(PAPER, 34, Vector2(36, 30), 34))
	_shop.add_child(panel)
	panel.anchor_left = 1
	panel.anchor_right = 1
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -736
	panel.offset_right = -40
	panel.offset_top = -425
	panel.offset_bottom = 425
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 11)
	panel.add_child(col)
	var head := HBoxContainer.new()
	col.add_child(head)
	var title := _label("Charging", _display, 50, INK)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var coin := Coin.new()
	coin.custom_minimum_size = Vector2(38, 38)
	coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(coin)
	var money := _label("0", _display, 42, INK)
	money.name = "Money"
	head.add_child(money)
	head.add_theme_constant_override("separation", 12)
	_summary = _label("", _body, 20, INK_SOFT)
	col.add_child(_summary)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	col.add_child(grid)
	for id in Game.UPGRADES:
		if id not in Game.BUDDY_PARTS: grid.add_child(_card(id))
	_pin(buddy_panel, _shop, Vector2.ZERO, Vector2(48, 90), Vector2(668, 0))
	buddy_panel.setup(self)
	var go := Button.new()
	go.text = "Back to the grass"
	go.custom_minimum_size.y = 68
	go.add_theme_font_override("font", _display)
	go.add_theme_font_size_override("font_size", 29)
	for s: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]: go.add_theme_color_override(s, PAPER)
	go.add_theme_stylebox_override("normal", _box(CORAL, 24, Vector2(20, 10)))
	go.add_theme_stylebox_override("hover", _box(CORAL.lightened(0.10), 24, Vector2(20, 10)))
	go.add_theme_stylebox_override("pressed", _box(CORAL.darkened(0.12), 24, Vector2(20, 10)))
	go.focus_mode = Control.FOCUS_NONE
	go.pressed.connect(launch_pressed.emit)
	col.add_child(go)
	for btn in [_travel, _travel_alt]:
		btn.focus_mode = Control.FOCUS_NONE
		btn.add_theme_font_override("font", _display)
		btn.add_theme_font_size_override("font_size", 26)
		for style in ["normal", "hover", "pressed"]:
			btn.add_theme_stylebox_override(style, _box(LEAF.lightened(0.12) if style == "hover" else LEAF, 24, Vector2(24, 12)))
	_travel.pressed.connect(func() -> void: travel_pressed.emit(_travel_target))
	_travel_alt.pressed.connect(func() -> void: travel_pressed.emit(_travel_alt_target))
	_pin(_travel, _shop, Vector2(0, 1), Vector2(48, -154), Vector2(320, 62))
	_pin(_travel_alt, _shop, Vector2(0, 1), Vector2(48, -228), Vector2(320, 62))
	_travel_alt.visible = false
	var again := Button.new()
	again.text = "Start over"
	again.flat = true
	again.focus_mode = Control.FOCUS_NONE
	again.add_theme_font_override("font", _strong)
	again.add_theme_font_size_override("font_size", 17)
	again.add_theme_color_override("font_color", PAPER)
	again.add_theme_color_override("font_hover_color", GOLD)
	_pin(again, _shop, Vector2(0, 1), Vector2(36, -64), Vector2(180, 36))
	again.pressed.connect(func() -> void:
		if again.text == "Start over": again.text = "Erase everything?"
		else: reset_pressed.emit())


func _card(id: StringName) -> Button:
	var u := Game.UPGRADES[id]
	var b := Button.new()
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_EXPAND_FILL
	b.focus_mode = Control.FOCUS_NONE
	b.pivot_offset = Vector2(145, 80)
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for s: String in ["margin_left", "margin_right"]: m.add_theme_constant_override(s, 15)
	for s: String in ["margin_top", "margin_bottom"]: m.add_theme_constant_override(s, 7)
	b.add_child(m)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 2)
	m.add_child(col)
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("separation", 8)
	col.add_child(top)
	var icon := _icon(u.icon, 26, CORAL)
	top.add_child(icon)
	var name_label := _label(u.name, _strong, 19, INK)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(name_label)
	var badge := _label("T2", _strong, 13, INK)
	badge.add_theme_stylebox_override("normal", _box(GOLD, 8, Vector2(7, 2)))
	badge.visible = false
	top.add_child(badge)
	var desc := _label(u.desc, _body, 15, INK_SOFT)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(desc)
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(gap)
	var bottom := HBoxContainer.new()
	bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.add_theme_constant_override("separation", 7)
	col.add_child(bottom)
	var effect := _label("", _strong, 17, LEAF)
	effect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	effect.size_flags_vertical = Control.SIZE_SHRINK_END
	bottom.add_child(effect)
	var coin := Coin.new()
	coin.custom_minimum_size = Vector2(22, 22)
	coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.add_child(coin)
	var price := _label("", _display, 24, INK)
	bottom.add_child(price)
	b.pressed.connect(func() -> void:
		buy_pressed.emit(id)
		b.scale = Vector2.ONE * 0.95
		create_tween().tween_property(b, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		refresh_shop())
	b.mouse_entered.connect(func() -> void: Sfx.play("click", -20, 1.3))
	_cards[id] = {button = b, effect = effect, price = price, coin = coin, icon = icon, content = m, badge = badge}
	return b


func refresh_shop() -> void:
	buddy_panel.refresh()
	_next_price = INF
	for id in _cards:
		var c := _cards[id]
		var b: Button = c.button
		var unlocked := Game.is_unlocked(id)
		b.visible = unlocked
		if not unlocked: continue
		var can := Game.can_buy(id)
		if not Game.maxed(id) and Game.cost(id) > Game.coins:
			_next_price = minf(_next_price, Game.cost(id))
		(c.effect as Label).text = Game.effect_text(id)
		(c.price as Label).text = "Max" if Game.maxed(id) else str(Game.cost(id))
		(c.coin as Control).visible = not Game.maxed(id)
		var tier := Game.next_tier(id)
		var badge_lbl := c.badge as Label
		badge_lbl.visible = tier >= 2
		if tier >= 3:
			badge_lbl.text = "T3"
			badge_lbl.add_theme_stylebox_override("normal", _box(AQUA, 8, Vector2(7, 2)))
		elif tier == 2:
			badge_lbl.text = "T2"
			badge_lbl.add_theme_stylebox_override("normal", _box(GOLD, 8, Vector2(7, 2)))
		(c.content as Control).modulate.a = 1.0 if can else 0.52
		var normal := _box(Color("fffaf0") if can else PAPER_DIM, 20, Vector2.ZERO, 7 if can else 0)
		var hover := normal.duplicate() as StyleBoxFlat
		if can:
			hover.set_border_width_all(3)
			hover.border_color = CORAL
		b.add_theme_stylebox_override("normal", normal)
		b.add_theme_stylebox_override("hover", hover)
		b.add_theme_stylebox_override("pressed", hover)
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if can else Control.CURSOR_ARROW


func show_intro(returning: bool) -> void:
	if returning: (_intro.get_node("Go") as Label).text = "Press any key to continue"


func _build_settings_button() -> void:
	_settings_btn = Button.new()
	_settings_btn.text = "Settings"
	_settings_btn.focus_mode = Control.FOCUS_NONE
	_settings_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_settings_btn.add_theme_font_override("font", _strong)
	_settings_btn.add_theme_font_size_override("font_size", 15)
	for s: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		_settings_btn.add_theme_color_override(s, PAPER)
	_settings_btn.add_theme_stylebox_override("normal", _box(NIGHT, 16, Vector2(14, 4)))
	_settings_btn.add_theme_stylebox_override("hover", _box(CORAL, 16, Vector2(14, 4)))
	_settings_btn.add_theme_stylebox_override("pressed", _box(CORAL.darkened(0.12), 16, Vector2(14, 4)))
	_pin(_settings_btn, _root, Vector2(1, 0), Vector2(-140, 10), Vector2(116, 32))
	_settings_btn.pressed.connect(func() -> void:
		Sfx.play("click", -18, 1.15)
		toggle_settings())


func is_settings_open() -> bool:
	return _settings_menu != null and _settings_menu.visible


func open_settings() -> void:
	if is_settings_open(): return
	get_tree().paused = true
	_settings_menu.open()


func close_settings() -> void:
	if not is_settings_open(): return
	_settings_menu.close()


func toggle_settings() -> void:
	if is_settings_open(): close_settings()
	else: open_settings()


func _on_settings_closed() -> void:
	get_tree().paused = false


func _on_setting_changed(key: StringName, value: Variant) -> void:
	if key == &"show_fps":
		_fps_label.visible = bool(value)


func show_play(first: bool) -> void:
	create_tween().tween_property(_intro, "modulate:a", 0.0, 0.6)
	_shop.visible = false
	_hint.visible = first and not _hint_done
	create_tween().tween_property(_play, "modulate:a", 1.0, 0.8).set_delay(0.5)


func show_shop(trip: Dictionary, progress: float) -> void:
	_play.modulate.a = 0
	_banner.modulate.a = 0
	_shop.visible = true
	var dests: Array[String] = []
	var order: Array[String] = []
	match Game.lawn_id:
		"front": order = ["orchard", "pond"]
		"orchard": order = ["front", "pond"]
		_: order = ["orchard", "front"]
	for id in order:
		var ok := Game.is_lawn_unlocked(id) or (progress >= Game.GOAL and ((Game.lawn_id == "front" and id == "orchard") or (Game.lawn_id == "orchard" and id == "pond")))
		if ok: dests.append(id)
	_travel.visible = dests.size() >= 1
	if _travel.visible:
		_travel_target = dests[0]
		_travel.text = "Visit %s" % ("the front lawn" if dests[0] == "front" else ("the Orchard" if dests[0] == "orchard" else "The Pond"))
	_travel_alt.visible = dests.size() >= 2
	if _travel_alt.visible:
		_travel_alt_target = dests[1]
		_travel_alt.text = "Visit %s" % ("the front lawn" if dests[1] == "front" else ("the Orchard" if dests[1] == "orchard" else "The Pond"))
	_summary.text = "That trip: %d coins, %.1f%% of the lawn, best flow ×%.1f" % [roundi(trip.coins), (progress - trip.start) * 100, 1.0 + trip.flow]
	refresh_shop()


func set_patch_guide(active: bool, screen_pos: Vector2, in_front: bool, distance_m: float) -> void:
	if _patch_pointer:
		_patch_pointer.update_guide(active, screen_pos, in_front, distance_m)


func is_patch_guide_visible() -> bool:
	return _patch_pointer != null and _patch_pointer.visible


func tick(dt: float, coins: float, battery: float, flow: float, progress: float) -> void:
	_time += dt
	_shown_coins = lerpf(_shown_coins, coins, 1.0 - exp(-dt * 12))
	if absf(_shown_coins - coins) < 0.6: _shown_coins = coins
	if _shop.visible and coins >= _next_price: refresh_shop()
	_coin_label.text = str(floori(_shown_coins))
	(_shop.find_child("Money", true, false) as Label).text = str(floori(_shown_coins))
	_coin_label.scale = _coin_label.scale.lerp(Vector2.ONE, dt * 9)
	_coin_icon.scale = _coin_icon.scale.lerp(Vector2.ONE, dt * 9)
	_flow_bar.value = flow / Game.max_flow()
	_flow_bar.modulate.a = lerpf(_flow_bar.modulate.a, 1.0 if flow > 0.02 else 0.0, dt * 6)
	_flow_label.modulate.a = _flow_bar.modulate.a
	_flow_label.text = "Flow ×%.1f" % (1.0 + flow)
	_battery_bar.value = battery
	var low := battery < 0.25
	_battery_bar.color = CORAL if low else PAPER
	_battery_icon.modulate = CORAL if low and fmod(_time, 0.5) < 0.25 else PAPER
	_progress_bar.value = progress
	var title := Game.lawn_title(Game.lawn_id)
	if progress >= 1.0:
		_progress_label.text = title + "  100%"
	elif progress >= 0.95:
		_progress_label.text = title + "  %.1f%%" % (floorf(progress * 1000.0) / 10.0)
	else:
		_progress_label.text = title + "  %d%%" % floori(progress * 100)
	var count := 0
	for t in Garden.treasures():
		if t.id in Game.found: count += 1
	_found_label.text = "Lost things  %d / %d" % [count, Garden.treasures().size()]
	_fps_label.text = "%d FPS" % Engine.get_frames_per_second()
	(_intro.get_node("Go") as Label).modulate.a = 0.65 + 0.35 * sin(_time * 2.6)
