# res://ui/theme_palette.gd
class_name ThemePalette
extends RefCounted

## Colours, type and surfaces.
## Brand colours (cream and espresso, branding/branding.md) are used only by the splash,
## the About screen and the icon, through bg() / ink() and build_brand_theme().
## Every other screen uses build_theme(): papyrus sheets, gilded stone and lapis buttons.
##   Display Font:  Cinzel (OFL, assets/fonts/Cinzel-Variable.ttf)
##   Body Font:     Inter (OFL, assets/fonts/Inter-Variable.ttf)

const PALE_CREAM := Color(0.94902, 0.909804, 0.847059, 1.0)      # #F2E8D8
const DARK_ESPRESSO := Color(0.168627, 0.113725, 0.0784314, 1.0) # #2B1D14

const DISPLAY_FONT_PATH := "res://assets/fonts/Cinzel-Variable.ttf"
const BODY_FONT_PATH := "res://assets/fonts/Inter-Variable.ttf"

const PAPYRUS_INK := Color(0.155, 0.085, 0.035)
const PAPYRUS_MUTED := Color(0.36, 0.235, 0.12)
const OCHRE_RED := Color(0.50, 0.125, 0.055)
const GILT := Color(0.98, 0.86, 0.56)
const NIGHT_INK := Color(0.09, 0.045, 0.02)

const ART_DIR := "res://assets/art/"
const PRIMARY_BUTTON := &"PrimaryButton"
const TITLE_LABEL := &"TitleLabel"
const HUD_PANEL := &"HudPanel"
const MAP_BUTTON := &"MapButton"
const HEADING_LABEL := &"HeadingLabel"
const TAB_BUTTON := &"TabButton"
const BACKDROP_LABEL := &"BackdropLabel"

## The one action each screen steers towards; these get the lapis and gold button.
const PRIMARY_BUTTON_NAMES: Array[StringName] = [
	&"StartBtn", &"NewReignBtn", &"EndTurnBtn", &"TakeCommandBtn", &"PlayAgainBtn", &"SaveAndMenuBtn", &"EndTurnAutoBtn",
]

static var _skin_cache: Dictionary = {}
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

## Faction enamels: lapis, carnelian, malachite, amethyst, and limestone for unclaimed Nomes.
static func faction_fill(owner_id: int, _dark_mode: bool = false) -> Color:
	match owner_id:
		0:
			return Color(0.16, 0.36, 0.78)
		1:
			return Color(0.80, 0.22, 0.14)
		2:
			return Color(0.10, 0.56, 0.32)
		3:
			return Color(0.54, 0.22, 0.68)
		_:
			return Color(0.88, 0.78, 0.60)

static func faction_text(owner_id: int, _dark_mode: bool = false) -> Color:
	return Color(1.0, 0.96, 0.86) if (owner_id >= 0 and owner_id <= 3) else PAPYRUS_INK

static func faction_sigil(owner_id: int) -> String:
	match owner_id:
		0: return "I"
		1: return "II"
		2: return "III"
		3: return "IV"
		_: return ""

## Flat two-colour theme for the splash and About screens only.
static func build_brand_theme(dark_mode: bool) -> Theme:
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
	# In-match panels sit tighter so the map keeps its height on short phones
	theme.set_type_variation(HUD_PANEL, "PanelContainer")
	theme.set_stylebox("panel", HUD_PANEL, papyrus_box(dark_mode, 14.0, 8.0))
	theme.set_stylebox("panel", "PopupMenu", pop_sb)
	theme.set_color("font_color", "PopupMenu", k)
	theme.set_color("font_hover_color", "PopupMenu", g)

	theme.set_color("font_color", "Label", k)
	theme.set_font("font", "Label", b_font)
	theme.set_color("default_color", "RichTextLabel", k)
	theme.set_font("normal_font", "RichTextLabel", b_font)
	theme.set_font("bold_font", "RichTextLabel", d_font)
	return theme

## Loads a painted surface and shrinks its nominal size by `density`, so nine-patch borders
## stay sharp on high-density phone screens.
static func _skin_texture(file: String, density: float) -> Texture2D:
	if _skin_cache.has(file):
		return _skin_cache[file]
	var tex := load(ART_DIR + file) as Texture2D
	if tex != null:
		var img := tex.get_image()
		if img != null and not img.is_empty():
			var hi := ImageTexture.create_from_image(img)
			hi.set_size_override(Vector2i(Vector2(img.get_size()) / density))
			tex = hi
	_skin_cache[file] = tex
	return tex

static func _skin_box(file: String, density: float, patch: float, pad_x: float, pad_y: float, bleed: float) -> StyleBoxTexture:
	var sb := StyleBoxTexture.new()
	sb.texture = _skin_texture(file, density)
	sb.set_texture_margin_all(patch)
	sb.set_expand_margin_all(bleed)
	sb.content_margin_left = pad_x
	sb.content_margin_right = pad_x
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb

static func papyrus_box(dark_mode: bool, pad_x: float = 16.0, pad_y: float = 12.0) -> StyleBoxTexture:
	var sb := _skin_box("papyrus.webp", 2.0, 30.0, pad_x, pad_y, 8.0)
	if dark_mode:
		sb.modulate_color = Color(0.86, 0.80, 0.76)
	return sb

static func _button_box(file: String) -> StyleBoxTexture:
	return _skin_box(file, 3.0, 17.0, 12.0, 6.0, 3.0)

static func build_theme(dark_mode: bool) -> Theme:
	var theme := Theme.new()
	var d_font := display_font()
	var b_font := body_font()
	theme.default_font = b_font
	theme.default_font_size = 15

	theme.set_stylebox("panel", "PanelContainer", papyrus_box(dark_mode))
	theme.set_stylebox("panel", "PopupMenu", papyrus_box(dark_mode, 16.0, 14.0))
	theme.set_stylebox("hover", "PopupMenu", _button_box("btn_lapis.webp"))
	theme.set_constant("v_separation", "PopupMenu", 12)
	theme.set_color("font_color", "PopupMenu", PAPYRUS_INK)
	theme.set_color("font_hover_color", "PopupMenu", GILT)
	theme.set_font("font", "PopupMenu", d_font)

	theme.set_type_variation(PRIMARY_BUTTON, "Button")
	for ctrl: StringName in [&"Button", &"OptionButton", PRIMARY_BUTTON]:
		var primary: bool = ctrl == PRIMARY_BUTTON
		var base := "btn_lapis" if primary else "btn_stone"
		var text_col := GILT if primary else PAPYRUS_INK
		theme.set_stylebox("normal", ctrl, _button_box(base + ".webp"))
		theme.set_stylebox("hover", ctrl, _button_box(base + "_hover.webp"))
		theme.set_stylebox("focus", ctrl, StyleBoxEmpty.new())
		theme.set_stylebox("pressed", ctrl, _button_box(base + "_pressed.webp"))
		theme.set_stylebox("disabled", ctrl, _button_box(base + "_disabled.webp"))
		theme.set_color("font_color", ctrl, text_col)
		theme.set_color("font_hover_color", ctrl, Color(1.0, 0.95, 0.76) if primary else PAPYRUS_INK)
		theme.set_color("font_focus_color", ctrl, text_col)
		theme.set_color("font_pressed_color", ctrl, GILT)
		theme.set_color("font_hover_pressed_color", ctrl, GILT)
		theme.set_color("font_disabled_color", ctrl, Color(0.90, 0.88, 0.84, 0.85) if primary else Color(PAPYRUS_INK, 0.55))
		theme.set_font("font", ctrl, d_font)
		theme.set_font_size("font_size", ctrl, 16 if primary else 14)

	# Buttons floating over the map stay compact
	theme.set_type_variation(MAP_BUTTON, "Button")
	for state_name in ["normal", "hover", "pressed", "disabled"]:
		var compact := theme.get_stylebox(state_name, "Button").duplicate() as StyleBoxTexture
		compact.content_margin_left = 6.0
		compact.content_margin_right = 6.0
		compact.content_margin_top = 1.0
		compact.content_margin_bottom = 1.0
		theme.set_stylebox(state_name, MAP_BUTTON, compact)
	theme.set_font_size("font_size", MAP_BUTTON, 12)

	# Tabs disable the open tab, so that state has to read as "selected", not "unavailable"
	theme.set_type_variation(TAB_BUTTON, "Button")
	theme.set_stylebox("disabled", TAB_BUTTON, _button_box("btn_stone_pressed.webp"))
	theme.set_color("font_disabled_color", TAB_BUTTON, GILT)

	var field := _skin_box("field.webp", 3.0, 17.0, 14.0, 8.0, 3.0)
	theme.set_stylebox("normal", "LineEdit", field)
	theme.set_stylebox("focus", "LineEdit", field)
	theme.set_color("font_color", "LineEdit", PAPYRUS_INK)
	theme.set_color("font_placeholder_color", "LineEdit", Color(PAPYRUS_MUTED, 0.85))
	theme.set_color("caret_color", "LineEdit", OCHRE_RED)
	theme.set_font("font", "LineEdit", b_font)

	theme.set_color("font_color", "Label", PAPYRUS_INK)
	theme.set_font("font", "Label", b_font)
	theme.set_color("default_color", "RichTextLabel", PAPYRUS_INK)
	theme.set_font("normal_font", "RichTextLabel", b_font)
	theme.set_font("bold_font", "RichTextLabel", d_font)

	theme.set_type_variation(TITLE_LABEL, "Label")
	theme.set_color("font_color", TITLE_LABEL, OCHRE_RED)
	theme.set_font("font", TITLE_LABEL, d_font)
	theme.set_font_size("font_size", TITLE_LABEL, 21)

	theme.set_type_variation(HEADING_LABEL, "Label")
	theme.set_color("font_color", HEADING_LABEL, OCHRE_RED)
	theme.set_font("font", HEADING_LABEL, d_font)
	theme.set_font_size("font_size", HEADING_LABEL, 16)

	# Text that sits straight on the scenery rather than on papyrus
	theme.set_type_variation(BACKDROP_LABEL, "Label")
	theme.set_color("font_color", BACKDROP_LABEL, Color(1.0, 0.95, 0.82))
	theme.set_color("font_outline_color", BACKDROP_LABEL, Color(NIGHT_INK, 0.85))
	theme.set_constant("outline_size", BACKDROP_LABEL, 5)

	var grabber := StyleBoxFlat.new()
	grabber.bg_color = Color(0.55, 0.36, 0.14, 0.85)
	grabber.set_corner_radius_all(4)
	grabber.content_margin_left = 7
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.30, 0.18, 0.07, 0.16)
	track.set_corner_radius_all(4)
	track.content_margin_left = 7
	theme.set_stylebox("scroll", "VScrollBar", track)
	for grab_state in ["grabber", "grabber_highlight", "grabber_pressed"]:
		theme.set_stylebox(grab_state, "VScrollBar", grabber)
	return theme

## Gives titles, primary buttons and labels that lie directly on the scenery their style,
## so scenes only need plain Label, Button and PanelContainer nodes.
static func dress(node: Node, on_papyrus: bool = false) -> void:
	if node is AboutOverlay:
		return
	var papyrus := on_papyrus or node is PanelContainer
	if node is Label and (node as Label).theme_type_variation == &"":
		if String(node.name).ends_with("Title"):
			(node as Label).theme_type_variation = TITLE_LABEL if papyrus else BACKDROP_LABEL
		elif not papyrus:
			(node as Label).theme_type_variation = BACKDROP_LABEL
	elif node is Button and node.name in PRIMARY_BUTTON_NAMES:
		(node as Button).theme_type_variation = PRIMARY_BUTTON
	elif node is Button and String(node.name).begins_with("Tab"):
		(node as Button).theme_type_variation = TAB_BUTTON
	elif node is Button and node.get_parent().name in [&"MapTools", &"ZoomControls"]:
		(node as Button).theme_type_variation = MAP_BUTTON
	elif node is PanelContainer and (node.name == &"TopBar" or node.name == &"CommandPanel"):
		(node as PanelContainer).theme_type_variation = HUD_PANEL
	for child in node.get_children():
		dress(child, papyrus)
