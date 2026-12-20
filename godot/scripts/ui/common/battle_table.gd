extends Control

## Shared illustrated forest-clearing backdrop with living light.
## Used by the battle scene and as the campaign menu background.
##
## The clearing itself is painted once by tools/art/generate_battle_art.py into
## art/forest_arena.svg (layered pines, framing trees, grass, flowers and the
## moonlit path). This control shows that image and draws only the animated
## atmosphere on top: drifting god-rays and fireflies.
##
## The SVG is rasterized on first use instead of through the editor importer,
## so the battle screen works straight from a fresh checkout.

const ART_PATH := "res://art/forest_arena.svg"

static var _cached_art: Texture2D

var _clock := 0.0
var _art: TextureRect = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art = TextureRect.new()
	_art.name = "Art"
	_art.texture = _art_texture()
	_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_art.show_behind_parent = true
	_art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_art)
	set_process(true)


static func _art_texture() -> Texture2D:
	if _cached_art != null:
		return _cached_art
	var svg := FileAccess.get_file_as_string(ART_PATH)
	if svg.is_empty():
		return null
	var image := Image.new()
	if image.load_svg_from_string(svg, 1.0) != OK:
		return null
	_cached_art = ImageTexture.create_from_image(image)
	return _cached_art


func _process(delta: float) -> void:
	_clock += delta
	queue_redraw()


# dup-ok: standard Control resize repaint hook
func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()


func _draw() -> void:
	if size.x <= 0.0 or size.y <= 0.0:
		return
	_draw_light_shafts(size.x, size.y)
	_draw_fireflies(size.x, size.y)


func _draw_light_shafts(w: float, h: float) -> void:
	# Warm god-rays spilling from the opening above the glade.
	for i in range(5):
		var x := w * (0.335 + float(i) * 0.085)
		var drift := sin(_clock * 0.16 + float(i) * 1.3) * w * 0.008
		var width := w * (0.022 if i % 2 == 0 else 0.036)
		var sway := sin(_clock * 0.11 + float(i)) * w * 0.02
		var shaft := PackedVector2Array([
			Vector2(x + drift, h * 0.30), Vector2(x + width + drift, h * 0.30),
			Vector2(x + width * 2.6 + sway, h * 0.78), Vector2(x - width * 0.9 + sway, h * 0.78),
		])
		var alpha := 0.026 + 0.008 * sin(_clock * 0.5 + float(i))
		draw_colored_polygon(shaft, Color(0.95, 0.83, 0.52, alpha))
	for i in range(3):
		var x := w * (0.40 + float(i) * 0.1)
		var drift := sin(_clock * 0.12 + float(i) * 2.1) * w * 0.012
		var thin := PackedVector2Array([
			Vector2(x + drift, h * 0.34), Vector2(x + w * 0.012 + drift, h * 0.34),
			Vector2(x + w * 0.045 + drift, h * 0.66), Vector2(x - w * 0.004 + drift, h * 0.66),
		])
		draw_colored_polygon(thin, Color(1.0, 0.9, 0.62, 0.02))


func _draw_fireflies(w: float, h: float) -> void:
	for i in range(14):
		var phase := _clock * (0.26 + 0.03 * float(i % 5)) + float(i) * 1.7
		var x := w * (0.08 + 0.068 * float((i * 7) % 13)) + sin(phase) * w * 0.012
		var y := h * (0.34 + 0.038 * float((i * 5) % 13)) + cos(phase * 0.8) * h * 0.024
		var pulse := 0.5 + 0.5 * sin(phase * 1.5)
		draw_circle(Vector2(x, y), 7.0, Color(0.98, 0.82, 0.48, 0.05 + pulse * 0.07))
		draw_circle(Vector2(x, y), 2.6, Color(1.0, 0.9, 0.6, 0.12 + pulse * 0.16))
		draw_circle(Vector2(x, y), 1.25, Color(1.0, 0.95, 0.72, 0.4 + pulse * 0.55))
