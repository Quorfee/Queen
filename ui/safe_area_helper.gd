# res://ui/safe_area_helper.gd
class_name SafeAreaHelper
extends RefCounted

## Computes and applies display cutout / notch / navigation-bar safe-area margins
## for Android phones and tablets while remaining a clean no-op in headless or desktop runs.

static func compute_margins(
	safe_rect: Rect2i,
	screen_size: Vector2i,
	base_margin: int = 10,
	viewport_size: Vector2 = Vector2.ZERO
) -> Dictionary:
	var fallback := {
		"left": base_margin,
		"top": base_margin,
		"right": base_margin,
		"bottom": base_margin,
	}
	if screen_size.x <= 0 or screen_size.y <= 0 or safe_rect.size.x <= 0 or safe_rect.size.y <= 0:
		return fallback

	var raw_left: int = maxi(0, safe_rect.position.x)
	var raw_top: int = maxi(0, safe_rect.position.y)
	var raw_right: int = maxi(0, screen_size.x - (safe_rect.position.x + safe_rect.size.x))
	var raw_bottom: int = maxi(0, screen_size.y - (safe_rect.position.y + safe_rect.size.y))

	var scale_x: float = 1.0
	var scale_y: float = 1.0
	if viewport_size.x > 0.0 and viewport_size.y > 0.0:
		scale_x = viewport_size.x / float(screen_size.x)
		scale_y = viewport_size.y / float(screen_size.y)

	var max_inset_x: int = maxi(48, int(round(float(screen_size.x) * scale_x * 0.2)))
	var max_inset_y: int = maxi(64, int(round(float(screen_size.y) * scale_y * 0.2)))

	var left_inset: int = clampi(int(round(float(raw_left) * scale_x)), 0, max_inset_x)
	var top_inset: int = clampi(int(round(float(raw_top) * scale_y)), 0, max_inset_y)
	var right_inset: int = clampi(int(round(float(raw_right) * scale_x)), 0, max_inset_x)
	var bottom_inset: int = clampi(int(round(float(raw_bottom) * scale_y)), 0, max_inset_y)

	return {
		"left": base_margin + left_inset,
		"top": base_margin + top_inset,
		"right": base_margin + right_inset,
		"bottom": base_margin + bottom_inset,
	}

## Margins (base plus display cutout insets) in the logical units of the control's viewport.
static func margins_for(control: Control, base_margin: int = 10) -> Dictionary:
	if control == null or DisplayServer.get_name() == "headless" or not OS.has_feature("mobile"):
		return compute_margins(Rect2i(), Vector2i(), base_margin)
	var vp_size: Vector2 = control.get_viewport_rect().size if control.is_inside_tree() else Vector2.ZERO
	return compute_margins(
		DisplayServer.get_display_safe_area(), DisplayServer.screen_get_size(), base_margin, vp_size
	)

static func apply_to_margin(margin: MarginContainer, base_margin: int = 10) -> void:
	if margin == null:
		return
	var margins := margins_for(margin, base_margin)
	margin.add_theme_constant_override("margin_left", int(margins["left"]))
	margin.add_theme_constant_override("margin_top", int(margins["top"]))
	margin.add_theme_constant_override("margin_right", int(margins["right"]))
	margin.add_theme_constant_override("margin_bottom", int(margins["bottom"]))
