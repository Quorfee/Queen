# res://ui/season_timeline_bar.gd
class_name SeasonTimelineBar
extends Control

## Compact 52-week Nile Seasonal Calendar Bar (Akhet 1-17, Peret 18-34, Shemu 35-52)
## with raid/famine checkpoint ticks and live milestone readout in strict two-tone ink.

const TOTAL_WEEKS := 52
const AKHET_END := 17
const PERET_END := 34
const RAID_WEEKS: Array[int] = [40, 48]
const FAMINE_WEEKS: Array[int] = [44, 52]

var current_week: int = 18
var current_year: int = 1
var dark_mode: bool = false

func _ready() -> void:
	custom_minimum_size = Vector2(0, 26)
	resized.connect(queue_redraw)

func set_calendar(year: int, week: int) -> void:
	current_year = maxi(1, year)
	current_week = clampi(week, 1, TOTAL_WEEKS)
	queue_redraw()

func set_dark_mode(enabled: bool) -> void:
	dark_mode = enabled
	queue_redraw()

static func week_progress_ratio(week: int) -> float:
	var w: int = clampi(week, 1, TOTAL_WEEKS)
	return (float(w) - 0.5) / float(TOTAL_WEEKS)

static func describe_next_milestone(week: int) -> String:
	var w: int = clampi(week, 1, TOTAL_WEEKS)
	if w <= AKHET_END:
		var rem: int = (AKHET_END + 1) - w
		return "Nile Flooded · Peret in %dw" % rem
	if w <= PERET_END:
		var rem: int = (PERET_END + 1) - w
		return "Growth · Shemu in %dw" % rem
	if w < 40:
		return "Harvest · Raid check Wk 40"
	if w == 40:
		return "Shemu Raid Check (Wk 40)"
	if w < 44:
		return "Harvest · Famine check Wk 44"
	if w == 44:
		return "Shemu Famine Check (Wk 44)"
	if w < 48:
		return "Harvest · Raid check Wk 48"
	if w == 48:
		return "Shemu Raid Check (Wk 48)"
	if w < 52:
		return "Harvest · Famine check Wk 52"
	return "Year-End Famine Check (Wk 52)"

func _draw() -> void:
	if size.x < 40.0 or size.y < 14.0:
		return

	var bg_col := ThemePalette.bg(dark_mode)
	var ink_col := ThemePalette.ink(dark_mode)
	var surface_col := ThemePalette.surface(dark_mode)
	var muted_col := ThemePalette.muted_ink(dark_mode)
	var body_font := ThemePalette.body_font()

	var bar_h: float = minf(16.0, size.y - 6.0)
	var bar_y: float = (size.y - bar_h) * 0.5
	var label_w: float = clampf(size.x * 0.34, 130.0, 210.0) if size.x >= 360.0 else 0.0
	var track_w: float = maxf(60.0, size.x - label_w - (8.0 if label_w > 0.0 else 0.0))
	var track_rect := Rect2(0.0, bar_y, track_w, bar_h)

	var cur_season: SeasonConfig.Season = DeityRegistry.season_for_week(current_week)

	# Three seasonal segments proportional to 52 weeks
	var segments: Array[Dictionary] = [
		{"season": SeasonConfig.Season.AKHET, "name": "AKHET", "start": 0.0, "end": float(AKHET_END) / float(TOTAL_WEEKS)},
		{"season": SeasonConfig.Season.PERET, "name": "PERET", "start": float(AKHET_END) / float(TOTAL_WEEKS), "end": float(PERET_END) / float(TOTAL_WEEKS)},
		{"season": SeasonConfig.Season.SHEMU, "name": "SHEMU", "start": float(PERET_END) / float(TOTAL_WEEKS), "end": 1.0},
	]

	for seg in segments:
		var sx: float = track_rect.position.x + float(seg["start"]) * track_rect.size.x
		var sw: float = (float(seg["end"]) - float(seg["start"])) * track_rect.size.x
		var seg_rect := Rect2(sx, bar_y, sw, bar_h)
		var is_active: bool = (seg["season"] == cur_season)

		var seg_fill := bg_col.lerp(ink_col, 0.22 if is_active else 0.06)
		draw_rect(seg_rect, seg_fill, true)

		# Subtle diagonal flood wave hash inside Akhet segment
		if seg["season"] == SeasonConfig.Season.AKHET:
			var wave_col := ink_col
			wave_col.a = 0.24 if is_active else 0.12
			var step_x: float = 10.0
			var x_pos: float = sx + 4.0
			while x_pos < sx + sw - 4.0:
				draw_line(Vector2(x_pos, bar_y + bar_h - 3.0), Vector2(x_pos + 4.0, bar_y + 3.0), wave_col, 1.0, true)
				x_pos += step_x

		draw_rect(seg_rect, ink_col if is_active else muted_col, false, 1.6 if is_active else 1.0)

		var seg_font_size := 10
		var lbl: String = String(seg["name"])
		var l_size := body_font.get_string_size(lbl, HORIZONTAL_ALIGNMENT_CENTER, -1, seg_font_size)
		if sw > l_size.x + 8.0:
			draw_string(
				body_font,
				Vector2(sx + (sw - l_size.x) * 0.5, bar_y + bar_h * 0.5 + l_size.y * 0.26),
				lbl,
				HORIZONTAL_ALIGNMENT_LEFT,
				-1,
				seg_font_size,
				ink_col if is_active else muted_col
			)

	# Shemu checkpoint ticks: hollow square for Raid weeks (40, 48), filled dot for Famine weeks (44, 52)
	for rw in RAID_WEEKS:
		var rx: float = track_rect.position.x + week_progress_ratio(rw) * track_rect.size.x
		draw_rect(Rect2(rx - 2.5, bar_y - 3.0, 5.0, 5.0), surface_col, true)
		draw_rect(Rect2(rx - 2.5, bar_y - 3.0, 5.0, 5.0), ink_col, false, 1.2)
	for fw in FAMINE_WEEKS:
		var fx: float = track_rect.position.x + week_progress_ratio(fw) * track_rect.size.x
		draw_circle(Vector2(fx, bar_y + bar_h + 1.0), 2.8, ink_col)

	# Current week vertical cursor & pill cap
	var cur_x: float = track_rect.position.x + week_progress_ratio(current_week) * track_rect.size.x
	draw_line(Vector2(cur_x, bar_y - 3.0), Vector2(cur_x, bar_y + bar_h + 3.0), ink_col, 2.8, true)
	draw_colored_polygon(PackedVector2Array([
		Vector2(cur_x - 4.5, bar_y - 4.5),
		Vector2(cur_x + 4.5, bar_y - 4.5),
		Vector2(cur_x, bar_y + 1.5),
	]), ink_col)

	# Right-side milestone readout when wide enough
	if label_w > 0.0:
		var m_text := describe_next_milestone(current_week)
		var m_font_size := 11
		var m_dim := body_font.get_string_size(m_text, HORIZONTAL_ALIGNMENT_RIGHT, -1, m_font_size)
		var text_x: float = maxf(track_w + 8.0, size.x - m_dim.x)
		draw_string(
			body_font,
			Vector2(text_x, bar_y + bar_h * 0.5 + m_dim.y * 0.26),
			m_text,
			HORIZONTAL_ALIGNMENT_LEFT,
			int(label_w),
			m_font_size,
			muted_col
		)
