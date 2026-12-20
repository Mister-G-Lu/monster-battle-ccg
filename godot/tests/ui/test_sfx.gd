extends GutTest

## Procedural sound effects: every named sound builds a valid WAV, playback is
## safe headless, and the on/off preference persists.

const Sfx = preload("res://scripts/ui/common/sfx.gd")
const CONFIG_PATH := "user://playback_settings.cfg"


func test_every_named_sound_builds_valid_wav_streams() -> void:
	assert_gte(Sfx.SOUND_NAMES.size(), 10)
	for sound in Sfx.SOUND_NAMES:
		var wave: AudioStreamWAV = Sfx.stream(sound)
		assert_not_null(wave, "missing stream for %s" % sound)
		if wave == null:
			continue
		assert_eq(wave.format, AudioStreamWAV.FORMAT_16_BITS)
		assert_eq(wave.mix_rate, Sfx.MIX_RATE)
		assert_false(wave.stereo)
		assert_gt(wave.data.size(), 200)
		assert_eq(wave.data.size() % 2, 0)
		# Streams are cached, not rebuilt on each play.
		assert_same(Sfx.stream(sound), wave)


func test_unknown_sound_and_bad_parents_are_safe() -> void:
	assert_null(Sfx.stream("definitely_not_a_sound"))
	Sfx.play(null, "click")
	Sfx.play(self, "definitely_not_a_sound")
	assert_eq(_player_count(), 0)


func test_play_adds_audio_player_when_enabled() -> void:
	var previous := Sfx.is_enabled()
	Sfx.set_enabled(true)
	Sfx.play(self, "click", -6.0, 1.2)
	assert_eq(_player_count(), 1)
	var player: AudioStreamPlayer = null
	for child in get_children():
		if child is AudioStreamPlayer:
			player = child
	assert_not_null(player)
	if player != null:
		assert_not_null(player.stream)
		assert_almost_eq(player.volume_db, -6.0, 0.01)
		assert_almost_eq(player.pitch_scale, 1.2, 0.01)
		remove_child(player)
		player.free()
	Sfx.set_enabled(previous)


func test_enabled_toggle_persists_to_disk() -> void:
	# Keep the player's real settings file intact.
	var had_file := FileAccess.file_exists(CONFIG_PATH)
	var backup := FileAccess.get_file_as_string(CONFIG_PATH) if had_file else ""
	var previous := Sfx.is_enabled()
	Sfx.set_enabled(not previous)
	assert_eq(Sfx.is_enabled(), not previous)
	Sfx._config_loaded = false
	assert_eq(Sfx.is_enabled(), not previous)
	Sfx.set_enabled(previous)
	Sfx._config_loaded = false
	assert_eq(Sfx.is_enabled(), previous)
	if had_file:
		var file := FileAccess.open(CONFIG_PATH, FileAccess.WRITE)
		file.store_string(backup)
		file.close()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(CONFIG_PATH))
	Sfx._config_loaded = false
	Sfx.is_enabled()


func _player_count() -> int:
	var count := 0
	for child in get_children():
		if child is AudioStreamPlayer:
			count += 1
	return count
