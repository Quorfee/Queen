# res://scenes/game_screen.gd
class_name GameScreen
extends Control

## Adaptive Portrait/Landscape Strategy Match Screen for Queen of the Nile.
## Supports 1-Player Story Mode and 2-4 Player Hotseat Pass-and-Play with
## procedural Egyptian SoundFX, Story Decrees, Fortify, Monuments, and auto-saves.

signal return_to_menu_requested

const ZOOM_STEP := 1.35

enum CommitMode { MAX, HALF, SAFE }

var state: TurnState = null
var dark_mode: bool = false
var _seasons: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _active_seat: int = 0
var _selected_id: StringName = &""
var _winner_seat: int = -1
var _fortify_mode: bool = false
var _commit_mode: CommitMode = CommitMode.MAX
var _log_lines: Array[String] = []
var _pending_story_event: Dictionary = {}
var _last_drafted_deities: Array[StringName] = [&"ra"]
var _last_human_seats: Array[int] = [0]
var _last_difficulty: AIController.Difficulty = AIController.Difficulty.MODERATE
var _last_story_mode: bool = true
var _last_preset: MatchSimulator.SkirmishPreset = MatchSimulator.SkirmishPreset.STANDARD
var _ai_replay_queue: Array[Dictionary] = []
var _ai_replay_timer: float = 0.0
var _tutorial_step: int = -1 # 0=Select Nome, 1=Deploy Levies, 2=Attack/End Turn, -1=Done
var _turn_deploys: Array[Dictionary] = [] # Undo stack for current turn levy placements
var _frontier_cursor: int = 0
var _intel_tab: int = 0 # 0=Diplomacy, 1=Chronicle & Territory
var _chronicle_history: Array[String] = []
var _ai_speed: int = SettingsAdapter.AISpeed.NORMAL
var _tutorial_seen: bool = false
var _tips_seen: Array = []
var _active_tip: String = ""

const CONTEXT_TIPS := {
	"flood": "Tip: Akhet rolls the Nile Flood Omen — High Flood means rich silt & safer harvests, Low Nile means famine risk. Build Granaries on Nile Nomes.",
	"fortify": "Tip: Fortify (F) shifts troops once per turn to a friendly neighbor — pull strength to the front line before Shemu campaigning.",
}
var _map_layer: BoardView.MapLayer = BoardView.MapLayer.FACTIONS
var _result_recorded: bool = false
var _confirm_attack: bool = true
var _armed_target_id: StringName = &""
var _daily_challenge_date: String = ""
var _round_recap_events: Array[String] = []
var _round_recap_focus_id: StringName = &""
var _recap_dismissed: bool = false
var _territory_history: Array[Dictionary] = []

@onready var _sfx: SoundFX = $SoundFX
@onready var _bg_rect: SceneBackdrop = $BgRect
@onready var _root_margin: MarginContainer = $RootMargin
@onready var _header_label: Label = $RootMargin/MainVBox/ContentSplit/TopBar/TopScroll/TopVBox/TopRow/HeaderLabel
@onready var _stats_label: Label = $RootMargin/MainVBox/ContentSplit/TopBar/TopScroll/TopVBox/StatsLabel
@onready var _season_timeline: SeasonTimelineBar = $RootMargin/MainVBox/ContentSplit/TopBar/TopScroll/TopVBox/SeasonTimelineBar
@onready var _tutorial_row: HBoxContainer = $RootMargin/MainVBox/ContentSplit/TopBar/TopScroll/TopVBox/TutorialRow
@onready var _tutorial_label: Label = $RootMargin/MainVBox/ContentSplit/TopBar/TopScroll/TopVBox/TutorialRow/TutorialLabel
@onready var _tutorial_skip_btn: Button = $RootMargin/MainVBox/ContentSplit/TopBar/TopScroll/TopVBox/TutorialRow/TutorialSkipBtn
@onready var _recap_row: VBoxContainer = $RootMargin/MainVBox/ContentSplit/TopBar/TopScroll/TopVBox/RecapRow
@onready var _recap_label: Label = $RootMargin/MainVBox/ContentSplit/TopBar/TopScroll/TopVBox/RecapRow/RecapLabel
@onready var _recap_ping_btn: Button = $RootMargin/MainVBox/ContentSplit/TopBar/TopScroll/TopVBox/RecapRow/RecapButtons/RecapPingBtn
@onready var _recap_history_btn: Button = $RootMargin/MainVBox/ContentSplit/TopBar/TopScroll/TopVBox/RecapRow/RecapButtons/RecapHistoryBtn
@onready var _recap_dismiss_btn: Button = $RootMargin/MainVBox/ContentSplit/TopBar/TopScroll/TopVBox/RecapRow/RecapButtons/RecapDismissBtn
@onready var _codex_btn: Button = $RootMargin/MainVBox/ContentSplit/TopBar/TopScroll/TopVBox/TopRow/NavRow/CodexBtn
@onready var _intel_btn: Button = $RootMargin/MainVBox/ContentSplit/TopBar/TopScroll/TopVBox/TopRow/NavRow/IntelBtn
@onready var _mute_btn: Button = $OptionsOverlay/OptionsPanel/OptionsVBox/OptionsGrid/MuteBtn
@onready var _music_btn: Button = $OptionsOverlay/OptionsPanel/OptionsVBox/OptionsGrid/MusicBtn
@onready var _haptics_btn: Button = $OptionsOverlay/OptionsPanel/OptionsVBox/OptionsGrid/HapticsBtn
@onready var _theme_btn: Button = $OptionsOverlay/OptionsPanel/OptionsVBox/OptionsGrid/ThemeBtn
@onready var _save_btn: Button = $OptionsOverlay/OptionsPanel/OptionsVBox/OptionsGrid/SaveBtn
@onready var _menu_btn: Button = $OptionsOverlay/OptionsPanel/OptionsVBox/OptionsGrid/MenuBtn
@onready var _content_split: BoxContainer = $RootMargin/MainVBox/ContentSplit
@onready var _standings_label: Label = $RootMargin/MainVBox/ContentSplit/TopBar/TopScroll/TopVBox/StandingsLabel
@onready var _board_view: BoardView = $RootMargin/MainVBox/ContentSplit/BoardPane/BoardArea/BoardView
@onready var _map_layer_btn: Button = $RootMargin/MainVBox/ContentSplit/BoardPane/BoardArea/MapTools/MapLayerBtn
@onready var _strike_mode_btn: Button = $OptionsOverlay/OptionsPanel/OptionsVBox/OptionsGrid/StrikeModeBtn
@onready var _ai_speed_btn: Button = $OptionsOverlay/OptionsPanel/OptionsVBox/OptionsGrid/AISpeedBtn
@onready var _next_front_btn: Button = $RootMargin/MainVBox/ContentSplit/BoardPane/BoardArea/MapTools/NextFrontBtn
@onready var _hint_btn: Button = $RootMargin/MainVBox/ContentSplit/BoardPane/BoardArea/MapTools/HintBtn
@onready var _zoom_in_btn: Button = $RootMargin/MainVBox/ContentSplit/BoardPane/BoardArea/ZoomControls/ZoomInBtn
@onready var _zoom_out_btn: Button = $RootMargin/MainVBox/ContentSplit/BoardPane/BoardArea/ZoomControls/ZoomOutBtn
@onready var _reset_cam_btn: Button = $RootMargin/MainVBox/ContentSplit/BoardPane/BoardArea/ZoomControls/ResetCamBtn
@onready var _map_tools: VBoxContainer = $RootMargin/MainVBox/ContentSplit/BoardPane/BoardArea/MapTools
@onready var _top_bar: PanelContainer = $RootMargin/MainVBox/ContentSplit/TopBar
@onready var _top_scroll: ScrollContainer = $RootMargin/MainVBox/ContentSplit/TopBar/TopScroll
@onready var _top_vbox: VBoxContainer = $RootMargin/MainVBox/ContentSplit/TopBar/TopScroll/TopVBox
@onready var _top_row: BoxContainer = $RootMargin/MainVBox/ContentSplit/TopBar/TopScroll/TopVBox/TopRow
@onready var _options_btn: Button = $RootMargin/MainVBox/ContentSplit/TopBar/TopScroll/TopVBox/TopRow/NavRow/OptionsBtn
@onready var _options_overlay: ModalOverlay = $OptionsOverlay
@onready var _options_close_btn: Button = $OptionsOverlay/OptionsPanel/OptionsVBox/OptionsCloseBtn
@onready var _info_scroll: ScrollContainer = $RootMargin/MainVBox/ContentSplit/CommandPanel/CommandVBox/InfoScroll
@onready var _tab_army_btn: Button = $RootMargin/MainVBox/ContentSplit/CommandPanel/CommandVBox/CommandTabsRow/TabArmyBtn
@onready var _tab_realm_btn: Button = $RootMargin/MainVBox/ContentSplit/CommandPanel/CommandVBox/CommandTabsRow/TabRealmBtn
@onready var _army_box: VBoxContainer = $RootMargin/MainVBox/ContentSplit/CommandPanel/CommandVBox/ArmyBox
@onready var _realm_box: VBoxContainer = $RootMargin/MainVBox/ContentSplit/CommandPanel/CommandVBox/RealmBox
@onready var _command_panel: PanelContainer = $RootMargin/MainVBox/ContentSplit/CommandPanel
@onready var _nome_info_label: Label = $RootMargin/MainVBox/ContentSplit/CommandPanel/CommandVBox/InfoScroll/InfoVBox/NomeInfoLabel
@onready var _battle_report_label: Label = $RootMargin/MainVBox/ContentSplit/CommandPanel/CommandVBox/InfoScroll/InfoVBox/ReportSlot/BattleReportLabel
@onready var _chronicle_label: Label = $RootMargin/MainVBox/ContentSplit/CommandPanel/CommandVBox/InfoScroll/InfoVBox/ChronicleLabel
@onready var _deploy_one_btn: Button = $RootMargin/MainVBox/ContentSplit/CommandPanel/CommandVBox/ArmyBox/MilitaryRow/DeployOneBtn
@onready var _deploy_all_btn: Button = $RootMargin/MainVBox/ContentSplit/CommandPanel/CommandVBox/ArmyBox/MilitaryRow/DeployAllBtn
@onready var _undo_levy_btn: Button = $RootMargin/MainVBox/ContentSplit/CommandPanel/CommandVBox/ArmyBox/MilitaryRow/UndoLevyBtn
@onready var _commit_mode_btn: Button = $RootMargin/MainVBox/ContentSplit/CommandPanel/CommandVBox/ArmyBox/StrikeRow/CommitModeBtn
@onready var _fortify_btn: Button = $RootMargin/MainVBox/ContentSplit/CommandPanel/CommandVBox/ArmyBox/StrikeRow/FortifyBtn
@onready var _granary_btn: Button = $RootMargin/MainVBox/ContentSplit/CommandPanel/CommandVBox/RealmBox/CivicRow/GranaryBtn
@onready var _monument_btn: Button = $RootMargin/MainVBox/ContentSplit/CommandPanel/CommandVBox/RealmBox/CivicRow/MonumentBtn
@onready var _open_pact_btn: Button = $RootMargin/MainVBox/ContentSplit/CommandPanel/CommandVBox/RealmBox/PactRow/OpenPactBtn
@onready var _stealth_pact_btn: Button = $RootMargin/MainVBox/ContentSplit/CommandPanel/CommandVBox/RealmBox/PactRow/StealthPactBtn
@onready var _end_turn_btn: Button = $RootMargin/MainVBox/ContentSplit/CommandPanel/CommandVBox/EndTurnBtn

@onready var _handoff_overlay: CenterContainer = $HandoffOverlay
@onready var _handoff_title: Label = $HandoffOverlay/HandoffPanel/HandoffVBox/HandoffTitle
@onready var _handoff_body: Label = $HandoffOverlay/HandoffPanel/HandoffVBox/HandoffBody
@onready var _take_command_btn: Button = $HandoffOverlay/HandoffPanel/HandoffVBox/TakeCommandBtn

@onready var _story_overlay: CenterContainer = $StoryOverlay
@onready var _story_title: Label = $StoryOverlay/StoryPanel/StoryVBox/StoryTitle
@onready var _story_body: Label = $StoryOverlay/StoryPanel/StoryVBox/StoryBody
@onready var _choice_btn_a: Button = $StoryOverlay/StoryPanel/StoryVBox/ChoiceBtnA
@onready var _choice_btn_b: Button = $StoryOverlay/StoryPanel/StoryVBox/ChoiceBtnB

@onready var _result_overlay: CenterContainer = $ResultOverlay
@onready var _result_title: Label = $ResultOverlay/ResultPanel/ResultVBox/ResultTitle
@onready var _result_steps: SteppedText = $ResultOverlay/ResultPanel/ResultVBox/ResultSteps
@onready var _result_actions: VBoxContainer = $ResultOverlay/ResultPanel/ResultVBox/ResultActions
@onready var _copy_seed_btn: Button = $ResultOverlay/ResultPanel/ResultVBox/ResultActions/CopySeedBtn
@onready var _play_again_btn: Button = $ResultOverlay/ResultPanel/ResultVBox/ResultActions/PlayAgainBtn
@onready var _result_menu_btn: Button = $ResultOverlay/ResultPanel/ResultVBox/ResultActions/ResultMenuBtn

@onready var _intel_overlay: CenterContainer = $IntelOverlay
@onready var _tab_diplomacy_btn: Button = $IntelOverlay/IntelPanel/IntelVBox/IntelTabsRow/TabDiplomacyBtn
@onready var _tab_chronicle_btn: Button = $IntelOverlay/IntelPanel/IntelVBox/IntelTabsRow/TabChronicleBtn
@onready var _intel_steps: SteppedText = $IntelOverlay/IntelPanel/IntelVBox/IntelSteps
@onready var _intel_actions_row: HBoxContainer = $IntelOverlay/IntelPanel/IntelVBox/IntelActionsRow
@onready var _scout_rivals_btn: Button = $IntelOverlay/IntelPanel/IntelVBox/IntelActionsRow/ScoutRivalsBtn
@onready var _break_pact_btn: Button = $IntelOverlay/IntelPanel/IntelVBox/IntelActionsRow/BreakPactBtn
@onready var _intel_close_btn: Button = $IntelOverlay/IntelPanel/IntelVBox/HeaderRow/IntelCloseBtn

@onready var _save_overlay: CenterContainer = $SaveOverlay
@onready var _save_close_btn: Button = $SaveOverlay/SavePanel/SaveVBox/SaveCloseBtn
@onready var _codex_overlay: CodexOverlay = $CodexOverlay

@onready var _confirm_menu_overlay: CenterContainer = $ConfirmMenuOverlay
@onready var _save_and_menu_btn: Button = $ConfirmMenuOverlay/ConfirmMenuPanel/ConfirmMenuVBox/ConfirmMenuButtons/SaveAndMenuBtn
@onready var _stay_btn: Button = $ConfirmMenuOverlay/ConfirmMenuPanel/ConfirmMenuVBox/ConfirmMenuButtons/StayBtn

@onready var _confirm_end_turn_overlay: CenterContainer = $ConfirmEndTurnOverlay
@onready var _confirm_end_turn_body: Label = $ConfirmEndTurnOverlay/ConfirmEndTurnPanel/ConfirmEndTurnVBox/ConfirmEndTurnBody
@onready var _end_turn_auto_btn: Button = $ConfirmEndTurnOverlay/ConfirmEndTurnPanel/ConfirmEndTurnVBox/ConfirmEndTurnButtons/EndTurnAutoBtn
@onready var _end_turn_stay_btn: Button = $ConfirmEndTurnOverlay/ConfirmEndTurnPanel/ConfirmEndTurnVBox/ConfirmEndTurnButtons/EndTurnStayBtn

var _save_slot_buttons: Array[Button] = []

func _ready() -> void:
	_seasons = DeityRegistry.load_seasons()
	_save_slot_buttons = [
		$SaveOverlay/SavePanel/SaveVBox/SaveSlotBtn0,
		$SaveOverlay/SavePanel/SaveVBox/SaveSlotBtn1,
		$SaveOverlay/SavePanel/SaveVBox/SaveSlotBtn2,
		$SaveOverlay/SavePanel/SaveVBox/SaveSlotBtn3,
	]
	for idx in range(_save_slot_buttons.size()):
		var slot_idx := idx
		_save_slot_buttons[idx].pressed.connect(func() -> void: _on_save_to_slot(slot_idx))

	resized.connect(_update_responsive_layout)
	_board_view.nome_selected.connect(_on_nome_selected)
	_board_view.nome_hovered.connect(_on_nome_hovered)
	_board_view.attack_requested.connect(_on_attack_requested)
	_board_view.fortify_requested.connect(_on_fortify_requested)
	_codex_btn.pressed.connect(func() -> void:
		_codex_overlay.open(0)
		_refresh_ui()
	)
	_codex_overlay.closed.connect(_refresh_ui)
	_tutorial_skip_btn.pressed.connect(func() -> void:
		if _tutorial_step < 0 and _active_tip != "":
			_dismiss_tip()
			return
		_tutorial_step = -1
		_tutorial_seen = true
		_tutorial_row.visible = false
		_refresh_notice_space()
		_save_preferences()
	)
	_recap_ping_btn.pressed.connect(func() -> void:
		if state != null and _round_recap_focus_id != &"" and state.nomes.has(_round_recap_focus_id):
			_board_view.focus_nome(_round_recap_focus_id)
			_sfx.play_select()
	)
	_recap_history_btn.pressed.connect(func() -> void:
		if state == null:
			return
		_intel_overlay.visible = true
		show_intel_tab(1)
		_sfx.play_select()
		_refresh_ui()
	)
	_recap_dismiss_btn.pressed.connect(func() -> void:
		_recap_dismissed = true
		_recap_row.visible = false
		_refresh_notice_space()
		_sfx.play_select()
	)
	_intel_btn.pressed.connect(_on_toggle_intel)
	_tab_diplomacy_btn.pressed.connect(func() -> void: show_intel_tab(0))
	_tab_chronicle_btn.pressed.connect(func() -> void: show_intel_tab(1))
	_scout_rivals_btn.pressed.connect(_on_scout_rivals)
	_break_pact_btn.pressed.connect(_on_break_pact)
	_intel_close_btn.pressed.connect(func() -> void:
		_intel_overlay.visible = false
		_refresh_ui()
	)
	_intel_steps.finished.connect(func() -> void:
		_intel_overlay.visible = false
		_refresh_ui()
	)
	_result_steps.finished.connect(show_result_actions)
	_options_btn.pressed.connect(func() -> void: _set_options_open(true))
	_options_close_btn.pressed.connect(func() -> void: _set_options_open(false))
	_tab_army_btn.pressed.connect(func() -> void: show_command_tab(0))
	_tab_realm_btn.pressed.connect(func() -> void: show_command_tab(1))
	_board_view.zoom_changed.connect(_on_zoom_changed)
	_save_close_btn.pressed.connect(func() -> void:
		_save_overlay.visible = false
		_refresh_ui()
	)
	_mute_btn.pressed.connect(_on_toggle_mute)
	_music_btn.pressed.connect(_on_toggle_music)
	_haptics_btn.pressed.connect(_on_toggle_haptics)
	_theme_btn.pressed.connect(_on_toggle_theme)
	_save_btn.pressed.connect(_on_save_pressed)
	_menu_btn.pressed.connect(_on_menu_btn_pressed)
	_save_and_menu_btn.pressed.connect(_on_save_and_return_to_menu)
	_stay_btn.pressed.connect(func() -> void:
		_confirm_menu_overlay.visible = false
		_refresh_ui()
	)
	_map_layer_btn.pressed.connect(_on_cycle_map_layer)
	_strike_mode_btn.pressed.connect(_on_toggle_strike_mode)
	_ai_speed_btn.pressed.connect(_on_cycle_ai_speed)
	_end_turn_auto_btn.pressed.connect(_on_confirm_end_turn_auto)
	_end_turn_stay_btn.pressed.connect(_on_confirm_end_turn_stay)
	_next_front_btn.pressed.connect(_on_next_front)
	_hint_btn.pressed.connect(_on_advisor_hint)
	_zoom_in_btn.pressed.connect(func() -> void: _board_view.adjust_zoom(ZOOM_STEP))
	_zoom_out_btn.pressed.connect(func() -> void: _board_view.adjust_zoom(1.0 / ZOOM_STEP))
	_reset_cam_btn.pressed.connect(func() -> void: _board_view.reset_camera())
	_deploy_one_btn.pressed.connect(func() -> void: _deploy_to_selected(1))
	_deploy_all_btn.pressed.connect(func() -> void: _deploy_to_selected(-1))
	_undo_levy_btn.pressed.connect(_on_undo_levy)
	_commit_mode_btn.pressed.connect(_on_cycle_commit_mode)
	_fortify_btn.pressed.connect(_on_toggle_fortify_mode)
	_granary_btn.pressed.connect(_on_improve_granary)
	_monument_btn.pressed.connect(_on_build_monument)
	_open_pact_btn.pressed.connect(func() -> void: _on_forge_pact(false))
	_stealth_pact_btn.pressed.connect(func() -> void: _on_forge_pact(true))
	_end_turn_btn.pressed.connect(_on_end_turn)
	_take_command_btn.pressed.connect(_on_take_command)
	_choice_btn_a.pressed.connect(func() -> void: _resolve_story_choice(0))
	_choice_btn_b.pressed.connect(func() -> void: _resolve_story_choice(1))
	_copy_seed_btn.pressed.connect(_on_copy_seed)
	_play_again_btn.pressed.connect(func() -> void:
		start_new_match_custom(_last_drafted_deities, _last_human_seats, _last_difficulty, _last_story_mode, 0, "", _last_preset)
	)
	_result_menu_btn.pressed.connect(func() -> void: return_to_menu_requested.emit())

	var prefs := SettingsAdapter.load_settings()
	_sfx.set_muted(bool(prefs["muted"]))
	_mute_btn.text = "Sound: Off" if _sfx.muted else "Sound: On"
	_sfx.set_music_enabled(bool(prefs["music"]))
	_music_btn.text = "Music: On" if _sfx.music_enabled else "Music: Off"
	_sfx.set_haptics_enabled(bool(prefs["haptics"]))
	_haptics_btn.text = "Vibration: On" if _sfx.haptics_enabled else "Vibration: Off"
	_confirm_attack = bool(prefs["confirm_attack"])
	_strike_mode_btn.text = "Strike: 2-Tap" if _confirm_attack else "Strike: 1-Tap"
	_ai_speed = int(prefs["ai_speed"])
	_ai_speed_btn.text = SettingsAdapter.ai_speed_label(_ai_speed)
	_tutorial_seen = bool(prefs["tutorial_seen"])
	_tips_seen = (prefs.get("tips_seen", []) as Array).duplicate()
	_sfx.start_ambient_music()

	apply_theme(dark_mode)
	show_command_tab(0)
	_on_zoom_changed(1.0)
	_update_responsive_layout()

func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or state == null:
		return
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo:
			if handle_shortcut_key(ke.keycode):
				get_viewport().set_input_as_handled()

## Closes the topmost dismissible dialogue. Returns false when none is open.
func _close_top_modal() -> bool:
	for overlay: CanvasItem in [
		_codex_overlay, _intel_overlay, _save_overlay, _confirm_end_turn_overlay, _confirm_menu_overlay, _options_overlay
	]:
		if overlay.visible:
			overlay.visible = false
			_refresh_ui()
			return true
	return false

func _set_options_open(is_open: bool) -> void:
	_options_overlay.visible = is_open
	_sfx.play_select()
	_refresh_ui()

func show_command_tab(tab_idx: int) -> void:
	_tab_army_btn.disabled = (tab_idx == 0)
	_tab_realm_btn.disabled = (tab_idx == 1)
	_army_box.visible = (tab_idx == 0)
	_realm_box.visible = (tab_idx == 1)

func _on_zoom_changed(_zoom: float) -> void:
	_zoom_in_btn.disabled = not _board_view.can_zoom_in()
	_zoom_out_btn.disabled = not _board_view.can_zoom_out()

func show_result_actions() -> void:
	_result_steps.visible = false
	_result_actions.visible = true

func handle_back_request() -> void:
	if _close_top_modal():
		return
	if _result_overlay.visible:
		return_to_menu_requested.emit()
		return
	if _story_overlay.visible or _handoff_overlay.visible:
		return
	if _armed_target_id != &"":
		_armed_target_id = &""
		_board_view.set_armed_target(&"")
		_show_default_odds_preview()
		return
	if _fortify_mode:
		_on_toggle_fortify_mode()
		return
	_confirm_menu_overlay.visible = true
	_refresh_ui()

func handle_shortcut_key(keycode: Key) -> bool:
	if keycode == KEY_ESCAPE:
		if _close_top_modal():
			return true
		if _armed_target_id != &"":
			_armed_target_id = &""
			_board_view.set_armed_target(&"")
			_show_default_odds_preview()
			return true
		if _fortify_mode:
			_on_toggle_fortify_mode()
			return true
		return false

	if _has_modal_open():
		if keycode == KEY_I and _intel_overlay.visible:
			_on_toggle_intel()
			return true
		if keycode == KEY_C and _codex_overlay.visible:
			_codex_overlay.visible = false
			_refresh_ui()
			return true
		return false

	match keycode:
		KEY_M:
			_on_cycle_map_layer()
			return true
		KEY_H:
			_on_advisor_hint()
			return true
		KEY_N:
			_on_next_front()
			return true
		KEY_F:
			if not _fortify_btn.disabled:
				_on_toggle_fortify_mode()
			return true
		KEY_U:
			if not _undo_levy_btn.disabled:
				_on_undo_levy()
			return true
		KEY_I:
			_on_toggle_intel()
			return true
		KEY_C:
			_codex_overlay.open(0)
			_refresh_ui()
			return true
		KEY_ENTER, KEY_KP_ENTER:
			if not _end_turn_btn.disabled:
				_on_end_turn()
			return true
		KEY_EQUAL, KEY_KP_ADD:
			_board_view.adjust_zoom(ZOOM_STEP)
			return true
		KEY_MINUS, KEY_KP_SUBTRACT:
			_board_view.adjust_zoom(1.0 / ZOOM_STEP)
			return true
		KEY_0, KEY_KP_0:
			_board_view.reset_camera()
			return true
	return false

func _process(delta: float) -> void:
	if _ai_replay_queue.is_empty():
		return
	var delay: float = SettingsAdapter.ai_step_delay(_ai_speed)
	if delay <= 0.0:
		_ai_replay_queue.clear()
		return
	_ai_replay_timer -= delta
	if _ai_replay_timer <= 0.0:
		var ev: Dictionary = _ai_replay_queue.pop_front()
		_board_view.flash_action(ev["from"], ev["to"])
		if bool(ev.get("captured", false)):
			_sfx.play_capture()
		else:
			_sfx.play_clash()
		_ai_replay_timer = delay

func is_landscape_layout() -> bool:
	return size.x > size.y * 1.05

func _update_responsive_layout() -> void:
	SafeAreaHelper.apply_to_margin(_root_margin, 10)
	if _content_split == null or _command_panel == null:
		return
	var landscape: bool = is_landscape_layout()
	_content_split.vertical = not landscape
	# Landscape: status | map | commands, each at full height. Portrait: stacked.
	_top_row.vertical = landscape
	var side_scroll := ScrollContainer.SCROLL_MODE_AUTO if landscape else ScrollContainer.SCROLL_MODE_DISABLED
	_top_scroll.vertical_scroll_mode = side_scroll
	_info_scroll.vertical_scroll_mode = side_scroll
	_info_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if landscape:
		_top_bar.custom_minimum_size = Vector2(clampf(size.x * 0.28, 250.0, 380.0), 0.0)
		_command_panel.custom_minimum_size = Vector2(clampf(size.x * 0.32, 290.0, 460.0), 0.0)
	else:
		_top_bar.custom_minimum_size = Vector2.ZERO
		_command_panel.custom_minimum_size = Vector2.ZERO
	var button_height: float = 40.0 if _is_short_portrait() else 46.0
	for box: Node in [_army_box, _realm_box]:
		for row in box.get_children():
			for btn in row.get_children():
				(btn as Control).custom_minimum_size.y = button_height
	for overlay_btn: Button in [_map_layer_btn, _next_front_btn, _hint_btn, _zoom_in_btn, _zoom_out_btn, _reset_cam_btn]:
		overlay_btn.custom_minimum_size.y = button_height
	_refresh_notice_space()

func _is_short_portrait() -> bool:
	return not is_landscape_layout() and size.y < 800.0

## On short phones a guide or recap banner takes the place of the calendar and
## standings, so the map keeps its height.
func _refresh_notice_space() -> void:
	var tight: bool = _is_short_portrait() and (_tutorial_row.visible or _recap_row.visible)
	_season_timeline.visible = not tight
	_standings_label.visible = not tight
	_chronicle_label.visible = not tight and (is_landscape_layout() or not _battle_report_label.visible)

func start_new_match(
	player_deity_id: StringName,
	difficulty: AIController.Difficulty,
	is_story_mode: bool,
	seed_val: int = 0,
	daily_date_key: String = "",
	preset: MatchSimulator.SkirmishPreset = MatchSimulator.SkirmishPreset.STANDARD
) -> void:
	start_new_match_custom([player_deity_id], [0], difficulty, is_story_mode, seed_val, daily_date_key, preset)

func start_new_match_custom(
	drafted_deities: Array[StringName],
	human_seats: Array[int],
	difficulty: AIController.Difficulty,
	is_story_mode: bool,
	seed_val: int = 0,
	daily_date_key: String = "",
	preset: MatchSimulator.SkirmishPreset = MatchSimulator.SkirmishPreset.STANDARD
) -> void:
	_last_drafted_deities = drafted_deities.duplicate()
	_last_human_seats = human_seats.duplicate()
	_last_difficulty = difficulty
	_last_story_mode = is_story_mode
	_last_preset = preset
	_daily_challenge_date = daily_date_key

	_rng = RandomNumberGenerator.new()
	if seed_val == 0:
		_rng.randomize()
	else:
		_rng.seed = seed_val

	var lineup: Array[DeityData] = []
	var used_ids: Array[StringName] = []
	for d_id in drafted_deities:
		var inst := DeityRegistry.instantiate_deity(d_id)
		if inst != null and not (inst.id in used_ids):
			lineup.append(inst)
			used_ids.append(inst.id)

	var pool: Array[StringName] = []
	for d_id in DeityRegistry.DEITY_ORDER:
		if not (d_id in used_ids):
			pool.append(d_id)

	while lineup.size() < 4 and not pool.is_empty():
		var pick_idx: int = _rng.randi_range(0, pool.size() - 1)
		lineup.append(DeityRegistry.instantiate_deity(pool[pick_idx]))
		pool.remove_at(pick_idx)

	state = MatchSimulator.create_match_state(lineup, _rng, human_seats, difficulty, is_story_mode, preset)
	if not state.players.is_empty():
		state.players[0]["daily_challenge_date"] = _daily_challenge_date
	for seat in human_seats:
		if not is_story_mode and seat >= 0 and seat < state.players.size():
			var d_name: String = (state.players[seat]["deity"] as DeityData).display_name
			state.players[seat]["name"] = "Pharaoh %s (%s)" % [ThemePalette.faction_sigil(seat), d_name]

	_active_seat = human_seats[0] if not human_seats.is_empty() else 0
	state.current_player_idx = _active_seat
	_winner_seat = -1
	_selected_id = &""
	_fortify_mode = false
	_pending_story_event = {}
	_handoff_overlay.visible = false
	_story_overlay.visible = false
	_result_overlay.visible = false
	_intel_overlay.visible = false
	_save_overlay.visible = false
	_codex_overlay.visible = false
	_confirm_menu_overlay.visible = false
	_confirm_end_turn_overlay.visible = false
	_options_overlay.visible = false
	_armed_target_id = &""
	_result_recorded = false
	_copy_seed_btn.text = "Copy Map Seed"
	_map_layer = BoardView.MapLayer.FACTIONS
	_map_layer_btn.text = BoardView.map_layer_label(_map_layer)
	_battle_report_label.visible = false
	_ai_replay_queue.clear()
	_turn_deploys.clear()
	_frontier_cursor = 0
	_chronicle_history.clear()
	_round_recap_events.clear()
	_round_recap_focus_id = &""
	_recap_dismissed = false
	_territory_history.clear()
	_log_lines.clear()
	_tutorial_step = -1 if _tutorial_seen else 0

	var report := MatchSimulator.begin_player_turn(state, _active_seat, _seasons, _rng)
	_record_territory_snapshot()
	var p: Dictionary = state.players[_active_seat]
	if not _daily_challenge_date.is_empty():
		_push_log("Daily Royal Challenge (%s) — %s takes command! +%d levies." % [
			_daily_challenge_date, p["name"], int(report["replenished"])
		])
	elif preset != MatchSimulator.SkirmishPreset.STANDARD:
		_push_log("%s — %s takes command! +%d levies ready." % [
			MatchSimulator.skirmish_preset_label(preset), p["name"], int(report["replenished"])
		])
	else:
		_push_log("%s takes command! +%d levies ready." % [p["name"], int(report["replenished"])])
	_board_view.set_state(state)
	_board_view.set_map_layer(_map_layer)
	_board_view.set_armed_target(&"")
	_board_view.reset_camera()
	_check_story_event()
	_refresh_selection_highlights()
	_refresh_ui()

func load_existing_match(loaded_state: TurnState) -> void:
	state = loaded_state
	_rng = RandomNumberGenerator.new()
	_rng.seed = state.rng_seed + state.year * 100 + state.week
	_active_seat = clampi(state.current_player_idx, 0, maxi(0, state.players.size() - 1))
	_daily_challenge_date = String(state.players[0].get("daily_challenge_date", "")) if not state.players.is_empty() else ""
	_last_preset = MatchSimulator.get_skirmish_preset(state)
	_winner_seat = MatchSimulator.check_winner(state)
	_selected_id = &""
	_fortify_mode = false
	_pending_story_event = {}
	_handoff_overlay.visible = false
	_story_overlay.visible = false
	_intel_overlay.visible = false
	_save_overlay.visible = false
	_codex_overlay.visible = false
	_confirm_menu_overlay.visible = false
	_confirm_end_turn_overlay.visible = false
	_options_overlay.visible = false
	_armed_target_id = &""
	_result_recorded = (_winner_seat >= 0)
	_copy_seed_btn.text = "Copy Map Seed"
	_map_layer = BoardView.MapLayer.FACTIONS
	_map_layer_btn.text = BoardView.map_layer_label(_map_layer)
	_battle_report_label.visible = false
	_ai_replay_queue.clear()
	_turn_deploys.clear()
	_frontier_cursor = 0
	_chronicle_history.clear()
	_round_recap_events.clear()
	_round_recap_focus_id = &""
	_recap_dismissed = false
	_territory_history.clear()
	_record_territory_snapshot()
	_tutorial_step = -1
	_result_overlay.visible = (_winner_seat >= 0)
	_log_lines.clear()
	_push_log("Campaign resumed — Year %d, Week %d." % [state.year, state.week])
	_board_view.set_state(state)
	_board_view.set_map_layer(_map_layer)
	_board_view.set_armed_target(&"")
	_board_view.reset_camera()
	_refresh_selection_highlights()
	_refresh_ui()

func apply_theme(is_dark: bool) -> void:
	dark_mode = is_dark
	theme = ThemePalette.build_theme(dark_mode)
	ThemePalette.dress(self)
	_refresh_backdrop()
	if _board_view != null:
		_board_view.set_dark_mode(dark_mode)
	if _season_timeline != null:
		_season_timeline.set_dark_mode(dark_mode)
	if _theme_btn != null:
		_theme_btn.text = "Daylight" if dark_mode else "Nightfall"

## The scenery follows the seasons: flooded delta, green valley, then the harvest-time desert.
func _refresh_backdrop() -> void:
	if _bg_rect != null:
		_bg_rect.show_scene(SceneBackdrop.scene_for_week(state.week) if state != null else SceneBackdrop.VALLEY, dark_mode)

func _save_preferences() -> void:
	SettingsAdapter.save_settings({
		"dark_mode": dark_mode,
		"muted": _sfx.muted if _sfx != null else false,
		"music": _sfx.music_enabled if _sfx != null else true,
		"haptics": _sfx.haptics_enabled if _sfx != null else true,
		"confirm_attack": _confirm_attack,
		"ai_speed": _ai_speed,
		"tutorial_seen": _tutorial_seen,
		"tips_seen": _tips_seen,
	})

func _is_multi_human() -> bool:
	if state == null:
		return false
	var humans := 0
	for p in state.players:
		if not bool(p.get("is_ai", true)):
			humans += 1
	return humans > 1

func _on_toggle_mute() -> void:
	_sfx.set_muted(not _sfx.muted)
	_mute_btn.text = "Sound: Off" if _sfx.muted else "Sound: On"
	_save_preferences()

func _on_toggle_music() -> void:
	_sfx.set_music_enabled(not _sfx.music_enabled)
	_music_btn.text = "Music: On" if _sfx.music_enabled else "Music: Off"
	_sfx.play_select()
	_save_preferences()

func _on_toggle_haptics() -> void:
	_sfx.set_haptics_enabled(not _sfx.haptics_enabled)
	_haptics_btn.text = "Vibration: On" if _sfx.haptics_enabled else "Vibration: Off"
	if _sfx.haptics_enabled:
		_sfx.trigger_haptic(&"deploy")
	_sfx.play_select()
	_save_preferences()

func _on_toggle_theme() -> void:
	apply_theme(not dark_mode)
	_save_preferences()

func _on_menu_btn_pressed() -> void:
	if _winner_seat >= 0 or state == null:
		return_to_menu_requested.emit()
		return
	_options_overlay.visible = false
	_confirm_menu_overlay.visible = true
	_refresh_ui()

func _on_save_and_return_to_menu() -> void:
	_confirm_menu_overlay.visible = false
	if state != null:
		StorageAdapter.save_slot(0, state)
	return_to_menu_requested.emit()

func _on_cycle_map_layer() -> void:
	match _map_layer:
		BoardView.MapLayer.FACTIONS:
			_map_layer = BoardView.MapLayer.GRANARY
		BoardView.MapLayer.GRANARY:
			_map_layer = BoardView.MapLayer.SACRED_RESOURCES
		_:
			_map_layer = BoardView.MapLayer.FACTIONS
	_board_view.set_map_layer(_map_layer)
	_map_layer_btn.text = BoardView.map_layer_label(_map_layer)
	_sfx.play_select()

func _on_toggle_strike_mode() -> void:
	_confirm_attack = not _confirm_attack
	_strike_mode_btn.text = "Strike: 2-Tap" if _confirm_attack else "Strike: 1-Tap"
	_armed_target_id = &""
	_board_view.set_armed_target(&"")
	_sfx.play_select()
	_save_preferences()
	_show_default_odds_preview()

func _on_cycle_ai_speed() -> void:
	_ai_speed = (_ai_speed + 1) % 3
	_ai_speed_btn.text = SettingsAdapter.ai_speed_label(_ai_speed)
	if _ai_speed == SettingsAdapter.AISpeed.INSTANT:
		_ai_replay_queue.clear()
	_sfx.play_select()
	_save_preferences()

func _on_save_pressed() -> void:
	if state == null:
		return
	var slots := StorageAdapter.list_save_slots()
	for i in range(mini(slots.size(), _save_slot_buttons.size())):
		var info: Dictionary = slots[i]
		_save_slot_buttons[i].text = "%s\n%s" % [info["label"], info["summary"]]
	_options_overlay.visible = false
	_save_overlay.visible = true
	_refresh_ui()

func _on_save_to_slot(slot_idx: int) -> void:
	_save_overlay.visible = false
	if state == null:
		return
	var err := StorageAdapter.save_slot(slot_idx, state)
	var label := StorageAdapter.slot_label(slot_idx)
	_push_log("Saved campaign to %s." % label if err == OK else "Save failed (code %d)." % err)
	_sfx.play_select()
	_refresh_ui()

func _on_next_front() -> void:
	if state == null or _winner_seat >= 0 or _has_modal_open():
		return
	var fronts := MatchSimulator.get_frontier_nomes(state, _active_seat)
	if fronts.is_empty():
		return
	_frontier_cursor = _frontier_cursor % fronts.size()
	var pick_id: StringName = fronts[_frontier_cursor]
	_frontier_cursor = (_frontier_cursor + 1) % fronts.size()
	_on_nome_selected(pick_id)
	_board_view.focus_nome(pick_id)

func _on_advisor_hint() -> void:
	if state == null or _winner_seat >= 0 or _has_modal_open():
		return
	var rec := AIController.recommend_player_action(state, _active_seat)
	var rec_type: String = String(rec.get("type", "END_TURN"))
	var msg: String = String(rec.get("message", "No suggestion available."))

	if rec.has("from"):
		var from_id: StringName = rec["from"]
		_on_nome_selected(from_id)
		_board_view.focus_nome(from_id)
		if rec_type == "ATTACK" and rec.has("to"):
			var to_id: StringName = rec["to"]
			if to_id in _board_view.valid_targets:
				_armed_target_id = to_id
				_board_view.set_armed_target(to_id)
	elif rec.has("nome"):
		var n_id: StringName = rec["nome"]
		_on_nome_selected(n_id)
		_board_view.focus_nome(n_id)
	else:
		_sfx.play_select()

	_battle_report_label.text = "Advisor: %s" % msg
	_battle_report_label.visible = true
	_push_log("Advisor: %s" % msg)
	_refresh_ui()

func _on_cycle_commit_mode() -> void:
	match _commit_mode:
		CommitMode.MAX:
			_commit_mode = CommitMode.HALF
			_commit_mode_btn.text = "Attack: Half"
		CommitMode.HALF:
			_commit_mode = CommitMode.SAFE
			_commit_mode_btn.text = "Attack: Safe"
		CommitMode.SAFE:
			_commit_mode = CommitMode.MAX
			_commit_mode_btn.text = "Attack: Max"
	_sfx.play_select()
	if _armed_target_id != &"" and _armed_target_id in _board_view.valid_targets:
		_show_odds_for_target(_armed_target_id, true)
	else:
		_show_default_odds_preview()

func _on_toggle_fortify_mode() -> void:
	_fortify_mode = not _fortify_mode
	_armed_target_id = &""
	_board_view.set_armed_target(&"")
	_fortify_btn.text = "Fortify: ON" if _fortify_mode else "Fortify"
	_sfx.play_select()
	_refresh_selection_highlights()
	_refresh_ui()

func _on_nome_selected(nome_id: StringName) -> void:
	_selected_id = nome_id
	_armed_target_id = &""
	_board_view.set_armed_target(&"")
	if nome_id != &"":
		_sfx.play_select()
		if _tutorial_step == 0 and state != null and state.nomes.has(nome_id) and state.nomes[nome_id].owner_id == _active_seat:
			_tutorial_step = 1
	_refresh_selection_highlights()
	_show_default_odds_preview()
	_refresh_ui()

func _on_nome_hovered(nome_id: StringName) -> void:
	if state == null or _selected_id == &"" or _fortify_mode or _has_modal_open() or _armed_target_id != &"":
		return
	if nome_id != &"" and nome_id in _board_view.valid_targets:
		_show_odds_for_target(nome_id, false)

func _show_default_odds_preview() -> void:
	if state == null or _selected_id == &"" or _fortify_mode:
		return
	if _armed_target_id != &"" and _armed_target_id in _board_view.valid_targets:
		_show_odds_for_target(_armed_target_id, true)
		return
	if not _board_view.valid_targets.is_empty():
		_show_odds_for_target(_board_view.valid_targets[0], false)

func _show_odds_for_target(target_id: StringName, is_armed: bool = false) -> void:
	if state == null or not state.nomes.has(_selected_id) or not state.nomes.has(target_id):
		return
	var src: NomeData = state.nomes[_selected_id]
	var dst: NomeData = state.nomes[target_id]
	var commit: int = _compute_commit_troops(src)
	var odds := MatchSimulator.estimate_attack_odds(state, _selected_id, target_id, _active_seat, commit)
	if not odds["ok"]:
		return
	var warn := " · ⚠ Fertile farmland" if bool(odds["fertile_risk"]) else ""
	var prefix := "Tap %s again to STRIKE — " % dst.display_name if is_armed else "Odds vs %s: " % dst.display_name
	_battle_report_label.text = "%s%s (%dv%d troops · Mods %+d/%+d · Rerolls %d)%s" % [
		prefix, String(odds["advantage_label"]), int(odds["commit"]), int(odds["def_troops"]),
		int(odds["atk_mod"]), int(odds["def_mod"]), int(odds["atk_rerolls"]), warn
	]
	_battle_report_label.visible = true

func _compute_commit_troops(src: NomeData) -> int:
	var avail: int = maxi(1, src.troops - 1)
	match _commit_mode:
		CommitMode.MAX:
			return avail
		CommitMode.HALF:
			return maxi(1, int(ceil(float(avail) * 0.5)))
		CommitMode.SAFE:
			return maxi(1, avail - 1)
	return avail

func _on_attack_requested(from_id: StringName, to_id: StringName) -> void:
	if state == null or _winner_seat >= 0 or _has_modal_open():
		return
	if _confirm_attack and _armed_target_id != to_id:
		_armed_target_id = to_id
		_board_view.set_armed_target(to_id)
		_show_odds_for_target(to_id, true)
		_sfx.play_select()
		return
	_armed_target_id = &""
	_board_view.set_armed_target(&"")
	var src: NomeData = state.nomes[from_id]
	var dst: NomeData = state.nomes[to_id]
	var commit: int = _compute_commit_troops(src)
	var res := MatchSimulator.resolve_attack(state, from_id, to_id, _active_seat, commit, _rng)
	if not res["ok"]:
		_push_log(res["reason"])
	else:
		_turn_deploys.clear()
		if _tutorial_step == 2:
			_tutorial_step = -1
		_board_view.flash_action(from_id, to_id)
		if res["captured"]:
			_sfx.play_capture()
			_board_view.spawn_popup(to_id, "CAPTURED!", true)
			_selected_id = to_id
		else:
			_sfx.play_clash()
			_board_view.spawn_popup(to_id, "-%d / -%d" % [int(res["atk_losses"]), int(res["def_losses"])], false)
		var verb := "captured" if res["captured"] else "clashed at"
		var msg := "%s %s %s (lost %d, enemy lost %d)%s." % [
			state.players[_active_seat]["name"], verb, dst.display_name,
			int(res["atk_losses"]), int(res["def_losses"]),
			" — storm backfire!" if res["catastrophe"] else ""
		]
		_battle_report_label.text = _format_battle_report(dst.display_name, res)
		_battle_report_label.visible = true
		_push_log(msg)
		_check_match_end()
		if _winner_seat < 0:
			_check_story_event()
	_refresh_selection_highlights()
	_refresh_ui()

func _format_battle_report(dst_name: String, res: Dictionary) -> String:
	var rounds: Array = res.get("round_log", [])
	var dice_parts: Array[String] = []
	for i in range(mini(rounds.size(), 5)):
		var r_entry: Dictionary = rounds[i]
		dice_parts.append("%dv%d" % [int(r_entry["atk_roll"]), int(r_entry["def_roll"])])
	var dice_str := ", ".join(dice_parts)
	if rounds.size() > 5:
		dice_str += "…"
	var rerolls: int = int(res.get("atk_rerolls_used", 0))
	var reroll_txt := "" if rerolls == 0 else " · Rerolls %d" % rerolls
	var outcome := "CAPTURED" if res.get("captured", false) else "REPELLED"
	return "Battle @ %s [%s] · Mods %+d/%+d%s · %s" % [
		dst_name, dice_str, int(res.get("atk_mod", 0)), int(res.get("def_mod", 0)), reroll_txt, outcome
	]

func _on_fortify_requested(from_id: StringName, to_id: StringName) -> void:
	if state == null or _winner_seat >= 0 or _has_modal_open():
		return
	var src: NomeData = state.nomes[from_id]
	var move_amt: int = _compute_commit_troops(src)
	var res := MatchSimulator.fortify_troops(state, from_id, to_id, _active_seat, move_amt)
	if res["ok"]:
		_turn_deploys.clear()
		_board_view.flash_action(from_id, to_id)
		_board_view.spawn_popup(to_id, "+%d FORT" % int(res["moved"]), false)
		_sfx.play_deploy()
		_push_log("Fortified %s with +%d troops from %s." % [
			state.nomes[to_id].display_name, int(res["moved"]), src.display_name
		])
		_fortify_mode = false
		_fortify_btn.text = "Fortify"
		_selected_id = to_id
	else:
		_push_log(res["reason"])
	_refresh_selection_highlights()
	_refresh_ui()

func _deploy_to_selected(amount: int) -> void:
	if state == null or _selected_id == &"" or _winner_seat >= 0:
		return
	var pool: int = int(state.players[_active_seat].get("reinforcements", 0))
	var to_place: int = pool if amount < 0 else mini(amount, pool)
	if MatchSimulator.deploy_reinforcement_to_nome(state, _active_seat, _selected_id, to_place):
		_turn_deploys.append({"nome_id": _selected_id, "amount": to_place})
		if _tutorial_step == 1:
			_tutorial_step = 2
		_board_view.flash_nome(_selected_id)
		_board_view.spawn_popup(_selected_id, "+%d LEVY" % to_place, false)
		_sfx.play_deploy()
		_push_log("Deployed +%d levies to %s." % [to_place, state.nomes[_selected_id].display_name])
		_refresh_selection_highlights()
		_show_default_odds_preview()
		_refresh_ui()

func _on_undo_levy() -> void:
	if state == null or _turn_deploys.is_empty() or _winner_seat >= 0 or _has_modal_open():
		return
	var last: Dictionary = _turn_deploys.pop_back()
	var n_id: StringName = last["nome_id"]
	var amt: int = int(last["amount"])
	if state.nomes.has(n_id):
		var nome: NomeData = state.nomes[n_id]
		if nome.owner_id == _active_seat and nome.troops > amt:
			nome.troops -= amt
			state.players[_active_seat]["reinforcements"] = int(state.players[_active_seat].get("reinforcements", 0)) + amt
			_sfx.play_select()
			_push_log("Returned %d levy(s) from %s to pool." % [amt, nome.display_name])
	_refresh_selection_highlights()
	_show_default_odds_preview()
	_refresh_ui()

func _on_improve_granary() -> void:
	if state == null or _selected_id == &"" or _winner_seat >= 0:
		return
	var res := MatchSimulator.improve_granary(state, _active_seat, _selected_id)
	if res["ok"]:
		_board_view.flash_nome(_selected_id)
		_board_view.spawn_popup(_selected_id, "+25 GRAIN", false)
		_sfx.play_select()
		_push_log("Expanded granaries in %s (-%d gold)." % [state.nomes[_selected_id].display_name, int(res["cost"])])
	else:
		_push_log(res["reason"])
	_refresh_ui()

func _on_build_monument() -> void:
	if state == null or _selected_id == &"" or _winner_seat >= 0:
		return
	var res := MatchSimulator.build_monument(state, _active_seat, _selected_id)
	if res["ok"]:
		_board_view.flash_nome(_selected_id)
		_board_view.spawn_popup(_selected_id, "+1 MONUMENT!", true)
		_sfx.play_monument()
		_push_log("Raised a Monument at %s (-%d gold, +2 levies, unrest calmed)!" % [
			state.nomes[_selected_id].display_name, int(res["cost"])
		])
		if not _check_match_end():
			_check_story_event()
	else:
		_push_log(res["reason"])
	_refresh_ui()

func _on_forge_pact(is_stealth: bool) -> void:
	if state == null or _selected_id == &"" or _winner_seat >= 0:
		return
	var nome: NomeData = state.nomes[_selected_id]
	var res := MatchSimulator.forge_border_pact(state, _active_seat, nome.border_nation_id, is_stealth, _rng)
	if res["ok"]:
		_sfx.play_select()
		var kind := "stealth pact" if is_stealth else "open trade pact"
		_push_log("Forged %s with %s!" % [kind, String(nome.border_nation_id).capitalize()])
	else:
		_push_log(res["reason"])
	_refresh_ui()

func _on_end_turn() -> void:
	if state == null or _winner_seat >= 0 or _has_modal_open():
		return
	var unspent: int = int(state.players[_active_seat].get("reinforcements", 0))
	if unspent > 0:
		_confirm_end_turn_body.text = "You still have %d undeployed levy(s). Auto-deploy them to frontier Nomes and end your turn?" % unspent
		_confirm_end_turn_overlay.visible = true
		_sfx.play_select()
		_refresh_ui()
		return
	_execute_end_turn()

func _on_confirm_end_turn_auto() -> void:
	_confirm_end_turn_overlay.visible = false
	_execute_end_turn()

func _on_confirm_end_turn_stay() -> void:
	_confirm_end_turn_overlay.visible = false
	_sfx.play_select()
	if _selected_id == &"" or not state.nomes.has(_selected_id) or state.nomes[_selected_id].owner_id != _active_seat:
		var fronts := MatchSimulator.get_frontier_nomes(state, _active_seat)
		if not fronts.is_empty():
			_on_nome_selected(fronts[0])
			_board_view.focus_nome(fronts[0])
			return
	_refresh_ui()

func _execute_end_turn() -> void:
	if state == null or _winner_seat >= 0:
		return

	if _tutorial_step >= 0:
		_tutorial_step = -1
		_tutorial_seen = true
		_save_preferences()
	_turn_deploys.clear()
	_frontier_cursor = 0
	_fortify_mode = false
	_armed_target_id = &""
	_board_view.set_armed_target(&"")
	_fortify_btn.text = "Fortify"
	_round_recap_events.clear()
	_round_recap_focus_id = &""
	_recap_dismissed = false
	MatchSimulator.deploy_reinforcements_auto(state, _active_seat, _rng)

	var prev_season: SeasonConfig.Season = DeityRegistry.season_for_week(state.week)
	var seat_count: int = state.players.size()
	var next_seat: int = _active_seat + 1

	# Step through remaining seats in the week; wrap to next week after Seat 3
	for _guard in range(seat_count * 2):
		if next_seat >= seat_count:
			next_seat = 0
			var week_rep := MatchSimulator.advance_week(state, _seasons, _rng)
			_record_territory_snapshot()
			var new_season: SeasonConfig.Season = DeityRegistry.season_for_week(state.week)
			if bool(week_rep.get("nile_flood_changed", false)):
				var f_lbl: String = String(week_rep.get("nile_flood_label", "Normal Nile"))
				_push_log("Year %d Nile Omen: %s!" % [state.year, f_lbl])
				_round_recap_events.append("Omen: %s" % f_lbl)
			if int(week_rep["total_famines"]) > 0:
				_sfx.play_famine()
				_push_log("Famine struck %d Nome(s) across the valley!" % int(week_rep["total_famines"]))
				_round_recap_events.append("Famine (%d Nome%s)" % [
					int(week_rep["total_famines"]), "" if int(week_rep["total_famines"]) == 1 else "s"
				])
				for fam_entry in week_rep.get("famine_nomes", []):
					var fam: Dictionary = fam_entry
					if _round_recap_focus_id == &"":
						_round_recap_focus_id = fam["nome_id"]
					if DisplayServer.get_name() != "headless":
						_board_view.flash_nome(fam["nome_id"])
						_board_view.spawn_popup(fam["nome_id"], "FAMINE!", true)
			if new_season != prev_season:
				if int(week_rep["total_famines"]) == 0:
					_sfx.play_season_turn(new_season)
				var s_name := DeityRegistry.season_name(new_season)
				_push_log("Season turned to %s!" % s_name)
				_round_recap_events.append("Season → %s" % s_name)
				prev_season = new_season

			var raids: Array = week_rep.get("raids", [])
			if not raids.is_empty():
				_sfx.play_raid()
				for raid_entry in raids:
					var raid: Dictionary = raid_entry
					var loss_txt := ", -1 troop" if int(raid.get("troop_lost", 0)) > 0 else ""
					var r_nome := String(raid.get("nome_name", "Frontier"))
					_push_log("Frontier raid! %s raiders struck %s (-10 grain%s)." % [
						String(raid.get("border_nation", &"border")).capitalize(),
						r_nome,
						loss_txt,
					])
					_round_recap_events.append("Raid: %s" % r_nome)
					if _round_recap_focus_id == &"":
						_round_recap_focus_id = raid["nome_id"]
					if DisplayServer.get_name() != "headless":
						_board_view.flash_nome(raid["nome_id"])
						_board_view.spawn_popup(raid["nome_id"], "RAID!", true)

			var revolts: Array = week_rep.get("revolts", [])
			if not revolts.is_empty():
				_sfx.play_revolt()
				for rev_entry in revolts:
					var rev: Dictionary = rev_entry
					var t_txt := ", -1 troop" if int(rev.get("troop_lost", 0)) > 0 else ""
					var v_nome := String(rev.get("nome_name", "Nome"))
					_push_log("Revolt in %s! High unrest sparked tax strike (-%dg%s)." % [
						v_nome,
						int(rev.get("gold_lost", 0)),
						t_txt,
					])
					_round_recap_events.append("Revolt: %s" % v_nome)
					if _round_recap_focus_id == &"":
						_round_recap_focus_id = rev["nome_id"]
					if DisplayServer.get_name() != "headless":
						_board_view.flash_nome(rev["nome_id"])
						_board_view.spawn_popup(rev["nome_id"], "REVOLT!", true)

			StorageAdapter.save_state(state)
			StorageAdapter.append_turn_log({
				"year": state.year,
				"week": state.week,
				"nomes_active": MatchSimulator.get_owned_nomes(state, _active_seat).size(),
				"famines_week": int(week_rep["total_famines"]),
			})

		var candidate: Dictionary = state.players[next_seat]
		var alive: bool = not MatchSimulator.get_owned_nomes(state, next_seat).is_empty()
		if not alive:
			candidate["eliminated"] = true
			next_seat += 1
			continue

		state.current_player_idx = next_seat
		if bool(candidate.get("is_ai", true)):
			var ai_res := MatchSimulator.run_ai_turn(state, next_seat, _seasons, _rng)
			var captures := 0
			var built_monument := false
			var scout_exposed := 0
			for act in ai_res["actions"]:
				if act.has("from") and act.has("to") and DisplayServer.get_name() != "headless" and _ai_speed != SettingsAdapter.AISpeed.INSTANT:
					_ai_replay_queue.append({
						"from": act["from"],
						"to": act["to"],
						"captured": bool(act.get("captured", false)),
					})
				if act.get("captured", false):
					captures += 1
					if _round_recap_focus_id == &"" and act.has("to"):
						_round_recap_focus_id = act["to"]
				if String(act.get("type", "")) == "MONUMENT":
					built_monument = true
					if _round_recap_focus_id == &"" and act.has("nome"):
						_round_recap_focus_id = act["nome"]
				elif String(act.get("type", "")) == "SCOUT":
					scout_exposed += int(act.get("exposed", 0))
			var ai_d_name: String = (candidate["deity"] as DeityData).display_name
			if captures > 0:
				_push_log("%s captured %d Nome(s)." % [candidate["name"], captures])
				_round_recap_events.append("%s +%d Nome%s" % [ai_d_name, captures, "" if captures == 1 else "s"])
			if built_monument:
				_push_log("%s raised a Monumental Work!" % candidate["name"])
				_round_recap_events.append("%s raised Monument" % ai_d_name)
			if scout_exposed > 0:
				_round_recap_events.append("%s unmasked stealth pact" % ai_d_name)
			if _check_match_end():
				_refresh_selection_highlights()
				_refresh_ui()
				return
			next_seat += 1
		else:
			_active_seat = next_seat
			_selected_id = &""
			var turn_rep := MatchSimulator.begin_player_turn(state, _active_seat, _seasons, _rng)
			for clue in turn_rep["clues"]:
				_push_log(clue)
				_round_recap_events.append("Intel rumor surfaced")
			_push_log("Wk %d (%s): %s receives +%d levies." % [
				state.week,
				DeityRegistry.season_name(DeityRegistry.season_for_week(state.week)),
				candidate["name"],
				int(turn_rep["replenished"])
			])
			if _is_multi_human():
				_show_handoff_modal(candidate)
			elif not _check_match_end():
				_check_story_event()
			_refresh_selection_highlights()
			_refresh_ui()
			return

func _show_handoff_modal(player: Dictionary) -> void:
	var deity: DeityData = player["deity"]
	_handoff_title.text = "Pass the Throne — Seat %s" % ThemePalette.faction_sigil(_active_seat)
	_handoff_body.text = "%s\nPatron Deity: %s · Year %d, Week %d\nTap below when ready to take command." % [
		player["name"], deity.display_name, state.year, state.week
	]
	_handoff_overlay.visible = true

func _on_take_command() -> void:
	_handoff_overlay.visible = false
	_sfx.play_select()
	_refresh_selection_highlights()
	_refresh_ui()

func _check_story_event() -> void:
	if state == null or not state.is_story_mode or _active_seat != 0 or _winner_seat >= 0:
		return
	var seen_raw: Array = state.players[0].get("story_events_seen", [])
	var seen: Array[StringName] = []
	for item in seen_raw:
		seen.append(StringName(item))
	var ev := StoryDirector.evaluate_pending_event(state, seen)
	if ev.is_empty():
		return
	_pending_story_event = ev
	_story_title.text = "Decree %d/%d — %s" % [seen.size() + 1, StoryDirector.TOTAL_DECREES, String(ev["title"])]
	_story_body.text = ev["body"]
	var choices: Array = ev["choices"]
	_choice_btn_a.text = choices[0]["label"]
	_choice_btn_b.text = choices[1]["label"]
	_story_overlay.visible = true
	_sfx.play_decree()

func _resolve_story_choice(idx: int) -> void:
	if _pending_story_event.is_empty() or state == null:
		_story_overlay.visible = false
		return
	var choices: Array = _pending_story_event["choices"]
	var chosen: Dictionary = choices[clampi(idx, 0, choices.size() - 1)]
	var summary := StoryDirector.apply_choice(state, String(chosen["effect"]))
	var seen_raw: Array = state.players[0].get("story_events_seen", [])
	seen_raw.append(_pending_story_event["id"])
	state.players[0]["story_events_seen"] = seen_raw
	_pending_story_event = {}
	_story_overlay.visible = false
	_sfx.play_decree()
	_push_log(summary)
	_check_match_end()
	_refresh_selection_highlights()
	_refresh_ui()

func _on_copy_seed() -> void:
	if state == null:
		return
	var seed_str := str(state.rng_seed)
	if DisplayServer.get_name() != "headless":
		DisplayServer.clipboard_set(seed_str)
	_copy_seed_btn.text = "Seed Copied: %s" % seed_str
	_sfx.play_select()

func _check_match_end() -> bool:
	var v_info := MatchSimulator.get_victory_info(state)
	_winner_seat = int(v_info["winner_seat"])
	var reason: String = String(v_info["reason"])
	if _winner_seat >= 0:
		_record_territory_snapshot()
		var winner: Dictionary = state.players[_winner_seat]
		var winner_name: String = winner["name"]
		var reason_label := RecordsAdapter.victory_reason_label(reason)
		var newly_seals: Array = []
		if not _result_recorded:
			_result_recorded = true
			var rec_res := RecordsAdapter.record_match_outcome(
				state, _winner_seat, reason, RecordsAdapter.DEFAULT_PATH, _daily_challenge_date
			)
			newly_seals = rec_res.get("newly_unlocked_seals", [])
		if not bool(winner.get("is_ai", true)):
			_result_title.text = "Victory — %s!" % reason_label
			_sfx.play_victory()
			_push_log("VICTORY (%s)! %s claims the Double Crown!" % [reason_label, winner_name])
		else:
			_result_title.text = "Dynasty Fallen"
			_sfx.play_famine()
			_push_log("DEFEAT! %s claimed hegemony over the Nile." % winner_name)

		var playable_total: int = maxi(1, BoardGenerator.get_playable_ids(state.nomes).size())
		var lines: Array[String] = [
			"THE REIGN IN BRIEF",
			"Winner: %s (%s)" % [winner_name, reason_label],
			"Year %d, Week %d · Map Seed: %d" % [state.year, state.week, state.rng_seed],
		]
		if not _daily_challenge_date.is_empty():
			lines.append("Daily Royal Challenge: %s" % _daily_challenge_date)
		if not newly_seals.is_empty():
			var seal_names: Array[String] = []
			for s_title in newly_seals:
				seal_names.append(String(s_title))
			lines.append("★ Royal Seals Unlocked: " + ", ".join(seal_names))
		lines.append("")
		lines.append("FINAL STANDINGS")
		for seat in range(state.players.size()):
			var p: Dictionary = state.players[seat]
			var cnt: int = MatchSimulator.get_owned_nomes(state, seat).size()
			var blocks: int = clampi(int(round(float(cnt) / float(playable_total) * 6.0)), 0, 6)
			var bar := "█".repeat(blocks) + "░".repeat(6 - blocks)
			var d_name: String = (p["deity"] as DeityData).display_name
			var crown := "★ " if seat == _winner_seat else "  "
			lines.append("%s%s %s  %s  %d Nomes · %d Mon · %d Fam" % [
				crown, ThemePalette.faction_sigil(seat), d_name.left(7), bar,
				cnt, int(p.get("monuments", 0)), int(p.get("famines", 0))
			])
		var traj := _build_trajectory_lines()
		if not traj.is_empty():
			lines.append("")
			lines.append("CAMPAIGN TRAJECTORY")
			for t_line in traj:
				lines.append(t_line)
		_copy_seed_btn.text = "Copy Map Seed (%d)" % state.rng_seed
		_result_actions.visible = false
		_result_steps.visible = true
		_result_overlay.visible = true
		_result_steps.set_text("\n".join(lines))
		return true
	return false

func _on_toggle_intel() -> void:
	if state == null:
		return
	_intel_overlay.visible = not _intel_overlay.visible
	if _intel_overlay.visible:
		show_intel_tab(_intel_tab)
		_sfx.play_select()
	_refresh_ui()

func show_intel_tab(tab_idx: int) -> void:
	var keep_step: bool = (_intel_tab == tab_idx and _intel_overlay.visible)
	_intel_tab = clampi(tab_idx, 0, 1)
	_tab_diplomacy_btn.disabled = (_intel_tab == 0)
	_tab_chronicle_btn.disabled = (_intel_tab == 1)
	_intel_actions_row.visible = (_intel_tab == 0)
	if _intel_tab == 0:
		_intel_steps.set_text(build_intel_summary(), "Close", keep_step)
		_refresh_intel_actions()
	else:
		_intel_steps.set_text(build_chronicle_summary(), "Close", keep_step)

func _get_breakable_pact_border() -> StringName:
	if state == null:
		return &""
	if _selected_id != &"" and state.nomes.has(_selected_id):
		var sel_b: StringName = state.nomes[_selected_id].border_nation_id
		if sel_b != &"" and MatchSimulator.has_active_pact(state, _active_seat, sel_b):
			return sel_b
	for pact in state.pacts:
		if pact.faction_id == _active_seat and not pact.is_exposed:
			return pact.border_nation_id
	return &""

func _refresh_intel_actions() -> void:
	if state == null:
		return
	var cur_p: Dictionary = state.players[_active_seat]
	var can_scout: bool = (
		_winner_seat < 0
		and int(cur_p.get("scouts_left", 0)) > 0
		and int(cur_p.get("treasury", 0)) >= MatchSimulator.SCOUT_COST
	)
	_scout_rivals_btn.disabled = not can_scout
	_scout_rivals_btn.text = "Scout Rivals (%dg)" % MatchSimulator.SCOUT_COST if int(cur_p.get("scouts_left", 0)) > 0 else "Scouts Used"

	var target_b := _get_breakable_pact_border()
	_break_pact_btn.disabled = (target_b == &"" or _winner_seat >= 0)
	_break_pact_btn.text = "Break %s Pact" % String(target_b).capitalize() if target_b != &"" else "No Pact to Break"

func _on_scout_rivals() -> void:
	if state == null or _winner_seat >= 0:
		return
	var res := MatchSimulator.scout_rival_pacts(state, _active_seat, _rng)
	if res["ok"]:
		if int(res.get("exposed_count", 0)) > 0:
			_sfx.play_monument()
			var seal_res := RecordsAdapter.unlock_seal("shadow_catcher")
			if bool(seal_res["newly_unlocked"]):
				_push_log("★ Royal Seal Unlocked: %s!" % String(seal_res["title"]))
		else:
			_sfx.play_select()
		_push_log(String(res["message"]))
	else:
		_push_log(String(res["reason"]))
	show_intel_tab(0)
	_refresh_ui()

func _on_break_pact() -> void:
	if state == null or _winner_seat >= 0:
		return
	var target_b := _get_breakable_pact_border()
	if target_b == &"":
		return
	var res := MatchSimulator.break_border_pact(state, _active_seat, target_b)
	if res["ok"]:
		_sfx.play_clash()
		_push_log(String(res["message"]))
	else:
		_push_log(String(res["reason"]))
	show_intel_tab(0)
	_refresh_ui()

static func build_sparkline(values: Array[int], max_val: int = 24, max_chars: int = 16) -> String:
	const LEVELS := ["▁", "▂", "▃", "▄", "▅", "▆", "▇", "█"]
	if values.is_empty():
		return "▁"
	var sampled: Array[int] = []
	if values.size() <= max_chars:
		sampled = values.duplicate()
	else:
		for i in range(max_chars):
			var idx: int = int(round(float(i) * float(values.size() - 1) / float(maxi(1, max_chars - 1))))
			sampled.append(values[clampi(idx, 0, values.size() - 1)])
	var peak: int = maxi(1, max_val)
	for v in sampled:
		peak = maxi(peak, v)
	var out := ""
	for v in sampled:
		if v <= 0:
			out += "·"
		else:
			var lvl: int = clampi(int(round(float(v) / float(peak) * float(LEVELS.size() - 1))), 0, LEVELS.size() - 1)
			out += LEVELS[lvl]
	return out

func _record_territory_snapshot() -> void:
	if state == null or state.players.is_empty():
		return
	var counts: Array[int] = []
	for seat in range(state.players.size()):
		counts.append(MatchSimulator.get_owned_nomes(state, seat).size())
	var entry := {"year": state.year, "week": state.week, "counts": counts}
	if not _territory_history.is_empty():
		var last: Dictionary = _territory_history[_territory_history.size() - 1]
		if int(last.get("year", 0)) == state.year and int(last.get("week", 0)) == state.week:
			_territory_history[_territory_history.size() - 1] = entry
			return
	_territory_history.append(entry)
	while _territory_history.size() > 80:
		_territory_history.pop_front()

func _build_trajectory_lines() -> Array[String]:
	var lines: Array[String] = []
	if state == null or _territory_history.is_empty():
		return lines
	for seat in range(state.players.size()):
		var series: Array[int] = []
		var peak := 0
		for snap in _territory_history:
			var arr: Array = snap.get("counts", [])
			var val: int = int(arr[seat]) if seat < arr.size() else 0
			series.append(val)
			if val > peak:
				peak = val
		var first_v: int = series[0] if not series.is_empty() else 0
		var cur_v: int = series[series.size() - 1] if not series.is_empty() else 0
		var delta: int = cur_v - first_v
		var delta_txt := "%+d" % delta
		var d_name: String = (state.players[seat]["deity"] as DeityData).display_name
		lines.append("%s %s  %s  (Peak %d · %s)" % [
			ThemePalette.faction_sigil(seat), d_name.left(7), build_sparkline(series), peak, delta_txt
		])
	return lines

func build_chronicle_summary() -> String:
	if state == null:
		return "No active match."
	var playable_total: int = maxi(1, BoardGenerator.get_playable_ids(state.nomes).size())
	var lines: Array[String] = ["TERRITORY CONTROL (%d Playable Nomes)" % playable_total]

	for seat in range(state.players.size()):
		var p: Dictionary = state.players[seat]
		var cnt: int = MatchSimulator.get_owned_nomes(state, seat).size()
		var pct: int = int(round(100.0 * float(cnt) / float(playable_total)))
		var blocks: int = clampi(int(round(float(cnt) / float(playable_total) * 10.0)), 0, 10)
		var bar := "█".repeat(blocks) + "░".repeat(10 - blocks)
		var d_name: String = (p["deity"] as DeityData).display_name
		lines.append("%s %s  %s  %d/42 (%d%%) · Mon %d" % [
			ThemePalette.faction_sigil(seat), d_name.left(7), bar, cnt, pct, int(p.get("monuments", 0))
		])

	var traj := _build_trajectory_lines()
	if not traj.is_empty():
		lines.append("\nTERRITORY TRAJECTORY (%d Week Snapshots)" % _territory_history.size())
		for t_line in traj:
			lines.append(t_line)

	if not _round_recap_events.is_empty():
		lines.append("\nLAST ROUND RECAP")
		for ev in _round_recap_events:
			lines.append("• " + ev)

	lines.append("\nROYAL CHRONICLE (Latest Events)")
	if _chronicle_history.is_empty():
		lines.append("• The scribes await your first decree.")
	else:
		var start_i := maxi(0, _chronicle_history.size() - 18)
		for idx in range(_chronicle_history.size() - 1, start_i - 1, -1):
			lines.append("• " + _chronicle_history[idx])
	return "\n".join(lines)

func build_intel_summary() -> String:
	if state == null:
		return "No active match."
	var cur_p: Dictionary = state.players[_active_seat]
	var deity: DeityData = cur_p["deity"]
	var lines: Array[String] = ["REALM STATUS"]
	if state.is_story_mode:
		var prog := StoryDirector.get_story_progress(state)
		lines.append("Story Campaign: %d/%d Royal Decrees Enacted" % [int(prog["seen"]), int(prog["total"])])

	var resources: Array[String] = []
	var unrest_warnings: Array[String] = []
	for n in MatchSimulator.get_owned_nomes(state, _active_seat):
		if n.supplied_resource != &"":
			var r_label := "%s (%s)" % [String(n.supplied_resource).capitalize(), String(n.border_nation_id).capitalize()]
			if not (r_label in resources):
				resources.append(r_label)
		if n.unrest >= 0.70:
			unrest_warnings.append("%s (%d%%)" % [n.display_name, int(round(n.unrest * 100.0))])
	lines.append("Border Resources: " + (", ".join(resources) if not resources.is_empty() else "None yet"))

	var perks := MatchSimulator.get_player_resource_perks(state, _active_seat)
	var perk_parts: Array[String] = []
	if int(perks["gold_bonus"]) > 0:
		perk_parts.append("+%dg/turn (Gold)" % int(perks["gold_bonus"]))
	if float(perks["cedar_cost_mult"]) < 0.99:
		perk_parts.append("-15% Build Cost (Cedar)")
	if int(perks["copper_levy_bonus"]) > 0:
		perk_parts.append("+%d Levy/turn (Copper)" % int(perks["copper_levy_bonus"]))
	if float(perks["luxury_unrest_relief"]) > 0.0:
		perk_parts.append("-3% Unrest/wk (Luxuries)")
	lines.append("Active Resource Perks: " + (", ".join(perk_parts) if not perk_parts.is_empty() else "None active"))

	if not unrest_warnings.is_empty():
		lines.append("Unrest Alert (85%+ Revolts): " + ", ".join(unrest_warnings))

	var my_pacts: Array[String] = []
	var rival_open_pacts: Array[String] = []
	for pact in state.pacts:
		if pact.is_exposed:
			continue
		if pact.faction_id == _active_seat:
			var kind := "Stealth" if pact.is_stealth else "Open"
			var risk_pct: int = int(round(clampf(pact.exposure_chance_per_turn * deity.stealth_exposure_mult, 0.0, 0.65) * 100.0)) if pact.is_stealth else 0
			var bonuses: Array[String] = []
			if pact.troop_replenish_bonus > 0:
				bonuses.append("+%d Levy" % pact.troop_replenish_bonus)
			if pact.attack_mod > 0:
				bonuses.append("+%d Atk" % pact.attack_mod)
			if pact.defend_mod > 0:
				bonuses.append("+%d Def" % pact.defend_mod)
			my_pacts.append("• %s (%s, %d turns, %s, Risk %d%%, Raid-Safe)" % [
				String(pact.border_nation_id).capitalize(), kind, pact.turns_active, "/".join(bonuses), risk_pct
			])
		elif not pact.is_stealth:
			var r_name: String = state.players[pact.faction_id]["name"]
			rival_open_pacts.append("• %s ↔ %s (Open Trade)" % [r_name, String(pact.border_nation_id).capitalize()])

	lines.append("\nYour Active Pacts:\n" + ("\n".join(my_pacts) if not my_pacts.is_empty() else "• None (select a border Nome to forge one & deter Shemu raids)"))
	if not rival_open_pacts.is_empty():
		lines.append("\nPublic Rival Treaties:\n" + "\n".join(rival_open_pacts))

	if not state.active_clues.is_empty():
		var recent: Array = state.active_clues.slice(maxi(0, state.active_clues.size() - 4))
		lines.append("\nBorder Rumors & Clues:\n• " + "\n• ".join(recent))
	else:
		lines.append("\nBorder Rumors & Clues:\n• The desert frontiers are quiet.")

	return "\n".join(lines)

func _has_modal_open() -> bool:
	return (
		_handoff_overlay.visible
		or _story_overlay.visible
		or _result_overlay.visible
		or _intel_overlay.visible
		or _save_overlay.visible
		or _codex_overlay.visible
		or _confirm_menu_overlay.visible
		or _confirm_end_turn_overlay.visible
		or _options_overlay.visible
	)

func _refresh_selection_highlights() -> void:
	var atk_targets: Array[StringName] = []
	var fort_targets: Array[StringName] = []
	if state != null and _selected_id != &"" and _winner_seat < 0 and state.nomes.has(_selected_id):
		var src: NomeData = state.nomes[_selected_id]
		if src.owner_id == _active_seat:
			for adj_id in src.neighbors:
				if MatchSimulator.can_attack(state, _selected_id, adj_id, _active_seat)["ok"]:
					atk_targets.append(adj_id)
				if MatchSimulator.can_fortify(state, _selected_id, adj_id, _active_seat)["ok"]:
					fort_targets.append(adj_id)
	_board_view.set_selection(_selected_id, atk_targets, fort_targets, _fortify_mode)

func _refresh_ui() -> void:
	if state == null:
		return
	var season: SeasonConfig.Season = DeityRegistry.season_for_week(state.week)
	var cur_p: Dictionary = state.players[_active_seat]
	var deity: DeityData = cur_p["deity"]
	var owned_count: int = MatchSimulator.get_owned_nomes(state, _active_seat).size()
	var sacred_count: int = MatchSimulator.count_owned_sacred_sites(state, _active_seat)

	var targets := MatchSimulator.get_victory_targets(state)
	var cur_flood := MatchSimulator.get_nile_flood(state)
	var flood_badge := "" if cur_flood == MatchSimulator.NileFlood.NORMAL else " · %s" % MatchSimulator.nile_flood_label(cur_flood)
	var daily_badge := " · [Daily]" if not _daily_challenge_date.is_empty() else ""
	_header_label.text = "Yr %d · Wk %d · %s%s%s" % [state.year, state.week, DeityRegistry.season_name(season).get_slice(" (", 0), flood_badge, daily_badge]
	_stats_label.text = "Nomes %d/%d · Gold %d · Levies %d\nMonuments %d/%d · Sacred %d/%d" % [
		owned_count, int(targets["nomes"]), int(cur_p.get("treasury", 0)),
		int(cur_p.get("reinforcements", 0)), int(cur_p.get("monuments", 0)), int(targets["monuments"]),
		sacred_count, int(targets["sacred_sites"])
	]
	if _season_timeline != null:
		_season_timeline.set_calendar(state.year, state.week)
	_refresh_backdrop()

	# Guided first-turn banner
	if _tutorial_step >= 0 and not _has_modal_open():
		_tutorial_row.visible = true
		var sigil := ThemePalette.faction_sigil(_active_seat)
		match _tutorial_step:
			0:
				_tutorial_label.text = "Guide (1/3): Tap one of your Nomes (Sigil %s) or tap Next Front." % sigil
			1:
				_tutorial_label.text = "Guide (2/3): Tap +1 Levy or All Levies to muster your opening troops."
			2:
				_tutorial_label.text = "Guide (3/3): Tap a pulsing neighbor twice to strike (2-Tap odds), tap Hint, or End Turn."
	else:
		_update_context_tip()

	# Between-turns Round Recap banner (visible when tutorial is complete and notable events occurred)
	if _tutorial_step < 0 and not _has_modal_open() and not _recap_dismissed and not _round_recap_events.is_empty():
		var shown: Array[String] = _round_recap_events.slice(0, 4)
		var more_txt := " (+%d)" % (_round_recap_events.size() - 4) if _round_recap_events.size() > 4 else ""
		_recap_label.text = "Last Round: " + " · ".join(shown) + more_txt
		_recap_ping_btn.visible = (_round_recap_focus_id != &"" and state.nomes.has(_round_recap_focus_id))
		_recap_row.visible = true
	else:
		_recap_row.visible = false

	var standing_parts: Array[String] = []
	for seat in range(state.players.size()):
		var cnt: int = MatchSimulator.get_owned_nomes(state, seat).size()
		var d_name: String = (state.players[seat]["deity"] as DeityData).display_name
		var marker := "*" if seat == _active_seat else ""
		standing_parts.append("%s%s %s %d" % [marker, ThemePalette.faction_sigil(seat), d_name.left(4), cnt])
	_standings_label.text = " · ".join(standing_parts)

	if _selected_id != &"" and state.nomes.has(_selected_id):
		var n: NomeData = state.nomes[_selected_id]
		var owner_txt := "Neutral"
		if n.owner_id >= 0 and n.owner_id < state.players.size():
			owner_txt = "yours" if n.owner_id == _active_seat else "%s %s" % [
				ThemePalette.faction_sigil(n.owner_id), (state.players[n.owner_id]["deity"] as DeityData).display_name
			]
		var tags: Array[String] = []
		if n.is_nile_border:
			tags.append("Nile")
		if n.is_religious_site:
			tags.append("Sacred")
		if n.border_nation_id != &"":
			var b_label := "%s border" % String(n.border_nation_id).capitalize()
			if n.owner_id == _active_seat and n.raid_exposure > 0.0:
				b_label += " (Pact)" if MatchSimulator.has_active_pact(state, _active_seat, n.border_nation_id) else " (Raid Risk)"
			tags.append(b_label)
		if n.supplied_resource != &"":
			tags.append("%s" % String(n.supplied_resource).capitalize())
		var tag_str := "" if tags.is_empty() else " · " + " · ".join(tags)
		_nome_info_label.text = "%s (%s)%s · Fertility %d\nTroops %d · Farmers %d · Grain %d · Unrest %d%%" % [
			n.display_name, owner_txt, tag_str, n.base_fertility, n.troops, n.farmers, n.granary, int(round(n.unrest * 100.0))
		]
	else:
		_nome_info_label.text = "Tap one of your Nomes (Sigil %s) or Next Front to deploy, fortify, build, or attack." % ThemePalette.faction_sigil(_active_seat)

	var pool: int = int(cur_p.get("reinforcements", 0))
	var is_mine: bool = (_selected_id != &"" and state.nomes.has(_selected_id) and state.nomes[_selected_id].owner_id == _active_seat)
	var is_sacred: bool = (is_mine and state.nomes[_selected_id].is_religious_site)
	var has_border: bool = (is_mine and state.nomes[_selected_id].border_nation_id != &"")
	var active: bool = (_winner_seat < 0 and not _has_modal_open())

	_deploy_one_btn.disabled = not (is_mine and pool > 0 and active)
	_deploy_all_btn.disabled = not (is_mine and pool > 0 and active)
	_undo_levy_btn.disabled = not (not _turn_deploys.is_empty() and active)
	_fortify_btn.disabled = not (active and int(cur_p.get("fortifies_left", 0)) > 0)
	_granary_btn.disabled = not (is_mine and active)
	_monument_btn.disabled = not (is_sacred and active)
	_open_pact_btn.disabled = not (has_border and active)
	_stealth_pact_btn.disabled = not (has_border and active)
	_end_turn_btn.disabled = not active
	_end_turn_btn.text = "End Turn (%d levies left)" % pool if pool > 0 else "End Turn"

	_chronicle_label.text = "" if _log_lines.is_empty() else _log_lines[_log_lines.size() - 1]
	_refresh_notice_space()
	_board_view.queue_redraw()

func _push_log(msg: String) -> void:
	_log_lines.append(msg)
	while _log_lines.size() > 20:
		_log_lines.pop_front()
	var stamp := "Y%d W%d" % [state.year, state.week] if state != null else "Start"
	_chronicle_history.append("[%s] %s" % [stamp, msg])
	while _chronicle_history.size() > 60:
		_chronicle_history.pop_front()

## One-shot contextual tips (shown after the first-turn guide, persisted in settings).
func _pick_tip() -> String:
	if state == null or _tutorial_step >= 0 or _winner_seat >= 0:
		return ""
	if not ("flood" in _tips_seen) and state.week >= 1 and state.week <= 17:
		return "flood"
	if not ("fortify" in _tips_seen) and state.week >= 20 and bool(state.players[_active_seat].get("fortifies_left", 0)):
		return "fortify"
	return ""

func _update_context_tip() -> void:
	if _has_modal_open():
		_tutorial_row.visible = false
		return
	if _active_tip == "":
		_active_tip = _pick_tip()
	if _active_tip == "":
		_tutorial_row.visible = false
		return
	_tutorial_row.visible = true
	_tutorial_label.text = String(CONTEXT_TIPS[_active_tip])

func _dismiss_tip() -> void:
	if _active_tip != "" and not (_active_tip in _tips_seen):
		_tips_seen.append(_active_tip)
	_active_tip = ""
	_tutorial_row.visible = false
	_refresh_notice_space()
	_save_preferences()
