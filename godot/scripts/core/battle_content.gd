extends RefCounted

## Content validation used at battle startup and by content tests.

## Every power name the engine and keyword metadata know. Unknown names are
## rejected instead of silently ignored by engine loops.
const KNOWN_POWERS := [
	"melee", "ranged", "magic", "reach", "thrash", "trample", "cleave", "flying",
	"fear", "onslaught", "spoils",
	"aggro", "charge", "counter", "thorns", "reflect", "shield", "mshield",
	"breaker", "drain_crystal", "disease", "disease_all", "demoralize", "antimagic",
	"rally", "stealth", "regenerate", "immunity", "cautious", "boost", "decay", "heal",
	"heal_all", "damage", "damage_all", "destroy", "disarm", "silence", "entangle",
	"swap", "unsummon", "crystal", "draft", "chance",
	"hexed", "unhealable",
]
const POWER_FIELDS := ["name", "value", "target_type", "type"]
const POWER_TYPES := ["active", "passive"]
const POWER_TARGET_TYPES := ["", "own", "enemy", "all"]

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
		var powers = card.get("power_list", [])
		if not (powers is Array):
			errors.append("Card %s power_list must be an array" % str(id))
			continue
		for raw_power in powers:
			if not (raw_power is Dictionary):
				errors.append("Card %s has a non-object power entry" % str(id))
				continue
			for field in raw_power:
				if not (str(field) in POWER_FIELDS):
					errors.append("Card %s power has unknown field %s" % [str(id), str(field)])
			var power_name := str(raw_power.get("name", ""))
			if power_name.is_empty():
				errors.append("Card %s has a power without a name" % str(id))
			elif power_name not in KNOWN_POWERS:
				errors.append("Card %s has unknown power %s" % [str(id), power_name])
			if not raw_power.has("value"):
				errors.append("Card %s power %s needs a value" % [str(id), power_name])
			else:
				var raw_value = raw_power["value"]
				if not (raw_value is int or raw_value is float) or float(raw_value) < 0.0 or float(raw_value) != floor(float(raw_value)):
					errors.append("Card %s power %s needs a nonnegative integer value" % [str(id), power_name])
			if not raw_power.has("type") or not (str(raw_power["type"]) in POWER_TYPES):
				errors.append("Card %s power %s has unknown type %s" % [str(id), power_name, str(raw_power.get("type", ""))])
			if not raw_power.has("target_type") or not (str(raw_power["target_type"]) in POWER_TARGET_TYPES):
				errors.append("Card %s power %s has unknown target_type %s" % [str(id), power_name, str(raw_power.get("target_type", ""))])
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
