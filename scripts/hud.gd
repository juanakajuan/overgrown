class_name Hud
extends CanvasLayer
## All screen furniture. Warm paper, dark ink, one coral accent, same as the mower.

signal travel_pressed(target: String)
signal launch_pressed
signal grass_finder_pressed
signal buy_pressed(id: StringName)
signal perk_buy_pressed(id: StringName)
signal cosmetic_selected(slot: StringName, id: StringName)
signal next_season_pressed
signal contract_selected(index: int)
signal contracts_rotated
signal journal_claim_pressed(reward_id: StringName)
signal reset_pressed
signal title_pressed
signal play_slot_requested(slot: int, is_new: bool)
signal zen_requested
signal quit_pressed
signal photo_mode_pressed
signal timelapse_pressed

const SHADOW_ROOM := 9
const DESTINATIONS := {"front": "Front Lawn", "orchard": "Orchard", "pond": "The Pond", "greenhouse": "Greenhouse", "vineyard": "Vineyard", "estate": "Grand Estate"}
const SHORT_DESTINATIONS := {"front": "Front Lawn", "orchard": "Orchard", "pond": "The Pond", "greenhouse": "Greenhouse", "vineyard": "Vineyard", "estate": "Grand Estate"}


var _root: Control
var _play: Control
var _intro: Control
var _travel := Button.new()
var _travel_alt := Button.new()
var _travel_third := Button.new()
var _travel_fourth := Button.new()
var _travel_fifth := Button.new()
var _travel_buttons: Array[Button] = []
var _travel_targets: Array[String] = []
var _travel_grid: GridContainer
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
var title_screen: TitleScreen
var _journal_btn: Button
var _journal_badge: Label
var _journal_panel: JournalPanel
var _achievement_toast: Achievements.ToastOverlay
var _banner: PanelContainer
var _banner_title: Label
var _banner_line: Label
var _banner_reward: Label
var _banner_timelapse_btn: Button
var _banner_tween: Tween
var _dock_timelapse_btn := Button.new()
var _play_tween: Tween
var _hint: Control
var _hint_label: Label
var _play_prompts: Label
var _shop_prompts: Label
var _shop_lb: Label
var _shop_rb: Label
var _intro_returning := false
var _route_hint: Label
var _hint_time := 0.0
var _hint_done := false
var _onboarding_id: StringName = &""
var _onboarding_docked := false
var _onboarding_tween: Tween
var _finder_btn: Button
var _finder_active := false
var _finder_highlight := false
var _finder_distance := 0.0
var _top_right_stack: VBoxContainer
var _weather_pill: Control
var _patch_pointer: PatchPointer
var _shop_panel: PanelContainer
var _shop_col: VBoxContainer
var _shop_title: Label
var _shop_money: Label
var _shop_go_btn: Button
var _upgrades_view: Control
var _cards: Dictionary[StringName, Dictionary] = {}
var _summary: Label
var _season_badge: PanelContainer
var _season_label: Label
var _shop_tabs: HBoxContainer
var _tab_upgrades: Button
var _tab_contracts: Button
var _tab_style: Button
var _tab_perks: Button
var _shop_tab := "upgrades"
var _upgrades_grid: GridContainer
var _contracts_ui: Dictionary = {}
var _contract_hud: Dictionary = {}
var _last_progress := 0.0
var _style_ui: Dictionary = {}
var _perks_box: VBoxContainer
var _perks_summary: Label
var _perk_cards: Dictionary[StringName, Dictionary] = {}
var _prestige_btn := Button.new()
var _prompt: Control
var _prompt_title: Label
var _prompt_body: Label
var _prompt_cancel: Button
var _prompt_confirm: Button
var _prompt_action: Callable
var _next_price := INF
var _shown_coins := 0.0
var _time := 0.0
var _compact := false
var _card_height := 112.0
var _zen_mode := false
var _zen_title := ""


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


## Points toward the nearest uncut patch (passive 90%+ guide or active colorblind-safe Grass Finder pulse).
class PatchPointer extends Control:
	const MARGIN := 64.0
	const TOP_MARGIN := 136.0
	const BOTTOM_MARGIN := 96.0
	var font: Font
	var finder_mode := false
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
		_badge_box.bg_color = Ui.PAPER
		_badge_box.set_corner_radius_all(17)
		_badge_box.set_border_width_all(2)
		_badge_box.border_color = Ui.CORAL
		_badge_box.shadow_color = Color(0.05, 0.05, 0.02, 0.28)
		_badge_box.shadow_size = 8
		_badge_box.shadow_offset = Vector2(0, 3)

	func update_guide(active: bool, screen_pos: Vector2, in_front: bool, distance_m: float, is_finder := false) -> void:
		if not active:
			visible = false
			finder_mode = false
			return
		finder_mode = is_finder
		var vp := get_viewport_rect().size
		_screen_pos = screen_pos
		_in_front = in_front
		_distance = distance_m
		_on_screen = in_front and screen_pos.x >= MARGIN and screen_pos.x <= vp.x - MARGIN and screen_pos.y >= TOP_MARGIN and screen_pos.y <= vp.y - BOTTOM_MARGIN
		if _on_screen and not finder_mode and distance_m < 1.0:
			visible = false
			return
		visible = true
		queue_redraw()

	func _process(dt: float) -> void:
		if not visible: return
		_time += dt
		queue_redraw()

	func _draw() -> void:
		var hc := Accessibility.high_contrast_finder()
		var rm := Accessibility.reduced_motion()
		var pulse := 0.55 if rm else (0.5 + 0.5 * sin(_time * 4.2))
		var accent := Ui.FINDER if finder_mode else Ui.CORAL
		var outer := Color.WHITE if finder_mode else Ui.GOLD
		if _on_screen:
			var p := _screen_pos + Vector2(0, -18.0 - (0.0 if rm else pulse * 5.0))
			if hc and finder_mode:
				draw_arc(p, 21.0 + pulse * 3.5, 0.0, TAU, 32, Color(0.03, 0.05, 0.08, 0.92), 6.5, true)
				draw_arc(p, 20.0 + pulse * 3.5, 0.0, TAU, 32, Color(outer, 0.96), 4.0, true)
				draw_arc(p, 13.0, 0.0, TAU, 28, Color(accent, 1.0), 4.2, true)
				var chev := PackedVector2Array([p + Vector2(-10, 17), p + Vector2(0, 28), p + Vector2(10, 17)])
				draw_polyline(chev, Color(0.03, 0.05, 0.08, 0.96), 7.5, true)
				draw_polyline(chev, accent, 4.2, true)
			else:
				draw_arc(p, 15.0 + pulse * 3.5, 0.0, TAU, 28, Color(outer, 0.55 + 0.35 * pulse), 2.8, true)
				draw_arc(p, 9.0, 0.0, TAU, 24, Color(accent, 0.95), 3.0, true)
				var chev := PackedVector2Array([p + Vector2(-7, 13), p + Vector2(0, 21), p + Vector2(7, 13)])
				draw_polyline(chev, Ui.INK, 4.5, true)
				draw_polyline(chev, accent, 2.5, true)
			if finder_mode and font:
				var fs := Accessibility.scaled_font_size(17 if hc else 14)
				var text := "%d m" % maxi(1, roundi(_distance))
				var ts := font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, fs)
				var pill := Vector2(ts.x + (22.0 if hc else 16.0), float(fs) + 12.0)
				_badge_box.bg_color = Color(0.04, 0.08, 0.11, 0.95) if hc else Color(0.08, 0.12, 0.14, 0.86)
				_badge_box.border_color = Color.WHITE if hc else Ui.FINDER
				_badge_box.set_border_width_all(3 if hc else 2)
				draw_style_box(_badge_box, Rect2(p + Vector2(-pill.x * 0.5, -(pill.y + 18.0)), pill))
				draw_string(font, p + Vector2(-ts.x * 0.5, -(18.0 + 7.0)), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE)
			return
		var vp := get_viewport_rect().size
		var center := Vector2(vp.x * 0.5, (TOP_MARGIN + vp.y - BOTTOM_MARGIN) * 0.5)
		var target := _screen_pos if _in_front else center - (_screen_pos - center)
		var dir := target - center
		dir = dir.normalized() if dir.length_squared() > 0.001 else Vector2.DOWN
		var half := Vector2(vp.x * 0.5 - MARGIN, (vp.y - TOP_MARGIN - BOTTOM_MARGIN) * 0.5)
		var sx := half.x / absf(dir.x) if absf(dir.x) > 0.0001 else INF
		var sy := half.y / absf(dir.y) if absf(dir.y) > 0.0001 else INF
		var pos := center + dir * minf(sx, sy)
		var badge := Vector2(96, 44) if (hc and finder_mode) else Vector2(72, 34)
		_badge_box.bg_color = (Color(0.04, 0.08, 0.11, 0.96) if hc else Color(0.08, 0.12, 0.14, 0.90)) if finder_mode else Ui.PAPER
		_badge_box.border_color = Color.WHITE if (hc and finder_mode) else accent
		_badge_box.set_border_width_all(4 if (hc and finder_mode) else 2)
		draw_style_box(_badge_box, Rect2(pos - badge * 0.5, badge))
		var arrow_scale := 1.45 if (hc and finder_mode) else 1.0
		var tip := pos + Vector2(dir.x * (badge.x * 0.5 + 14.0 * arrow_scale), dir.y * (badge.y * 0.5 + 14.0 * arrow_scale))
		var perp := Vector2(-dir.y, dir.x)
		var arrow_pts := PackedVector2Array([tip, tip - dir * (11.0 * arrow_scale) + perp * (7.5 * arrow_scale), tip - dir * (11.0 * arrow_scale) - perp * (7.5 * arrow_scale)])
		if hc and finder_mode:
			var outline_pts := PackedVector2Array([arrow_pts[0], arrow_pts[1], arrow_pts[2], arrow_pts[0]])
			draw_polyline(outline_pts, Color(0.03, 0.05, 0.08, 0.96), 5.0, true)
		draw_colored_polygon(arrow_pts, accent)
		if font:
			var fs := Accessibility.scaled_font_size(20 if (hc and finder_mode) else 16)
			var text := "%d m" % maxi(1, roundi(_distance))
			var ts := font.get_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, -1, fs)
			draw_string(font, pos + Vector2(-ts.x * 0.5, ts.y * 0.32), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color.WHITE if finder_mode else Ui.INK)


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_build_play()
	_build_intro()
	_build_shop()
	_build_banner()
	_fps_label = Ui.label("", Ui.strong, Ui.SMALL, Ui.PAPER, 6)
	_fps_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_fps_label.visible = bool(Settings.get_value(&"show_fps"))
	_pin(_fps_label, _root, Vector2(1, 0), Vector2(-416, 14), Vector2(102, 24))
	_build_journal_button()
	_build_settings_button()
	_build_prompt()
	title_screen = TitleScreen.new()
	_root.add_child(title_screen)
	title_screen.setup()
	title_screen.play_slot_requested.connect(play_slot_requested.emit)
	title_screen.zen_requested.connect(zen_requested.emit)
	title_screen.settings_requested.connect(open_settings)
	title_screen.quit_requested.connect(quit_pressed.emit)
	_journal_panel = JournalPanel.new()
	_root.add_child(_journal_panel)
	_journal_panel.setup()
	_journal_panel.closed.connect(_on_journal_closed)
	_journal_panel.claim_pressed.connect(journal_claim_pressed.emit)
	Game.journal_changed.connect(refresh_journal_button)
	Game.achievements_changed.connect(refresh_journal_button)
	_achievement_toast = Achievements.build_toast_ui()
	_root.add_child(_achievement_toast)
	Game.achievement_unlocked.connect(_on_achievement_unlocked)
	refresh_journal_button()
	_settings_menu = SettingsMenu.new()
	_root.add_child(_settings_menu)
	_settings_menu.setup()
	_settings_menu.closed.connect(_on_settings_closed)
	_settings_menu.title_pressed.connect(func() -> void:
		close_settings()
		title_pressed.emit())
	_settings_menu.quit_pressed.connect(quit_pressed.emit)
	_settings_menu.photo_mode_pressed.connect(func() -> void:
		close_settings()
		photo_mode_pressed.emit())
	Settings.changed.connect(_on_setting_changed)
	Gamepad.device_changed.connect(_refresh_input_prompts)
	_refresh_input_prompts(Gamepad.using_gamepad())
	_banner.z_index = 10
	_achievement_toast.z_index = 15
	_prompt.z_index = 20
	title_screen.z_index = 20
	_settings_menu.z_index = 30
	_fade = ColorRect.new()
	_fade.color = Color(0.05, 0.045, 0.03)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.z_index = 40
	_root.add_child(_fade)
	get_viewport().size_changed.connect(_fit_window)
	_fit_window()
	create_tween().tween_property(_fade, "modulate:a", 0.0, 1.6).from(1.0).set_delay(0.35)


# ---------------------------------------------------------------- pieces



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
	_coin_label = Ui.label("0", Ui.display, 52, Ui.PAPER, 10)
	_pin(_coin_label, _play, Vector2.ZERO, Vector2(108, 28), Vector2(300, 70))
	_coin_label.pivot_offset = Vector2(0, 35)
	_flow_bar = Bar.new()
	_flow_bar.color = Ui.GOLD
	_pin(_flow_bar, _play, Vector2.ZERO, Vector2(46, 108), Vector2(170, 13))
	_flow_label = Ui.label("", Ui.strong, Ui.LEAD, Ui.GOLD, 8)
	_pin(_flow_label, _play, Vector2.ZERO, Vector2(228, 100), Vector2(120, 28))

	_progress_label = Ui.label("Front lawn", Ui.strong, Ui.TEXT, Ui.PAPER, 8)
	_progress_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_progress_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_pin(_progress_label, _play, Vector2(0.5, 0), Vector2(-170, 22), Vector2(340, 28))
	_progress_bar = Bar.new()
	_progress_bar.color = Color("a9cf4e")
	_pin(_progress_bar, _play, Vector2(0.5, 0), Vector2(-160, 54), Vector2(320, 14))

	_top_right_stack = VBoxContainer.new()
	_top_right_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_right_stack.add_theme_constant_override("separation", 6)
	_top_right_stack.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_play.add_child(_top_right_stack)
	_top_right_stack.anchor_left = 1.0
	_top_right_stack.anchor_right = 1.0
	_top_right_stack.anchor_top = 0.0
	_top_right_stack.anchor_bottom = 0.0
	_top_right_stack.offset_left = -316
	_top_right_stack.offset_right = -24
	_top_right_stack.offset_top = 50
	_top_right_stack.offset_bottom = 50

	_found_label = Ui.label("", Ui.strong, Ui.TEXT, Ui.PAPER, 8)
	_found_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_found_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_found_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_right_stack.add_child(_found_label)

	_battery_bar = Bar.new()
	_pin(_battery_bar, _play, Vector2(0.5, 1), Vector2(-150, -56), Vector2(320, 18))
	_battery_icon = _icon("lightning", 30, Ui.PAPER)
	_pin(_battery_icon, _play, Vector2(0.5, 1), Vector2(-188, -62), Vector2(30, 30))

	_finder_btn = Button.new()
	_finder_btn.text = "Find Grass  [G]"
	_finder_btn.focus_mode = Control.FOCUS_NONE
	_finder_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_finder_btn.add_theme_font_override("font", Ui.strong)
	_finder_btn.add_theme_font_size_override("font_size", Ui.SMALL)
	for s: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		_finder_btn.add_theme_color_override(s, Ui.PAPER)
	_finder_btn.pressed.connect(func() -> void: grass_finder_pressed.emit())
	_pin(_finder_btn, _play, Vector2(1, 1), Vector2(-184, -66), Vector2(160, 38))
	_style_finder_button(0.0)

	_hint = PanelContainer.new()
	var hint_box := Ui.box(Ui.NIGHT_SOLID, Ui.R_CARD, Vector2(22, 10), 10)
	hint_box.set_border_width_all(1)
	hint_box.border_color = Color(Ui.GOLD, 0.55)
	_hint.add_theme_stylebox_override("panel", hint_box)
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_pin(_hint, _root, Vector2(0.5, 1), Vector2(-220, -118), Vector2(440, 42))
	_hint_label = Ui.label(Gamepad.drive_hint_text(), Ui.strong, Ui.TEXT, Ui.PAPER)
	_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hint.add_child(_hint_label)
	_hint.visible = false
	_hint.modulate.a = 0.0

	_play_prompts = Ui.label("", Ui.strong, Ui.CAPTION, Ui.PAPER)
	_play_prompts.add_theme_stylebox_override("normal", Ui.box(Ui.NIGHT, Ui.R_CONTROL, Vector2(12, 6)))
	_play_prompts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pin(_play_prompts, _play, Vector2(0, 1), Vector2(36, -50), Vector2(0, 30))

	_route_hint = Ui.label("", Ui.strong, Ui.TEXT, Ui.GOLD, 5)
	_route_hint.add_theme_stylebox_override("normal", Ui.box(Ui.NIGHT, Ui.R_CARD, Vector2(14, 6)))
	_route_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_route_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_pin(_route_hint, _play, Vector2(0.5, 1), Vector2(-160, -162), Vector2(320, 36))
	_patch_pointer = PatchPointer.new()
	_patch_pointer.font = Ui.strong
	_play.add_child(_patch_pointer)
	_season_badge = PanelContainer.new()
	_season_badge.add_theme_stylebox_override("panel", Ui.box(Ui.NIGHT, Ui.R_CONTROL, Vector2(14, 3)))
	_season_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_season_badge.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_pin(_season_badge, _play, Vector2(0.5, 0), Vector2(-160, 74), Vector2(320, 26))
	_season_label = Ui.label("", Ui.strong, Ui.CAPTION, Ui.GOLD)
	_season_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_season_badge.add_child(_season_label)
	_season_badge.visible = Game.prestige.season > 1 or Game.prestige.tokens > 0 or Game.prestige.has_any_perk()
	_contract_hud = Contracts.build_hud_tracker(self, _play)
	var c_panel: Control = _contract_hud.panel
	c_panel.reparent(_top_right_stack, false)
	c_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c_panel.custom_minimum_size = Vector2(288, 0)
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
	var title := Ui.label("Overgrown", Ui.display, 148, Ui.PAPER, 26)
	_pin(title, _intro, Vector2(0, 0.5), Vector2(96, -190), Vector2(900, 180))
	var sub := Ui.label("Nobody has cut this grass in years.", Ui.body, Ui.SUBHEAD, Ui.PAPER, 10)
	_pin(sub, _intro, Vector2(0, 0.5), Vector2(104, 0), Vector2(700, 48))
	var go := Ui.label("Press any key", Ui.strong, Ui.ACTION, Ui.GOLD, 10)
	go.name = "Go"
	_pin(go, _intro, Vector2(0, 0.5), Vector2(104, 72), Vector2(500, 40))


func _build_banner() -> void:
	_banner = PanelContainer.new()
	_banner.add_theme_stylebox_override("panel", Ui.box(Ui.PAPER, Ui.R_PANEL, Vector2(34, 20), 22))
	_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_banner.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_pin(_banner, _root, Vector2(0.5, 1), Vector2(-310, -246), Vector2(620, 118))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	_banner.add_child(row)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(col)
	_banner_title = Ui.label("", Ui.display, Ui.HEADING, Ui.INK)
	_banner_line = Ui.label("", Ui.body, Ui.LEAD, Ui.INK_SOFT)
	_banner_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_banner_title)
	col.add_child(_banner_line)
	_banner_reward = Ui.label("", Ui.display, Ui.TITLE, Ui.CORAL_TEXT)
	row.add_child(_banner_reward)
	_banner_timelapse_btn = Button.new()
	_banner_timelapse_btn.text = Accessibility.t("Watch Timelapse")
	Ui.style_button(_banner_timelapse_btn, Ui.strong, Ui.TEXT, Ui.LEAF, Ui.PAPER, Ui.R_CARD, Vector2(18, 10))
	_banner_timelapse_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_banner_timelapse_btn.visible = false
	_banner_timelapse_btn.pressed.connect(timelapse_pressed.emit)
	row.add_child(_banner_timelapse_btn)
	_banner.modulate.a = 0
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE


func announce(title: String, line: String, reward: String, show_timelapse := false) -> void:
	_banner_title.text = title
	_banner_line.text = line
	_banner_reward.text = reward
	_banner_timelapse_btn.visible = show_timelapse
	_banner.mouse_filter = Control.MOUSE_FILTER_STOP if show_timelapse else Control.MOUSE_FILTER_IGNORE
	var rm := Accessibility.reduced_motion()
	_banner.scale = Vector2.ONE if rm else Vector2(0.85, 0.85)
	if _banner_tween: _banner_tween.kill()
	_banner_tween = create_tween()
	_banner_tween.tween_property(_banner, "modulate:a", 1.0, Accessibility.transition_duration(0.18))
	if not rm:
		_banner_tween.parallel().tween_property(_banner, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_banner_tween.tween_interval(6.0 if show_timelapse else 3.4)
	_banner_tween.tween_property(_banner, "modulate:a", 0.0, Accessibility.transition_duration(0.5))
	_banner_tween.tween_callback(func() -> void:
		_banner_timelapse_btn.visible = false
		_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE)


func pop_coins(amount: float, at: Vector2) -> void:
	var l := Ui.label("+%d" % maxi(1, roundi(amount)), Ui.display, Accessibility.scaled_font_size(Ui.SUBHEAD + mini(int(amount / 4), 16)), Ui.GOLD, 7)
	_play.add_child(l)
	var rm := Accessibility.reduced_motion()
	l.position = at + (Vector2(-12, -38) if rm else Vector2(randf_range(-46, 30), -46))
	var t := create_tween()
	t.tween_property(l, "position:y", l.position.y - (22 if rm else 62), 0.55 if rm else 0.8).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.parallel().tween_property(l, "modulate:a", 0.0, 0.25 if rm else 0.35).set_delay(0.3 if rm else 0.45)
	t.tween_callback(l.queue_free)
	if not rm:
		_coin_label.scale = Vector2.ONE * 1.09
		_coin_icon.scale = Vector2.ONE * 1.16


func route_hint(message: String, dt: float) -> void:
	_hint_time -= dt
	if message != "":
		_route_hint.text = message
		_hint_time = 0.45
	_route_hint.visible = _hint_time > 0 and _banner.modulate.a < 0.1 and (not _hint.visible or _hint.modulate.a < 0.1)


func hint_done() -> void:
	if _hint_done: return
	_hint_done = true
	complete_onboarding_hint(&"move")


func register_weather_pill(pill: Control) -> void:
	if pill == null or _top_right_stack == null: return
	_weather_pill = pill
	if pill.get_parent() != _top_right_stack:
		pill.reparent(_top_right_stack, false)
	pill.size_flags_horizontal = Control.SIZE_SHRINK_END
	pill.custom_minimum_size = Vector2(0, 32)
	# Keep order: Lost things -> Weather pill -> Contract tracker
	_top_right_stack.move_child(pill, 1)


func is_onboarding_hint_done(id: StringName) -> bool:
	return id in Game.hints_done


func active_onboarding_hint() -> StringName:
	return _onboarding_id if (_hint != null and _hint.visible and _hint.modulate.a > 0.05) else &""


func show_onboarding_hint(id: StringName, text: String, docked := false) -> void:
	if id in Game.hints_done or _hint == null: return
	if _onboarding_id == id and _hint.visible and _onboarding_docked == docked:
		_hint_label.text = text
		return
	_onboarding_id = id
	_onboarding_docked = docked
	_hint_label.text = text
	_position_onboarding_hint()
	_hint.visible = true
	if _onboarding_tween: _onboarding_tween.kill()
	_onboarding_tween = create_tween()
	_onboarding_tween.tween_property(_hint, "modulate:a", 1.0, 0.25)


func complete_onboarding_hint(id: StringName) -> void:
	if id not in Game.hints_done:
		Game.hints_done.append(id)
	if id == &"move":
		_hint_done = true
	if _onboarding_id != id or _hint == null: return
	_onboarding_id = &""
	if _onboarding_tween: _onboarding_tween.kill()
	_onboarding_tween = create_tween()
	_onboarding_tween.tween_property(_hint, "modulate:a", 0.0, 0.35)
	_onboarding_tween.tween_callback(func() -> void:
		if _onboarding_id == &"": _hint.visible = false)


func hide_onboarding_hint() -> void:
	if _hint == null: return
	_onboarding_id = &""
	if _onboarding_tween: _onboarding_tween.kill()
	_hint.modulate.a = 0.0
	_hint.visible = false


func _position_onboarding_hint() -> void:
	if _hint == null: return
	if _onboarding_docked:
		_hint.grow_horizontal = Control.GROW_DIRECTION_END
		_hint.anchor_left = 0.0
		_hint.anchor_right = 0.0
		_hint.anchor_top = 1.0
		_hint.anchor_bottom = 1.0
		_hint.offset_left = 24
		_hint.offset_right = 24
		_hint.offset_top = -104
		_hint.offset_bottom = -62
	else:
		_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
		_hint.anchor_left = 0.5
		_hint.anchor_right = 0.5
		_hint.anchor_top = 1.0
		_hint.anchor_bottom = 1.0
		_hint.offset_left = -210
		_hint.offset_right = 210
		_hint.offset_top = -114
		_hint.offset_bottom = -74


func set_grass_finder_state(is_active: bool, progress: float, distance_m := 0.0) -> void:
	_finder_active = is_active
	_finder_highlight = progress >= 0.80 and progress < 1.0
	_finder_distance = distance_m
	if _finder_btn == null: return
	if _finder_active:
		_finder_btn.text = "%s · %d m  [%s]" % [Accessibility.t("Grass"), maxi(1, roundi(_finder_distance)), Gamepad.glyph(&"finder")]
	else:
		_finder_btn.text = "%s  [%s]" % [Accessibility.t("Find Grass"), Gamepad.glyph(&"finder")]


func _style_finder_button(pulse: float) -> void:
	if _finder_btn == null: return
	var normal: StyleBoxFlat
	var hover: StyleBoxFlat
	if _finder_active:
		normal = Ui.box(Color(0.08, 0.17, 0.20, 0.90), Ui.R_CARD, Vector2(14, 6), 8)
		normal.set_border_width_all(2)
		normal.border_color = Ui.FINDER
		hover = normal.duplicate() as StyleBoxFlat
		hover.bg_color = Color(0.11, 0.24, 0.28, 0.95)
	elif _finder_highlight:
		var glow := Ui.FINDER.lerp(Ui.GOLD, 0.35 + 0.35 * pulse)
		normal = Ui.box(Color(0.10, 0.15, 0.12, 0.88), Ui.R_CARD, Vector2(14, 6), roundi(6.0 + 8.0 * pulse))
		normal.set_border_width_all(2)
		normal.border_color = glow
		hover = normal.duplicate() as StyleBoxFlat
		hover.bg_color = Color(0.14, 0.22, 0.18, 0.94)
	else:
		normal = Ui.box(Ui.NIGHT, Ui.R_CARD, Vector2(14, 6))
		normal.set_border_width_all(1)
		normal.border_color = Color(Ui.PAPER, 0.22)
		hover = Ui.box(Color(0.14, 0.20, 0.14, 0.88), Ui.R_CARD, Vector2(14, 6))
		hover.set_border_width_all(1)
		hover.border_color = Ui.AQUA
	_finder_btn.add_theme_stylebox_override("normal", normal)
	_finder_btn.add_theme_stylebox_override("hover", hover)
	_finder_btn.add_theme_stylebox_override("pressed", hover)


func battery_dead() -> void:
	announce("Out of juice", "Someone carries you back to the dock. Probably.", "")


func fade(out: bool) -> void:
	var t := create_tween()
	t.tween_property(_fade, "modulate:a", 1.0 if out else 0.0, Accessibility.transition_duration(0.45))
	await t.finished


# ---------------------------------------------------------------- shop

func _build_shop() -> void:
	_shop = _group()
	_shop.visible = false
	var panel := PanelContainer.new()
	_shop_panel = panel
	panel.add_theme_stylebox_override("panel", Ui.box(Ui.PAPER, Ui.R_PANEL, Vector2(30, 22), 30))
	_shop.add_child(panel)
	panel.anchor_left = 1
	panel.anchor_right = 1
	panel.anchor_top = 0
	panel.anchor_bottom = 1
	panel.offset_left = -720
	panel.offset_right = -24
	panel.offset_top = 52
	panel.offset_bottom = -18
	var col := VBoxContainer.new()
	_shop_col = col
	col.add_theme_constant_override("separation", 10)
	panel.add_child(col)
	var head := HBoxContainer.new()
	col.add_child(head)
	var title := Ui.label(Accessibility.t("Charging"), Ui.display, Ui.TITLE, Ui.INK)
	_shop_title = title
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var coin := Coin.new()
	coin.custom_minimum_size = Vector2(34, 34)
	coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(coin)
	var money := Ui.label("0", Ui.display, Ui.TITLE, Ui.INK)
	_shop_money = money
	money.name = "Money"
	head.add_child(money)
	head.add_theme_constant_override("separation", 10)
	_summary = Ui.label("", Ui.body, Ui.TEXT, Ui.INK_SOFT)
	_summary.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	col.add_child(_summary)
	_shop_tabs = HBoxContainer.new()
	_shop_tabs.add_theme_constant_override("separation", 8)
	col.add_child(_shop_tabs)
	_shop_lb = Gamepad.make_bumper_badge("LB", Ui.strong)
	_shop_tabs.add_child(_shop_lb)
	_tab_upgrades = _tab_button(Accessibility.t("Upgrades"))
	_tab_upgrades.pressed.connect(func() -> void:
		Sfx.play("click", -16, 1.1)
		set_shop_tab("upgrades"))
	_shop_tabs.add_child(_tab_upgrades)
	_tab_contracts = _tab_button(Accessibility.t("Contracts"))
	_tab_contracts.pressed.connect(func() -> void:
		Sfx.play("click", -16, 1.1)
		set_shop_tab("contracts"))
	_shop_tabs.add_child(_tab_contracts)
	_tab_style = _tab_button(Accessibility.t("Paint & Style"))
	_tab_style.pressed.connect(func() -> void:
		Sfx.play("click", -16, 1.1)
		set_shop_tab("style"))
	_shop_tabs.add_child(_tab_style)
	_tab_perks = _tab_button(Accessibility.t("Season Perks"))
	_tab_perks.pressed.connect(func() -> void:
		Sfx.play("click", -16, 1.1)
		set_shop_tab("perks"))
	_shop_tabs.add_child(_tab_perks)
	_shop_rb = Gamepad.make_bumper_badge("RB", Ui.strong)
	_shop_tabs.add_child(_shop_rb)
	_upgrades_view = Control.new()
	_upgrades_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(_upgrades_view)
	# The scroll area is larger than its slot so it does not clip card shadows.
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_RESERVE
	_upgrades_view.add_child(scroll)
	Ui.style_scrollbar(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.offset_left = -SHADOW_ROOM
	scroll.offset_top = -SHADOW_ROOM
	scroll.offset_right = SHADOW_ROOM + 8
	scroll.offset_bottom = SHADOW_ROOM
	var room := MarginContainer.new()
	room.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	room.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for side: String in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
		room.add_theme_constant_override(side, SHADOW_ROOM)
	scroll.add_child(room)
	_upgrades_grid = GridContainer.new()
	_upgrades_grid.columns = 2
	_upgrades_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_upgrades_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_upgrades_grid.add_theme_constant_override("h_separation", 10)
	_upgrades_grid.add_theme_constant_override("v_separation", 8)
	room.add_child(_upgrades_grid)
	for id in Game.UPGRADES:
		if id not in Game.BUDDY_PARTS: _upgrades_grid.add_child(_card(id))
	_style_ui = Cosmetics.build_shop_ui(self, func(slot: StringName, id: StringName) -> void: cosmetic_selected.emit(slot, id))
	col.add_child(_style_ui.root)
	_perks_box = VBoxContainer.new()
	_perks_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_perks_box.add_theme_constant_override("separation", 10)
	_perks_box.visible = false
	col.add_child(_perks_box)
	_perks_summary = Ui.label("", Ui.strong, Ui.SMALL, Ui.LEAF)
	_perks_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_perks_box.add_child(_perks_summary)
	var perks_grid := GridContainer.new()
	perks_grid.columns = 2
	perks_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	perks_grid.add_theme_constant_override("h_separation", 10)
	perks_grid.add_theme_constant_override("v_separation", 8)
	_perks_box.add_child(perks_grid)
	for id in Prestige.PERKS:
		perks_grid.add_child(_perk_card(id))
	_contracts_ui = Contracts.build_dock_panel(self, func(idx: int) -> void: contract_selected.emit(idx), func() -> void: contracts_rotated.emit())
	col.add_child(_contracts_ui.box)
	_pin(buddy_panel, _shop, Vector2.ZERO, Vector2(24, 52), Vector2(540, 0))
	buddy_panel.setup(self)
	var go := Button.new()
	_shop_go_btn = go
	go.text = Accessibility.t("Back to the grass")
	go.custom_minimum_size.y = 60
	Ui.style_button(go, Ui.display, Ui.SUBHEAD, Ui.CORAL, Ui.PAPER, Ui.R_CARD, Vector2(20, 8))
	go.pressed.connect(launch_pressed.emit)
	col.add_child(go)
	_shop_prompts = Ui.label("", Ui.strong, Ui.CAPTION, Ui.INK_SOFT)
	_shop_prompts.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(_shop_prompts)
	_travel_buttons = [_travel, _travel_alt, _travel_third, _travel_fourth, _travel_fifth]
	_travel_targets = ["", "", "", "", ""]
	for i in _travel_buttons.size():
		var btn := _travel_buttons[i]
		Ui.style_button(btn, Ui.display, Ui.TEXT, Ui.LEAF, Ui.PAPER, Ui.R_CARD, Vector2(12, 6))
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var idx := i
		btn.pressed.connect(func() -> void: travel_pressed.emit(_travel_targets[idx]))
	var actions := VBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_END
	actions.grow_vertical = Control.GROW_DIRECTION_BEGIN
	actions.mouse_filter = Control.MOUSE_FILTER_IGNORE
	actions.add_theme_constant_override("separation", 6)
	_pin(actions, _shop, Vector2(0, 1), Vector2(24, -56), Vector2(540, 0))
	var top_actions := HBoxContainer.new()
	top_actions.add_theme_constant_override("separation", 8)
	top_actions.mouse_filter = Control.MOUSE_FILTER_IGNORE
	actions.add_child(top_actions)
	for btn: Button in [_dock_timelapse_btn, _prestige_btn]:
		btn.custom_minimum_size.y = 42
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top_actions.add_child(btn)
	_travel_grid = GridContainer.new()
	_travel_grid.columns = 2
	_travel_grid.add_theme_constant_override("h_separation", 8)
	_travel_grid.add_theme_constant_override("v_separation", 6)
	_travel_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	actions.add_child(_travel_grid)
	for btn: Button in _travel_buttons:
		btn.custom_minimum_size.y = 38
		btn.visible = false
		_travel_grid.add_child(btn)
	Ui.style_button(_prestige_btn, Ui.display, Ui.ACTION, Ui.GOLD, Ui.INK, Ui.R_CARD, Vector2(18, 8))
	_prestige_btn.pressed.connect(open_prestige_prompt)
	_prestige_btn.visible = false
	_dock_timelapse_btn.text = Accessibility.t("Watch Timelapse")
	Ui.style_button(_dock_timelapse_btn, Ui.display, Ui.ACTION, Ui.INK, Ui.PAPER, Ui.R_CARD, Vector2(20, 10))
	_dock_timelapse_btn.pressed.connect(timelapse_pressed.emit)
	_dock_timelapse_btn.visible = false
	var again := Button.new()
	again.text = Accessibility.t("Start over")
	again.flat = true
	again.focus_mode = Control.FOCUS_NONE
	again.add_theme_font_override("font", Ui.strong)
	again.add_theme_font_size_override("font_size", Ui.SMALL)
	again.add_theme_color_override("font_color", Ui.PAPER)
	again.add_theme_color_override("font_hover_color", Ui.GOLD)
	_pin(again, _shop, Vector2(0, 1), Vector2(24, -46), Vector2(160, 32))
	again.pressed.connect(open_reset_prompt)


func _card(id: StringName) -> Button:
	var u := Game.UPGRADES[id]
	var b := Button.new()
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_EXPAND_FILL
	b.focus_mode = Control.FOCUS_NONE
	b.pivot_offset = Vector2(145, 52)
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for s: String in ["margin_left", "margin_right"]: m.add_theme_constant_override(s, 12)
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
	var icon := _icon(u.icon, 26, Ui.CORAL)
	top.add_child(icon)
	var name_label := Ui.label(u.name, Ui.strong, Ui.TEXT, Ui.INK)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(name_label)
	var badge := Ui.label("T2", Ui.strong, Ui.CAPTION, Ui.INK)
	badge.add_theme_stylebox_override("normal", Ui.box(Ui.GOLD, Ui.R_TAG, Vector2(7, 2)))
	badge.visible = false
	top.add_child(badge)
	var desc := Ui.label(u.desc, Ui.body, Ui.SMALL, Ui.INK_SOFT)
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
	var effect := Ui.label("", Ui.strong, Ui.SMALL, Ui.LEAF)
	effect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	effect.size_flags_vertical = Control.SIZE_SHRINK_END
	bottom.add_child(effect)
	var coin := Coin.new()
	coin.custom_minimum_size = Vector2(22, 22)
	coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bottom.add_child(coin)
	var price := Ui.label("", Ui.display, Ui.ACTION, Ui.INK)
	bottom.add_child(price)
	b.pressed.connect(func() -> void:
		buy_pressed.emit(id)
		if not Accessibility.reduced_motion():
			b.scale = Vector2.ONE * 0.95
			create_tween().tween_property(b, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		refresh_shop())
	b.mouse_entered.connect(func() -> void: Sfx.play("click", -20, 1.3))
	m.minimum_size_changed.connect(_fit_card.bind(b, m))
	_cards[id] = {button = b, effect = effect, price = price, coin = coin, icon = icon, content = m, badge = badge}
	return b


func _fit_card(button: Button, content: Control) -> void:
	button.custom_minimum_size.y = maxf(_card_height, content.get_combined_minimum_size().y)


func _tab_button(title: String) -> Button:
	var b := Button.new()
	b.text = title
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", Ui.strong)
	b.add_theme_font_size_override("font_size", Ui.SMALL)
	b.mouse_entered.connect(func() -> void: Sfx.play("click", -20, 1.3))
	return b


func _perk_card(id: StringName) -> Button:
	var p := Prestige.PERKS[id]
	var b := Button.new()
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.size_flags_vertical = Control.SIZE_EXPAND_FILL
	b.focus_mode = Control.FOCUS_NONE
	b.pivot_offset = Vector2(145, 80)
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for s: String in ["margin_left", "margin_right"]: m.add_theme_constant_override(s, 15)
	for s: String in ["margin_top", "margin_bottom"]: m.add_theme_constant_override(s, 10)
	b.add_child(m)
	var col := VBoxContainer.new()
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 2)
	m.add_child(col)
	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("separation", 8)
	col.add_child(top)
	top.add_child(_icon(p.icon, 26, Ui.GOLD.darkened(0.18)))
	var name_label := Ui.label(p.name, Ui.strong, Ui.TEXT, Ui.INK)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(name_label)
	var desc := Ui.label(p.desc, Ui.body, Ui.SMALL, Ui.INK_SOFT)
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
	var effect := Ui.label("", Ui.strong, Ui.TEXT, Ui.LEAF)
	effect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	effect.size_flags_vertical = Control.SIZE_SHRINK_END
	bottom.add_child(effect)
	var price := Ui.label("", Ui.display, Ui.ACTION, Ui.INK)
	price.size_flags_vertical = Control.SIZE_SHRINK_END
	bottom.add_child(price)
	b.pressed.connect(func() -> void:
		perk_buy_pressed.emit(id)
		if not Accessibility.reduced_motion():
			b.scale = Vector2.ONE * 0.95
			create_tween().tween_property(b, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		refresh_shop())
	b.mouse_entered.connect(func() -> void: Sfx.play("click", -20, 1.3))
	_perk_cards[id] = {button = b, effect = effect, price = price, content = m}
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
		var is_maxed := Game.maxed(id)
		var tier_capped := Game.at_tier_cap(id)
		if not is_maxed and Game.cost(id) > Game.coins:
			_next_price = minf(_next_price, Game.cost(id))
		(c.effect as Label).text = Game.effect_text(id)
		var price_lbl := c.price as Label
		var badge_lbl := c.badge as Label
		(c.coin as Control).visible = not is_maxed
		if tier_capped:
			var unlock_hint := Game.next_tier_unlock_label(id)
			price_lbl.text = unlock_hint if not unlock_hint.is_empty() else "Tier Max · Next lawn"
			price_lbl.label_settings.font = Ui.strong
			price_lbl.label_settings.font_color = Ui.CORAL_TEXT
			Accessibility.set_base_font_size(price_lbl, Ui.CAPTION)
			badge_lbl.visible = true
			badge_lbl.text = "Tier Max"
			badge_lbl.label_settings.font_color = Ui.INK
			badge_lbl.add_theme_stylebox_override("normal", Ui.box(Ui.GOLD, Ui.R_TAG, Vector2(8, 2)))
		elif is_maxed:
			price_lbl.text = "Max"
			price_lbl.label_settings.font = Ui.display
			price_lbl.label_settings.font_color = Ui.LEAF
			Accessibility.set_base_font_size(price_lbl, Ui.ACTION)
			badge_lbl.visible = false
		else:
			price_lbl.text = str(Game.cost(id))
			price_lbl.label_settings.font = Ui.display
			price_lbl.label_settings.font_color = Ui.INK
			Accessibility.set_base_font_size(price_lbl, Ui.ACTION)
			var tier := Game.next_tier(id)
			badge_lbl.visible = tier >= 2
			badge_lbl.label_settings.font_color = Ui.INK
			if tier >= 2:
				badge_lbl.text = "T%d" % tier
				var tier_col := Ui.GOLD
				if tier == 3: tier_col = Ui.AQUA
				elif tier == 4: tier_col = Ui.EMERALD
				elif tier == 5: tier_col = Ui.VIOLET
				elif tier >= 6: tier_col = Color("f6c25b")
				badge_lbl.add_theme_stylebox_override("normal", Ui.box(tier_col, Ui.R_TAG, Vector2(7, 2)))
		(c.content as Control).modulate.a = 1.0 if (can or tier_capped) else Ui.UNAVAILABLE_ALPHA
		var normal := Ui.box(Ui.CARD if can else Ui.PAPER_DIM, Ui.R_CARD, Vector2.ZERO, 7 if can else 0)
		if tier_capped:
			normal.set_border_width_all(2)
			normal.border_color = Color(Ui.GOLD.darkened(0.15), 0.8)
		var hover := normal.duplicate() as StyleBoxFlat
		if can:
			hover.set_border_width_all(3)
			hover.border_color = Ui.CORAL
		b.add_theme_stylebox_override("normal", normal)
		b.add_theme_stylebox_override("hover", hover)
		b.add_theme_stylebox_override("pressed", hover)
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if can else Control.CURSOR_ARROW
	var show_perks := Game.prestige.is_perks_tab_visible()
	_shop_tabs.visible = true
	_tab_perks.visible = show_perks
	if not show_perks and _shop_tab == "perks": _shop_tab = "upgrades"
	_tab_contracts.text = (Accessibility.t("Contracts") + " •") if Game.contracts.has_active() else Accessibility.t("Contracts")
	_tab_perks.text = "%s (%d)" % [Accessibility.t("Season Perks"), Game.prestige.tokens]
	_style_tabs()
	_upgrades_view.visible = _shop_tab == "upgrades"
	(_contracts_ui.box as Control).visible = _shop_tab == "contracts"
	(_style_ui.root as Control).visible = _shop_tab == "style"
	_perks_box.visible = _shop_tab == "perks"
	Contracts.refresh_dock_panel(self, _contracts_ui, _last_progress)
	Cosmetics.refresh_shop_ui(self, _style_ui)
	_perks_summary.text = "Season %d  ·  %d Season Seeds  ·  Grass +%d%% tough  ·  ×%.2f coins" % [Game.prestige.season, Game.prestige.tokens, roundi(Game.prestige.toughness_bonus() * 100.0), Game.prestige.total_coin_multiplier()]
	for id in _perk_cards:
		var c := _perk_cards[id]
		var b: Button = c.button
		var maxed := Game.prestige.perk_maxed(id)
		var can := Game.prestige.can_buy_perk(id)
		(c.effect as Label).text = Game.prestige.perk_effect_text(id)
		var price := c.price as Label
		var cost := Game.prestige.perk_cost(id)
		price.text = "Max" if maxed else ("%d seed" if cost == 1 else "%d seeds") % cost
		price.label_settings.font_color = Ui.GOLD.darkened(0.25) if maxed else Ui.INK
		(c.content as Control).modulate.a = Ui.UNAVAILABLE_ALPHA if (not maxed and not can) else 1.0
		var normal := Ui.box(Ui.CARD if can else Ui.PAPER_DIM, Ui.R_CARD, Vector2.ZERO, 7 if can else 0)
		var hover := normal.duplicate() as StyleBoxFlat
		if can:
			hover.set_border_width_all(3)
			hover.border_color = Ui.GOLD.darkened(0.2)
		b.add_theme_stylebox_override("normal", normal)
		b.add_theme_stylebox_override("hover", hover)
		b.add_theme_stylebox_override("pressed", hover)
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if can else Control.CURSOR_ARROW
	_prestige_btn.visible = Game.prestige.can_prestige()
	_prestige_btn.text = "Next Season (+%d seeds)" % Game.prestige.next_season_reward()
	Accessibility.apply_text_scale(_shop)
	Gamepad.prepare_focus_tree(_shop)
	if _shop.visible and Gamepad.using_gamepad():
		Gamepad.ensure_focus(_shop)


func _style_tabs() -> void:
	var tabs: Dictionary[String, Button] = {"upgrades": _tab_upgrades, "contracts": _tab_contracts, "style": _tab_style, "perks": _tab_perks}
	for tab in tabs:
		Accessibility.set_base_font_size(tabs[tab], Ui.CAPTION if _compact else Ui.SMALL)
		Ui.style_choice(tabs[tab], tab == _shop_tab, Ui.PAPER_DIM, Vector2(8, 6) if _compact else Vector2(12, 7))


func set_shop_tab(tab: String) -> void:
	_shop_tab = tab if tab in ["upgrades", "contracts", "style", "perks"] else "upgrades"
	if _shop_tab == "perks" and not Game.prestige.is_perks_tab_visible():
		_shop_tab = "upgrades"
	_upgrades_view.visible = _shop_tab == "upgrades"
	if not _contracts_ui.is_empty(): (_contracts_ui.box as Control).visible = _shop_tab == "contracts"
	if not _style_ui.is_empty(): (_style_ui.root as Control).visible = _shop_tab == "style"
	_perks_box.visible = _shop_tab == "perks"
	_style_tabs()
	Gamepad.prepare_focus_tree(_shop)
	if _shop.visible and Gamepad.using_gamepad():
		Gamepad.ensure_focus(_shop)


func cycle_shop_tab(step: int) -> void:
	var tabs: Array[String] = ["upgrades", "contracts", "style"]
	if Game.prestige.is_perks_tab_visible():
		tabs.append("perks")
	var idx := maxi(0, tabs.find(_shop_tab))
	var next_tab := tabs[(idx + step + tabs.size()) % tabs.size()]
	Sfx.play("click", -16, 1.1)
	set_shop_tab(next_tab)


func get_shop_tab() -> String:
	return _shop_tab


func _build_prompt() -> void:
	_prompt = Control.new()
	_prompt.set_anchors_preset(Control.PRESET_FULL_RECT)
	_prompt.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_prompt)
	var dim := ColorRect.new()
	dim.color = Ui.SCRIM
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_prompt.add_child(dim)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Ui.box(Ui.PAPER, Ui.R_PANEL, Vector2(36, 30), 28))
	panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_pin(panel, _prompt, Vector2(0.5, 0.5), Vector2(-320, -140), Vector2(640, 280))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 16)
	panel.add_child(col)
	_prompt_title = Ui.label("", Ui.display, Ui.TITLE, Ui.INK)
	col.add_child(_prompt_title)
	_prompt_body = Ui.label("", Ui.body, Ui.LEAD, Ui.INK_SOFT)
	_prompt_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_prompt_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(_prompt_body)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	col.add_child(row)
	var cancel := Button.new()
	_prompt_cancel = cancel
	cancel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cancel.custom_minimum_size.y = 62
	Ui.style_button(cancel, Ui.display, Ui.ACTION, Ui.PAPER_DIM, Ui.INK, Ui.R_CARD, Vector2(20, 10))
	cancel.pressed.connect(close_prompt)
	row.add_child(cancel)
	_prompt_confirm = Button.new()
	_prompt_confirm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_prompt_confirm.custom_minimum_size.y = 62
	Ui.style_button(_prompt_confirm, Ui.display, Ui.ACTION, Ui.CORAL, Ui.PAPER, Ui.R_CARD, Vector2(20, 10))
	_prompt_confirm.pressed.connect(func() -> void:
		var action := _prompt_action
		close_prompt()
		action.call())
	row.add_child(_prompt_confirm)
	_prompt.visible = false


func open_prestige_prompt() -> void:
	var next := Game.prestige.season + 1
	var tough := minf(0.45, float(next - 1) * 0.12)
	var coins := 1.0 + float(next - 1) * 0.35
	var body := "The lawns regrow and every coin and upgrade resets. Your permanent perks stay, and you bank +%d Season Seeds.\n\nGrass grows %d%% tougher and every coin pays ×%.2f. Three restored lawns unlock the season again." % [Game.prestige.next_season_reward(), roundi(tough * 100.0), coins]
	_open_prompt("Begin Season %d?" % next, body, "Not yet", "Start Season %d" % next, next_season_pressed.emit, _prompt_confirm)


func open_reset_prompt() -> void:
	var body := "This permanently erases the current garden, including every lawn, coin, upgrade, season and journal entry."
	_open_prompt("Start over?", body, "Keep my garden", "Erase everything", reset_pressed.emit, _prompt_cancel)


func _open_prompt(title: String, body: String, cancel: String, confirm: String, action: Callable, focus: Button) -> void:
	_prompt_title.text = title
	_prompt_body.text = body
	_prompt_cancel.text = cancel
	_prompt_confirm.text = confirm
	_prompt_action = action
	_prompt.visible = true
	Gamepad.prepare_focus_tree(_prompt)
	if Gamepad.using_gamepad():
		Gamepad.ensure_focus(_prompt, focus)


func close_prompt() -> void:
	if _prompt: _prompt.visible = false
	if _shop and _shop.visible and Gamepad.using_gamepad():
		Gamepad.ensure_focus(_shop)


func is_prompt_open() -> bool:
	return _prompt != null and _prompt.visible


func show_intro(returning: bool) -> void:
	_intro_returning = returning
	_intro.visible = true
	_intro.modulate.a = 1.0
	if _journal_btn: _journal_btn.visible = false
	(_intro.get_node("Go") as Label).text = Gamepad.intro_go_text(returning)


func show_title() -> void:
	if _play_tween: _play_tween.kill()
	_intro.visible = false
	_shop.visible = false
	_play.visible = false
	_play.modulate.a = 0
	_banner.modulate.a = 0
	if _achievement_toast: _achievement_toast.hide_now()
	hide_onboarding_hint()
	_settings_btn.visible = false
	if _journal_btn: _journal_btn.visible = false
	if is_journal_open(): close_journal()
	_settings_menu.set_in_game(false)
	title_screen.open()


func hide_title(instant := false) -> void:
	title_screen.close(instant)
	_settings_btn.visible = true
	if _journal_btn: _journal_btn.visible = true
	_settings_menu.set_in_game(true)


func _build_journal_button() -> void:
	_journal_btn = Button.new()
	_journal_btn.text = "Journal"
	Ui.style_button(_journal_btn, Ui.strong, Ui.SMALL, Ui.NIGHT, Ui.PAPER, Ui.R_CONTROL, Vector2(14, 4))
	_pin(_journal_btn, _root, Vector2(1, 0), Vector2(-304, 10), Vector2(156, 32))
	_journal_btn.pressed.connect(func() -> void:
		Sfx.play("click", -18, 1.15)
		toggle_journal())
	_journal_badge = Ui.label("", Ui.strong, Ui.CAPTION, Ui.INK)
	_journal_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_journal_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_journal_badge.add_theme_stylebox_override("normal", Ui.box(Ui.GOLD, Ui.R_TAG, Vector2(6, 1)))
	_journal_btn.add_child(_journal_badge)
	_journal_badge.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_journal_badge.offset_left = -20
	_journal_badge.offset_right = 4
	_journal_badge.offset_top = -6
	_journal_badge.offset_bottom = 14
	_journal_badge.visible = false


func refresh_journal_button() -> void:
	if _journal_btn == null: return
	var prog := Game.journal.total_progress()
	_journal_btn.text = "[%s] %s %d/%d" % [Gamepad.glyph(&"journal"), Accessibility.t("Journal"), prog.x, prog.y]
	var claimable := Game.journal.claimable_count()
	var unread := Game.journal.unread_count()
	if claimable > 0:
		_journal_badge.text = str(claimable)
		_journal_badge.add_theme_stylebox_override("normal", Ui.box(Ui.CORAL_TEXT, Ui.R_TAG, Vector2(6, 1)))
		_journal_badge.label_settings.font_color = Ui.PAPER
		_journal_badge.visible = true
	elif unread > 0:
		_journal_badge.text = "+%d" % unread
		_journal_badge.add_theme_stylebox_override("normal", Ui.box(Ui.GOLD, Ui.R_TAG, Vector2(6, 1)))
		_journal_badge.label_settings.font_color = Ui.INK
		_journal_badge.visible = true
	else:
		_journal_badge.visible = false
	if is_journal_open():
		_journal_panel.refresh()


func is_journal_open() -> bool:
	return _journal_panel != null and _journal_panel.visible


func open_journal(tab := &"") -> void:
	if is_journal_open(): return
	if is_settings_open(): _settings_menu.close()
	get_tree().paused = true
	_journal_panel.open(tab)
	refresh_journal_button()


func close_journal() -> void:
	if not is_journal_open(): return
	_journal_panel.close()


func toggle_journal() -> void:
	if is_journal_open(): close_journal()
	else: open_journal()


func _on_journal_closed() -> void:
	get_tree().paused = false
	refresh_journal_button()
	if _shop and _shop.visible and Gamepad.using_gamepad():
		Gamepad.ensure_focus(_shop)


func _on_achievement_unlocked(id: StringName) -> void:
	if _achievement_toast == null: return
	if title_screen and title_screen.is_open(): return
	_achievement_toast.enqueue(id)


func _build_settings_button() -> void:
	_settings_btn = Button.new()
	_settings_btn.text = "Settings"
	Ui.style_button(_settings_btn, Ui.strong, Ui.SMALL, Ui.NIGHT, Ui.PAPER, Ui.R_CONTROL, Vector2(14, 4))
	_pin(_settings_btn, _root, Vector2(1, 0), Vector2(-138, 10), Vector2(120, 32))
	_settings_btn.pressed.connect(func() -> void:
		Sfx.play("click", -18, 1.15)
		toggle_settings())


func is_settings_open() -> bool:
	return _settings_menu != null and _settings_menu.visible


func open_settings() -> void:
	if is_settings_open(): return
	if is_journal_open(): _journal_panel.close()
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
	if active_ui_root() != null and Gamepad.using_gamepad():
		Gamepad.ensure_focus(active_ui_root())


func active_ui_root() -> Control:
	if is_settings_open(): return _settings_menu
	if is_journal_open(): return _journal_panel
	if is_prompt_open(): return _prompt
	if title_screen and title_screen.is_open(): return title_screen.active_focus_root()
	if _shop and _shop.visible: return _shop
	return null


func _process(dt: float) -> void:
	Gamepad.poll_stick_nav(dt, active_ui_root())


func _unhandled_input(event: InputEvent) -> void:
	if is_prompt_open() and _prompt.is_visible_in_tree():
		if event is InputEventKey and event.is_pressed() and not event.is_echo() and event.physical_keycode == KEY_ESCAPE:
			close_prompt()
			get_viewport().set_input_as_handled()
		elif Gamepad.handle_ui_button(event, _prompt, close_prompt):
			get_viewport().set_input_as_handled()


func _refresh_input_prompts(_gp: bool) -> void:
	if _hint_label: _hint_label.text = Gamepad.drive_hint_text()
	if _intro and _intro.has_node("Go"):
		(_intro.get_node("Go") as Label).text = Gamepad.intro_go_text(_intro_returning)
	if _play_prompts: _play_prompts.text = Gamepad.hud_prompts_text()
	if _shop_prompts: _shop_prompts.text = Gamepad.shop_prompts_text()
	var gp := Gamepad.using_gamepad()
	if _shop_lb: _shop_lb.visible = gp
	if _shop_rb: _shop_rb.visible = gp
	if _settings_btn: _settings_btn.text = "[%s] %s" % [Gamepad.glyph(&"pause"), Accessibility.t("Settings")]
	set_grass_finder_state(_finder_active, _last_progress, _finder_distance)
	refresh_journal_button()
	if gp and active_ui_root() != null:
		Gamepad.ensure_focus(active_ui_root())


func _on_setting_changed(key: StringName, value: Variant) -> void:
	match key:
		&"show_fps":
			_fps_label.visible = bool(value)
		&"ui_text_scale":
			apply_layout(_root.get_viewport_rect().size)
		&"high_contrast_finder":
			if _patch_pointer: _patch_pointer.queue_redraw()


func show_play(first: bool) -> void:
	if _play_tween: _play_tween.kill()
	create_tween().tween_property(_intro, "modulate:a", 0.0, 0.6)
	_shop.visible = false
	_play.visible = true
	if _journal_btn: _journal_btn.visible = true
	if first and not is_onboarding_hint_done(&"move"):
		show_onboarding_hint(&"move", Gamepad.drive_hint_text(), false)
	elif _onboarding_docked:
		hide_onboarding_hint()
	_play_tween = create_tween()
	_play_tween.tween_property(_play, "modulate:a", 1.0, 0.8).set_delay(0.5)


func show_shop(trip: Dictionary, progress: float) -> void:
	if _play_tween: _play_tween.kill()
	_play.modulate.a = 0
	_banner.modulate.a = 0
	if not _onboarding_docked:
		hide_onboarding_hint()
	_shop.visible = true
	if _journal_btn: _journal_btn.visible = true
	var dests: Array[String] = []
	var prev_finale := Game.prev_finale_lawn()
	var order: Array[String] = []
	match Game.lawn_id:
		"front": order = ["orchard", "pond", "greenhouse", "vineyard", "estate"]
		"orchard": order = ["pond", "front", "greenhouse", "vineyard", "estate"]
		"pond": order = ["greenhouse", "vineyard", "orchard", "front", "estate"]
		"greenhouse": order = ["vineyard", "pond", "orchard", "front", "estate"]
		"vineyard": order = ["estate", "greenhouse", "pond", "orchard", "front"]
		"estate": order = [prev_finale, "greenhouse", "pond", "orchard", "front"]
		_: order = ["estate", "vineyard", "greenhouse", "pond", "orchard", "front"]
	for id in Game.LAWNS:
		if id != Game.lawn_id and id not in order:
			order.append(id)
	for id in order:
		if id == Game.lawn_id or id not in Game.LAWNS: continue
		var ok := Game.is_lawn_unlocked(id) or (progress >= Game.GOAL and ((Game.lawn_id == "front" and id == "orchard") or (Game.lawn_id == "orchard" and id == "pond") or (Game.lawn_id == "pond" and id == "greenhouse") or (Game.lawn_id == "greenhouse" and id == "vineyard") or (Game.lawn_id == prev_finale and id == "estate")))
		if ok: dests.append(id)
	var dense := dests.size() >= 4
	if _travel_grid:
		_travel_grid.columns = 3 if dense else 2
	for i in _travel_buttons.size():
		var btn := _travel_buttons[i]
		btn.visible = i < dests.size()
		if btn.visible:
			var id := dests[i]
			_travel_targets[i] = id
			btn.text = SHORT_DESTINATIONS.get(id, Game.lawn_title(id)) if dense else ("Visit " + DESTINATIONS.get(id, Game.lawn_title(id)))
			btn.custom_minimum_size.y = 36 if dense else 40
			Accessibility.set_base_font_size(btn, Ui.SMALL if dense else Ui.TEXT)
	_summary.text = "That trip: %d coins, %.1f%% of the lawn, best flow ×%.1f" % [roundi(trip.coins), (progress - trip.start) * 100, 1.0 + trip.flow]
	_dock_timelapse_btn.visible = progress >= Game.GOAL
	_last_progress = progress
	apply_layout(_root.get_viewport_rect().size)
	refresh_shop()


func _fit_window() -> void:
	get_window().content_scale_size = Ui.canvas_size(get_window().size)
	apply_layout(_root.get_viewport_rect().size)


func apply_layout(vp: Vector2) -> void:
	if vp.x <= 0.0 or vp.y <= 0.0: return
	_compact = vp.y < Ui.DESIGN_SIZE.y - 20.0 or vp.x < Ui.DESIGN_SIZE.x - 40.0
	if _shop_panel:
		var shop_w := clampf(vp.x * 0.48, 560.0, 696.0)
		_shop_panel.offset_left = -shop_w - 24.0
		_shop_panel.offset_right = -24.0
		_shop_panel.offset_top = 52.0
		_shop_panel.offset_bottom = -18.0
		_shop_panel.add_theme_stylebox_override("panel", Ui.box(Ui.PAPER, Ui.R_PANEL, Vector2(22, 16) if _compact else Vector2(30, 22), Ui.R_PANEL))
		if _shop_col:
			_shop_col.add_theme_constant_override("separation", 7 if _compact else 10)
		if _shop_title:
			Accessibility.set_base_font_size(_shop_title, Ui.HEADING if _compact else Ui.TITLE)
		if _shop_money:
			Accessibility.set_base_font_size(_shop_money, Ui.HEADING if _compact else Ui.TITLE)
		if _summary:
			Accessibility.set_base_font_size(_summary, Ui.SMALL if _compact else Ui.TEXT)
		if _shop_go_btn:
			_shop_go_btn.custom_minimum_size.y = 50 if _compact else 60
			Accessibility.set_base_font_size(_shop_go_btn, Ui.ACTION if _compact else 26)
		if _shop_tabs:
			_shop_tabs.add_theme_constant_override("separation", 6 if _compact else 8)
		_card_height = 104.0 if _compact else 112.0
		for card: Dictionary in _cards.values(): _fit_card(card.button, card.content)
		if not _style_ui.is_empty():
			var style_cards: Dictionary = _style_ui.cards
			for slot in style_cards:
				for cid in style_cards[slot]:
					(style_cards[slot][cid].button as Button).custom_minimum_size.y = 88.0 if _compact else 108.0
		if buddy_panel:
			var buddy_w := clampf(vp.x - shop_w - 72.0, 420.0, 540.0)
			buddy_panel.offset_left = 24.0
			buddy_panel.offset_right = 24.0 + buddy_w
			buddy_panel.offset_top = 52.0
	_style_tabs()
	if _journal_panel:
		_journal_panel.apply_layout(vp)
	if _play_prompts: _play_prompts.offset_left = 20.0 if _compact else 36.0
	_position_onboarding_hint()
	Accessibility.apply_text_scale(_root)
	Accessibility.fit_hud_layout(self, vp)


func set_patch_guide(active: bool, screen_pos: Vector2, in_front: bool, distance_m: float, is_finder := false) -> void:
	if _patch_pointer:
		_patch_pointer.update_guide(active, screen_pos, in_front, distance_m, is_finder)


func is_patch_guide_visible() -> bool:
	return _patch_pointer != null and _patch_pointer.visible


func set_zen_mode(on: bool, title := "") -> void:
	_zen_mode = on
	_zen_title = title
	var campaign := not on
	for ctrl in [_coin_icon, _coin_label, _flow_bar, _flow_label, _battery_bar, _battery_icon, _found_label, _finder_btn, _play_prompts, _route_hint]:
		if ctrl: ctrl.visible = campaign
	if _journal_btn: _journal_btn.visible = campaign
	if _season_badge: _season_badge.visible = campaign and (Game.prestige.season > 1 or Game.prestige.tokens > 0 or Game.prestige.has_any_perk())
	if not _contract_hud.is_empty():
		(_contract_hud.panel as Control).visible = campaign and Game.contracts.has_active()


func tick(dt: float, coins: float, battery: float, flow: float, progress: float) -> void:
	_time += dt
	if _zen_mode:
		_progress_bar.value = progress
		_last_progress = progress
		var z_title := "Zen · " + _zen_title if not _zen_title.is_empty() else "Zen Mode"
		_progress_label.text = "%s  ·  %d%%" % [z_title, floori(progress * 100.0)]
		_fps_label.text = "%d FPS" % Engine.get_frames_per_second()
		return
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
	var rm := Accessibility.reduced_motion()
	_battery_bar.color = Ui.CORAL if low else Ui.PAPER
	_battery_icon.modulate = Ui.CORAL if low and (rm or fmod(_time, 0.5) < 0.25) else Ui.PAPER
	_progress_bar.value = progress
	_last_progress = progress
	if _finder_btn:
		_finder_highlight = progress >= 0.80 and progress < 1.0
		_style_finder_button(0.5 if rm else (0.5 + 0.5 * sin(_time * 4.2)))
	Contracts.update_hud_tracker(_contract_hud)
	_season_badge.visible = Game.prestige.season > 1 or Game.prestige.tokens > 0 or Game.prestige.has_any_perk()
	_season_label.text = "Season %d  ·  ×%.2f coins  ·  %d seeds" % [Game.prestige.season, Game.prestige.total_coin_multiplier(), Game.prestige.tokens]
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
	(_intro.get_node("Go") as Label).modulate.a = 0.9 if rm else (0.65 + 0.35 * sin(_time * 2.6))
