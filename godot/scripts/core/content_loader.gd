extends RefCounted

## Thin JSON loader. Rules/content validation lives in BattleRules so it can be
## exercised without booting a scene tree.


static func read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"ok": false, "error": "Missing content file: %s" % path}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary:
		return {"ok": false, "error": "Expected a JSON object in %s" % path}
	return {"ok": true, "data": parsed}


static func load_game_content(cards_path: String, setup_path: String) -> Dictionary:
	var card_file := read_json(cards_path)
	if not card_file.ok:
		return card_file
	var setup_file := read_json(setup_path)
	if not setup_file.ok:
		return setup_file
	var card_doc: Dictionary = card_file.data
	var setup: Dictionary = setup_file.data
	var card_entries = card_doc.get("cards", [])
	if not card_entries is Array:
		return {"ok": false, "error": "cards.json must contain a cards array"}
	var cards: Dictionary = {}
	var error_message := ""
	for entry in card_entries:
		if not entry is Dictionary:
			error_message = "Every card entry must be an object"
			break
		var id := str(entry.get("id", ""))
		if id.is_empty():
			error_message = "Every card needs a non-empty id"
			break
		if cards.has(id):
			error_message = "Duplicate card id: %s" % id
			break
		cards[id] = entry.duplicate(true)
	if not error_message.is_empty():
		return {"ok": false, "error": error_message}
	return {"ok": true, "cards": cards, "setup": setup}
