# res://scenes/board_view.gd
class_name BoardView
extends Control

## Tap-first interactive 42-Nome hex board renderer.
## Supports both Android touch (tap, drag pan) and Windows desktop (click, wheel zoom, right/middle drag).

signal nome_selected(nome_id: StringName)
signal attack_requested(from_id: StringName, to_id: StringName)

const SQRT3 := 1.7320508075688772

var state: TurnState = null
var dark_mode: bool = false
var selected_nome_id: StringName = &""
var valid_targets: Array[StringName] = []

var _hex_radius: float = 38.0
var _zoom: float = 1.0
var _pan_offset: Vector2 = Vector2.ZERO
var _dragging: bool = false
var _drag_moved: bool = false
var _drag_start: Vector2 = Vector2.ZERO
var _pan_start: Vector2 = Vector2.ZERO
var _hex_centers: Dictionary = {} # StringName -> Vector2 (screen space)

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	resized.connect(queue_redraw)

func set_state(new_state: TurnState) -> void:
	state = new_state
	queue_redraw()

func set_dark_mode(enabled: bool) -> void:
	dark_mode = enabled
	queue_redraw()

func set_selection(nome_id: StringName, targets: Array[StringName]) -> void:
	selected_nome_id = nome_id
	valid_targets = targets
	queue_redraw()

func reset_camera() -> void:
	_zoom = 1.0
	_pan_offset = Vector2.ZERO
	queue_redraw()

func adjust_zoom(delta_factor: float) -> void:
	_zoom = clampf(_zoom * delta_factor, 0.65, 2.4)
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if state == null:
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

	elif event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		var delta: Vector2 = mm.position - _drag_start
		if delta.length() > 10.0:
			_drag_moved = true
		if _drag_moved:
			_pan_offset = _pan_start + delta
			queue_redraw()
		accept_event()

func _handle_tap(pos: Vector2) -> void:
	var hit_id: StringName = _pick_hex_at(pos)
	if hit_id == &"":
		selected_nome_id = &""
		valid_targets.clear()
		nome_selected.emit(&"")
		queue_redraw()
		return

	if selected_nome_id != &"" and hit_id in valid_targets:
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
	var font := ThemeDB.fallback_font
	var season: SeasonConfig.Season = DeityRegistry.season_for_week(state.week)

	# 1. Draw subtle compass/region header labels
	var label_size := clampi(int(r * 0.34), 10, 16)
	draw_string(font, Vector2(14, 22), "LOWER EGYPT / DELTA", HORIZONTAL_ALIGNMENT_LEFT, -1, label_size, muted_col)
	draw_string(font, Vector2(14, size.y - 12), "UPPER EGYPT / NUBIA", HORIZONTAL_ALIGNMENT_LEFT, -1, label_size, muted_col)

	# 2. Draw all hexes
	for nome_id in state.nomes:
		if not _hex_centers.has(nome_id):
			continue
		var nome: NomeData = state.nomes[nome_id]
		var center: Vector2 = _hex_centers[nome_id]
		var pts := _hex_polygon(center, r * 0.94)

		if BoardGenerator.is_impassable(nome):
			# Impassable Desert / Swamp rendered with hatched two-tone texture
			draw_colored_polygon(pts, ThemePalette.surface(dark_mode))
			_draw_hatch(center, r * 0.62, muted_col, nome.terrain == NomeData.Terrain.IMPASSABLE_SWAMP)
			_draw_polyline_closed(pts, muted_col, 1.5)
			continue

		var fill := ThemePalette.faction_fill(nome.owner_id, dark_mode)
		var txt_col := ThemePalette.faction_text(nome.owner_id, dark_mode)
		draw_colored_polygon(pts, fill)

		# Nile border wave indicator along inner rim
		if nome.is_nile_border:
			var nile_width: float = 3.2 if season == SeasonConfig.Season.AKHET else 1.8
			var inner_pts := _hex_polygon(center, r * 0.80)
			_draw_polyline_closed(inner_pts, txt_col.lerp(fill, 0.45), nile_width)

		# Outer hex border
		var border_w: float = 2.0
		if nome_id == selected_nome_id:
			border_w = 4.2
		elif nome_id in valid_targets:
			border_w = 3.4
		_draw_polyline_closed(pts, ink_col, border_w)

		# Target highlight ring for valid attack targets
		if nome_id in valid_targets:
			draw_arc(center, r * 0.72, 0.0, TAU, 24, txt_col, 2.2, true)

		# Religious temple diamond pip at top of hex
		if nome.is_religious_site:
			var d_c := center + Vector2(0, -r * 0.58)
			var ds := r * 0.13
			draw_colored_polygon(PackedVector2Array([
				d_c + Vector2(0, -ds), d_c + Vector2(ds, 0),
				d_c + Vector2(0, ds), d_c + Vector2(-ds, 0)
			]), txt_col)

		# Troop count centered prominently
		var troop_font_size := clampi(int(r * 0.50), 11, 24)
		var troop_str := str(nome.troops)
		var t_size := font.get_string_size(troop_str, HORIZONTAL_ALIGNMENT_CENTER, -1, troop_font_size)
		draw_string(font, center + Vector2(-t_size.x * 0.5, t_size.y * 0.25), troop_str, HORIZONTAL_ALIGNMENT_LEFT, -1, troop_font_size, txt_col)

		# Faction sigil (I..IV) & abbreviated name when zoom permits
		var sigil := ThemePalette.faction_sigil(nome.owner_id)
		if sigil != "":
			var sig_size := clampi(int(r * 0.28), 8, 13)
			var s_dim := font.get_string_size(sigil, HORIZONTAL_ALIGNMENT_CENTER, -1, sig_size)
			draw_string(font, center + Vector2(-s_dim.x * 0.5, r * 0.56), sigil, HORIZONTAL_ALIGNMENT_LEFT, -1, sig_size, txt_col)

		if r >= 28.0:
			var nm_size := clampi(int(r * 0.23), 7, 11)
			var short_name := nome.display_name.left(8)
			var n_dim := font.get_string_size(short_name, HORIZONTAL_ALIGNMENT_CENTER, -1, nm_size)
			draw_string(font, center + Vector2(-n_dim.x * 0.5, -r * 0.28), short_name, HORIZONTAL_ALIGNMENT_LEFT, -1, nm_size, txt_col)

		# Low-granary / famine warning dot on bottom-right
		if nome.owner_id >= 0 and (nome.granary <= 20 or nome.farmers < 40):
			draw_circle(center + Vector2(r * 0.42, r * 0.36), maxf(3.0, r * 0.10), txt_col)

	# 3. Draw Nile River spine connecting fertile Nile Nomes north-to-south
	_draw_nile_hint(r, ink_col, bg_col, season == SeasonConfig.Season.AKHET)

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
		river_col.a = 0.45 if flooded else 0.24
		draw_polyline(pts, river_col, maxf(2.5, r * (0.14 if flooded else 0.08)), true)

func _hex_polygon(center: Vector2, radius: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(6):
		var angle: float = deg_to_rad(60.0 * float(i) - 30.0) # Pointy-top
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
