extends RefCounted

## Shared UI setup helpers for GUT suites (never preloaded by -s tools).

const Main = preload("res://scripts/main.gd")
const UnitView = preload("res://scripts/ui/battle/unit_view.gd")
const CardView = preload("res://scripts/ui/cards/card_view.gd")


## Add a player War unit panel with the standard test size and configure it.
static func add_unit(parent: Node, card: Dictionary) -> UnitView:
	var unit := UnitView.new()
	parent.add_child(unit)
	unit.size = Vector2(280, 106)
	unit.configure(card, "player", 0, 4, 0)
	return unit


## Start a seeded training battle for headless UI tests.
static func open_training_battle(owner: Node) -> Node:
	seed(12345)
	CampaignSession.battle_active = false
	var main = Main.new()
	owner.add_child(main)
	await main.get_tree().process_frame
	await main.get_tree().process_frame
	return main


## Open a training battle at the standard 1600x900 test size with playback paused.
static func open_framed_training_battle(owner: Node, size := Vector2(1600, 900), settle_frames := 2) -> Node:
	var main = await open_training_battle(owner)
	main.position = Vector2.ZERO
	main.size = size
	pause_battle_playback(main)
	for _i in range(settle_frames):
		await main.get_tree().process_frame
	return main


## Stop queued playback so a test can force a result state.
static func pause_battle_playback(main) -> void:
	main.presenter.pause_playback()


## Collect every CardView in a subtree into out (also returned).
static func find_card_views(node: Node, out: Array = []) -> Array:
	if node is CardView:
		out.append(node)
	for child in node.get_children():
		find_card_views(child, out)
	return out


## Find the first CardView in a subtree whose card id matches.
static func find_card_view_by_id(node: Node, card_id: String) -> CardView:
	if node is CardView and str((node as CardView)._data.get("id", "")) == card_id:
		return node
	for child in node.get_children():
		var found := find_card_view_by_id(child, card_id)
		if found != null:
			return found
	return null


## WCAG relative luminance of a colour, used to check text contrast in tests.
static func luminance(color: Color) -> float:
	var linear: Array[float] = []
	for channel in [color.r, color.g, color.b]:
		linear.append(float(channel) / 12.92 if float(channel) <= 0.03928 else pow((float(channel) + 0.055) / 1.055, 2.4))
	return 0.2126 * linear[0] + 0.7152 * linear[1] + 0.0722 * linear[2]


static func contrast_ratio(first: Color, second: Color) -> float:
	var a := luminance(first)
	var b := luminance(second)
	return (maxf(a, b) + 0.05) / (minf(a, b) + 0.05)
