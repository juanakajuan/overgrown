extends Node
## Economy and progress. Knows nothing about the scene; everything else reads from here.

signal coins_changed(total: float)
signal upgraded(id: StringName)
signal treasure_found(id: StringName, reward: int)
signal prestige_changed
signal contracts_changed
signal journal_changed
signal cosmetics_changed
signal buddy_styles_changed
signal achievements_changed
signal achievement_unlocked(id: StringName)


const BUDDY_MODES := BuddyRoles.MODES
const BUDDY_PARTS := [&"buddy_motor", &"buddy_blades"]
const LAWNS := ["front", "orchard", "pond", "greenhouse", "estate"]
const ECO_LEVEL := 3
const GOAL := 0.97

## cost of level n = base * growth^n
const UPGRADES: Dictionary[StringName, Dictionary] = {
	&"blades": {name = "Wider Blades", icon = "fan", base = 60, growth = 2.05, cap = 8, t2_cap = 11, t3_cap = 13, t4_cap = 15, t6_cap = 17, desc = "Cut a broader strip"},
	&"battery": {name = "Bigger Battery", icon = "battery-charging", base = 50, growth = 1.95, cap = 8, t2_cap = 11, t3_cap = 13, t4_cap = 15, t6_cap = 17, desc = "Eco at Lv %d · ½ drain on cut grass" % ECO_LEVEL},
	&"motor": {name = "Stronger Motor", icon = "speedometer", base = 80, growth = 2.1, cap = 7, t2_cap = 10, t3_cap = 12, t4_cap = 14, t6_cap = 16, desc = "Drive faster"},
	&"sharp": {name = "Sharper Steel", icon = "knife", base = 110, growth = 1.9, cap = 4, t2_cap = 6, t3_cap = 9, t4_cap = 11, t6_cap = 13, desc = "Cut brush and thick grass faster"},
	&"mulch": {name = "Rich Mulch", icon = "coins", base = 150, growth = 2.0, cap = 8, t2_cap = 10, t3_cap = 12, t4_cap = 14, t6_cap = 16, desc = "More coins, double gold bonus"},
	&"buddy": {name = "A Little Friend", icon = "robot", base = 800, growth = 5.0, cap = 2, desc = "Mows even while docked"},
	&"bramble": {name = "Bramble Mulcher", icon = "plant", base = 1600, growth = 2.5, cap = 2, t3_cap = 4, t4_cap = 6, t6_cap = 8, tier = 2, desc = "Slice extra overgrowth layers per pass"},
	&"overdrive": {name = "Flow Capacitor", icon = "lightning", base = 1800, growth = 1.95, cap = 4, t3_cap = 6, t4_cap = 8, t6_cap = 10, tier = 2, desc = "Higher max flow & gentler drain"},
	&"reed_cutter": {name = "Reed Cutter", icon = "plant", base = 3500, growth = 2.4, cap = 4, tier = 3, desc = "Slice tall reeds & skim marsh edges"},
	&"hydro_turbine": {name = "Hydro Turbine", icon = "fan", base = 4000, growth = 2.25, cap = 3, tier = 3, desc = "Shred deep bog layers & build flow faster"},
	&"vine_shears": {name = "Vine Shears", icon = "knife", base = 9500, growth = 2.15, cap = 4, tier = 4, desc = "Shear tangled ivy vines & carve dense conservatory overgrowth"},
	&"solar_canopy": {name = "Solar Canopy", icon = "lightning", base = 10500, growth = 2.15, cap = 4, tier = 4, desc = "Supercharge solar pads & trickle-charge in greenhouse light"},
	&"master_deck": {name = "Master Deck", icon = "fan", base = 22000, growth = 2.15, cap = 4, tier = 6, desc = "Carve ancient estate hedges & widen golden clover swath"},
	&"elite_buddy": {name = "Elite Buddy", icon = "robot", base = 26000, growth = 2.25, cap = 3, tier = 6, desc = "Golden trim & turbo-charged cutting power for all buddies"},
	&"buddy_motor": {name = "Buddy Motors", icon = "speedometer", base = 350, growth = 2.0, cap = 2, t2_cap = 4, t3_cap = 5, t4_cap = 6, t6_cap = 8, desc = "Share of your speed"},
	&"buddy_blades": {name = "Buddy Blades", icon = "fan", base = 450, growth = 2.0, cap = 2, t2_cap = 4, t3_cap = 5, t4_cap = 6, t6_cap = 8, desc = "Share of your cut width"},
}

var buddy_modes: Array[String] = ["Roam", "Roam"]
var buddy_styles: Array[Dictionary] = BuddyRoles.default_styles()
var lawn_id := "front"
var orchard: bool:
	get: return lawn_id == "orchard"
	set(v): lawn_id = "orchard" if v else "front"
var orchard_unlocked := false
var pond_unlocked := false
var greenhouse_unlocked := false
var estate_unlocked := false
var unlocked: Array[String] = ["front"]
var masks := {"front": PackedByteArray(), "orchard": PackedByteArray(), "pond": PackedByteArray(), "greenhouse": PackedByteArray(), "estate": PackedByteArray()}
var timelapse_strokes := {"front": [], "orchard": [], "pond": [], "greenhouse": [], "estate": []}
var lawn_progress := {"front": 0.0, "orchard": 0.0, "pond": 0.0, "greenhouse": 0.0, "estate": 0.0}
var coins := 0.0
var levels: Dictionary[StringName, int] = {}
var found: Array[StringName] = []
var runs := 0
var hints_done: Array[StringName] = []
var persist := true
var active_slot := 1
var save_path := "user://overgrown.json"
var prestige := Prestige.new()
var contracts := Contracts.new()
var journal := Journal.new()
var cosmetics := Cosmetics.new()
var achievements := Achievements.new()


func select_slot(slot: int) -> void:
	active_slot = clampi(slot, 1, SaveSlots.SLOT_COUNT)
	save_path = SaveSlots.slot_path(active_slot)


func _ready() -> void:
	for id in UPGRADES:
		levels[id] = 0


func cut_radius() -> float: return 0.29 + 0.07 * levels[&"blades"] + 0.04 * levels[&"master_deck"]
func speed() -> float: return 1.7 + 0.28 * levels[&"motor"]
func battery_seconds() -> float: return 20.0 + 7.0 * levels[&"battery"] + prestige.battery_bonus_seconds()
func sharpness() -> float: return 0.30 + 0.20 * levels[&"sharp"]
func coin_multiplier() -> float: return (1.0 + 0.35 * levels[&"mulch"]) * prestige.total_coin_multiplier()
func cut_power() -> int: return 1 + levels[&"bramble"] + levels[&"hydro_turbine"] + 2 * levels[&"vine_shears"] + 3 * levels[&"master_deck"]
func max_flow() -> float: return 1.0 + 0.18 * levels[&"overdrive"]
func flow_drain_scale() -> float: return maxf(0.45, 1.0 - 0.08 * levels[&"overdrive"])
func flow_gain_scale() -> float: return 1.0 + 0.25 * levels[&"hydro_turbine"]
func is_pond() -> bool: return lawn_id == "pond"
func is_greenhouse() -> bool: return lawn_id == "greenhouse"
func is_estate() -> bool: return lawn_id == "estate"
static func prev_finale_lawn() -> String: return "vineyard" if "vineyard" in LAWNS else "greenhouse"
func is_lawn_unlocked(id: String) -> bool: return id in unlocked
func shallow_speed() -> float: return clampf(0.52 + 0.12 * levels[&"reed_cutter"], 0.52, 1.0)
func reed_reward() -> int: return 60 + 40 * levels[&"reed_cutter"]
func ivy_reward() -> int: return 140 + 90 * levels[&"vine_shears"]
func hedge_reward() -> int: return 320 + 180 * levels[&"master_deck"]
func estate_golden_multiplier() -> float: return 2.5 + 0.5 * levels[&"master_deck"]
func solar_recharge_rate() -> float: return 0.22 + 0.12 * levels[&"solar_canopy"]
func solar_trickle_rate() -> float: return 0.008 * levels[&"solar_canopy"]


func unlock_lawn(id: String) -> void:
	if id in LAWNS and id not in unlocked:
		unlocked.append(id)
	if id in ["orchard", "pond", "greenhouse", "estate"]:
		orchard_unlocked = true
	if id in ["greenhouse", "estate"]:
		pond_unlocked = true
	if id == "estate":
		greenhouse_unlocked = true


static func lawn_title(id: String) -> String:
	match id:
		"orchard": return "Orchard"
		"pond": return "The Pond"
		"greenhouse": return "The Greenhouse"
		"estate": return "The Grand Estate"
		_: return "Front lawn"


## Speed factor when pushing through grass of the given toughness (0..1).
func drag(toughness: float, extra_passes := 0) -> float:
	var effective := toughness + prestige.toughness_bonus() + maxf(0.0, float(extra_passes)) * 0.22
	return clampf(1.0 - maxf(0.0, effective - sharpness()) * 1.15, 0.35, 1.0)


func is_unlocked(id: StringName) -> bool:
	var tier := int(UPGRADES[id].get("tier", 1))
	if tier >= 6: return estate_unlocked
	if tier >= 4: return greenhouse_unlocked
	if tier >= 3: return pond_unlocked
	if tier >= 2: return orchard_unlocked
	return true


func active_cap(id: StringName) -> int:
	if not is_unlocked(id): return 0
	var u := UPGRADES[id]
	var base_cap := int(u.cap)
	var t2 := int(u.get("t2_cap", base_cap))
	var t3 := int(u.get("t3_cap", t2))
	var t4 := int(u.get("t4_cap", t3))
	if estate_unlocked: return int(u.get("t6_cap", t4))
	if greenhouse_unlocked: return t4
	if pond_unlocked: return t3
	if orchard_unlocked: return t2
	return base_cap


func max_cap(id: StringName) -> int:
	var u := UPGRADES[id]
	return int(u.get("t6_cap", u.get("t4_cap", u.get("t3_cap", u.get("t2_cap", u.cap)))))


func next_tier(id: StringName) -> int:
	var u := UPGRADES[id]
	var base_tier := int(u.get("tier", 1))
	if base_tier >= 6: return 6
	var t1_cap := int(u.cap)
	var t2_cap := int(u.get("t2_cap", t1_cap))
	var t3_cap := int(u.get("t3_cap", t2_cap))
	var t4_cap := int(u.get("t4_cap", t3_cap))
	if estate_unlocked and not maxed(id) and levels[id] >= t4_cap and u.has("t6_cap"):
		return 6
	if base_tier >= 4: return 4
	if greenhouse_unlocked and not maxed(id) and levels[id] >= t3_cap and u.has("t4_cap"):
		return 4
	if base_tier >= 3: return 3
	if pond_unlocked and not maxed(id) and levels[id] >= t2_cap and u.has("t3_cap"):
		return 3
	if base_tier >= 2: return 2
	if orchard_unlocked and not maxed(id) and levels[id] >= t1_cap and u.has("t2_cap"):
		return 2
	return 1


func is_tier2_next(id: StringName) -> bool:
	return next_tier(id) == 2


func unlock_orchard() -> void:
	orchard_unlocked = true
	unlock_lawn("orchard")


func unlock_pond() -> void:
	orchard_unlocked = true
	pond_unlocked = true
	unlock_lawn("orchard")
	unlock_lawn("pond")


func unlock_greenhouse() -> void:
	orchard_unlocked = true
	pond_unlocked = true
	greenhouse_unlocked = true
	unlock_lawn("orchard")
	unlock_lawn("pond")
	unlock_lawn("greenhouse")


func unlock_estate() -> void:
	orchard_unlocked = true
	pond_unlocked = true
	greenhouse_unlocked = true
	estate_unlocked = true
	for id in LAWNS:
		unlock_lawn(id)


func cost(id: StringName) -> int:
	var u := UPGRADES[id]
	return roundi(u.base * pow(u.growth, levels[id]))


func maxed(id: StringName) -> bool: return levels[id] >= active_cap(id)


func buddy_scale(id: StringName) -> float:
	return 0.62 + levels[id] * 0.07 + levels[&"elite_buddy"] * 0.10 + prestige.buddy_turbo_bonus()


func buddy_style(index: int) -> Dictionary:
	if index < 0 or index >= buddy_styles.size():
		return {paint = &"sky_blue", hat = &"none"}
	return buddy_styles[index]


func set_buddy_style(index: int, paint_id: StringName, hat_id: StringName) -> void:
	if index < 0 or index >= buddy_styles.size(): return
	var next_paint := paint_id if BuddyRoles.PAINTS.has(paint_id) else &"sky_blue"
	var next_hat := hat_id if BuddyRoles.HATS.has(hat_id) else &"none"
	var cur := buddy_styles[index]
	if cur.get("paint", &"") == next_paint and cur.get("hat", &"") == next_hat: return
	buddy_styles[index] = {paint = next_paint, hat = next_hat}
	buddy_styles_changed.emit()
	achievements.evaluate_state(self)


func can_buy(id: StringName) -> bool:
	if not is_unlocked(id): return false
	if id in BUDDY_PARTS and levels[&"buddy"] == 0: return false
	return not maxed(id) and floorf(coins) >= cost(id)


func effect_text(id: StringName) -> String:
	var now := _stat(id)
	if maxed(id): return now
	levels[id] += 1
	var next := _stat(id)
	levels[id] -= 1
	return "%s  →  %s" % [now, next]


func _stat(id: StringName) -> String:
	match id:
		&"buddy_motor", &"buddy_blades": return "%d%%" % roundi(100 * buddy_scale(id))
		&"blades": return "%d cm" % roundi(cut_radius() * 200)
		&"battery": return "%d s" % roundi(battery_seconds())
		&"motor": return "%.1f m/s" % speed()
		&"sharp": return "%d%%" % roundi(sharpness() * 100)
		&"mulch": return "×%.2f" % coin_multiplier()
		&"reed_cutter": return "%d%% marsh" % roundi(shallow_speed() * 100)
		&"hydro_turbine": return "+%d · ×%.2f" % [levels[&"hydro_turbine"], flow_gain_scale()]
		&"vine_shears": return "+%d ivy · +%dc" % [2 * levels[&"vine_shears"], ivy_reward()]
		&"solar_canopy": return "+%d%%/s pad" % roundi(solar_recharge_rate() * 100)
		&"master_deck": return "+%d hedge · ×%.1f gold" % [3 * levels[&"master_deck"], estate_golden_multiplier()]
		&"elite_buddy": return "+%d%% · +%d pwr" % [levels[&"elite_buddy"] * 10, levels[&"elite_buddy"] * 2]
		&"bramble": return "%d layer%s" % [cut_power(), "" if cut_power() == 1 else "s"]
		&"overdrive": return "×%.2f" % (1.0 + max_flow())
		_: return "%d" % levels[id]


func add_coins(amount: float) -> void:
	coins += amount
	coins_changed.emit(coins)


func buy(id: StringName) -> bool:
	if not can_buy(id): return false
	coins -= cost(id)
	levels[id] += 1
	coins_changed.emit(coins)
	upgraded.emit(id)
	achievements.evaluate_state(self)
	return true


func buy_perk(id: StringName) -> bool:
	if not prestige.buy_perk(id): return false
	if journal.sync_milestones(prestige).size() > 0: journal_changed.emit()
	prestige_changed.emit()
	return true


## Returns 0 if locked/unaffordable, 1 if equipped, 2 if bought and equipped.
func select_cosmetic(slot: StringName, id: StringName) -> int:
	if cosmetics.is_unlocked(slot, id):
		if cosmetics.equip(slot, id):
			cosmetics_changed.emit()
			achievements.evaluate_state(self)
			return 1
		return 0
	if cosmetics.buy(slot, id):
		cosmetics.equip(slot, id)
		cosmetics_changed.emit()
		achievements.evaluate_state(self)
		return 2
	return 0


## Spend a completed season. Standard progress resets; perks and seeds stay.
func start_next_season() -> int:
	cosmetics.record_milestones()
	var awarded := prestige.advance_season()
	if awarded <= 0: return 0
	buddy_modes.fill("Roam")
	coins = 0.0
	runs = 0
	lawn_id = "front"
	unlocked = ["front"]
	orchard_unlocked = false
	pond_unlocked = false
	greenhouse_unlocked = false
	estate_unlocked = false
	for id: String in masks: masks[id] = PackedByteArray()
	for id: String in timelapse_strokes: timelapse_strokes[id] = []
	for id: String in lawn_progress: lawn_progress[id] = 0.0
	found.clear()
	hints_done.clear()
	for id in UPGRADES:
		levels[id] = 0
	contracts.on_season_changed()
	if journal.sync_milestones(prestige).size() > 0: journal_changed.emit()
	coins_changed.emit(coins)
	prestige_changed.emit()
	contracts_changed.emit()
	cosmetics_changed.emit()
	achievements.evaluate_state(self)
	return awarded


func find_treasure(id: StringName, reward: int) -> void:
	if id in found: return
	found.append(id)
	if journal.discover(id): journal_changed.emit()
	add_coins(reward)
	treasure_found.emit(id, reward)


func sync_journal(lawn: String, progress: float, silent := false) -> Array[StringName]:
	var added := journal.sync_lawn_progress(lawn, progress, silent)
	added.append_array(journal.sync_milestones(prestige, silent))
	if not added.is_empty():
		journal_changed.emit()
		achievements.evaluate_state(self, silent)
	return added


func claim_journal_reward(reward_id: StringName) -> Dictionary:
	var res := journal.claim_reward(reward_id)
	if not res.get("ok", false): return res
	if int(res.coins) > 0: add_coins(float(res.coins))
	if int(res.seeds) > 0:
		prestige.tokens += int(res.seeds)
		prestige.total_tokens_earned += int(res.seeds)
		prestige_changed.emit()
	journal_changed.emit()
	return res


func current_mask() -> PackedByteArray:
	return masks[lawn_id]


func save_game(lawn_mask: PackedByteArray, current_progress := -1.0) -> void:
	masks[lawn_id] = lawn_mask
	if current_progress >= 0.0:
		lawn_progress[lawn_id] = clampf(current_progress, 0.0, 1.0)
	if not persist: return
	var lawns := {}
	for id: String in masks:
		var mask: PackedByteArray = masks[id]
		if not mask.is_empty():
			lawns[id] = {mask = Marshalls.raw_to_base64(mask.compress(FileAccess.COMPRESSION_ZSTD)), mask_size = mask.size()}
	var payload := JSON.stringify({
		coins = coins, levels = levels, found = found, runs = runs,
		hints_done = hints_done,
		buddy_modes = buddy_modes, buddy_styles = BuddyRoles.styles_to_json(buddy_styles),
		orchard = orchard, orchard_unlocked = orchard_unlocked,
		pond_unlocked = pond_unlocked, greenhouse_unlocked = greenhouse_unlocked, estate_unlocked = estate_unlocked, lawn = lawn_id, unlocked = unlocked, lawns = lawns,
		lawn_progress = lawn_progress, timelapse_strokes = timelapse_strokes, updated_at = int(Time.get_unix_time_from_system()),
		prestige = prestige.to_dict(), contracts = contracts.to_dict(), journal = journal.to_dict(), cosmetics = cosmetics.to_dict(), achievements = achievements.to_dict()})
	SaveSlots.write_atomic(save_path, payload)


func load_game() -> PackedByteArray:
	if not persist: return PackedByteArray()
	var data := SaveSlots.read_save_dict(save_path)
	if data.is_empty():
		clear_state()
		return PackedByteArray()
	prestige.from_dict(data.get("prestige", null))
	var saved_progress: Variant = data.get("lawn_progress", {})
	for id: String in lawn_progress:
		lawn_progress[id] = clampf(float(saved_progress.get(id, 0.0)), 0.0, 1.0) if saved_progress is Dictionary else 0.0
	var saved_strokes: Variant = data.get("timelapse_strokes", {})
	for id: String in timelapse_strokes:
		var s: Variant = saved_strokes.get(id, []) if saved_strokes is Dictionary else []
		timelapse_strokes[id] = (s as Array).duplicate(true) if s is Array else []
	contracts.from_dict(data.get("contracts", null))
	contracts_changed.emit()
	# Original saves stored the front lawn directly on the root object.
	var lawns: Dictionary = data.get("lawns", {"front": data})
	for id: String in masks:
		var entry: Dictionary = lawns.get(id, {})
		masks[id] = PackedByteArray()
		if entry.has_all(["mask", "mask_size"]) and int(entry.mask_size) == Lawn.RES * Lawn.RES * 4:
			masks[id] = Marshalls.base64_to_raw(entry.mask).decompress(int(entry.mask_size), FileAccess.COMPRESSION_ZSTD)
	var saved_lawn: String = str(data.get("lawn", "orchard" if data.get("orchard", false) else "front"))
	lawn_id = saved_lawn if saved_lawn in LAWNS else "front"
	unlocked = ["front"]
	var saved_unlocked: Variant = data.get("unlocked", [])
	if saved_unlocked is Array:
		for id in saved_unlocked:
			unlock_lawn(str(id))
	if lawn_id == "orchard" or not (masks["orchard"] as PackedByteArray).is_empty():
		unlock_lawn("orchard")
	if lawn_id == "pond" or not (masks["pond"] as PackedByteArray).is_empty():
		unlock_lawn("orchard")
		unlock_lawn("pond")
	if lawn_id == "greenhouse" or not (masks["greenhouse"] as PackedByteArray).is_empty():
		unlock_lawn("orchard")
		unlock_lawn("pond")
		unlock_lawn("greenhouse")
	if lawn_id == "estate" or not (masks["estate"] as PackedByteArray).is_empty():
		for id in LAWNS:
			unlock_lawn(id)
	coins = data.coins
	runs = int(data.runs)
	var has_t2 := false
	var has_t3 := false
	var has_t4 := false
	var has_t6 := false
	for id in UPGRADES:
		var u := UPGRADES[id]
		levels[id] = clampi(int(data.levels.get(id, 0)), 0, max_cap(id))
		var tier := int(u.get("tier", 1))
		var t1_cap := int(u.cap)
		var t2_cap := int(u.get("t2_cap", t1_cap))
		var t3_cap := int(u.get("t3_cap", t2_cap))
		var t4_cap := int(u.get("t4_cap", t3_cap))
		if tier >= 6 and levels[id] > 0:
			has_t6 = true
		elif u.has("t6_cap") and levels[id] > t4_cap:
			has_t6 = true
		if tier >= 4 and levels[id] > 0:
			has_t4 = true
		elif u.has("t4_cap") and levels[id] > t3_cap:
			has_t4 = true
		if tier >= 3 and levels[id] > 0:
			has_t3 = true
		elif u.has("t3_cap") and levels[id] > t2_cap:
			has_t3 = true
		if tier >= 2 and levels[id] > 0:
			has_t2 = true
		elif u.has("t2_cap") and levels[id] > t1_cap:
			has_t2 = true
	estate_unlocked = bool(data.get("estate_unlocked", false)) or is_estate() or not masks["estate"].is_empty() or has_t6
	greenhouse_unlocked = bool(data.get("greenhouse_unlocked", false)) or is_greenhouse() or estate_unlocked or not masks["greenhouse"].is_empty() or has_t4
	pond_unlocked = bool(data.get("pond_unlocked", false)) or is_pond() or greenhouse_unlocked or not masks["pond"].is_empty() or has_t3
	orchard_unlocked = bool(data.get("orchard_unlocked", false)) or orchard or pond_unlocked or not masks["orchard"].is_empty() or has_t2
	if orchard_unlocked: unlock_lawn("orchard")
	if pond_unlocked: unlock_lawn("pond")
	if greenhouse_unlocked: unlock_lawn("greenhouse")
	if estate_unlocked: unlock_lawn("estate")
	# 3-lawn migration: if Pond was already restored to >= 97% in an older save, open Greenhouse.
	if lawn_progress["pond"] >= GOAL or prestige.completed_lawns.has("pond"):
		unlock_lawn("greenhouse")
	# Finale migration: if the previous finale lawn was already restored, open Grand Estate.
	var prev_finale := prev_finale_lawn()
	if float(lawn_progress.get(prev_finale, 0.0)) >= GOAL or prestige.completed_lawns.has(prev_finale):
		unlock_lawn("estate")
	var modes: Variant = data.get("buddy_modes", [])
	buddy_modes.fill("Roam")
	if modes is Array:
		for i in mini(modes.size(), levels[&"buddy"]):
			if modes[i] in BUDDY_MODES: buddy_modes[i] = modes[i]
	buddy_styles = BuddyRoles.sanitize_styles(data.get("buddy_styles", null), buddy_modes.size())
	buddy_styles_changed.emit()
	found.assign(data.found.map(func(x: String) -> StringName: return StringName(x)))
	hints_done.clear()
	var saved_hints: Variant = data.get("hints_done", null)
	if saved_hints is Array:
		for h in saved_hints:
			var sid := StringName(str(h))
			if sid != &"" and sid not in hints_done:
				hints_done.append(sid)
	elif runs > 0:
		# Legacy save from an existing player: skip first-minute movement/battery hints.
		hints_done.append_array([&"move", &"low_battery"])
		var bought_any := false
		for id in UPGRADES:
			if levels[id] > 0:
				bought_any = true
				break
		if bought_any:
			hints_done.append(&"first_upgrade")
	journal.from_dict(data.get("journal", null))
	journal.backfill_from_game(self)
	journal_changed.emit()
	cosmetics.from_dict(data.get("cosmetics", null))
	cosmetics_changed.emit()
	achievements.from_dict(data.get("achievements", null))
	achievements.backfill_from_game(self)
	achievements_changed.emit()
	return current_mask()


func clear_state() -> void:
	buddy_modes.fill("Roam")
	buddy_styles = BuddyRoles.default_styles(buddy_modes.size())
	buddy_styles_changed.emit()
	coins = 0
	runs = 0
	lawn_id = "front"
	unlocked = ["front"]
	orchard_unlocked = false
	pond_unlocked = false
	greenhouse_unlocked = false
	estate_unlocked = false
	for id: String in masks: masks[id] = PackedByteArray()
	for id: String in timelapse_strokes: timelapse_strokes[id] = []
	for id: String in lawn_progress: lawn_progress[id] = 0.0
	found.clear()
	hints_done.clear()
	for id in UPGRADES:
		levels[id] = 0
	prestige.reset()
	contracts.reset()
	contracts_changed.emit()
	journal.reset()
	journal_changed.emit()
	cosmetics.reset()
	cosmetics_changed.emit()
	achievements.reset()
	achievements_changed.emit()


func reset() -> void:
	clear_state()
	if persist:
		SaveSlots.remove_files(save_path)
