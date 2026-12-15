extends RefCounted

const ContentLoader = preload("res://scripts/core/content_loader.gd")


static func load_fixture() -> Dictionary:
	return ContentLoader.load_game_content("res://data/cards.json", "res://data/battle_setup.json")
