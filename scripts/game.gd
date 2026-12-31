extends Node
## Economy and progress. Knows nothing about the scene; everything else reads from here.

signal coins_changed(total: float)
signal upgraded(id: StringName)
signal treasure_found(id: StringName, reward: int)


const BUDDY_MODES := ["Roam", "Edges", "Pause"]
const BUDDY_PARTS := [&"buddy_motor", &"buddy_blades"]
const LAWNS := ["front", "orchard", "pond"]
const ECO_LEVEL := 3
const GOAL := 0.97

## cost of level n = base * growth^n
const UPGRADES: Dictionary[StringName, Dictionary] = {
	&"blades": {name = "Wider Blades", icon = "fan", base = 60, growth = 2.05, cap = 8, desc = "Cut a broader strip"},
	&"battery": {name = "Bigger Battery", icon = "battery-charging", base = 50, growth = 1.95, cap = 8, desc = "Eco at Lv %d · ½ drain on cut grass" % ECO_LEVEL},
	&"motor": {name = "Stronger Motor", icon = "speedometer", base = 80, growth = 2.1, cap = 7, desc = "Drive faster"},
	&"sharp": {name = "Sharper Steel", icon = "knife", base = 110, growth = 1.9, cap = 4, desc = "Cut brush and thick grass faster"},
	&"mulch": {name = "Rich Mulch", icon = "coins", base = 150, growth = 2.0, cap = 8, desc = "More coins, double gold bonus"},
	&"reed_cutter": {name = "Reed Cutter", icon = "plant", base = 900, growth = 2.35, cap = 3, desc = "Slice tall reeds & skim marsh edges"},
	&"buddy": {name = "A Little Friend", icon = "robot", base = 800, growth = 5.0, cap = 2, desc = "Mows even while docked"},
	&"buddy_motor": {name = "Buddy Motors", icon = "speedometer", base = 350, growth = 2.0, cap = 2, desc = "Share of your speed"},
	&"buddy_blades": {name = "Buddy Blades", icon = "fan", base = 450, growth = 2.0, cap = 2, desc = "Share of your cut width"},
}

var buddy_modes: Array[String] = ["Roam", "Roam"]
var lawn_id := "front"
var orchard: bool:
	get: return lawn_id == "orchard"
	set(v): lawn_id = "orchard" if v else "front"
var unlocked: Array[String] = ["front"]
var masks := {"front": PackedByteArray(), "orchard": PackedByteArray(), "pond": PackedByteArray()}
var coins := 0.0
var levels: Dictionary[StringName, int] = {}
var found: Array[StringName] = []
var runs := 0
var persist := true
var save_path := "user://overgrown.json"


func _ready() -> void:
	for id in UPGRADES:
		levels[id] = 0


func cut_radius() -> float: return 0.29 + 0.07 * levels[&"blades"]
func speed() -> float: return 1.7 + 0.28 * levels[&"motor"]
func battery_seconds() -> float: return 20.0 + 7.0 * levels[&"battery"]
func sharpness() -> float: return 0.30 + 0.20 * levels[&"sharp"]
func coin_multiplier() -> float: return 1.0 + 0.35 * levels[&"mulch"]
func is_pond() -> bool: return lawn_id == "pond"
func is_unlocked(id: String) -> bool: return id in unlocked
func shallow_speed() -> float: return clampf(0.58 + 0.14 * levels[&"reed_cutter"], 0.58, 1.0)
func reed_reward() -> int: return 40 + 25 * levels[&"reed_cutter"]


func unlock_lawn(id: String) -> void:
	if id in LAWNS and id not in unlocked:
		unlocked.append(id)


static func lawn_title(id: String) -> String:
	match id:
		"orchard": return "Orchard"
		"pond": return "The Pond"
		_: return "Front lawn"


## Speed factor when pushing through grass of the given toughness (0..1).
func drag(toughness: float) -> float:
	return clampf(1.0 - maxf(0.0, toughness - sharpness()) * 1.15, 0.35, 1.0)


func cost(id: StringName) -> int:
	var u := UPGRADES[id]
	return roundi(u.base * pow(u.growth, levels[id]))


func maxed(id: StringName) -> bool: return levels[id] >= UPGRADES[id].cap


func buddy_scale(id: StringName) -> float:
	return 0.62 + levels[id] * 0.07


func can_buy(id: StringName) -> bool:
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
		&"sharp": return "%d%%" % roundi(minf(sharpness(), 1.0) * 100)
		&"mulch": return "×%.2f" % coin_multiplier()
		&"reed_cutter": return "%d%% marsh" % roundi(shallow_speed() * 100)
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
	return true


func find_treasure(id: StringName, reward: int) -> void:
	if id in found: return
	found.append(id)
	add_coins(reward)
	treasure_found.emit(id, reward)


func current_mask() -> PackedByteArray:
	return masks[lawn_id]


func save_game(lawn_mask: PackedByteArray) -> void:
	masks[lawn_id] = lawn_mask
	if not persist: return
	var lawns := {}
	for id: String in masks:
		var mask: PackedByteArray = masks[id]
		if not mask.is_empty():
			lawns[id] = {mask = Marshalls.raw_to_base64(mask.compress(FileAccess.COMPRESSION_ZSTD)), mask_size = mask.size()}
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	f.store_string(JSON.stringify({
		coins = coins, levels = levels, found = found, runs = runs,
		buddy_modes = buddy_modes, orchard = orchard, lawn = lawn_id, unlocked = unlocked, lawns = lawns}))


func load_game() -> PackedByteArray:
	if not persist or not FileAccess.file_exists(save_path): return PackedByteArray()
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if data is not Dictionary or not data.has_all(["coins", "levels", "found", "runs"]):
		return PackedByteArray()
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
	coins = data.coins
	runs = int(data.runs)
	for id in UPGRADES:
		levels[id] = clampi(int(data.levels.get(id, 0)), 0, UPGRADES[id].cap)
	var modes: Variant = data.get("buddy_modes", [])
	buddy_modes.fill("Roam")
	if modes is Array:
		for i in mini(modes.size(), levels[&"buddy"]):
			if modes[i] in BUDDY_MODES: buddy_modes[i] = modes[i]
	found.assign(data.found.map(func(x: String) -> StringName: return StringName(x)))
	return current_mask()


func reset() -> void:
	buddy_modes.fill("Roam")
	coins = 0
	runs = 0
	lawn_id = "front"
	unlocked = ["front"]
	for id: String in masks: masks[id] = PackedByteArray()
	found.clear()
	for id in UPGRADES:
		levels[id] = 0
	if persist and FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
