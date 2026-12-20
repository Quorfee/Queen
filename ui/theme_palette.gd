# res://ui/theme_palette.gd
class_name ThemePalette
extends RefCounted

## Strict Two-Tone Color & Typography System (branding/branding.md):
##   Pale Cream:    #F2E8D8
##   Dark Espresso: #2B1D14
##   Display Font:  Cinzel (OFL, assets/fonts/Cinzel-Variable.ttf)
##   Body Font:     Inter (OFL, assets/fonts/Inter-Variable.ttf)

const PALE_CREAM := Color(0.94902, 0.909804, 0.847059, 1.0)      # #F2E8D8
const DARK_ESPRESSO := Color(0.168627, 0.113725, 0.0784314, 1.0) # #2B1D14

const DISPLAY_FONT_PATH := "res://assets/fonts/Cinzel-Variable.ttf"
const BODY_FONT_PATH := "res://assets/fonts/Inter-Variable.ttf"

static var _cached_display_font: Font = null
static var _cached_body_font: Font = null

static func display_font() -> Font:
	if _cached_display_font == null:
		var base := load(DISPLAY_FONT_PATH) as FontFile
		if base != null:
			var fv := FontVariation.new()
			fv.base_font = base
			fv.variation_opentype = {&"wght": 700}
			_cached_display_font = fv
		else:
			_cached_display_font = ThemeDB.fallback_font
	return _cached_display_font

static func body_font() -> Font:
	if _cached_body_font == null:
		var base := load(BODY_FONT_PATH) as FontFile
		if base != null:
			var fv := FontVariation.new()
			fv.base_font = base
			fv.variation_opentype = {&"wght": 500}
			_cached_body_font = fv
		else:
			_cached_body_font = ThemeDB.fallback_font
	return _cached_body_font

static func bg(dark_mode: bool) -> Color:
	return DARK_ESPRESSO if dark_mode else PALE_CREAM

static func ink(dark_mode: bool) -> Color:
	return PALE_CREAM if dark_mode else DARK_ESPRESSO

static func surface(dark_mode: bool) -> Color:
	return bg(dark_mode).lerp(ink(dark_mode), 0.08)

static func surface_alt(dark_mode: bool) -> Color:
	return bg(dark_mode).lerp(ink(dark_mode), 0.16)

static func muted_ink(dark_mode: bool) -> Color:
	return bg(dark_mode).lerp(ink(dark_mode), 0.58)

## Pure two-tone faction fills derived strictly by blending bg and ink
## (differentiated further by Roman numeral sigils & border rings on the hex map).
static func faction_fill(owner_id: int, dark_mode: bool) -> Color:
	var g := bg(dark_mode)
	var k := ink(dark_mode)
	match owner_id:
		0:
			return g.lerp(k, 0.82)
		1:
			return g.lerp(k, 0.56)
		2:
			return g.lerp(k, 0.36)
		3:
			return g.lerp(k, 0.22)
		_:
			return g.lerp(k, 0.06)

static func faction_text(owner_id: int, dark_mode: bool) -> Color:
	return bg(dark_mode) if (owner_id == 0 or owner_id == 1) else ink(dark_mode)

static func faction_sigil(owner_id: int) -> String:
	match owner_id:
		0: return "I"
		1: return "II"
		2: return "III"
		3: return "IV"
		_: return ""

static func build_theme(dark_mode: bool) -> Theme:
	var theme := Theme.new()
	var g := bg(dark_mode)
	var k := ink(dark_mode)
	var s := surface(dark_mode)
	var sa := surface_alt(dark_mode)
	var d_font := display_font()
	var b_font := body_font()

	theme.default_font = b_font
	theme.default_font_size = 15

	# Panel style
	var panel_sb := StyleBoxFlat.new()
	panel_sb.bg_color = s
	panel_sb.border_color = k
	panel_sb.set_border_width_all(2)
	panel_sb.set_corner_radius_all(8)
	panel_sb.content_margin_left = 14
	panel_sb.content_margin_right = 14
	panel_sb.content_margin_top = 10
	panel_sb.content_margin_bottom = 10
	theme.set_stylebox("panel", "PanelContainer", panel_sb)

	# Button normal / hover / pressed / disabled
	var btn_normal := StyleBoxFlat.new()
	btn_normal.bg_color = g
	btn_normal.border_color = k
	btn_normal.set_border_width_all(2)
	btn_normal.set_corner_radius_all(6)
	btn_normal.content_margin_left = 10
	btn_normal.content_margin_right = 10
	btn_normal.content_margin_top = 7
	btn_normal.content_margin_bottom = 7

	var btn_hover := btn_normal.duplicate() as StyleBoxFlat
	btn_hover.bg_color = sa

	var btn_pressed := btn_normal.duplicate() as StyleBoxFlat
	btn_pressed.bg_color = k

	var btn_disabled := btn_normal.duplicate() as StyleBoxFlat
	btn_disabled.bg_color = s
	btn_disabled.border_color = muted_ink(dark_mode)

	for ctrl in ["Button", "OptionButton"]:
		theme.set_stylebox("normal", ctrl, btn_normal)
		theme.set_stylebox("hover", ctrl, btn_hover)
		theme.set_stylebox("focus", ctrl, btn_hover)
		theme.set_stylebox("pressed", ctrl, btn_pressed)
		theme.set_stylebox("disabled", ctrl, btn_disabled)
		theme.set_color("font_color", ctrl, k)
		theme.set_color("font_hover_color", ctrl, k)
		theme.set_color("font_focus_color", ctrl, k)
		theme.set_color("font_pressed_color", ctrl, g)
		theme.set_color("font_disabled_color", ctrl, muted_ink(dark_mode))
		theme.set_font("font", ctrl, d_font)
		theme.set_font_size("font_size", ctrl, 14)

	# LineEdit (custom seed input)
	var le_sb := btn_normal.duplicate() as StyleBoxFlat
	le_sb.bg_color = g
	theme.set_stylebox("normal", "LineEdit", le_sb)
	theme.set_stylebox("focus", "LineEdit", btn_hover)
	theme.set_color("font_color", "LineEdit", k)
	theme.set_color("font_placeholder_color", "LineEdit", muted_ink(dark_mode))
	theme.set_color("caret_color", "LineEdit", k)
	theme.set_font("font", "LineEdit", b_font)

	# PopupMenu (OptionButton dropdowns)
	var pop_sb := panel_sb.duplicate() as StyleBoxFlat
	pop_sb.bg_color = g
	theme.set_stylebox("panel", "PopupMenu", pop_sb)
	theme.set_color("font_color", "PopupMenu", k)
	theme.set_color("font_hover_color", "PopupMenu", g)

	theme.set_color("font_color", "Label", k)
	theme.set_font("font", "Label", b_font)
	theme.set_color("default_color", "RichTextLabel", k)
	theme.set_font("normal_font", "RichTextLabel", b_font)
	theme.set_font("bold_font", "RichTextLabel", d_font)
	return theme
