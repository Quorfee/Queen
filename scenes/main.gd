# res://scenes/main.gd
class_name MainMenu
extends Control

## Entry scene for Queen of the Nile:
## home screen with a stepped New Reign setup (SetupWizard), Daily Challenge,
## Royal Codex, Hall of Pharaohs, and 4-slot save loader.

const GAME_SCENE := preload("res://scenes/game_screen.tscn")

var dark_mode: bool = true
var _deities: Dictionary = {}
var _active_game: GameScreen = null

@onready var _bg_rect: ColorRect = $BgRect
@onready var _menu_layer: MarginContainer = $MenuLayer
@onready var _home_box: BoxContainer = $MenuLayer/HomeBox
@onready var _emblem: AnimatedEmblem = $MenuLayer/HomeBox/HeroBox/AnimatedEmblem
@onready var _title_label: Label = $MenuLayer/HomeBox/HeroBox/TitleLabel
@onready var _new_reign_btn: Button = $MenuLayer/HomeBox/HomeButtons/NewReignBtn
@onready var _continue_btn: Button = $MenuLayer/HomeBox/HomeButtons/ContinueBtn
@onready var _daily_btn: Button = $MenuLayer/HomeBox/HomeButtons/DailyChallengeBtn
@onready var _codex_btn: Button = $MenuLayer/HomeBox/HomeButtons/LibraryRow/CodexBtn
@onready var _hall_btn: Button = $MenuLayer/HomeBox/HomeButtons/LibraryRow/HallBtn
@onready var _theme_btn: Button = $MenuLayer/HomeBox/HomeButtons/LibraryRow/ThemeBtn
@onready var _setup: SetupWizard = $SetupWizard

@onready var _load_overlay: CenterContainer = $LoadOverlay
@onready var _load_close_btn: Button = $LoadOverlay/LoadPanel/LoadVBox/LoadCloseBtn
@onready var _codex_overlay: CodexOverlay = $CodexOverlay
@onready var _confirm_exit_overlay: CenterContainer = $ConfirmExitOverlay
@onready var _exit_confirm_btn: Button = $ConfirmExitOverlay/ConfirmExitPanel/ConfirmExitVBox/ConfirmExitButtons/ExitConfirmBtn
@onready var _exit_cancel_btn: Button = $ConfirmExitOverlay/ConfirmExitPanel/ConfirmExitVBox/ConfirmExitButtons/ExitCancelBtn
@onready var _hall_overlay: CenterContainer = $HallOverlay
@onready var _hall_steps: SteppedText = $HallOverlay/HallPanel/HallVBox/HallSteps
@onready var _hall_close_btn: Button = $HallOverlay/HallPanel/HallVBox/HeaderRow/HallCloseBtn

var _slot_buttons: Array[Button] = []

func _ready() -> void:
	UiScale.attach(get_window())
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

	resized.connect(_update_layout)
	_title_label.add_theme_font_override("font", ThemePalette.display_font())
	_title_label.add_theme_font_size_override("font_size", 30)
	_new_reign_btn.pressed.connect(_setup.open)
	_setup.confirmed.connect(_on_start_pressed)
	_setup.cancelled.connect(func() -> void: _setup.visible = false)
	_theme_btn.pressed.connect(_on_toggle_theme)
	_codex_btn.pressed.connect(func() -> void: _codex_overlay.open(0))
	_hall_btn.pressed.connect(_on_open_hall)
	_hall_close_btn.pressed.connect(func() -> void: _hall_overlay.visible = false)
	_hall_steps.finished.connect(func() -> void: _hall_overlay.visible = false)
	_continue_btn.pressed.connect(_on_continue_pressed)
	_daily_btn.pressed.connect(_on_daily_challenge_pressed)
	_load_close_btn.pressed.connect(func() -> void: _load_overlay.visible = false)
	_exit_confirm_btn.pressed.connect(func() -> void: get_tree().quit())
	_exit_cancel_btn.pressed.connect(func() -> void: _confirm_exit_overlay.visible = false)

	var prefs := SettingsAdapter.load_settings()
	dark_mode = bool(prefs["dark_mode"])
	_apply_theme(dark_mode)
	_update_layout()
	_refresh_continue_btn()
	_refresh_daily_btn()

func _on_open_hall() -> void:
	_hall_overlay.visible = true
	_hall_steps.set_text(RecordsAdapter.format_hall_summary(RecordsAdapter.load_records()))

func _update_layout() -> void:
	SafeAreaHelper.apply_to_margin(_menu_layer, 18)
	var landscape: bool = size.x > size.y
	_home_box.vertical = not landscape
	# Keep the menu column a comfortable width on tablets and desktop windows.
	var column: float = minf(size.x - 36.0, 460.0)
	var buttons := _home_box.get_node("HomeButtons") as Control
	buttons.custom_minimum_size.x = 0.0 if landscape else column
	buttons.size_flags_horizontal = Control.SIZE_EXPAND_FILL if landscape else Control.SIZE_SHRINK_CENTER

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
	if _setup.visible:
		if not _setup.go_back():
			_setup.visible = false
		return
	_confirm_exit_overlay.visible = not _confirm_exit_overlay.visible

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

func _refresh_continue_btn() -> void:
	_continue_btn.disabled = not StorageAdapter.has_any_save()

func _refresh_daily_btn() -> void:
	var info := DailyChallenge.get_challenge_for_date()
	var d: DeityData = _deities.get(info["deity_id"], null)
	var d_name: String = d.display_name if d != null else String(info["deity_id"]).capitalize()
	var cleared: bool = RecordsAdapter.has_completed_daily(String(info["date_key"]))
	if cleared:
		_daily_btn.text = "★ Daily Cleared · %s\n%s · %s" % [
			String(info["date_key"]), d_name, String(info["difficulty_label"])
		]
	else:
		_daily_btn.text = "Daily Royal Challenge\n%s · %s · %s" % [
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
	_setup.visible = false

	var custom_seed: int = parse_seed_text(_setup.seed_input.text)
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
	elif _setup.human_count == 1:
		_active_game.start_new_match(_setup.final_deities()[0], _setup.difficulty, true, custom_seed, "", _setup.preset)
	else:
		var human_seats: Array[int] = []
		for seat in range(_setup.human_count):
			human_seats.append(seat)
		_active_game.start_new_match_custom(_setup.final_deities(), human_seats, _setup.difficulty, false, custom_seed, "", _setup.preset)

func _on_return_to_menu() -> void:
	if _active_game != null:
		dark_mode = _active_game.dark_mode
		_active_game.queue_free()
		_active_game = null
	_menu_layer.visible = true
	_apply_theme(dark_mode)
	_refresh_continue_btn()
	_refresh_daily_btn()
