extends GutTest

## Headless playback checks for the battle presenter: dead units leave the
## screen, survivors slide into the freed slots, and insert-deploys shift
## residents right exactly like the engine board.

const Presenter = preload("res://scripts/ui/battle_presenter.gd")
const BattleEngine = preload("res://scripts/core/battle_engine.gd")
const CardView = preload("res://scripts/ui/card_view.gd")
const CrystalGem = preload("res://scripts/ui/crystal_gem.gd")
const LaneSlot = preload("res://scripts/ui/lane_slot.gd")
const UnitView = preload("res://scripts/ui/unit_view.gd")

var _root: Control
var _board: Control
var _frames: Dictionary
var _hand_buttons: Array = []
var _status_label: Label
var _log_box: VBoxContainer
var _crystal_host: CrystalGem
var _presenter


func after_each() -> void:
	if _root != null and is_instance_valid(_root):
		_root.free()
	_root = null
	_board = null
	_status_label = null
	_log_box = null
	_crystal_host = null
	_presenter = null
	_hand_buttons = []
	_frames = {}


# ------------------------------------------------------------------ helpers

func _def(
	id: String,
	display_name: String,
	card_type: String,
	cost: int,
	hp: int,
	powers: Array,
	kind: int = 64
) -> Dictionary:
	var power_list: Array = []
	for power in powers:
		power_list.append(
			{
				"name": str(power.get("name", "")),
				"value": int(power.get("value", 0)),
				"target_type": str(power.get("target_type", "")),
				"type": "passive",
			}
		)
	return {
		"id": id,
		"name": display_name,
		"type": card_type,
		"quality": "normal",
		"kind": kind,
		"kind_list": [],
		"level": 1,
		"cost": cost,
		"hp": hp,
		"score": 10,
		"art_key": id,
		"tint": "#75839a",
		"description": display_name,
		"power_list": power_list,
	}


func _engine_cards() -> Dictionary:
	return {
		"grunt": _def("grunt", "Grunt", "monster", 1, 2, [{"name": "melee", "value": 1}]),
		"tank": _def("tank", "Tank", "monster", 2, 6, [{"name": "melee", "value": 1}]),
		"brute": _def("brute", "Brute", "monster", 1, 4, [{"name": "melee", "value": 2}]),
		"fragile": _def("fragile", "Fragile", "monster", 1, 1, []),
		"bolt": _def(
			"bolt", "Bolt", "consume", 0, 0, [{"name": "damage", "value": 5, "target_type": "enemy"}]
		),
		"storm": _def(
			"storm", "Storm", "consume", 0, 0, [{"name": "damage_all", "value": 1, "target_type": "enemy"}]
		),
		"recall": _def(
			"recall", "Recall", "consume", 0, 0, [{"name": "unsummon", "value": 1, "target_type": "all"}]
		),
	}


func _engine_setup() -> Dictionary:
	return {
		"battle_id": "presenter_mini",
		"title": "Presenter Mini",
		"max_rounds": 50,
		"player_deck": {
			"monsters": ["grunt", "tank", "brute", "grunt", "tank", "brute", "grunt", "tank"],
			"items": ["bolt", "storm", "recall", "bolt", "storm", "recall"],
		},
		"enemy_deck": {
			"monsters": ["fragile", "tank", "brute", "fragile", "tank", "brute", "fragile"],
			"items": ["bolt", "storm", "recall", "bolt"],
		},
	}


func _make_engine() -> BattleEngine:
	var engine := BattleEngine.new(_engine_cards(), _engine_setup(), 7)
	engine.start()
	return engine


func _build_presenter(engine) -> void:
	_root = Control.new()
	_root.size = Vector2(1600, 900)
	add_child(_root)
	_board = Control.new()
	_board.name = "BoardLayer"
	_board.size = Vector2(1600, 900)
	_root.add_child(_board)
	_frames = {"player": [], "enemy": []}
	for side in ["player", "enemy"]:
		for pos in range(3):
			var slot = LaneSlot.new()
			_root.add_child(slot)
			slot.position = Vector2(80.0 + pos * 470.0, 120.0 if side == "enemy" else 430.0)
			slot.size = Vector2(380, 156)
			slot.configure(side, pos)
			_frames[side].append(slot)
	_hand_buttons = []
	for index in range(4):
		var view = CardView.new()
		_root.add_child(view)
		view.position = Vector2(100.0 + index * 240.0, 660.0)
		view.size = Vector2(200, 230)
		_hand_buttons.append(view)
	_status_label = Label.new()
	_root.add_child(_status_label)
	_log_box = VBoxContainer.new()
	_root.add_child(_log_box)
	_crystal_host = CrystalGem.new()
	_crystal_host.position = Vector2(1384, 630)
	_crystal_host.size = Vector2(184, 189)
	_root.add_child(_crystal_host)
	_presenter = Presenter.new()
	_root.add_child(_presenter)
	_presenter.board_layer = _board
	_presenter.frames = _frames
	_presenter.hand_buttons = _hand_buttons
	_presenter.status_label = _status_label
	_presenter.log_box = _log_box
	_presenter.crystal_host = _crystal_host
	_presenter.speed = 0.02
	_presenter.setup(engine)


## Play every queued engine command and wait for the presenter to drain.
func _play(engine) -> void:
	var done := [false]
	_presenter.playback_finished.connect(func(): done[0] = true, CONNECT_ONE_SHOT)
	_presenter.enqueue(engine.take_commands())
	var frames := 0
	while not done[0] and frames < 6000:
		await get_tree().process_frame
		frames += 1
	assert_true(done[0], "presenter playback should finish")


func _deploy_enemy(engine, id: String, uid: String, pos: int) -> void:
	var inst: Dictionary = engine._make_card_instance(engine.cards[id], uid, engine.enemy.user_id)
	engine._deploy_monster(engine.enemy, inst, pos)


## Put an exact card into a player hand slot. While idle the presenter's hand
## copy mirrors the engine hand, so update both.
func _give(engine, side: String, id: String, pos: int) -> void:
	var actor = engine.own if side == "player" else engine.enemy
	var inst: Dictionary = engine._make_card_instance(
		engine.cards[id], "%s_hand_%d_%s" % [side, pos, id], actor.user_id
	)
	actor.set_hand_card(pos, inst)
	if _presenter != null:
		_presenter.hand_cards[side][pos] = inst


func _unit_card(uid: String, display_name: String, hp: int = 4) -> Dictionary:
	return {
		"id": uid,
		"uid": uid,
		"name": display_name,
		"type": "monster",
		"kind": 64,
		"kind_list": [],
		"hp": hp,
		"tint": "#75839a",
		"power_list": [{"name": "melee", "value": 1, "type": "passive", "target_type": ""}],
	}


func _spawn(side: String, pos: int, card: Dictionary):
	return _presenter._spawn_unit(side, pos, card, int(card.get("hp", 1)), 0, null)


func _log_contains(needle: String) -> bool:
	for child in _log_box.get_children():
		if child is Label and (child as Label).text.contains(needle):
			return true
	return false


func _board_unit_views() -> Array:
	var list: Array = []
	for child in _board.get_children():
		if (
			child.get_script() == UnitView
			and is_instance_valid(child)
			and not child.is_queued_for_deletion()
		):
			list.append(child)
	return list


## Full screen/engine invariant: every engine slot has exactly the matching
## view at the matching place, empty slots are empty, and no orphan stays.
func _assert_units_match_engine(engine) -> void:
	var tracked: Array = []
	for side in ["player", "enemy"]:
		var actor = engine.own if side == "player" else engine.enemy
		for pos in range(3):
			var slot = actor.get_battle_card(pos)
			var view = _presenter.units[side][pos]
			if slot == null or slot.monster == null:
				assert_null(view, "%s slot %d should show no unit" % [side, pos])
				continue
			assert_not_null(view, "%s slot %d should show a unit" % [side, pos])
			if view == null:
				continue
			tracked.append(view)
			assert_eq(
				view.uid,
				str(slot.monster.get("uid", "")),
				"%s slot %d shows the right unit" % [side, pos]
			)
			assert_eq(view.pos, pos)
			assert_almost_eq(
				view.position,
				_presenter._unit_origin(side, pos),
				Vector2(0.05, 0.05),
				"%s slot %d view sits on its slot" % [side, pos]
			)
	var views := _board_unit_views()
	assert_eq(views.size(), tracked.size(), "no orphan unit views remain on screen")
	for view in tracked:
		assert_true(view in views, "every tracked unit view is on screen")


# ------------------------------------------------- presenter playback units

func test_dying_front_unit_disappears_and_survivors_shift_left() -> void:
	var engine := _make_engine()
	_build_presenter(engine)
	var first = _spawn("player", 0, _unit_card("p0", "First"))
	var second = _spawn("player", 1, _unit_card("p1", "Second"))
	var third = _spawn("player", 2, _unit_card("p2", "Third"))
	await _presenter._apply_dead({"tar_user_id": engine.own.user_id, "tar_pos": 0})
	await get_tree().process_frame
	assert_false(is_instance_valid(first), "dead unit view must be freed")
	assert_eq(_presenter.units["player"], [second, third, null])
	assert_eq(second.pos, 0)
	assert_eq(third.pos, 1)
	assert_almost_eq(
		second.position, _presenter._unit_origin("player", 0), Vector2(0.05, 0.05)
	)
	assert_almost_eq(third.position, _presenter._unit_origin("player", 1), Vector2(0.05, 0.05))
	var views := _board_unit_views()
	assert_eq(views.size(), 2)
	assert_true(second in views)
	assert_true(third in views)


func test_compact_left_fills_every_survivor_like_the_engine() -> void:
	var engine := _make_engine()
	_build_presenter(engine)
	# Two holes in front of the only survivor must still slide it to slot 0.
	var only = _spawn("player", 2, _unit_card("p2", "Only"))
	await _presenter._compact("player")
	assert_eq(_presenter.units["player"], [only, null, null])
	assert_eq(only.pos, 0)
	assert_almost_eq(only.position, _presenter._unit_origin("player", 0), Vector2(0.05, 0.05))
	# A hole in the middle slides the back unit one slot left.
	var second = _spawn("enemy", 1, _unit_card("e1", "Middle"))
	var third = _spawn("enemy", 2, _unit_card("e2", "Back"))
	await _presenter._compact("enemy")
	assert_eq(_presenter.units["enemy"], [second, third, null])
	assert_eq(second.pos, 0)
	assert_eq(third.pos, 1)
	assert_almost_eq(second.position, _presenter._unit_origin("enemy", 0), Vector2(0.05, 0.05))
	assert_almost_eq(third.position, _presenter._unit_origin("enemy", 1), Vector2(0.05, 0.05))


func test_deploy_into_occupied_slot_shifts_residents_right_on_screen() -> void:
	var engine := _make_engine()
	_build_presenter(engine)
	var front = _spawn("player", 0, _unit_card("p0", "Front"))
	var back = _spawn("player", 1, _unit_card("p1", "Back"))
	await _presenter._animate_deploy("enemy", "player", -1, 0, _unit_card("p2", "New"))
	var fresh = _presenter.units["player"][0]
	assert_not_null(fresh)
	assert_true(fresh != front, "a new unit view is spawned for the deployed card")
	assert_eq(_presenter.units["player"], [fresh, front, back])
	assert_eq(front.pos, 1)
	assert_eq(back.pos, 2)
	assert_true(is_instance_valid(front), "resident view must survive the insert")
	assert_true(is_instance_valid(back), "resident view must survive the insert")
	assert_almost_eq(fresh.position, _presenter._unit_origin("player", 0), Vector2(0.05, 0.05))
	assert_almost_eq(front.position, _presenter._unit_origin("player", 1), Vector2(0.05, 0.05))
	assert_almost_eq(back.position, _presenter._unit_origin("player", 2), Vector2(0.05, 0.05))
	var views := _board_unit_views()
	assert_eq(views.size(), 3, "insert-deploy must not orphan a unit view")
	for view in [fresh, front, back]:
		assert_true(view in views)


func test_death_after_insert_deploy_removes_the_right_view_and_shifts_survivors() -> void:
	var engine := _make_engine()
	_build_presenter(engine)
	var front = _spawn("player", 0, _unit_card("p0", "Front"))
	var back = _spawn("player", 1, _unit_card("p1", "Back"))
	await _presenter._animate_deploy("enemy", "player", -1, 0, _unit_card("p2", "New"))
	var fresh = _presenter.units["player"][0]
	# The engine holds [New, Front, Back]; a dead event at pos 1 removes Front.
	await _presenter._apply_dead({"tar_user_id": engine.own.user_id, "tar_pos": 1})
	await get_tree().process_frame
	assert_false(is_instance_valid(front), "Front is the unit that died")
	assert_true(is_instance_valid(fresh))
	assert_true(is_instance_valid(back))
	assert_eq(_presenter.units["player"], [fresh, back, null])
	assert_eq(fresh.pos, 0)
	assert_eq(back.pos, 1)
	assert_almost_eq(fresh.position, _presenter._unit_origin("player", 0), Vector2(0.05, 0.05))
	assert_almost_eq(back.position, _presenter._unit_origin("player", 1), Vector2(0.05, 0.05))
	var views := _board_unit_views()
	assert_eq(views.size(), 2)
	assert_true(fresh in views)
	assert_true(back in views)


func test_unsummon_removes_the_view_and_compacts_survivors() -> void:
	var engine := _make_engine()
	_build_presenter(engine)
	var front = _spawn("enemy", 0, _unit_card("e0", "Recalled"))
	var middle = _spawn("enemy", 1, _unit_card("e1", "Middle"))
	var back = _spawn("enemy", 2, _unit_card("e2", "Back"))
	await _presenter._apply_unsummon({"tar_user_id": engine.enemy.user_id, "tar_pos": 0})
	await get_tree().process_frame
	assert_false(is_instance_valid(front), "returned unit view must leave the screen")
	assert_eq(_presenter.units["enemy"], [middle, back, null])
	assert_eq(middle.pos, 0)
	assert_eq(back.pos, 1)
	assert_almost_eq(middle.position, _presenter._unit_origin("enemy", 0), Vector2(0.05, 0.05))
	assert_almost_eq(back.position, _presenter._unit_origin("enemy", 1), Vector2(0.05, 0.05))
	var views := _board_unit_views()
	assert_eq(views.size(), 2)
	assert_true(middle in views)
	assert_true(back in views)


func test_swap_moves_views_onto_slot_origins() -> void:
	var engine := _make_engine()
	_build_presenter(engine)
	var front = _spawn("enemy", 0, _unit_card("e0", "Front"))
	var middle = _spawn("enemy", 1, _unit_card("e1", "Middle"))
	var back = _spawn("enemy", 2, _unit_card("e2", "Back"))
	await _presenter._apply_swap({"tar_user_id": engine.enemy.user_id, "src_pos": 0, "tar_pos": 2})
	assert_eq(_presenter.units["enemy"], [back, middle, front])
	assert_eq(back.pos, 0)
	assert_eq(front.pos, 2)
	assert_almost_eq(back.position, _presenter._unit_origin("enemy", 0), Vector2(0.05, 0.05))
	assert_almost_eq(front.position, _presenter._unit_origin("enemy", 2), Vector2(0.05, 0.05))
	assert_eq(middle.pos, 1)
	assert_almost_eq(middle.position, _presenter._unit_origin("enemy", 1), Vector2(0.05, 0.05))


func test_sync_repairs_drifted_view_and_prunes_orphans() -> void:
	var engine := _make_engine()
	_deploy_enemy(engine, "tank", "e_tank", 0)
	engine._push_board_sync()
	_build_presenter(engine)
	await _play(engine)
	var tank_view = _presenter.units["enemy"][0]
	assert_not_null(tank_view)
	# Simulate drift: wrong recorded pos, off-slot pixels, and a stray view.
	tank_view.pos = 2
	tank_view.position = Vector2(-500, -500)
	var stray = UnitView.new()
	_board.add_child(stray)
	stray.configure(_unit_card("ghost", "Ghost"), "enemy", 2, 3, 0)
	_presenter._sync_from_engine()
	await get_tree().process_frame
	assert_eq(tank_view.pos, 0)
	assert_eq(tank_view.position, _presenter._unit_origin("enemy", 0))
	assert_false(is_instance_valid(stray), "untracked view must be pruned")
	assert_eq(_presenter.units["enemy"], [tank_view, null, null])
	_assert_units_match_engine(engine)


# -------------------------------------------- real engine command playback

func test_playback_deploy_into_occupied_slot_shifts_views_right() -> void:
	var engine := _make_engine()
	_build_presenter(engine)
	await _play(engine)
	engine.own.cur_crystal = 9
	_give(engine, "player", "tank", 0)
	assert_eq(engine.handle_move({"src_pos": 0, "is_enemy": false, "target_pos": 0}), "")
	await _play(engine)
	var tank_view = _presenter.units["player"][0]
	assert_not_null(tank_view)
	_assert_units_match_engine(engine)
	_give(engine, "player", "brute", 1)
	assert_eq(engine.handle_move({"src_pos": 1, "is_enemy": false, "target_pos": 1}), "")
	await _play(engine)
	var brute_view = _presenter.units["player"][1]
	assert_not_null(brute_view)
	_assert_units_match_engine(engine)
	# Insert the third monster in front: both residents shift one slot right.
	_give(engine, "player", "grunt", 2)
	assert_eq(engine.handle_move({"src_pos": 2, "is_enemy": false, "target_pos": 0}), "")
	await _play(engine)
	assert_eq(str(engine.own.get_battle_card(0).monster.id), "grunt")
	assert_eq(str(engine.own.get_battle_card(1).monster.id), "tank")
	assert_eq(str(engine.own.get_battle_card(2).monster.id), "brute")
	assert_eq(_presenter.units["player"][1], tank_view, "tank view is reused at slot 1")
	assert_eq(_presenter.units["player"][2], brute_view, "brute view is reused at slot 2")
	assert_true(is_instance_valid(tank_view))
	assert_true(is_instance_valid(brute_view))
	_assert_units_match_engine(engine)


func test_playback_death_removes_view_and_slides_survivors_into_place() -> void:
	var engine := _make_engine()
	_deploy_enemy(engine, "fragile", "e_fragile", 0)
	_deploy_enemy(engine, "tank", "e_tank", 1)
	_deploy_enemy(engine, "brute", "e_brute", 2)
	engine._push_board_sync()
	_build_presenter(engine)
	await _play(engine)
	var fragile_view = _presenter.units["enemy"][0]
	var tank_view = _presenter.units["enemy"][1]
	var brute_view = _presenter.units["enemy"][2]
	assert_not_null(fragile_view)
	assert_not_null(tank_view)
	assert_not_null(brute_view)
	_assert_units_match_engine(engine)
	# Storm hits the whole enemy board: the 1 HP front unit dies, the rest live.
	_give(engine, "player", "storm", 0)
	assert_eq(engine.handle_move({"src_pos": 0, "is_enemy": true, "target_pos": 0}), "")
	await _play(engine)
	await get_tree().process_frame
	assert_false(is_instance_valid(fragile_view), "dead unit view must leave the screen")
	assert_true(is_instance_valid(tank_view))
	assert_true(is_instance_valid(brute_view))
	assert_null(engine.enemy.get_battle_card(2))
	assert_eq(str(engine.enemy.get_battle_card(0).monster.id), "tank")
	assert_eq(str(engine.enemy.get_battle_card(1).monster.id), "brute")
	assert_eq(_presenter.units["enemy"], [tank_view, brute_view, null])
	assert_eq(tank_view.pos, 0)
	assert_eq(brute_view.pos, 1)
	assert_eq(tank_view.hp, 5)
	assert_eq(brute_view.hp, 3)
	_assert_units_match_engine(engine)


func test_playback_death_after_own_insert_deploy_keeps_views_aligned() -> void:
	var engine := _make_engine()
	_build_presenter(engine)
	await _play(engine)
	engine.own.cur_crystal = 9
	_give(engine, "player", "tank", 0)
	assert_eq(engine.handle_move({"src_pos": 0, "is_enemy": false, "target_pos": 0}), "")
	await _play(engine)
	_give(engine, "player", "brute", 1)
	assert_eq(engine.handle_move({"src_pos": 1, "is_enemy": false, "target_pos": 1}), "")
	await _play(engine)
	_give(engine, "player", "grunt", 2)
	assert_eq(engine.handle_move({"src_pos": 2, "is_enemy": false, "target_pos": 0}), "")
	await _play(engine)
	# Board is [Grunt, Tank, Brute]; sacrifice the front unit for crystal.
	var grunt_view = _presenter.units["player"][0]
	var tank_view = _presenter.units["player"][1]
	var brute_view = _presenter.units["player"][2]
	engine.own.is_sacrifice = true
	assert_eq(engine.handle_sacrifice({"is_hand": false, "pos": 0}), "")
	await _play(engine)
	await get_tree().process_frame
	assert_false(is_instance_valid(grunt_view), "sacrificed unit view must leave the screen")
	assert_eq(str(engine.own.get_battle_card(0).monster.id), "tank")
	assert_eq(str(engine.own.get_battle_card(1).monster.id), "brute")
	assert_eq(_presenter.units["player"], [tank_view, brute_view, null])
	assert_eq(tank_view.pos, 0)
	assert_eq(brute_view.pos, 1)
	_assert_units_match_engine(engine)


# ------------------------------------------------------ skipped-turn penalty

func test_playback_empty_board_skip_shows_penalty_and_removes_deck_card() -> void:
	var engine := _make_engine()
	_build_presenter(engine)
	await _play(engine)
	var top = engine.own.monster_card[0]
	var deck_before: int = engine.own.monster_card.size()
	var pile_before: int = int(_presenter.piles["player"]["monster"])
	assert_null(engine.own.get_battle_card(0))
	assert_eq(engine.handle_attack(), "")
	await _play(engine)
	assert_eq(engine.own.monster_card.size(), deck_before - 1)
	assert_eq(int(_presenter.piles["player"]["monster"]), pile_before - 1)
	assert_eq(int(_presenter.piles["player"]["monster"]), engine.own.monster_card.size())
	assert_true(_log_contains("No creature on the field"), "log explains the skip penalty")
	assert_true(_log_contains(str(top.name)), "log names the sacrificed card")
	_assert_units_match_engine(engine)


func test_punish_from_hand_clears_hand_slot_and_explains() -> void:
	var engine := _make_engine()
	_build_presenter(engine)
	await _play(engine)
	var hand_card: Dictionary = _presenter.hand_cards["player"][0]
	assert_eq(str(hand_card.get("type", "")), "monster")
	var hand_uid := str(hand_card.get("uid", ""))
	var hand_name := str(hand_card.get("name", ""))
	var totals_before: int = int(_presenter.totals["player"])
	await _presenter._apply_punish({
		"user_id": engine.own.user_id,
		"card": {"uid": hand_uid, "name": hand_name, "type": "monster", "hand_pos": 0},
		"from": "hand",
	})
	assert_null(_presenter.hand_cards["player"][0])
	assert_eq(int(_presenter.totals["player"]), totals_before - 1)
	assert_true(_status_label.text.contains("sacrificed"))
	assert_true(_status_label.text.contains("hand"))
	assert_true(_log_contains(hand_name))


func test_playback_empty_board_skip_falls_back_to_item_deck_then_hand() -> void:
	var engine := _make_engine()
	_deploy_enemy(engine, "tank", "e_tank", 0)
	engine.enemy.hand_card = [null, null, null, null]
	engine.enemy.monster_card = []
	engine.enemy.item_card = []
	engine._push_board_sync()
	_build_presenter(engine)
	await _play(engine)
	# No monsters left in the monster pile: the item pile pays.
	engine.own.monster_card = []
	var item_top = engine.own.item_card[0]
	var items_before: int = engine.own.item_card.size()
	assert_gt(items_before, 0)
	assert_eq(engine.handle_attack(), "")
	await _play(engine)
	assert_eq(engine.own.item_card.size(), items_before - 1)
	assert_eq(int(_presenter.piles["player"]["item"]), engine.own.item_card.size())
	assert_true(_log_contains(str(item_top.name)), "log names the sacrificed item card")
	# Both draw piles empty: the next skip takes a creature from hand.
	engine.own.item_card = []
	var hand_card: Dictionary = engine.own.get_hand_card(0)
	assert_eq(str(hand_card.get("type", "")), "monster")
	var totals_before: int = engine.own.get_monster_total()
	assert_eq(engine.handle_attack(), "")
	await _play(engine)
	assert_null(engine.own.get_hand_card(0))
	assert_null(_presenter.hand_cards["player"][0])
	assert_eq(engine.own.get_monster_total(), totals_before - 1)
	assert_eq(int(_presenter.totals["player"]), engine.own.get_monster_total())
	assert_true(_log_contains(str(hand_card.name)), "log names the sacrificed hand creature")
	assert_true(_log_contains("from your hand"), "log states the card came from hand")
	_assert_units_match_engine(engine)


func test_crystal_float_anchor_sits_above_the_gem() -> void:
	var engine := _make_engine()
	_build_presenter(engine)
	var anchor: Vector2 = _presenter._crystal_float_anchor()
	assert_lt(anchor.y, _crystal_host.position.y, "floats spawn above the crystal hexagon")
	assert_gt(anchor.x, _crystal_host.position.x)
	assert_lt(anchor.x, _crystal_host.position.x + _crystal_host.size.x)


func test_playback_round_start_grants_three_crystals() -> void:
	var engine := _make_engine()
	_deploy_enemy(engine, "tank", "e_tank", 0)
	engine.enemy.hand_card = [null, null, null, null]
	engine.enemy.monster_card = []
	engine.enemy.item_card = []
	engine._push_board_sync()
	_build_presenter(engine)
	await _play(engine)
	_give(engine, "player", "tank", 0)
	assert_eq(engine.handle_move({"src_pos": 0, "is_enemy": false, "target_pos": 0}), "")
	await _play(engine)
	assert_eq(engine.own.cur_crystal, 1, "tank cost 2 of the starting 3 crystals")
	assert_eq(engine.handle_attack(), "")
	await _play(engine)
	assert_eq(engine.round, 2)
	assert_eq(engine.own.cur_crystal, 4, "1 left + 3 round crystals")
	assert_eq(engine.enemy.cur_crystal, 6, "3 saved + 3 round crystals")
	assert_eq(int(_presenter.crystals["player"]), 4, "crystal display shows the new total")
	assert_eq(_crystal_host.value, 4, "crystal hexagon shows the new total")
	assert_eq(_crystal_host._value_label.text, "4")
	_assert_units_match_engine(engine)
