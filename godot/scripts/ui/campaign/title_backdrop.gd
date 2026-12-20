extends Control

## Slow parallax and drifting light over the original title landscape.
const LANDSCAPE = preload("res://art/shadow_road_title.svg")
var art: TextureRect
var clock := 0.0
var drift := Vector2.ZERO
var motes: Array[Vector3] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	art = TextureRect.new()
	art.texture = LANDSCAPE
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	art.show_behind_parent = true
	add_child(art)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9182
	for i in range(64):
		motes.append(Vector3(rng.randf(), rng.randf(), rng.randf_range(0.5, 1.6)))
	_layout_art()


func _process(delta: float) -> void:
	clock += delta
	var target := Vector2.ZERO
	if size.x > 0 and size.y > 0:
		target = (get_local_mouse_position() / size - Vector2.ONE * 0.5).clamp(Vector2.ONE * -0.5, Vector2.ONE * 0.5)
	drift = drift.lerp(target, 1.0 - exp(-delta * 3.0))
	_layout_art()
	queue_redraw()


func _layout_art() -> void:
	if art == null:
		return
	art.size = size * 1.045
	art.position = size * (Vector2.ONE * -0.0225 + drift * 0.026)


func _draw() -> void:
	for m in motes:
		var x := fposmod(m.x + sin(clock * 0.21 + m.y * 19.0) * 0.018 + clock * 0.002 * m.z, 1.0)
		var y := fposmod(m.y - clock * 0.006 * m.z, 1.0)
		var brightness := 0.25 + 0.25 * sin(clock * 1.6 + m.x * 31.0)
		var p := Vector2(x, y) * size
		draw_circle(p, 4.5 * m.z, Color(0.63, 0.91, 0.65, brightness * 0.12), true, -1, true)
		draw_circle(p, 1.6 * m.z, Color(0.77, 0.97, 0.73, brightness), true, -1, true)
