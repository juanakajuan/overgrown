extends Node
## Optional Steamworks achievement bridge.
## Forwards unlocked Overgrown achievement IDs to Engine.get_singleton("Steam")
## whenever a GodotSteam GDExtension is present, and acts as a clean no-op in
## itch.io / DRM-free / headless builds where Steam is absent.

## Stable 1:1 mapping from Overgrown's 18 internal achievement IDs to Steamworks API names.
const ACHIEVEMENT_API_MAP: Dictionary[StringName, String] = {
	&"first_cut": "ACH_FIRST_CUT",
	&"front_restored": "ACH_FRONT_RESTORED",
	&"orchard_harvest": "ACH_ORCHARD_HARVEST",
	&"pond_restored": "ACH_POND_RESTORED",
	&"greenhouse_finale": "ACH_GREENHOUSE_FINALE",
	&"all_lawns_complete": "ACH_ALL_LAWNS_COMPLETE",
	&"zero_bump_trip": "ACH_ZERO_BUMP_TRIP",
	&"flow_master": "ACH_FLOW_MASTER",
	&"bramble_buster": "ACH_BRAMBLE_BUSTER",
	&"reed_runner": "ACH_REED_RUNNER",
	&"solar_powered": "ACH_SOLAR_POWERED",
	&"weatherproof": "ACH_WEATHERPROOF",
	&"buddy_squad": "ACH_BUDDY_SQUAD",
	&"fashionista": "ACH_FASHIONISTA",
	&"contract_pro": "ACH_CONTRACT_PRO",
	&"collector": "ACH_COLLECTOR",
	&"shutterbug": "ACH_SHUTTERBUG",
	&"next_season": "ACH_NEXT_SEASON",
}

## Optional mock/stub override for automated testing when GodotSteam is not loaded.
var _steam_override: Object = null


func _ready() -> void:
	if Game != null and not Game.achievement_unlocked.is_connected(_on_achievement_unlocked):
		Game.achievement_unlocked.connect(_on_achievement_unlocked)


func _exit_tree() -> void:
	if Game != null and Game.achievement_unlocked.is_connected(_on_achievement_unlocked):
		Game.achievement_unlocked.disconnect(_on_achievement_unlocked)
	_steam_override = null


## Returns the Steam API name for an internal achievement ID, or "" if unmapped.
static func steam_api_name(id: StringName) -> String:
	return String(ACHIEVEMENT_API_MAP.get(id, ""))


## Returns true if every entry in Achievements.CATALOG has a unique, non-empty Steam API name.
static func validate_catalog_mapping() -> bool:
	if ACHIEVEMENT_API_MAP.size() != Achievements.CATALOG.size():
		return false
	var seen := {}
	for entry: Dictionary in Achievements.CATALOG:
		var id: StringName = entry.id
		var api_name := steam_api_name(id)
		if api_name.is_empty() or seen.has(api_name):
			return false
		seen[api_name] = true
	return true


## Injects a mock Steam object for tests (pass null to restore Engine singleton lookup).
func set_steam_override(mock_steam: Object) -> void:
	_steam_override = mock_steam


## Returns the active Steamworks singleton (or test override), or null when unavailable.
func get_steam() -> Object:
	if _steam_override != null:
		return _steam_override
	if Engine.has_singleton(&"Steam"):
		return Engine.get_singleton(&"Steam")
	return null


func is_available() -> bool:
	return get_steam() != null


## Forwards a single unlocked achievement to Steamworks. Returns true if forwarded.
func unlock_achievement(id: StringName, store := true) -> bool:
	var api_name := steam_api_name(id)
	if api_name.is_empty():
		return false
	var steam := get_steam()
	if steam == null:
		return false
	if not steam.has_method(&"setAchievement"):
		return false
	steam.call(&"setAchievement", api_name)
	if store and steam.has_method(&"storeStats"):
		steam.call(&"storeStats")
	return true


## Syncs all currently unlocked achievements in Game.achievements to Steamworks in one storeStats flush.
func sync_all_unlocked() -> int:
	var steam := get_steam()
	if steam == null or Game == null or Game.achievements == null:
		return 0
	if not steam.has_method(&"setAchievement"):
		return 0
	var synced := 0
	for entry: Dictionary in Achievements.CATALOG:
		var id: StringName = entry.id
		if Game.achievements.is_unlocked(id):
			if unlock_achievement(id, false):
				synced += 1
	if synced > 0 and steam.has_method(&"storeStats"):
		steam.call(&"storeStats")
	return synced


func _on_achievement_unlocked(id: StringName) -> void:
	unlock_achievement(id, true)
