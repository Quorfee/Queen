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

enum MapLayer { FACTIONS = 0, GRANARY = 1, SACRED_RESOURCES = 2 }

const SQRT3 := 1.7320508075688772
const TAP_SLOP_PX := 14.0

var state: TurnState = null
var dark_mode: bool = false
var map_layer: MapLayer = MapLayer.FACTIONS
var selected_nome_id: StringName = &""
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
var _touch_moved: bool = false

# Expanding ring & march arrow feedback (matches animated emblem pulse)
var _flash_from_id: StringName = &""
var _flash_nome_id: StringName = &""
var _flash_timer: float = 0.0
var _pulse_phase: float = 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	resized.connect(queue_redraw)

func _process(delta: float) -> void:
	var needs_redraw := false
	if not valid_targets.is_empty() or not fortify_targets.is_empty():
		_pulse_phase = fmod(_pulse_phase + delta * 3.0, TAU)
		needs_redraw = true
	if _flash_timer > 0.0:
		_flash_timer = maxf(0.0, _flash_timer - delta)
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

func reset_camera() -> void:
	_zoom = 1.0
	_pan_offset = Vector2.ZERO
	queue_redraw()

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

func adjust_zoom(delta_factor: float) -> void:
	_zoom = clampf(_zoom * delta_factor, 0.70, 2.50)
	_clamp_pan()
	queue_redraw()

func _clamp_pan() -> void:
	var max_pan := size * 0.55 * _zoom
	_pan_offset.x = clampf(_pan_offset.x, -max_pan.x, max_pan.x)
	_pan_offset.y = clampf(_pan_offset.y, -max_pan.y, max_pan.y)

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
		else:
			var was_single_tap: bool = (_touches.size() == 1 and not _touch_moved)
			_touches.erase(st.index)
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
			_zoom = clampf(_pinch_start_zoom * (cur_dist / _pinch_start_dist), 0.70, 2.50)
			_clamp_pan()
			queue_redraw()
		accept_event()
		return

	# Desktop mouse input (ignored while active native touches exist)
	if not _touches.is_empty():
		return

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			adjust_zoom(1.12)
			accept_event()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			adjust_zoom(0.89)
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
	var scaled_r: float = _hex_radius * _zoom
	var raw_center: Vector2 = (min_pt + max_pt) * 0.5
	var view_center: Vector2 = size * 0.5 + _pan_offset

	for nome_id in raw_pts:
		var p: Vector2 = raw_pts[nome_id]
		_hex_centers[nome_id] = view_center + (p - raw_center) * scaled_r

func _draw() -> void:
	var bg_col := ThemePalette.bg(dark_mode)
	var ink_col := ThemePalette.ink(dark_mode)
	var muted_col := ThemePalette.muted_ink(dark_mode)

	draw_rect(Rect2(Vector2.ZERO, size), bg_col, true)

	if state == null:
		return

	_compute_layout()
	var r: float = _hex_radius * _zoom
	var font := ThemePalette.display_font()
	var body_font := ThemePalette.body_font()
	var season: SeasonConfig.Season = DeityRegistry.season_for_week(state.week)
	var pulse_scale: float = 0.68 + 0.07 * sin(_pulse_phase)

	# 1. Compass / region markers
	var label_size := clampi(int(r * 0.34), 10, 15)
	draw_string(font, Vector2(14, 22), "LOWER EGYPT / DELTA", HORIZONTAL_ALIGNMENT_LEFT, -1, label_size, muted_col)
	draw_string(font, Vector2(14, size.y - 10), "UPPER EGYPT / NUBIA", HORIZONTAL_ALIGNMENT_LEFT, -1, label_size, muted_col)

	# 2. Draw hex tiles
	for nome_id in state.nomes:
		if not _hex_centers.has(nome_id):
			continue
		var nome: NomeData = state.nomes[nome_id]
		var center: Vector2 = _hex_centers[nome_id]
		var pts := _hex_polygon(center, r * 0.94)

		if BoardGenerator.is_impassable(nome):
			draw_colored_polygon(pts, ThemePalette.surface(dark_mode))
			_draw_hatch(center, r * 0.62, muted_col, nome.terrain == NomeData.Terrain.IMPASSABLE_SWAMP)
			_draw_polyline_closed(pts, muted_col, 1.4)
			continue

		var fill := ThemePalette.faction_fill(nome.owner_id, dark_mode)
		var txt_col := ThemePalette.faction_text(nome.owner_id, dark_mode)
		if map_layer == MapLayer.GRANARY:
			var stressed: bool = (nome.granary <= 25 or nome.farmers < 45)
			var weight: float = 0.86 if stressed else clampf(1.0 - float(nome.granary) / 140.0, 0.08, 0.52)
			fill = bg_col.lerp(ink_col, weight)
			txt_col = bg_col if weight >= 0.48 else ink_col
		elif map_layer == MapLayer.SACRED_RESOURCES:
			var special: bool = nome.is_religious_site or nome.supplied_resource != &""
			var weight: float = 0.78 if nome.is_religious_site else (0.44 if nome.supplied_resource != &"" else 0.07)
			fill = bg_col.lerp(ink_col, weight)
			txt_col = bg_col if special and weight >= 0.44 else ink_col
		draw_colored_polygon(pts, fill)

		# Nile border inner rim (thickened during Akhet inundation)
		if nome.is_nile_border:
			var nile_width: float = 3.2 if season == SeasonConfig.Season.AKHET else 1.7
			var inner_pts := _hex_polygon(center, r * 0.80)
			_draw_polyline_closed(inner_pts, txt_col.lerp(fill, 0.45), nile_width)

		# Outer border
		var border_w: float = 1.9
		if nome_id == selected_nome_id:
			border_w = 4.4
		elif (not fortify_mode and nome_id in valid_targets) or (fortify_mode and nome_id in fortify_targets):
			border_w = 3.4
		_draw_polyline_closed(pts, ink_col, border_w)

		# Target pulse ring (attack = solid pulsing ring, fortify = inner hex frame)
		if not fortify_mode and nome_id in valid_targets:
			draw_arc(center, r * pulse_scale, 0.0, TAU, 24, txt_col, 2.3, true)
		elif fortify_mode and nome_id in fortify_targets:
			var fort_pts := _hex_polygon(center, r * pulse_scale)
			_draw_polyline_closed(fort_pts, txt_col, 2.3)

		# Landmark glyphs: Stepped Pyramid (Giza/Memphis), Sacred Diamond, or Oasis ripple
		if nome.id == &"giza" or nome.id == &"memphis":
			var p_c := center + Vector2(0, -r * 0.56)
			var pw := r * 0.22
			var ph := r * 0.16
			draw_colored_polygon(PackedVector2Array([
				p_c + Vector2(0, -ph), p_c + Vector2(pw, ph * 0.7), p_c + Vector2(-pw, ph * 0.7)
			]), txt_col)
		elif nome.is_religious_site:
			var d_c := center + Vector2(0, -r * 0.58)
			var ds := r * 0.13
			draw_colored_polygon(PackedVector2Array([
				d_c + Vector2(0, -ds), d_c + Vector2(ds, 0),
				d_c + Vector2(0, ds), d_c + Vector2(-ds, 0)
			]), txt_col)
		elif nome.terrain == NomeData.Terrain.OASIS:
			draw_arc(center + Vector2(0, -r * 0.54), r * 0.14, 0.2, PI - 0.2, 10, txt_col, 1.4, true)

		# Border nation small square marker on bottom-left
		if nome.border_nation_id != &"":
			var b_pos := center + Vector2(-r * 0.42, r * 0.34)
			var bs := maxf(3.0, r * 0.10)
			draw_rect(Rect2(b_pos - Vector2(bs, bs) * 0.5, Vector2(bs, bs)), txt_col, false, 1.5)

		# Center primary metric (Troops / Granary / Sacred+Resource code)
		var main_font_size := clampi(int(r * (0.50 if map_layer == MapLayer.FACTIONS else 0.40)), 10, 24)
		var main_str := str(nome.troops)
		var sub_str := ThemePalette.faction_sigil(nome.owner_id)
		if map_layer == MapLayer.GRANARY:
			main_str = "G%d" % nome.granary
			sub_str = "F%d%s" % [nome.farmers, "!" if (nome.granary <= 25 or nome.farmers < 45) else ""]
		elif map_layer == MapLayer.SACRED_RESOURCES:
			var r_code := _resource_code(nome.supplied_resource)
			if nome.is_religious_site and r_code != "":
				main_str = "R%d" % nome.religious_value
				sub_str = r_code
			elif nome.is_religious_site:
				main_str = "R%d" % nome.religious_value
				sub_str = "SAC"
			elif r_code != "":
				main_str = r_code
				sub_str = "F%d" % nome.base_fertility
			else:
				main_str = "%d" % nome.base_fertility
				sub_str = ThemePalette.faction_sigil(nome.owner_id)

		var t_size := font.get_string_size(main_str, HORIZONTAL_ALIGNMENT_CENTER, -1, main_font_size)
		draw_string(font, center + Vector2(-t_size.x * 0.5, t_size.y * 0.25), main_str, HORIZONTAL_ALIGNMENT_LEFT, -1, main_font_size, txt_col)

		if sub_str != "":
			var sig_size := clampi(int(r * 0.27), 8, 12)
			var s_dim := font.get_string_size(sub_str, HORIZONTAL_ALIGNMENT_CENTER, -1, sig_size)
			draw_string(font, center + Vector2(-s_dim.x * 0.5, r * 0.56), sub_str, HORIZONTAL_ALIGNMENT_LEFT, -1, sig_size, txt_col)

		# Abbreviated Nome label
		if r >= 27.0:
			var nm_size := clampi(int(r * 0.23), 7, 11)
			var short_name := nome.display_name.left(8)
			var n_dim := body_font.get_string_size(short_name, HORIZONTAL_ALIGNMENT_CENTER, -1, nm_size)
			draw_string(body_font, center + Vector2(-n_dim.x * 0.5, -r * 0.28), short_name, HORIZONTAL_ALIGNMENT_LEFT, -1, nm_size, txt_col)

		# Low-granary / famine warning dot on bottom-right
		if nome.owner_id >= 0 and (nome.granary <= 20 or nome.farmers < 40):
			draw_circle(center + Vector2(r * 0.42, r * 0.36), maxf(3.0, r * 0.10), txt_col)

	# 3. Nile River spine
	_draw_nile_hint(r, ink_col, bg_col, season == SeasonConfig.Season.AKHET)

	# 4. Animated march/attack arrow and heroic expanding shockwave ring
	if _flash_timer > 0.0 and _hex_centers.has(_flash_nome_id):
		var progress: float = clampf(1.0 - (_flash_timer / 0.75), 0.0, 1.0)
		var ring_col := ink_col
		ring_col.a = clampf(1.0 - progress, 0.0, 1.0)
		var dst_pt: Vector2 = _hex_centers[_flash_nome_id]

		if _flash_from_id != &"" and _hex_centers.has(_flash_from_id):
			var src_pt: Vector2 = _hex_centers[_flash_from_id]
			var tip_pt: Vector2 = src_pt.lerp(dst_pt, minf(1.0, progress * 1.6))
			draw_line(src_pt, tip_pt, ring_col, maxf(2.5, r * 0.10), true)
			var dir := (dst_pt - src_pt).normalized()
			var perp := Vector2(-dir.y, dir.x)
			var head_len := r * 0.28
			draw_colored_polygon(PackedVector2Array([
				tip_pt,
				tip_pt - dir * head_len + perp * (head_len * 0.55),
				tip_pt - dir * head_len - perp * (head_len * 0.55),
			]), ring_col)

		var ring_r: float = r * (0.45 + progress * 0.95)
		draw_arc(dst_pt, ring_r, 0.0, TAU, 32, ring_col, 3.2, true)

func _draw_nile_hint(r: float, ink_col: Color, bg_col: Color, flooded: bool) -> void:
	var spine: Array[StringName] = [
		&"mendes", &"busiris", &"athribis", &"memphis", &"herakleopolis",
		&"cynopolis", &"akhetaten", &"abydos", &"dendera", &"thebes", &"kom_ombo", &"philae"
	]
	var pts := PackedVector2Array()
	for id in spine:
		if _hex_centers.has(id):
			pts.append(_hex_centers[id])
	if pts.size() >= 2:
		var river_col := ink_col.lerp(bg_col, 0.55)
		river_col.a = 0.48 if flooded else 0.24
		draw_polyline(pts, river_col, maxf(2.5, r * (0.14 if flooded else 0.08)), true)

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

func _draw_hatch(center: Vector2, half: float, col: Color, is_swamp: bool) -> void:
	for i in range(-2, 3):
		var offset: float = float(i) * (half * 0.38)
		if is_swamp:
			draw_line(center + Vector2(-half * 0.7, offset), center + Vector2(half * 0.7, offset), col, 1.3, true)
		else:
			draw_line(center + Vector2(offset - half * 0.4, -half * 0.45), center + Vector2(offset + half * 0.4, half * 0.45), col, 1.3, true)
