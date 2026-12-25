# res://ui/ui_scale.gd
class_name UiScale
extends RefCounted

## Keeps text and touch targets a readable physical size on every screen.
## The short side of the logical viewport tracks the screen's density-independent
## size, so a phone gets roughly 411 logical px across in portrait and the same
## 411 px down in landscape. Combined with the "expand" stretch aspect, the long
## side then always fills the display.

const PHONE_MIN_SHORT := 400
const TABLET_MAX_SHORT := 640
const DESKTOP_MAX_SHORT := 900
const _ATTACHED_META := &"ui_scale_attached"

static func short_side_for(window_px: Vector2i, dpi: int, is_mobile: bool) -> int:
	var short_px: int = mini(window_px.x, window_px.y)
	if is_mobile:
		var dp: int = int(round(float(short_px) * 160.0 / float(maxi(1, dpi))))
		return clampi(dp, PHONE_MIN_SHORT, TABLET_MAX_SHORT)
	return clampi(short_px, PHONE_MIN_SHORT, DESKTOP_MAX_SHORT)

## Applies the scale now and again whenever the window is resized or rotated.
static func attach(window: Window) -> void:
	if window == null or DisplayServer.get_name() == "headless":
		return
	if not window.has_meta(_ATTACHED_META):
		window.set_meta(_ATTACHED_META, true)
		window.size_changed.connect(func() -> void: _apply(window))
	_apply(window)

static func _apply(window: Window) -> void:
	if window.size.x <= 0 or window.size.y <= 0:
		return
	var side: int = short_side_for(window.size, DisplayServer.screen_get_dpi(window.current_screen), OS.has_feature("mobile"))
	var target := Vector2i(side, side)
	if window.content_scale_size != target:
		window.content_scale_size = target
