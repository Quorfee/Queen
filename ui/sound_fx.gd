# res://ui/sound_fx.gd
class_name SoundFX
extends Node

## Zero-dependency procedural Egyptian audio engine (Hijaz / Phrygian-dominant tuning).
## Generates and caches 16-bit mono AudioStreamWAV cues in memory; safely no-ops
## in headless mode or when muted.

const SAMPLE_RATE := 22050

var muted: bool = false
var _cache: Dictionary = {} # StringName -> AudioStreamWAV
var _players: Array[AudioStreamPlayer] = []
var _next_player: int = 0

func _ready() -> void:
	for _i in range(4):
		var p := AudioStreamPlayer.new()
		p.volume_db = -8.0
		add_child(p)
		_players.append(p)

func set_muted(is_muted: bool) -> void:
	muted = is_muted

func play_select() -> void:
	_play(&"select", func() -> AudioStreamWAV: return _synth_chord([293.66], 0.08, 0.25, false))

func play_deploy() -> void:
	_play(&"deploy", func() -> AudioStreamWAV: return _synth_drum(135.0, 62.0, 0.14, 0.45))

func play_clash() -> void:
	_play(&"clash", func() -> AudioStreamWAV: return _synth_drum(190.0, 52.0, 0.22, 0.55))

func play_capture() -> void:
	_play(&"capture", func() -> AudioStreamWAV: return _synth_arpeggio([293.66, 369.99, 440.0, 587.33], 0.075, 0.35))

func play_monument() -> void:
	_play(&"monument", func() -> AudioStreamWAV: return _synth_chord([293.66, 440.0, 587.33], 0.55, 0.32, true))

func play_season() -> void:
	_play(&"season", func() -> AudioStreamWAV: return _synth_arpeggio([293.66, 311.13, 369.99, 440.0], 0.09, 0.28))

func play_famine() -> void:
	_play(&"famine", func() -> AudioStreamWAV: return _synth_arpeggio([311.13, 293.66, 220.0], 0.14, 0.30))

func play_victory() -> void:
	_play(&"victory", func() -> AudioStreamWAV: return _synth_arpeggio([293.66, 369.99, 440.0, 466.16, 587.33], 0.10, 0.38))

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
