extends GutTest

const BattleRules = preload("res://scripts/core/battle_rules.gd")
const Fixture = preload("res://tests/support.gd")
const CardView = preload("res://scripts/ui/card_view.gd")
const LaneSlot = preload("res://scripts/ui/lane_slot.gd")

var rules = BattleRules.new()
var cards: Dictionary


func before_each() -> void:
	var loaded: Dictionary = Fixture.load_fixture()
	assert_true(loaded.ok)
	cards = loaded.cards
	rules = BattleRules.new()


func test_hand_card_drag_payload_drops_only_on_open_player_lanes() -> void:
	var card: Dictionary = rules.make_card_instance(cards.sky_slinger, "drag_me")
	var view = CardView.new()
	add_child(view)
	view.configure(card, 2, false, true)
	var payload: Dictionary = view.build_drag_payload()
	assert_eq(payload.kind, "battle_card")
	assert_eq(payload.hand_index, 2)
	assert_eq(payload.card_uid, "drag_me")

	var lane = LaneSlot.new()
	add_child(lane)
	lane.configure(null, 1, true, false, true)
	assert_true(lane._can_drop_data(Vector2.ZERO, payload))
	var dropped: Array = []
	lane.card_dropped.connect(
		func(hand_index: int, target_lane: int, uid: String):
			dropped.append([hand_index, target_lane, uid])
	)
	lane._drop_data(Vector2.ZERO, payload)
	assert_eq(dropped, [[2, 1, "drag_me"]])
	lane.configure(rules.make_card_instance(cards.thorn_guard, "occupied"), 1, true, false, true)
	assert_false(lane._can_drop_data(Vector2.ZERO, payload))
	lane.configure(null, 1, false, false, true)
	assert_false(lane._can_drop_data(Vector2.ZERO, payload))
	lane.configure(null, 1, true, false, false)
	assert_false(lane._can_drop_data(Vector2.ZERO, payload))
	view.configure(card, 0, false, false)
	assert_true(view.build_drag_payload().is_empty())
	view.queue_free()
	lane.queue_free()
