class_name Contracts
extends RefCounted
## Optional rotating mowing contracts offered at the dock.
## Keeps all board generation, trip progress tracking, rewards, and UI builders self-contained.

const BOARD_SIZE := 3
const WALL_MARGIN := 0.04
const IDLE_SPEED := 0.22
const IDLE_GRACE := 0.75

var board: Array[Dictionary] = []
var active_id := ""
var board_lawn := ""
var completed_count := 0
var rotation_seed := 1
var last_completed: Dictionary = {}

var _trip_start_progress := 0.0
var _trip_start_coins := 0.0
var _trip_gold_area := 0.0
var _trip_hazards := 0
var _trip_flow_hold := 0.0
var _trip_move_streak := 0.0
var _trip_idle_time := 0.0
var _trip_bumped := false
var _trip_elapsed := 0.0


func _init() -> void:
	reset()


func reset() -> void:
	board.clear()
	active_id = ""
	board_lawn = ""
	completed_count = 0
	rotation_seed = 1
	last_completed.clear()
	_reset_trip_metrics(0.0, 0.0)


func on_season_changed() -> void:
	board.clear()
	active_id = ""
	board_lawn = ""
	last_completed.clear()
	rotation_seed += 1
	_reset_trip_metrics(0.0, 0.0)


func _reset_trip_metrics(progress: float, coins: float) -> void:
	_trip_start_progress = progress
	_trip_start_coins = coins
	_trip_gold_area = 0.0
	_trip_hazards = 0
	_trip_flow_hold = 0.0
	_trip_move_streak = 0.0
	_trip_idle_time = 0.0
	_trip_bumped = false
	_trip_elapsed = 0.0


func ensure_board(lawn_id: String, lawn_progress := 0.0, force := false) -> void:
	if not force and board_lawn == lawn_id and board.size() == BOARD_SIZE and not _all_completed():
		return
	board_lawn = lawn_id
	rotation_seed += 1
	var active := get_active()
	var keep_active := not force and not active.is_empty() and str(active.get("lawn_id", "")) == lawn_id and not bool(active.get("completed", false))
	board = _generate_board(lawn_id, lawn_progress, rotation_seed)
	if keep_active:
		board[0] = active.duplicate(true)
		active_id = str(active.get("id", ""))
	elif not _has_id(active_id):
		active_id = ""


func rotate_board(lawn_id: String, lawn_progress := 0.0) -> void:
	ensure_board(lawn_id, lawn_progress, true)


func _all_completed() -> bool:
	if board.is_empty(): return true
	for c in board:
		if not bool(c.get("completed", false)): return false
	return true


func _has_id(id: String) -> bool:
	if id.is_empty(): return false
	for c in board:
		if str(c.get("id", "")) == id: return true
	return false


func get_active() -> Dictionary:
	if active_id.is_empty(): return {}
	for c in board:
		if str(c.get("id", "")) == active_id: return c
	return {}


func has_active() -> bool:
	var c := get_active()
	return not c.is_empty() and not bool(c.get("completed", false))


func accept_index(index: int) -> bool:
	if index < 0 or index >= board.size(): return false
	var c := board[index]
	if bool(c.get("completed", false)): return false
	var id := str(c.get("id", ""))
	if active_id == id:
		active_id = ""
		return true
	active_id = id
	c["progress"] = 0.0
	c["failed"] = false
	return true


func accept_id(id: String) -> bool:
	for i in board.size():
		if str(board[i].get("id", "")) == id:
			if bool(board[i].get("completed", false)): return false
			active_id = id
			board[i]["progress"] = 0.0
			board[i]["failed"] = false
			return true
	return false


func clear_active() -> void:
	active_id = ""


func begin_trip(lawn_progress: float, trip_coins := 0.0) -> void:
	_reset_trip_metrics(lawn_progress, trip_coins)
	var c := get_active()
	if not c.is_empty() and not bool(c.get("completed", false)):
		c["progress"] = 0.0
		c["failed"] = false


func record_mowed(gold_area: float) -> void:
	if gold_area > 0.0:
		_trip_gold_area += gold_area


func record_hazard(count := 1) -> void:
	if count > 0:
		_trip_hazards += count


func tick_trip(dt: float, mower: Mower, lawn: Lawn, flow: float, trip_coins: float) -> Dictionary:
	var c := get_active()
	if c.is_empty() or bool(c.get("completed", false)): return {}
	if str(c.get("lawn_id", "")) != Game.lawn_id: return {}
	_trip_elapsed += dt
	var speed := mower.velocity.length()
	var at := mower.ground()
	if _detect_wall_bump(at, mower, lawn):
		_trip_bumped = true

	var flow_mult := 1.0 + flow
	var kind := str(c.get("kind", ""))
	var target := maxf(0.001, float(c.get("target", 1.0)))
	var threshold := float(c.get("threshold", 1.8))

	match kind:
		"single_trip_clear":
			var gained := maxf(0.0, lawn.progress() - _trip_start_progress)
			c["progress"] = minf(gained, target)
		"flow_streak":
			if flow_mult >= threshold - 0.02:
				_trip_flow_hold += dt
			else:
				_trip_flow_hold = maxf(0.0, _trip_flow_hold - dt * 0.5)
			c["progress"] = minf(_trip_flow_hold, target)
		"clean_gold":
			if _trip_bumped:
				c["failed"] = true
			else:
				c["progress"] = minf(_trip_gold_area, target)
		"clear_hazards":
			c["progress"] = minf(float(_trip_hazards), target)
		"zero_idle":
			if _trip_elapsed > IDLE_GRACE and speed < IDLE_SPEED:
				_trip_idle_time += dt
				if _trip_idle_time > 0.45:
					c["failed"] = true
			elif speed >= IDLE_SPEED:
				_trip_idle_time = 0.0
				if not bool(c.get("failed", false)):
					_trip_move_streak += dt
					c["progress"] = minf(_trip_move_streak, target)
		"trip_coins":
			var earned := maxf(0.0, trip_coins - _trip_start_coins)
			c["progress"] = minf(earned, target)

	if not bool(c.get("failed", false)) and float(c.get("progress", 0.0)) >= target - 0.0005:
		return complete_active()
	return {}


func _detect_wall_bump(at: Vector2, mower: Mower, lawn: Lawn) -> bool:
	if mower.velocity.length() < 0.08 and mower.want.length() < 0.1:
		return false
	var lim := lawn.half - 0.42
	if absf(at.x) >= lim - WALL_MARGIN or absf(at.y) >= lim - WALL_MARGIN:
		return true
	for o in lawn.obstacles:
		var gap := o.z * 0.86 + Mower.BODY_RADIUS * 0.8 + WALL_MARGIN
		if at.distance_to(Vector2(o.x, o.y)) <= gap:
			return true
	return false


func complete_active() -> Dictionary:
	var c := get_active()
	if c.is_empty() or bool(c.get("completed", false)): return {}
	c["progress"] = float(c.get("target", 1.0))
	c["failed"] = false
	c["completed"] = true
	completed_count += 1
	var reward_coins := int(c.get("reward_coins", 0))
	var reward_seeds := int(c.get("reward_seeds", 0))
	if reward_coins > 0:
		Game.add_coins(float(reward_coins))
	if reward_seeds > 0:
		Game.prestige.tokens += reward_seeds
		Game.prestige.total_tokens_earned += reward_seeds
		Game.prestige_changed.emit()
	last_completed = c.duplicate(true)
	active_id = ""
	return last_completed


func force_preview_progress(percent: int) -> void:
	if board.is_empty():
		ensure_board(Game.lawn_id, 0.0)
	if not has_active():
		for i in board.size():
			if not bool(board[i].get("completed", false)):
				accept_index(i)
				break
	var c := get_active()
	if c.is_empty(): return
	var ratio := clampf(float(percent) / 100.0, 0.0, 0.99)
	c["progress"] = float(c.get("target", 1.0)) * ratio
	c["failed"] = false


func progress_ratio(c: Dictionary) -> float:
	if c.is_empty(): return 0.0
	var target := maxf(0.001, float(c.get("target", 1.0)))
	return clampf(float(c.get("progress", 0.0)) / target, 0.0, 1.0)


static func progress_text(c: Dictionary) -> String:
	if c.is_empty(): return ""
	if bool(c.get("completed", false)): return "Completed"
	if bool(c.get("failed", false)): return "Failed this trip · retry next"
	var p := float(c.get("progress", 0.0))
	var t := float(c.get("target", 1.0))
	match str(c.get("kind", "")):
		"single_trip_clear":
			return "%.1f%% / %.1f%%" % [p * 100.0, t * 100.0]
		"flow_streak", "zero_idle":
			return "%.1fs / %.0fs" % [p, t]
		"clean_gold":
			return "%.1f / %.1f m²" % [p, t]
		"clear_hazards":
			return "%d / %d" % [int(p), int(t)]
		"trip_coins":
			return "%d / %d" % [roundi(p), roundi(t)]
		_:
			return "%d%%" % roundi(clampf(p / maxf(0.001, t), 0.0, 1.0) * 100.0)


static func reward_text(c: Dictionary) -> String:
	var coins := int(c.get("reward_coins", 0))
	var seeds := int(c.get("reward_seeds", 0))
	if seeds > 0:
		return "+%d  ·  +%d Seed" % [coins, seeds]
	return "+%d" % coins


static func tier_label(tier: String) -> String:
	match tier:
		"hard": return "HARD"
		"medium": return "MEDIUM"
		_: return "STANDARD"


func _generate_board(lawn_id: String, lawn_progress: float, seed_val: int) -> Array[Dictionary]:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s:%d:%d:%d" % [lawn_id, seed_val, completed_count, Game.prestige.season])
	var tier_mult := 1.0 if lawn_id == "front" else (3.0 if lawn_id == "orchard" else 6.5)
	var prog_scale := 1.0 + 0.14 * float(Game.levels[&"blades"] + Game.levels[&"battery"])
	var coin_base := roundi(140.0 * tier_mult * Game.coin_multiplier() * (1.0 + 0.08 * float(completed_count)))
	var late_seed := lawn_id != "front" or Game.orchard_unlocked or Game.prestige.season > 1 or completed_count >= 2
	var remaining := maxf(0.02, 1.0 - lawn_progress)
	var clear_easy := minf(remaining * 0.65, clampf(0.04 + 0.01 * float(Game.levels[&"blades"]), 0.04, 0.10))
	var clear_hard := minf(remaining * 0.85, clampf(0.09 + 0.015 * float(Game.levels[&"blades"]), 0.09, 0.18))
	var flow_cap := 1.0 + Game.max_flow()
	var flow_med := minf(flow_cap, 1.8)
	var flow_hard := minf(flow_cap, 2.0)

	var hazard_title := "Brush Buster" if lawn_id == "front" else ("Bramble Harvest" if lawn_id == "orchard" else "Reed Reaper")
	var hazard_desc_unit := "brush pile" if lawn_id == "front" else ("fallen apples / brambles" if lawn_id == "orchard" else "tall reeds")
	var hazard_target := 1.0 if lawn_id == "front" else 3.0

	var easy_pool: Array[Dictionary] = [
		{
			kind = "single_trip_clear",
			tier = "easy",
			title = "Clean Sweep",
			desc = "Clear %.0f%% of %s in a single trip" % [clear_easy * 100.0, Game.lawn_title(lawn_id)],
			icon = "fan",
			target = snappedf(clear_easy, 0.01),
			threshold = 0.0,
			reward_coins = coin_base,
			reward_seeds = 0,
		},
		{
			kind = "zero_idle",
			tier = "easy",
			title = "Zero-Idle Sprint",
			desc = "Keep mowing without stopping for 12s",
			icon = "speedometer",
			target = 12.0,
			threshold = 0.0,
			reward_coins = roundi(coin_base * 1.15),
			reward_seeds = 0,
		},
		{
			kind = "trip_coins",
			tier = "easy",
			title = "Mulch Rush",
			desc = "Earn %d coins in a single trip" % roundi(90.0 * tier_mult * prog_scale),
			icon = "coins",
			target = float(roundi(90.0 * tier_mult * prog_scale)),
			threshold = 0.0,
			reward_coins = roundi(coin_base * 1.1),
			reward_seeds = 0,
		},
	]

	var med_pool: Array[Dictionary] = [
		{
			kind = "flow_streak",
			tier = "medium",
			title = "Flow Rhythm",
			desc = "Keep flow streak ≥ %.1f× for 10s" % flow_med,
			icon = "lightning",
			target = 10.0,
			threshold = flow_med,
			reward_coins = roundi(coin_base * 1.65),
			reward_seeds = 0,
		},
		{
			kind = "clear_hazards",
			tier = "medium",
			title = hazard_title,
			desc = "Clear %d %s in one trip" % [int(hazard_target), hazard_desc_unit],
			icon = "plant",
			target = hazard_target,
			threshold = 0.0,
			reward_coins = roundi(coin_base * 1.75),
			reward_seeds = 0,
		},
		{
			kind = "clean_gold",
			tier = "medium",
			title = "Golden Line",
			desc = "Cut 1.5 m² of golden grass without bumping a wall",
			icon = "knife",
			target = 1.5,
			threshold = 0.0,
			reward_coins = roundi(coin_base * 1.8),
			reward_seeds = 0,
		},
	]

	var hard_pool: Array[Dictionary] = [
		{
			kind = "flow_streak",
			tier = "hard",
			title = "Overdrive Mastery",
			desc = "Keep flow streak ≥ %.1f× for 15s" % flow_hard,
			icon = "lightning",
			target = 15.0,
			threshold = flow_hard,
			reward_coins = roundi(coin_base * 2.6),
			reward_seeds = 1 if late_seed else 0,
		},
		{
			kind = "clean_gold",
			tier = "hard",
			title = "Untouched Gold",
			desc = "Cut 2.5 m² of golden grass without bumping a wall",
			icon = "knife",
			target = 2.5,
			threshold = 0.0,
			reward_coins = roundi(coin_base * 2.8),
			reward_seeds = 1 if late_seed else 0,
		},
		{
			kind = "single_trip_clear",
			tier = "hard",
			title = "Marathon Cut",
			desc = "Clear %.0f%% of %s in one trip" % [clear_hard * 100.0, Game.lawn_title(lawn_id)],
			icon = "fan",
			target = snappedf(clear_hard, 0.01),
			threshold = 0.0,
			reward_coins = roundi(coin_base * 2.7),
			reward_seeds = 1 if late_seed else 0,
		},
	]

	var chosen: Array[Dictionary] = []
	var used_kinds: Array[String] = []
	for pool_idx in 3:
		var pool: Array[Dictionary] = [easy_pool, med_pool, hard_pool][pool_idx]
		var start := rng.randi_range(0, pool.size() - 1)
		var picked: Dictionary = pool[start].duplicate(true)
		for offset in pool.size():
			var cand: Dictionary = pool[(start + offset) % pool.size()]
			if str(cand.kind) not in used_kinds:
				picked = cand.duplicate(true)
				break
		used_kinds.append(str(picked.kind))
		picked["id"] = "%s_%s_%d_%d" % [lawn_id, str(picked.kind), seed_val, pool_idx]
		picked["lawn_id"] = lawn_id
		picked["progress"] = 0.0
		picked["failed"] = false
		picked["completed"] = false
		chosen.append(picked)
	return chosen


func to_dict() -> Dictionary:
	var out_board: Array[Dictionary] = []
	for c in board:
		out_board.append(c.duplicate(true))
	return {
		board = out_board,
		active_id = active_id,
		board_lawn = board_lawn,
		completed_count = completed_count,
		rotation_seed = rotation_seed,
	}


func from_dict(raw: Variant) -> void:
	reset()
	if raw is not Dictionary: return
	completed_count = maxi(0, int(raw.get("completed_count", 0)))
	rotation_seed = maxi(1, int(raw.get("rotation_seed", 1)))
	board_lawn = str(raw.get("board_lawn", ""))
	var raw_board: Variant = raw.get("board", [])
	if raw_board is Array:
		for item in raw_board:
			if item is Dictionary and item.has_all(["id", "kind", "title", "target"]):
				board.append({
					id = str(item.get("id", "")),
					kind = str(item.get("kind", "")),
					tier = str(item.get("tier", "easy")),
					lawn_id = str(item.get("lawn_id", board_lawn if board_lawn != "" else "front")),
					title = str(item.get("title", "Contract")),
					desc = str(item.get("desc", "")),
					icon = str(item.get("icon", "fan")),
					target = maxf(0.001, float(item.get("target", 1.0))),
					threshold = float(item.get("threshold", 0.0)),
					reward_coins = maxi(0, int(item.get("reward_coins", 0))),
					reward_seeds = maxi(0, int(item.get("reward_seeds", 0))),
					progress = maxf(0.0, float(item.get("progress", 0.0))),
					failed = bool(item.get("failed", false)),
					completed = bool(item.get("completed", false)),
				})
	var saved_active := str(raw.get("active_id", ""))
	if _has_id(saved_active):
		active_id = saved_active


# ---------------------------------------------------------------- UI helpers (used by Hud)

static func build_hud_tracker(hud: Hud, parent: Control) -> Dictionary:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", hud._box(Color(0.11, 0.13, 0.08, 0.80), 18, Vector2(14, 9), 10))
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud._pin(panel, parent, Vector2(1, 0), Vector2(-344, 126), Vector2(300, 88))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(col)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(top)
	var title := hud._label("Contract", hud._strong, 15, Hud.GOLD)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	top.add_child(title)
	var status := hud._label("", hud._strong, 14, Hud.PAPER)
	top.add_child(status)
	var desc := hud._label("", hud._body, 13, Hud.PAPER_DIM)
	desc.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	col.add_child(desc)
	var bar := Hud.Bar.new()
	bar.custom_minimum_size = Vector2(0, 10)
	bar.color = Hud.GOLD
	col.add_child(bar)
	panel.visible = false
	return {panel = panel, title = title, status = status, desc = desc, bar = bar}


static func update_hud_tracker(ui: Dictionary) -> void:
	if ui.is_empty(): return
	var panel: PanelContainer = ui.panel
	var c := Game.contracts.get_active()
	var show := not c.is_empty() and not bool(c.get("completed", false)) and str(c.get("lawn_id", "")) == Game.lawn_id
	panel.visible = show
	if not show: return
	var failed := bool(c.get("failed", false))
	(ui.title as Label).text = str(c.get("title", "Contract"))
	var st: Label = ui.status
	st.text = Contracts.progress_text(c)
	st.label_settings.font_color = Hud.CORAL if failed else Hud.PAPER
	(ui.desc as Label).text = str(c.get("desc", ""))
	var bar: Hud.Bar = ui.bar
	bar.value = Game.contracts.progress_ratio(c)
	bar.color = Hud.CORAL if failed else Hud.GOLD


static func build_dock_panel(hud: Hud, on_accept: Callable, on_rotate: Callable) -> Dictionary:
	var box := VBoxContainer.new()
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 10)
	box.visible = false
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	box.add_child(head)
	var summary := hud._label("", hud._strong, 17, Hud.LEAF)
	summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(summary)
	var rotate_btn := Button.new()
	rotate_btn.text = "New Board"
	rotate_btn.focus_mode = Control.FOCUS_NONE
	rotate_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	rotate_btn.add_theme_font_override("font", hud._strong)
	rotate_btn.add_theme_font_size_override("font_size", 15)
	for s: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		rotate_btn.add_theme_color_override(s, Hud.INK)
	rotate_btn.add_theme_stylebox_override("normal", hud._box(Hud.PAPER_DIM, 14, Vector2(14, 5)))
	rotate_btn.add_theme_stylebox_override("hover", hud._box(Hud.GOLD, 14, Vector2(14, 5)))
	rotate_btn.add_theme_stylebox_override("pressed", hud._box(Hud.GOLD.darkened(0.1), 14, Vector2(14, 5)))
	rotate_btn.pressed.connect(on_rotate)
	head.add_child(rotate_btn)

	var list := VBoxContainer.new()
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 10)
	box.add_child(list)
	var cards: Array[Dictionary] = []
	for i in BOARD_SIZE:
		var b := Button.new()
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.size_flags_vertical = Control.SIZE_EXPAND_FILL
		b.focus_mode = Control.FOCUS_NONE
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var m := MarginContainer.new()
		m.set_anchors_preset(Control.PRESET_FULL_RECT)
		m.mouse_filter = Control.MOUSE_FILTER_IGNORE
		for s: String in ["margin_left", "margin_right"]: m.add_theme_constant_override(s, 16)
		for s: String in ["margin_top", "margin_bottom"]: m.add_theme_constant_override(s, 10)
		b.add_child(m)
		var col := VBoxContainer.new()
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_theme_constant_override("separation", 4)
		m.add_child(col)
		var top := HBoxContainer.new()
		top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top.add_theme_constant_override("separation", 8)
		col.add_child(top)
		var icon := hud._icon("fan", 24, Hud.CORAL)
		top.add_child(icon)
		var title := hud._label("", hud._strong, 19, Hud.INK)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(title)
		var tier := hud._label("STANDARD", hud._strong, 12, Hud.INK)
		tier.add_theme_stylebox_override("normal", hud._box(Hud.PAPER_DIM, 8, Vector2(8, 2)))
		top.add_child(tier)
		var desc := hud._label("", hud._body, 15, Hud.INK_SOFT)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(desc)
		var gap := Control.new()
		gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
		gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(gap)
		var bottom := HBoxContainer.new()
		bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bottom.add_theme_constant_override("separation", 8)
		col.add_child(bottom)
		var reward := hud._label("", hud._strong, 17, Hud.LEAF)
		reward.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bottom.add_child(reward)
		var action := hud._label("Accept", hud._strong, 16, Hud.CORAL)
		bottom.add_child(action)
		var idx := i
		b.pressed.connect(func() -> void: on_accept.call(idx))
		b.mouse_entered.connect(func() -> void: Sfx.play("click", -20, 1.3))
		list.add_child(b)
		cards.append({button = b, icon = icon, title = title, tier = tier, desc = desc, reward = reward, action = action, content = m})
	return {box = box, summary = summary, rotate_btn = rotate_btn, cards = cards}


static func refresh_dock_panel(hud: Hud, ui: Dictionary, lawn_progress: float) -> void:
	if ui.is_empty(): return
	Game.contracts.ensure_board(Game.lawn_id, lawn_progress)
	var active := Game.contracts.get_active()
	var active_text := "Tracking: %s" % str(active.get("title", "")) if not active.is_empty() else "Pick an optional challenge"
	(ui.summary as Label).text = "%s  ·  Completed: %d" % [active_text, Game.contracts.completed_count]
	var cards: Array = ui.cards
	for i in cards.size():
		var card: Dictionary = cards[i]
		var b: Button = card.button
		if i >= Game.contracts.board.size():
			b.visible = false
			continue
		b.visible = true
		var c: Dictionary = Game.contracts.board[i]
		var is_done := bool(c.get("completed", false))
		var is_active := str(c.get("id", "")) == Game.contracts.active_id and not is_done
		(card.icon as TextureRect).texture = load("res://assets/icons/%s.svg" % str(c.get("icon", "fan")))
		(card.title as Label).text = str(c.get("title", ""))
		(card.desc as Label).text = str(c.get("desc", ""))
		(card.reward as Label).text = "Reward: " + Contracts.reward_text(c)
		var tier_str := str(c.get("tier", "easy"))
		var tier_lbl: Label = card.tier
		tier_lbl.text = Contracts.tier_label(tier_str)
		var tier_bg := Hud.CORAL if tier_str == "hard" else (Hud.GOLD if tier_str == "medium" else Hud.PAPER_DIM)
		tier_lbl.label_settings.font_color = Hud.PAPER if tier_str == "hard" else Hud.INK
		tier_lbl.add_theme_stylebox_override("normal", hud._box(tier_bg, 8, Vector2(8, 2)))
		var act_lbl: Label = card.action
		if is_done:
			act_lbl.text = "Completed ✓"
			act_lbl.label_settings.font_color = Hud.LEAF
		elif is_active:
			act_lbl.text = "Tracking ✓"
			act_lbl.label_settings.font_color = Hud.LEAF
		else:
			act_lbl.text = "Accept"
			act_lbl.label_settings.font_color = Hud.CORAL
		(card.content as Control).modulate.a = 0.58 if is_done else 1.0
		var normal := hud._box(Color("fffaf0") if not is_done else Hud.PAPER_DIM, 20, Vector2.ZERO, 7 if not is_done else 0)
		if is_active:
			normal.set_border_width_all(3)
			normal.border_color = Hud.LEAF
		var hover := normal.duplicate() as StyleBoxFlat
		if not is_done:
			hover.set_border_width_all(3)
			hover.border_color = Hud.LEAF if is_active else Hud.CORAL
		b.add_theme_stylebox_override("normal", normal)
		b.add_theme_stylebox_override("hover", hover)
		b.add_theme_stylebox_override("pressed", hover)
		b.mouse_default_cursor_shape = Control.CURSOR_ARROW if is_done else Control.CURSOR_POINTING_HAND
