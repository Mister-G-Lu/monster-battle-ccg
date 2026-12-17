extends GutTest

## Content loader + encounter validation coverage.

const BattleEngine = preload("res://scripts/core/battle_engine.gd")
const ContentLoader = preload("res://scripts/core/content_loader.gd")
const Fixture = preload("res://tests/support.gd")

var cards: Dictionary
var setup: Dictionary


func before_each() -> void:
	var loaded: Dictionary = Fixture.load_fixture()
	assert_true(loaded.ok)
	cards = loaded.cards
	setup = loaded.setup


func test_content_loader_rejects_bad_files_shapes_and_ids() -> void:
	assert_false(ContentLoader.read_json("res://missing_test_file.json").ok)
	var path := "user://coverage_bad_json.json"
	_write_file(path, "not-json")
	assert_false(ContentLoader.read_json(path).ok)
	_write_file(path, "12")
	assert_false(ContentLoader.read_json(path).ok)
	_write_file(path, JSON.stringify({"cards": "not-an-array"}))
	assert_false(ContentLoader.load_game_content(path, "res://data/battle_setup.json").ok)
	_write_file(path, JSON.stringify({"cards": [false]}))
	assert_false(ContentLoader.load_game_content(path, "res://data/battle_setup.json").ok)
	_write_file(path, JSON.stringify({"cards": [{"id": ""}]}))
	assert_false(ContentLoader.load_game_content(path, "res://data/battle_setup.json").ok)
	_write_file(
		path, JSON.stringify({"cards": [{"id": "duplicate"}, {"id": "duplicate"}]})
	)
	assert_false(ContentLoader.load_game_content(path, "res://data/battle_setup.json").ok)
	assert_false(
		ContentLoader.load_game_content("res://data/cards.json", "res://missing_setup.json").ok
	)
	assert_true(
		ContentLoader.load_game_content("res://data/cards.json", "res://data/battle_setup.json").ok
	)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func test_deck_wipeout_encounter_wiring() -> void:
	# The committed encounter must be deck-wipeout shaped: both decks filled
	# with the right card types and a positive round cap.
	assert_eq(str(setup.get("win_condition", "")), "deck_wipeout")
	assert_true(int(setup.get("max_rounds", 0)) > 0)
	for side in ["player_deck", "enemy_deck"]:
		var deck: Dictionary = setup[side]
		assert_true((deck["monsters"] as Array).size() >= 4, "%s needs monsters" % side)
		for card_id in deck["monsters"]:
			assert_eq(str(cards[str(card_id)].type), "monster")
		for card_id in deck["items"]:
			assert_true(str(cards[str(card_id)].type) != "monster")


func test_scripted_encounter_power_is_declared() -> void:
	var power: Dictionary = setup.get("enemy_power", {})
	assert_false(power.is_empty())
	assert_eq(str(power.get("id", "")), "muster")


func test_card_pool_contains_tokens_and_real_csv_cards() -> void:
	assert_true(cards.has("110011"))  # Triglodite from the CSV export
	assert_true(cards.has("tok_whelp"))
	var triglodite: Dictionary = cards["110011"]
	assert_eq(str(triglodite.type), "monster")
	assert_true((triglodite.power_list as Array).size() >= 1)


func _write_file(path: String, content: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(content)
	file.close()
