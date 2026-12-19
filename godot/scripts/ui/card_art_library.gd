extends RefCounted

## Runtime loader for the generated SVG card illustrations in art/cards/.
## SVGs are rasterized on first use (not through the editor importer), so a
## fresh checkout shows the art without an import step. Missing, unsafe, broken,
## or placeholder-sized keys return null and callers keep the procedural art.

const ART_ROOT := "res://art/cards"
const ART_EXT := ".svg"

## Overridable in tests so a broken file can be tried under user://.
static var art_root := ART_ROOT
static var _cache: Dictionary = {}
static var _missing: Dictionary = {}


static func art_path(art_key: String) -> String:
	var key := art_key.strip_edges()
	if key.is_empty() or not _is_safe_key(key):
		return ""
	return "%s/%s%s" % [art_root, key, ART_EXT]


static func _is_safe_key(key: String) -> bool:
	for index in key.length():
		var code := key.unicode_at(index)
		var lower := code >= 97 and code <= 122
		var digit := code >= 48 and code <= 57
		if not lower and not digit and code != 95:
			return false
	return true


## Guard before the rasterizer: rejects empty, truncated, and structurally
## malformed SVGs that Godot's lenient XML/SVG loaders would otherwise accept.
static func _looks_like_svg(svg: String) -> bool:
	var trimmed := svg.strip_edges()
	if not trimmed.begins_with("<svg") or not trimmed.ends_with("</svg>"):
		return false
	var parser := XMLParser.new()
	if parser.open_buffer(trimmed.to_utf8_buffer()) != OK:
		return false
	var stack: Array[String] = []
	var saw_root := false
	while parser.read() == OK:
		match parser.get_node_type():
			XMLParser.NODE_ELEMENT:
				var tag_name := parser.get_node_name()
				if stack.is_empty():
					if saw_root or tag_name != "svg":
						return false
					saw_root = true
				if not parser.is_empty():
					stack.append(tag_name)
			XMLParser.NODE_ELEMENT_END:
				var close_name := parser.get_node_name()
				if stack.is_empty() or stack.back() != close_name:
					return false
				stack.pop_back()
	return saw_root and stack.is_empty()

## Returns the cached texture for an art key, or null when no usable SVG exists.
static func texture_for(art_key: String) -> Texture2D:
	var key := art_key.strip_edges()
	if _cache.has(key):
		return _cache[key]
	if key.is_empty() or _missing.has(key):
		return null
	var path := art_path(key)
	if path.is_empty() or not FileAccess.file_exists(path):
		_missing[key] = true
		return null
	var svg := FileAccess.get_file_as_string(path)
	if not _looks_like_svg(svg):
		_missing[key] = true
		return null
	var image := Image.new()
	# Closed but malformed SVGs can rasterize to a tiny placeholder instead of
	# failing, so require a real illustration size before accepting the texture.
	if image.load_svg_from_string(svg, 1.0) != OK or image.get_width() < 32 or image.get_height() < 32:
		_missing[key] = true
		return null
	var texture := ImageTexture.create_from_image(image)
	_cache[key] = texture
	return texture


## Add a hidden, non-interactive overlay that fills the parent illustration.
static func mount(parent: Control) -> TextureRect:
	var rect := TextureRect.new()
	rect.name = "CardArt"
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.visible = false
	parent.add_child(rect)
	return rect


## Show the art for an art_key, or hide the overlay when it is unavailable.
static func show_art(rect: TextureRect, art_key: String) -> bool:
	if rect == null:
		return false
	var texture := texture_for(art_key)
	rect.texture = texture
	rect.visible = texture != null
	return texture != null


static func clear_cache() -> void:
	_cache.clear()
	_missing.clear()
