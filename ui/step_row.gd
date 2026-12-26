# res://ui/step_row.gd
class_name StepRow
extends HBoxContainer

## Shared "Back · 2 of 4 · Next / Finish" navigation row for stepped dialogues.

signal back_pressed
signal next_pressed

var back_btn: Button
var next_btn: Button
var step_label: Label

func _init() -> void:
	add_theme_constant_override("separation", 10)
	back_btn = _make_button("Back")
	add_child(back_btn)
	step_label = Label.new()
	step_label.custom_minimum_size = Vector2(64, 0)
	step_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	step_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_child(step_label)
	next_btn = _make_button("Next")
	next_btn.theme_type_variation = ThemePalette.PRIMARY_BUTTON
	add_child(next_btn)
	back_btn.pressed.connect(func() -> void: back_pressed.emit())
	next_btn.pressed.connect(func() -> void: next_pressed.emit())

func _make_button(label: String) -> Button:
	var btn := Button.new()
	btn.text = label
	btn.custom_minimum_size = Vector2(0, 48)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.size_flags_stretch_ratio = 1.0
	return btn

func configure(step: int, count: int, finish_text: String = "Finish", can_advance: bool = true) -> void:
	back_btn.disabled = (step <= 0)
	next_btn.text = finish_text if step >= count - 1 else "Next"
	next_btn.disabled = not can_advance
	step_label.text = "%d of %d" % [mini(step + 1, count), count]
