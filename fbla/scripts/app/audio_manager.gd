extends Node

# Lightweight procedural audio synthesizer for COURT KINGZ.
# Generates crisp in-memory AudioStreamWAV effects & looping menu music with zero external dependencies.

var _players: Array[AudioStreamPlayer] = []
var _streams: Dictionary = {}
var _pool_idx := 0

var _music_player: AudioStreamPlayer
var _menu_music: AudioStreamWAV
var _music_tracks: Dictionary = {}
var _current_track: String = ""

func _ready() -> void:
	for i in range(8):
		var ap := AudioStreamPlayer.new()
		ap.bus = "Master"
		add_child(ap)
		_players.append(ap)

	_music_player = AudioStreamPlayer.new()
	_music_player.bus = "Master"
	add_child(_music_player)

	_build_streams()
	_music_tracks["Arena Hype"] = _gen_menu_music(105.0, [73.42, 73.42, 87.31, 98.00, 73.42, 73.42, 110.00, 98.00], [293.66, 349.23, 440.00, 523.25, 440.00, 349.23, 392.00, 440.00], "arp")
	_music_tracks["Chill Lo-Fi"] = _gen_menu_music(80.0, [65.41, 65.41, 73.42, 82.41, 65.41, 65.41, 87.31, 73.42], [261.63, 329.63, 392.00, 493.88, 392.00, 329.63, 349.23, 392.00], "lofi")
	_music_tracks["Championship Rock"] = _gen_menu_music(126.0, [82.41, 82.41, 98.00, 110.00, 82.41, 82.41, 123.47, 110.00], [329.63, 392.00, 493.88, 659.25, 493.88, 392.00, 440.00, 493.88], "rock")
	_current_track = String(GameSession.settings.get("music_track", "Arena Hype"))
	_menu_music = _music_tracks.get(_current_track, _music_tracks["Arena Hype"])
	if GameSession.has_signal("settings_changed"):
		GameSession.settings_changed.connect(_on_settings_changed)
	_update_music_volume()

func _build_streams() -> void:
	_streams["click"] = _gen_tone(640.0, 420.0, 0.055, 0.22, "sine")
	_streams["dribble"] = _gen_tone(135.0, 62.0, 0.09, 0.34, "sine")
	_streams["pass"] = _gen_noise_burst(0.08, 0.20, 0.4)
	_streams["shoot"] = _gen_tone(320.0, 480.0, 0.10, 0.22, "triangle")
	_streams["swish"] = _gen_noise_burst(0.18, 0.26, 0.8)
	_streams["rim"] = _gen_tone(240.0, 110.0, 0.14, 0.32, "square")
	_streams["buzzer"] = _gen_tone(165.0, 158.0, 0.55, 0.36, "sawtooth")
	_streams["cheer"] = _gen_crowd_cheer()
	_streams["notify"] = _gen_tone(520.0, 780.0, 0.14, 0.24, "sine")

func play(sfx_name: String, pitch_jitter: float = 0.05) -> void:
	if not _streams.has(sfx_name) or _players.is_empty():
		return
	var vol := float(GameSession.settings.get("sfx_volume", 0.8))
	if vol <= 0.01:
		return
	var ap: AudioStreamPlayer = _players[_pool_idx]
	_pool_idx = (_pool_idx + 1) % _players.size()
	ap.stream = _streams[sfx_name]
	var gain := 0.98 if sfx_name == "cheer" else 0.75
	ap.volume_db = linear_to_db(clampf(vol * gain, 0.001, 1.0))
	ap.pitch_scale = 1.0 + randf_range(-pitch_jitter, pitch_jitter)
	ap.play()

func play_menu_music() -> void:
	if _music_player == null or _menu_music == null:
		return
	_update_music_volume()
	if not _music_player.playing:
		_music_player.stream = _menu_music
		_music_player.play()

func stop_music() -> void:
	if _music_player != null and _music_player.playing:
		_music_player.stop()

func _on_settings_changed() -> void:
	_update_music_volume()
	var desired := String(GameSession.settings.get("music_track", "Arena Hype"))
	if desired != _current_track and _music_tracks.has(desired):
		_current_track = desired
		_menu_music = _music_tracks[desired]
		if _music_player != null and _music_player.playing:
			_music_player.stream = _menu_music
			_music_player.play()

func _update_music_volume() -> void:
	if _music_player == null:
		return
	var mvol := float(GameSession.settings.get("music_volume", 0.6))
	if mvol <= 0.01:
		_music_player.volume_db = -80.0
	else:
		_music_player.volume_db = linear_to_db(clampf(mvol * 0.42, 0.001, 1.0))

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

func _gen_crowd_cheer() -> AudioStreamWAV:
	var rate := 22050
	var duration := 1.15
	var count := int(rate * duration)
	var data := PackedByteArray()
	data.resize(count * 2)
	var low_noise := 0.0
	var mid_noise := 0.0
	for i in range(count):
		var t := float(i) / float(maxi(1, count - 1))
		# Fast swell up, sustained stadium roar, smooth tail
		var env := minf(1.0, t * 8.0) * pow(1.0 - t, 0.75)
		var raw := randf_range(-1.0, 1.0)
		low_noise = lerpf(low_noise, raw, 0.16)
		mid_noise = lerpf(mid_noise, raw, 0.45)
		# Stadium crowd body + celebratory arena horn chord (C5 + G5)
		var time_s := float(i) / float(rate)
		var horn := (sin(TAU * 523.25 * time_s) * 0.14 + sin(TAU * 783.99 * time_s) * 0.10) * maxf(0.0, 1.0 - t * 2.2)
		var mix := (low_noise * 0.65 + mid_noise * 0.45 + horn) * env * 0.82
		var sample := clampi(int(mix * 32767.0), -32768, 32767)
		data.encode_s16(i * 2, sample)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = data
	return wav

func _gen_menu_music(bpm: float = 105.0, bass_notes: Array = [73.42, 73.42, 87.31, 98.00, 73.42, 73.42, 110.00, 98.00], arp_notes: Array = [293.66, 349.23, 440.00, 523.25, 440.00, 349.23, 392.00, 440.00], style: String = "arp") -> AudioStreamWAV:
	var rate := 22050
	var beat_sec := 60.0 / bpm
	var total_beats := 16.0
	var duration := beat_sec * total_beats
	var count := int(rate * duration)
	var data := PackedByteArray()
	data.resize(count * 2)

	var bass_phase := 0.0
	var arp_phase := 0.0
	var hat_prev := 0.0

	for i in range(count):
		var time_s := float(i) / float(rate)
		var beat_pos := time_s / beat_sec
		var beat_frac := fmod(beat_pos, 1.0)
		var step_8th := int(floor(beat_pos * 2.0)) % 8
		var bar_beat := int(floor(beat_pos)) % 4

		# Kick on beats 0 and 2 (+ syncopation)
		var kick := 0.0
		if bar_beat == 0 or bar_beat == 2 or (bar_beat == 1 and beat_frac > 0.5):
			var kt := beat_frac if (bar_beat == 0 or bar_beat == 2) else (beat_frac - 0.5)
			if kt >= 0.0 and kt < 0.22:
				var kf := lerpf(125.0, 44.0, kt / 0.22)
				kick = sin(TAU * kf * kt) * (1.0 - kt / 0.22) * 0.48

		# Crisp snare/clap on beats 1 and 3
		var snare := 0.0
		if (bar_beat == 1 or bar_beat == 3) and beat_frac < 0.16:
			var sn_env := pow(1.0 - beat_frac / 0.16, 2.0)
			snare = randf_range(-1.0, 1.0) * sn_env * 0.24

		# Subtle 8th-note hi-hat
		var hat_frac := fmod(beat_pos * 2.0, 1.0)
		hat_prev = lerpf(hat_prev, randf_range(-1.0, 1.0), 0.75)
		var hat := hat_prev * pow(maxf(0.0, 1.0 - hat_frac * 5.0), 2.0) * 0.10

		# Warm 808 bassline
		var bf: float = bass_notes[int(floor(beat_pos / 2.0)) % bass_notes.size()]
		bass_phase += TAU * bf / float(rate)
		var bass := (sin(bass_phase) * 0.75 + sin(bass_phase * 2.0) * 0.20) * 0.28

		# Broadcast synth / lofi / rock lead
		var af: float = float(arp_notes[step_8th])
		arp_phase += TAU * af / float(rate)
		var arp_env := pow(maxf(0.0, 1.0 - hat_frac * 1.1), 1.4)
		var arp := 0.0
		if style == "lofi":
			arp = sin(arp_phase) * 0.14 * (0.6 + 0.4 * arp_env)
		elif style == "rock":
			var sq := 1.0 if sin(arp_phase) >= 0.0 else -1.0
			arp = (sq * 0.08 + sin(arp_phase * 0.5) * 0.09) * arp_env
		else:
			arp = (2.0 * absf(2.0 * fmod(arp_phase / TAU, 1.0) - 1.0) - 1.0) * arp_env * 0.13

		var mix := clampf(kick + snare + hat + bass + arp, -0.95, 0.95)
		data.encode_s16(i * 2, clampi(int(mix * 32767.0), -32768, 32767))

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = count
	wav.data = data
	return wav
