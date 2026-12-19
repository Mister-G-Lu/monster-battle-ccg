extends GutTest

## Generated card art: every card key has a valid unique SVG, the runtime
## loader caches/falls back safely, and card/unit views show the overlay.

const CardArtLibrary = preload("res://scripts/ui/card_art_library.gd")
const CardView = preload("res://scripts/ui/card_view.gd")
const UnitView = preload("res://scripts/ui/unit_view.gd")

const PLAYER_PATH := "res://data/cards_player.json"
const ENEMY_PATH := "res://data/cards_enemy.json"
const ART_DIR := "res://art/cards"


func after_each() -> void:
	CardArtLibrary.art_root = CardArtLibrary.ART_ROOT
	CardArtLibrary.clear_cache()


func _card(art_key: String, card_type := "monster") -> Dictionary:
	var card := {
		"uid": "art-1", "id": "9001", "name": "Art Test", "type": card_type,
		"cost": 2, "hp": 3, "tint": "#e06c60", "kind_list": ["war"],
		"quality": "normal", "power_list": [{"name": "melee", "value": 2}],
	}
	if not art_key.is_empty():
		card["art_key"] = art_key
	return card


func _art_keys_from(path: String) -> Dictionary:
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(path))
	assert_true(parsed is Dictionary, "card JSON parses: %s" % path)
	var keys := {}
	for card in parsed.get("cards", []):
		var key := str(card.get("art_key", ""))
		if not key.is_empty():
			keys[key] = true
	return keys


func test_every_card_key_has_a_distinct_valid_svg() -> void:
	assert_true(DirAccess.dir_exists_absolute(ART_DIR))
	var keys := _art_keys_from(PLAYER_PATH)
	var enemy_keys := _art_keys_from(ENEMY_PATH)
	for key in enemy_keys:
		keys[key] = true
	assert_gt(keys.size(), 170, "both pools expose a large set of art keys")
	var files := {}
	for file_name in DirAccess.get_files_at(ART_DIR):
		if file_name.ends_with(".svg"):
			files[file_name.get_basename()] = true
	assert_eq(files.size(), keys.size(), "one SVG per art key")
	var hashes := {}
	for key in keys:
		assert_true(files.has(key), "missing card art for key %s" % key)
		var path := "%s/%s.svg" % [ART_DIR, key]
		var svg := FileAccess.get_file_as_string(path)
		assert_true(svg.begins_with("<svg "), "SVG root for %s" % key)
		assert_true(svg.strip_edges().ends_with("</svg>"), "closed SVG for %s" % key)
		assert_false(svg.contains("<text"), "generated art has no embedded text: %s" % key)
		var image := Image.new()
		assert_eq(image.load_svg_from_string(svg, 0.25), OK, "rasterizes: %s" % key)
		assert_gt(svg.length(), 2000, "non-trivial illustration: %s" % key)
		hashes[svg.sha256_text()] = true
	assert_eq(hashes.size(), keys.size(), "every key has unique art")


func test_art_path_rejects_unsafe_or_noncanonical_keys() -> void:
	assert_eq(CardArtLibrary.art_path("short_sword"), "res://art/cards/short_sword.svg")
	assert_eq(CardArtLibrary.art_path("  red_dragon  "), "res://art/cards/red_dragon.svg")
	for bad_key in ["", "   ", "../short_sword", "a/b", "a\\b", "a:b", "Short_Sword", "short-sword", "short.sword", "short sword"]:
		assert_eq(CardArtLibrary.art_path(bad_key), "", "rejects %s" % bad_key)


func test_texture_loading_cache_and_missing_keys() -> void:
	CardArtLibrary.clear_cache()
	var texture := CardArtLibrary.texture_for("short_sword")
	assert_not_null(texture)
	assert_eq(texture.get_size(), Vector2(320, 320))
	assert_eq(CardArtLibrary.texture_for("short_sword"), texture, "cached instance")
	assert_eq(CardArtLibrary.texture_for("  short_sword "), texture, "key is trimmed")
	assert_null(CardArtLibrary.texture_for(""), "empty key has no art")
	assert_null(CardArtLibrary.texture_for("no_such_card_art_key"), "unknown key falls back")
	assert_null(CardArtLibrary.texture_for("no_such_card_art_key"), "missing key stays cached as missing")
	assert_null(CardArtLibrary.texture_for("../short_sword"), "unsafe key has no art")
	CardArtLibrary.clear_cache()
	var fresh := CardArtLibrary.texture_for("short_sword")
	assert_not_null(fresh)
	assert_ne(fresh, texture, "clear_cache drops cached textures")


func _write_temp_svg(dir_path: String, key: String, contents: String) -> void:
	var file := FileAccess.open("%s/%s.svg" % [dir_path, key], FileAccess.WRITE)
	assert_not_null(file)
	file.store_string(contents)
	file.close()


func test_broken_svg_falls_back_without_crashing() -> void:
	var dir_path := "user://card_art_test"
	DirAccess.make_dir_recursive_absolute(dir_path)
	_write_temp_svg(dir_path, "broken", "<svg xmlns=\"http://www.w3.org/2000/svg\"><not-valid")
	_write_temp_svg(dir_path, "empty", "")
	# Closed malformed SVG: Godot's rasterizer returns a 1x1 placeholder
	# instead of failing, so the size guard must reject it.
	_write_temp_svg(dir_path, "malformed", "<svg xmlns=\"http://www.w3.org/2000/svg\"><g></svg>")
	CardArtLibrary.art_root = dir_path
	CardArtLibrary.clear_cache()
	assert_null(CardArtLibrary.texture_for("broken"), "truncated SVG is rejected")
	assert_null(CardArtLibrary.texture_for("broken"), "truncated files are cached as missing")
	assert_null(CardArtLibrary.texture_for("empty"), "empty SVG is rejected")
	assert_null(CardArtLibrary.texture_for("malformed"), "placeholder raster is rejected")
	assert_null(CardArtLibrary.texture_for("malformed"), "malformed files are cached as missing")
	for key in ["broken", "empty", "malformed"]:
		DirAccess.remove_absolute("%s/%s.svg" % [dir_path, key])
	DirAccess.remove_absolute(dir_path)
	CardArtLibrary.art_root = CardArtLibrary.ART_ROOT
	CardArtLibrary.clear_cache()


func test_mount_and_show_art_overlay() -> void:
	var host := Control.new()
	add_child(host)
	var rect := CardArtLibrary.mount(host)
	assert_eq(rect.name, "CardArt")
	assert_eq(rect.get_parent(), host)
	assert_eq(rect.expand_mode, TextureRect.EXPAND_IGNORE_SIZE)
	assert_eq(rect.stretch_mode, TextureRect.STRETCH_KEEP_ASPECT_COVERED)
	assert_eq(rect.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	assert_false(rect.visible)
	assert_null(rect.texture)
	assert_false(CardArtLibrary.show_art(null, "short_sword"))
	assert_true(CardArtLibrary.show_art(rect, "short_sword"))
	assert_true(rect.visible)
	assert_not_null(rect.texture)
	assert_false(CardArtLibrary.show_art(rect, "missing_overlay_key"))
	assert_false(rect.visible)
	assert_null(rect.texture)
	remove_child(host)
	host.free()


func test_card_view_shows_art_or_keeps_procedural_fallback() -> void:
	CardArtLibrary.clear_cache()
	var view = CardView.new()
	add_child(view)
	view.configure(_card("short_sword", "equip"), 0, false, true)
	assert_not_null(view._art_texture)
	assert_eq(view._art_texture.get_parent(), view._art)
	assert_true(view._art_texture.visible)
	assert_eq(view._art_texture.texture, CardArtLibrary.texture_for("short_sword"))
	# A card without art_key keeps the procedural illustration.
	view.configure(_card(""), 0, false, true)
	assert_false(view._art_texture.visible)
	assert_null(view._art_texture.texture)
	# A missing key also falls back cleanly.
	view.configure(_card("missing_card_art"), 0, false, true)
	assert_false(view._art_texture.visible)
	# Empty hand slots hide the overlay.
	view.configure(_card("short_sword", "equip"), 0, false, true)
	view.configure({}, -1, false, false)
	assert_false(view._art_texture.visible)
	remove_child(view)
	view.free()


func test_unit_view_portrait_shows_art_or_fallback() -> void:
	CardArtLibrary.clear_cache()
	var unit = UnitView.new()
	add_child(unit)
	unit.size = Vector2(280, 106)
	unit.configure(_card("red_dragon"), "player", 0, 4, 0)
	assert_not_null(unit._portrait_art)
	assert_true(unit._portrait_art.visible)
	assert_eq(unit._portrait_art.texture, CardArtLibrary.texture_for("red_dragon"))
	assert_eq(unit._portrait_art.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	assert_eq(unit._portrait_art.stretch_mode, TextureRect.STRETCH_KEEP_ASPECT_COVERED)
	remove_child(unit)
	unit.free()
	var fallback = UnitView.new()
	add_child(fallback)
	fallback.size = Vector2(280, 106)
	fallback.configure(_card(""), "player", 0, 4, 0)
	assert_false(fallback._portrait_art.visible)
	assert_null(fallback._portrait_art.texture)
	remove_child(fallback)
	fallback.free()
