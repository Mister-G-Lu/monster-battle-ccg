extends AcceptDialog

## Shared, persistent playback and display preferences for the menu and battle scene.
signal rate_changed(rate: float)
signal stats_scale_changed(scale: int)

const UIFactory = preload("res://scripts/ui/common/ui_factory.gd")
const Sfx = preload("res://scripts/ui/common/sfx.gd")
const CONFIG_PATH := "user://playback_settings.cfg"
const RATES := [0.5, 0.75, 1.0, 1.5, 2.0, 2.5]
## Animation duration multiplier at 1.0×. The old 0.5× pace is now normal so
## beginners can follow each action; higher rates shorten durations.
const DURATION_BASE := 2.0
## HP/armor stat line sizes on deployed units. 3× is the largest size that
## fits the two 180px board rows without covering captions or other units; its
## 190px panel extends 5px past each row and sits close to the hand fan.
const STATS_SCALES := [1, 2, 3]
const MAX_STATS_SCALE := 3

var _sound_toggle: CheckButton


static func load_rate() -> float:
	var config := ConfigFile.new()
	if config.load(CONFIG_PATH) != OK:
		return 1.0
	var rate := float(config.get_value("playback", "rate", 1.0))
	return rate if rate in RATES else 1.0


static func save_rate(rate: float) -> Error:
	if rate not in RATES:
		return ERR_INVALID_PARAMETER
	var config := ConfigFile.new()
	config.load(CONFIG_PATH)
	config.set_value("playback", "rate", rate)
	return config.save(CONFIG_PATH)


static func load_stats_scale() -> int:
	var config := ConfigFile.new()
	if config.load(CONFIG_PATH) != OK:
		return 1
	var scale := int(config.get_value("display", "monster_stats_scale", 1))
	return scale if scale in STATS_SCALES else 1


static func save_stats_scale(scale: int) -> Error:
	if not (scale in STATS_SCALES):
		return ERR_INVALID_PARAMETER
	var config := ConfigFile.new()
	config.load(CONFIG_PATH)
	config.set_value("display", "monster_stats_scale", scale)
	return config.save(CONFIG_PATH)


## Animation duration multiplier for a displayed UI rate.
static func speed_for_rate(rate: float) -> float:
	if rate <= 0.0:
		return DURATION_BASE
	return DURATION_BASE / rate


## Displayed UI rate for the current animation duration multiplier.
static func rate_for_speed(speed: float) -> float:
	if speed <= 0.0:
		return 1.0
	return DURATION_BASE / speed


## Open the settings dialog under parent and optionally watch rate and stats-size changes.
static func open_dialog(
	parent: Node, on_rate_changed: Callable = Callable(),
	on_stats_scale_changed: Callable = Callable()
) -> AcceptDialog:
	var dialog = load("res://scripts/ui/common/playback_settings.gd").new()
	if on_rate_changed.is_valid():
		dialog.rate_changed.connect(on_rate_changed)
	if on_stats_scale_changed.is_valid():
		dialog.stats_scale_changed.connect(on_stats_scale_changed)
	parent.add_child(dialog)
	UIFactory.popup_centered_sized(dialog, Vector2i(460, 480))
	return dialog


func _ready() -> void:
	title = "Settings"
	dialog_text = ""
	ok_button_text = "Done"
	theme = UIFactory.dark_theme()
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	add_child(column)
	var display_caption := Label.new()
	display_caption.text = "Battle display"
	column.add_child(display_caption)
	var stats_label := Label.new()
	stats_label.text = "Monster stats size"
	column.add_child(stats_label)
	var stats_options := OptionButton.new()
	stats_options.name = "StatsScaleOption"
	stats_options.custom_minimum_size.x = 320
	column.add_child(stats_options)
	var stats_scale := load_stats_scale()
	for i in range(STATS_SCALES.size()):
		var scale: int = STATS_SCALES[i]
		stats_options.add_item("%d×%s" % [scale, "  Normal" if scale == 1 else ""])
		if scale == stats_scale:
			stats_options.select(i)
	stats_options.item_selected.connect(_on_stats_scale_selected)
	var stats_note := Label.new()
	stats_note.text = "Makes HP and armor numbers on deployed monsters bigger. 3× is the largest size that fits the board."
	stats_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stats_note.custom_minimum_size.x = 360
	stats_note.add_theme_color_override("font_color", Color("#b5baa8"))
	column.add_child(stats_note)
	var caption := Label.new()
	caption.text = "Battle feel"
	column.add_child(caption)
	var label := Label.new()
	label.text = "Battle animation speed"
	column.add_child(label)
	var options := OptionButton.new()
	options.name = "RateOption"
	options.custom_minimum_size.x = 320
	column.add_child(options)
	var rate := load_rate()
	for i in range(RATES.size()):
		options.add_item("%s×%s" % [str(RATES[i]), "  Normal" if RATES[i] == 1.0 else ""])
		if RATES[i] == rate:
			options.select(i)
	options.item_selected.connect(_on_rate_selected)
	_sound_toggle = CheckButton.new()
	_sound_toggle.name = "SoundToggle"
	_sound_toggle.text = "Sound effects"
	_sound_toggle.button_pressed = Sfx.is_enabled()
	_sound_toggle.toggled.connect(_on_sound_toggled)
	column.add_child(_sound_toggle)
	var note := Label.new()
	note.text = "Slower speeds make attacks and effects easier to follow."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.custom_minimum_size.x = 360
	note.add_theme_color_override("font_color", Color("#b5baa8"))
	column.add_child(note)
	confirmed.connect(queue_free)
	canceled.connect(queue_free)
	close_requested.connect(queue_free)


func _on_stats_scale_selected(index: int) -> void:
	var scale: int = STATS_SCALES[index]
	var error := save_stats_scale(scale)
	if error != OK:
		push_warning("Could not save display settings: %s" % error_string(error))
	stats_scale_changed.emit(scale)
	Sfx.play(self, "click", -6.0)


func _on_rate_selected(index: int) -> void:
	var rate: float = RATES[index]
	var error := save_rate(rate)
	if error != OK:
		push_warning("Could not save playback settings: %s" % error_string(error))
	rate_changed.emit(rate)
	Sfx.play(self, "click", -6.0)


func _on_sound_toggled(enabled: bool) -> void:
	Sfx.set_enabled(enabled)
	if enabled:
		Sfx.play(self, "select", -4.0)
