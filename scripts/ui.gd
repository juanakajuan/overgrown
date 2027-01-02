class_name Ui
## Shared look for every screen: warm paper, dark ink, one coral accent.
## Coral marks actions, gold marks rewards, leaf marks progress, SELECTED marks the current choice.

const PAPER := Color("f6ecd6")
const PAPER_DIM := Color("e8dabd")
const CARD := Color("fffaf0")
const INK := Color("2b3022")
const INK_SOFT := Color("4f513b")
const CORAL := Color("e2592e")
## Coral for text on paper. CORAL itself is too light to read at small sizes.
const CORAL_TEXT := Color("a83a16")
const GOLD := Color("ffd069")
const LEAF := Color("44661e")
const EMERALD := Color("6bd97b")
const AQUA := Color("5be0c8")
const VIOLET := Color("b48cf2")
const FINDER := Color("2ee0ff")
const NIGHT := Color(0.10, 0.12, 0.07, 0.62)
const NIGHT_SOLID := Color(0.09, 0.11, 0.06, 0.84)
const SCRIM := Color(0.06, 0.06, 0.03, 0.62)
const SELECTED := INK
const ON_SELECTED := PAPER
const UNAVAILABLE_ALPHA := 0.9

const CAPTION := 14
const SMALL := 16
const TEXT := 18
const LEAD := 20
const ACTION := 24
const SUBHEAD := 28
const HEADING := 34
const TITLE := 44

const R_TAG := 8
const R_CONTROL := 14
const R_CARD := 20
const R_PANEL := 30

## The layout is designed for DESIGN_SIZE. Smaller windows get a smaller canvas, down to MIN_SCALE, so text keeps its size.
const DESIGN_SIZE := Vector2(1600, 900)
const MIN_SCALE := 0.8

const FONT_COLORS: Array[StringName] = [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color", &"font_hover_pressed_color"]

static var display := _font("Fraunces", {wght = 620, SOFT = 100, opsz = 72, WONK = 0})
static var body := _font("Figtree", {wght = 500})
static var strong := _font("Figtree", {wght = 720})


static func _font(file: String, axes: Dictionary) -> FontVariation:
	var font := FontVariation.new()
	font.base_font = load("res://assets/fonts/%s.ttf" % file)
	var tags := {}
	for axis: String in axes: tags[TextServerManager.get_primary_interface().name_to_tag(axis)] = axes[axis]
	font.variation_opentype = tags
	return font


static func canvas_size(window: Vector2) -> Vector2i:
	var fit := minf(window.x / DESIGN_SIZE.x, window.y / DESIGN_SIZE.y)
	return Vector2i(DESIGN_SIZE * clampf(fit, MIN_SCALE, 1.0))


static func label(text: String, font: Font, size: int, color: Color, outline := 0) -> Label:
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


static func box(color: Color, radius: int, pad: Vector2, shadow := 0) -> StyleBoxFlat:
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


static func fill_button(b: Button, bg: Color, fg: Color, radius := R_CONTROL, pad := Vector2(14, 8)) -> void:
	b.add_theme_stylebox_override("normal", box(bg, radius, pad))
	b.add_theme_stylebox_override("hover", box(bg.lightened(0.10), radius, pad))
	b.add_theme_stylebox_override("pressed", box(bg.darkened(0.10), radius, pad))
	for s in FONT_COLORS: b.add_theme_color_override(s, fg)


static func style_button(b: Button, font: Font, size: int, bg: Color, fg: Color, radius := R_CONTROL, pad := Vector2(14, 8)) -> void:
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_override("font", font)
	b.add_theme_font_size_override("font_size", size)
	fill_button(b, bg, fg, radius, pad)


static func button(text: String, font: Font, size: int, bg: Color, fg: Color, radius := R_CONTROL, pad := Vector2(14, 8)) -> Button:
	var b := Button.new()
	b.text = text
	style_button(b, font, size, bg, fg, radius, pad)
	return b


## One option in a row of tabs or choices.
static func style_choice(b: Button, selected: bool, idle := PAPER_DIM, pad := Vector2(12, 7)) -> void:
	fill_button(b, SELECTED if selected else idle, ON_SELECTED if selected else INK, R_CONTROL, pad)


static func style_scrollbar(scroll: ScrollContainer) -> void:
	var bar := scroll.get_v_scroll_bar()
	bar.add_theme_stylebox_override("scroll", box(PAPER_DIM, 4, Vector2(4, 0)))
	bar.add_theme_stylebox_override("grabber", box(Color(INK_SOFT, 0.55), 4, Vector2(4, 0)))
	bar.add_theme_stylebox_override("grabber_highlight", box(INK_SOFT, 4, Vector2(4, 0)))
	bar.add_theme_stylebox_override("grabber_pressed", box(INK, 4, Vector2(4, 0)))
