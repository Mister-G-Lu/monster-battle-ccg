extends RefCounted

## Thin JSON loader. Battle content validation lives in BattleContent
## (validate_content, battle_content.gd) so it can be exercised without booting a scene tree.


static func read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"ok": false, "error": "Missing content file: %s" % path}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary:
		return {"ok": false, "error": "Expected a JSON object in %s" % path}
	return {"ok": true, "data": parsed}


## Loads the single canonical card database plus the encounter setup. Every
## card carries its own "pool" ("player"/"enemy") so validate_content can keep
## player decks inside the player pool.
static func load_game_content(cards_path: String, setup_path: String) -> Dictionary:
	var cards_file := read_json(cards_path)
	if not cards_file.ok:
		return cards_file
	var setup_file := read_json(setup_path)
	if not setup_file.ok:
		return setup_file
	var cards: Dictionary = {}
	var error_message := _collect_cards(cards_file.data, cards)
	if not error_message.is_empty():
		return {"ok": false, "error": error_message}
	return {"ok": true, "cards": cards, "setup": setup_file.data}


static func _collect_cards(card_doc: Dictionary, cards: Dictionary) -> String:
	var card_entries = card_doc.get("cards", [])
	if not card_entries is Array:
		return "The card file must contain a cards array"
	for entry in card_entries:
		if not entry is Dictionary:
			return "Every card entry must be an object"
		var id := str(entry.get("id", ""))
		if id.is_empty():
			return "Every card needs a non-empty id"
		if cards.has(id):
			return "Duplicate card id: %s" % id
		var card = entry.duplicate(true)
		var pool := str(card.get("pool", ""))
		if pool != "player" and pool != "enemy":
			return "Card %s must have pool player or enemy" % id
		cards[id] = card
	return ""
