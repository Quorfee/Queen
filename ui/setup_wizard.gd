# res://ui/setup_wizard.gd
class_name SetupWizard
extends ModalOverlay

## Stepped New Reign setup: players, rivals and map, one patron step per human
## Pharaoh, then a review step that starts the game.

signal confirmed
signal cancelled

const PORTRAIT_STEP_HEIGHT := 350.0
const LANDSCAPE_STEP_HEIGHT := 224.0
const MODES: Array[String] = [
	"1 Player\nStory Mode against 3 AI",
	"2 Players\nHotseat with 2 AI",
	"3 Players\nHotseat with 1 AI",
	"4 Players\nHotseat, all human",
]
const DIFFICULTIES: Array[AIController.Difficulty] = [
	AIController.Difficulty.EASY, AIController.Difficulty.MODERATE, AIController.Difficulty.HARD,
]
const DIFFICULTY_LABELS: Array[String] = ["Easy", "Moderate", "Hard"]
const PRESETS: Array[MatchSimulator.SkirmishPreset] = [
	MatchSimulator.SkirmishPreset.STANDARD, MatchSimulator.SkirmishPreset.BLITZ, MatchSimulator.SkirmishPreset.SHATTERED,
]
const PRESET_LABELS: Array[String] = ["Standard", "Blitz", "Shattered"]
const PRESET_INFO: Array[String] = [
	"The full campaign: unite 24 Nomes or raise 5 Monuments.",
	"A shorter game: 18 Nomes or 4 Monuments, starting with 32 gold.",
	"All 42 Nomes are contested from the first turn.",
]

var human_count: int = 1
var difficulty: AIController.Difficulty = AIController.Difficulty.MODERATE
var preset: MatchSimulator.SkirmishPreset = MatchSimulator.SkirmishPreset.STANDARD
var drafted_deities: Array[StringName] = []
var step: int = 0
var _preview_deity_id: StringName = &"ra"
var _deities: Dictionary = {}
var _deity_buttons: Dictionary = {} # StringName -> Button

@onready var _step_title: Label = $SetupPanel/SetupVBox/HeaderRow/StepTitle
@onready var _cancel_btn: Button = $SetupPanel/SetupVBox/HeaderRow/CancelBtn
@onready var _setup_vbox: VBoxContainer = $SetupPanel/SetupVBox
@onready var _step_scroll: ScrollContainer = $SetupPanel/SetupVBox/StepScroll
@onready var _mode_grid: GridContainer = $SetupPanel/SetupVBox/StepScroll/StepStack/ModeGrid
@onready var _rivals_box: VBoxContainer = $SetupPanel/SetupVBox/StepScroll/StepStack/RivalsBox
@onready var _diff_label: Label = $SetupPanel/SetupVBox/StepScroll/StepStack/RivalsBox/DiffLabel
@onready var _diff_row: HBoxContainer = $SetupPanel/SetupVBox/StepScroll/StepStack/RivalsBox/DiffRow
@onready var _preset_row: HBoxContainer = $SetupPanel/SetupVBox/StepScroll/StepStack/RivalsBox/PresetRow
@onready var _preset_info: Label = $SetupPanel/SetupVBox/StepScroll/StepStack/RivalsBox/PresetInfo
@onready var _patron_box: BoxContainer = $SetupPanel/SetupVBox/StepScroll/StepStack/PatronBox
@onready var _deity_grid: GridContainer = $SetupPanel/SetupVBox/StepScroll/StepStack/PatronBox/DeityGrid
@onready var _deity_lore: Label = $SetupPanel/SetupVBox/StepScroll/StepStack/PatronBox/DeityInfo/DeityLoreLabel
@onready var _deity_stats: Label = $SetupPanel/SetupVBox/StepScroll/StepStack/PatronBox/DeityInfo/DeityStatsLabel
@onready var _review_box: VBoxContainer = $SetupPanel/SetupVBox/StepScroll/StepStack/ReviewBox
@onready var _roster_label: Label = $SetupPanel/SetupVBox/StepScroll/StepStack/ReviewBox/RosterLabel
@onready var seed_input: LineEdit = $SetupPanel/SetupVBox/StepScroll/StepStack/ReviewBox/SeedInput

var _step_row: StepRow

func _ready() -> void:
	_deities = DeityRegistry.load_all_deities()
	_step_row = StepRow.new()
	_setup_vbox.add_child(_step_row)
	_step_row.back_pressed.connect(go_back)
	_step_row.next_pressed.connect(go_next)
	_cancel_btn.pressed.connect(func() -> void: cancelled.emit())

	_fill_choices(_mode_grid, MODES, 0, set_mode)
	_fill_choices(_diff_row, DIFFICULTY_LABELS, 1, set_difficulty)
	_fill_choices(_preset_row, PRESET_LABELS, 0, set_preset)
	var group := ButtonGroup.new()
	for d_id in DeityRegistry.DEITY_ORDER:
		var btn := _make_choice((_deities[d_id] as DeityData).display_name, group)
		btn.pressed.connect(func() -> void: preview_deity(d_id))
		_deity_grid.add_child(btn)
		_deity_buttons[d_id] = btn

	fitted.connect(_layout_steps)
	super()
	restart()

func _make_choice(label: String, group: ButtonGroup) -> Button:
	var btn := Button.new()
	btn.text = label
	btn.toggle_mode = true
	btn.button_group = group
	btn.custom_minimum_size = Vector2(0, 44)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
	btn.clip_text = true
	return btn

func _fill_choices(box: Container, labels: Array[String], selected: int, on_pick: Callable) -> void:
	var group := ButtonGroup.new()
	for i in range(labels.size()):
		var btn := _make_choice(labels[i], group)
		btn.button_pressed = (i == selected)
		btn.pressed.connect(func() -> void: on_pick.call(i))
		box.add_child(btn)

func _layout_steps() -> void:
	var landscape: bool = size.x > size.y
	_mode_grid.columns = 2 if landscape else 1
	_patron_box.vertical = not landscape
	_step_scroll.custom_minimum_size.y = 0.0
	var limit: float = available_size().y - panel().get_combined_minimum_size().y
	var wanted: float = LANDSCAPE_STEP_HEIGHT if landscape else PORTRAIT_STEP_HEIGHT
	_step_scroll.custom_minimum_size.y = maxf(120.0, minf(limit, wanted))
	for row in [_diff_row, _preset_row]:
		for btn in row.get_children():
			(btn as Control).custom_minimum_size.y = 48.0 if landscape else 72.0

func open() -> void:
	restart()
	visible = true

func restart() -> void:
	step = 0
	drafted_deities.clear()
	_refresh()

func step_count() -> int:
	return 3 + human_count

func set_mode(idx: int) -> void:
	human_count = clampi(idx + 1, 1, 4)
	drafted_deities.clear()
	_refresh()

func set_difficulty(idx: int) -> void:
	difficulty = DIFFICULTIES[idx]

func set_preset(idx: int) -> void:
	preset = PRESETS[idx]
	_refresh()

func preview_deity(d_id: StringName) -> void:
	if d_id in drafted_deities:
		return
	_preview_deity_id = d_id
	_refresh()

## Locks the previewed patron for the next human seat.
func lock_draft() -> void:
	if drafted_deities.size() >= human_count or _preview_deity_id in drafted_deities:
		return
	drafted_deities.append(_preview_deity_id)
	for d_id in DeityRegistry.DEITY_ORDER:
		if not (d_id in drafted_deities):
			_preview_deity_id = d_id
			break
	_refresh()

func go_next() -> void:
	if step >= step_count() - 1:
		confirmed.emit()
		return
	if step >= 2:
		lock_draft()
	step += 1
	_refresh()

## Returns false when already on the first step.
func go_back() -> bool:
	if step <= 0:
		return false
	if step > 2 and not drafted_deities.is_empty():
		_preview_deity_id = drafted_deities.pop_back()
	step -= 1
	_refresh()
	return true

func _refresh() -> void:
	var last: int = step_count() - 1
	_mode_grid.visible = (step == 0)
	_rivals_box.visible = (step == 1)
	_patron_box.visible = (step >= 2 and step < last)
	_review_box.visible = (step == last)
	_step_scroll.scroll_vertical = 0

	if step == 0:
		_step_title.text = "Who will rule?"
	elif step == 1:
		_step_title.text = "Rivals and map"
	elif step < last:
		_step_title.text = "Choose your patron" if human_count == 1 else "Player %s patron" % ThemePalette.faction_sigil(step - 2)
	else:
		_step_title.text = "Ready to reign"

	var has_ai: bool = human_count < 4
	_diff_label.visible = has_ai
	_diff_row.visible = has_ai
	_preset_info.text = PRESET_INFO[PRESETS.find(preset)]

	for d_id in _deity_buttons:
		var btn: Button = _deity_buttons[d_id]
		btn.disabled = d_id in drafted_deities
		btn.set_pressed_no_signal(d_id == _preview_deity_id)
	_refresh_deity_info()
	_roster_label.text = _roster_text()
	_step_row.configure(step, step_count(), "Begin Reign" if human_count == 1 else "Start Game")

func _refresh_deity_info() -> void:
	var d: DeityData = _deities.get(_preview_deity_id, null)
	if d == null:
		return
	var ai_title: String = String(AIController.get_deity_personality(d.id)["title"])
	_deity_lore.text = "%s, %s\n%s" % [d.display_name, ai_title, d.lore_summary]
	_deity_stats.text = "Levies %+d · Attack %+d · Defence %+d · Rerolls %d\nBuild cost ×%.2f · Recovery ×%.2f · Risk ×%.2f" % [
		d.replenish_roll_mod, d.attack_roll_mod, d.defend_roll_mod, d.rerolls_per_turn,
		d.improvement_cost_mult, d.farmer_recovery_mult, d.catastrophe_risk_mult
	]

func _roster_text() -> String:
	var lines: Array[String] = []
	for seat in range(4):
		var who := "AI rival"
		if seat < human_count:
			var picked: StringName = drafted_deities[seat] if seat < drafted_deities.size() else _preview_deity_id
			who = "%s (%s)" % ["Queen Hatshepsut" if human_count == 1 else "Player", (_deities[picked] as DeityData).display_name]
		lines.append("%s   %s" % [ThemePalette.faction_sigil(seat), who])
	lines.append("")
	var map_txt := "%s map" % PRESET_LABELS[PRESETS.find(preset)]
	if human_count < 4:
		map_txt += ", %s rivals" % DIFFICULTY_LABELS[DIFFICULTIES.find(difficulty)].to_lower()
	lines.append(map_txt)
	return "\n".join(lines)

## Patrons for the human seats, falling back to the previewed one for a solo game.
func final_deities() -> Array[StringName]:
	if human_count == 1 and drafted_deities.is_empty():
		return [_preview_deity_id]
	return drafted_deities.duplicate()
