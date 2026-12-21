# res://scenes/main.gd
class_name MainMenu
extends Control

## Entry scene for Queen of the Nile:
## Animated two-tone emblem, Quorfee branding lockup, 1-4 Human Hotseat & Story Mode,
## sequential turn-order Patron Deity draft, custom map seed, Royal Codex, and 4-slot save loader.

const GAME_SCENE := preload("res://scenes/game_screen.tscn")

var dark_mode: bool = true
var _deities: Dictionary = {}
var _human_count: int = 1
var _selected_difficulty: AIController.Difficulty = AIController.Difficulty.MODERATE
var _selected_preset: MatchSimulator.SkirmishPreset = MatchSimulator.SkirmishPreset.STANDARD
var _drafted_deities: Array[StringName] = []
var _available_deities: Array[StringName] = []
var _preview_deity_id: StringName = &"ra"
var _active_game: GameScreen = null

@onready var _bg_rect: ColorRect = $BgRect
@onready var _menu_layer: Control = $MenuLayer
@onready var _menu_margin: MarginContainer = $MenuLayer/MenuMargin
@onready var _emblem: AnimatedEmblem = $MenuLayer/MenuMargin/MenuVBox/HeroRow/AnimatedEmblem
@onready var _mode_btn: OptionButton = $MenuLayer/MenuMargin/MenuVBox/SetupPanel/SetupVBox/ConfigRow/ModeOption
@onready var _diff_btn: OptionButton = $MenuLayer/MenuMargin/MenuVBox/SetupPanel/SetupVBox/ConfigRow/DiffOption
@onready var _preset_btn: OptionButton = $MenuLayer/MenuMargin/MenuVBox/SetupPanel/SetupVBox/ConfigRow/PresetOption
@onready var _theme_btn: Button = $MenuLayer/MenuMargin/MenuVBox/SetupPanel/SetupVBox/ConfigRow/ThemeBtn
@onready var _draft_status_label: Label = $MenuLayer/MenuMargin/MenuVBox/SetupPanel/SetupVBox/DraftStatusLabel
@onready var _deity_option: OptionButton = $MenuLayer/MenuMargin/MenuVBox/SetupPanel/SetupVBox/DraftRow/DeityOption
@onready var _lock_draft_btn: Button = $MenuLayer/MenuMargin/MenuVBox/SetupPanel/SetupVBox/DraftRow/LockDraftBtn
@onready var _reset_draft_btn: Button = $MenuLayer/MenuMargin/MenuVBox/SetupPanel/SetupVBox/DraftRow/ResetDraftBtn
@onready var _deity_lore: Label = $MenuLayer/MenuMargin/MenuVBox/SetupPanel/SetupVBox/DeityLoreLabel
@onready var _deity_stats: Label = $MenuLayer/MenuMargin/MenuVBox/SetupPanel/SetupVBox/DeityStatsLabel
@onready var _roster_label: Label = $MenuLayer/MenuMargin/MenuVBox/SetupPanel/SetupVBox/RosterLabel
@onready var _seed_input: LineEdit = $MenuLayer/MenuMargin/MenuVBox/SetupPanel/SetupVBox/SeedRow/SeedInput
@onready var _codex_btn: Button = $MenuLayer/MenuMargin/MenuVBox/SetupPanel/SetupVBox/SeedRow/CodexBtn
@onready var _hall_btn: Button = $MenuLayer/MenuMargin/MenuVBox/SetupPanel/SetupVBox/SeedRow/HallBtn
@onready var _start_btn: Button = $MenuLayer/MenuMargin/MenuVBox/ButtonsRow/StartBtn
@onready var _continue_btn: Button = $MenuLayer/MenuMargin/MenuVBox/ButtonsRow/ContinueBtn
@onready var _daily_btn: Button = $MenuLayer/MenuMargin/MenuVBox/DailyChallengeBtn

@onready var _load_overlay: CenterContainer = $LoadOverlay
@onready var _load_close_btn: Button = $LoadOverlay/LoadPanel/LoadVBox/LoadCloseBtn
@onready var _codex_overlay: CodexOverlay = $CodexOverlay
@onready var _confirm_exit_overlay: CenterContainer = $ConfirmExitOverlay
@onready var _exit_confirm_btn: Button = $ConfirmExitOverlay/ConfirmExitPanel/ConfirmExitVBox/ConfirmExitButtons/ExitConfirmBtn
@onready var _exit_cancel_btn: Button = $ConfirmExitOverlay/ConfirmExitPanel/ConfirmExitVBox/ConfirmExitButtons/ExitCancelBtn
@onready var _hall_overlay: CenterContainer = $HallOverlay
@onready var _hall_body: Label = $HallOverlay/HallPanel/HallVBox/HallScroll/HallBody
@onready var _hall_close_btn: Button = $HallOverlay/HallPanel/HallVBox/HallCloseBtn

var _slot_buttons: Array[Button] = []

func _ready() -> void:
	get_tree().set_auto_accept_quit(false)
	_deities = DeityRegistry.load_all_deities()
	_slot_buttons = [
		$LoadOverlay/LoadPanel/LoadVBox/SlotBtn0,
		$LoadOverlay/LoadPanel/LoadVBox/SlotBtn1,
		$LoadOverlay/LoadPanel/LoadVBox/SlotBtn2,
		$LoadOverlay/LoadPanel/LoadVBox/SlotBtn3,
	]
	for idx in range(_slot_buttons.size()):
		var slot_idx := idx
		_slot_buttons[idx].pressed.connect(func() -> void: _on_load_slot(slot_idx))

	_populate_static_options()
	resized.connect(_apply_safe_area)
	_mode_btn.item_selected.connect(_on_mode_changed)
	_diff_btn.item_selected.connect(_on_diff_changed)
	_preset_btn.item_selected.connect(_on_preset_changed)
	_deity_option.item_selected.connect(_on_deity_changed)
	_lock_draft_btn.pressed.connect(_on_lock_draft_pressed)
	_reset_draft_btn.pressed.connect(_reset_draft)
	_theme_btn.pressed.connect(_on_toggle_theme)
	_codex_btn.pressed.connect(func() -> void: _codex_overlay.open(0))
	_hall_btn.pressed.connect(_on_open_hall)
	_hall_close_btn.pressed.connect(func() -> void: _hall_overlay.visible = false)
	_start_btn.pressed.connect(_on_start_pressed)
	_continue_btn.pressed.connect(_on_continue_pressed)
	_daily_btn.pressed.connect(_on_daily_challenge_pressed)
	_load_close_btn.pressed.connect(func() -> void: _load_overlay.visible = false)
	_exit_confirm_btn.pressed.connect(func() -> void: get_tree().quit())
	_exit_cancel_btn.pressed.connect(func() -> void: _confirm_exit_overlay.visible = false)

	var prefs := SettingsAdapter.load_settings()
	dark_mode = bool(prefs["dark_mode"])
	_apply_theme(dark_mode)
	_apply_safe_area()
	_reset_draft()
	_refresh_continue_btn()
	_refresh_daily_btn()

func _on_open_hall() -> void:
	_hall_body.text = RecordsAdapter.format_hall_summary(RecordsAdapter.load_records())
	_hall_overlay.visible = true

func _apply_safe_area() -> void:
	SafeAreaHelper.apply_to_margin(_menu_margin, 18)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		handle_back_request()
	elif what == NOTIFICATION_WM_CLOSE_REQUEST:
		get_tree().quit()

func handle_back_request() -> void:
	if _active_game != null:
		_active_game.handle_back_request()
		return
	if _hall_overlay.visible:
		_hall_overlay.visible = false
		return
	if _codex_overlay.visible:
		_codex_overlay.visible = false
		return
	if _load_overlay.visible:
		_load_overlay.visible = false
		return
	_confirm_exit_overlay.visible = not _confirm_exit_overlay.visible

func _populate_static_options() -> void:
	_mode_btn.clear()
	_mode_btn.add_item("1P Story Mode (vs 3 AI)", 1)
	_mode_btn.add_item("2P Hotseat (+2 AI)", 2)
	_mode_btn.add_item("3P Hotseat (+1 AI)", 3)
	_mode_btn.add_item("4P Hotseat (All Human)", 4)
	_mode_btn.select(0)

	_diff_btn.clear()
	_diff_btn.add_item("AI: Easy", AIController.Difficulty.EASY)
	_diff_btn.add_item("AI: Moderate", AIController.Difficulty.MODERATE)
	_diff_btn.add_item("AI: Hard", AIController.Difficulty.HARD)
	_diff_btn.select(1)

	_preset_btn.clear()
	_preset_btn.add_item("Standard", MatchSimulator.SkirmishPreset.STANDARD)
	_preset_btn.add_item("Blitz (18)", MatchSimulator.SkirmishPreset.BLITZ)
	_preset_btn.add_item("Shattered (42)", MatchSimulator.SkirmishPreset.SHATTERED)
	_preset_btn.select(0)

func _reset_draft() -> void:
	_drafted_deities.clear()
	_refresh_draft_ui()

func _refresh_draft_ui() -> void:
	_available_deities.clear()
	_deity_option.clear()

	for d_id in DeityRegistry.DEITY_ORDER:
		if not (d_id in _drafted_deities):
			_available_deities.append(d_id)
			var d: DeityData = _deities[d_id]
			_deity_option.add_item("Patron: %s" % d.display_name)

	if not _available_deities.is_empty():
		_deity_option.select(0)
		_preview_deity_id = _available_deities[0]

	var is_hotseat: bool = (_human_count > 1)
	var draft_complete: bool = (_drafted_deities.size() >= _human_count)

	_lock_draft_btn.visible = is_hotseat and not draft_complete
	_reset_draft_btn.visible = is_hotseat and not _drafted_deities.is_empty()
	_deity_option.disabled = (is_hotseat and draft_complete)

	if not is_hotseat:
		_draft_status_label.text = "Seat I (Queen Hatshepsut) — Choose Patron Deity"
		_start_btn.disabled = false
		_start_btn.text = "Begin Reign"
	elif not draft_complete:
		var seat_idx: int = _drafted_deities.size()
		_draft_status_label.text = "Turn-Order Draft: Player %s — Pick Patron Deity" % ThemePalette.faction_sigil(seat_idx)
		_lock_draft_btn.text = "Draft %s" % ThemePalette.faction_sigil(seat_idx)
		_start_btn.disabled = true
		_start_btn.text = "Draft %d/%d Complete" % [_drafted_deities.size(), _human_count]
	else:
		_draft_status_label.text = "All %d Human Patrons Drafted — Ready for Battle!" % _human_count
		_start_btn.disabled = false
		_start_btn.text = "Start %dP Hotseat" % _human_count

	_refresh_deity_preview()
	_refresh_roster_preview()

func _refresh_roster_preview() -> void:
	var parts: Array[String] = []
	for seat in range(4):
		var sigil := ThemePalette.faction_sigil(seat)
		if seat < _human_count:
			if _human_count == 1:
				var d: DeityData = _deities.get(_preview_deity_id, null)
				parts.append("%s %s (Queen)" % [sigil, d.display_name if d != null else "Ra"])
			elif seat < _drafted_deities.size():
				var d: DeityData = _deities.get(_drafted_deities[seat], null)
				parts.append("%s %s" % [sigil, d.display_name if d != null else "?"])
			elif seat == _drafted_deities.size():
				parts.append("%s [Drafting]" % sigil)
			else:
				parts.append("%s [Waiting]" % sigil)
		else:
			parts.append("%s AI" % sigil)
	_roster_label.text = "Roster: " + " · ".join(parts)

func _apply_theme(is_dark: bool) -> void:
	dark_mode = is_dark
	theme = ThemePalette.build_theme(dark_mode)
	_bg_rect.color = ThemePalette.bg(dark_mode)
	_theme_btn.text = "Light" if dark_mode else "Dark"
	if _emblem != null:
		_emblem.set_dark_mode(dark_mode)

func _on_toggle_theme() -> void:
	_apply_theme(not dark_mode)
	var prefs := SettingsAdapter.load_settings()
	prefs["dark_mode"] = dark_mode
	SettingsAdapter.save_settings(prefs)

func _on_mode_changed(idx: int) -> void:
	_human_count = _mode_btn.get_item_id(idx)
	_diff_btn.disabled = (_human_count >= 4)
	_reset_draft()

func _on_diff_changed(idx: int) -> void:
	_selected_difficulty = _diff_btn.get_item_id(idx) as AIController.Difficulty

func _on_preset_changed(idx: int) -> void:
	_selected_preset = _preset_btn.get_item_id(idx) as MatchSimulator.SkirmishPreset

func _on_deity_changed(idx: int) -> void:
	if idx >= 0 and idx < _available_deities.size():
		_preview_deity_id = _available_deities[idx]
		_refresh_deity_preview()
		_refresh_roster_preview()

func _on_lock_draft_pressed() -> void:
	if _drafted_deities.size() >= _human_count or _available_deities.is_empty():
		return
	_drafted_deities.append(_preview_deity_id)
	_refresh_draft_ui()

func _refresh_deity_preview() -> void:
	var d: DeityData = _deities.get(_preview_deity_id, null)
	if d == null:
		return
	var ai_title: String = String(AIController.get_deity_personality(d.id)["title"])
	_deity_lore.text = "%s [%s] — %s" % [d.display_name, ai_title, d.lore_summary]
	_deity_stats.text = "Replenish %+d | Attack %+d | Defend %+d | Rerolls %d/turn | Cost ×%.2f | Recovery ×%.2f | Risk ×%.2f" % [
		d.replenish_roll_mod, d.attack_roll_mod, d.defend_roll_mod,
		d.rerolls_per_turn, d.improvement_cost_mult, d.farmer_recovery_mult, d.catastrophe_risk_mult
	]

func _refresh_continue_btn() -> void:
	_continue_btn.disabled = not StorageAdapter.has_any_save()

func _refresh_daily_btn() -> void:
	var info := DailyChallenge.get_challenge_for_date()
	var d: DeityData = _deities.get(info["deity_id"], null)
	var d_name: String = d.display_name if d != null else String(info["deity_id"]).capitalize()
	var cleared: bool = RecordsAdapter.has_completed_daily(String(info["date_key"]))
	if cleared:
		_daily_btn.text = "★ Daily Cleared · %s (%s · %s)" % [
			String(info["date_key"]), d_name, String(info["difficulty_label"])
		]
	else:
		_daily_btn.text = "Daily Royal Challenge · %s (%s · %s)" % [
			String(info["date_key"]), d_name, String(info["difficulty_label"])
		]

static func parse_seed_text(raw: String) -> int:
	var trimmed := raw.strip_edges()
	if trimmed.is_empty():
		return 0
	if trimmed.is_valid_int():
		var val := trimmed.to_int()
		return val if val != 0 else 1
	var h: int = abs(trimmed.hash())
	return h if h != 0 else 1

func _on_start_pressed() -> void:
	_launch_game(null)

func _on_daily_challenge_pressed(date_dict: Dictionary = {}) -> void:
	var info := DailyChallenge.get_challenge_for_date(date_dict)
	_launch_game(null, info)

func _on_continue_pressed() -> void:
	var slots := StorageAdapter.list_save_slots()
	for i in range(mini(slots.size(), _slot_buttons.size())):
		var info: Dictionary = slots[i]
		_slot_buttons[i].text = "%s — %s" % [info["label"], info["summary"]]
		_slot_buttons[i].disabled = not bool(info["exists"])
	_load_overlay.visible = true

func _on_load_slot(slot_idx: int) -> void:
	var loaded := StorageAdapter.load_slot(slot_idx)
	_load_overlay.visible = false
	if loaded != null:
		_launch_game(loaded)
	else:
		_refresh_continue_btn()

func _launch_game(loaded_state: TurnState, daily_info: Dictionary = {}) -> void:
	if _active_game != null:
		_active_game.queue_free()
	_active_game = GAME_SCENE.instantiate() as GameScreen
	_active_game.dark_mode = dark_mode
	_active_game.return_to_menu_requested.connect(_on_return_to_menu)
	add_child(_active_game)
	_menu_layer.visible = false
	_load_overlay.visible = false
	_codex_overlay.visible = false
	_confirm_exit_overlay.visible = false
	_hall_overlay.visible = false

	var custom_seed: int = parse_seed_text(_seed_input.text)
	if loaded_state != null:
		_active_game.load_existing_match(loaded_state)
	elif not daily_info.is_empty():
		_active_game.start_new_match(
			daily_info["deity_id"],
			daily_info["difficulty"] as AIController.Difficulty,
			true,
			int(daily_info["seed"]),
			String(daily_info["date_key"])
		)
	elif _human_count == 1:
		_active_game.start_new_match(_preview_deity_id, _selected_difficulty, true, custom_seed, "", _selected_preset)
	else:
		var human_seats: Array[int] = []
		for seat in range(_human_count):
			human_seats.append(seat)
		_active_game.start_new_match_custom(_drafted_deities, human_seats, _selected_difficulty, false, custom_seed, "", _selected_preset)

func _on_return_to_menu() -> void:
	if _active_game != null:
		dark_mode = _active_game.dark_mode
		_active_game.queue_free()
		_active_game = null
	_menu_layer.visible = true
	_apply_theme(dark_mode)
	_refresh_continue_btn()
	_refresh_daily_btn()
