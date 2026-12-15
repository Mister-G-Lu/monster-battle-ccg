extends RefCounted

## Headless battle rules: plain dictionaries in, plain dictionaries/events out.
## This module has no scene-tree, UI, networking, wall-clock, or legacy-game
## dependencies. All state changes go through the action API.

const AttackStyles = preload("res://scripts/core/attack_styles.gd")
const LANES := 3
const VALID_STYLES := ["melee", "ranged", "magic"]


func validate_content(cards: Dictionary, setup: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	if cards.is_empty():
		errors.append("At least one card definition is required")
	for id in cards:
		var card: Dictionary = cards[id]
		if str(card.get("id", "")) != str(id):
			errors.append("Card key/id mismatch: %s" % str(id))
		if not VALID_STYLES.has(str(card.get("style", ""))):
			errors.append("Card %s has an unknown style" % str(id))
		if int(card.get("attack", -1)) < 0 or int(card.get("health", 0)) <= 0:
			errors.append("Card %s needs nonnegative attack and positive health" % str(id))
	for side in ["player", "enemy"]:
		var deck = setup.get("%s_deck" % side, null)
		if not deck is Array or deck.is_empty():
			errors.append("Encounter needs a non-empty %s_deck" % side)
		else:
			for card_id in deck:
				if not cards.has(str(card_id)):
					errors.append("Unknown card %s in %s_deck" % [str(card_id), side])
	if int(setup.get("commander_health", 0)) <= 0:
		errors.append("commander_health must be positive")
	if int(setup.get("max_turns", 0)) <= 0:
		errors.append("max_turns must be positive")
	return errors


func make_card_instance(definition: Dictionary, uid: String) -> Dictionary:
	return {
		"uid": uid,
		"id": str(definition.get("id", "unknown")),
		"name": str(definition.get("name", definition.get("id", "Card"))),
		"style": str(definition.get("style", "melee")),
		"attack": int(definition.get("attack", 0)),
		"health": int(definition.get("health", 1)),
		"max_health": int(definition.get("health", 1)),
		"tint": str(definition.get("tint", "#75839a")),
		"art_key": str(definition.get("art_key", "")),
		"description": str(definition.get("description", "")),
		"can_attack": false
	}


func create_battle(cards: Dictionary, setup: Dictionary, seed_value: int) -> Dictionary:
	var errors := validate_content(cards, setup)
	if not errors.is_empty():
		return {"ok": false, "error": "; ".join(errors)}
	var state: Dictionary = {
		"battle_id": str(setup.get("battle_id", "battle")),
		"title": str(setup.get("title", "Battle")),
		"subtitle": str(setup.get("subtitle", "")),
		"seed": seed_value,
		"turn": 1,
		"max_turns": int(setup.get("max_turns", 12)),
		"starting_hand": int(setup.get("starting_hand", 3)),
		"max_hand": int(setup.get("max_hand", 5)),
		"player_hp": int(setup.get("commander_health", 20)),
		"enemy_hp": int(setup.get("commander_health", 20)),
		"max_hp": int(setup.get("commander_health", 20)),
		"player_board": [null, null, null],
		"enemy_board": [null, null, null],
		"player_hand": [],
		"enemy_hand": [],
		"player_deck": [],
		"enemy_deck": [],
		"player_played": false,
		"enemy_played": false,
		"phase": "player",
		"battle_over": false,
		"winner": "",
		"action_index": 0,
		"action_log": [],
		"event_log": []
	}
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for side in ["player", "enemy"]:
		var deck: Array = []
		var serial := 0
		for card_id in setup["%s_deck" % side]:
			serial += 1
			deck.append(make_card_instance(cards[str(card_id)], "%s_%03d" % [side, serial]))
		_shuffle(deck, rng)
		state["%s_deck" % side] = deck
		for _i in range(int(state.starting_hand)):
			_draw_to_hand(state, side)
	return {"ok": true, "state": state}


func apply_player_action(current: Dictionary, action: Dictionary) -> Dictionary:
	if bool(current.get("battle_over", true)):
		return {"ok": false, "error": "battle_over", "state": current, "events": []}
	if str(current.get("phase", "")) != "player":
		return {"ok": false, "error": "not_player_phase", "state": current, "events": []}
	var next: Dictionary = current.duplicate(true)
	var events: Array[Dictionary] = []
	var action_type := str(action.get("type", ""))
	if action_type == "deploy":
		var deploy_result := _deploy(
			next, "player", int(action.get("hand_index", -1)), int(action.get("lane", -1)), events
		)
		if not deploy_result.ok:
			return {"ok": false, "error": deploy_result.error, "state": current, "events": []}
		next.player_played = true
		next.action_index += 1
		next.action_log.append(
			{
				"index": next.action_index,
				"turn": next.turn,
				"side": "player",
				"type": "deploy",
				"card_id": deploy_result.card_id,
				"card_uid": deploy_result.card_uid,
				"lane": int(action.lane)
			}
		)
	elif action_type == "end_turn":
		next.action_index += 1
		next.action_log.append(
			{"index": next.action_index, "turn": next.turn, "side": "player", "type": "end_turn"}
		)
		next.phase = "resolving"
		_ai_deploy(next, events)
		_resolve_combat_in_place(next, events)
		_finish_if_needed(next, events)
		if not next.battle_over:
			if int(next.turn) >= int(next.max_turns):
				_finish_by_health(next, events, "turn_limit")
			else:
				next.turn += 1
				next.player_played = false
				next.enemy_played = false
				_draw_to_hand(next, "player")
				_draw_to_hand(next, "enemy")
				next.phase = "player"
				events.append({"type": "new_turn", "turn": next.turn})
	else:
		return {"ok": false, "error": "unknown_action", "state": current, "events": []}
	for event in events:
		next.event_log.append(event.duplicate(true))
	return {"ok": true, "state": next, "events": events}


func resolve_combat(current: Dictionary) -> Dictionary:
	var next: Dictionary = current.duplicate(true)
	var events: Array[Dictionary] = []
	_resolve_combat_in_place(next, events)
	_finish_if_needed(next, events)
	for event in events:
		next.event_log.append(event.duplicate(true))
	return {"state": next, "events": events}


func _deploy(
	state: Dictionary, side: String, hand_index: int, lane: int, events: Array[Dictionary]
) -> Dictionary:
	if state["%s_played" % side]:
		return {"ok": false, "error": "one_card_per_turn"}
	var hand: Array = state["%s_hand" % side]
	if hand_index < 0 or hand_index >= hand.size():
		return {"ok": false, "error": "invalid_hand_index"}
	var board: Array = state["%s_board" % side]
	if lane < 0 or lane >= LANES:
		return {"ok": false, "error": "invalid_lane"}
	if board[lane] != null:
		return {"ok": false, "error": "lane_occupied"}
	var card: Dictionary = hand[hand_index]
	board[lane] = card
	hand.remove_at(hand_index)
	state["%s_hand" % side] = hand
	state["%s_board" % side] = board
	state["%s_played" % side] = true
	events.append(
		{
			"type": "deployed",
			"side": side,
			"name": card.name,
			"card_id": card.id,
			"style": card.style,
			"lane": lane
		}
	)
	return {"ok": true, "card_id": card.id, "card_uid": card.uid}


func _ai_deploy(state: Dictionary, events: Array[Dictionary]) -> void:
	var hand: Array = state.enemy_hand
	var board: Array = state.enemy_board
	var available_lane := -1
	var selected_index := -1
	var best_score := -2147483647
	for lane in range(LANES):
		if board[lane] != null:
			continue
		for hand_index in range(hand.size()):
			var card: Dictionary = hand[hand_index]
			var score := int(card.attack) * 3 + int(card.max_health)
			var player_target = state.player_board[lane]
			if (
				card.style == "melee"
				and player_target != null
				and int(card.attack) >= int(player_target.health)
			):
				score += 8
			if score > best_score:
				best_score = score
				available_lane = lane
				selected_index = hand_index
	if selected_index >= 0:
		var result := _deploy(state, "enemy", selected_index, available_lane, events)
		if result.ok:
			state.action_index += 1
			state.action_log.append(
				{
					"index": state.action_index,
					"turn": state.turn,
					"side": "enemy",
					"type": "deploy",
					"card_id": result.card_id,
					"card_uid": result.card_uid,
					"lane": available_lane
				}
			)


func _resolve_combat_in_place(state: Dictionary, events: Array[Dictionary]) -> void:
	var intents: Array[Dictionary] = []
	for side in ["player", "enemy"]:
		var defending_side := "enemy" if side == "player" else "player"
		var attackers: Array = state["%s_board" % side]
		var defenders: Array = state["%s_board" % defending_side]
		for lane in range(LANES):
			var attacker = attackers[lane]
			if attacker == null or not bool(attacker.get("can_attack", false)):
				continue
			var intent: Dictionary = AttackStyles.build_intent(attacker, lane, defenders)
			intent.merge(
				{
					"side": side,
					"defending_side": defending_side,
					"attacker_uid": attacker.uid,
					"attacker_name": attacker.name,
					"attacker_style": attacker.style
				},
				true
			)
			intents.append(intent)
	var unit_damage: Dictionary = {}
	var unit_targets: Dictionary = {}
	var commander_damage := {"player": 0, "enemy": 0}
	for intent in intents:
		events.append(
			{
				"type": "attack",
				"side": intent.side,
				"attacker": intent.attacker_name,
				"style": intent.attacker_style,
				"target": intent.target,
				"lane": int(intent.lane),
				"damage": int(intent.damage),
				"note": intent.note
			}
		)
		if intent.target == "commander":
			commander_damage[intent.defending_side] += int(intent.damage)
		else:
			var target_board: Array = state["%s_board" % intent.defending_side]
			var target: Dictionary = target_board[int(intent.lane)]
			if target != null:
				var uid := str(target.uid)
				unit_damage[uid] = int(unit_damage.get(uid, 0)) + int(intent.damage)
				unit_targets[uid] = {
					"side": intent.defending_side, "lane": int(intent.lane), "name": target.name
				}
	for side in ["player", "enemy"]:
		var damage := int(commander_damage[side])
		if damage > 0:
			state["%s_hp" % side] = maxi(0, int(state["%s_hp" % side]) - damage)
			events.append(
				{
					"type": "commander_damage",
					"side": side,
					"amount": damage,
					"health": state["%s_hp" % side]
				}
			)
	for uid in unit_damage:
		var target_info: Dictionary = unit_targets[uid]
		var target_board: Array = state["%s_board" % target_info.side]
		var target = target_board[int(target_info.lane)]
		if target == null or str(target.uid) != str(uid):
			continue
		target.health = int(target.health) - int(unit_damage[uid])
		events.append(
			{
				"type": "unit_damage",
				"name": target.name,
				"side": target_info.side,
				"lane": target_info.lane,
				"amount": int(unit_damage[uid]),
				"health": int(target.health)
			}
		)
	for side in ["player", "enemy"]:
		var board: Array = state["%s_board" % side]
		for lane in range(LANES):
			var unit = board[lane]
			if unit != null and int(unit.health) <= 0:
				events.append({"type": "defeated", "side": side, "name": unit.name, "lane": lane})
				board[lane] = null
			elif unit != null:
				unit.can_attack = true


func _finish_if_needed(state: Dictionary, events: Array[Dictionary]) -> void:
	if int(state.player_hp) <= 0 and int(state.enemy_hp) <= 0:
		state.battle_over = true
		state.winner = "draw"
	elif int(state.player_hp) <= 0:
		state.battle_over = true
		state.winner = "enemy"
	elif int(state.enemy_hp) <= 0:
		state.battle_over = true
		state.winner = "player"
	if state.battle_over:
		state.phase = "over"
		events.append(
			{"type": "battle_ended", "winner": state.winner, "reason": "commander_health"}
		)


func _finish_by_health(state: Dictionary, events: Array[Dictionary], reason: String) -> void:
	state.battle_over = true
	state.phase = "over"
	if int(state.player_hp) > int(state.enemy_hp):
		state.winner = "player"
	elif int(state.enemy_hp) > int(state.player_hp):
		state.winner = "enemy"
	else:
		state.winner = "draw"
	events.append({"type": "battle_ended", "winner": state.winner, "reason": reason})


func _draw_to_hand(state: Dictionary, side: String) -> void:
	var hand: Array = state["%s_hand" % side]
	var deck: Array = state["%s_deck" % side]
	if hand.size() >= int(state.max_hand) or deck.is_empty():
		return
	var card: Dictionary = deck.pop_front()
	hand.append(card)
	state["%s_hand" % side] = hand
	state["%s_deck" % side] = deck


func _shuffle(items: Array, rng: RandomNumberGenerator) -> void:
	for index in range(items.size() - 1, 0, -1):
		var swap_index := rng.randi_range(0, index)
		var temporary = items[index]
		items[index] = items[swap_index]
		items[swap_index] = temporary
