extends RefCounted

## Thin JSON loader. Battle content validation lives in BattleEngine
## (validate_content) so it can be exercised without booting a scene tree.


static func read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"ok": false, "error": "Missing content file: %s" % path}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary:
		return {"ok": false, "error": "Expected a JSON object in %s" % path}
	return {"ok": true, "data": parsed}


## Loads both card pools plus the encounter setup. Cards merge into one
## id -> card dictionary, each tagged with its pool ("player"/"enemy") so
## validate_content can keep player decks inside the player pool.
static func load_game_content(
	player_path: String, enemy_path: String, setup_path: String
) -> Dictionary:
	var player_file := read_json(player_path)
	if not player_file.ok:
		return player_file
	var enemy_file := read_json(enemy_path)
	if not enemy_file.ok:
		return enemy_file
	var setup_file := read_json(setup_path)
	if not setup_file.ok:
		return setup_file
	var cards: Dictionary = {}
	var error_message := _merge_cards(player_file.data, "player", cards)
	if error_message.is_empty():
		error_message = _merge_cards(enemy_file.data, "enemy", cards)
	if not error_message.is_empty():
		return {"ok": false, "error": error_message}
	return {"ok": true, "cards": cards, "setup": setup_file.data}


static func _merge_cards(
	card_doc: Dictionary, pool: String, cards: Dictionary
) -> String:
	var card_entries = card_doc.get("cards", [])
	if not card_entries is Array:
		return "The %s card file must contain a cards array" % pool
	for entry in card_entries:
		if not entry is Dictionary:
			return "Every card entry must be an object"
		var id := str(entry.get("id", ""))
		if id.is_empty():
			return "Every card needs a non-empty id"
		if cards.has(id):
			return "Duplicate card id: %s" % id
		var card = entry.duplicate(true)
		card["pool"] = pool
		cards[id] = card
	return ""
