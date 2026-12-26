# res://scenes/board_view.gd
class_name BoardView
extends Control

## Tap-first interactive 42-Nome hex board renderer.
## Supports Android multi-touch (tap, 1-finger pan, 2-finger pinch zoom)
## and Windows desktop (click, wheel zoom, drag pan).

signal nome_selected(nome_id: StringName)
signal nome_hovered(nome_id: StringName)
signal attack_requested(from_id: StringName, to_id: StringName)
signal fortify_requested(from_id: StringName, to_id: StringName)
signal zoom_changed(zoom: float)

enum MapLayer { FACTIONS = 0, GRANARY = 1, SACRED_RESOURCES = 2 }

const SQRT3 := 1.7320508075688772
const TAP_SLOP_PX := 14.0

## Painted board art (see scripts/art/). MAP_RECT is the area the relief map covers, in hex radii.
const MAP_RECT := Rect2(-15.0, -6.75, 30.0, 30.0)
const TILE_HALF_EXTENT := 1.15
const TILE_COLS := 5
const TILE_ROWS := 2
const RIM_COLS := 5
const REGION_NAMES := {
	"Mediterranean Sea": Vector2(0.0, -2.9),
	"Libya": Vector2(-9.2, 5.0),
	"Levant": Vector2(8.8, 0.9),
	"Punt": Vector2(5.0, 11.4),
	"Nubia": Vector2(1.6, 19.4),
}
const MIN_ZOOM := 1.0
const MAX_ZOOM := 4.0
const EDGE_PAN_PX := 60.0 # Extra travel so edge Nomes can clear the zoom buttons

var state: TurnState = null
var dark_mode: bool = false
var map_layer: MapLayer = MapLayer.FACTIONS
var selected_nome_id: StringName = &""
var armed_target_id: StringName = &""
var _hovered_nome_id: StringName = &""
var valid_targets: Array[StringName] = []
var fortify_targets: Array[StringName] = []
var fortify_mode: bool = false

var _hex_radius: float = 38.0
var _zoom: float = 1.0
var _pan_offset: Vector2 = Vector2.ZERO
var _dragging: bool = false
var _drag_moved: bool = false
var _drag_start: Vector2 = Vector2.ZERO
var _pan_start: Vector2 = Vector2.ZERO
var _hex_centers: Dictionary = {} # StringName -> Vector2

# Multi-touch tracking for Android pinch-to-zoom & pan
var _touches: Dictionary = {} # int -> Vector2
var _pinch_start_dist: float = 0.0
var _pinch_start_zoom: float = 1.0
var _pinch_last_mid: Vector2 = Vector2.ZERO
var _map_extent: Vector2 = Vector2.ZERO # Unzoomed pixel size of the fitted map
var _touch_moved: bool = false

# Expanding ring, march arrow, and floating combat/civic popup feedback
var _flash_from_id: StringName = &""
var _flash_nome_id: StringName = &""
var _flash_timer: float = 0.0
var _pulse_phase: float = 0.0
var _flood_phase: float = 0.0
var _popups: Array[Dictionary] = [] # [{nome_id, text, timer, max_time, is_major}]

var _map_tex: Texture2D = preload("res://assets/art/board_map.webp")
var _tiles_tex: Texture2D = preload("res://assets/art/hex_tiles.webp")
var _rims_tex: Texture2D = preload("res://assets/art/hex_rims.webp")
var _medallions_tex: Texture2D = preload("res://assets/art/medallions.webp")

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	texture_repeat = CanvasItem.TEXTURE_REPEAT_MIRROR
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	resized.connect(func() -> void:
		_compute_layout()
		_clamp_pan()
		queue_redraw()
	)

func _process(delta: float) -> void:
	var needs_redraw := false
	if not valid_targets.is_empty() or not fortify_targets.is_empty():
		_pulse_phase = fmod(_pulse_phase + delta * 3.0, TAU)
		needs_redraw = true
	if state != null and DeityRegistry.season_for_week(state.week) == SeasonConfig.Season.AKHET:
		_flood_phase = fmod(_flood_phase + delta * 1.8, TAU)
		needs_redraw = true
	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
		needs_redraw = true
	if not _popups.is_empty():
		for i in range(_popups.size() - 1, -1, -1):
			_popups[i]["timer"] = float(_popups[i]["timer"]) - delta
			if float(_popups[i]["timer"]) <= 0.0:
				_popups.remove_at(i)
		needs_redraw = true
	if needs_redraw:
		queue_redraw()

func set_state(new_state: TurnState) -> void:
	state = new_state
	queue_redraw()

func set_dark_mode(enabled: bool) -> void:
	dark_mode = enabled
	queue_redraw()

func set_map_layer(layer: MapLayer) -> void:
	map_layer = layer
	queue_redraw()

static func map_layer_label(layer: MapLayer) -> String:
	match layer:
		MapLayer.GRANARY:
			return "Map: Granary"
		MapLayer.SACRED_RESOURCES:
			return "Map: Sacred"
		_:
			return "Map: Factions"

static func _resource_code(res_id: StringName) -> String:
	match res_id:
		&"gold": return "Au"
		&"cedar": return "Cd"
		&"copper": return "Cu"
		&"incense": return "In"
		&"myrrh": return "My"
		&"natron": return "Nt"
		&"ivory": return "Iv"
		&"olive": return "Ol"
		&"turquoise": return "Tq"
		_: return ""

func set_selection(nome_id: StringName, attack_list: Array[StringName], fortify_list: Array[StringName] = [], is_fortify: bool = false) -> void:
	selected_nome_id = nome_id
	valid_targets = attack_list
	fortify_targets = fortify_list
	fortify_mode = is_fortify
	if armed_target_id != &"" and (is_fortify or not (armed_target_id in valid_targets)):
		armed_target_id = &""
	queue_redraw()

func set_armed_target(target_id: StringName) -> void:
	armed_target_id = target_id
	queue_redraw()

func flash_nome(nome_id: StringName) -> void:
	_flash_from_id = &""
	_flash_nome_id = nome_id
	_flash_timer = 0.65
	queue_redraw()

func flash_action(from_id: StringName, to_id: StringName) -> void:
	_flash_from_id = from_id
	_flash_nome_id = to_id
	_flash_timer = 0.75
	queue_redraw()

func spawn_popup(nome_id: StringName, text: String, is_major: bool = false) -> void:
	if nome_id == &"" or text.is_empty():
		return
	var dur: float = 1.35 if is_major else 1.05
	_popups.append({
		"nome_id": nome_id,
		"text": text,
		"timer": dur,
		"max_time": dur,
		"is_major": is_major,
	})
	while _popups.size() > 12:
		_popups.pop_front()
	queue_redraw()

func reset_camera() -> void:
	_zoom = MIN_ZOOM
	_pan_offset = Vector2.ZERO
	queue_redraw()
	zoom_changed.emit(_zoom)

func focus_nome(nome_id: StringName) -> void:
	if state == null or not state.nomes.has(nome_id):
		return
	_compute_layout()
	if _hex_centers.has(nome_id):
		var cur_pos: Vector2 = _hex_centers[nome_id]
		_pan_offset += (size * 0.5) - cur_pos
		_clamp_pan()
		flash_nome(nome_id)
		queue_redraw()

## Zooms by a factor, keeping the map point under `focus` where it is
## (the centre of the view when no focus is given).
func adjust_zoom(delta_factor: float, focus: Vector2 = Vector2.INF) -> void:
	set_zoom(_zoom * delta_factor, focus)

func set_zoom(new_zoom: float, focus: Vector2 = Vector2.INF) -> void:
	var target: float = clampf(new_zoom, MIN_ZOOM, MAX_ZOOM)
	var from_center: Vector2 = Vector2.ZERO if focus == Vector2.INF else focus - size * 0.5
	_pan_offset = from_center + (_pan_offset - from_center) * (target / _zoom)
	_zoom = target
	_clamp_pan()
	queue_redraw()
	zoom_changed.emit(_zoom)

func can_zoom_in() -> bool:
	return _zoom < MAX_ZOOM - 0.001

func can_zoom_out() -> bool:
	return _zoom > MIN_ZOOM + 0.001

func _clamp_pan() -> void:
	var slack: Vector2 = (_map_extent * _zoom - size) * 0.5
	var max_pan := Vector2(maxf(0.0, slack.x) + EDGE_PAN_PX, maxf(0.0, slack.y) + EDGE_PAN_PX)
	_pan_offset = _pan_offset.clamp(-max_pan, max_pan)

func _gui_input(event: InputEvent) -> void:
	if state == null:
		return

	# Android native multi-touch gestures
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			_touches[st.index] = st.position
			if _touches.size() == 1:
				_touch_moved = false
				_drag_start = st.position
				_pan_start = _pan_offset
			elif _touches.size() == 2:
				_touch_moved = true
				var pts := _touches.values()
				_pinch_start_dist = maxf(1.0, (pts[0] as Vector2).distance_to(pts[1] as Vector2))
				_pinch_start_zoom = _zoom
				_pinch_last_mid = ((pts[0] as Vector2) + (pts[1] as Vector2)) * 0.5
		else:
			var was_single_tap: bool = (_touches.size() == 1 and not _touch_moved)
			_touches.erase(st.index)
			if _touches.size() == 1:
				# One finger left after a pinch: carry on panning from here without a jump.
				_drag_start = _touches.values()[0]
				_pan_start = _pan_offset
			if was_single_tap:
				_handle_tap(st.position)
		accept_event()
		return

	if event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		_touches[sd.index] = sd.position
		if _touches.size() == 1:
			var delta: Vector2 = sd.position - _drag_start
			if delta.length() > TAP_SLOP_PX:
				_touch_moved = true
			if _touch_moved:
				_pan_offset = _pan_start + delta
				_clamp_pan()
				queue_redraw()
		elif _touches.size() >= 2:
			_touch_moved = true
			var pts := _touches.values()
			var cur_dist: float = maxf(1.0, (pts[0] as Vector2).distance_to(pts[1] as Vector2))
			var mid: Vector2 = ((pts[0] as Vector2) + (pts[1] as Vector2)) * 0.5
			_pan_offset += mid - _pinch_last_mid
			_pinch_last_mid = mid
			set_zoom(_pinch_start_zoom * (cur_dist / _pinch_start_dist), mid)
		accept_event()
		return

	# Desktop mouse input (ignored while active native touches exist)
	if not _touches.is_empty():
		return

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			adjust_zoom(1.12, mb.position)
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			adjust_zoom(1.0 / 1.12, mb.position)
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_RIGHT:
			if mb.pressed:
				_dragging = true
				_drag_moved = false
				_drag_start = mb.position
				_pan_start = _pan_offset
			else:
				var was_click: bool = not _drag_moved and mb.button_index == MOUSE_BUTTON_LEFT
				_dragging = false
				if was_click:
					_handle_tap(mb.position)
			accept_event()

	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _dragging:
			var delta: Vector2 = mm.position - _drag_start
			if delta.length() > TAP_SLOP_PX:
				_drag_moved = true
			if _drag_moved:
				_pan_offset = _pan_start + delta
				_clamp_pan()
				queue_redraw()
			accept_event()
		else:
			var hov: StringName = _pick_hex_at(mm.position)
			if hov != _hovered_nome_id:
				_hovered_nome_id = hov
				nome_hovered.emit(hov)

func _handle_tap(pos: Vector2) -> void:
	var hit_id: StringName = _pick_hex_at(pos)
	if hit_id == &"":
		selected_nome_id = &""
		armed_target_id = &""
		valid_targets.clear()
		fortify_targets.clear()
		nome_selected.emit(&"")
		queue_redraw()
		return

	if selected_nome_id != &"":
		if fortify_mode and hit_id in fortify_targets:
			fortify_requested.emit(selected_nome_id, hit_id)
			return
		if not fortify_mode and hit_id in valid_targets:
			attack_requested.emit(selected_nome_id, hit_id)
			return

	nome_selected.emit(hit_id)

func _pick_hex_at(pos: Vector2) -> StringName:
	var best_id: StringName = &""
	var best_dist: float = _hex_radius * _zoom * 0.98
	for nome_id in _hex_centers:
		var center: Vector2 = _hex_centers[nome_id]
		var d: float = pos.distance_to(center)
		if d < best_dist:
			best_dist = d
			best_id = nome_id
	return best_id

func _compute_layout() -> void:
	_hex_centers.clear()
	if state == null or state.nomes.is_empty():
		return

	var min_pt := Vector2(INF, INF)
	var max_pt := Vector2(-INF, -INF)
	var raw_pts: Dictionary = {}

	for nome_id in state.nomes:
		var nome: NomeData = state.nomes[nome_id]
		var q: float = float(nome.axial_coord.x)
		var r: float = float(nome.axial_coord.y)
		var pt := Vector2(SQRT3 * (q + r * 0.5), 1.5 * r)
		raw_pts[nome_id] = pt
		min_pt.x = minf(min_pt.x, pt.x)
		min_pt.y = minf(min_pt.y, pt.y)
		max_pt.x = maxf(max_pt.x, pt.x)
		max_pt.y = maxf(max_pt.y, pt.y)

	var span: Vector2 = (max_pt - min_pt) + Vector2(2.4, 2.4)
	var avail: Vector2 = size - Vector2(24.0, 24.0)
	if avail.x <= 10.0 or avail.y <= 10.0:
		return

	_hex_radius = minf(avail.x / span.x, avail.y / span.y)
	_map_extent = span * _hex_radius
	var scaled_r: float = _hex_radius * _zoom
	var raw_center: Vector2 = (min_pt + max_pt) * 0.5
	var view_center: Vector2 = size * 0.5 + _pan_offset

	for nome_id in raw_pts:
		var p: Vector2 = raw_pts[nome_id]
		_hex_centers[nome_id] = view_center + (p - raw_center) * scaled_r

func _raw_center(coord: Vector2i) -> Vector2:
	return Vector2(SQRT3 * (float(coord.x) + float(coord.y) * 0.5), 1.5 * float(coord.y))

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.62, 0.45, 0.28), true)
	if state == null:
		return

	_compute_layout()
	if _hex_centers.is_empty():
		return
	var r: float = _hex_radius * _zoom
	var season: SeasonConfig.Season = DeityRegistry.season_for_week(state.week)
	var is_flooded: bool = (season == SeasonConfig.Season.AKHET)
	# Dusk tint so the board belongs to the night backdrop without losing legibility
	var light := Color(0.60, 0.68, 0.92) if dark_mode else Color.WHITE

	var any_id: StringName = _hex_centers.keys()[0]
	var origin: Vector2 = _hex_centers[any_id] - _raw_center((state.nomes[any_id] as NomeData).axial_coord) * r

	# 1. Relief map of Egypt, locked to the hexes so it pans and zooms with them
	_draw_relief_map(origin, r, light)
	_draw_region_names(origin, r)

	# 2. Terrain tiles, north to south so each tile's front edge overlaps correctly
	var tile_light := light.lerp(Color.WHITE, 0.25)
	for nome_id in state.nomes:
		if _hex_centers.has(nome_id):
			_draw_atlas(_tiles_tex, _tile_index(state.nomes[nome_id]), TILE_COLS, TILE_ROWS, _hex_centers[nome_id], r, tile_light)

	# 3. The Nile, flowing across the tiles but under their rims
	_draw_nile_system(r, light, is_flooded)

	# 4. Map-layer tint, faction rim and highlights
	for nome_id in state.nomes:
		if not _hex_centers.has(nome_id):
			continue
		var nome: NomeData = state.nomes[nome_id]
		if BoardGenerator.is_impassable(nome):
			continue
		var center: Vector2 = _hex_centers[nome_id]
		if map_layer != MapLayer.FACTIONS:
			draw_colored_polygon(_hex_polygon(center + Vector2(0.0, -r * 0.05), r * 0.86), _layer_tint(nome))
		_draw_atlas(_rims_tex, nome.owner_id if (nome.owner_id >= 0 and nome.owner_id <= 3) else 4, RIM_COLS, 1, center, r, tile_light)
	for nome_id in state.nomes:
		if not _hex_centers.has(nome_id):
			continue
		var pulse: float = 0.5 + 0.5 * sin(_pulse_phase)
		if not fortify_mode and nome_id in valid_targets:
			_draw_glow_ring(_hex_centers[nome_id], r, Color(1.0, 0.30, 0.12), 0.45 + 0.55 * pulse)
		elif fortify_mode and nome_id in fortify_targets:
			_draw_glow_ring(_hex_centers[nome_id], r, Color(0.35, 1.0, 0.55), 0.45 + 0.55 * pulse)
	if _hex_centers.has(selected_nome_id):
		_draw_glow_ring(_hex_centers[selected_nome_id], r, Color(1.0, 0.90, 0.50), 1.0)

	# 5. Troop medallions, names and markers
	for nome_id in state.nomes:
		if _hex_centers.has(nome_id):
			_draw_nome_marks(state.nomes[nome_id], _hex_centers[nome_id], r)

	if is_flooded:
		_draw_flood_badge(r)
	_draw_armed_target(r)
	_draw_flash(r)
	_draw_popups(r)

func _draw_relief_map(origin: Vector2, r: float, light: Color) -> void:
	# The texture is mirrored past its edges so very wide windows never show a seam.
	var top_left := (Vector2.ZERO - origin) / r
	var src := Rect2((top_left - MAP_RECT.position) / MAP_RECT.size * _map_tex.get_size(), size / r / MAP_RECT.size * _map_tex.get_size())
	draw_texture_rect_region(_map_tex, Rect2(Vector2.ZERO, size), src, light)

func _draw_region_names(origin: Vector2, r: float) -> void:
	var font := ThemePalette.display_font()
	var font_size := clampi(int(r * 0.52), 10, 46)
	var faded := clampf(1.15 - _zoom * 0.18, 0.45, 0.9)
	for label in REGION_NAMES:
		var words: String = label
		var dim := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		var pos: Vector2 = origin + (REGION_NAMES[label] as Vector2) * r - Vector2(dim.x * 0.5, 0.0)
		draw_string_outline(font, pos, words, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, maxi(2, font_size / 6), Color(ThemePalette.NIGHT_INK, faded * 0.6))
		draw_string(font, pos, words, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color(1.0, 0.94, 0.78, faded))

func _draw_atlas(atlas: Texture2D, index: int, cols: int, rows: int, center: Vector2, r: float, tint: Color) -> void:
	var cell := atlas.get_size() / Vector2(cols, rows)
	var half := r * TILE_HALF_EXTENT
	var src := Rect2(Vector2(float(index % cols), float(index / cols)) * cell, cell)
	draw_texture_rect_region(atlas, Rect2(center - Vector2(half, half), Vector2(half, half) * 2.0), src, tint)

static func _tile_index(nome: NomeData) -> int:
	if nome.id == &"giza" or nome.id == &"memphis":
		return 7
	match nome.terrain:
		NomeData.Terrain.DELTA_MARSH:
			return 9 if nome.is_religious_site else 1
		NomeData.Terrain.COAST:
			return 2
		NomeData.Terrain.ARID_BORDER:
			return 3
		NomeData.Terrain.OASIS:
			return 4
		NomeData.Terrain.IMPASSABLE_DESERT:
			return 5
		NomeData.Terrain.IMPASSABLE_SWAMP:
			return 6
		_:
			return 8 if nome.is_religious_site else 0

static func _is_hungry(nome: NomeData) -> bool:
	return nome.granary <= 25 or nome.farmers < 45

func _layer_tint(nome: NomeData) -> Color:
	if map_layer == MapLayer.GRANARY:
		if _is_hungry(nome):
			return Color(0.80, 0.08, 0.04, 0.62)
		return Color(0.95, 0.62, 0.10, 0.55).lerp(Color(0.10, 0.62, 0.18, 0.55), clampf((float(nome.granary) - 30.0) / 70.0, 0.0, 1.0))
	if nome.is_religious_site:
		return Color(1.0, 0.76, 0.16, 0.55)
	if nome.supplied_resource != &"":
		return Color(0.08, 0.66, 0.70, 0.55)
	return Color(0.10, 0.06, 0.04, 0.55)

func _draw_glow_ring(center: Vector2, r: float, col: Color, strength: float) -> void:
	var c := center + Vector2(0.0, -r * 0.06)
	for layer in [[0.30, 0.16], [0.19, 0.28], [0.09, 0.95]]:
		_draw_polyline_closed(_hex_polygon(c, r * 0.93), Color(col, float(layer[1]) * strength), maxf(1.5, r * float(layer[0])))
	_draw_polyline_closed(_hex_polygon(c, r * 0.93), Color(1.0, 1.0, 0.92, strength), maxf(1.0, r * 0.03))

func _draw_outlined(font: Font, center: Vector2, text: String, font_size: int, col: Color, outline: Color, width: int) -> void:
	var dim := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var pos := center + Vector2(-dim.x * 0.5, (font.get_ascent(font_size) - font.get_descent(font_size)) * 0.5)
	if width > 0:
		draw_string_outline(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, width, outline)
	draw_string(font, pos, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, col)

func _draw_nome_marks(nome: NomeData, center: Vector2, r: float) -> void:
	var font := ThemePalette.display_font()
	var body := ThemePalette.body_font()
	var cream := Color(1.0, 0.95, 0.82)
	var dark := Color(ThemePalette.NIGHT_INK, 0.92)
	var name_size := clampi(int(r * 0.21), 7, 18)
	var name_text := nome.display_name if r >= 60.0 else nome.display_name.left(8)
	if BoardGenerator.is_impassable(nome):
		if r >= 27.0:
			_draw_outlined(body, center + Vector2(0.0, r * 0.52), name_text if r >= 60.0 else ("Marsh" if nome.terrain == NomeData.Terrain.IMPASSABLE_SWAMP else "Dunes"), name_size, Color(cream, 0.85), dark, maxi(2, name_size / 4))
		return

	var main_str := str(nome.troops)
	var sub_str := ThemePalette.faction_sigil(nome.owner_id)
	if map_layer == MapLayer.GRANARY:
		main_str = "G%d" % nome.granary
		sub_str = "F%d%s" % [nome.farmers, "!" if _is_hungry(nome) else ""]
	elif map_layer == MapLayer.SACRED_RESOURCES:
		var r_code := _resource_code(nome.supplied_resource)
		if nome.is_religious_site:
			main_str = "R%d" % nome.religious_value
			sub_str = r_code if r_code != "" else "SAC"
		elif r_code != "":
			main_str = r_code
			sub_str = "F%d" % nome.base_fertility
		else:
			main_str = "%d" % nome.base_fertility

	# Enamelled medallion carrying the main number
	# Zoomed right out, the number matters more than the scenery, so the medallion grows
	var far: float = clampf((28.0 - r) / 12.0, 0.0, 1.0)
	var med_c := center + Vector2(0.0, r * lerpf(0.13, 0.0, far))
	var med_r := r * lerpf(0.335, 0.60, far)
	var owner_slot: int = nome.owner_id if (nome.owner_id >= 0 and nome.owner_id <= 3) else 4
	draw_circle(med_c + Vector2(0.0, r * 0.05), med_r * 1.04, Color(0.05, 0.02, 0.0, 0.38), true, -1.0, true)
	_draw_atlas(_medallions_tex, owner_slot, RIM_COLS, 1, med_c, med_r, Color.WHITE if owner_slot < 4 else Color(1.0, 0.90, 0.72))
	var txt_col := ThemePalette.faction_text(nome.owner_id)
	var main_size := clampi(int(med_r * (1.22 if main_str.length() <= 2 else 0.92)), 9, 44)
	_draw_outlined(font, med_c, main_str, main_size, txt_col, dark, maxi(2, main_size / 7) if owner_slot < 4 else 0)

	# Sigil plate hanging from the medallion
	if sub_str != "" and r >= 20.0:
		var sig_size := clampi(int(r * 0.24), 8, 20)
		var dim := font.get_string_size(sub_str, HORIZONTAL_ALIGNMENT_LEFT, -1, sig_size)
		var plate_c := med_c + Vector2(0.0, r * 0.38)
		var plate := Rect2(plate_c - Vector2(dim.x * 0.5 + r * 0.09, r * 0.13), Vector2(dim.x + r * 0.18, r * 0.26))
		draw_rect(plate, Color(0.13, 0.07, 0.03, 0.94), true)
		draw_rect(plate, Color(0.93, 0.72, 0.32), false, maxf(1.0, r * 0.025))
		_draw_outlined(font, plate_c, sub_str, sig_size, Color(1.0, 0.88, 0.58), dark, 0)

	if r >= 27.0:
		_draw_outlined(body, center + Vector2(0.0, r * (0.74 if sub_str != "" else 0.60)), name_text, name_size, cream, dark, maxi(2, name_size / 4))

	# Gilded markers down the sides, matching the legend: sacred, port, border, low grain
	if r < 20.0:
		return
	var gilt := Color(1.0, 0.84, 0.42)
	var mark := maxf(3.0, r * 0.10)
	if nome.is_religious_site:
		var c := center + Vector2(-r * 0.58, -r * 0.12)
		for step in [[1.55, dark], [1.0, gilt]]:
			var m: float = mark * float(step[0])
			if nome.id == &"giza" or nome.id == &"memphis":
				draw_colored_polygon(PackedVector2Array([c + Vector2(0, -m), c + Vector2(m, m * 0.8), c + Vector2(-m, m * 0.8)]), step[1])
			else:
				draw_colored_polygon(PackedVector2Array([c + Vector2(0, -m), c + Vector2(m, 0), c + Vector2(0, m), c + Vector2(-m, 0)]), step[1])
	if nome.border_nation_id != &"":
		var c := center + Vector2(-r * 0.58, r * 0.20)
		draw_rect(Rect2(c - Vector2(mark, mark) * 1.1, Vector2(mark, mark) * 2.2), dark, true)
		draw_rect(Rect2(c - Vector2(mark, mark) * 0.7, Vector2(mark, mark) * 1.4), gilt, false, maxf(1.2, mark * 0.35))
	if nome.terrain == NomeData.Terrain.COAST:
		_draw_port_wave(center + Vector2(r * 0.58, -r * 0.10), r * 0.15, dark, 2.2)
		_draw_port_wave(center + Vector2(r * 0.58, -r * 0.10), r * 0.15, Color(0.72, 0.96, 1.0), 1.0)
	if nome.owner_id >= 0 and (nome.granary <= 20 or nome.farmers < 40):
		var c := center + Vector2(r * 0.58, r * 0.22)
		draw_circle(c, mark * 1.5, cream, true, -1.0, true)
		draw_circle(c, mark * 1.15, Color(0.84, 0.10, 0.05), true, -1.0, true)

func _draw_flood_badge(r: float) -> void:
	var font := ThemePalette.body_font()
	var text := "AKHET FLOOD · NILE LOCKED"
	var fs := clampi(int(r * 0.27), 10, 13)
	var dim := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	var box := Rect2(size.x - dim.x - 26.0, 8.0, dim.x + 18.0, dim.y + 8.0)
	draw_rect(box, Color(0.03, 0.17, 0.30, 0.90), true)
	draw_rect(box, Color(0.93, 0.72, 0.32), false, 1.5)
	draw_string(font, box.position + Vector2(9.0, 4.0 + font.get_ascent(fs)), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0.86, 0.97, 1.0))

func _draw_arrow(from_pt: Vector2, to_pt: Vector2, r: float, alpha: float) -> void:
	var dir := (to_pt - from_pt).normalized()
	var perp := Vector2(-dir.y, dir.x)
	var head := r * 0.30
	for step in [[0.10, Color(0.16, 0.03, 0.01, alpha)], [0.0, Color(1.0, 0.36, 0.14, alpha)]]:
		var grow: float = float(step[0]) * r
		var col: Color = step[1]
		draw_line(from_pt, to_pt - dir * head * 0.8, col, maxf(2.6, r * 0.09) + grow, true)
		draw_colored_polygon(PackedVector2Array([
			to_pt + dir * (head * 0.35 + grow),
			to_pt - dir * (head * 0.85 + grow * 0.5) + perp * (head * 0.60 + grow * 0.8),
			to_pt - dir * (head * 0.85 + grow * 0.5) - perp * (head * 0.60 + grow * 0.8),
		]), col)

func _draw_armed_target(r: float) -> void:
	if fortify_mode or armed_target_id == &"" or not _hex_centers.has(selected_nome_id) or not _hex_centers.has(armed_target_id):
		return
	var src_pt: Vector2 = _hex_centers[selected_nome_id]
	var dst_pt: Vector2 = _hex_centers[armed_target_id]
	var dir: Vector2 = (dst_pt - src_pt).normalized()
	_draw_arrow(src_pt + dir * (r * 0.42), dst_pt - dir * (r * 0.50), r, 1.0)
	var lock_r: float = r * (0.62 + 0.05 * sin(_pulse_phase * 1.4))
	for step in [[4.6, Color(0.16, 0.03, 0.01, 0.9)], [2.4, Color(1.0, 0.80, 0.36)]]:
		draw_arc(dst_pt, lock_r, 0.0, TAU, 40, step[1], float(step[0]), true)
		for ang in [0.0, PI * 0.5, PI, PI * 1.5]:
			var v := Vector2(cos(ang), sin(ang))
			draw_line(dst_pt + v * (lock_r - r * 0.12), dst_pt + v * (lock_r + r * 0.14), step[1], float(step[0]), true)

func _draw_flash(r: float) -> void:
	if _flash_timer <= 0.0 or not _hex_centers.has(_flash_nome_id):
		return
	var progress: float = clampf(1.0 - (_flash_timer / 0.75), 0.0, 1.0)
	var fade: float = 1.0 - progress
	var dst_pt: Vector2 = _hex_centers[_flash_nome_id]
	if _flash_from_id != &"" and _hex_centers.has(_flash_from_id):
		var src_pt: Vector2 = _hex_centers[_flash_from_id]
		var tip := src_pt.lerp(dst_pt, minf(1.0, progress * 1.6))
		if tip.distance_to(src_pt) > r * 0.4:
			_draw_arrow(src_pt, tip, r, fade)
	draw_circle(dst_pt, r * (0.35 + progress * 0.75), Color(1.0, 0.72, 0.28, fade * 0.30), true, -1.0, true)
	draw_arc(dst_pt, r * (0.45 + progress * 0.95), 0.0, TAU, 40, Color(1.0, 0.88, 0.50, fade), maxf(3.0, r * 0.09), true)
	draw_arc(dst_pt, r * (0.28 + progress * 1.22), 0.0, TAU, 40, Color(1.0, 0.45, 0.16, fade * 0.6), maxf(1.8, r * 0.05), true)

## Floating combat and civic callouts ("CAPTURED!", "-2/-1", "+1 MON", "RAID!")
func _draw_popups(r: float) -> void:
	var font: Font = ThemePalette.display_font()
	var fs: int = clampi(int(r * 0.32), 11, 20)
	for pop in _popups:
		var nid: StringName = pop["nome_id"]
		if not _hex_centers.has(nid):
			continue
		var max_t: float = maxf(0.01, float(pop["max_time"]))
		var prog: float = 1.0 - clampf(float(pop["timer"]), 0.0, max_t) / max_t
		var alpha: float = clampf(1.0 - maxf(0.0, (prog - 0.55) / 0.45), 0.0, 1.0)
		var txt: String = String(pop["text"])
		var is_major: bool = bool(pop["is_major"])
		var base_pt: Vector2 = _hex_centers[nid] - Vector2(0.0, r * 0.58 + prog * (r * 0.72))
		var dim: Vector2 = font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		var box := Rect2(base_pt - dim * 0.5 - Vector2(9.0, 4.0), dim + Vector2(18.0, 8.0))
		draw_rect(box, Color(0.05, 0.16, 0.44, alpha * 0.95) if is_major else Color(0.93, 0.82, 0.60, alpha * 0.95), true)
		draw_rect(box, Color(0.95, 0.74, 0.32, alpha), false, 1.8)
		_draw_outlined(font, base_pt, txt, fs, Color(ThemePalette.GILT if is_major else ThemePalette.PAPYRUS_INK, alpha), Color.TRANSPARENT, 0)

static func smooth_polyline(pts: PackedVector2Array, subdivisions: int = 2) -> PackedVector2Array:
	if pts.size() < 3 or subdivisions <= 0:
		return pts
	var cur := pts
	for _step in range(subdivisions):
		var nxt := PackedVector2Array()
		nxt.append(cur[0])
		for i in range(cur.size() - 1):
			var a: Vector2 = cur[i]
			var b: Vector2 = cur[i + 1]
			nxt.append(a.lerp(b, 0.25))
			nxt.append(a.lerp(b, 0.75))
		nxt.append(cur[cur.size() - 1])
		cur = nxt
	return cur

func _collect_path(ids: Array[StringName]) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for id in ids:
		if _hex_centers.has(id):
			pts.append(_hex_centers[id])
	return smooth_polyline(pts, 4)

func _draw_nile_system(r: float, light: Color, flooded: bool) -> void:
	var main_spine: Array[StringName] = [
		&"philae", &"kom_ombo", &"thebes", &"dendera", &"abydos",
		&"akhetaten", &"cynopolis", &"herakleopolis", &"memphis", &"athribis"
	]
	var delta_west: Array[StringName] = [&"athribis", &"sais", &"buto", &"canopus"]
	var delta_mid: Array[StringName] = [&"athribis", &"busiris", &"mendes"]
	var delta_east: Array[StringName] = [&"athribis", &"heliopolis", &"bubastis", &"tanis"]
	var branches: Array[Dictionary] = [
		{"pts": _collect_path(delta_west), "scale": 0.72},
		{"pts": _collect_path(delta_mid), "scale": 0.72},
		{"pts": _collect_path(delta_east), "scale": 0.72},
		{"pts": _collect_path(main_spine), "scale": 1.0},
	]
	var swell: float = (1.75 + 0.10 * sin(_flood_phase)) if flooded else 1.0
	# Silt bank, deep water, then a lit centre; drawn layer by layer so the branches join cleanly
	for layer in [[0.32, Color(0.13, 0.17, 0.05, 0.55)], [0.26, Color(0.10, 0.20, 0.13)], [0.22, Color(0.04, 0.22, 0.30)], [0.15, Color(0.06, 0.29, 0.38)], [0.08, Color(0.10, 0.36, 0.45)], [0.025, Color(0.50, 0.76, 0.80, 0.28)]]:
		for br in branches:
			var pts: PackedVector2Array = br["pts"]
			if pts.size() >= 2:
				draw_polyline(pts, (layer[1] as Color) * light, maxf(1.0, r * float(layer[0]) * float(br["scale"]) * swell), true)
	if flooded:
		var spine: PackedVector2Array = branches[3]["pts"]
		for idx in range(6, spine.size() - 6, 16):
			draw_arc(spine[idx], r * (0.14 + 0.04 * sin(_flood_phase + float(idx))), 0.2, PI - 0.2, 8, Color(0.80, 0.96, 1.0, 0.45 + 0.20 * sin(_flood_phase)), 1.4, true)

func _hex_polygon(center: Vector2, radius: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(6):
		var angle: float = deg_to_rad(60.0 * float(i) - 30.0)
		pts.append(center + Vector2(cos(angle), sin(angle)) * radius)
	return pts

func _draw_polyline_closed(pts: PackedVector2Array, col: Color, width: float) -> void:
	var closed := PackedVector2Array(pts)
	if pts.size() > 0:
		closed.append(pts[0])
	draw_polyline(closed, col, width, true)

func _draw_port_wave(pos: Vector2, sz: float, col: Color, thickness: float) -> void:
	# Compact two-crest maritime wave for Mediterranean and Red Sea ports
	var wave := PackedVector2Array()
	for i in range(13):
		var t := float(i) / 12.0
		wave.append(pos + Vector2((t * 2.0 - 1.0) * sz, -absf(sin(t * TAU)) * sz * 0.55))
	draw_polyline(wave, col, maxf(1.6, sz * 0.24) * thickness, true)
