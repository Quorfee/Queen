# res://ui/scene_backdrop.gd
class_name SceneBackdrop
extends ColorRect

## Full-bleed Egyptian vista behind the menus and the match screen.
## Picks the portrait or landscape painting, covers the control without distortion,
## and lets the sky drift and the water shimmer very slightly in the shader.

const VALLEY := &"valley"
const DELTA := &"delta"
const DESERT := &"desert"

const SHADER := preload("res://ui/scene_backdrop.gdshader")
const PATH_FMT := "res://assets/art/vista_%s_%s_%s.webp"

var scene_id: StringName = VALLEY
var night: bool = false
var _current_path: String = ""

func _ready() -> void:
	color = Color(0.55, 0.38, 0.22)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = SHADER
	material = mat
	resized.connect(_refresh)
	_refresh()

func show_scene(new_scene: StringName, is_night: bool) -> void:
	scene_id = new_scene
	night = is_night
	_refresh()

static func scene_for_week(week: int) -> StringName:
	match DeityRegistry.season_for_week(week):
		SeasonConfig.Season.AKHET:
			return DELTA
		SeasonConfig.Season.SHEMU:
			return DESERT
		_:
			return VALLEY

func _refresh() -> void:
	var mat := material as ShaderMaterial
	if mat == null or size.x < 1.0 or size.y < 1.0:
		return
	var path := PATH_FMT % [scene_id, "night" if night else "day", "landscape" if size.x > size.y else "portrait"]
	if path != _current_path:
		var tex := load(path) as Texture2D
		if tex == null:
			return
		_current_path = path
		mat.set_shader_parameter("vista", tex)
		mat.set_shader_parameter("vista_aspect", float(tex.get_width()) / float(tex.get_height()))
	mat.set_shader_parameter("rect_aspect", size.x / size.y)
