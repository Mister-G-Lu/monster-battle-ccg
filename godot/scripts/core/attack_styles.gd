extends RefCounted

## Small, explicit attack-style registry. Add new styles here without wiring
## rules into the renderer. Each style returns an attack intent; damage is
## collected and applied simultaneously by BattleRules.


static func build_intent(
	attacker: Dictionary, attacker_lane: int, defending_board: Array
) -> Dictionary:
	var style := str(attacker.get("style", "melee"))
	var attack := maxi(0, int(attacker.get("attack", 0)))
	var intent: Dictionary = {}
	match style:
		"melee":
			if _lane_has_unit(defending_board, attacker_lane):
				intent = _intent("unit", attacker_lane, attack, "melee lane strike")
			else:
				intent = _intent("commander", -1, attack, "melee hits open lane")
		"ranged":
			intent = _intent("commander", -1, attack, "ranged shot bypasses blockers")
		"magic":
			var target_lane := _weakest_lane(defending_board)
			if target_lane >= 0:
				intent = _intent("unit", target_lane, attack, "magic finds weakest foe")
			else:
				intent = _intent("commander", -1, attack, "magic hits unguarded commander")
		_:
			# Unknown styles fall back to melee behavior; content validation
			# normally catches this before the battle starts.
			if _lane_has_unit(defending_board, attacker_lane):
				intent = _intent("unit", attacker_lane, attack, "fallback melee strike")
			else:
				intent = _intent("commander", -1, attack, "fallback open lane")
	return intent


static func _lane_has_unit(board: Array, lane: int) -> bool:
	return lane >= 0 and lane < board.size() and board[lane] != null


static func _weakest_lane(board: Array) -> int:
	var target_lane := -1
	var weakest_health := 2147483647
	for lane in range(board.size()):
		var target = board[lane]
		if (
			target != null
			and int(target.get("health", 0)) > 0
			and int(target.health) < weakest_health
		):
			weakest_health = int(target.health)
			target_lane = lane
	return target_lane


static func _intent(target: String, lane: int, damage: int, note: String) -> Dictionary:
	return {"target": target, "lane": lane, "damage": damage, "note": note}
