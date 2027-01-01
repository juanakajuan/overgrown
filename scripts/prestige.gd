class_name Prestige
extends RefCounted
## Seasonal prestige: a permanent layer of progression that survives a reset.
## Season 1 with zero perks is neutral, so a fresh run feels like the old game.

const PERKS: Dictionary[StringName, Dictionary] = {
	&"head_start_battery": {
		name = "Head Start Battery",
		icon = "battery-charging",
		base = 1,
		step = 1,
		cap = 5,
		desc = "Permanent extra battery capacity every season",
	},
	&"golden_grass_rate": {
		name = "Golden Grass Rate",
		icon = "plant",
		base = 1,
		step = 1,
		cap = 5,
		desc = "Wider golden grass strips & richer golden bonus",
	},
	&"buddy_turbo": {
		name = "Buddy Turbo",
		icon = "robot",
		base = 2,
		step = 1,
		cap = 5,
		desc = "Permanent speed & blade boost for all buddies",
	},
	&"harvest_multiplier": {
		name = "Harvest Multiplier",
		icon = "coins",
		base = 2,
		step = 1,
		cap = 5,
		desc = "Permanent coin multiplier across every season",
	},
}

var season := 1
var tokens := 0
var total_tokens_earned := 0
var completed_lawns: Array[String] = []
var perks: Dictionary[StringName, int] = {}


func _init() -> void:
	reset()


func reset() -> void:
	season = 1
	tokens = 0
	total_tokens_earned = 0
	completed_lawns.clear()
	for id in PERKS:
		perks[id] = 0


func perk_level(id: StringName) -> int: return int(perks.get(id, 0))
func perk_cap(id: StringName) -> int: return int(PERKS[id].cap)
func perk_cost(id: StringName) -> int: return int(PERKS[id].base) + perk_level(id) * int(PERKS[id].step)
func perk_maxed(id: StringName) -> bool: return perk_level(id) >= perk_cap(id)


func can_buy_perk(id: StringName) -> bool:
	return PERKS.has(id) and not perk_maxed(id) and tokens >= perk_cost(id)


func buy_perk(id: StringName) -> bool:
	if not can_buy_perk(id): return false
	tokens -= perk_cost(id)
	perks[id] = perk_level(id) + 1
	return true


func has_any_perk() -> bool:
	for id in PERKS:
		if perk_level(id) > 0: return true
	return false


func mark_lawn_completed(id: String) -> void:
	if id in Game.LAWNS and id not in completed_lawns:
		completed_lawns.append(id)


func unlock_all_for_prestige() -> void:
	for id in Game.LAWNS:
		mark_lawn_completed(id)


func completed_count() -> int: return completed_lawns.size()


func can_prestige() -> bool:
	return completed_lawns.has("front") and completed_lawns.has("orchard") and completed_lawns.has("pond")


func is_perks_tab_visible() -> bool:
	return season > 1 or tokens > 0 or has_any_perk() or can_prestige()


func next_season_reward() -> int: return 3 + (season - 1) * 2


func advance_season() -> int:
	if not can_prestige(): return 0
	var reward := next_season_reward()
	season += 1
	tokens += reward
	total_tokens_earned += reward
	completed_lawns.clear()
	return reward


func toughness_bonus() -> float: return minf(0.45, float(season - 1) * 0.12)
func season_coin_multiplier() -> float: return 1.0 + float(season - 1) * 0.35
func battery_bonus_seconds() -> float: return 6.0 * float(perk_level(&"head_start_battery"))
func golden_width_scale() -> float: return 1.0 + 0.25 * float(perk_level(&"golden_grass_rate"))
func golden_bonus_multiplier() -> float: return 1.0 + 0.30 * float(perk_level(&"golden_grass_rate"))
func buddy_turbo_bonus() -> float: return 0.08 * float(perk_level(&"buddy_turbo"))
func harvest_coin_multiplier() -> float: return 1.0 + 0.25 * float(perk_level(&"harvest_multiplier"))
func total_coin_multiplier() -> float: return season_coin_multiplier() * harvest_coin_multiplier()


func perk_effect_text(id: StringName) -> String:
	var now := _perk_stat(id)
	if perk_maxed(id): return now
	perks[id] += 1
	var next := _perk_stat(id)
	perks[id] -= 1
	return "%s  →  %s" % [now, next]


func _perk_stat(id: StringName) -> String:
	match id:
		&"head_start_battery": return "+%d s" % roundi(battery_bonus_seconds())
		&"golden_grass_rate": return "+%d%%" % roundi((golden_bonus_multiplier() - 1.0) * 100.0)
		&"buddy_turbo": return "+%d%%" % roundi(buddy_turbo_bonus() * 100.0)
		&"harvest_multiplier": return "×%.2f" % harvest_coin_multiplier()
		_: return "%d" % perk_level(id)


func to_dict() -> Dictionary:
	var perk_out := {}
	for id in PERKS:
		perk_out[String(id)] = perk_level(id)
	return {
		season = season,
		tokens = tokens,
		total_tokens_earned = total_tokens_earned,
		completed_lawns = completed_lawns.duplicate(),
		perks = perk_out,
	}


func from_dict(raw: Variant) -> void:
	reset()
	if raw is not Dictionary: return
	season = maxi(1, int(raw.get("season", 1)))
	tokens = maxi(0, int(raw.get("tokens", 0)))
	total_tokens_earned = maxi(tokens, int(raw.get("total_tokens_earned", tokens)))
	var lawns: Variant = raw.get("completed_lawns", [])
	if lawns is Array:
		for x in lawns:
			mark_lawn_completed(str(x))
	var raw_perks: Variant = raw.get("perks", {})
	if raw_perks is Dictionary:
		for id in PERKS:
			var level := int(raw_perks.get(String(id), raw_perks.get(id, 0)))
			perks[id] = clampi(level, 0, perk_cap(id))
