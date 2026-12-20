extends RefCounted

## File persistence for the active campaign run log. The format is versioned
## JSON and each new run replaces the previous file so logs cannot pile up.
const VERSION := 1
const MAX_ENTRIES := 64

var path := "user://run_log.json"


func load_log() -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parser := JSON.new()
	if parser.parse(FileAccess.get_file_as_string(path)) != OK:
		return {}
	if not (parser.data is Dictionary):
		return {}
	var loaded: Dictionary = parser.data
	if int(loaded.get("version", 0)) != VERSION or not (loaded.get("entries") is Array):
		return {}
	return loaded


func reset_log(log: Dictionary, run: Dictionary) -> void:
	_remove_file()
	_replace_with_new(log, run)
	write_log(log)


func ensure_log(log: Dictionary, run: Dictionary) -> void:
	if int(log.get("version", 0)) == VERSION and log.get("entries") is Array:
		return
	_replace_with_new(log, run)


func write_log(log: Dictionary) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(log, "  "))
	file.close()
	return true


func append_event(log: Dictionary, entry: Dictionary, run: Dictionary) -> void:
	ensure_log(log, run)
	var entries: Array = log["entries"]
	entries.append(entry)
	while entries.size() > MAX_ENTRIES:
		entries.pop_front()
	write_log(log)


func set_faction(log: Dictionary, run: Dictionary, faction_id: String) -> void:
	ensure_log(log, run)
	log["faction"] = faction_id
	write_log(log)


func _remove_file() -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _replace_with_new(log: Dictionary, run: Dictionary) -> void:
	log.clear()
	log.merge({
		"version": VERSION,
		"run_seed": int(run.get("seed", 0)),
		"faction": str(run.get("faction", "")),
		"started_at": Time.get_datetime_string_from_system(true),
		"entries": [],
	})
