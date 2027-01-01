extends Node
## Centralized controller / Steam Deck support: analog driving, device detection,
## dynamic input prompts, focus navigation with zero dead-ends, and subtle rumble.

signal device_changed(is_gamepad: bool)

const STICK_DEADZONE := 0.18
const STICK_AXIS_SWITCH := 0.35
const NAV_DEADZONE := 0.55
const NAV_INITIAL_DELAY := 0.30
const NAV_REPEAT_DELAY := 0.11
const MOUSE_SWITCH_DIST := 6.0

const RUMBLE_PRESETS: Dictionary[StringName, Dictionary] = {
	&"bramble": {weak = 0.28, strong = 0.16, duration = 0.08, cooldown = 0.18},
	&"reed": {weak = 0.34, strong = 0.14, duration = 0.09, cooldown = 0.12},
	&"treasure": {weak = 0.24, strong = 0.44, duration = 0.16, cooldown = 0.10},
	&"upgrade": {weak = 0.30, strong = 0.46, duration = 0.18, cooldown = 0.10},
	&"contract": {weak = 0.38, strong = 0.56, duration = 0.22, cooldown = 0.10},
}

var is_gamepad := false
var prompt_override := 0         ## 0 = auto, 1 = force gamepad, -1 = force kbm
var last_rumble_preset := &""
var rumble_count := 0

var _rumble_cd: Dictionary[StringName, float] = {}
var _nav_dir := Vector2i.ZERO
var _nav_timer := 0.0
var _stick_axes := Vector2.ZERO
var _rstick_y := 0.0
var _dpad := Vector2i.ZERO
var _focus_ring_cache: Dictionary[int, StyleBoxFlat] = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_parse_cli_flags()
	if not Input.get_connected_joypads().is_empty() and prompt_override == 0:
		set_device_gamepad(true)
	if Settings:
		Settings.changed.connect(_on_setting_changed)


func _parse_cli_flags() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--gamepad-prompts" or arg == "--gamepad-prompts=on" or arg == "--gamepad-prompts=true":
			set_prompt_override(1)
		elif arg == "--gamepad-prompts=off" or arg == "--gamepad-prompts=false":
			set_prompt_override(-1)


func using_gamepad() -> bool:
	if prompt_override > 0: return true
	if prompt_override < 0: return false
	return is_gamepad


func set_prompt_override(mode: int) -> void:
	var prev := using_gamepad()
	prompt_override = clampi(mode, -1, 1)
	var now := using_gamepad()
	if now != prev:
		device_changed.emit(now)


func set_device_gamepad(enabled: bool) -> void:
	var prev := using_gamepad()
	is_gamepad = enabled
	var now := using_gamepad()
	if now != prev:
		device_changed.emit(now)


func _on_setting_changed(key: StringName, value: Variant) -> void:
	if key == &"rumble" and not bool(value):
		stop_all_rumble()


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		match jb.button_index:
			JOY_BUTTON_DPAD_LEFT: _dpad.x = -1 if jb.pressed else (0 if _dpad.x == -1 else _dpad.x)
			JOY_BUTTON_DPAD_RIGHT: _dpad.x = 1 if jb.pressed else (0 if _dpad.x == 1 else _dpad.x)
			JOY_BUTTON_DPAD_UP: _dpad.y = -1 if jb.pressed else (0 if _dpad.y == -1 else _dpad.y)
			JOY_BUTTON_DPAD_DOWN: _dpad.y = 1 if jb.pressed else (0 if _dpad.y == 1 else _dpad.y)
		if jb.pressed:
			set_device_gamepad(true)
	elif event is InputEventJoypadMotion:
		var jm := event as InputEventJoypadMotion
		match jm.axis:
			JOY_AXIS_LEFT_X: _stick_axes.x = jm.axis_value
			JOY_AXIS_LEFT_Y: _stick_axes.y = jm.axis_value
			JOY_AXIS_RIGHT_Y: _rstick_y = jm.axis_value
		if absf(jm.axis_value) >= STICK_AXIS_SWITCH:
			set_device_gamepad(true)
	elif event is InputEventKey:
		if event.is_pressed() and not event.is_echo():
			set_device_gamepad(false)
	elif event is InputEventMouseButton:
		if event.is_pressed():
			set_device_gamepad(false)
	elif event is InputEventMouseMotion:
		if (event as InputEventMouseMotion).relative.length() >= MOUSE_SWITCH_DIST:
			set_device_gamepad(false)


func _process(dt: float) -> void:
	for k: StringName in _rumble_cd.keys():
		_rumble_cd[k] = maxf(0.0, float(_rumble_cd[k]) - dt)


# ---------------------------------------------------------------- driving & analog

## Radial deadzone + smooth response curve for analog left stick, with D-pad fallback.
func read_drive_vector() -> Vector2:
	var stick := _read_left_stick()
	var mag := stick.length()
	if mag > STICK_DEADZONE:
		var norm := clampf((mag - STICK_DEADZONE) / (1.0 - STICK_DEADZONE), 0.0, 1.0)
		var curved := pow(norm, 1.35)
		return stick.normalized() * curved
	var dpad := _read_dpad()
	if dpad != Vector2.ZERO:
		return dpad.normalized()
	return Vector2.ZERO


func read_zoom_axis() -> float:
	var y := _rstick_y
	if absf(y) < 0.01:
		for dev in Input.get_connected_joypads():
			var v := Input.get_joy_axis(dev, JOY_AXIS_RIGHT_Y)
			if absf(v) > absf(y): y = v
	if absf(y) <= STICK_DEADZONE + 0.08: return 0.0
	var sign_y := signf(y)
	return sign_y * clampf((absf(y) - (STICK_DEADZONE + 0.08)) / (1.0 - (STICK_DEADZONE + 0.08)), 0.0, 1.0)


func _read_left_stick() -> Vector2:
	var best := _stick_axes
	for dev in Input.get_connected_joypads():
		var v := Vector2(Input.get_joy_axis(dev, JOY_AXIS_LEFT_X), Input.get_joy_axis(dev, JOY_AXIS_LEFT_Y))
		if v.length_squared() > best.length_squared():
			best = v
	return best


func _read_dpad() -> Vector2:
	var v := Vector2(_dpad)
	if v != Vector2.ZERO: return v
	for dev in Input.get_connected_joypads():
		var x := float(Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_RIGHT)) - float(Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_LEFT))
		var y := float(Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_DOWN)) - float(Input.is_joy_button_pressed(dev, JOY_BUTTON_DPAD_UP))
		if x != 0.0 or y != 0.0:
			return Vector2(x, y)
	return Vector2.ZERO


func reset_virtual_axes() -> void:
	_stick_axes = Vector2.ZERO
	_rstick_y = 0.0
	_dpad = Vector2i.ZERO


# ---------------------------------------------------------------- rumble

func rumble(preset: StringName) -> bool:
	if Settings and not bool(Settings.get_value(&"rumble")):
		return false
	if not RUMBLE_PRESETS.has(preset):
		return false
	if float(_rumble_cd.get(preset, 0.0)) > 0.0:
		return false
	var spec := RUMBLE_PRESETS[preset]
	_rumble_cd[preset] = float(spec.cooldown)
	last_rumble_preset = preset
	rumble_count += 1
	var weak := float(spec.weak)
	var strong := float(spec.strong)
	var dur := float(spec.duration)
	for dev in Input.get_connected_joypads():
		Input.start_joy_vibration(dev, weak, strong, dur)
	return true


func stop_all_rumble() -> void:
	for dev in Input.get_connected_joypads():
		Input.stop_joy_vibration(dev)


# ---------------------------------------------------------------- prompts

func glyph(action: StringName) -> String:
	var gp := using_gamepad()
	match action:
		&"drive": return "LS / D-Pad" if gp else "WASD / Mouse"
		&"confirm": return "A" if gp else "Enter"
		&"cancel": return "B" if gp else "Esc"
		&"pause": return "B" if gp else "Esc"
		&"journal": return "X" if gp else "J"
		&"finder": return "Y" if gp else "G"
		&"dock": return "Back" if gp else "R"
		&"tabs": return "LB / RB" if gp else "Click"
		&"tab_prev": return "LB" if gp else ""
		&"tab_next": return "RB" if gp else ""
		&"launch": return "A" if gp else "Space"
	return ""


func drive_hint_text() -> String:
	return "LS or D-Pad to drive" if using_gamepad() else "WASD, or hold the mouse, to drive"


func intro_go_text(returning: bool) -> String:
	if using_gamepad():
		return "Press A to continue" if returning else "Press A to start"
	return "Press any key to continue" if returning else "Press any key"


func hud_prompts_text() -> String:
	if using_gamepad():
		return "[LS] Drive · [Y] Find · [X] Journal · [Back] Dock · [B] Pause"
	return "[WASD] Drive · [G] Find · [R] Dock · [J] Journal · [Esc] Pause"


func shop_prompts_text() -> String:
	if using_gamepad():
		return "[LS/D-Pad] Move   ·   [A] Select   ·   [LB/RB] Tabs   ·   [X] Journal   ·   [B] Pause"
	return "[Space] Back to grass   ·   [J] Journal   ·   [Esc] Settings"


func title_prompts_text() -> String:
	if using_gamepad():
		return "[LS/D-Pad] Navigate   ·   [A] Select   ·   [B] Back"
	return "[Click / Enter] Select   ·   [Esc] Back"


func journal_footer_text() -> String:
	if using_gamepad():
		return "[LB/RB] Tabs   ·   [A] Claim   ·   [B / X] Close   ·   Progress carries across Seasons"
	return "Press J or Esc to close  ·  Journal progress carries across Seasons"


func make_bumper_badge(text: String, font: Font) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.custom_minimum_size = Vector2(36, 28)
	lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var s := LabelSettings.new()
	s.font = font
	s.font_size = 13
	s.font_color = Hud.PAPER
	lbl.label_settings = s
	var box := StyleBoxFlat.new()
	box.bg_color = Hud.INK
	box.set_corner_radius_all(9)
	box.set_border_width_all(2)
	box.border_color = Hud.GOLD
	box.content_margin_left = 7
	box.content_margin_right = 7
	box.content_margin_top = 3
	box.content_margin_bottom = 3
	lbl.add_theme_stylebox_override("normal", box)
	lbl.visible = using_gamepad()
	return lbl


# ---------------------------------------------------------------- UI focus navigation

func focus_ring(radius := 18, bright := false) -> StyleBoxFlat:
	var key := radius * 2 + (1 if bright else 0)
	if _focus_ring_cache.has(key):
		return _focus_ring_cache[key]
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	sb.set_corner_radius_all(radius)
	sb.corner_detail = 12
	sb.set_border_width_all(4)
	sb.border_color = Hud.GOLD if bright else Hud.CORAL
	sb.expand_margin_left = 3.0
	sb.expand_margin_right = 3.0
	sb.expand_margin_top = 3.0
	sb.expand_margin_bottom = 3.0
	sb.shadow_color = Color(0.08, 0.08, 0.04, 0.55) if bright else Color(1.0, 0.82, 0.41, 0.55)
	sb.shadow_size = 8
	_focus_ring_cache[key] = sb
	return sb


func prepare_focus_tree(root: Control) -> void:
	if root == null: return
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is BaseButton or n is HSlider:
			var c := n as Control
			c.focus_mode = Control.FOCUS_ALL
			var r := 18
			var bright := false
			if c is Button:
				var sb := c.get_theme_stylebox("normal")
				if sb is StyleBoxFlat:
					var flat := sb as StyleBoxFlat
					r = maxi(8, flat.corner_radius_top_left)
					bright = flat.bg_color.get_luminance() < 0.45 or (flat.bg_color.r > 0.75 and flat.bg_color.g < 0.45)
			c.add_theme_stylebox_override("focus", focus_ring(r, bright))
			if not c.has_meta(&"_gp_focus_wired"):
				c.set_meta(&"_gp_focus_wired", true)
				c.focus_entered.connect(_on_control_focused.bind(c))
		for child in n.get_children():
			stack.append(child)


func _on_control_focused(c: Control) -> void:
	if not is_instance_valid(c): return
	if using_gamepad():
		Sfx.play("click", -24, 1.35)
	var p := c.get_parent()
	while p != null:
		if p is ScrollContainer:
			(p as ScrollContainer).ensure_control_visible(c)
			break
		p = p.get_parent()


func collect_focusables(root: Control) -> Array[Control]:
	var out: Array[Control] = []
	if root == null or not root.is_visible_in_tree(): return out
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n.is_queued_for_deletion(): continue
		if n is Control:
			var c := n as Control
			if not c.visible: continue
			if (c is BaseButton or c is HSlider) and c.focus_mode != Control.FOCUS_NONE:
				if c is BaseButton and (c as BaseButton).disabled:
					pass
				else:
					out.append(c)
		var children := n.get_children()
		for i in range(children.size() - 1, -1, -1):
			stack.append(children[i])
	return out


func is_focus_inside(root: Control) -> bool:
	if root == null: return false
	var vp := root.get_viewport()
	if vp == null: return false
	var cur := vp.gui_get_focus_owner()
	if cur == null or not cur.is_visible_in_tree(): return false
	return cur == root or root.is_ancestor_of(cur)


func ensure_focus(root: Control, preferred: Control = null) -> Control:
	if root == null or not root.is_visible_in_tree(): return null
	prepare_focus_tree(root)
	if is_focus_inside(root):
		return root.get_viewport().gui_get_focus_owner()
	if preferred != null and is_instance_valid(preferred) and preferred.is_visible_in_tree() and preferred.focus_mode != Control.FOCUS_NONE:
		preferred.grab_focus()
		return preferred
	var list := collect_focusables(root)
	if not list.is_empty():
		list[0].grab_focus()
		return list[0]
	return null


## Directional focus movement within root with geometric scoring + wraparound so there are zero dead-ends.
func move_focus(root: Control, dir: Vector2i) -> Control:
	if root == null or not root.is_visible_in_tree() or dir == Vector2i.ZERO:
		return null
	prepare_focus_tree(root)
	var list := collect_focusables(root)
	if list.is_empty(): return null
	var vp := root.get_viewport()
	var cur := vp.gui_get_focus_owner() if vp else null
	if cur == null or not (cur in list):
		list[0].grab_focus()
		return list[0]
	if cur is HSlider and dir.x != 0:
		var sl := cur as HSlider
		var step := sl.step if sl.step > 0.0 else 1.0
		sl.value = clampf(sl.value + float(dir.x) * step, sl.min_value, sl.max_value)
		return sl
	var cur_center := cur.get_global_rect().get_center()
	var dvec := Vector2(dir).normalized()
	var best: Control = null
	var best_score := INF
	for c in list:
		if c == cur: continue
		var delta := c.get_global_rect().get_center() - cur_center
		var along := delta.dot(dvec)
		if along <= 4.0: continue
		var perp := absf(delta.cross(dvec))
		var score := along + perp * 2.4
		if score < best_score:
			best_score = score
			best = c
	if best == null:
		# Wrap around cleanly so navigation never hits a dead-end.
		var worst_along := INF
		for c in list:
			if c == cur: continue
			var delta := c.get_global_rect().get_center() - cur_center
			var along := delta.dot(dvec)
			var perp := absf(delta.cross(dvec))
			var score := along + perp * 0.35
			if score < worst_along:
				worst_along = score
				best = c
	if best != null:
		best.grab_focus()
		return best
	return cur


func activate_focused(root: Control) -> bool:
	if root == null or not root.is_visible_in_tree(): return false
	var vp := root.get_viewport()
	var cur := vp.gui_get_focus_owner() if vp else null
	if cur == null or not (cur == root or root.is_ancestor_of(cur)):
		cur = ensure_focus(root)
	if cur is BaseButton:
		var b := cur as BaseButton
		if not b.disabled:
			b.pressed.emit()
			return true
	return false


## Called from main._process(dt) when a UI root is active to handle left-stick UI repeat navigation.
func poll_stick_nav(dt: float, root: Control) -> void:
	if root == null or not root.is_visible_in_tree():
		_nav_dir = Vector2i.ZERO
		_nav_timer = 0.0
		return
	var stick := _read_left_stick()
	var dir := Vector2i.ZERO
	if absf(stick.x) >= NAV_DEADZONE or absf(stick.y) >= NAV_DEADZONE:
		if absf(stick.x) >= absf(stick.y):
			dir = Vector2i(1 if stick.x > 0.0 else -1, 0)
		else:
			dir = Vector2i(0, 1 if stick.y > 0.0 else -1)
	if dir == Vector2i.ZERO:
		_nav_dir = Vector2i.ZERO
		_nav_timer = 0.0
		return
	if dir != _nav_dir:
		_nav_dir = dir
		_nav_timer = NAV_INITIAL_DELAY
		move_focus(root, dir)
	else:
		_nav_timer -= dt
		if _nav_timer <= 0.0:
			_nav_timer = NAV_REPEAT_DELAY
			move_focus(root, dir)


## Helper for handling discrete gamepad UI buttons (D-pad, A, B, LB/RB) inside any modal or screen.
func handle_ui_button(event: InputEvent, root: Control, on_cancel: Callable = Callable(), on_tab_step: Callable = Callable()) -> bool:
	if root == null or not root.is_visible_in_tree(): return false
	if not (event is InputEventJoypadButton): return false
	var jb := event as InputEventJoypadButton
	if not jb.pressed: return false
	match jb.button_index:
		JOY_BUTTON_DPAD_UP:
			move_focus(root, Vector2i.UP)
			return true
		JOY_BUTTON_DPAD_DOWN:
			move_focus(root, Vector2i.DOWN)
			return true
		JOY_BUTTON_DPAD_LEFT:
			move_focus(root, Vector2i.LEFT)
			return true
		JOY_BUTTON_DPAD_RIGHT:
			move_focus(root, Vector2i.RIGHT)
			return true
		JOY_BUTTON_A:
			activate_focused(root)
			return true
		JOY_BUTTON_B:
			if on_cancel.is_valid():
				on_cancel.call()
			return true
		JOY_BUTTON_LEFT_SHOULDER:
			if on_tab_step.is_valid():
				on_tab_step.call(-1)
				return true
		JOY_BUTTON_RIGHT_SHOULDER:
			if on_tab_step.is_valid():
				on_tab_step.call(1)
				return true
	return false
