extends RefCounted

## Owns the battle log widget and log line wording. Playback calls the small
## formatter methods; the HUD stays focused on hand, totals, crystals and
## status. Missing widgets are ignored so headless tests can run without a log.

const UIFactory = preload("res://scripts/ui/ui_factory.gd")
const MUTED := Color("#9aabc6")
const MAX_LINES := 8

var log_box: VBoxContainer = null


## Append one battle log line (newest on top, clipped to MAX_LINES).
func line(text: String) -> void:
	if log_box == null:
		return
	var label := UIFactory.label(text, 9, MUTED)
	log_box.add_child(label)
	log_box.move_child(label, 0)
	while log_box.get_child_count() > MAX_LINES:
		var oldest := log_box.get_child(log_box.get_child_count() - 1)
		log_box.remove_child(oldest)
		oldest.queue_free()


func result(winner: String, own_user_id: String) -> String:
	if winner == own_user_id:
		return "Victory — the enemy deck is wiped out!"
	if winner == "draw":
		return "Draw."
	return "Defeat — your forces are wiped out."


func turn(side: String, crystals: int = 0) -> void:
	if side == "player":
		line("— Your turn · %d crystal —" % crystals)
	else:
		line("— Enemy turn —")


func card_played(side: String, card: Dictionary) -> void:
	var verb := "deployed"
	match str(card.get("type", "")):
		"equip", "armor":
			verb = "equipped"
		"consume":
			verb = "used"
	line("%s %s %s." % [side_label(side), verb, str(card.get("name", "a card"))])


func no_creature(card_name: String, owner_word: String, place: String) -> void:
	line(
		"No creature on the field — %s was sacrificed from %s %s."
		% [card_name, owner_word, place]
	)


func sacrificed_card(side: String, card_name: String) -> void:
	line("%s sacrificed %s." % [side_label(side), card_name])


func sacrificed_unit(side: String, unit_name: String) -> void:
	line("%s sacrificed %s on the field." % [side_label(side), unit_name])


func attack(attacker_name: String, target_name: String, power: String, value: int) -> void:
	line("%s → %s · %s %d" % [attacker_name, target_name, power.to_upper(), value])


func destroyed(card_name: String) -> void:
	line("%s was destroyed." % card_name)


static func side_label(side: String) -> String:
	return "You" if side == "player" else "Enemy"
