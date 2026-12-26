# res://scenes/intro_screen.gd
class_name IntroScreen
extends Control

## Opening splash & cinematic entry scene for Queen of the Nile.
## Automatically plays res://assets/video/intro.ogv if present; otherwise renders
## a crisp, zero-bloat procedural two-tone Quorfee reveal with concentric sun rings,
## gliding Nile waves, AnimatedEmblem pulse, banner fade-in, and Egyptian harp chime.

const MAIN_SCENE_PATH := "res://scenes/main.tscn"
const OPTIONAL_VIDEO_PATH := "res://assets/video/intro.ogv"
const PROCEDURAL_DURATION := 3.0

var dark_mode: bool = true
var _elapsed: float = 0.0
var _transitioned: bool = false
var _using_video: bool = false

@onready var _sfx: SoundFX = $SoundFX
@onready var _video_player: VideoStreamPlayer = $VideoPlayer
@onready var _center_box: CenterContainer = $CenterBox
@onready var _emblem: AnimatedEmblem = $CenterBox/IntroVBox/EmblemWrap/AnimatedEmblem
@onready var _banner_rect: TextureRect = $CenterBox/IntroVBox/BannerRect
@onready var _subtitle_label: Label = $CenterBox/IntroVBox/SubtitleLabel
@onready var _skip_label: Label = $CenterBox/IntroVBox/SkipLabel

func _ready() -> void:
	UiScale.attach(get_window())
	var prefs := SettingsAdapter.load_settings()
	dark_mode = bool(prefs["dark_mode"])
	theme = ThemePalette.build_brand_theme(dark_mode)
	_sfx.set_muted(bool(prefs["muted"]))
	_emblem.set_dark_mode(dark_mode)

	_subtitle_label.add_theme_font_override("font", ThemePalette.display_font())
	_subtitle_label.add_theme_font_size_override("font_size", 20)

	if ResourceLoader.exists(OPTIONAL_VIDEO_PATH):
		var stream := load(OPTIONAL_VIDEO_PATH) as VideoStream
		if stream != null:
			_using_video = true
			_center_box.visible = false
			_video_player.visible = true
			_video_player.stream = stream
			_video_player.finished.connect(proceed_to_main)
			_video_player.play()
			return

	_video_player.visible = false
	_center_box.visible = true
	_emblem.modulate.a = 0.0
	_banner_rect.modulate.a = 0.0
	_subtitle_label.modulate.a = 0.0
	_skip_label.modulate.a = 0.0
	_sfx.play_season()
	queue_redraw()

func _process(delta: float) -> void:
	if _transitioned or _using_video:
		return
	_elapsed += delta
	_emblem.modulate.a = clampf(_elapsed / 0.55, 0.0, 1.0)
	_banner_rect.modulate.a = clampf((_elapsed - 0.30) / 0.65, 0.0, 1.0)
	_subtitle_label.modulate.a = clampf((_elapsed - 0.65) / 0.60, 0.0, 1.0)
	_skip_label.modulate.a = clampf((_elapsed - 0.95) / 0.55, 0.0, 0.80)

	# Smooth fade-out during final 0.45s
	if _elapsed >= PROCEDURAL_DURATION - 0.45:
		var fade := clampf((PROCEDURAL_DURATION - _elapsed) / 0.45, 0.0, 1.0)
		_center_box.modulate.a = fade

	queue_redraw()
	if _elapsed >= PROCEDURAL_DURATION:
		proceed_to_main()

func _input(event: InputEvent) -> void:
	if _transitioned:
		return
	if event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
		proceed_to_main()
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		proceed_to_main()
	elif event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		proceed_to_main()

func proceed_to_main() -> void:
	if _transitioned:
		return
	_transitioned = true
	if _video_player != null and _video_player.is_playing():
		_video_player.stop()
	if get_tree() != null:
		get_tree().change_scene_to_file(MAIN_SCENE_PATH)

func _draw() -> void:
	var bg_col := ThemePalette.bg(dark_mode)
	var ink_col := ThemePalette.ink(dark_mode)
	draw_rect(Rect2(Vector2.ZERO, size), bg_col, true)
	if _using_video:
		return

	var center := size * 0.5
	var max_r := maxf(size.x, size.y) * 0.55

	# Concentric two-tone solar rings radiating subtly from center
	for i in range(3):
		var phase := fmod(_elapsed * 0.28 + float(i) * 0.33, 1.0)
		var ring_col := ink_col
		ring_col.a = (1.0 - phase) * 0.16
		draw_arc(center, max_r * (0.12 + phase * 0.78), 0.0, TAU, 64, ring_col, 2.0, true)

	# Twin Nile horizon waves across lower quarter
	var wave_y := size.y * 0.84
	for w in range(2):
		var pts := PackedVector2Array()
		var amp := 8.0 + float(w) * 4.0
		var y_off := float(w) * 14.0
		for step in range(33):
			var frac := float(step) / 32.0
			var x := frac * size.x
			var y := wave_y + y_off + sin(frac * TAU * 2.5 + _elapsed * 1.8 + float(w)) * amp
			pts.append(Vector2(x, y))
		var w_col := ink_col
		w_col.a = 0.22 - float(w) * 0.07
		draw_polyline(pts, w_col, 2.0, true)
