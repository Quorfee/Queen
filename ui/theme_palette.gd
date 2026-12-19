# res://ui/theme_palette.gd
class_name ThemePalette
extends RefCounted

## Strict Two-Tone Color System (branding/branding.md):
##   Pale Cream:    #F2E8D8
##   Dark Espresso: #2B1D14
## Light Mode uses Espresso ink on Cream ground; Dark Mode swaps the two tokens.

const PALE_CREAM := Color(0.94902, 0.909804, 0.847059, 1.0)    # #F2E8D8
const DARK_ESPRESSO := Color(0.168627, 0.113725, 0.0784314, 1.0) # #2B1D14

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
			return g.lerp(k, 0.82) # Player 1 (Pharaoh): bold high-contrast ink fill
		1:
			return g.lerp(k, 0.56) # Player 2
		2:
			return g.lerp(k, 0.36) # Player 3
		3:
			return g.lerp(k, 0.22) # Player 4
		_:
			return g.lerp(k, 0.06) # Neutral Nome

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
	btn_normal.content_margin_left = 12
	btn_normal.content_margin_right = 12
	btn_normal.content_margin_top = 8
	btn_normal.content_margin_bottom = 8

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

	theme.set_color("font_color", "Label", k)
	theme.set_color("default_color", "RichTextLabel", k)
	return theme
