extends RefCounted

## File persistence for the active campaign run log. The format is versioned
## JSON and each new run replaces the previous file so logs cannot pile up.
## A matching plain-text transcript is written beside the JSON for quick reading.
const VERSION := 1
const MAX_ENTRIES := 256

var path := "user://run_log.json"


static func text_path_for(log_path: String) -> String:
	if log_path.ends_with(".json"):
		return log_path.substr(0, log_path.length() - 5) + ".txt"
	return log_path + ".txt"


func text_path() -> String:
	return text_path_for(path)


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
	var ok := _write_json(log)
	_write_text(log)
	return ok


func _write_json(log: Dictionary) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(log, "  "))
	file.close()
	return true


func _write_text(log: Dictionary) -> void:
	var file := FileAccess.open(text_path(), FileAccess.WRITE)
	if file == null:
		return
	file.store_string(render_text(log))
	file.close()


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


func set_field(log: Dictionary, run: Dictionary, key: String, value: Variant) -> void:
	ensure_log(log, run)
	log[key] = value
	write_log(log)


## Refresh run metadata and rewrite both files, creating the transcript for old logs.
func sync_run_fields(log: Dictionary, run: Dictionary) -> void:
	ensure_log(log, run)
	log["opening"] = str(run.get("opening", "starter"))
	log["tier"] = int(run.get("tier", 0))
	write_log(log)


## Render the bounded event list as a compact, grouped plain-text transcript.
func render_text(log: Dictionary) -> String:
	var lines := PackedStringArray()
	lines.append("MONSTER BATTLE CCG - LAST RUN")
	lines.append(_header_line(log))
	lines.append("")
	var entries = log.get("entries", [])
	if entries is Array:
		var state := {"in_battle": false, "battle_no": 0}
		for raw in entries:
			if raw is Dictionary:
				var line := format_entry(raw, state)
				if not line.is_empty():
					lines.append(line)
	return "\n".join(lines) + "\n"


func _header_line(log: Dictionary) -> String:
	var parts: Array = []
	var opening := str(log.get("opening", "starter"))
	if not opening.is_empty():
		parts.append("%s opening" % opening.capitalize())
	var tier := int(log.get("tier", 0))
	if tier > 0:
		parts.append("tier %d" % tier)
	parts.append("seed %d" % int(log.get("run_seed", 0)))
	var started := str(log.get("started_at", ""))
	if not started.is_empty():
		parts.append("started %s" % started)
	return " | ".join(PackedStringArray(parts))


func format_entry(entry: Dictionary, state: Dictionary) -> String:
	var event := str(entry.get("event", ""))
	match event:
		"faction":
			return _format_faction(entry)
		"deck":
			return _format_deck(entry)
		"recruit":
			return "DRAFT | took %s | %s | node %d" % [
				_card_text(entry), _source_text(entry), int(entry.get("node", 0))
			]
		"skip":
			return "DRAFT | skipped | %s | node %d" % [
				_source_text(entry), int(entry.get("node", 0))
			]
		"remove":
			return "REMOVE | %s | %s | node %d" % [
				_card_text(entry), _source_text(entry), int(entry.get("node", 0))
			]
		"camp":
			return _format_camp(entry)
		"help":
			return _format_help(entry)
		"battle_start":
			return _format_battle_start(entry, state)
		"play":
			var side := "your" if str(entry.get("target_side", "player")) == "player" else "enemy"
			return "%sR%d PLAY | %s -> %s slot %d" % [
				_battle_indent(state), int(entry.get("round", 0)),
				_card_text(entry), side, int(entry.get("target_pos", 0))
			]
		"sacrifice":
			var from_hand := str(entry.get("from", "hand")) == "hand"
			var where := "hand" if from_hand else "board slot %d" % int(entry.get("pos", 0))
			return "%sR%d SACRIFICE | %s (%s)" % [
				_battle_indent(state), int(entry.get("round", 0)), _card_text(entry), where
			]
		"end_turn":
			return "%sR%d END TURN" % [_battle_indent(state), int(entry.get("round", 0))]
		"surrender":
			return "%sR%d SURRENDER" % [_battle_indent(state), int(entry.get("round", 0))]
		"battle":
			return _format_battle_result(entry, state)
		"retry":
			return "RETRY | %s" % _where_text(entry)
		"run_clear":
			return "RUN COMPLETE | %d nodes | %d rounds" % [
				int(entry.get("nodes", 0)), int(entry.get("rounds", 0))
			]
		"hydra":
			return "HYDRA | %s | %d damage | hp %d -> %d | %d round%s" % [
				"SLAIN" if bool(entry.get("won", false)) else "SURVIVED",
				int(entry.get("damage", 0)), int(entry.get("hp_before", 0)),
				int(entry.get("hp_after", 0)), int(entry.get("rounds", 0)),
				"" if int(entry.get("rounds", 0)) == 1 else "s"
			]
		_:
			return "%s | %s" % [event.to_upper(), JSON.stringify(entry)]


func _format_faction(entry: Dictionary) -> String:
	var label := str(entry.get("primary_name", entry.get("primary", "?")))
	var partner := str(entry.get("secondary_name", entry.get("secondary", "")))
	if not partner.is_empty():
		label += " + " + partner
	var parts: Array = ["FACTION | " + label]
	var opening := str(entry.get("opening", ""))
	if not opening.is_empty():
		parts.append("%s opening" % opening)
	var tier_name := str(entry.get("tier_name", ""))
	if not tier_name.is_empty():
		parts.append("tier %d %s" % [int(entry.get("tier", 0)), tier_name])
	return " | ".join(PackedStringArray(parts))


func _format_deck(entry: Dictionary) -> String:
	var counts := "%dm/%di" % [int(entry.get("monsters", 0)), int(entry.get("items", 0))]
	var action := str(entry.get("action", ""))
	if action == "auto":
		return "DECK | auto-build | " + counts
	if action == "done":
		return "DECK | locked | " + counts
	var verb := "add" if action == "add" else "remove"
	return "DECK | %s %s | %s" % [verb, _card_text(entry), counts]


func _format_camp(entry: Dictionary) -> String:
	var line := "CAMP | " + str(entry.get("option", "")).capitalize()
	var detail := str(entry.get("detail", ""))
	if not detail.is_empty():
		line += " | " + detail
	var act := str(entry.get("act", ""))
	if not act.is_empty():
		line += " | " + act
	return line


func _format_help(entry: Dictionary) -> String:
	var option := str(entry.get("option", ""))
	var label := option.capitalize()
	if option == "crystal":
		label = "Crystal +1"
	elif option == "rest":
		label = "Camp Rest +1"
	var state := "on" if bool(entry.get("enabled", false)) else "off"
	return "HELP | %s | %s" % [label, state]


func _format_battle_start(entry: Dictionary, state: Dictionary) -> String:
	state["in_battle"] = true
	state["battle_no"] = int(state.get("battle_no", 0)) + 1
	var line := "BATTLE %d | %s" % [int(state["battle_no"]), _where_text(entry)]
	if entry.has("enemy_monsters"):
		line += " | enemy %dm+%di" % [
			int(entry.get("enemy_monsters", 0)), int(entry.get("enemy_items", 0))
		]
	if entry.has("player_crystals"):
		line += " | crystals %dv%d" % [
			int(entry.get("player_crystals", 0)), int(entry.get("enemy_crystals", 0))
		]
	return line


func _format_battle_result(entry: Dictionary, state: Dictionary) -> String:
	var won := bool(entry.get("won", false))
	var result := "WIN" if won else "LOSS"
	var rounds := int(entry.get("rounds", 0))
	var rounds_text := "%d round%s" % [rounds, "" if rounds == 1 else "s"]
	if bool(state.get("in_battle", false)):
		state["in_battle"] = false
		return "  RESULT | %s in %s" % [result, rounds_text]
	return "BATTLE | %s | %s in %s" % [_where_text(entry), result, rounds_text]


func _battle_indent(state: Dictionary) -> String:
	return "  " if bool(state.get("in_battle", false)) else ""


func _where_text(entry: Dictionary) -> String:
	var title := str(entry.get("title", ""))
	var node_id := str(entry.get("node_id", ""))
	var node_type := str(entry.get("node_type", ""))
	if title.is_empty() and node_id.is_empty():
		return "node %d" % int(entry.get("node", 0))
	var out := title if not title.is_empty() else node_id
	if not title.is_empty() and not node_id.is_empty():
		out += " (%s)" % node_id
	if not node_type.is_empty():
		out += " [%s]" % node_type
	return out


func _card_text(entry: Dictionary) -> String:
	var card_id := str(entry.get("card", ""))
	var card_name := str(entry.get("card_name", ""))
	if card_name.is_empty() or card_name == card_id:
		return card_id
	if card_id.is_empty():
		return card_name
	return "%s (%s)" % [card_name, card_id]


func _source_text(entry: Dictionary) -> String:
	var source := str(entry.get("source", ""))
	return source if not source.is_empty() else "victory"


func _remove_file() -> void:
	for target in [path, text_path()]:
		if FileAccess.file_exists(target):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(target))


func _replace_with_new(log: Dictionary, run: Dictionary) -> void:
	log.clear()
	log.merge({
		"version": VERSION,
		"run_seed": int(run.get("seed", 0)),
		"faction": str(run.get("faction", "")),
		"opening": str(run.get("opening", "starter")),
		"tier": int(run.get("tier", 0)),
		"started_at": Time.get_datetime_string_from_system(true),
		"entries": [],
	})
