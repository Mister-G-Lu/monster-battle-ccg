extends RefCounted

## Owns the battle log widget and log line wording. Playback calls the small
## formatter methods; the HUD stays focused on hand, totals, crystals and
## status. Missing widgets are ignored so headless tests can run without a log.

const UIFactory = preload("res://scripts/ui/common/ui_factory.gd")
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


## Build the log's framed panel and host VBox; main.gd only places it.
func build_panel() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.name = "BattleLogPanel"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override(
		"panel",
		UIFactory.flat_style(Color("#101c1c", 0.7), Color("#46574d", 0.6), 8, 1, 7, 7)
	)
	log_box = VBoxContainer.new()
	log_box.name = "BattleLog"
	log_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	log_box.add_theme_constant_override("separation", 2)
	panel.add_child(log_box)
	return panel


## Remove every line between battles.
func clear() -> void:
	if log_box == null:
		return
	for child in log_box.get_children():
		log_box.remove_child(child)
		child.queue_free()


## Result banner, color, log line and sound cue for one battle outcome.
func result(winner: String, own_user_id: String) -> Dictionary:
	if winner == own_user_id:
		return {
			"banner": "VICTORY",
			"color": Color("#f1c66d"),
			"log": "Victory — the enemy deck is wiped out!",
			"sound": "victory",
		}
	if winner == "draw":
		return {"banner": "DRAW", "color": MUTED, "log": "Draw.", "sound": ""}
	return {
		"banner": "DEFEAT",
		"color": Color("#ff7a83"),
		"log": "Defeat — your forces are wiped out.",
		"sound": "defeat",
	}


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
