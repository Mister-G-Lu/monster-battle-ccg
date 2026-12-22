extends RefCounted

## Shared battle-screen layout constants and pure UI helpers. Keeping these
## stateless lets main.gd, widgets and layout tests use the same math.
## Main keeps const/static aliases so existing tests and call sites can use
## `Main.hand_layout(...)` and friends.

const PlaybackSettings = preload("res://scripts/ui/common/playback_settings.gd")

const HAND_ANCHOR := Vector2(0.08, 0.62)
const HAND_SPAN := Vector2(0.84, 0.36)
const CRYSTAL_ANCHOR := Vector2(0.865, 0.70)
const CRYSTAL_SPAN := Vector2(0.115, 0.21)
const END_TURN_ANCHOR := Vector2(0.87, 0.925)
const END_TURN_SPAN := Vector2(0.105, 0.06)
const HOVER_SCALE := 1.4
const HOVER_LIFT := 10.0

const C_BG := Color("#091114")
const C_PANEL := Color("#172323")
const C_PANEL_ALT := Color("#253433")
const C_BORDER := Color("#46574d")
const C_TEXT := Color("#f1ecd9")
const C_MUTED := Color("#aaa994")
const C_GOLD := Color("#d8aa5c")
const C_BLUE := Color("#81c7bd")
const C_RED := Color("#e37d62")
const C_GREEN := Color("#8ecd82")


## Computes the fanned hand inside the hand host. Kept static so layout tests
## can check fit and hover clearance without a running scene.
static func hand_layout(host_size: Vector2, count: int) -> Array:
	var result: Array = []
	if count <= 0 or host_size.x <= 0.0 or host_size.y <= 0.0:
		return result
	# Use the free hand width and height: cards are wider and taller, with a
	# tighter fan step and enough room for the 1.4x hover preview.
	var card_width := clampf(host_size.x * 0.21, 208.0, 290.0)
	var card_height := minf(card_width * 1.18, maxf(180.0, host_size.y - 18.0))
	var step := card_width * 0.72
	var span := card_width + step * float(maxi(count - 1, 0))
	var start_x := (host_size.x - span) * 0.5
	var middle := float(count - 1) * 0.5
	for index in range(count):
		var offset := float(index) - middle
		result.append({
			"size": Vector2(card_width, card_height),
			"pivot": Vector2(card_width * 0.5, card_height - 20.0),
			"position": Vector2(
				start_x + step * float(index),
				host_size.y - card_height - 10.0 + absf(offset) * 4.0
			),
			"rotation": deg_to_rad(offset * 4.2),
		})
	return result


## Returns the next battle speed in the F-key cycle, wrapping to the slowest.
static func next_playback_rate(current: float) -> float:
	for candidate in PlaybackSettings.RATES:
		if current < float(candidate) - 0.01:
			return float(candidate)
	return float(PlaybackSettings.RATES[0])


## Result screens use the encounter name captured before the campaign advanced.
static func result_kicker(is_campaign: bool, encounter_title: String, fallback: String) -> String:
	if not is_campaign:
		return "TRAINING BATTLE"
	var label := encounter_title if not encounter_title.is_empty() else fallback
	return label.to_upper()


## Turn an engine error code into one readable sentence for the player.
static func error_message(code: String) -> String:
	var message := code.replace("_", " ").strip_edges()
	if message.is_empty():
		return message
	message = message.left(1).to_upper() + message.substr(1)
	if not message.ends_with(".") and not message.ends_with("!") and not message.ends_with("?"):
		message += "."
	return message
