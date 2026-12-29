extends Node

# Lightweight procedural audio synthesizer for COURT KINGZ.
# Generates crisp in-memory AudioStreamWAV effects with zero external dependencies.

var _players: Array[AudioStreamPlayer] = []
var _streams: Dictionary = {}
var _pool_idx := 0

func _ready() -> void:
	for i in range(8):
		var ap := AudioStreamPlayer.new()
		ap.bus = "Master"
		add_child(ap)
		_players.append(ap)
	_build_streams()

func _build_streams() -> void:
	_streams["click"] = _gen_tone(640.0, 420.0, 0.055, 0.22, "sine")
	_streams["dribble"] = _gen_tone(135.0, 62.0, 0.09, 0.32, "sine")
	_streams["pass"] = _gen_noise_burst(0.08, 0.18, 0.4)
	_streams["shoot"] = _gen_tone(320.0, 480.0, 0.10, 0.20, "triangle")
	_streams["swish"] = _gen_noise_burst(0.18, 0.26, 0.8)
	_streams["rim"] = _gen_tone(240.0, 110.0, 0.14, 0.30, "square")
	_streams["buzzer"] = _gen_tone(165.0, 158.0, 0.55, 0.34, "sawtooth")
	_streams["cheer"] = _gen_noise_burst(0.65, 0.32, 0.55)
	_streams["notify"] = _gen_tone(520.0, 780.0, 0.14, 0.22, "sine")

func play(sfx_name: String, pitch_jitter: float = 0.05) -> void:
	if not _streams.has(sfx_name) or _players.is_empty():
		return
	var vol := float(GameSession.settings.get("sfx_volume", 0.8))
	if vol <= 0.01:
		return
	var ap := _players[_pool_idx]
	_pool_idx = (_pool_idx + 1) % _players.size()
	ap.stream = _streams[sfx_name]
	ap.volume_db = linear_to_db(clampf(vol * 0.75, 0.001, 1.0))
	ap.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	ap.play()

func _gen_tone(f0: float, f1: float, duration: float, amp: float, wave: String) -> AudioStreamWAV:
	var rate := 22050
	var count := int(rate * duration)
	var data := PackedByteArray()
	data.resize(count * 2)
	var phase := 0.0
	for i in range(count):
		var t := float(i) / float(maxi(1, count - 1))
		var freq := lerpf(f0, f1, t)
		var env := (1.0 - t) * (1.0 - t)
		phase += TAU * freq / float(rate)
		var s := 0.0
		match wave:
			"square":
				s = 1.0 if sin(phase) >= 0.0 else -1.0
			"triangle":
				s = 2.0 * absf(2.0 * fmod(phase / TAU, 1.0) - 1.0) - 1.0
			"sawtooth":
				s = 2.0 * fmod(phase / TAU, 1.0) - 1.0
			_:
				s = sin(phase)
		var sample := clampi(int(s * env * amp * 32767.0), -32768, 32767)
		data.encode_s16(i * 2, sample)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = data
	return wav

func _gen_noise_burst(duration: float, amp: float, brightness: float) -> AudioStreamWAV:
	var rate := 22050
	var count := int(rate * duration)
	var data := PackedByteArray()
	data.resize(count * 2)
	var prev := 0.0
	for i in range(count):
		var t := float(i) / float(maxi(1, count - 1))
		var env := sin(t * PI) * (1.0 - t * 0.4)
		var n := randf_range(-1.0, 1.0)
		prev = lerpf(prev, n, brightness)
		var sample := clampi(int(prev * env * amp * 32767.0), -32768, 32767)
		data.encode_s16(i * 2, sample)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = data
	return wav
