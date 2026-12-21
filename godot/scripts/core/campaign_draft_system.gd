extends RefCounted

## Deterministic recruit-draft offers: faction mixes, two-copy deck limits
## and the shared neutral-gear cadence. CampaignSession creates this helper
## per call and never caches it, so its strong session reference stays acyclic
## (same pattern as the BattleEngine helpers). Use CampaignSession as facade.

const Model = preload("res://scripts/core/battle_model.gd")

## Neutral gear fills the third draft offer on a fixed cadence: run nodes
## 3, 8, 13 and 18 (after the 3rd, 8th, 13th and 18th victory).
const NEUTRAL_DRAFT_FIRST_NODE := 3
const NEUTRAL_DRAFT_EVERY := 5
const NEUTRAL_DRAFT_SALT := 15485863
const DRAFT_SEED_STRIDE := 7919
const DRAFT_FACTION_STRIDE := 104729
const MAX_CARD_COPIES := 2

var session = null


func _init(session_ref) -> void:
	session = session_ref


static func neutral_draft_due(node: int) -> bool:
	return node >= NEUTRAL_DRAFT_FIRST_NODE and (node - NEUTRAL_DRAFT_FIRST_NODE) % NEUTRAL_DRAFT_EVERY == 0


## Shared draft seed base; the neutral gear slot adds NEUTRAL_DRAFT_SALT.
static func draft_seed(seed_value: int, node_index: int, faction_index: int) -> int:
	return seed_value + node_index * DRAFT_SEED_STRIDE + faction_index * DRAFT_FACTION_STRIDE


func _faction_index(faction_id: String) -> int:
	for i in range(session.factions.size()):
		if str(session.factions[i].get("id", "")) == faction_id:
			return i
	return 0


func _deck_copy_count(card_id: String) -> int:
	return session.owned_copy_count(card_id)


func _neutral_draft_items() -> Array:
	var neutral: Array = []
	for raw_id in session.cards:
		var id := str(raw_id)
		var card: Dictionary = session.cards[id]
		if card.get("pool") != "player" or not (str(card.get("type", "")) in [Model.TYPE_ARMOR, Model.TYPE_EQUIP]):
			continue
		if not ("all" in card.get("kind_list", [])):
			continue
		if _deck_copy_count(id) >= MAX_CARD_COPIES:
			continue
		neutral.append(id)
	neutral.sort()
	return neutral


## Deterministic three-card offers for one faction preview tab.
func draft_offers_for(faction_id: String) -> Array:
	var monsters: Array = []
	var items: Array = []
	for raw_id in session.cards:
		var id := str(raw_id)
		var card: Dictionary = session.cards[id]
		if card.get("pool") != "player" or not (faction_id in card.get("kind_list", [])):
			continue
		if _deck_copy_count(id) >= MAX_CARD_COPIES:
			continue
		if str(card.get("type", "")) == Model.TYPE_MONSTER:
			monsters.append(id)
		else:
			items.append(id)
	monsters.sort()
	items.sort()
	var rng := RandomNumberGenerator.new()
	rng.seed = draft_seed(
		int(session.run.get("seed", 0)),
		int(session.run.get("node", 0)),
		_faction_index(faction_id)
	)
	Model.shuffle_in_place(monsters, rng)
	Model.shuffle_in_place(items, rng)
	var offers: Array = []
	if not monsters.is_empty():
		offers.append(monsters.pop_back())
	if not items.is_empty():
		offers.append(items.pop_back())
	var rest: Array = monsters + items
	Model.shuffle_in_place(rest, rng)
	# A shared neutral gear card takes the third slot on cadence nodes. The
	# roll has no faction index, so every faction tab previews the same card;
	# the seed only picks which neutral card appears.
	if offers.size() == 2 and neutral_draft_due(int(session.run.get("node", 0))):
		var neutral_items := _neutral_draft_items()
		if not neutral_items.is_empty():
			var neutral_rng := RandomNumberGenerator.new()
			neutral_rng.seed = draft_seed(
				int(session.run.get("seed", 0)),
				int(session.run.get("node", 0)),
				0
			) + NEUTRAL_DRAFT_SALT
			offers.append(str(neutral_items[neutral_rng.randi_range(0, neutral_items.size() - 1)]))
	while offers.size() < 3 and not rest.is_empty():
		offers.append(rest.pop_back())
	Model.shuffle_in_place(offers, rng)
	return offers
