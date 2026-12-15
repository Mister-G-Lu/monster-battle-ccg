extends GutTest

const BattleRules = preload("res://scripts/core/battle_rules.gd")
const ContentLoader = preload("res://scripts/core/content_loader.gd")
const Fixture = preload("res://tests/support.gd")

var rules = BattleRules.new()
var cards: Dictionary
var setup: Dictionary


func before_each() -> void:
	var loaded: Dictionary = Fixture.load_fixture()
	assert_true(loaded.ok)
	cards = loaded.cards
	setup = loaded.setup
	rules = BattleRules.new()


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
	_write_file(path, JSON.stringify({"cards": [{"id": "duplicate"}, {"id": "duplicate"}]}))
	assert_false(ContentLoader.load_game_content(path, "res://data/battle_setup.json").ok)
	assert_false(
		ContentLoader.load_game_content("res://data/cards.json", "res://missing_setup.json").ok
	)
	assert_true(
		ContentLoader.load_game_content("res://data/cards.json", "res://data/battle_setup.json").ok
	)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func test_content_validation_reports_independent_card_and_encounter_errors() -> void:
	assert_eq(rules.validate_content(cards, setup).size(), 0)
	assert_true(rules.validate_content({}, setup).size() > 0)
	var bad_cards: Dictionary = cards.duplicate(true)
	bad_cards.thorn_guard.id = "wrong_key"
	bad_cards.thorn_guard.style = "laser"
	bad_cards.thorn_guard.attack = -1
	bad_cards.thorn_guard.health = 0
	var bad_setup: Dictionary = setup.duplicate(true)
	bad_setup.erase("player_deck")
	bad_setup.enemy_deck = []
	bad_setup["commander_health"] = 0
	bad_setup["max_turns"] = 0
	var errors: Array[String] = rules.validate_content(bad_cards, bad_setup)
	assert_true(errors.size() >= 7)


func test_content_validation_reports_unknown_card_and_invalid_deck_shape() -> void:
	var bad_setup: Dictionary = setup.duplicate(true)
	bad_setup.player_deck = ["not_a_card"]
	bad_setup.enemy_deck = "not-an-array"
	var errors: Array[String] = rules.validate_content(cards, bad_setup)
	assert_true(errors.size() >= 2)


func _write_file(path: String, contents: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	assert_not_null(file)
	if file != null:
		file.store_string(contents)
		file.close()
