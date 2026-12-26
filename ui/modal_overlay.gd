# res://ui/modal_overlay.gd
class_name ModalOverlay
extends CenterContainer

## Full-screen dimmed layer that centres one PanelContainer and keeps it inside
## the visible, notch-safe part of the screen in either orientation.

signal fitted

const EDGE_GAP := 12
const SCRIM_COLOR := Color(0.07, 0.035, 0.01, 0.55)

@export var max_panel_width: float = 460.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	resized.connect(fit)
	visibility_changed.connect(func() -> void:
		if is_visible_in_tree():
			fit()
	)
	fit()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), SCRIM_COLOR, true)

func panel() -> PanelContainer:
	for child in get_children():
		if child is PanelContainer:
			return child as PanelContainer
	return null

## Largest panel that fits between the display cutouts. The panel is centred, so
## the bigger inset of each opposing pair is reserved on both sides.
func available_size() -> Vector2:
	var m := SafeAreaHelper.margins_for(self, EDGE_GAP)
	return Vector2(
		maxf(0.0, size.x - 2.0 * float(maxi(int(m["left"]), int(m["right"])))),
		maxf(0.0, size.y - 2.0 * float(maxi(int(m["top"]), int(m["bottom"]))))
	)

func fit() -> void:
	var p := panel()
	if p == null or size.x <= 0.0:
		return
	p.custom_minimum_size.x = minf(max_panel_width, available_size().x)
	fitted.emit()
