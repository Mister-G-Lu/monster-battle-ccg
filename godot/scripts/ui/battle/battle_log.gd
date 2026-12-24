extends RefCounted

## Owns the battle log widget and log line wording. Playback calls the small
## formatter methods; the HUD stays focused on hand, totals, crystals and
## status. Missing widgets are ignored so headless tests can run without a log.

const UIFactory = preload("res://scripts/ui/common/ui_factory.gd")
const MUTED := Color("#d9dfe9")
const FONT_SIZE := 13
const MAX_LINES := 8

var log_box: VBoxContainer = null


## Append one battle log line (newest on top, clipped to MAX_LINES).
func line(text: String) -> void:
	if log_box == null:
		return
	var label := UIFactory.label(text, FONT_SIZE, MUTED)
	log_box.add_child(label)
	log_box.move_child(label, 0)
	while log_box.get_child_count() > MAX_LINES:
		var oldest := log_box.get_child(log_box.get_child_count() - 1)
		log_box.remove_child(oldest)
		oldest.free()


## Build the log's framed panel and host VBox; main.gd only places it.
## A clipped host keeps long wrapped lines from growing over the crystal and
## END TURN controls at large UI scales.
func build_panel() -> Control:
	var host_control := Control.new()
	host_control.name = "BattleLogHost"
	host_control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host_control.clip_contents = true
	var panel := PanelContainer.new()
	panel.name = "BattleLogPanel"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override(
		"panel",
		UIFactory.flat_style(Color("#101c1c", 0.84), Color("#56695d", 0.8), 8, 1, 8, 8)
	)
	host_control.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	log_box = VBoxContainer.new()
	log_box.name = "BattleLog"
	log_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	log_box.add_theme_constant_override("separation", 3)
	panel.add_child(log_box)
	return host_control


## Remove every line between battles.
func clear() -> void:
	if log_box == null:
		return
	for child in log_box.get_children():
		log_box.remove_child(child)
		child.free()


## Timeout outcome shared by the battle log and result overlay. Win/loss comes
## from `won`; totals only separate an outnumber win from a tie win.
static func timeout_outcome(won: bool, own_total: int, enemy_total: int) -> Dictionary:
	if not won:
		return {
			"won": false,
			"banner": "TIME LIMIT REACHED",
			"color": Color("#ff7a83"),
			"log": "Time limit reached — the enemy outnumbered you. Retry the encounter.",
			"sound": "defeat",
		}
	var win_line := "Time limit reached — tied forces; you survived and win."
	if own_total > enemy_total:
		win_line = "Time limit reached — you outnumbered the enemy and win."
	return {
		"won": true,
		"banner": "TIME LIMIT REACHED",
		"color": Color("#f1c66d"),
		"log": win_line,
		"sound": "victory",
	}


## Result banner, color, log line and sound cue for one battle outcome.
## A timeout shows time-limit wording instead of wipeout wording.
func result(
	winner: String,
	own_user_id: String,
	timeout: bool = false,
	own_total: int = 0,
	enemy_total: int = 0
) -> Dictionary:
	if timeout:
		return timeout_outcome(winner == own_user_id, own_total, enemy_total)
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
