# res://ui/about_overlay.gd
class_name AboutOverlay
extends ColorRect

## About screen in the Quorfee two-colour brand style. Together with the splash,
## this is the only in-game screen that uses the brand palette.

@onready var _margin: MarginContainer = $Margin
@onready var _emblem: AnimatedEmblem = $Margin/Center/AboutVBox/Emblem
@onready var _heading: Label = $Margin/Center/AboutVBox/AboutHeading
@onready var _body: Label = $Margin/Center/AboutVBox/AboutBody
@onready var _close_btn: Button = $Margin/Center/AboutVBox/CloseBtn

func _ready() -> void:
	_heading.add_theme_font_override("font", ThemePalette.display_font())
	_heading.add_theme_font_size_override("font_size", 28)
	_body.text = "by Quorfee\nVersion %s\n\nA turn-based strategy game of ancient Egypt." % (
		String(ProjectSettings.get_setting("application/config/version", ""))
	)
	_close_btn.pressed.connect(func() -> void: visible = false)
	resized.connect(_apply_safe_area)
	_apply_safe_area()
	set_dark_mode(true)

func open() -> void:
	visible = true

func set_dark_mode(enabled: bool) -> void:
	theme = ThemePalette.build_brand_theme(enabled)
	color = ThemePalette.bg(enabled)
	_emblem.set_dark_mode(enabled)

func _apply_safe_area() -> void:
	SafeAreaHelper.apply_to_margin(_margin, 16)
