class_name Achievements
extends RefCounted
## In-game Steam-ready Achievements & Trophy Shelf.
## Keeps all 18 milestone definitions, unlock triggers, persistence,
## non-blocking gold toast popup, and Garden Journal Trophy Shelf UI self-contained.

const CATEGORIES: Array[Dictionary] = [
	{id = &"lawns", label = "Lawns", color = Color("e2f0cb")},
	{id = &"mowing", label = "First Steps", color = Color("ffe8b8")},
	{id = &"skill", label = "Fieldcraft", color = Color("ccf2ed")},
	{id = &"style", label = "Style", color = Color("f4d9ce")},
	{id = &"mastery", label = "Mastery", color = Color("e7dcf7")},
]

## Ordered catalog of all 18 Steam-ready achievements.
const CATALOG: Array[Dictionary] = [
	{id = &"first_cut", title = "First Cut", desc = "Mow your very first patch of overgrown grass.", category = &"mowing", icon = "fan", target = 1},
	{id = &"front_restored", title = "Front Lawn Restored", desc = "Restore the Front Lawn to 97%.", category = &"lawns", icon = "house"},
	{id = &"orchard_harvest", title = "Orchard Harvest", desc = "Restore the Orchard to 97%.", category = &"lawns", icon = "plant"},
	{id = &"pond_restored", title = "Pond Restored", desc = "Restore The Pond to 97%.", category = &"lawns", icon = "plant"},
	{id = &"greenhouse_finale", title = "Greenhouse Grand Finale", desc = "Restore The Greenhouse to 97%.", category = &"lawns", icon = "plant"},
	{id = &"all_lawns_complete", title = "All 4 Lawns Complete", desc = "Restore all four lawns in a single season.", category = &"lawns", icon = "coins", target = 4},
	{id = &"zero_bump_trip", title = "Zero-Bump Trip", desc = "Complete a mowing trip without bumping a wall or obstacle.", category = &"skill", icon = "speedometer"},
	{id = &"flow_master", title = "Flow Master", desc = "Reach maximum Flow multiplier during a mowing trip.", category = &"skill", icon = "lightning"},
	{id = &"bramble_buster", title = "Bramble Buster", desc = "Slice through 5 dense Orchard bramble patches.", category = &"skill", icon = "knife", target = 5},
	{id = &"reed_runner", title = "Reed Runner", desc = "Harvest 5 tall marsh reeds along The Pond.", category = &"skill", icon = "plant", target = 5},
	{id = &"solar_powered", title = "Solar Powered", desc = "Recharge your battery on a Greenhouse solar pad.", category = &"skill", icon = "battery-charging"},
	{id = &"weatherproof", title = "Weatherproof", desc = "Keep mowing through Gentle Rain.", category = &"skill", icon = "lightning"},
	{id = &"buddy_squad", title = "Buddy Squad", desc = "Own both buddies and customize a buddy's look.", category = &"style", icon = "robot", target = 2},
	{id = &"fashionista", title = "Fashionista", desc = "Equip both a custom mower paint and an antenna topper.", category = &"style", icon = "coins", target = 2},
	{id = &"contract_pro", title = "Contract Pro", desc = "Complete 3 Mowing Contracts.", category = &"mastery", icon = "coins", target = 3},
	{id = &"collector", title = "Collector", desc = "Complete any category in the Garden Journal.", category = &"mastery", icon = "magnifying-glass"},
	{id = &"shutterbug", title = "Shutterbug", desc = "Capture a snapshot in Photo Mode.", category = &"mastery", icon = "magnifying-glass"},
	{id = &"next_season", title = "Next Season", desc = "Advance to Season 2 or beyond.", category = &"mastery", icon = "plant"},
]

const TOAST_HOLD_SEC := 3.6
const WALL_MARGIN := 0.04

var unlocked: Dictionary[StringName, bool] = {}
var unlocked_at: Dictionary[StringName, int] = {}
var counters: Dictionary[StringName, int] = {
	&"brambles": 0,
	&"reeds": 0,
	&"snapshots": 0,
}

var _catalog_map: Dictionary[StringName, Dictionary] = {}
var _trip_bumped := false
var _trip_mowed := 0.0
var _trip_active := false


## Gold medal emblem for unlocked trophies, or a muted silhouette for locked ones.
class TrophyMedal extends Control:
	var earned := false
	var icon_name := "coins"

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.44
		if earned:
			# Ribbon tails
			var tail_l := PackedVector2Array([
				c + Vector2(-r * 0.50, r * 0.52),
				c + Vector2(-r * 0.72, r * 1.02),
				c + Vector2(-r * 0.30, r * 0.86),
				c + Vector2(-r * 0.10, r * 1.04),
				c + Vector2(-r * 0.05, r * 0.58),
			])
			var tail_r := PackedVector2Array([
				c + Vector2(r * 0.50, r * 0.52),
				c + Vector2(r * 0.72, r * 1.02),
				c + Vector2(r * 0.30, r * 0.86),
				c + Vector2(r * 0.10, r * 1.04),
				c + Vector2(r * 0.05, r * 0.58),
			])
			draw_colored_polygon(tail_l, Ui.CORAL)
			draw_colored_polygon(tail_r, Ui.CORAL.darkened(0.14))
			# Medal drop shadow & outer rim
			draw_circle(c + Vector2(0, 2.5), r, Color(0.12, 0.09, 0.03, 0.25), true, -1, true)
			draw_circle(c, r, Color("c4851d"), true, -1, true)
			draw_circle(c, r * 0.86, Ui.GOLD, true, -1, true)
			draw_arc(c, r * 0.74, 0.0, TAU, 28, Color(1, 0.98, 0.86, 0.72), 1.8, true)
			# Center five-point star
			var star := PackedVector2Array()
			for i in 10:
				var a := -PI * 0.5 + i * PI / 5.0
				var sr := r * (0.46 if i % 2 == 0 else 0.20)
				star.append(c + Vector2(cos(a), sin(a)) * sr)
			draw_colored_polygon(star, Color("9a5f0c"))
			var inner_star := PackedVector2Array()
			for i in 10:
				var a := -PI * 0.5 + i * PI / 5.0
				var sr := r * (0.36 if i % 2 == 0 else 0.16)
				inner_star.append(c + Vector2(cos(a), sin(a)) * sr)
			draw_colored_polygon(inner_star, Color("fff3c4"))
		else:
			draw_circle(c, r, Color("cfc2a8"), true, -1, true)
			draw_circle(c, r * 0.80, Color("70725f"), true, -1, true)
			draw_arc(c, r * 0.62, 0.0, TAU, 24, Color(0.95, 0.93, 0.86, 0.22), 1.5, true)
			# Minimal padlock silhouette
			var body_rect := Rect2(c + Vector2(-r * 0.26, -r * 0.04), Vector2(r * 0.52, r * 0.40))
			draw_rect(body_rect, Ui.PAPER_DIM, true)
			draw_arc(c + Vector2(0, -r * 0.04), r * 0.17, PI, TAU, 16, Ui.PAPER_DIM, 2.2, true)


## Non-blocking gold Achievement Unlocked toast popup with queue support.
class ToastOverlay extends Control:
	var _panel: PanelContainer
	var _medal: TrophyMedal
	var _title: Label
	var _desc: Label
	var _queue: Array[StringName] = []
	var _showing := false
	var _active_id: StringName = &""
	var _tween: Tween

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_build()

	func _build() -> void:
		_panel = PanelContainer.new()
		var box := Ui.box(Color("fff8e3"), Ui.R_CARD, Vector2(18, 12), 18)
		box.set_border_width_all(2)
		box.border_color = Color("d49a2a")
		_panel.add_theme_stylebox_override("panel", box)
		_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_panel.anchor_left = 0.5
		_panel.anchor_right = 0.5
		_panel.anchor_top = 0.0
		_panel.anchor_bottom = 0.0
		_panel.offset_left = -225.0
		_panel.offset_right = 225.0
		_panel.offset_top = 18.0
		_panel.offset_bottom = 100.0
		_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
		_panel.pivot_offset = Vector2(225.0, 41.0)
		_panel.visible = false
		_panel.modulate.a = 0.0
		add_child(_panel)

		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_panel.add_child(row)

		_medal = TrophyMedal.new()
		_medal.earned = true
		_medal.custom_minimum_size = Vector2(48, 48)
		_medal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		_medal.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(_medal)

		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		col.add_theme_constant_override("separation", 2)
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(col)

		var kicker := Ui.label("ACHIEVEMENT UNLOCKED", Ui.strong, 12, Color("9a5f0c"))
		kicker.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(kicker)

		_title = Ui.label("", Ui.display, Ui.LEAD, Ui.INK)
		_title.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(_title)

		_desc = Ui.label("", Ui.body, Ui.CAPTION, Ui.INK_SOFT)
		_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_desc.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(_desc)

	func enqueue(id: StringName) -> void:
		if not Achievements.has_entry(id): return
		if _active_id == id or id in _queue: return
		_queue.append(id)
		if not _showing:
			_play_next()

	func force_show(id: StringName) -> void:
		var def := Achievements.entry_def(id)
		if def.is_empty(): return
		if _tween: _tween.kill()
		_queue.clear()
		_showing = true
		_active_id = id
		_apply_def(def)
		_panel.visible = true
		_panel.modulate.a = 1.0
		_panel.scale = Vector2.ONE

	func hide_now() -> void:
		if _tween: _tween.kill()
		_queue.clear()
		_showing = false
		_active_id = &""
		if _panel:
			_panel.visible = false
			_panel.modulate.a = 0.0

	func is_showing() -> bool:
		return _panel != null and _panel.visible and _panel.modulate.a > 0.05

	func current_id() -> StringName:
		return _active_id

	func toast_rect() -> Rect2:
		return _panel.get_global_rect() if _panel else Rect2()

	func _apply_def(def: Dictionary) -> void:
		_medal.icon_name = str(def.get("icon", "coins"))
		_medal.queue_redraw()
		_title.text = str(def.get("title", ""))
		_desc.text = str(def.get("desc", ""))

	func _play_next() -> void:
		if _queue.is_empty():
			_showing = false
			_active_id = &""
			_panel.visible = false
			return
		_showing = true
		_active_id = _queue.pop_front()
		var def := Achievements.entry_def(_active_id)
		_apply_def(def)
		_panel.visible = true
		_panel.modulate.a = 0.0
		_panel.scale = Vector2(0.88, 0.88)
		Sfx.play("upgrade_chime", -11.0, 1.14)
		if _tween: _tween.kill()
		_tween = create_tween()
		_tween.tween_property(_panel, "modulate:a", 1.0, 0.20)
		_tween.parallel().tween_property(_panel, "scale", Vector2.ONE, 0.38).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_tween.tween_interval(TOAST_HOLD_SEC)
		_tween.tween_property(_panel, "modulate:a", 0.0, 0.35)
		_tween.tween_callback(_play_next)


func _init() -> void:
	for entry in CATALOG:
		_catalog_map[entry.id] = entry
	reset()


func reset() -> void:
	unlocked.clear()
	unlocked_at.clear()
	counters = {
		&"brambles": 0,
		&"reeds": 0,
		&"snapshots": 0,
	}
	_trip_bumped = false
	_trip_mowed = 0.0
	_trip_active = false


static func has_entry(id: StringName) -> bool:
	for entry in CATALOG:
		if entry.id == id: return true
	return false


static func entry_def(id: StringName) -> Dictionary:
	for entry in CATALOG:
		if entry.id == id: return entry
	return {}


## Static convenience API: Achievements.unlock(id)
static func unlock(id: StringName, silent := false) -> bool:
	if Game == null or Game.achievements == null: return false
	return Game.achievements.unlock_entry(id, silent)


## Static convenience API: Achievements.check_state()
static func check_state(silent := false) -> Array[StringName]:
	if Game == null or Game.achievements == null: return []
	return Game.achievements.evaluate_state(Game, silent)


func is_unlocked(id: StringName) -> bool:
	return unlocked.get(id, false)


func total_progress() -> Vector2i:
	var done := 0
	for entry in CATALOG:
		if is_unlocked(entry.id): done += 1
	return Vector2i(done, CATALOG.size())


func unlock_entry(id: StringName, silent := false) -> bool:
	if not _catalog_map.has(id) or is_unlocked(id): return false
	unlocked[id] = true
	unlocked_at[id] = int(Time.get_unix_time_from_system())
	if Game and Game.achievements == self:
		Game.achievements_changed.emit()
		if not silent:
			Game.achievement_unlocked.emit(id)
	return true


func unlock_all(silent := true) -> void:
	var changed := false
	for entry in CATALOG:
		if not is_unlocked(entry.id):
			unlocked[entry.id] = true
			unlocked_at[entry.id] = int(Time.get_unix_time_from_system())
			changed = true
	if changed and Game and Game.achievements == self:
		Game.achievements_changed.emit()
		if not silent:
			Game.achievement_unlocked.emit(CATALOG[0].id)


## Returns Vector2i(current, target) for an entry; target == 1 when binary.
func entry_progress(id: StringName, game: Node = null) -> Vector2i:
	var g: Node = game if game != null else Game
	var def: Dictionary = _catalog_map.get(id, {})
	var target := maxi(1, int(def.get("target", 1)))
	if is_unlocked(id):
		return Vector2i(target, target)
	if g == null:
		return Vector2i(0, target)
	match id:
		&"all_lawns_complete":
			return Vector2i(mini(target, _completed_lawn_count(g)), target)
		&"bramble_buster":
			return Vector2i(mini(target, int(counters.get(&"brambles", 0))), target)
		&"reed_runner":
			return Vector2i(mini(target, int(counters.get(&"reeds", 0))), target)
		&"buddy_squad":
			var have_buddies := 1 if int(g.levels.get(&"buddy", 0)) >= 2 else 0
			var styled := 1 if _has_custom_buddy_style(g) else 0
			return Vector2i(mini(target, have_buddies + styled), target)
		&"fashionista":
			var p := 1 if g.cosmetics.equipped_id(&"paint") != Cosmetics.DEFAULTS[&"paint"] else 0
			var t := 1 if g.cosmetics.equipped_id(&"topper") != Cosmetics.DEFAULTS[&"topper"] else 0
			return Vector2i(mini(target, p + t), target)
		&"contract_pro":
			return Vector2i(mini(target, int(g.contracts.completed_count)), target)
		_:
			return Vector2i(0, target)


# ---------------------------------------------------------------- gameplay hooks

func begin_trip() -> void:
	_trip_bumped = false
	_trip_mowed = 0.0
	_trip_active = true


func record_mowed(area: float, in_rain := false) -> void:
	if area <= 0.0: return
	_trip_mowed += area
	unlock_entry(&"first_cut")
	if in_rain:
		unlock_entry(&"weatherproof")


func tick_trip(mower: Mower, lawn: Lawn, flow: float) -> void:
	if not _trip_active: return
	if not _trip_bumped and _detect_wall_bump(mower.ground(), mower, lawn):
		_trip_bumped = true
	if flow >= Game.max_flow() - 0.02:
		unlock_entry(&"flow_master")


func finish_trip() -> void:
	if _trip_active and not _trip_bumped and _trip_mowed >= 0.35:
		unlock_entry(&"zero_bump_trip")
	_trip_active = false


func record_bramble_cut(count := 1) -> void:
	if count <= 0: return
	counters[&"brambles"] = int(counters.get(&"brambles", 0)) + count
	if int(counters[&"brambles"]) >= int(_catalog_map[&"bramble_buster"].target):
		unlock_entry(&"bramble_buster")


func record_reed_harvest(count := 1) -> void:
	if count <= 0: return
	counters[&"reeds"] = int(counters.get(&"reeds", 0)) + count
	if int(counters[&"reeds"]) >= int(_catalog_map[&"reed_runner"].target):
		unlock_entry(&"reed_runner")


func record_solar_pad() -> void:
	unlock_entry(&"solar_powered")


func record_snapshot() -> void:
	counters[&"snapshots"] = int(counters.get(&"snapshots", 0)) + 1
	unlock_entry(&"shutterbug")


func evaluate_state(game: Node, silent := false) -> Array[StringName]:
	var newly: Array[StringName] = []
	if game == null: return newly
	var grant := func(id: StringName) -> void:
		if unlock_entry(id, silent):
			newly.append(id)

	var any_progress := int(game.runs) > 0
	for lid: String in game.lawn_progress:
		if float(game.lawn_progress[lid]) > 0.001:
			any_progress = true
			break
	if any_progress:
		grant.call(&"first_cut")

	if _is_lawn_done(game, "front"): grant.call(&"front_restored")
	if _is_lawn_done(game, "orchard"): grant.call(&"orchard_harvest")
	if _is_lawn_done(game, "pond"): grant.call(&"pond_restored")
	if _is_lawn_done(game, "greenhouse"): grant.call(&"greenhouse_finale")
	if game.prestige.can_prestige() or _completed_lawn_count(game) >= 4:
		grant.call(&"all_lawns_complete")

	if int(counters.get(&"brambles", 0)) >= 5 or _is_lawn_done(game, "orchard"):
		grant.call(&"bramble_buster")
	if int(counters.get(&"reeds", 0)) >= 5 or _is_lawn_done(game, "pond"):
		grant.call(&"reed_runner")

	if int(game.levels.get(&"buddy", 0)) >= 2 and _has_custom_buddy_style(game):
		grant.call(&"buddy_squad")
	if game.cosmetics.equipped_id(&"paint") != Cosmetics.DEFAULTS[&"paint"] and game.cosmetics.equipped_id(&"topper") != Cosmetics.DEFAULTS[&"topper"]:
		grant.call(&"fashionista")
	if int(game.contracts.completed_count) >= 3:
		grant.call(&"contract_pro")
	for cat in Journal.CATEGORIES:
		var cp: Vector2i = game.journal.category_progress(cat.id)
		if cp.y > 0 and cp.x >= cp.y:
			grant.call(&"collector")
			break
	if int(counters.get(&"snapshots", 0)) >= 1:
		grant.call(&"shutterbug")
	if int(game.prestige.season) >= 2:
		grant.call(&"next_season")
	return newly


## Auto-backfill already-earned milestones from legacy or existing Game state silently.
func backfill_from_game(game: Node) -> void:
	evaluate_state(game, true)


func _is_lawn_done(game: Node, lid: String) -> bool:
	if float(game.lawn_progress.get(lid, 0.0)) >= Game.GOAL: return true
	if lid in game.prestige.completed_lawns: return true
	if lid == "front" and (game.orchard_unlocked or game.is_lawn_unlocked("orchard")): return true
	if lid == "orchard" and (game.pond_unlocked or game.is_lawn_unlocked("pond")): return true
	if lid == "pond" and (game.greenhouse_unlocked or game.is_lawn_unlocked("greenhouse")): return true
	if lid == "greenhouse" and (game.vineyard_unlocked or game.is_lawn_unlocked("vineyard")): return true
	return false


func _completed_lawn_count(game: Node) -> int:
	var n := 0
	for lid in Game.LAWNS:
		if _is_lawn_done(game, lid): n += 1
	return n


func _has_custom_buddy_style(game: Node) -> bool:
	for s: Dictionary in game.buddy_styles:
		if s.get("paint", &"sky_blue") != &"sky_blue" or s.get("hat", &"none") != &"none":
			return true
	return false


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


# ---------------------------------------------------------------- persistence

func to_dict() -> Dictionary:
	var list: Array[String] = []
	var times := {}
	for entry in CATALOG:
		if is_unlocked(entry.id):
			var key := String(entry.id)
			list.append(key)
			if unlocked_at.has(entry.id):
				times[key] = int(unlocked_at[entry.id])
	return {
		unlocked = list,
		unlocked_at = times,
		counters = {
			brambles = int(counters.get(&"brambles", 0)),
			reeds = int(counters.get(&"reeds", 0)),
			snapshots = int(counters.get(&"snapshots", 0)),
		},
	}


func from_dict(raw: Variant) -> void:
	reset()
	if raw is not Dictionary: return
	var raw_list: Variant = raw.get("unlocked", [])
	if raw_list is Array:
		for x in raw_list:
			var id := StringName(str(x))
			if _catalog_map.has(id):
				unlocked[id] = true
	var raw_times: Variant = raw.get("unlocked_at", {})
	if raw_times is Dictionary:
		for k in raw_times:
			var id := StringName(str(k))
			if _catalog_map.has(id):
				unlocked_at[id] = int(raw_times[k])
	var raw_counters: Variant = raw.get("counters", {})
	if raw_counters is Dictionary:
		for key: StringName in [&"brambles", &"reeds", &"snapshots"]:
			counters[key] = maxi(0, int(raw_counters.get(String(key), 0)))


# ---------------------------------------------------------------- UI builders

static func build_toast_ui() -> ToastOverlay:
	return ToastOverlay.new()


static func build_shelf_ui(parent: VBoxContainer) -> void:
	var ach: Achievements = Game.achievements
	var tot := ach.total_progress()
	var pct := roundi(100.0 * float(tot.x) / float(maxi(1, tot.y)))

	# Summary banner card
	var summary_panel := PanelContainer.new()
	var s_box := Ui.box(Color("fff8e3"), Ui.R_CARD, Vector2(18, 12))
	s_box.set_border_width_all(2)
	s_box.border_color = Ui.GOLD.darkened(0.14)
	summary_panel.add_theme_stylebox_override("panel", s_box)
	parent.add_child(summary_panel)

	var s_row := HBoxContainer.new()
	s_row.add_theme_constant_override("separation", 14)
	summary_panel.add_child(s_row)

	var hero_medal := TrophyMedal.new()
	hero_medal.earned = tot.x > 0
	hero_medal.custom_minimum_size = Vector2(44, 44)
	hero_medal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s_row.add_child(hero_medal)

	var s_col := VBoxContainer.new()
	s_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s_col.add_theme_constant_override("separation", 4)
	s_row.add_child(s_col)

	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 10)
	s_col.add_child(title_row)
	var shelf_title := Ui.label("Trophy Shelf", Ui.display, Ui.ACTION, Ui.INK)
	shelf_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(shelf_title)
	title_row.add_child(Ui.label("%d / %d  (%d%%)" % [tot.x, tot.y, pct], Ui.strong, Ui.TEXT, Color("9a5f0c")))

	var bar := _make_progress_bar(12, Ui.GOLD.darkened(0.12))
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.max_value = float(maxi(1, tot.y))
	bar.value = float(tot.x)
	s_col.add_child(bar)

	# 2-column grid of trophy cards
	var grid := GridContainer.new()
	grid.columns = 2
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 10)
	parent.add_child(grid)

	for entry in CATALOG:
		grid.add_child(_build_trophy_card(ach, entry))


static func _build_trophy_card(ach: Achievements, entry: Dictionary) -> Control:
	var id: StringName = entry.id
	var earned := ach.is_unlocked(id)
	var has_target := entry.has("target") and int(entry.target) > 1
	var prog := ach.entry_progress(id, Game)

	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.focus_mode = Control.FOCUS_ALL
	var bg := Color("fff9e8") if earned else Ui.PAPER_DIM
	var box := Ui.box(bg, Ui.R_CARD, Vector2(14, 11))
	if earned:
		box.set_border_width_all(2)
		box.border_color = Ui.GOLD.darkened(0.14)
	panel.add_theme_stylebox_override("panel", box)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	panel.add_child(row)

	var medal := TrophyMedal.new()
	medal.earned = earned
	medal.icon_name = str(entry.get("icon", "coins"))
	medal.custom_minimum_size = Vector2(44, 44)
	medal.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(medal)

	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 3)
	row.add_child(col)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	col.add_child(head)

	var title_lbl := Ui.label(str(entry.title), Ui.strong, Ui.SMALL, Ui.INK if earned else Ui.INK_SOFT)
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title_lbl)

	var tag_text := "Earned" if earned else _category_label(entry.category)
	var tag_bg := Ui.GOLD if earned else Color("dcd0b4")
	var tag := Ui.label(tag_text, Ui.strong, 12, Ui.INK if earned else Ui.INK_SOFT)
	tag.add_theme_stylebox_override("normal", Ui.box(tag_bg, Ui.R_TAG, Vector2(7, 2)))
	head.add_child(tag)

	var desc := Ui.label(str(entry.desc), Ui.body, Ui.CAPTION, Ui.INK_SOFT)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(desc)

	if has_target:
		var prow := HBoxContainer.new()
		prow.add_theme_constant_override("separation", 8)
		col.add_child(prow)
		var pbar := _make_progress_bar(8, Ui.GOLD.darkened(0.12) if earned else Ui.LEAF)
		pbar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pbar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pbar.max_value = float(prog.y)
		pbar.value = float(prog.x)
		prow.add_child(pbar)
		prow.add_child(Ui.label("%d / %d" % [prog.x, prog.y], Ui.strong, 12, Color("9a5f0c") if earned else Ui.INK_SOFT))

	return panel


static func _category_label(cat_id: StringName) -> String:
	for c in CATEGORIES:
		if c.id == cat_id: return str(c.label)
	return "Trophy"


static func _make_progress_bar(height: int, fill: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(80, height)
	bar.add_theme_stylebox_override("background", Ui.box(Color("dfd2b8"), maxi(3, int(height * 0.5)), Vector2.ZERO))
	bar.add_theme_stylebox_override("fill", Ui.box(fill, maxi(3, int(height * 0.5)), Vector2.ZERO))
	return bar
