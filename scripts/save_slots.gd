class_name SaveSlots
extends RefCounted
## Manages 3 independent save slots, legacy single-file migration, and slot summaries.

const SLOT_COUNT := 3

static var base_dir := "user://"


static func slot_path(slot: int) -> String:
	var idx := clampi(slot, 1, SLOT_COUNT)
	return base_dir.path_join("overgrown_slot_%d.json" % idx)


static func legacy_path() -> String:
	return base_dir.path_join("overgrown.json")


static func _ensure_base_dir() -> void:
	if base_dir == "user://" or base_dir == "user:": return
	DirAccess.make_dir_recursive_absolute(base_dir)


## Seamlessly migrates legacy user://overgrown.json into Slot 1 if Slot 1 is empty.
static func migrate_legacy() -> bool:
	var src := legacy_path()
	var dst := slot_path(1)
	if not FileAccess.file_exists(src) or FileAccess.file_exists(dst):
		return false
	_ensure_base_dir()
	var raw := FileAccess.get_file_as_string(src)
	if raw.is_empty():
		return false
	var f := FileAccess.open(dst, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(raw)
	f.close()
	if FileAccess.file_exists(dst) and not FileAccess.get_file_as_string(dst).is_empty():
		DirAccess.remove_absolute(src)
		return true
	return false


static func slot_exists(slot: int) -> bool:
	return FileAccess.file_exists(slot_path(slot))


static func any_slot_exists() -> bool:
	for i in range(1, SLOT_COUNT + 1):
		if slot_exists(i): return true
	return false


static func delete_slot(slot: int) -> bool:
	var path := slot_path(slot)
	if not FileAccess.file_exists(path):
		return false
	DirAccess.remove_absolute(path)
	return not FileAccess.file_exists(path)


static func most_recent_slot() -> int:
	var best_slot := 1
	var best_time := -1
	for i in range(1, SLOT_COUNT + 1):
		var s := get_summary(i)
		if s.exists and int(s.updated_at) > best_time:
			best_time = int(s.updated_at)
			best_slot = i
	return best_slot


static func all_summaries() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in range(1, SLOT_COUNT + 1):
		out.append(get_summary(i))
	return out


static func get_summary(slot: int) -> Dictionary:
	var idx := clampi(slot, 1, SLOT_COUNT)
	var summary := {
		slot = idx,
		exists = false,
		lawn_id = "front",
		lawn_title = Game.lawn_title("front"),
		progress = 0.0,
		coins = 0.0,
		season = 1,
		runs = 0,
		updated_at = 0,
	}
	var path := slot_path(idx)
	if not FileAccess.file_exists(path):
		return summary
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if data is not Dictionary or not data.has_all(["coins", "levels", "found", "runs"]):
		return summary
	var saved_lawn: String = str(data.get("lawn", "orchard" if data.get("orchard", false) else "front"))
	var lawn_id := saved_lawn if saved_lawn in Game.LAWNS else "front"
	var season := 1
	var prestige_raw: Variant = data.get("prestige", null)
	if prestige_raw is Dictionary:
		season = maxi(1, int(prestige_raw.get("season", 1)))
	var progress := _extract_progress(data, lawn_id)
	var updated_at := int(data.get("updated_at", FileAccess.get_modified_time(path)))
	summary.exists = true
	summary.lawn_id = lawn_id
	summary.lawn_title = Game.lawn_title(lawn_id)
	summary.progress = clampf(progress, 0.0, 1.0)
	summary.coins = float(data.get("coins", 0.0))
	summary.season = season
	summary.runs = int(data.get("runs", 0))
	summary.updated_at = updated_at
	return summary


static func _extract_progress(data: Dictionary, lawn_id: String) -> float:
	var lp: Variant = data.get("lawn_progress", null)
	if lp is Dictionary and lp.has(lawn_id):
		return float(lp[lawn_id])
	if data.has("progress"):
		return float(data.get("progress", 0.0))
	# Fallback for legacy saves: sample the compressed cut mask directly.
	var lawns: Variant = data.get("lawns", {"front": data})
	if lawns is not Dictionary:
		return 0.0
	var entry: Variant = lawns.get(lawn_id, {})
	if entry is not Dictionary or not entry.has_all(["mask", "mask_size"]):
		return 0.0
	var expected := Lawn.RES * Lawn.RES * 4
	if int(entry.mask_size) != expected:
		return 0.0
	var mask := Marshalls.base64_to_raw(str(entry.mask)).decompress(expected, FileAccess.COMPRESSION_ZSTD)
	if mask.size() != expected:
		return 0.0
	var first := Lawn.FIRST
	var last := Lawn.RES - first
	var total := 0
	var cut := 0
	for y in range(first, last, 4):
		var row := y * Lawn.RES
		for x in range(first, last, 4):
			total += 1
			if mask[(row + x) * 4] > 0:
				cut += 1
	return float(cut) / float(maxi(1, total))


static func format_progress(p: float) -> String:
	if p >= 1.0: return "100%"
	if p >= 0.95: return "%.1f%%" % (floorf(p * 1000.0) / 10.0)
	return "%d%%" % floori(p * 100.0)
