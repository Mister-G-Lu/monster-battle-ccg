extends RefCounted

## Procedural sound effects. Every stream is synthesized once at runtime, so
## the project stays asset-free. AudioStreamWAV, 16-bit mono, 22.05 kHz.

const MIX_RATE := 22050
const CONFIG_PATH := "user://playback_settings.cfg"
const SOUND_NAMES := [
	"click", "select", "deploy", "equip", "spell", "melee", "ranged", "magic",
	"hit", "death", "heal", "status", "turn", "victory", "defeat", "crystal", "error",
]

static var _config_loaded := false
static var _enabled := true
static var _cache: Dictionary = {}


static func is_enabled() -> bool:
	if not _config_loaded:
		_config_loaded = true
		var config := ConfigFile.new()
		if config.load(CONFIG_PATH) == OK:
			_enabled = bool(config.get_value("audio", "enabled", true))
	return _enabled


static func set_enabled(value: bool) -> void:
	_enabled = value
	_config_loaded = true
	var config := ConfigFile.new()
	config.load(CONFIG_PATH)
	config.set_value("audio", "enabled", value)
	config.save(CONFIG_PATH)


static func stream(sound: String) -> AudioStreamWAV:
	if not _cache.has(sound):
		_cache[sound] = _build(sound)
	return _cache[sound]


static func play(parent: Node, sound: String, volume_db := 0.0, pitch := 1.0) -> void:
	if parent == null or not is_instance_valid(parent) or not parent.is_inside_tree():
		return
	if not is_enabled():
		return
	var wave := stream(sound)
	if wave == null:
		return
	var player := AudioStreamPlayer.new()
	player.stream = wave
	player.volume_db = volume_db
	player.pitch_scale = maxf(0.25, pitch)
	parent.add_child(player)
	player.finished.connect(player.queue_free)
	player.play()


static func _build(sound: String) -> AudioStreamWAV:
	var buffer := PackedFloat32Array()
	match sound:
		"click":
			buffer = _add_tone(buffer, 0.05, 960.0, 720.0, "sine", 60.0, 0.30)
		"select":
			buffer = _add_tone(buffer, 0.08, 480.0, 760.0, "triangle", 34.0, 0.28)
		"crystal":
			buffer = _add_tone(buffer, 0.09, 1320.0, 1320.0, "sine", 42.0, 0.24)
			buffer = _add_tone(buffer, 0.07, 1760.0, 1760.0, "sine", 52.0, 0.12, 0.012)
		"deploy":
			buffer = _add_tone(buffer, 0.16, 190.0, 72.0, "sine", 20.0, 0.46)
			buffer = _add_noise(buffer, 0.11, 0.16, 32.0, 3)
		"equip":
			buffer = _add_tone(buffer, 0.13, 1240.0, 1180.0, "triangle", 27.0, 0.22)
			buffer = _add_tone(buffer, 0.10, 1860.0, 1860.0, "sine", 40.0, 0.12, 0.010)
		"spell":
			buffer = _add_tone(buffer, 0.20, 420.0, 980.0, "sine", 13.0, 0.24)
			buffer = _add_tone(buffer, 0.16, 840.0, 1960.0, "sine", 17.0, 0.10, 0.020)
		"melee":
			buffer = _add_tone(buffer, 0.11, 150.0, 55.0, "sine", 26.0, 0.55)
			buffer = _add_noise(buffer, 0.06, 0.22, 52.0, 11)
		"ranged":
			buffer = _add_tone(buffer, 0.10, 760.0, 280.0, "triangle", 28.0, 0.32)
			buffer = _add_noise(buffer, 0.035, 0.18, 85.0, 17)
		"magic":
			buffer = _add_tone(buffer, 0.19, 660.0, 660.0, "sine", 17.0, 0.24)
			buffer = _add_tone(buffer, 0.15, 990.0, 990.0, "sine", 21.0, 0.12, 0.012)
		"hit":
			buffer = _add_noise(buffer, 0.055, 0.26, 58.0, 23)
			buffer = _add_tone(buffer, 0.09, 130.0, 62.0, "sine", 34.0, 0.42)
		"death":
			buffer = _add_tone(buffer, 0.26, 240.0, 85.0, "triangle", 12.0, 0.36)
			buffer = _add_noise(buffer, 0.16, 0.16, 15.0, 29)
		"heal":
			buffer = _add_tone(buffer, 0.17, 520.0, 780.0, "sine", 16.0, 0.24)
			buffer = _add_tone(buffer, 0.15, 780.0, 1040.0, "sine", 18.0, 0.12, 0.055)
		"status":
			buffer = _add_tone(buffer, 0.13, 420.0, 250.0, "triangle", 24.0, 0.24)
		"turn":
			buffer = _add_tone(buffer, 0.24, 196.0, 196.0, "triangle", 10.0, 0.24)
			buffer = _add_tone(buffer, 0.20, 294.0, 294.0, "sine", 12.0, 0.10, 0.02)
		"victory":
			buffer = _add_tone(buffer, 0.18, 523.25, 523.25, "sine", 10.0, 0.26)
			buffer = _add_tone(buffer, 0.18, 659.25, 659.25, "sine", 10.0, 0.24, 0.10)
			buffer = _add_tone(buffer, 0.18, 783.99, 783.99, "sine", 10.0, 0.24, 0.20)
			buffer = _add_tone(buffer, 0.30, 1046.5, 1046.5, "sine", 8.0, 0.24, 0.32)
		"defeat":
			buffer = _add_tone(buffer, 0.22, 329.63, 329.63, "triangle", 9.0, 0.26)
			buffer = _add_tone(buffer, 0.22, 261.63, 261.63, "triangle", 9.0, 0.24, 0.14)
			buffer = _add_tone(buffer, 0.34, 196.0, 180.0, "triangle", 7.0, 0.24, 0.28)
		"error":
			buffer = _add_tone(buffer, 0.13, 185.0, 140.0, "triangle", 18.0, 0.28)
		_:
			return null
	if buffer.is_empty():
		return null
	return _to_wav(buffer)


static func _add_tone(
	buffer: PackedFloat32Array,
	duration: float,
	f0: float,
	f1: float,
	wave: String,
	decay: float,
	gain: float,
	delay: float = 0.0
) -> PackedFloat32Array:
	var start := int(delay * MIX_RATE)
	var frames := int(duration * MIX_RATE)
	if buffer.size() < start + frames:
		buffer.resize(start + frames)
	var phase := 0.0
	for i in range(frames):
		var t := float(i) / MIX_RATE
		var progress := float(i) / maxf(1.0, float(frames - 1))
		var freq := lerpf(f0, f1, progress)
		phase += TAU * freq / MIX_RATE
		var sample := sin(phase)
		if wave == "triangle":
			sample = asin(sin(phase)) * 2.0 / PI
		var attack := minf(1.0, t / 0.004)
		buffer[start + i] += sample * attack * exp(-decay * t) * gain
	return buffer


static func _add_noise(
	buffer: PackedFloat32Array,
	duration: float,
	gain: float,
	decay: float,
	seed_value: int
) -> PackedFloat32Array:
	var frames := int(duration * MIX_RATE)
	if buffer.size() < frames:
		buffer.resize(frames)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var previous := 0.0
	for i in range(frames):
		var t := float(i) / MIX_RATE
		var white := rng.randf_range(-1.0, 1.0)
		previous = previous * 0.55 + white * 0.45
		var attack := minf(1.0, t / 0.003)
		buffer[i] += previous * attack * exp(-decay * t) * gain
	return buffer


static func _to_wav(buffer: PackedFloat32Array) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(buffer.size() * 2)
	for i in range(buffer.size()):
		bytes.encode_s16(i * 2, int(clampf(buffer[i], -1.0, 1.0) * 32000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.stereo = false
	wav.data = bytes
	return wav
