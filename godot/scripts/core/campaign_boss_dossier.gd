extends RefCounted

## Pure data builder for the Region Boss Dossier. It merges each elite and
## boss node with its authored bossChoices (without rolling a random pick),
## so the player can study every possible variant, its power and its key
## cards before entering an encounter. No UI state lives here.

const POWER_TIPS := {
	"muster": "Clear Beast Whelps fast. A full enemy board turns Muster into +1 attack for every enemy creature.",
	"plunder": "Play on curve before your crystals drain. Cheap cards win the ramp race.",
	"bloodlust": "End the fight before round 4, or keep high-HP blockers ready for the attack boost.",
	"overgrowth": "Kill Saplings as they grow. The Tyrant cannot replace them.",
	"flamewave": "Keep a spare creature in hand. Armor takes the Flame Wave hit first.",
	"warding": "Use many small attacks. Hits of 3 or more lose 1 damage to the ward."
}
const NO_POWER_TIP := "No scripted power: trade cleanly and bring back-row attackers."
const SIGNATURE_LIMIT := 3

var campaign: Dictionary
var cards: Dictionary


func _init(campaign_data, card_data) -> void:
	campaign = campaign_data if campaign_data is Dictionary else {}
	cards = card_data if card_data is Dictionary else {}


## Every region with its elite/boss nodes and all authored boss options.
func build_regions() -> Array:
	var result: Array = []
	for raw_region in campaign.get("regions", []):
		if raw_region is Dictionary:
			result.append(_region_entry(raw_region))
	return result


func _region_entry(region: Dictionary) -> Dictionary:
	var bosses: Array = []
	for raw_node in region.get("nodes", []):
		if not (raw_node is Dictionary):
			continue
		var node: Dictionary = raw_node
		var node_type := str(node.get("type", ""))
		if not (node_type in ["elite", "boss"]) and not node.has("bossChoices"):
			continue
		bosses.append(_node_entry(node))
	return {
		"id": str(region.get("id", "")),
		"name": str(region.get("name", "")),
		"sub": str(region.get("sub", "")),
		"faction": str(region.get("faction", "")),
		"bosses": bosses,
	}


func _node_entry(node: Dictionary) -> Dictionary:
	var options: Array = []
	var raw_choices = node.get("bossChoices", [])
	if raw_choices is Array and not raw_choices.is_empty():
		for raw_choice in raw_choices:
			if raw_choice is Dictionary:
				options.append(_option_entry(node, raw_choice, options.size() + 1, raw_choices.size()))
	else:
		options.append(_option_entry(node, {}, 1, 1))
	var type_label := _type_label(node)
	return {
		"node_id": str(node.get("id", "")),
		"node_name": str(node.get("name", "")),
		"type": str(node.get("type", "")),
		"tier": _tier(node),
		"type_label": type_label,
		"is_final": bool(node.get("final", false)),
		"random_count": options.size(),
		"options": options,
	}


func _option_entry(node: Dictionary, choice: Dictionary, option_number: int, option_total: int) -> Dictionary:
	var enemy_name := str(_field(node, choice, "enemyName", "Enemy"))
	var type_label := _type_label(node)
	var is_random := option_total > 1
	var entry_label := type_label
	var raw_title := str(_field(node, choice, "bossTitle", ""))
	var display_title := raw_title if not raw_title.is_empty() else "%s — %s" % [type_label, enemy_name]
	var power_value = _field(node, choice, "power", {})
	var power: Dictionary = power_value.duplicate(true) if power_value is Dictionary else {}
	var power_id := str(power.get("id", ""))
	var signature_ids: Array = []
	var deck_summary := ""
	var boss_deck_value = choice.get("bossDeck", {})
	if boss_deck_value is Dictionary and not boss_deck_value.is_empty():
		var boss_deck: Dictionary = boss_deck_value
		signature_ids = _boss_deck_signatures(boss_deck)
		var elite_core: Array = _array(boss_deck.get("eliteCore", []))
		var core_count := 1 + elite_core.size()
		var items: Array = _array(boss_deck.get("items", []))
		deck_summary = "Elite deck · fixed core %d · max %d creatures · support budget %d · %s" % [
			core_count, int(boss_deck.get("maxMonsters", core_count)),
			int(boss_deck.get("supportValueBudget", 0)), _items_label(items.size()),
		]
	else:
		var deck_ids: Array = _array(_field(node, choice, "deckIds", []))
		if not deck_ids.is_empty():
			var monster_ids: Array = []
			var item_count := 0
			for raw_id in deck_ids:
				var card: Dictionary = _card(raw_id)
				if card.is_empty():
					continue
				if str(card.get("type", "")) == "monster":
					monster_ids.append(raw_id)
				else:
					item_count += 1
			signature_ids = _top_monster_cards(monster_ids)
			deck_summary = "Fixed deck · %d creatures + %s" % [monster_ids.size(), _items_label(item_count)]
		else:
			var pool_value = _field(node, choice, "pool", {})
			var pool: Dictionary = pool_value if pool_value is Dictionary else {}
			var pool_ids: Array = _array(pool.get("monsterIds", []))
			signature_ids = _top_monster_cards(pool_ids)
			deck_summary = "Seeded pool · %d creatures + %s" % [
				int(pool.get("size", 9)), _items_label(int(pool.get("itemCount", 6))),
			]
	return {
		"enemy_name": enemy_name,
		"boss_title": display_title,
		"tier": _tier(node),
		"type_label": type_label,
		"entry_label": entry_label,
		"option_number": option_number,
		"option_total": option_total,
		"is_random": is_random,
		"desc": str(_field(node, choice, "desc", "")),
		"power": power,
		"tip": str(POWER_TIPS.get(power_id, NO_POWER_TIP)),
		"deck_summary": deck_summary,
		"signature_ids": signature_ids,
	}


func _boss_deck_signatures(boss_deck: Dictionary) -> Array:
	var ids: Array = []
	ids.append(boss_deck.get("bossId", ""))
	for raw_id in _array(boss_deck.get("eliteCore", [])):
		ids.append(raw_id)
	var result: Array = []
	for raw_id in ids:
		var id := _card_id(raw_id)
		var card: Dictionary = _card(id)
		if card.is_empty() or id in result:
			continue
		result.append(id)
		if result.size() >= SIGNATURE_LIMIT:
			break
	if result.size() < SIGNATURE_LIMIT:
		var extra := _top_monster_cards(_array(boss_deck.get("supportMonsterIds", [])), SIGNATURE_LIMIT - result.size())
		for id in extra:
			if not id in result:
				result.append(id)
	return result


func _top_monster_cards(raw_ids: Array, limit: int = SIGNATURE_LIMIT) -> Array:
	var seen := {}
	var entries: Array = []
	for raw_id in raw_ids:
		var id := _card_id(raw_id)
		if seen.has(id):
			continue
		var card: Dictionary = _card(id)
		if card.is_empty() or str(card.get("type", "")) != "monster" or bool(card.get("token", false)):
			continue
		seen[id] = true
		entries.append(card)
	entries.sort_custom(func(a, b):
		var score_a := int(a.get("score", 0))
		var score_b := int(b.get("score", 0))
		if score_a != score_b:
			return score_a > score_b
		return str(a.get("id", "")) < str(b.get("id", ""))
	)
	var result: Array = []
	for card in entries:
		if result.size() >= limit:
			break
		result.append(str(card.get("id", "")))
	return result


func _card(raw_id) -> Dictionary:
	var id := _card_id(raw_id)
	var value = cards.get(id, {})
	return value if value is Dictionary else {}


func _field(node: Dictionary, choice: Dictionary, key: String, fallback) -> Variant:
	if choice.has(key):
		return choice[key]
	if node.has(key):
		return node[key]
	return fallback


func _array(value) -> Array:
	return value if value is Array else []


func _items_label(count: int) -> String:
	return "1 item" if count == 1 else "%d items" % count


func _tier(node: Dictionary) -> String:
	if bool(node.get("final", false)):
		return "boss"
	return "elite" if str(node.get("type", "")) == "elite" else "boss"


func _type_label(node: Dictionary) -> String:
	if bool(node.get("final", false)):
		return "FINAL BOSS"
	match str(node.get("type", "")):
		"elite":
			return "ELITE"
		"boss":
			return "BOSS"
		_:
			return str(node.get("type", "ENEMY")).to_upper()


static func _card_id(value) -> String:
	if value is float or value is int:
		return str(int(value))
	return str(value)
