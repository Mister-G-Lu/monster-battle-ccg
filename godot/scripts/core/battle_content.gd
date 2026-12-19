extends RefCounted

## Content validation shared by the battle engine and content tests.

## Validate card definitions + an encounter setup before a battle starts.
static func validate_content(cards: Dictionary, setup: Dictionary) -> Array:
	var errors: Array[String] = []
	if cards.is_empty():
		errors.append("At least one card definition is required")
	for id in cards:
		var card: Dictionary = cards[id]
		if str(card.get("id", "")) != str(id):
			errors.append("Card key/id mismatch: %s" % str(id))
		var card_type := str(card.get("type", ""))
		if card_type != "monster" and card_type != "equip" and card_type != "armor" and card_type != "consume":
			errors.append("Card %s has an unknown type" % str(id))
		if card_type == "monster" and int(card.get("hp", 0)) <= 0:
			errors.append("Card %s needs positive health" % str(id))
		if int(card.get("cost", -1)) < 0:
			errors.append("Card %s needs nonnegative cost" % str(id))
	for side in ["player_deck", "enemy_deck"]:
		var deck = setup.get(side, null)
		if deck is not Dictionary:
			errors.append("Encounter needs a %s object" % side)
			continue
		var monsters: Array = deck.get("monsters", [])
		var items: Array = deck.get("items", [])
		if monsters.is_empty():
			errors.append("%s needs at least one monster" % side)
		for card_id in monsters:
			var card = cards.get(str(card_id), null)
			if card == null:
				errors.append("Unknown card %s in %s" % [str(card_id), side])
			elif str(card.get("type", "")) != "monster":
				errors.append("Card %s in %s.monsters is not a monster" % [str(card_id), side])
			elif side == "player_deck" and str(card.get("pool", "player")) != "player":
				errors.append("Card %s is not in the player card pool" % str(card_id))
		for card_id in items:
			var card = cards.get(str(card_id), null)
			if card == null:
				errors.append("Unknown card %s in %s" % [str(card_id), side])
			elif str(card.get("type", "")) == "monster":
				errors.append("Card %s in %s.items is a monster" % [str(card_id), side])
			elif side == "player_deck" and str(card.get("pool", "player")) != "player":
				errors.append("Card %s is not in the player card pool" % str(card_id))
	if int(setup.get("max_rounds", 0)) <= 0:
		errors.append("max_rounds must be positive")
	return errors
