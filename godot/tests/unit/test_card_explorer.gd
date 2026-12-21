extends GutTest

## Card Explorer filter/sort helper coverage against the live card database.

const Explorer = preload("res://scripts/core/card_explorer.gd")
const Fixture = preload("res://tests/support/support.gd")

var cards: Dictionary = {}
var factions: Array = []
var order: Array = []


func before_each() -> void:
	var loaded: Dictionary = Fixture.load_fixture()
	assert_true(bool(loaded.get("ok", false)))
	cards = loaded.cards
	var raw = JSON.parse_string(FileAccess.get_file_as_string("res://data/factions.json"))
	factions = raw.get("factions", []) if raw is Dictionary else []
	order = []
	for info in factions:
		order.append(str(info.get("id", "")))


func _test_rank(card: Dictionary) -> int:
	var raw_kinds = card.get("kind_list", [])
	var kinds: Array = raw_kinds if raw_kinds is Array else []
	var named: Array = []
	for raw in kinds:
		var fid := str(raw)
		if fid in order and not (fid in named):
			named.append(fid)
	if named.size() >= 2:
		return order.size()
	if named.size() == 1:
		return order.find(str(named[0]))
	return order.size() + 1


func test_explorer_filters_counts_and_dual_membership() -> void:
	var explorer := Explorer.new(cards, factions)
	assert_eq(explorer.filter_key(), Explorer.FILTER_ALL)
	assert_eq(explorer.sort_key(), Explorer.SORT_FACTION)
	assert_eq(explorer.filter_options(), ["any", "war", "fortune", "balance", "nature", "chaos", "neutral", "dual"])
	assert_eq(explorer.all_ids().size(), 450)
	var expected := {
		"any": 450, "war": 71, "fortune": 81, "balance": 79,
		"nature": 81, "chaos": 73, "neutral": 75, "dual": 10,
	}
	for key in expected:
		explorer.set_filter(str(key))
		assert_eq(explorer.filter_key(), str(key))
		assert_eq(explorer.visible_ids().size(), int(expected[key]), "filter %s count" % str(key))
	explorer.set_filter("dual")
	var dual_ids: Array = explorer.visible_ids()
	for raw_id in dual_ids:
		var card: Dictionary = cards[str(raw_id)]
		var kinds: Array = card.get("kind_list", [])
		assert_gte(kinds.size(), 2)
		for raw_kind in kinds:
			explorer.set_filter(str(raw_kind))
			assert_true(str(raw_id) in explorer.visible_ids(), "dual card stays in each parent faction filter")
	explorer.set_filter("unknown_filter")
	assert_eq(explorer.filter_key(), Explorer.FILTER_ALL)
	explorer.set_filter(Explorer.FILTER_NEUTRAL)
	for raw_id in explorer.visible_ids():
		var card: Dictionary = cards[str(raw_id)]
		assert_true("all" in card.get("kind_list", []))


func test_explorer_faction_sort_groups_and_orders_costs() -> void:
	var explorer := Explorer.new(cards, factions)
	var ids: Array = explorer.visible_ids()
	assert_eq(ids.size(), 450)
	assert_eq(_test_rank(cards[str(ids[0])]), 0, "war cards open the faction sort")
	var seen_ranks := {}
	var prev_rank := -1
	var prev_cost := -1
	for raw_id in ids:
		var card: Dictionary = cards[str(raw_id)]
		var rank := _test_rank(card)
		var cost := int(card.get("cost", 0))
		assert_gte(rank, prev_rank, "faction groups never interleave")
		if rank == prev_rank:
			assert_gte(cost, prev_cost, "cost rises inside a faction group")
		seen_ranks[rank] = true
		prev_rank = rank
		prev_cost = cost
	for rank in range(order.size() + 2):
		assert_true(seen_ranks.has(rank), "rank %d has player cards" % rank)
	assert_eq(prev_rank, order.size() + 1, "neutral cards close the faction sort")


func test_explorer_crystal_sort_orders_cost_then_faction() -> void:
	var explorer := Explorer.new(cards, factions)
	explorer.set_sort(Explorer.SORT_CRYSTAL)
	assert_eq(explorer.sort_key(), Explorer.SORT_CRYSTAL)
	var ids: Array = explorer.visible_ids()
	assert_eq(ids.size(), 450)
	assert_eq(int(cards[str(ids[0])].get("cost", 0)), 1)
	var prev_cost := -1
	var prev_rank := -1
	var prev_name := ""
	for raw_id in ids:
		var card: Dictionary = cards[str(raw_id)]
		var cost := int(card.get("cost", 0))
		var rank := _test_rank(card)
		var display_name := str(card.get("name", "")).to_lower()
		assert_gte(cost, prev_cost, "crystal sort is ascending")
		if cost == prev_cost:
			assert_gte(rank, prev_rank, "same cost follows faction order")
			if rank == prev_rank:
				assert_true(display_name >= prev_name, "same cost and faction sort by name")
		prev_cost = cost
		prev_rank = rank
		prev_name = display_name
	assert_eq(prev_cost, 6, "highest crystal cost closes the sort")
	explorer.set_sort("unknown_sort")
	assert_eq(explorer.sort_key(), Explorer.SORT_FACTION)


func test_explorer_tie_breakers_and_sparse_kind_lists() -> void:
	var sample_cards := {
		"a": {"name": "Same", "cost": 2, "pool": "player", "kind_list": ["war"]},
		"b": {"name": "same", "cost": 2, "pool": "player", "kind_list": ["war"]},
		"c": {"name": "Alpha", "cost": 2, "pool": "player", "kind_list": ["war"]},
		"d": {"name": "Dual", "cost": 2, "pool": "player", "kind_list": ["war", "nature"]},
		"e": {"name": "Neutral", "cost": 2, "pool": "player", "kind_list": ["all"]},
		"f": {"name": "Enemy", "cost": 1, "pool": "enemy", "kind_list": ["war"]},
		"g": {"name": "Loose", "cost": 1, "pool": "player", "kind_list": []},
		"h": {"name": "Repeat", "cost": 1, "pool": "player", "kind_list": ["war", "war"]},
		"j": {"name": "Odd", "cost": 1, "pool": "player", "kind_list": "war"},
	}
	var sample_factions := [{"id": "war"}, {"id": "nature"}]
	var explorer := Explorer.new(sample_cards, sample_factions)
	assert_eq(explorer.visible_ids(), ["h", "c", "a", "b", "d", "g", "j", "e"])
	explorer.set_sort(Explorer.SORT_CRYSTAL)
	assert_eq(explorer.visible_ids(), ["h", "g", "j", "c", "a", "b", "d", "e"])
	explorer.set_filter("any")
	assert_eq(explorer.visible_ids().size(), 8)
	explorer.set_filter("war")
	assert_eq(explorer.visible_ids().size(), 5)
	explorer.set_filter("neutral")
	assert_eq(explorer.visible_ids(), ["e"])
	explorer.set_filter("dual")
	assert_eq(explorer.visible_ids(), ["d"])


func test_explorer_paging_helpers() -> void:
	assert_eq(Explorer.page_count(0, 5), 1)
	assert_eq(Explorer.page_count(450, 5), 90)
	assert_eq(Explorer.page_count(5, 5), 1)
	var ids := ["a", "b", "c", "d", "e", "f", "g"]
	assert_eq(Explorer.page_ids(ids, 0, 5), ["a", "b", "c", "d", "e"])
	assert_eq(Explorer.page_ids(ids, 1, 5), ["f", "g"])
	assert_eq(Explorer.page_ids(ids, 99, 5), ["f", "g"], "late page clamps to the last page")
	assert_eq(Explorer.page_ids(ids, -3, 5), ["a", "b", "c", "d", "e"], "negative page clamps to the first")
	assert_eq(Explorer.page_ids([], 0, 5), [])
