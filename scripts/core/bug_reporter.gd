class_name BugReporter
extends RefCounted
## Plattformübergreifende Fehlerberichte unter user://bug_reports.md (ohne Autoloads).

const REPORT_PATH := "user://bug_reports.md"
const LEGACY_LOG_PATH := "user://bug_reports.log"


static func format_entry(meta: Dictionary, message: String) -> String:
	var clean_msg: String = message.strip_edges().replace("\r\n", " ").replace("\r", " ").replace("\n", " ")
	var pos_v: Variant = meta.get("pos", Vector3.ZERO)
	var pos: Vector3 = pos_v if pos_v is Vector3 else Vector3.ZERO
	var tag: String = "[%s | v%s | %s | %s | Tag %d %s | %s | Pos (%.1f, %.1f, %.1f) | €%d | %d FPS]" % [
		str(meta.get("timestamp", "")),
		str(meta.get("version", "?")),
		str(meta.get("mode", "single")),
		str(meta.get("player", "")),
		int(meta.get("day", 1)),
		str(meta.get("clock", "00:00")),
		str(meta.get("weather", "clear")),
		pos.x, pos.y, pos.z,
		int(meta.get("money", 0)),
		int(meta.get("fps", 0)),
	]
	return "- [ ] `%s` %s" % [tag, clean_msg]


static func append_report(path: String, entry_line: String) -> bool:
	var dir_abs: String = ProjectSettings.globalize_path(path.get_base_dir())
	if not dir_abs.is_empty():
		DirAccess.make_dir_recursive_absolute(dir_abs)
	var existing: String = ""
	if FileAccess.file_exists(path):
		existing = FileAccess.get_file_as_string(path)
		if not existing.is_empty() and not existing.ends_with("\n"):
			existing += "\n"
	else:
		existing = "# Saint Leonard — Gemeldete Fehler\n\n"
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(existing + entry_line + "\n")
	f.close()
	return true


static func read_entries(path: String, fallback_path: String = "") -> Array[String]:
	var entries: Array[String] = []
	if FileAccess.file_exists(path):
		for raw_line: String in FileAccess.get_file_as_string(path).split("\n"):
			var t: String = raw_line.strip_edges()
			if t.begins_with("- ["):
				entries.append(t)
	if entries.is_empty() and not fallback_path.is_empty() and FileAccess.file_exists(fallback_path):
		for raw_line: String in FileAccess.get_file_as_string(fallback_path).split("\n"):
			var t: String = raw_line.strip_edges()
			if not t.is_empty():
				entries.append(t)
	return entries
