# res://ui/sound_fx.gd
class_name SoundFX
extends Node

## Zero-dependency procedural Egyptian audio & Android haptics engine
## (Hijaz / Phrygian-dominant & pentatonic harp tuning).
## Generates and caches 16-bit mono AudioStreamWAV cues in memory; safely no-ops
## in headless mode, when muted, or off-mobile for haptics.

const SAMPLE_RATE := 22050

var muted: bool = false
var music_enabled: bool = true
var haptics_enabled: bool = true
var _cache: Dictionary = {} # StringName -> AudioStreamWAV
var _players: Array[AudioStreamPlayer] = []
var _music_player: AudioStreamPlayer = null
## The music loop is slow to synthesize on phones, so it is built off the main
## thread and shared by every SoundFX for the rest of the session.
static var _ambient_stream: AudioStreamWAV = null
var _ambient_thread: Thread = null
var _next_player: int = 0

func _ready() -> void:
	for _i in range(4):
		var p := AudioStreamPlayer.new()
		p.volume_db = -8.0
		add_child(p)
		_players.append(p)
	_music_player = AudioStreamPlayer.new()
	_music_player.volume_db = -17.0
	add_child(_music_player)

func set_muted(is_muted: bool) -> void:
	muted = is_muted
	_sync_music_state()

func set_music_enabled(enabled: bool) -> void:
	music_enabled = enabled
	_sync_music_state()

func start_ambient_music() -> void:
	_sync_music_state()

func stop_ambient_music() -> void:
	if _music_player != null and _music_player.playing:
		_music_player.stop()

func _sync_music_state() -> void:
	if _music_player == null or DisplayServer.get_name() == "headless":
		return
	if muted or not music_enabled:
		if _music_player.playing:
			_music_player.stop()
		return
	if _ambient_stream == null:
		if _ambient_thread == null:
			_ambient_thread = Thread.new()
			_ambient_thread.start(_build_ambient)
		return
	if _music_player.stream != _ambient_stream:
		_music_player.stream = _ambient_stream
	if not _music_player.playing:
		_music_player.play()

func _build_ambient() -> AudioStreamWAV:
	var stream := _synth_ambient_nile_loop()
	_finish_ambient.call_deferred()
	return stream

func _finish_ambient() -> void:
	if _ambient_thread == null:
		return
	_ambient_stream = _ambient_thread.wait_to_finish()
	_ambient_thread = null
	_sync_music_state()

func _exit_tree() -> void:
	if _ambient_thread != null:
		_ambient_stream = _ambient_thread.wait_to_finish()
		_ambient_thread = null

func set_haptics_enabled(enabled: bool) -> void:
	haptics_enabled = enabled

static func haptic_profile(event_id: StringName) -> Dictionary:
	match event_id:
		&"select":
			return {"duration_ms": 10, "amplitude": 0.25}
		&"deploy":
			return {"duration_ms": 18, "amplitude": 0.40}
		&"clash":
			return {"duration_ms": 36, "amplitude": 0.65}
		&"capture":
			return {"duration_ms": 52, "amplitude": 0.80}
		&"monument":
			return {"duration_ms": 46, "amplitude": 0.65}
		&"decree":
			return {"duration_ms": 28, "amplitude": 0.45}
		&"raid":
			return {"duration_ms": 58, "amplitude": 0.78}
		&"revolt":
			return {"duration_ms": 72, "amplitude": 0.88}
		&"famine":
			return {"duration_ms": 60, "amplitude": 0.72}
		&"victory":
			return {"duration_ms": 95, "amplitude": 0.90}
		_:
			return {"duration_ms": 0, "amplitude": 0.0}

func trigger_haptic(event_id: StringName) -> void:
	if not haptics_enabled or DisplayServer.get_name() == "headless":
		return
	if not (OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")):
		return
	var prof := haptic_profile(event_id)
	var ms: int = int(prof["duration_ms"])
	if ms <= 0:
		return
	Input.vibrate_handheld(clampi(ms, 8, 250), clampf(float(prof["amplitude"]), 0.1, 1.0))

func play_select() -> void:
	_play(&"select", func() -> AudioStreamWAV: return _synth_chord([293.66], 0.08, 0.25, false))

func play_deploy() -> void:
	trigger_haptic(&"deploy")
	_play(&"deploy", func() -> AudioStreamWAV: return _synth_drum(135.0, 62.0, 0.14, 0.45))

func play_clash() -> void:
	trigger_haptic(&"clash")
	_play(&"clash", func() -> AudioStreamWAV: return _synth_drum(190.0, 52.0, 0.22, 0.55))

func play_capture() -> void:
	trigger_haptic(&"capture")
	_play(&"capture", func() -> AudioStreamWAV: return _synth_arpeggio([293.66, 369.99, 440.0, 587.33], 0.075, 0.35))

func play_monument() -> void:
	trigger_haptic(&"monument")
	_play(&"monument", func() -> AudioStreamWAV: return _synth_chord([293.66, 440.0, 587.33], 0.55, 0.32, true))

func play_decree() -> void:
	trigger_haptic(&"decree")
	_play(&"decree", func() -> AudioStreamWAV: return _synth_harp([293.66, 440.0, 466.16, 587.33], 0.095, 0.34))

func play_season() -> void:
	play_season_turn(SeasonConfig.Season.PERET)

func play_season_turn(season: SeasonConfig.Season) -> void:
	match season:
		SeasonConfig.Season.AKHET:
			# Flowing Nile flood pentatonic wave
			_play(&"season_akhet", func() -> AudioStreamWAV: return _synth_harp([440.0, 392.0, 329.63, 392.0, 523.25], 0.085, 0.30))
		SeasonConfig.Season.SHEMU:
			# Dry-season Hijaz harvest/campaign stinger
			_play(&"season_shemu", func() -> AudioStreamWAV: return _synth_harp([293.66, 311.13, 369.99, 440.0, 466.16], 0.085, 0.32))
		_:
			# Peret bright rising growth harp
			_play(&"season_peret", func() -> AudioStreamWAV: return _synth_harp([293.66, 329.63, 392.0, 440.0, 587.33], 0.085, 0.30))

func play_raid() -> void:
	trigger_haptic(&"raid")
	_play(&"raid", func() -> AudioStreamWAV: return _synth_raid_alarm())

func play_revolt() -> void:
	trigger_haptic(&"revolt")
	_play(&"revolt", func() -> AudioStreamWAV: return _synth_arpeggio([311.13, 277.18, 220.0, 174.61], 0.11, 0.36))

func play_famine() -> void:
	trigger_haptic(&"famine")
	_play(&"famine", func() -> AudioStreamWAV: return _synth_arpeggio([311.13, 293.66, 220.0], 0.14, 0.30))

func play_victory() -> void:
	trigger_haptic(&"victory")
	_play(&"victory", func() -> AudioStreamWAV: return _synth_harp([293.66, 369.99, 440.0, 466.16, 587.33, 739.99], 0.095, 0.40))

func _play(cue_id: StringName, builder: Callable) -> void:
	if muted or DisplayServer.get_name() == "headless" or _players.is_empty():
		return
	if not _cache.has(cue_id):
		_cache[cue_id] = builder.call()
	var player: AudioStreamPlayer = _players[_next_player]
	_next_player = (_next_player + 1) % _players.size()
	player.stream = _cache[cue_id]
	player.play()

static func _make_wav(samples: PackedByteArray) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = samples
	return wav

static func _encode_sample(buf: PackedByteArray, idx: int, val: float) -> void:
	var clamped: int = clampi(int(round(val * 32767.0)), -32767, 32767)
	buf[idx * 2] = clamped & 0xFF
	buf[idx * 2 + 1] = (clamped >> 8) & 0xFF

static func _synth_chord(freqs: Array, duration: float, amp: float, warm_shimmer: bool) -> AudioStreamWAV:
	var total: int = int(duration * SAMPLE_RATE)
	var buf := PackedByteArray()
	buf.resize(total * 2)
	var n_freqs: float = maxf(1.0, float(freqs.size()))
	for i in range(total):
		var t: float = float(i) / float(SAMPLE_RATE)
		var attack: float = minf(1.0, t / 0.012)
		var decay: float = exp(-t * (4.5 if warm_shimmer else 16.0))
		var env: float = attack * decay
		var s: float = 0.0
		for f in freqs:
			var freq: float = float(f)
			s += sin(TAU * freq * t) + 0.28 * sin(TAU * freq * 2.0 * t)
		_encode_sample(buf, i, (s / n_freqs) * env * amp)
	return _make_wav(buf)

static func _synth_arpeggio(freqs: Array, step_sec: float, amp: float) -> AudioStreamWAV:
	var tail_sec: float = 0.25
	var total_sec: float = float(freqs.size()) * step_sec + tail_sec
	var total: int = int(total_sec * SAMPLE_RATE)
	var buf := PackedByteArray()
	buf.resize(total * 2)
	for i in range(total):
		var t: float = float(i) / float(SAMPLE_RATE)
		var s: float = 0.0
		for n_idx in range(freqs.size()):
			var start_t: float = float(n_idx) * step_sec
			if t < start_t:
				continue
			var local_t: float = t - start_t
			var env: float = minf(1.0, local_t / 0.01) * exp(-local_t * 8.5)
			var freq: float = float(freqs[n_idx])
			s += (sin(TAU * freq * local_t) + 0.25 * sin(TAU * freq * 2.0 * local_t)) * env
		_encode_sample(buf, i, clampf(s * 0.45 * amp, -0.95, 0.95))
	return _make_wav(buf)

static func _synth_harp(freqs: Array, step_sec: float, amp: float) -> AudioStreamWAV:
	# Warm plucked Egyptian harp with gentle 2nd/3rd overtones and lingering shimmer
	var tail_sec: float = 0.42
	var total_sec: float = float(freqs.size()) * step_sec + tail_sec
	var total: int = int(total_sec * SAMPLE_RATE)
	var buf := PackedByteArray()
	buf.resize(total * 2)
	for i in range(total):
		var t: float = float(i) / float(SAMPLE_RATE)
		var s: float = 0.0
		for n_idx in range(freqs.size()):
			var start_t: float = float(n_idx) * step_sec
			if t < start_t:
				continue
			var local_t: float = t - start_t
			var env: float = minf(1.0, local_t / 0.006) * exp(-local_t * 5.2)
			var freq: float = float(freqs[n_idx])
			var vibrato: float = 1.0 + 0.003 * sin(TAU * 5.2 * local_t)
			var f_v: float = freq * vibrato
			var pluck: float = (
				sin(TAU * f_v * local_t)
				+ 0.34 * sin(TAU * f_v * 2.0 * local_t) * exp(-local_t * 3.0)
				+ 0.14 * sin(TAU * f_v * 3.0 * local_t) * exp(-local_t * 7.0)
			)
			s += pluck * env
		_encode_sample(buf, i, clampf(s * 0.42 * amp, -0.95, 0.95))
	return _make_wav(buf)

static func _synth_drum(start_hz: float, end_hz: float, duration: float, amp: float) -> AudioStreamWAV:
	var total: int = int(duration * SAMPLE_RATE)
	var buf := PackedByteArray()
	buf.resize(total * 2)
	var phase: float = 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	for i in range(total):
		var t: float = float(i) / float(SAMPLE_RATE)
		var ratio: float = clampf(t / duration, 0.0, 1.0)
		var freq: float = lerpf(start_hz, end_hz, ratio)
		phase += TAU * freq / float(SAMPLE_RATE)
		var env: float = exp(-t * 18.0)
		var noise: float = rng.randf_range(-1.0, 1.0) * exp(-t * 40.0) * 0.35
		_encode_sample(buf, i, (sin(phase) * env + noise) * amp)
	return _make_wav(buf)

static func _synth_raid_alarm() -> AudioStreamWAV:
	# Twin war-drum strikes with tense Hijaz horn overtone
	var duration: float = 0.36
	var total: int = int(duration * SAMPLE_RATE)
	var buf := PackedByteArray()
	buf.resize(total * 2)
	for i in range(total):
		var t: float = float(i) / float(SAMPLE_RATE)
		var s: float = 0.0
		for strike_t in [0.0, 0.13]:
			if t >= strike_t:
				var lt: float = t - strike_t
				var drum_f: float = lerpf(185.0, 58.0, clampf(lt / 0.14, 0.0, 1.0))
				s += sin(TAU * drum_f * lt) * exp(-lt * 16.0) * 0.55
		var horn_env: float = minf(1.0, t / 0.02) * exp(-t * 6.5)
		s += (sin(TAU * 311.13 * t) * 0.5 + sin(TAU * 466.16 * t) * 0.35) * horn_env * 0.32
		_encode_sample(buf, i, clampf(s, -0.95, 0.95))
	return _make_wav(buf)

static func _synth_ambient_nile_loop() -> AudioStreamWAV:
	# Seamless 6.4-second gentle ancient Egyptian harp phrase over a warm D-A oud drone
	var duration: float = 6.4
	var total: int = int(duration * SAMPLE_RATE)
	var buf := PackedByteArray()
	buf.resize(total * 2)
	# D-Hijaz / pentatonic arpeggio timings (time_sec, freq_hz, weight)
	var notes: Array = [
		[0.0, 293.66, 0.24],  # D4
		[0.4, 440.00, 0.18],  # A4
		[0.8, 369.99, 0.20],  # F#4
		[1.2, 311.13, 0.17],  # Eb4
		[1.6, 293.66, 0.22],  # D4
		[2.2, 440.00, 0.19],  # A4
		[2.6, 466.16, 0.16],  # Bb4
		[3.2, 587.33, 0.20],  # D5
		[3.8, 440.00, 0.18],  # A4
		[4.2, 369.99, 0.19],  # F#4
		[4.8, 311.13, 0.16],  # Eb4
		[5.2, 293.66, 0.21],  # D4
		[5.8, 220.00, 0.18],  # A3
	]
	for i in range(total):
		var t: float = float(i) / float(SAMPLE_RATE)
		# Soft looping D3 + A3 oud drone with periodic breathing LFO (exact 1 cycle over duration)
		var breath: float = 0.72 + 0.28 * sin(TAU * t / duration)
		var drone: float = (sin(TAU * 146.83 * t) * 0.11 + sin(TAU * 220.0 * t) * 0.06) * breath
		var harp: float = 0.0
		for n in notes:
			var nt: float = float(n[0])
			var lt: float = t - nt
			if lt < 0.0:
				lt += duration # wrap tail cleanly across loop boundary
			if lt < 1.35:
				var nf: float = float(n[1])
				var nw: float = float(n[2])
				var env: float = minf(1.0, lt / 0.015) * exp(-lt * 3.4)
				harp += (sin(TAU * nf * lt) + 0.30 * sin(TAU * nf * 2.0 * lt)) * env * nw
		_encode_sample(buf, i, clampf(drone + harp, -0.85, 0.85))
	var wav := _make_wav(buf)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = total
	return wav
