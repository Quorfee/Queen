# res://ui/game_title.gd
class_name GameTitle
extends Label

## Gilded "Queen of the Nile" lettering for the main menu.

const GOLD_SHADER := """
shader_type canvas_item;
varying float ly;
uniform float height = 60.0;
void vertex() { ly = VERTEX.y / height; }
void fragment() {
	// The glyph fill is drawn white and the outline dark; only the fill takes the gold ramp.
	float t = clamp(ly, 0.0, 1.0);
	vec3 gold = mix(vec3(1.0, 0.95, 0.72), vec3(0.96, 0.70, 0.26), smoothstep(0.15, 0.52, t));
	gold = mix(gold, vec3(0.82, 0.50, 0.14), smoothstep(0.50, 0.58, t));
	gold = mix(gold, vec3(1.0, 0.84, 0.46), smoothstep(0.58, 0.78, t));
	float glint = smoothstep(0.985, 1.0, sin(SCREEN_UV.x * 5.0 + ly * 0.6 - TIME * 0.7));
	COLOR.rgb = mix(COLOR.rgb, gold + glint * 0.35, step(0.6, COLOR.r));
}
"""

func _ready() -> void:
	if text.is_empty():
		text = "Queen of the Nile"
	horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	theme_type_variation = ThemePalette.BACKDROP_LABEL
	add_theme_font_override("font", ThemePalette.display_font())
	add_theme_color_override("font_color", Color.WHITE)
	add_theme_color_override("font_outline_color", Color(0.12, 0.055, 0.02))
	add_theme_color_override("font_shadow_color", Color(0.05, 0.02, 0.0, 0.55))
	add_theme_constant_override("outline_size", 7)
	add_theme_constant_override("shadow_offset_y", 4)
	add_theme_constant_override("shadow_outline_size", 9)
	var sh := Shader.new()
	sh.code = GOLD_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = sh
	material = mat
	resized.connect(_fit)
	_fit()

func _fit() -> void:
	# Largest size that keeps the title on one line.
	var font := ThemePalette.display_font()
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 100).x
	var want := clampi(int((size.x - 20.0) / w * 100.0), 20, 58)
	if get_theme_font_size("font_size") != want:
		add_theme_font_size_override("font_size", want)
	(material as ShaderMaterial).set_shader_parameter("height", maxf(1.0, size.y))
