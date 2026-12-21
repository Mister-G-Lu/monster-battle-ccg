extends RefCounted

## Pure filter/sort view over player-pool cards for the Card Explorer menu.
## CampaignSession owns discovery state; this helper only shapes the roster.

const SORT_FACTION := "faction"
const SORT_CRYSTAL := "crystal"
const SORTS := [SORT_FACTION, SORT_CRYSTAL]
const FILTER_ALL := "any"
const FILTER_NEUTRAL := "neutral"
const FILTER_DUAL := "dual"

var _cards: Dictionary = {}
var _faction_order: Array = []
var _filter := FILTER_ALL
var _sort := SORT_FACTION


func _init(cards: Dictionary, factions: Array = []) -> void:
	_cards = cards
	for raw in factions:
		if raw is Dictionary and not str(raw.get("id", "")).is_empty():
			_faction_order.append(str(raw["id"]))


## Filter keys in menu order: all cards, pure factions, neutral, then dual.
func filter_options() -> Array:
	var keys: Array = [FILTER_ALL]
	keys.append_array(_faction_order)
	keys.append(FILTER_NEUTRAL)
	keys.append(FILTER_DUAL)
	return keys


func set_filter(value: String) -> void:
	_filter = value if value in filter_options() else FILTER_ALL


func set_sort(value: String) -> void:
	_sort = value if value in SORTS else SORT_FACTION


func filter_key() -> String:
	return _filter


func sort_key() -> String:
	return _sort


func all_ids() -> Array:
	var ids: Array = []
	for raw_id in _cards:
		var raw_card = _cards[raw_id]
		if raw_card is Dictionary and str(raw_card.get("pool", "")) == "player":
			ids.append(str(raw_id))
	return ids


func visible_ids() -> Array:
	var ids: Array = []
	for raw_id in _cards:
		var raw_card = _cards[raw_id]
		if not (raw_card is Dictionary) or str(raw_card.get("pool", "")) != "player":
			continue
		var card: Dictionary = raw_card
		if _matches(card):
			ids.append(str(raw_id))
	ids.sort_custom(_less)
	return ids


func _matches(card: Dictionary) -> bool:
	var raw_kinds = card.get("kind_list", [])
	var kinds: Array = raw_kinds if raw_kinds is Array else []
	match _filter:
		FILTER_NEUTRAL:
			return "all" in kinds
		FILTER_DUAL:
			return _named_faction_ids(card).size() >= 2
		FILTER_ALL:
			return true
		_:
			return _filter in kinds


## Distinct named faction ids on the card, in faction order. Neutral ("all")
## and malformed entries stay out of this list.
func _named_faction_ids(card: Dictionary) -> Array:
	var out: Array = []
	var raw_kinds = card.get("kind_list", [])
	if raw_kinds is Array:
		for raw in raw_kinds:
			var fid := str(raw)
			if fid in _faction_order and not (fid in out):
				out.append(fid)
	return out


func _faction_rank(card: Dictionary) -> int:
	var ids := _named_faction_ids(card)
	if ids.size() >= 2:
		return _faction_order.size()
	if ids.size() == 1:
		return _faction_order.find(str(ids[0]))
	return _faction_order.size() + 1


## Number of pager pages for a filtered list; an empty list still has one page.
static func page_count(total: int, page_size: int) -> int:
	return maxi(1, ceili(float(maxi(0, total)) / float(maxi(1, page_size))))


## Slice for one page with the page clamped into range.
static func page_ids(ids: Array, page: int, page_size: int) -> Array:
	var size := maxi(1, page_size)
	var current := clampi(page, 0, page_count(ids.size(), size) - 1)
	var start := current * size
	return ids.slice(start, mini(start + size, ids.size()))


func _less(a: Variant, b: Variant) -> bool:
	var a_id := str(a)
	var b_id := str(b)
	var a_card: Dictionary = _cards.get(a_id, {})
	var b_card: Dictionary = _cards.get(b_id, {})
	var a_cost := int(a_card.get("cost", 0))
	var b_cost := int(b_card.get("cost", 0))
	var a_rank := _faction_rank(a_card)
	var b_rank := _faction_rank(b_card)
	if _sort == SORT_CRYSTAL:
		if a_cost != b_cost:
			return a_cost < b_cost
		if a_rank != b_rank:
			return a_rank < b_rank
	else:
		if a_rank != b_rank:
			return a_rank < b_rank
		if a_cost != b_cost:
			return a_cost < b_cost
	var a_name := str(a_card.get("name", "")).to_lower()
	var b_name := str(b_card.get("name", "")).to_lower()
	if a_name != b_name:
		return a_name < b_name
	return a_id < b_id
