extends SceneTree
## Leichtgewichtiger Unit-Test-Runner ohne externe Addons.
## Aufruf: <godot> --headless --path . --script tools/run_unit_tests.gd

var _passed: int = 0
var _failed: int = 0
var _save_mgr: GDScript


func _init() -> void:
	print("=== UNIT TESTS START ===")
	_test_json_round_trip()
	_test_save_version_default()
	_test_items_catalog_load()
	_save_mgr = ResourceLoader.load("res://scripts/core/save_manager.gd", "", ResourceLoader.CACHE_MODE_IGNORE) as GDScript
	_assert_true(_save_mgr != null, "save_manager.gd loads standalone as GDScript")
	if _save_mgr != null:
		var tmp_root: String = "user://unit_test_tmp_%d" % Time.get_unix_time_from_system()
		_test_save_manager_atomic_io(tmp_root)
		_test_save_manager_migrations()
		_test_save_manager_backup_rotation(tmp_root)
		_test_save_manager_split_profiles(tmp_root)
		_test_save_manager_player_uid(tmp_root)
		_test_bug_reporter(tmp_root)
		_save_mgr.call("remove_dir_recursive", tmp_root)
	_test_ownership_rules()
	_test_economy_rules()
	_test_repair_logic()
	_test_distant_audio()
	_test_audio_assets_exist()
	_test_bed_layout_scene()
	_test_game_state_constants()
	_test_npc_perception()
	_test_perf_profiler()
	print("UNIT TESTS FERTIG: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _assert_true(cond: bool, label: String) -> void:
	if cond:
		_passed += 1
		print("[PASS] %s" % label)
	else:
		_failed += 1
		print("[FAIL] %s" % label)


func _assert_eq(actual: Variant, expected: Variant, label: String) -> void:
	if actual == expected:
		_passed += 1
		print("[PASS] %s" % label)
	else:
		_failed += 1
		print("[FAIL] %s (expected=%s, actual=%s)" % [label, str(expected), str(actual)])


func _test_json_round_trip() -> void:
	var sample: Dictionary = {
		"save_version": 2,
		"player": {"uid": "test_01", "money": 600, "pos": [10.5, 2.0, -4.25]},
		"vehicle": {"id": "truck_01", "fuel": 55.5, "locked": true},
	}
	var raw: String = JSON.stringify(sample)
	var parsed: Variant = JSON.parse_string(raw)
	_assert_true(parsed is Dictionary, "json round-trip parses to Dictionary")
	if not (parsed is Dictionary):
		return
	var data: Dictionary = parsed
	# JSON deserializes numbers as floats; verify explicit int casting pattern.
	_assert_eq(int(data.get("save_version", 0)), 2, "json round-trip save_version cast to int")
	var player: Dictionary = data.get("player", {})
	_assert_eq(str(player.get("uid", "")), "test_01", "json round-trip preserves player uid")
	_assert_eq(int(player.get("money", -1)), 600, "json round-trip money cast to int")
	var vehicle: Dictionary = data.get("vehicle", {})
	_assert_eq(bool(vehicle.get("locked", false)), true, "json round-trip preserves boolean")


func _test_save_version_default() -> void:
	var legacy: Dictionary = {"world": {"day": 3}}
	var version: int = int(legacy.get("save_version", 0))
	_assert_eq(version, 0, "legacy save missing save_version defaults to 0")


func _test_items_catalog_load() -> void:
	var script: Variant = ResourceLoader.load("res://scripts/core/items.gd", "", ResourceLoader.CACHE_MODE_IGNORE)
	_assert_true(script is GDScript, "items.gd loads standalone as GDScript")
	if script is GDScript:
		var constants: Dictionary = (script as GDScript).get_script_constant_map()
		_assert_true(constants.has("ITEMS"), "items.gd defines ITEMS constant")
		_assert_true(constants.has("SHOP_NAMES"), "items.gd defines SHOP_NAMES constant")


func _test_save_manager_atomic_io(tmp_root: String) -> void:
	var path: String = tmp_root.path_join("io/sample.json")
	var payload: Dictionary = {"save_version": 3, "money": 750, "ok": true}
	var wrote: bool = bool(_save_mgr.call("write_json_atomic", path, payload))
	_assert_true(wrote, "SaveManager atomic write succeeds")
	var read_back: Dictionary = _save_mgr.call("read_json_safe", path)
	_assert_eq(int(read_back.get("money", 0)), 750, "SaveManager atomic read preserves money")
	_assert_eq(bool(read_back.get("ok", false)), true, "SaveManager atomic read preserves bool")
	var missing: Dictionary = _save_mgr.call("read_json_safe", tmp_root.path_join("io/missing.json"))
	_assert_true(missing.is_empty(), "SaveManager read_json_safe returns empty dict for missing file")


func _test_save_manager_migrations() -> void:
	var legacy_world: Dictionary = {
		"day": 4,
		"time": 15.5,
		"weather": "fog",
		"placed": [{"uid": 1, "type": "still"}],
		"houses": {"0": {"owner": "Simon"}},
	}
	var migrated_w: Dictionary = _save_mgr.call("migrate_world", legacy_world)
	_assert_eq(int(migrated_w.get("save_version", 0)), 3, "migrate_world bumps legacy save to v3")
	var wr: Dictionary = migrated_w.get("world", {})
	_assert_eq(int(wr.get("day", 0)), 4, "migrate_world preserves day inside world dict")
	_assert_eq(str(wr.get("weather", "")), "fog", "migrate_world preserves weather")
	_assert_true((wr.get("placed", []) as Array).size() == 1, "migrate_world preserves placed array")
	_assert_true(migrated_w.get("vehicles", null) is Dictionary, "migrate_world defaults vehicles to Dictionary")
	_assert_true((migrated_w.get("world", {}) as Dictionary).get("world_vehicles", null) is Dictionary, "migrate_world defaults world.world_vehicles to Dictionary")
	_assert_true(migrated_w.get("dead_animals", null) is Array, "migrate_world defaults dead_animals to Array")
	_assert_eq(float(migrated_w.get("police_heat", -1.0)), 0.0, "migrate_world defaults police_heat to 0.0")
	_assert_true(not legacy_world.has("save_version"), "migrate_world does not mutate input dict")

	var legacy_player: Dictionary = {"player_name": "Simon", "money": 900, "inv": {"beer": 2}}
	var migrated_p: Dictionary = _save_mgr.call("migrate_player", legacy_player)
	_assert_eq(int(migrated_p.get("save_version", 0)), 3, "migrate_player bumps legacy save to v3")
	var prof: Dictionary = migrated_p.get("profile", {})
	_assert_eq(int(prof.get("money", 0)), 900, "migrate_player wraps legacy money into profile")
	_assert_true(migrated_p.has("player_uid"), "migrate_player ensures player_uid field")
	_assert_true(not legacy_player.has("save_version"), "migrate_player does not mutate input dict")


func _test_save_manager_backup_rotation(tmp_root: String) -> void:
	var slot_dir: String = tmp_root.path_join("slot_backup")
	var created: Array[String] = []
	for i: int in 7:
		_save_mgr.call("write_json_atomic", slot_dir.path_join("world_save.json"), {"save_version": 3, "seq": i})
		var bp: String = str(_save_mgr.call("backup_existing_slot", slot_dir, 5))
		created.append(bp.get_file())
	var backups_dir: DirAccess = DirAccess.open(slot_dir.path_join("backups"))
	_assert_true(backups_dir != null, "backups directory created")
	if backups_dir == null:
		return
	var entries: Array[String] = []
	for name: String in backups_dir.get_directories():
		entries.append(name)
	entries.sort()
	_assert_eq(entries.size(), 5, "backup rotation retains exactly 5 backups")
	_assert_eq(entries[0], created[2], "backup rotation drops oldest 2 and keeps #3..#7")
	_assert_eq(entries[4], created[6], "backup rotation keeps newest backup #7")


func _test_save_manager_split_profiles(tmp_root: String) -> void:
	var slot_dir: String = tmp_root.path_join("slot_profiles")
	var key_umlaut: String = "Jäger"
	var key_ascii: String = "Jager"
	var profiles: Dictionary = {
		key_umlaut: {"money": 1200},
		key_ascii: {"money": 450},
	}
	var saved: bool = bool(_save_mgr.call("save_server_profiles", slot_dir, profiles))
	_assert_true(saved, "save_server_profiles writes split players/*.json")
	var legacy_embedded: Dictionary = {
		"LegacyOnly": {"money": 200},
		key_umlaut: {"money": 10},
	}
	var loaded: Dictionary = _save_mgr.call("load_server_profiles", slot_dir, legacy_embedded)
	_assert_eq(int((loaded.get(key_umlaut, {}) as Dictionary).get("money", 0)), 1200, "split profile overrides legacy embedded entry without ASCII collision")
	_assert_eq(int((loaded.get(key_ascii, {}) as Dictionary).get("money", 0)), 450, "distinct ASCII profile preserved alongside umlaut key")
	_assert_eq(int((loaded.get("LegacyOnly", {}) as Dictionary).get("money", 0)), 200, "legacy embedded profile falls back cleanly when no split file exists")


func _test_save_manager_player_uid(tmp_root: String) -> void:
	var profile_path: String = tmp_root.path_join("profile.json")
	var uid1: String = str(_save_mgr.call("load_or_create_player_uid", profile_path))
	var uid2: String = str(_save_mgr.call("load_or_create_player_uid", profile_path))
	_assert_eq(uid1.length(), 24, "player_uid has 24 hex characters")
	_assert_eq(uid1, uid2, "player_uid persists identically across calls")


func _test_bug_reporter(tmp_root: String) -> void:
	var br: GDScript = ResourceLoader.load("res://scripts/core/bug_reporter.gd", "", ResourceLoader.CACHE_MODE_IGNORE) as GDScript
	_assert_true(br != null, "bug_reporter.gd loads standalone as GDScript")
	if br == null:
		return
	var meta: Dictionary = {
		"timestamp": "2026-12-22T22:30:00",
		"version": "0.9",
		"mode": "client",
		"player": "Simon",
		"day": 2,
		"clock": "14:15",
		"weather": "clear",
		"pos": Vector3(12.5, 45.0, -8.2),
		"money": 1250,
		"fps": 60,
	}
	var line1: String = str(br.call("format_entry", meta, "Zeile 1\nZeile 2\r\n  Ende"))
	_assert_true(line1.begins_with("- [ ] `[2026-12-22T22:30:00 | v0.9 | client | Simon | Tag 2 14:15 | clear | Pos (12.5, 45.0, -8.2) | €1250 | 60 FPS]`"), "BugReporter.format_entry formats metadata header")
	_assert_true(not line1.contains("\n") and not line1.contains("\r"), "BugReporter.format_entry flattens newlines")
	_assert_true(line1.ends_with("Zeile 1 Zeile 2   Ende"), "BugReporter.format_entry preserves message text")

	var report_path: String = tmp_root.path_join("bugs/bug_reports.md")
	var legacy_path: String = tmp_root.path_join("bugs/legacy.log")
	var line2: String = str(br.call("format_entry", meta, "Zweiter Fehler"))
	_assert_true(bool(br.call("append_report", report_path, line1)), "BugReporter.append_report creates report file")
	_assert_true(bool(br.call("append_report", report_path, line2)), "BugReporter.append_report appends second report")
	var content: String = FileAccess.get_file_as_string(report_path)
	_assert_true(content.begins_with("# Saint Leonard — Gemeldete Fehler\n\n"), "BugReporter.append_report writes markdown header")
	var entries: Array = br.call("read_entries", report_path, legacy_path)
	_assert_eq(entries.size(), 2, "BugReporter.read_entries returns both saved entries")
	_assert_eq(str(entries[0]), line1, "BugReporter.read_entries preserves first entry")
	_assert_eq(str(entries[1]), line2, "BugReporter.read_entries preserves second entry")

	var lf: FileAccess = FileAccess.open(legacy_path, FileAccess.WRITE)
	lf.store_string("Legacy line A\n\nLegacy line B\n")
	lf.close()
	var fallback_entries: Array = br.call("read_entries", tmp_root.path_join("bugs/missing.md"), legacy_path)
	_assert_eq(fallback_entries.size(), 2, "BugReporter.read_entries falls back to legacy log when primary missing")

	var pm_src: String = FileAccess.get_file_as_string("res://scripts/ui/pause_menu.gd")
	_assert_true(not pm_src.contains("/Users/"), "pause_menu.gd contains no hardcoded /Users/ path")


func _test_ownership_rules() -> void:
	var own: GDScript = ResourceLoader.load("res://scripts/core/ownership.gd", "", ResourceLoader.CACHE_MODE_IGNORE) as GDScript
	_assert_true(own != null, "ownership.gd loads standalone as GDScript")
	if own == null:
		return
	var house_priv: Dictionary = {"owner": "Simon", "owner_uid": "uid_simon", "lock_mode": "owner"}
	_assert_true(bool(own.call("can_access_house", house_priv, "uid_simon", "Simon")), "house owner allowed by uid")
	_assert_true(not bool(own.call("can_access_house", house_priv, "uid_marco", "Marco")), "non-owner blocked from private house")
	var house_open: Dictionary = {"owner": "Simon", "owner_uid": "uid_simon", "lock_mode": "everyone"}
	_assert_true(bool(own.call("can_access_house", house_open, "uid_marco", "Marco")), "non-owner allowed in open house")
	var house_legacy: Dictionary = {"owner": "Simon"}
	_assert_true(bool(own.call("can_access_house", house_legacy, "uid_simon", "Simon")), "legacy house without owner_uid matches owner name")
	_assert_true(not bool(own.call("can_access_house", house_legacy, "uid_marco", "Marco")), "legacy house blocks non-owner by default")

	var veh_friends: Dictionary = {"owner_uid": "uid_simon", "owner_name": "Simon", "lock_mode": "friends"}
	_assert_true(bool(own.call("can_ride_vehicle", veh_friends, "uid_marco", "Marco")), "friends vehicle allows riding")
	_assert_true(not bool(own.call("can_drive_vehicle", veh_friends, "uid_marco", "Marco")), "friends vehicle blocks driving by non-owner")
	var veh_priv: Dictionary = {"owner_uid": "uid_simon", "owner_name": "Simon", "lock_mode": "owner"}
	_assert_true(not bool(own.call("can_ride_vehicle", veh_priv, "uid_marco", "Marco")), "private vehicle blocks riding by non-owner")
	_assert_true(bool(own.call("can_drive_vehicle", veh_priv, "uid_simon", "Simon")), "owner always drives private vehicle")
	var veh_open: Dictionary = {"owner_uid": "uid_simon", "owner_name": "Simon", "lock_mode": "everyone"}
	_assert_true(bool(own.call("can_drive_vehicle", veh_open, "uid_marco", "Marco")), "open vehicle allows driving by non-owner")

	_assert_eq(str(own.call("next_house_lock", "owner")), "everyone", "next_house_lock toggles owner -> everyone")
	_assert_eq(str(own.call("next_house_lock", "everyone")), "owner", "next_house_lock toggles everyone -> owner")
	_assert_eq(str(own.call("next_vehicle_lock", "friends")), "owner", "next_vehicle_lock cycles friends -> owner")
	_assert_eq(str(own.call("next_vehicle_lock", "owner")), "everyone", "next_vehicle_lock cycles owner -> everyone")
	_assert_eq(str(own.call("next_vehicle_lock", "everyone")), "friends", "next_vehicle_lock cycles everyone -> friends")
	_assert_eq(str(own.call("lock_label", "owner")), "Privat (nur ich)", "lock_label returns German text")


func _test_economy_rules() -> void:
	var eco: GDScript = ResourceLoader.load("res://scripts/core/economy.gd", "", ResourceLoader.CACHE_MODE_IGNORE) as GDScript
	_assert_true(eco != null, "economy.gd loads standalone as GDScript")
	if eco == null:
		return
	var ok_buy: Dictionary = eco.call("validate_buy", 500, "ammo", "gun", 2)
	_assert_true(bool(ok_buy.get("ok", false)), "valid ammo buy accepted")
	_assert_eq(int(ok_buy.get("total_cost", 0)), 50, "ammo buy cost = 2 * 25")
	_assert_eq(int(ok_buy.get("gives_qty", 0)), 20, "ammo buy gives = 2 * 10")
	_assert_eq(int(ok_buy.get("new_wallet", 0)), 450, "ammo buy deducts wallet")

	var broke: Dictionary = eco.call("validate_buy", 10, "ammo", "gun", 1)
	_assert_true(not bool(broke.get("ok", false)), "buy rejected when wallet too low")

	var wrong_shop: Dictionary = eco.call("validate_buy", 1000, "pistol", "super", 1)
	_assert_true(not bool(wrong_shop.get("ok", false)), "buy rejected at wrong shop")

	var bad_qty: Dictionary = eco.call("validate_buy", 1000, "beer", "super", 0)
	_assert_true(not bool(bad_qty.get("ok", false)), "buy rejected for qty 0")

	var over_qty: Dictionary = eco.call("validate_buy", 10000, "beer", "super", 100)
	_assert_true(not bool(over_qty.get("ok", false)), "buy rejected for qty > MAX_BUY_QTY")

	var unknown_it: Dictionary = eco.call("validate_buy", 1000, "magic_sword", "gun", 1)
	_assert_true(not bool(unknown_it.get("ok", false)), "buy rejected for unknown item")

	var ok_sell_raw: Dictionary = eco.call("validate_sell", {"meat": 3}, "meat", "butcher", 2)
	_assert_true(bool(ok_sell_raw.get("ok", false)), "butcher accepts raw meat")
	_assert_eq(int(ok_sell_raw.get("payout", 0)), 110, "butcher raw meat payout = 2 * 55")
	_assert_eq(int(ok_sell_raw.get("remaining", -1)), 1, "raw meat remaining = 1")

	var ok_sell_cooked: Dictionary = eco.call("validate_sell", {"meat_cooked": 1}, "meat_cooked", "butcher", 1)
	_assert_true(bool(ok_sell_cooked.get("ok", false)), "butcher accepts cooked meat")

	var pub_raw: Dictionary = eco.call("validate_sell", {"meat": 2}, "meat", "pub", 1)
	_assert_true(not bool(pub_raw.get("ok", false)), "pub rejects raw meat (Butcher only)")

	var pub_cooked: Dictionary = eco.call("validate_sell", {"meat_cooked": 2}, "meat_cooked", "pub", 1)
	_assert_true(not bool(pub_cooked.get("ok", false)), "pub rejects cooked meat (Butcher only)")

	var gas_meat: Dictionary = eco.call("validate_sell", {"meat": 2}, "meat", "gas", 1)
	_assert_true(not bool(gas_meat.get("ok", false)), "gas station rejects meat (Butcher only)")

	var no_inv: Dictionary = eco.call("validate_sell", {"meat": 1}, "meat", "butcher", 2)
	_assert_true(not bool(no_inv.get("ok", false)), "sell rejected when inventory insufficient")

	var tr_ok: Dictionary = eco.call("validate_transfer", 200, 75)
	_assert_true(bool(tr_ok.get("ok", false)) and int(tr_ok.get("new_sender_wallet", 0)) == 125, "valid transfer deducts sender wallet")
	_assert_true(not bool((eco.call("validate_transfer", 200, 0) as Dictionary).get("ok", false)), "transfer rejects 0")
	_assert_true(not bool((eco.call("validate_transfer", 50, 75) as Dictionary).get("ok", false)), "transfer rejects overdraft")

	_assert_eq(int(eco.call("death_cash_loss", 1000)), 100, "death cash loss 10% of 1000 = 100")
	_assert_eq(int(eco.call("death_cash_loss", 55)), 5, "death cash loss 10% of 55 = 5 (floor)")
	_assert_eq(int(eco.call("death_cash_loss", 0)), 0, "death cash loss of 0 = 0")
	_assert_eq(int(eco.call("death_cash_loss", -20)), 0, "death cash loss of negative = 0")

	_assert_true(bool((eco.call("validate_buy", 100, "snus", "super", 1) as Dictionary).get("ok", false)), "snus allowed at supermarket")
	_assert_true(bool((eco.call("validate_buy", 100, "snus", "gas", 1) as Dictionary).get("ok", false)), "snus allowed at gas station")
	_assert_true(not bool((eco.call("validate_buy", 100, "snus", "gun", 1) as Dictionary).get("ok", false)), "snus rejected at gun shop")

	_assert_true(bool(eco.call("is_important_npc", "Hubert")), "Hubert is important NPC")
	_assert_true(bool(eco.call("is_important_npc", "wirtin bibi")), "is_important_npc is case-insensitive")
	_assert_true(not bool(eco.call("is_important_npc", "Random Tourist")), "unknown NPC is not important")
	_assert_eq(int(eco.call("apply_npc_penalty", 2500)), 1500, "apply_npc_penalty deducts 1000 EUR")
	_assert_eq(int(eco.call("apply_npc_penalty", 400)), 0, "apply_npc_penalty clamps at 0")


func _test_repair_logic() -> void:
	var rl: GDScript = ResourceLoader.load("res://scripts/vehicles/repair_logic.gd", "", ResourceLoader.CACHE_MODE_IGNORE) as GDScript
	_assert_true(rl != null, "repair_logic.gd loads standalone as GDScript")
	if rl == null:
		return
	_assert_true(not bool(rl.call("needs_repair", 0.0)), "needs_repair false at 0.0")
	_assert_true(not bool(rl.call("needs_repair", 0.005)), "needs_repair false below eps")
	_assert_true(bool(rl.call("needs_repair", 0.1)), "needs_repair true at 0.1")
	_assert_eq(int(rl.call("repair_cost", 0.0)), 0, "repair_cost 0 when healthy")
	_assert_eq(int(rl.call("repair_cost", 0.02)), 15, "repair_cost uses min cost 15")
	_assert_eq(int(rl.call("repair_cost", 0.5)), 125, "repair_cost 50% = 125")
	_assert_eq(int(rl.call("repair_cost", 1.0)), 250, "repair_cost 100% = 250")
	_assert_true(absf(float(rl.call("apply_kit_repair", 0.8)) - 0.3) < 0.001, "apply_kit_repair reduces 0.8 -> 0.3")
	_assert_eq(float(rl.call("apply_kit_repair", 0.2)), 0.0, "apply_kit_repair clamps at 0.0")

	var eco: GDScript = ResourceLoader.load("res://scripts/core/economy.gd", "", ResourceLoader.CACHE_MODE_IGNORE) as GDScript
	if eco != null:
		_assert_true(bool((eco.call("validate_buy", 200, "repair_kit", "gas", 1) as Dictionary).get("ok", false)), "repair_kit allowed at gas station")
		_assert_true(bool((eco.call("validate_buy", 200, "repair_kit", "bauhaus", 1) as Dictionary).get("ok", false)), "repair_kit allowed at bauhaus")
		_assert_true(not bool((eco.call("validate_buy", 200, "repair_kit", "gun", 1) as Dictionary).get("ok", false)), "repair_kit rejected at gun shop")


func _test_distant_audio() -> void:
	var da: GDScript = ResourceLoader.load("res://scripts/audio/distant_audio.gd", "", ResourceLoader.CACHE_MODE_IGNORE) as GDScript
	_assert_true(da != null, "distant_audio.gd loads standalone as GDScript")
	if da == null:
		return
	_assert_eq(float(da.call("propagation_delay", 10.0)), 0.0, "propagation_delay instant below min dist")
	_assert_true(absf(float(da.call("propagation_delay", 343.0)) - 1.0) < 0.01, "propagation_delay 343m ~= 1.0s")
	_assert_eq(float(da.call("propagation_delay", 2000.0)), 2.5, "propagation_delay clamps at 2.5s")
	_assert_eq(float(da.call("lowpass_hz", 20.0, 75.0, 850.0)), 3200.0, "lowpass_hz bright when close")
	_assert_eq(float(da.call("lowpass_hz", 850.0, 75.0, 850.0)), 650.0, "lowpass_hz muffled at max_dist")
	var mid_hz: float = float(da.call("lowpass_hz", 462.5, 75.0, 850.0))
	_assert_true(mid_hz > 650.0 and mid_hz < 1800.0, "lowpass_hz interpolates smoothly in midground")
	_assert_eq(float(da.get("SHOT_MAX_DIST")), 800.0, "SHOT_MAX_DIST is 800m")
	_assert_eq(float(da.get("BOOM_MAX_DIST")), 1000.0, "BOOM_MAX_DIST is 1000m")
	_assert_true(bool(da.call("is_audible", 750.0, 800.0)), "is_audible shot true at 750m")
	_assert_true(not bool(da.call("is_audible", 850.0, 800.0)), "is_audible shot false at 850m")
	_assert_true(bool(da.call("is_audible", 950.0, 1000.0)), "is_audible boom true at 950m")
	_assert_true(not bool(da.call("is_audible", 1050.0, 1000.0)), "is_audible boom false at 1050m")


func _test_bed_layout_scene() -> void:
	var bl_script: GDScript = ResourceLoader.load("res://scripts/vehicles/bed_layout.gd", "", ResourceLoader.CACHE_MODE_IGNORE) as GDScript
	_assert_true(bl_script != null, "bed_layout.gd loads standalone as GDScript")
	var packed: PackedScene = ResourceLoader.load("res://scenes/vehicles/l200_bed_layout.tscn") as PackedScene
	_assert_true(packed != null, "l200_bed_layout.tscn loads as PackedScene")
	if packed != null:
		var inst: Node = packed.instantiate()
		_assert_true(inst is Node3D, "l200_bed_layout instantiates as Node3D")
		var slots_node: Node = inst.get_node_or_null("CargoSlots")
		_assert_true(slots_node != null and slots_node.get_child_count() >= 4, "l200_bed_layout has CargoSlots with >= 4 slots")
		_assert_true(inst.get_node_or_null("Tarp") != null, "l200_bed_layout has Tarp node")
		_assert_true(inst.get_node_or_null("Straps") != null, "l200_bed_layout has Straps node")
		inst.free()
	var al: GDScript = ResourceLoader.load("res://scripts/core/asset_loader.gd", "", ResourceLoader.CACHE_MODE_IGNORE) as GDScript
	_assert_true(al != null, "asset_loader.gd loads standalone as GDScript")
	if al != null and ResourceLoader.exists("res://assets/models/moonshine_keg.glb"):
		var keg_m: Node3D = al.call("load_model", "res://assets/models/moonshine_keg.glb", 0.48, func() -> Node3D: return Node3D.new(), false, 1, true)
		var kb: AABB = al.call("_compute_visual_aabb", keg_m)
		var kc: Vector3 = kb.get_center()
		_assert_true(absf(kc.x) < 0.05 and absf(kc.z) < 0.05, "moonshine_keg GLB centered on X/Z (center=%s)" % [kc])
		keg_m.free()


func _test_audio_assets_exist() -> void:
	var expected: Array[String] = [
		"res://assets/audio/weapons/gun_pistol.mp3",
		"res://assets/audio/weapons/gun_shotgun.mp3",
		"res://assets/audio/weapons/gun_bolt_action.mp3",
		"res://assets/audio/weapons/gun_assault_rifle.mp3",
		"res://assets/audio/weapons/gun_sniper.mp3",
		"res://assets/audio/weapons/gun_bazooka.mp3",
		"res://assets/audio/weapons/gun_distant.mp3",
		"res://assets/audio/weapons/cannon_fire.mp3",
		"res://assets/audio/weapons/explosion.mp3",
		"res://assets/audio/weapons/explosion_distant.mp3",
		"res://assets/audio/player/cough.mp3",
		"res://assets/audio/player/gulp.mp3",
		"res://assets/audio/player/burp.mp3",
		"res://assets/audio/player/thump.mp3",
		"res://assets/audio/vehicles/car_door.mp3",
		"res://assets/audio/vehicles/repair_clank.mp3",
		"res://assets/audio/vehicles/police_siren.mp3",
	]
	for surf: String in ["grass", "asphalt", "wood", "dirt"]:
		for idx: int in 3:
			expected.append("res://assets/audio/player/footstep_%s_%d.mp3" % [surf, idx])
	var missing: int = 0
	for p: String in expected:
		if not FileAccess.file_exists(p):
			missing += 1
			print("  MISSING AUDIO: %s" % p)
	_assert_eq(expected.size(), 29, "audio asset check covers 29 mono MP3 clips")
	_assert_eq(missing, 0, "all 29 real audio MP3 files exist")


func _test_game_state_constants() -> void:
	# Read constants from source so --script mode (no autoloads) emits zero ERROR lines.
	var src: String = FileAccess.get_file_as_string("res://scripts/core/game_state.gd")
	_assert_true(not src.is_empty(), "game_state.gd readable for constant check")
	if src.is_empty():
		return
	var re_day: RegEx = RegEx.new()
	re_day.compile("const DAY_MINUTES\\s*:=\\s*([0-9.]+)")
	var m_day: RegExMatch = re_day.search(src)
	_assert_true(m_day != null, "DAY_MINUTES constant declared in game_state.gd")
	if m_day != null:
		_assert_eq(float(m_day.get_string(1)), 40.0, "DAY_MINUTES updated to 40.0 (Q15)")
	var re_schema: RegEx = RegEx.new()
	re_schema.compile("const SAVE_SCHEMA\\s*:=\\s*([0-9]+)")
	var m_schema: RegExMatch = re_schema.search(src)
	var sm_consts: Dictionary = _save_mgr.get_script_constant_map()
	_assert_true(m_schema != null, "SAVE_SCHEMA constant declared in game_state.gd")
	if m_schema != null:
		_assert_eq(int(m_schema.get_string(1)), int(sm_consts.get("SAVE_SCHEMA", -1)), "GameState.SAVE_SCHEMA matches SaveManager.SAVE_SCHEMA")


func _test_npc_perception() -> void:
	var np: GDScript = ResourceLoader.load("res://scripts/npc/npc_perception.gd", "", ResourceLoader.CACHE_MODE_IGNORE) as GDScript
	_assert_true(np != null, "npc_perception.gd loads standalone as GDScript")
	if np != null:
		var close_shot: Dictionary = np.call("evaluate_noise", Vector3.ZERO, Vector3(15.0, 0.0, 0.0), 900.0, "shot", 0.0)
		_assert_eq(str(close_shot.get("kind", "")), "shot", "shot < 25m reacts as shot")
		_assert_eq(str(close_shot.get("expression", "")), "pain", "shot < 25m triggers pain expression")
		_assert_true(bool(close_shot.get("flinch", false)), "shot triggers flinch")

		var mid_shot: Dictionary = np.call("evaluate_noise", Vector3.ZERO, Vector3(60.0, 0.0, 0.0), 900.0, "shot", 0.0)
		_assert_eq(str(mid_shot.get("expression", "")), "surprised", "shot 25-95m triggers surprised expression")

		var far_shot: Dictionary = np.call("evaluate_noise", Vector3.ZERO, Vector3(150.0, 0.0, 0.0), 900.0, "shot", 0.0)
		_assert_true(far_shot.is_empty(), "shot > 95m ignored by village NPC")

		var cd_shot: Dictionary = np.call("evaluate_noise", Vector3.ZERO, Vector3(10.0, 0.0, 0.0), 900.0, "shot", 2.0)
		_assert_true(cd_shot.is_empty(), "active cooldown blocks NPC reaction")

		var horn_r: Dictionary = np.call("evaluate_noise", Vector3.ZERO, Vector3(20.0, 0.0, 0.0), 250.0, "horn", 0.0)
		_assert_eq(str(horn_r.get("expression", "")), "angry", "horn <= 35m triggers angry expression")

		var burp_r: Dictionary = np.call("evaluate_noise", Vector3.ZERO, Vector3(8.0, 0.0, 0.0), 35.0, "burp", 0.0)
		_assert_eq(str(burp_r.get("expression", "")), "surprised", "burp <= 14m triggers surprised expression")

		var step_r: Dictionary = np.call("evaluate_noise", Vector3.ZERO, Vector3(2.0, 0.0, 0.0), 20.0, "step", 0.0)
		_assert_true(step_r.is_empty(), "step noise ignored by village NPC")

	var lines: GDScript = ResourceLoader.load("res://scripts/npc/lines.gd", "", ResourceLoader.CACHE_MODE_IGNORE) as GDScript
	_assert_true(lines != null, "lines.gd loads standalone as GDScript")
	if lines != null:
		var rng := RandomNumberGenerator.new()
		rng.seed = 42
		for key: String in ["shot", "horn", "burp", "rain", "night"]:
			var bark: String = str(lines.call("pick_reaction", key, rng))
			_assert_true(not bark.is_empty(), "NpcLines.pick_reaction('%s') non-empty" % key)
		var amb: String = str(lines.call("pick_ambient", "Hubert", "rain", true, rng))
		_assert_true(not amb.is_empty(), "NpcLines.pick_ambient returns non-empty line")


func _test_perf_profiler() -> void:
	var pp: GDScript = ResourceLoader.load("res://scripts/core/perf_profiler.gd", "", ResourceLoader.CACHE_MODE_IGNORE) as GDScript
	_assert_true(pp != null, "perf_profiler.gd loads standalone as GDScript")
	if pp == null:
		return
	pp.call("reset_overrides")
	_assert_eq(str(pp.call("budget_status", 12.0)), "OK", "budget_status 12ms = OK")
	_assert_eq(str(pp.call("budget_status", 20.0)), "WARN", "budget_status 20ms = WARN")
	_assert_eq(str(pp.call("budget_status", 30.0)), "SLOW", "budget_status 30ms = SLOW")
	var inst: Variant = pp.new()
	inst.call("record_frame", 0.020)
	_assert_true(bool(inst.call("toggle_pass", "shadows")), "toggle_pass('shadows') turns shadows off")
	_assert_true(bool(pp.get("disable_shadows")), "disable_shadows flag is true")
	_assert_true(float(inst.get("baseline_ms")) > 0.0, "toggle_pass captures baseline_ms")
	_assert_true(bool(inst.call("has_any_override")), "has_any_override true while pass disabled")
	pp.call("reset_overrides")
	_assert_true(not bool(pp.get("disable_shadows")) and not bool(pp.call("has_any_override")), "reset_overrides clears all flags")
