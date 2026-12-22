class_name SaveManager
extends RefCounted
## Hilfsklasse für atomisches JSON-Speichern, rotierende Backups, Schema-Migrationen,
## getrennte Server-Spielerprofile (players/*.json) und persistente player_uid.
## Ohne Autoload-Abhängigkeit, damit sie auch direkt in Unit-Tests läuft.

const SAVE_SCHEMA: int = 3
const MAX_BACKUPS: int = 5
const PROFILE_PATH: String = "user://profile.json"

static var _backup_seq: int = 0


static func write_json_atomic(path: String, data: Dictionary) -> bool:
	var dir: String = path.get_base_dir()
	var mk_err: Error = DirAccess.make_dir_recursive_absolute(dir)
	if mk_err != OK:
		return false
	var tmp: String = path + ".tmp"
	var f: FileAccess = FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(data))
	f.flush()
	f.close()
	var err: Error = DirAccess.rename_absolute(tmp, path)
	if err != OK:
		DirAccess.remove_absolute(tmp)
		return false
	return true


static func read_json_safe(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var txt: String = FileAccess.get_file_as_string(path)
	if txt.is_empty():
		return {}
	var parsed: Variant = JSON.parse_string(txt)
	return parsed if typeof(parsed) == TYPE_DICTIONARY else {}


static func remove_dir_recursive(path: String) -> void:
	var d: DirAccess = DirAccess.open(path)
	if d == null:
		return
	for sub: String in d.get_directories():
		remove_dir_recursive(path.path_join(sub))
	for f: String in d.get_files():
		DirAccess.remove_absolute(path.path_join(f))
	DirAccess.remove_absolute(path)


static func detect_version(data: Dictionary) -> int:
	if data.is_empty():
		return 0
	if data.has("save_version"):
		return int(data.get("save_version", 0))
	if data.has("schema"):
		return int(data.get("schema", 0))
	return 1


static func migrate_world(data: Dictionary) -> Dictionary:
	var out: Dictionary = data.duplicate(true)
	var v: int = detect_version(out)
	if v < 2:
		var wr: Dictionary = {}
		if out.has("world") and typeof(out["world"]) == TYPE_DICTIONARY:
			wr = (out["world"] as Dictionary).duplicate(true)
		else:
			for key: String in ["time", "day", "weather", "wetness", "placed", "houses"]:
				if out.has(key):
					wr[key] = out[key]
		out["world"] = wr
		if not out.has("vehicles") or typeof(out["vehicles"]) != TYPE_DICTIONARY:
			out["vehicles"] = {}
		if not out.has("dead_animals") or typeof(out["dead_animals"]) != TYPE_ARRAY:
			out["dead_animals"] = []
		out["police_heat"] = float(out.get("police_heat", 0.0))
	if v < 3:
		if not out.has("world") or typeof(out["world"]) != TYPE_DICTIONARY:
			out["world"] = {}
		var wr3: Dictionary = out["world"]
		if not wr3.has("world_vehicles") or typeof(wr3["world_vehicles"]) != TYPE_DICTIONARY:
			wr3["world_vehicles"] = {}
		if not out.has("vehicles") or typeof(out["vehicles"]) != TYPE_DICTIONARY:
			out["vehicles"] = {}
		if not out.has("dead_animals") or typeof(out["dead_animals"]) != TYPE_ARRAY:
			out["dead_animals"] = []
		out["police_heat"] = float(out.get("police_heat", 0.0))
		out["save_version"] = SAVE_SCHEMA
		out["schema"] = SAVE_SCHEMA
	elif out.has("world") and typeof(out["world"]) == TYPE_DICTIONARY:
		var wr_cur: Dictionary = out["world"]
		if not wr_cur.has("world_vehicles") or typeof(wr_cur["world_vehicles"]) != TYPE_DICTIONARY:
			wr_cur["world_vehicles"] = {}
	return out


static func migrate_player(data: Dictionary) -> Dictionary:
	var out: Dictionary = data.duplicate(true)
	var v: int = detect_version(out)
	if v < 2:
		if not out.has("profile") or typeof(out["profile"]) != TYPE_DICTIONARY:
			var prof: Dictionary = {}
			for key: String in ["player_name", "money", "inv", "inv_layout", "loaded", "mags", "health", "bac", "outfit", "truck", "owned_vehicles", "house", "furniture", "house_chest", "wardrobe", "photos", "story", "side_jobs", "stats", "trophies", "minimap_on"]:
				if out.has(key):
					prof[key] = out[key]
			out["profile"] = prof
		if not out.has("player_pos"):
			out["player_pos"] = null
		if not out.has("player_rot_y"):
			out["player_rot_y"] = 0.0
	if v < 3:
		if not out.has("profile") or typeof(out["profile"]) != TYPE_DICTIONARY:
			out["profile"] = {}
		if not out.has("player_uid") or typeof(out["player_uid"]) != TYPE_STRING:
			out["player_uid"] = ""
		out["save_version"] = SAVE_SCHEMA
		out["schema"] = SAVE_SCHEMA
	return out


static func backup_existing_slot(slot_dir: String, max_backups: int = MAX_BACKUPS) -> String:
	var world_file: String = slot_dir.path_join("world_save.json")
	var player_file: String = slot_dir.path_join("player_save.json")
	var players_dir: String = slot_dir.path_join("players")
	var has_world: bool = FileAccess.file_exists(world_file)
	var has_player: bool = FileAccess.file_exists(player_file)
	var has_players: bool = DirAccess.dir_exists_absolute(players_dir)
	if not has_world and not has_player and not has_players:
		return ""
	_backup_seq += 1
	var stamp: String = Time.get_datetime_string_from_system(true, false).replace("-", "").replace(":", "").replace("T", "_")
	var backups_root: String = slot_dir.path_join("backups")
	var backup_dir: String = backups_root.path_join("%s_%06d" % [stamp, _backup_seq])
	var mk_err: Error = DirAccess.make_dir_recursive_absolute(backup_dir)
	if mk_err != OK:
		return ""
	if has_world:
		DirAccess.copy_absolute(world_file, backup_dir.path_join("world_save.json"))
	if has_player:
		DirAccess.copy_absolute(player_file, backup_dir.path_join("player_save.json"))
	if has_players:
		var pd: DirAccess = DirAccess.open(players_dir)
		if pd != null:
			var bp: String = backup_dir.path_join("players")
			DirAccess.make_dir_recursive_absolute(bp)
			for f: String in pd.get_files():
				if f.ends_with(".json"):
					DirAccess.copy_absolute(players_dir.path_join(f), bp.path_join(f))
	_rotate_backups(backups_root, max_backups)
	return backup_dir


static func _rotate_backups(backups_root: String, max_backups: int) -> void:
	if max_backups < 1:
		return
	var d: DirAccess = DirAccess.open(backups_root)
	if d == null:
		return
	var dirs: PackedStringArray = d.get_directories()
	var list: Array[String] = []
	for name: String in dirs:
		list.append(name)
	list.sort()
	while list.size() > max_backups:
		var oldest: String = list.pop_front()
		remove_dir_recursive(backups_root.path_join(oldest))


static func safe_profile_key(key: String) -> String:
	var lower: String = key.to_lower()
	var clean: String = ""
	for i: int in lower.length():
		var ch: String = lower[i]
		if ch in "abcdefghijklmnopqrstuvwxyz0123456789_-":
			clean += ch
		else:
			clean += "_"
	if clean.is_empty():
		clean = "player"
	if clean != lower:
		clean = "%s_%s" % [clean.left(32), key.md5_text().left(8)]
	return clean


static func save_server_profiles(slot_dir: String, profiles: Dictionary) -> bool:
	var players_dir: String = slot_dir.path_join("players")
	var mk_err: Error = DirAccess.make_dir_recursive_absolute(players_dir)
	if mk_err != OK:
		return false
	var ok: bool = true
	for k: Variant in profiles:
		var key_str: String = str(k)
		var payload: Dictionary = {
			"save_version": SAVE_SCHEMA,
			"schema": SAVE_SCHEMA,
			"key": key_str,
			"profile": profiles[k],
		}
		var path: String = players_dir.path_join("%s.json" % safe_profile_key(key_str))
		if not write_json_atomic(path, payload):
			ok = false
	return ok


static func load_server_profiles(slot_dir: String, legacy_embedded: Dictionary = {}) -> Dictionary:
	var result: Dictionary = legacy_embedded.duplicate(true)
	var players_dir: String = slot_dir.path_join("players")
	var d: DirAccess = DirAccess.open(players_dir)
	if d == null:
		return result
	for f: String in d.get_files():
		if not f.ends_with(".json"):
			continue
		var raw: Dictionary = read_json_safe(players_dir.path_join(f))
		if raw.is_empty():
			continue
		var migrated: Dictionary = migrate_player(raw)
		var key_str: String = str(migrated.get("key", f.get_basename()))
		var prof: Variant = migrated.get("profile", {})
		if typeof(prof) == TYPE_DICTIONARY:
			result[key_str] = prof
	return result


static func load_or_create_player_uid(profile_path: String = PROFILE_PATH) -> String:
	var existing: Dictionary = read_json_safe(profile_path)
	var uid: String = str(existing.get("player_uid", "")).strip_edges()
	if not uid.is_empty():
		return uid
	var crypto: Crypto = Crypto.new()
	var bytes: PackedByteArray = crypto.generate_random_bytes(12)
	if bytes.size() == 12:
		uid = bytes.hex_encode()
	else:
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.randomize()
		uid = "%08x%08x%08x" % [rng.randi(), rng.randi(), rng.randi()]
	var data: Dictionary = {
		"save_version": SAVE_SCHEMA,
		"player_uid": uid,
		"created_at": Time.get_datetime_string_from_system(true, true),
	}
	write_json_atomic(profile_path, data)
	return uid
