# res://ui/animated_emblem.gd
class_name AnimatedEmblem
extends Control

## Splash and About screens only. Renders the official Queen of the Nile circular emblem with a smooth
## heroic expanding-ring pulse (mirroring branding/animated/queen-of-the-nile-animated.gif)
## and automatically swaps Light/Dark icon assets when theme toggles.

const ICON_LIGHT_PATH := "res://branding/icons/queen-of-the-nile-icon-192x192.png"
const ICON_DARK_PATH := "res://branding/icons/queen-of-the-nile-icon-dark-192x192.png"

var dark_mode: bool = true
var _phase: float = 0.0
var _tex_light: Texture2D = null
var _tex_dark: Texture2D = null

func _ready() -> void:
	_tex_light = load(ICON_LIGHT_PATH) as Texture2D
	_tex_dark = load(ICON_DARK_PATH) as Texture2D
	custom_minimum_size = Vector2(96, 96)

func set_dark_mode(enabled: bool) -> void:
	dark_mode = enabled
	queue_redraw()

func _process(delta: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	_phase = fmod(_phase + delta * 0.65, 1.0)
	queue_redraw()

func _draw() -> void:
	var center := size * 0.5
	var base_r := minf(size.x, size.y) * 0.34
	var ink := ThemePalette.ink(dark_mode)

	# Expanding heroic ring pulse
	var ring_col := ink
	ring_col.a = clampf(1.0 - _phase, 0.0, 1.0) * 0.65
	var ring_r := base_r * (1.0 + _phase * 0.52)
	draw_arc(center, ring_r, 0.0, TAU, 48, ring_col, 2.5, true)

	# Subtle breathing scale on the emblem texture
	var tex: Texture2D = _tex_dark if dark_mode else _tex_light
	if tex != null:
		var pulse := 1.0 + 0.03 * sin(_phase * TAU)
		var side := base_r * 2.0 * pulse
		var rect := Rect2(center - Vector2(side, side) * 0.5, Vector2(side, side))
		draw_texture_rect(tex, rect, false)
