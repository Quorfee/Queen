# res://ui/stepped_text.gd
class_name SteppedText
extends VBoxContainer

## Long-form text split into Next / Next / Finish steps.
## Pages are measured against the space the parent ModalOverlay really has, so a
## step fits the screen without scrolling in portrait and in landscape.

signal finished

const PAGE_MAX_HEIGHT := 340.0 # Keeps a step short enough to read at a glance
const PAGE_JOIN_HEIGHT := 260.0
const MIN_BODY_HEIGHT := 72.0

var step: int = 0
var finish_text: String = "Finish"
var _sections: Array[Dictionary] = [] # [{title, body}]
var _pages: Array[Dictionary] = []    # [{title, body}]
var _title_label: Label
var _scroll: ScrollContainer
var _body_label: Label
var _row: StepRow
var _overlay: ModalOverlay = null

func _init() -> void:
	add_theme_constant_override("separation", 8)
	_title_label = Label.new()
	_title_label.theme_type_variation = ThemePalette.HEADING_LABEL
	_title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_title_label)
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)
	_body_label = Label.new()
	_body_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_scroll.add_child(_body_label)
	_row = StepRow.new()
	add_child(_row)
	_row.back_pressed.connect(func() -> void: go_to(step - 1))
	_row.next_pressed.connect(_on_next)

func _ready() -> void:
	var node: Node = get_parent()
	while node != null and not (node is ModalOverlay):
		node = node.get_parent()
	_overlay = node as ModalOverlay
	if _overlay != null:
		_overlay.fitted.connect(_repaginate)

func set_text(text: String, on_finish: String = "Finish", keep_step: bool = false) -> void:
	finish_text = on_finish
	_sections = parse_sections(text)
	if not keep_step:
		step = 0
	_repaginate()

func full_text() -> String:
	var parts: Array[String] = []
	for s in _sections:
		parts.append("%s\n%s" % [s["title"], s["body"]])
	return "\n\n".join(parts)

func page_count() -> int:
	return _pages.size()

func go_to(idx: int) -> void:
	if _pages.is_empty():
		return
	step = clampi(idx, 0, _pages.size() - 1)
	_title_label.text = String(_pages[step]["title"])
	_title_label.visible = not _title_label.text.is_empty()
	_body_label.text = String(_pages[step]["body"])
	_scroll.scroll_vertical = 0
	_row.configure(step, _pages.size(), finish_text)

func _on_next() -> void:
	if step >= _pages.size() - 1:
		finished.emit()
	else:
		go_to(step + 1)

## Splits on blank lines. A block's first line is its heading unless it is a
## bullet, and a heading standing alone carries over to the blocks below it.
static func parse_sections(text: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var carried := ""
	for block in text.split("\n\n", false):
		var lines := Array(block.split("\n", false))
		if lines.is_empty():
			continue
		var is_bullet: bool = String(lines[0]).strip_edges().begins_with("•")
		if not is_bullet:
			carried = String(lines.pop_front())
		if lines.is_empty():
			continue
		out.append({"title": carried, "body": "\n".join(lines)})
	if out.is_empty() and not carried.is_empty():
		out.append({"title": "", "body": carried})
	return out

## Lines that must stay on one page: a bullet plus its indented continuation.
static func _units(body: String) -> Array[String]:
	var units: Array[String] = []
	for line in body.split("\n"):
		var continues: bool = line.begins_with("  ") and line.length() > 2 and line[2].to_upper() != line[2].to_lower()
		if continues and not units.is_empty():
			units[units.size() - 1] += "\n" + line
		else:
			units.append(line)
	return units

func _measure(text: String, width: float) -> float:
	var font := _body_label.get_theme_font("font")
	var font_size := _body_label.get_theme_font_size("font_size")
	var spacing := float(_body_label.get_theme_constant("line_spacing"))
	var total := 0.0
	var line_h := font.get_height(font_size)
	for line in text.split("\n"):
		var h := font.get_multiline_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, width, font_size).y
		total += maxf(line_h, h) + spacing * maxf(1.0, round(h / line_h))
	return total

func _repaginate() -> void:
	if _overlay == null or _sections.is_empty():
		return
	var panel := _overlay.panel()
	var avail := _overlay.available_size()
	if avail.x <= 0.0 or avail.y <= 0.0:
		return
	var sb := panel.get_theme_stylebox("panel")
	# 14 px keeps the text clear of a scrollbar if a single entry is taller than the screen.
	var width: float = maxf(80.0, panel.custom_minimum_size.x - sb.get_minimum_size().x - 14.0)
	_scroll.custom_minimum_size.y = 0.0
	var chrome: float = panel.get_combined_minimum_size().y + 8.0
	var limit: float = clampf(avail.y - chrome, MIN_BODY_HEIGHT, PAGE_MAX_HEIGHT)
	var soft: float = minf(limit, PAGE_JOIN_HEIGHT)

	_pages.clear()
	var tallest := MIN_BODY_HEIGHT
	for s in _sections:
		var title := String(s["title"])
		var body := String(s["body"])
		# Short neighbouring sections share a step.
		if not _pages.is_empty():
			var last: Dictionary = _pages[_pages.size() - 1]
			var heading := "" if title == String(last["title"]) or title.is_empty() else title + "\n"
			var joined := "%s\n\n%s%s" % [last["body"], heading, body]
			if _measure(joined, width) <= soft:
				last["body"] = joined
				continue
		var page := ""
		for unit in _units(body):
			var candidate := unit if page.is_empty() else page + "\n" + unit
			if not page.is_empty() and _measure(candidate, width) > limit:
				_pages.append({"title": title, "body": page})
				page = unit
			else:
				page = candidate
		_pages.append({"title": title, "body": page})
	for p in _pages:
		tallest = maxf(tallest, _measure(String(p["body"]), width))
	_scroll.custom_minimum_size.y = minf(limit, tallest)
	go_to(step)
