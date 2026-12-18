extends AcceptDialog

## Shared, persistent playback preferences for the menu and battle scene.
signal rate_changed(rate: float)

const CONFIG_PATH := "user://playback_settings.cfg"
const RATES := [0.5, 0.75, 1.0, 1.5, 2.0, 2.5]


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


func _ready() -> void:
	title = "Settings"
	dialog_text = ""
	ok_button_text = "Done"
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	add_child(column)
	var label := Label.new()
	label.text = "Battle animation speed"
	column.add_child(label)
	var options := OptionButton.new()
	options.custom_minimum_size.x = 300
	column.add_child(options)
	var rate := load_rate()
	for i in range(RATES.size()):
		options.add_item("%s×%s" % [str(RATES[i]), "  Normal" if RATES[i] == 1.0 else ""])
		if RATES[i] == rate:
			options.select(i)
	options.item_selected.connect(_on_rate_selected)
	var note := Label.new()
	note.text = "Slower speeds make attacks and effects easier to follow."
	column.add_child(note)
	confirmed.connect(queue_free)
	canceled.connect(queue_free)
	close_requested.connect(queue_free)


func _on_rate_selected(index: int) -> void:
	var rate: float = RATES[index]
	var error := save_rate(rate)
	if error != OK:
		push_warning("Could not save playback settings: %s" % error_string(error))
	rate_changed.emit(rate)
