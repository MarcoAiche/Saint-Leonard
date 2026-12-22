extends SceneTree
## Leichtgewichtiger Unit-Test-Runner ohne externe Addons.
## Aufruf: <godot> --headless --path . --script tools/run_unit_tests.gd

var _passed: int = 0
var _failed: int = 0


func _init() -> void:
	print("=== UNIT TESTS START ===")
	_test_json_round_trip()
	_test_save_version_default()
	_test_items_catalog_load()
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
