extends GutTest

## Headless playback checks for the battle presenter: dead units leave the
## screen, survivors slide into the freed slots, and insert-deploys shift
## residents right exactly like the engine board.

const Presenter = preload("res://scripts/ui/battle/battle_presenter.gd")
const BattleEngine = preload("res://scripts/core/battle_engine.gd")
const Fixture = preload("res://tests/support/support.gd")
const CardView = preload("res://scripts/ui/cards/card_view.gd")
const CrystalGem = preload("res://scripts/ui/battle/crystal_gem.gd")
const LaneSlot = preload("res://scripts/ui/battle/lane_slot.gd")
const UnitView = preload("res://scripts/ui/battle/unit_view.gd")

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



func _engine_cards() -> Dictionary:
	return {
		"grunt": Fixture.card_def("grunt", "Grunt", "monster", 1, 2, [{"name": "melee", "value": 1}]),
		"tank": Fixture.card_def("tank", "Tank", "monster", 2, 6, [{"name": "melee", "value": 1}]),
		"brute": Fixture.card_def("brute", "Brute", "monster", 1, 4, [{"name": "melee", "value": 2}]),
		"fragile": Fixture.card_def("fragile", "Fragile", "monster", 1, 1, []),
		"bolt": Fixture.card_def(
			"bolt", "Bolt", "consume", 0, 0, [{"name": "damage", "value": 5, "target_type": "enemy"}]
		),
		"storm": Fixture.card_def(
			"storm", "Storm", "consume", 0, 0, [{"name": "damage_all", "value": 1, "target_type": "enemy"}]
		),
		"recall": Fixture.card_def(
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


func _add_round_label() -> Label:
	var label := Label.new()
	_root.add_child(label)
	_presenter.round_label = label
	return label


func _build_deploy_insert_scene() -> Dictionary:
	var engine := _make_engine()
	_build_presenter(engine)
	var front = _spawn("player", 0, _unit_card("p0", "Front"))
	var back = _spawn("player", 1, _unit_card("p1", "Back"))
	await _presenter.playback.animator.animate_deploy("enemy", "player", -1, 0, _unit_card("p2", "New"))
	return {"engine": engine, "front": front, "back": back, "fresh": _presenter.units["player"][0]}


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


## Play synthetic command dictionaries through the public presenter enqueue.
func _play_commands(commands: Array, max_frames: int = 4000) -> void:
	var done := [false]
	_presenter.playback_finished.connect(func(): done[0] = true, CONNECT_ONE_SHOT)
	_presenter.enqueue(commands)
	var frames := 0
	while not done[0] and frames < max_frames:
		await get_tree().process_frame
		frames += 1
	assert_true(done[0], "presenter command playback should finish")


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
	return _presenter.board_view.spawn_unit(side, pos, card, int(card.get("hp", 1)), 0, null)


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
				_presenter.board_view.unit_origin(side, pos),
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
	await _presenter.playback.animator.apply_dead({"tar_user_id": engine.own.user_id, "tar_pos": 0})
	await get_tree().process_frame
	assert_false(is_instance_valid(first), "dead unit view must be freed")
	assert_eq(_presenter.units["player"], [second, third, null])
	assert_eq(second.pos, 0)
	assert_eq(third.pos, 1)
	assert_almost_eq(
		second.position, _presenter.board_view.unit_origin("player", 0), Vector2(0.05, 0.05)
	)
	assert_almost_eq(third.position, _presenter.board_view.unit_origin("player", 1), Vector2(0.05, 0.05))
	var views := _board_unit_views()
	assert_eq(views.size(), 2)
	assert_true(second in views)
	assert_true(third in views)


func test_compact_left_fills_every_survivor_like_the_engine() -> void:
	var engine := _make_engine()
	_build_presenter(engine)
	# Two holes in front of the only survivor must still slide it to slot 0.
	var only = _spawn("player", 2, _unit_card("p2", "Only"))
	await _presenter.board_view.compact("player")
	assert_eq(_presenter.units["player"], [only, null, null])
	assert_eq(only.pos, 0)
	assert_almost_eq(only.position, _presenter.board_view.unit_origin("player", 0), Vector2(0.05, 0.05))
	# A hole in the middle slides the back unit one slot left.
	var second = _spawn("enemy", 1, _unit_card("e1", "Middle"))
	var third = _spawn("enemy", 2, _unit_card("e2", "Back"))
	await _presenter.board_view.compact("enemy")
	assert_eq(_presenter.units["enemy"], [second, third, null])
	assert_eq(second.pos, 0)
	assert_eq(third.pos, 1)
	assert_almost_eq(second.position, _presenter.board_view.unit_origin("enemy", 0), Vector2(0.05, 0.05))
	assert_almost_eq(third.position, _presenter.board_view.unit_origin("enemy", 1), Vector2(0.05, 0.05))


func test_deploy_into_occupied_slot_shifts_residents_right_on_screen() -> void:
	var scene := await _build_deploy_insert_scene()
	var front = scene["front"]
	var back = scene["back"]
	var fresh = scene["fresh"]
	assert_not_null(fresh)
	assert_true(fresh != front, "a new unit view is spawned for the deployed card")
	assert_eq(_presenter.units["player"], [fresh, front, back])
	assert_eq(front.pos, 1)
	assert_eq(back.pos, 2)
	assert_true(is_instance_valid(front), "resident view must survive the insert")
	assert_true(is_instance_valid(back), "resident view must survive the insert")
	assert_almost_eq(fresh.position, _presenter.board_view.unit_origin("player", 0), Vector2(0.05, 0.05))
	assert_almost_eq(front.position, _presenter.board_view.unit_origin("player", 1), Vector2(0.05, 0.05))
	assert_almost_eq(back.position, _presenter.board_view.unit_origin("player", 2), Vector2(0.05, 0.05))
	var views := _board_unit_views()
	assert_eq(views.size(), 3, "insert-deploy must not orphan a unit view")
	for view in [fresh, front, back]:
		assert_true(view in views)


func test_death_after_insert_deploy_removes_the_right_view_and_shifts_survivors() -> void:
	var scene := await _build_deploy_insert_scene()
	var engine = scene["engine"]
	var front = scene["front"]
	var back = scene["back"]
	var fresh = scene["fresh"]
	# The engine holds [New, Front, Back]; a dead event at pos 1 removes Front.
	await _presenter.playback.animator.apply_dead({"tar_user_id": engine.own.user_id, "tar_pos": 1})
	await get_tree().process_frame
	assert_false(is_instance_valid(front), "Front is the unit that died")
	assert_true(is_instance_valid(fresh))
	assert_true(is_instance_valid(back))
	assert_eq(_presenter.units["player"], [fresh, back, null])
	assert_eq(fresh.pos, 0)
	assert_eq(back.pos, 1)
	assert_almost_eq(fresh.position, _presenter.board_view.unit_origin("player", 0), Vector2(0.05, 0.05))
	assert_almost_eq(back.position, _presenter.board_view.unit_origin("player", 1), Vector2(0.05, 0.05))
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
	await _presenter.playback.animator.apply_unsummon({"tar_user_id": engine.enemy.user_id, "tar_pos": 0})
	await get_tree().process_frame
	assert_false(is_instance_valid(front), "returned unit view must leave the screen")
	assert_eq(_presenter.units["enemy"], [middle, back, null])
	assert_eq(middle.pos, 0)
	assert_eq(back.pos, 1)
	assert_almost_eq(middle.position, _presenter.board_view.unit_origin("enemy", 0), Vector2(0.05, 0.05))
	assert_almost_eq(back.position, _presenter.board_view.unit_origin("enemy", 1), Vector2(0.05, 0.05))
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
	await _presenter.playback.animator.apply_swap({"tar_user_id": engine.enemy.user_id, "src_pos": 0, "tar_pos": 2})
	assert_eq(_presenter.units["enemy"], [back, middle, front])
	assert_eq(back.pos, 0)
	assert_eq(front.pos, 2)
	assert_almost_eq(back.position, _presenter.board_view.unit_origin("enemy", 0), Vector2(0.05, 0.05))
	assert_almost_eq(front.position, _presenter.board_view.unit_origin("enemy", 2), Vector2(0.05, 0.05))
	assert_eq(middle.pos, 1)
	assert_almost_eq(middle.position, _presenter.board_view.unit_origin("enemy", 1), Vector2(0.05, 0.05))


func test_stats_scale_resizes_live_board_units_and_keeps_them_on_slots() -> void:
	var engine := _make_engine()
	_build_presenter(engine)
	var unit = _spawn("player", 0, _unit_card("p0", "Scaled"))
	assert_eq(unit.stats_scale, 1, "board units start at 1×")
	assert_eq(unit._stats_label.get_theme_font_size("font_size"), 16)
	var base_size: Vector2 = unit.size
	_presenter.set_stats_scale(2)
	assert_eq(unit.stats_scale, 2)
	assert_eq(unit._stats_label.get_theme_font_size("font_size"), 26)
	assert_gt(unit.size.x, base_size.x, "2× widens the unit panel")
	assert_gt(unit.size.y, base_size.y, "2× heightens the unit panel")
	assert_almost_eq(unit.position, _presenter.board_view.unit_origin("player", 0), Vector2(0.05, 0.05))
	_presenter.set_stats_scale(3)
	assert_eq(unit._stats_label.get_theme_font_size("font_size"), 36)
	assert_almost_eq(unit.position, _presenter.board_view.unit_origin("player", 0), Vector2(0.05, 0.05))
	var fresh = _spawn("player", 1, _unit_card("p1", "Fresh"))
	assert_eq(fresh.stats_scale, 3, "new units inherit the selected stat size")
	_presenter.set_stats_scale(1)
	assert_eq(unit.stats_scale, 1)
	assert_almost_eq(unit.size, base_size, Vector2(0.05, 0.05), "1× restores the original panel size")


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
	_presenter.playback._sync_from_engine()
	await get_tree().process_frame
	assert_eq(tank_view.pos, 0)
	assert_eq(tank_view.position, _presenter.board_view.unit_origin("enemy", 0))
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
	assert_null(engine.own.get_battle_card(0))
	assert_eq(engine.handle_attack(), "")
	await _play(engine)
	assert_eq(engine.own.monster_card.size(), deck_before - 1)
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
	await _presenter.playback._apply_punish({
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
	var anchor: Vector2 = _presenter.playback.animator.crystal_float_anchor()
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


# ------------------------------------------ presenter collaborator contracts


func test_presenter_facade_and_hud_edge_paths() -> void:
	var engine := _make_engine()
	_build_presenter(engine)
	var round_label := _add_round_label()
	assert_eq(_presenter.round_label, round_label)
	var enemy_label := Label.new()
	_root.add_child(enemy_label)
	_presenter.enemy_info_label = enemy_label
	assert_eq(_presenter.enemy_info_label, enemy_label)
	var banner := Control.new()
	_root.add_child(banner)
	_presenter.banner_host = banner
	assert_eq(_presenter.banner_host, banner)
	assert_eq(_presenter.crystal_host, _crystal_host)
	assert_eq(_presenter.status_label, _status_label)
	assert_eq(_presenter.log_box, _log_box)
	assert_eq(_presenter.hand_buttons, _hand_buttons)
	assert_eq(_presenter.units, _presenter.board_view.units)
	assert_eq(_presenter.totals, _presenter.hud.totals)
	assert_eq(_presenter.crystals, _presenter.hud.crystals)
	_presenter.busy = false
	assert_false(_presenter.busy)
	_presenter.speed = 0.25
	assert_eq(_presenter.playback.speed, 0.25)
	assert_eq(_presenter.board_view.speed, 0.25)
	assert_eq(_presenter.hud.speed, 0.25)
	assert_eq(_presenter.effects.speed, 0.25)
	_presenter.speed = 0.02
	_presenter.set_status("Ready")
	assert_eq(_status_label.text, "Ready")
	_presenter.set_targets({"own": [0], "enemy": [1, 2]})
	assert_true(_frames["player"][0].targetable)
	assert_false(_frames["player"][1].targetable)
	assert_true(_frames["enemy"][2].targetable)
	# Null-safe HUD collaborators.
	_presenter.hud.status_label = null
	_presenter.set_status("ignored")
	_presenter.status_label = _status_label
	_presenter.log_box = null
	_presenter.battle_log.clear()
	_presenter.battle_log.line("ignored")
	_presenter.log_box = _log_box
	for index in range(10):
		_presenter.battle_log.line("line %d" % index)
	assert_eq(_log_box.get_child_count(), 8, "battle log keeps the newest 8 readable lines")
	assert_true(_log_contains("line 9"))
	assert_true(_log_contains("line 2"))
	assert_false(_log_contains("line 1"))
	assert_false(_log_contains("line 0"))
	assert_gte((_log_box.get_child(0) as Label).get_theme_font_size("font_size"), 13)
	var before_card = _presenter.hand_cards["player"][0]
	_presenter.hud.set_hand("player", -1, {})
	_presenter.hud.set_hand("player", 4, {})
	assert_eq(_presenter.hand_cards["player"][0], before_card)
	_presenter.hud.set_hand("enemy", 0, {"name": "Enemy card"})
	assert_eq(_presenter.hand_cards["enemy"][0]["name"], "Enemy card")
	_presenter.playback._sync_from_engine()
	assert_true(enemy_label.text.contains("ENEMY"))
	assert_true(enemy_label.text.contains("MONSTERS"))
	# Crystal tween replacement, null guard and reset cleanup.
	_presenter.hud.crystals["player"] = 3
	_presenter.hud.render_crystals()
	_presenter.hud.crystals["player"] = 4
	_presenter.hud.render_crystals()
	assert_not_null(_presenter.hud._crystal_tween)
	_presenter.hud.crystal_host = null
	_presenter.hud.render_crystals()
	_presenter.crystal_host = _crystal_host
	_presenter.setup(engine)
	assert_null(_presenter.hud._crystal_tween)
	# Public pause clears pending playback and effects.
	_presenter.pause_playback()
	assert_false(_presenter.busy)


func test_presenter_forwards_input_and_battle_over_signals() -> void:
	var engine := _make_engine()
	_build_presenter(engine)
	var events: Array = []
	_presenter.hand_card_pressed.connect(func(index: int): events.append(["press", index]))
	_presenter.hand_drag_started.connect(func(index: int): events.append(["drag", index]))
	_presenter.slot_pressed.connect(func(side: String, pos: int): events.append(["slot", side, pos]))
	_presenter.hand_dropped.connect(func(index: int, side: String, pos: int, uid: String): events.append(["drop", index, side, pos, uid]))
	_hand_buttons[0].card_selected.emit(2)
	_hand_buttons[0].card_drag_started.emit(1)
	_frames["player"][0].slot_clicked.emit("player", 0)
	_frames["player"][0].card_dropped.emit(2, "player", 0, "uid-2")
	assert_eq(events[0], ["press", 2])
	assert_eq(events[1], ["drag", 1])
	assert_eq(events[2], ["slot", "player", 0])
	assert_eq(events[3], ["drop", 2, "player", 0, "uid-2"])


func test_playback_move_attach_punish_and_discard_paths() -> void:
	var engine := _make_engine()
	_build_presenter(engine)
	var player_unit = _spawn("player", 0, _unit_card("p0", "P0", 5))
	var enemy_unit = _spawn("enemy", 0, _unit_card("e0", "E0", 5))
	_presenter.hand_cards["player"][0] = {
		"uid": "eq0", "name": "Sword", "type": "equip", "hp": 2,
		"power_list": [{"name": "boost", "value": 1}],
	}
	_presenter.hand_cards["player"][1] = {"uid": "ar1", "name": "Coat", "type": "armor", "hp": 3}
	_presenter.hand_cards["player"][2] = {"uid": "co2", "name": "Bolt", "type": "consume", "hp": 0}
	_presenter.hand_cards["enemy"][0] = {"uid": "en0", "name": "Enemy Bolt", "type": "consume", "hp": 0}
	var playback = _presenter.playback
	await playback._apply_move({
		"src_user_id": engine.own.user_id, "desc_user_id": engine.own.user_id,
		"src_hand_pos": 0, "desc_slot_pos": 0, "new_card": {"uid": "n0", "type": "consume"},
		"sync_crystal": 2,
	})
	await playback._apply_move({
		"src_user_id": engine.own.user_id, "desc_user_id": engine.own.user_id,
		"src_hand_pos": 1, "desc_slot_pos": 0, "new_card": {"uid": "n1", "type": "consume"},
		"sync_crystal": 1,
	})
	await playback._apply_move({
		"src_user_id": engine.own.user_id, "desc_user_id": engine.own.user_id,
		"src_hand_pos": 2, "desc_slot_pos": 0, "new_card": {"uid": "n2", "type": "consume"},
		"sync_crystal": 0,
	})
	await playback._apply_move({
		"src_user_id": engine.enemy.user_id, "desc_user_id": engine.enemy.user_id,
		"src_hand_pos": 0, "desc_slot_pos": 0, "new_card": {"uid": "en1", "type": "consume"},
		"sync_crystal": 3,
	})
	assert_eq(_presenter.hand_cards["player"][0]["uid"], "n0")
	assert_eq(_presenter.hand_cards["player"][1]["uid"], "n1")
	assert_eq(_presenter.hand_cards["player"][2]["uid"], "n2")
	assert_eq(_presenter.hand_cards["enemy"][0]["uid"], "en1")
	assert_eq(player_unit.armor, 3, "armor card sets hp plus boost")
	assert_eq(enemy_unit.armor, 0)
	assert_true(_log_contains("equipped"))
	assert_true(_log_contains("used"))
	# Punish: item deck and a hand card found by uid without hand_pos.
	_presenter.totals["player"] = 2
	_presenter.hand_cards["player"][3] = {"uid": "lose_me", "name": "Lose Me", "type": "monster"}
	await playback._apply_punish({
		"user_id": engine.enemy.user_id, "from": "item_deck", "card": {"name": "Dagger"},
	})
	await playback._apply_punish({
		"user_id": engine.own.user_id, "from": "hand",
		"card": {"uid": "lose_me", "name": "Lose Me", "type": "monster"},
	})
	assert_null(_presenter.hand_cards["player"][3])
	assert_eq(int(_presenter.totals["player"]), 1)
	assert_true(_log_contains("Lose Me"))
	# Discard: non-dict entry, hand monster/empty card, board sacrifice.
	_presenter.hand_cards["player"][0] = {"uid": "sac0", "name": "Hand Sac", "type": "monster"}
	_presenter.hand_cards["player"][1] = null
	_presenter.totals["player"] = 3
	var board_sac = _spawn("player", 1, _unit_card("board_sac", "Board Sac", 4))
	await playback._apply_discard({
		"src_user_id": engine.own.user_id, "sync_crystal": 5,
		"discard_info_list": [
			"skip",
			{"pos": 0, "is_hand": true, "new_card": null},
			{"pos": 1, "is_hand": true, "new_card": {"uid": "fresh_hand", "name": "Fresh", "type": "consume"}},
			{"pos": 1, "is_hand": false},
			{"pos": 2, "is_hand": false},
		],
	})
	await get_tree().process_frame
	assert_null(_presenter.hand_cards["player"][0])
	assert_eq(_presenter.hand_cards["player"][1]["uid"], "fresh_hand")
	assert_eq(int(_presenter.totals["player"]), 1)
	assert_true(_log_contains("Hand Sac"))
	assert_true(_log_contains("Board Sac"))
	assert_false(is_instance_valid(board_sac))


func test_playback_sync_applies_actor_snapshots() -> void:
	var engine := _make_engine()
	_build_presenter(engine)
	var keep = _spawn("player", 0, _unit_card("keep", "Keep", 3))
	keep.pos = 2
	var old = _spawn("player", 1, _unit_card("old", "Old", 3))
	var orphan = _spawn("player", 2, _unit_card("orphan", "Orphan", 3))
	var payload := {
		"sync_actor_list": [
			"skip",
			{
				"user_id": engine.own.user_id,
				"hand_card_list": [{"hand_pos": 0, "type": "monster", "name": "Hand One", "uid": "h1"}],
				"monster_len": 1, "item_len": 0, "crystal": 5,
				"battle_slot_list": [
					"skip", {"pos": -1}, {"pos": 3},
					{"pos": 0, "monster": _unit_card("keep", "Keep", 3), "cur_hp": 4, "cur_ad": 2,
						"item": {"id": "charm", "name": "Charm", "type": "equip", "tint": "#f1c66d"}},
					{"pos": 1, "monster": _unit_card("fresh", "Fresh", 5), "cur_hp": 5, "cur_ad": 1},
				],
			},
			{
				"user_id": engine.enemy.user_id,
				"hand_card_list": [
					{"type": "monster", "name": "No Pos 0"},
					{"type": "monster", "name": "Pos 1", "hand_pos": 1},
					{"type": "monster", "name": "No Pos 2"},
					{"type": "monster", "name": "Pos 3", "hand_pos": 3},
					{"type": "monster", "name": "Overflow"},
					{"type": "monster", "name": "Overflow 2"},
				],
				"monster_len": 2, "item_len": 1, "crystal": 4,
				"battle_slot_list": [
					{"pos": 0, "monster": _unit_card("e_sync", "Enemy Sync", 4), "cur_hp": 2, "cur_ad": 1},
				],
			},
		],
	}
	await _presenter.playback._apply_sync(payload)
	await get_tree().process_frame
	assert_eq(keep.pos, 0)
	assert_almost_eq(keep.position, _presenter.board_view.unit_origin("player", 0), Vector2(0.05, 0.05))
	assert_eq(keep.hp, 4)
	assert_eq(keep.armor, 2)
	assert_eq(_presenter.units["player"][1].uid, "fresh")
	assert_eq(_presenter.units["player"][1].hp, 5)
	assert_eq(_presenter.units["player"][1].armor, 1)
	assert_false(is_instance_valid(old))
	assert_false(is_instance_valid(orphan))
	assert_eq(_presenter.hand_cards["player"][0]["name"], "Hand One")
	assert_eq(_presenter.hand_cards["enemy"][0]["name"], "No Pos 0")
	assert_eq(_presenter.hand_cards["enemy"][1]["name"], "Pos 1")
	assert_eq(_presenter.hand_cards["enemy"][2]["name"], "No Pos 2")
	assert_eq(_presenter.hand_cards["enemy"][3]["name"], "Pos 3")
	assert_eq(int(_presenter.totals["enemy"]), 7)
	assert_eq(int(_presenter.crystals["player"]), 5)
	assert_eq(int(_presenter.crystals["enemy"]), 4)
	assert_eq(_crystal_host.value, 5)
	assert_eq(_presenter.units["enemy"][0].uid, "e_sync")
	assert_eq(_presenter.units["enemy"][0].hp, 2)
	assert_eq(_presenter.units["enemy"][0].armor, 1)


func test_playback_attack_events_cover_visual_feedback() -> void:
	var engine := _make_engine()
	_build_presenter(engine)
	var p = _spawn("player", 0, _unit_card("p0", "P0", 8))
	var e = _spawn("enemy", 0, _unit_card("e0", "E0", 8))
	var e2 = _spawn("enemy", 1, _unit_card("e1", "E1", 8))
	var own := engine.own.user_id
	var foe := engine.enemy.user_id
	var events: Array = [
		"skip",
		{"type": "anim", "power_name": "melee", "src_user_id": own, "src_pos": -1, "tar_user_id": foe, "tar_pos": 0, "value": 1},
		{"type": "anim", "power_name": "melee", "src_user_id": own, "src_pos": 0, "tar_user_id": foe, "tar_pos": 0, "value": 2},
		{"type": "anim", "power_name": "melee", "src_user_id": own, "src_pos": 0, "tar_user_id": foe, "tar_pos": 0, "value": 2},
		{"type": "damage", "tar_user_id": foe, "tar_pos": 0, "value": 5},
		{"type": "damage", "tar_user_id": foe, "tar_pos": 2, "value": 1},
		{"type": "anim", "power_name": "ranged", "src_user_id": own, "src_pos": 0, "tar_user_id": foe, "tar_pos": 0, "value": 2},
		{"type": "anim", "power_name": "ranged", "src_user_id": own, "src_pos": -1, "tar_user_id": foe, "tar_pos": 0, "value": 2},
		{"type": "anim", "power_name": "magic", "src_user_id": own, "src_pos": 0, "tar_user_id": foe, "tar_pos": 0, "value": 1},
		{"type": "anim", "power_name": "magic", "src_user_id": own, "src_pos": -1, "tar_user_id": "nobody", "tar_pos": -1, "value": 1},
		{"type": "anim", "power_name": "heal_all", "src_user_id": own, "src_pos": 0, "tar_user_id": foe, "tar_pos": 0, "value": 1},
		{"type": "anim", "power_name": "heal", "src_user_id": own, "src_pos": 0, "tar_user_id": foe, "tar_pos": -1, "value": 1},
		{"type": "anim", "power_name": "thorns", "src_user_id": own, "src_pos": 0, "tar_user_id": foe, "tar_pos": 0, "value": 1},
		{"type": "anim", "power_name": "entangle", "src_user_id": "nobody", "src_pos": -1, "tar_user_id": "nobody", "tar_pos": -1, "value": 1},
		{"type": "anim", "power_name": "weird"},
		{"type": "heal", "tar_user_id": foe, "tar_pos": 0, "value": 2},
		{"type": "heal", "tar_user_id": foe, "tar_pos": -1, "value": 1},
		{"type": "armor", "tar_user_id": foe, "tar_pos": 0, "value": 2},
		{"type": "armor", "tar_user_id": foe, "tar_pos": 2, "value": 1},
		{"type": "armor", "tar_user_id": foe, "tar_pos": 0, "value": -9},
		{"type": "status", "tar_user_id": foe, "tar_pos": 0, "power_name": "disease", "round": 2},
		{"type": "status", "tar_user_id": foe, "tar_pos": 2, "power_name": "disease", "round": 1},
		{"type": "crystal", "tar_user_id": own, "value": 2},
		{"type": "crystal", "tar_user_id": foe, "value": -1},
		{"type": "armor_block", "tar_user_id": foe, "tar_pos": 0},
		{"type": "destroy", "tar_user_id": foe, "tar_pos": 1},
		{"type": "destroy", "tar_user_id": foe, "tar_pos": 2},
		{"type": "swap", "tar_user_id": foe, "src_pos": 0, "tar_pos": 1},
		{"type": "swap", "tar_user_id": foe, "src_pos": 0, "tar_pos": 2},
		{"type": "unsummon", "tar_user_id": foe, "tar_pos": 1},
		{"type": "unsummon", "tar_user_id": foe, "tar_pos": 2},
		{"type": "dead", "tar_user_id": foe, "tar_pos": 0},
		{"type": "dead", "tar_user_id": foe, "tar_pos": 2},
		{"type": "unknown_thing"},
	]
	await _presenter.playback._apply_attack({"event_list": events})
	assert_false(is_instance_valid(e))
	assert_false(is_instance_valid(e2))
	assert_eq(_presenter.units["enemy"], [null, null, null])
	assert_true(is_instance_valid(p))
	assert_true(_log_contains("was destroyed"))
	assert_true(_log_contains("MELEE"))


func test_playback_lifecycle_commands_empty_queue_busy_and_over() -> void:
	var engine := _make_engine()
	_build_presenter(engine)
	var round_label := _add_round_label()
	var winners: Array = []
	_presenter.battle_over.connect(func(winner: String): winners.append(winner))
	var empty_done := [false]
	_presenter.playback_finished.connect(func(): empty_done[0] = true, CONNECT_ONE_SHOT)
	_presenter.enqueue([])
	assert_true(empty_done[0], "an empty command batch finishes immediately")
	# Enqueueing while a batch is already playing appends without a second drain.
	var finished_count := [0]
	var count_cb = func(): finished_count[0] += 1
	_presenter.playback_finished.connect(count_cb)
	_presenter.enqueue([{"cmd": "cmd_battle_attack", "data": {"event_list": [{"type": "unknown"}]}}])
	assert_true(_presenter.busy)
	_presenter.enqueue([{"cmd": "cmd_battle_standby"}])
	var frames := 0
	while _presenter.busy and frames < 200:
		await get_tree().process_frame
		frames += 1
	assert_eq(finished_count[0], 1)
	_presenter.playback_finished.disconnect(count_cb)
	engine.round = 2
	await _play_commands([
		{"cmd": "cmd_battle_start", "data": {"subtitle": "Prepare yourself"}},
		{"cmd": "cmd_battle_start", "data": {}},
		{"cmd": "cmd_battle_init", "data": {
			"player1": [],
			"player2": {
				"user_id": engine.enemy.user_id, "monster_len": 2, "item_len": 1,
				"hand_card": [{"type": "monster", "hand_pos": 0, "name": "Enemy Monster"}],
			},
		}},
		{"cmd": "cmd_battle_round", "data": {"round": 3}},
		{"cmd": "cmd_battle_prepa", "data": {"user_id": engine.enemy.user_id, "sync_crystal": 4}},
		{"cmd": "cmd_battle_prepa", "data": {"user_id": engine.own.user_id, "sync_crystal": 3}},
		{"cmd": "cmd_battle_phase", "data": {"user_id": engine.enemy.user_id}},
		{"cmd": "cmd_battle_phase", "data": {"user_id": engine.own.user_id}},
		{"cmd": "cmd_battle_standby", "data": {}},
		{"cmd": "cmd_battle_unknown", "data": {}},
		{"cmd": "cmd_battle_over", "data": {"win_user_id": engine.own.user_id}},
		{"cmd": "cmd_battle_over", "data": {"win_user_id": "draw"}},
		{"cmd": "cmd_battle_over", "data": {"win_user_id": engine.enemy.user_id}},
	])
	assert_eq(winners, [engine.own.user_id, "draw", engine.enemy.user_id])
	assert_true(_status_label.text.contains("Defeat"))
	assert_true(_log_contains("Draw."))
	assert_true(_log_contains("Victory"))
	assert_true(_log_contains("Defeat"))
	assert_true(round_label.text.begins_with("ROUND"))


func test_playback_timeout_results_show_time_limit_reason() -> void:
	var engine := _make_engine()
	_build_presenter(engine)
	var winners: Array = []
	_presenter.battle_over.connect(func(winner: String): winners.append(winner))
	await _play_commands([
		{"cmd": "cmd_battle_over", "data": {
			"win_user_id": engine.own.user_id, "reason": BattleEngine.END_TIMEOUT,
		}},
	])
	assert_eq(winners, [engine.own.user_id])
	assert_true(_status_label.text.contains("Time limit reached"))
	assert_true(_status_label.text.contains("outnumbered the enemy and win"))
	assert_true(_log_contains("Time limit reached"))
	# Remove every player monster so the enemy outnumbers on the next timeout.
	engine.own.monster_card = []
	engine.own.hand_card = [null, null, null, null]
	for pos in range(3):
		engine.own.battle_slot[pos] = null
	await _play_commands([
		{"cmd": "cmd_battle_over", "data": {
			"win_user_id": engine.enemy.user_id, "reason": BattleEngine.END_TIMEOUT,
		}},
	])
	assert_eq(winners, [engine.own.user_id, engine.enemy.user_id])
	assert_true(_status_label.text.contains("Time limit reached"))
	assert_true(_status_label.text.contains("Retry the encounter"))
	assert_true(_log_contains("Time limit reached"))
	var tie: Dictionary = _presenter.battle_log.result(
		engine.own.user_id, engine.own.user_id, true, 3, 3
	)
	assert_eq(str(tie.get("banner", "")), "TIME LIMIT REACHED")
	assert_true(str(tie.get("log", "")).contains("tied forces; you survived and win"))
	var loss: Dictionary = _presenter.battle_log.result(
		engine.enemy.user_id, engine.own.user_id, true, 2, 4
	)
	assert_eq(str(loss.get("banner", "")), "TIME LIMIT REACHED")
	assert_true(str(loss.get("log", "")).contains("Retry the encounter"))


func test_playback_animator_is_child_bound_and_shares_speed() -> void:
	var engine := _make_engine()
	_build_presenter(engine)
	var animator = _presenter.playback.animator
	assert_not_null(animator)
	assert_eq(animator.get_parent(), _presenter.playback)
	assert_eq(str(animator.name), "EventAnimator")
	assert_eq(animator.engine, engine)
	assert_eq(animator.board, _presenter.board_view)
	assert_eq(animator.hud, _presenter.hud)
	assert_eq(animator.effects, _presenter.effects)
	assert_eq(animator.battle_log, _presenter.battle_log)
	_presenter.speed = 0.4
	assert_almost_eq(_presenter.playback.speed, 0.4, 0.0001)
	assert_almost_eq(animator.speed, 0.4, 0.0001)
	_presenter.playback.speed = 0.75
	assert_almost_eq(animator.speed, 0.75, 0.0001)


func test_playback_status_clear_removes_disease_icon() -> void:
	var engine := _make_engine()
	_build_presenter(engine)
	var animator = _presenter.playback.animator
	var unit = _spawn("player", 0, _unit_card("cured_unit", "Cured"))
	unit.set_statuses({"diseased": 2})
	var event := {
		"type": "status_clear", "tar_user_id": engine.own.user_id,
		"tar_pos": 0, "power_name": "diseased",
	}
	await animator.play_event(event)
	assert_false(unit.statuses.has("diseased"), "status_clear removes the Diseased icon at once")
	assert_true(unit.statuses.is_empty())
	# Empty slots and absent statuses are ignored without errors.
	await animator.play_event({
		"type": "status_clear", "tar_user_id": engine.own.user_id,
		"tar_pos": 2, "power_name": "diseased",
	})
	await animator.play_event(event)
