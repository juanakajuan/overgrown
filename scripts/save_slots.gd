class_name SaveSlots
extends RefCounted
## Manages 3 independent save slots, legacy single-file migration, and slot summaries.

const SLOT_COUNT := 3

static var base_dir := "user://"


static func slot_path(slot: int) -> String:
	var idx := clampi(slot, 1, SLOT_COUNT)
	return base_dir.path_join("overgrown_slot_%d.json" % idx)


static func backup_path(path: String) -> String:
	return path + ".bak"


static func temp_path(path: String) -> String:
	return path + ".tmp"


static func legacy_path() -> String:
	return base_dir.path_join("overgrown.json")


static func _ensure_parent_dir(path: String) -> void:
	var dir := path.get_base_dir()
	if dir.is_empty() or dir == "user://" or dir == "user:":
		return
	DirAccess.make_dir_recursive_absolute(dir)


static func is_valid_save_dict(data: Variant) -> bool:
	return data is Dictionary and (data as Dictionary).has_all(["coins", "levels", "found", "runs"])


static func _parse_save_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var raw := FileAccess.get_file_as_string(path)
	if raw.is_empty():
		return {}
	var data: Variant = JSON.parse_string(raw)
	if is_valid_save_dict(data):
		return data as Dictionary
	return {}


## Crash-safe atomic save write: writes to .tmp, flushes, backs up prior valid .json to .bak, then renames .tmp -> .json.
static func write_atomic(path: String, payload: String) -> bool:
	if payload.is_empty():
		return false
	_ensure_parent_dir(path)
	var tmp := temp_path(path)
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(payload)
	f.flush()
	f.close()
	if not FileAccess.file_exists(tmp) or FileAccess.get_file_as_string(tmp).is_empty():
		if FileAccess.file_exists(tmp):
			DirAccess.remove_absolute(tmp)
		return false
	# Preserve the last known-good primary save as .bak before replacing it.
	if FileAccess.file_exists(path) and not _parse_save_file(path).is_empty():
		var bak := backup_path(path)
		var copy_err := DirAccess.copy_absolute(path, bak)
		if copy_err != OK:
			push_warning("SaveSlots: failed to write backup '%s' (err=%d)." % [bak, copy_err])
	var rename_err := DirAccess.rename_absolute(tmp, path)
	if rename_err != OK:
		if FileAccess.file_exists(tmp):
			DirAccess.remove_absolute(tmp)
		push_warning("SaveSlots: atomic rename '%s' -> '%s' failed (err=%d)." % [tmp, path, rename_err])
		return false
	return true


## Loads a validated save dictionary from path, automatically recovering from .bak if primary is missing or corrupt.
static func read_save_dict(path: String) -> Dictionary:
	var primary := _parse_save_file(path)
	if not primary.is_empty():
		return primary
	var bak := backup_path(path)
	var backup := _parse_save_file(bak)
	if not backup.is_empty():
		var reason := "corrupt" if FileAccess.file_exists(path) else "missing"
		push_warning("SaveSlots: primary save '%s' is %s; recovered from '%s'." % [path, reason, bak])
		DirAccess.copy_absolute(bak, path)
		return backup
	return {}


static func remove_files(path: String) -> bool:
	var existed := false
	for p in [path, backup_path(path), temp_path(path)]:
		if FileAccess.file_exists(p):
			existed = true
			DirAccess.remove_absolute(p)
	if not existed:
		return false
	return not FileAccess.file_exists(path) and not FileAccess.file_exists(backup_path(path)) and not FileAccess.file_exists(temp_path(path))


## Seamlessly migrates legacy user://overgrown.json into Slot 1 if Slot 1 is empty.
static func migrate_legacy() -> bool:
	var src := legacy_path()
	var dst := slot_path(1)
	if not FileAccess.file_exists(src) or slot_exists(1):
		return false
	var raw := FileAccess.get_file_as_string(src)
	if raw.is_empty():
		return false
	if write_atomic(dst, raw) and FileAccess.file_exists(dst) and not FileAccess.get_file_as_string(dst).is_empty():
		DirAccess.remove_absolute(src)
		return true
	return false


static func slot_exists(slot: int) -> bool:
	var path := slot_path(slot)
	return FileAccess.file_exists(path) or FileAccess.file_exists(backup_path(path))


static func any_slot_exists() -> bool:
	for i in range(1, SLOT_COUNT + 1):
		if slot_exists(i): return true
	return false


static func delete_slot(slot: int) -> bool:
	return remove_files(slot_path(slot))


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
	var data := read_save_dict(path)
	if data.is_empty():
		return summary
	var saved_lawn: String = str(data.get("lawn", "orchard" if data.get("orchard", false) else "front"))
	var lawn_id := saved_lawn if saved_lawn in Game.LAWNS else "front"
	var season := 1
	var prestige_raw: Variant = data.get("prestige", null)
	if prestige_raw is Dictionary:
		season = maxi(1, int(prestige_raw.get("season", 1)))
	var progress := _extract_progress(data, lawn_id)
	var mtime_path := path if FileAccess.file_exists(path) else backup_path(path)
	var updated_at := int(data.get("updated_at", FileAccess.get_modified_time(mtime_path)))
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
