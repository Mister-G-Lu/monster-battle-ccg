extends RefCounted

## Shared UI setup helpers for GUT suites (never preloaded by -s tools).

const Main = preload("res://scripts/main.gd")
const UnitView = preload("res://scripts/ui/battle/unit_view.gd")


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


## Stop queued playback so a test can force a result state.
static func pause_battle_playback(main) -> void:
	main.presenter.pause_playback()
