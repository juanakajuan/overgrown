class_name Accessibility
## Modular accessibility, Steam Deck readability, particle density,
## high-contrast Grass Finder, and localization (tr()) helpers.
##
## Localization convention:
## Wrap user-facing English UI strings with `Accessibility.t("...")` or `Node.tr("...")`
## (and `Accessibility.tf("...", [args])` for format strings). When no translation catalog
## is loaded in TranslationServer, Godot returns the exact default English string unchanged.

const TEXT_SCALE_FACTORS: Array[float] = [1.0, 1.15, 1.30]
const PARTICLE_DENSITY_FACTORS: Array[float] = [1.0, 0.55, 0.20]

const META_BASE_FONT_SIZE := &"_a11y_base_font_size"


static func text_scale_index() -> int:
	return clampi(int(Settings.get_value(&"ui_text_scale")), 0, TEXT_SCALE_FACTORS.size() - 1)


static func text_scale() -> float:
	return TEXT_SCALE_FACTORS[text_scale_index()]


static func reduced_motion() -> bool:
	return bool(Settings.get_value(&"reduced_motion"))


static func camera_shake_factor() -> float:
	if reduced_motion():
		return 0.0
	return float(Settings.get_value(&"camera_shake")) / 100.0


static func transition_duration(base_sec: float) -> float:
	if reduced_motion():
		return minf(base_sec * 0.35, 0.12)
	return base_sec


static func particle_density_index() -> int:
	return clampi(int(Settings.get_value(&"particle_density")), 0, PARTICLE_DENSITY_FACTORS.size() - 1)


static func particle_scale() -> float:
	return PARTICLE_DENSITY_FACTORS[particle_density_index()]


static func burst_scale() -> float:
	var scale := particle_scale()
	if reduced_motion():
		scale *= 0.45
	return maxf(scale, 0.15)


static func scaled_particle_amount(base_amount: int, is_burst := false) -> int:
	var factor := burst_scale() if is_burst else particle_scale()
	return maxi(1, roundi(float(base_amount) * factor))


static func high_contrast_finder() -> bool:
	return bool(Settings.get_value(&"high_contrast_finder"))


## Localization helper backed by Godot's TranslationServer (equivalent to Object.tr()).
## Returns the default English string unchanged when no translation catalog is active.
static func t(text: String) -> String:
	return TranslationServer.translate(text)


static func tf(text: String, args: Array) -> String:
	return TranslationServer.translate(text) % args


## Scales a base font size while capping huge display titles so headers never clip at 1280x720.
static func scaled_font_size(base_size: int) -> int:
	var factor := text_scale()
	if base_size >= 60:
		factor = minf(factor, 1.08)
	elif base_size >= 40:
		factor = minf(factor, 1.14)
	elif base_size >= 30:
		factor = minf(factor, 1.22)
	return maxi(10, roundi(float(base_size) * factor))


## Updates the stored base font size before re-applying scale (used when responsive layouts
## switch between compact and full base sizes).
static func set_base_font_size(node: Control, base_size: int) -> void:
	if node == null:
		return
	node.set_meta(META_BASE_FONT_SIZE, base_size)
	_apply_node_font_scale(node)


## Recursively scales LabelSettings and Button theme font sizes under `root` without double-scaling.
static func apply_text_scale(root: Node) -> void:
	if root == null:
		return
	if root is Control:
		_apply_node_font_scale(root as Control)
	for child in root.get_children():
		apply_text_scale(child)


static func _apply_node_font_scale(node: Control) -> void:
	if node is Label:
		var lbl := node as Label
		if lbl.label_settings != null:
			var base: int = int(lbl.get_meta(META_BASE_FONT_SIZE, lbl.label_settings.font_size))
			lbl.set_meta(META_BASE_FONT_SIZE, base)
			lbl.label_settings.font_size = scaled_font_size(base)
		elif lbl.has_theme_font_size_override("font_size"):
			var base: int = int(lbl.get_meta(META_BASE_FONT_SIZE, lbl.get_theme_font_size("font_size")))
			lbl.set_meta(META_BASE_FONT_SIZE, base)
			lbl.add_theme_font_size_override("font_size", scaled_font_size(base))
	elif node is Button:
		var btn := node as Button
		if btn.has_theme_font_size_override("font_size"):
			var base: int = int(btn.get_meta(META_BASE_FONT_SIZE, btn.get_theme_font_size("font_size")))
			btn.set_meta(META_BASE_FONT_SIZE, base)
			btn.add_theme_font_size_override("font_size", scaled_font_size(base))


## Adjusts Settings modal dimensions so all 6 tabs and footer actions fit cleanly at 1280x720 and 130% scale.
static func fit_settings_card(card: PanelContainer, vp: Vector2) -> void:
	if card == null or vp.x <= 0.0 or vp.y <= 0.0:
		return
	var s := text_scale()
	var target_w := lerpf(840.0, 980.0, clampf((s - 1.0) / 0.30, 0.0, 1.0))
	var w := clampf(vp.x - 48.0, 760.0, target_w)
	var h := clampf(vp.y - 40.0, 560.0, 680.0)
	card.offset_left = -w * 0.5
	card.offset_right = w * 0.5
	card.offset_top = -h * 0.5
	card.offset_bottom = h * 0.5


## Adjusts pinned HUD controls so 100%, 115%, and 130% Steam Deck text scales never clip or overlap at 1280x720.
static func fit_hud_layout(hud: Hud, vp: Vector2) -> void:
	if hud == null or vp.x <= 0.0 or vp.y <= 0.0:
		return
	var s := text_scale()
	var btn_h := roundi(32.0 * maxf(1.0, 0.88 + 0.22 * (s - 1.0) / 0.30))
	var pad_x := 10 if s > 1.1 else 14

	if hud._settings_btn:
		var w := roundi(118.0 * s)
		hud._settings_btn.offset_right = -18.0
		hud._settings_btn.offset_left = -18.0 - float(w)
		hud._settings_btn.offset_top = 10.0
		hud._settings_btn.offset_bottom = 10.0 + float(btn_h)
		Ui.fill_button(hud._settings_btn, Ui.NIGHT, Ui.PAPER, Ui.R_CONTROL, Vector2(pad_x, 4))

	if hud._journal_btn and hud._settings_btn:
		var w := roundi(154.0 * s)
		var right_edge := hud._settings_btn.offset_left - 8.0
		hud._journal_btn.offset_right = right_edge
		hud._journal_btn.offset_left = right_edge - float(w)
		hud._journal_btn.offset_top = 10.0
		hud._journal_btn.offset_bottom = 10.0 + float(btn_h)
		Ui.fill_button(hud._journal_btn, Ui.NIGHT, Ui.PAPER, Ui.R_CONTROL, Vector2(pad_x, 4))

	if hud._fps_label and hud._journal_btn:
		var fps_w := roundi(86.0 * minf(s, 1.05))
		var right_edge := hud._journal_btn.offset_left - 8.0
		hud._fps_label.offset_right = right_edge
		hud._fps_label.offset_left = right_edge - float(fps_w)
		hud._fps_label.offset_top = 14.0
		hud._fps_label.offset_bottom = 14.0 + float(btn_h - 4)

	var top_bar_clear := 10.0 + float(btn_h) + 8.0
	if hud._top_right_stack:
		hud._top_right_stack.offset_top = top_bar_clear
		hud._top_right_stack.offset_bottom = top_bar_clear
		var stack_w := roundi(292.0 * minf(s, 1.18))
		hud._top_right_stack.offset_left = -24.0 - float(stack_w)

	if hud._progress_label:
		var label_h := roundi(28.0 * minf(s, 1.25))
		hud._progress_label.offset_left = -145.0
		hud._progress_label.offset_right = 145.0
		hud._progress_label.offset_top = 18.0
		hud._progress_label.offset_bottom = 18.0 + float(label_h)

	if hud._progress_bar and hud._progress_label:
		var bar_top := maxf(54.0, hud._progress_label.offset_bottom + 4.0)
		hud._progress_bar.offset_top = bar_top
		hud._progress_bar.offset_bottom = bar_top + 14.0

	if hud._season_badge and hud._progress_bar:
		var badge_top := maxf(74.0, hud._progress_bar.offset_bottom + 4.0)
		hud._season_badge.offset_top = badge_top
		hud._season_badge.offset_bottom = minf(104.0, badge_top + 26.0)

	if hud._finder_btn:
		var fw := roundi(166.0 * s)
		var fh := roundi(38.0 * maxf(1.0, 0.90 + 0.24 * (s - 1.0) / 0.30))
		hud._finder_btn.offset_right = -24.0
		hud._finder_btn.offset_left = -24.0 - float(fw)
		hud._finder_btn.offset_bottom = -28.0
		hud._finder_btn.offset_top = -28.0 - float(fh)

	# Keep bottom-left prompts on their own vertical band below the centered battery bar at 1280x720.
	if hud._play_prompts and hud._battery_bar and hud._battery_icon:
		if s > 1.05 and vp.x <= 1360.0:
			hud._battery_bar.offset_top = -78.0
			hud._battery_bar.offset_bottom = -60.0
			hud._battery_icon.offset_top = -84.0
			hud._battery_icon.offset_bottom = -54.0
			hud._play_prompts.offset_bottom = -12.0
			hud._play_prompts.offset_top = -46.0
		else:
			hud._battery_bar.offset_top = -56.0
			hud._battery_bar.offset_bottom = -38.0
			hud._battery_icon.offset_top = -62.0
			hud._battery_icon.offset_bottom = -32.0
			hud._play_prompts.offset_bottom = -20.0
			hud._play_prompts.offset_top = -50.0

	if hud._shop_panel:
		hud._shop_panel.offset_top = top_bar_clear + 2.0
		if s > 1.05:
			var shop_w := clampf(vp.x * 0.51, 610.0, 720.0)
			hud._shop_panel.offset_left = -shop_w - 24.0
			hud._shop_panel.offset_right = -24.0
			if hud.buddy_panel:
				var buddy_w := clampf(vp.x - shop_w - 72.0, 400.0, 540.0)
				hud.buddy_panel.offset_left = 24.0
				hud.buddy_panel.offset_right = 24.0 + buddy_w
				hud.buddy_panel.offset_top = top_bar_clear + 2.0
		elif hud.buddy_panel:
			hud.buddy_panel.offset_top = top_bar_clear + 2.0

	if hud._settings_menu:
		hud._settings_menu.apply_layout(vp)
