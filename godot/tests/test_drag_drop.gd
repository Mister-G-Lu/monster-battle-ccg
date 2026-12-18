extends GutTest

## Drag/drop payload contract between CardView and LaneSlot.

const Fixture = preload("res://tests/support.gd")
const CardView = preload("res://scripts/ui/card_view.gd")
const LaneSlot = preload("res://scripts/ui/lane_slot.gd")

var cards: Dictionary


func before_each() -> void:
	var loaded: Dictionary = Fixture.load_fixture()
	assert_true(loaded.ok)
	cards = loaded.cards


func _card(id: String, uid: String) -> Dictionary:
	var card: Dictionary = cards[id].duplicate(true)
	card["uid"] = uid
	return card


func test_hand_card_drag_payload_drops_only_on_targetable_slots() -> void:
	var view = CardView.new()
	add_child(view)
	view.configure(_card("120021", "drag_me"), 2, false, true)
	var payload: Dictionary = view.build_drag_payload()
	assert_eq(payload.kind, "battle_card")
	assert_eq(payload.hand_index, 2)
	assert_eq(payload.card_uid, "drag_me")

	var slot = LaneSlot.new()
	add_child(slot)
	slot.configure("player", 1)
	# Not targetable yet: drop rejected.
	assert_false(slot._can_drop_data(Vector2.ZERO, payload))
	slot.set_targetable(true)
	var dropped: Array = []
	slot.card_dropped.connect(
		func(hand_index: int, side: String, pos: int, uid: String):
			dropped.append([hand_index, side, pos, uid])
	)
	slot._drop_data(Vector2.ZERO, payload)
	assert_eq(dropped, [[2, "player", 1, "drag_me"]])

	# A disabled (unplayable/empty) card never builds a payload.
	view.configure({}, 0, false, false)
	assert_true(view.build_drag_payload().is_empty())
	view.queue_free()
	slot.queue_free()


func test_enemy_slot_is_a_valid_drop_target_when_highlighted() -> void:
	var view = CardView.new()
	add_child(view)
	view.configure(_card("110011", "spell"), 0, false, true)
	var payload: Dictionary = view.build_drag_payload()
	var slot = LaneSlot.new()
	add_child(slot)
	slot.configure("enemy", 2)
	slot.set_targetable(true)
	var dropped: Array = []
	slot.card_dropped.connect(
		func(hand_index: int, side: String, pos: int, uid: String):
			dropped.append([hand_index, side, pos, uid])
	)
	slot._drop_data(Vector2.ZERO, payload)
	assert_eq(dropped, [[0, "enemy", 2, "spell"]])
	view.queue_free()
	slot.queue_free()


func test_drag_preview_preserves_card_face_size_and_grab_point() -> void:
	var view = CardView.new()
	view.size = Vector2(260, 306)
	add_child(view)
	view.configure(_card("120021", "drag_me"), 0, false, true)
	view.scale = Vector2(1.2, 1.2)
	var grab := Vector2(70, 90)
	var preview: Control = view._make_drag_preview(grab)
	var face: TextureRect = preview.get_child(0)
	assert_eq(face.size, view.size)
	assert_eq(face.scale, view.scale)
	assert_not_null(face.texture)
	assert_eq(face.position, -(grab * view.scale))
	preview.free()
	view.free()
