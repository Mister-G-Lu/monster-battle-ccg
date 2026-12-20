extends GutTest

## GUT base for suites that need loaded starter content in cards/setup.

const Fixture = preload("res://tests/support/support.gd")

var cards: Dictionary
var setup: Dictionary


func before_each() -> void:
	var loaded: Dictionary = Fixture.load_fixture()
	assert_true(loaded.ok, "starter content should load")
	cards = loaded.cards
	setup = loaded.setup
