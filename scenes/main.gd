# res://scenes/main.gd
class_name MainMenu
extends Control

## Entry scene for Queen of the Nile:
## Official two-tone branding lockup, Story Mode / Skirmish setup, 12-deity draft,
## Light/Dark mode switch, and Continue Saved Campaign.

const GAME_SCENE := preload("res://scenes/game_screen.tscn")

var dark_mode: bool = true
var _deities: Dictionary = {}
var _selected_deity_id: StringName = &"ra"
var _selected_difficulty: AIController.Difficulty = AIController.Difficulty.MODERATE
var _story_mode: bool = true
var _active_game: GameScreen = null

@onready var _bg_rect: ColorRect = $BgRect
@onready var _menu_layer: Control = $MenuLayer
@onready var _banner_rect: TextureRect = $MenuLayer/MenuMargin/MenuVBox/BannerRect
@onready var _mode_btn: OptionButton = $MenuLayer/MenuMargin/MenuVBox/SetupPanel/SetupVBox/ConfigRow/ModeOption
@onready var _diff_btn: OptionButton = $MenuLayer/MenuMargin/MenuVBox/SetupPanel/SetupVBox/ConfigRow/DiffOption
@onready var _theme_btn: Button = $MenuLayer/MenuMargin/MenuVBox/SetupPanel/SetupVBox/ConfigRow/ThemeBtn
@onready var _deity_option: OptionButton = $MenuLayer/MenuMargin/MenuVBox/SetupPanel/SetupVBox/DeityOption
@onready var _deity_lore: Label = $MenuLayer/MenuMargin/MenuVBox/SetupPanel/SetupVBox/DeityLoreLabel
@onready var _deity_stats: Label = $MenuLayer/MenuMargin/MenuVBox/SetupPanel/SetupVBox/DeityStatsLabel
@onready var _start_btn: Button = $MenuLayer/MenuMargin/MenuVBox/ButtonsRow/StartBtn
@onready var _continue_btn: Button = $MenuLayer/MenuMargin/MenuVBox/ButtonsRow/ContinueBtn

func _ready() -> void:
	_deities = DeityRegistry.load_all_deities()
	_populate_options()
	_mode_btn.item_selected.connect(_on_mode_changed)
	_diff_btn.item_selected.connect(_on_diff_changed)
	_deity_option.item_selected.connect(_on_deity_changed)
	_theme_btn.pressed.connect(_on_toggle_theme)
	_start_btn.pressed.connect(_on_start_pressed)
	_continue_btn.pressed.connect(_on_continue_pressed)

	_apply_theme(dark_mode)
	_refresh_deity_preview()
	_refresh_continue_btn()

func _populate_options() -> void:
	_mode_btn.clear()
	_mode_btn.add_item("Story Mode (Queen vs 3 AI)", 0)
	_mode_btn.add_item("Skirmish (4-Player Draft)", 1)
	_mode_btn.select(0)

	_diff_btn.clear()
	_diff_btn.add_item("AI: Easy", AIController.Difficulty.EASY)
	_diff_btn.add_item("AI: Moderate", AIController.Difficulty.MODERATE)
	_diff_btn.add_item("AI: Hard", AIController.Difficulty.HARD)
	_diff_btn.select(1)

	_deity_option.clear()
	for idx in range(DeityRegistry.DEITY_ORDER.size()):
		var d_id: StringName = DeityRegistry.DEITY_ORDER[idx]
		var d: DeityData = _deities[d_id]
		_deity_option.add_item("Patron Deity: %s" % d.display_name, idx)
	_deity_option.select(0)

func _apply_theme(is_dark: bool) -> void:
	dark_mode = is_dark
	theme = ThemePalette.build_theme(dark_mode)
	_bg_rect.color = ThemePalette.bg(dark_mode)
	_theme_btn.text = "Switch to Light Mode" if dark_mode else "Switch to Dark Mode"

	# Banner lockup looks crisp on dark espresso ground; tint cleanly if needed
	if _banner_rect != null:
		_banner_rect.visible = true

func _on_toggle_theme() -> void:
	_apply_theme(not dark_mode)

func _on_mode_changed(idx: int) -> void:
	_story_mode = (idx == 0)

func _on_diff_changed(idx: int) -> void:
	_selected_difficulty = _diff_btn.get_item_id(idx) as AIController.Difficulty

func _on_deity_changed(idx: int) -> void:
	_selected_deity_id = DeityRegistry.DEITY_ORDER[idx]
	_refresh_deity_preview()

func _refresh_deity_preview() -> void:
	var d: DeityData = _deities.get(_selected_deity_id, null)
	if d == null:
		return
	_deity_lore.text = "%s — %s" % [d.display_name, d.lore_summary]
	_deity_stats.text = "Replenish %+d | Attack %+d | Defend %+d | Rerolls %d/turn | Cost ×%.2f | Recovery ×%.2f | Risk ×%.2f" % [
		d.replenish_roll_mod, d.attack_roll_mod, d.defend_roll_mod,
		d.rerolls_per_turn, d.improvement_cost_mult, d.farmer_recovery_mult, d.catastrophe_risk_mult
	]

func _refresh_continue_btn() -> void:
	_continue_btn.disabled = not StorageAdapter.has_save()

func _on_start_pressed() -> void:
	_launch_game(null)

func _on_continue_pressed() -> void:
	var loaded := StorageAdapter.load_state()
	if loaded != null:
		_launch_game(loaded)
	else:
		_refresh_continue_btn()

func _launch_game(loaded_state: TurnState) -> void:
	if _active_game != null:
		_active_game.queue_free()
	_active_game = GAME_SCENE.instantiate() as GameScreen
	_active_game.dark_mode = dark_mode
	_active_game.return_to_menu_requested.connect(_on_return_to_menu)
	add_child(_active_game)
	_menu_layer.visible = false

	if loaded_state != null:
		_active_game.load_existing_match(loaded_state)
	else:
		_active_game.start_new_match(_selected_deity_id, _selected_difficulty, _story_mode)

func _on_return_to_menu() -> void:
	if _active_game != null:
		dark_mode = _active_game.dark_mode
		_active_game.queue_free()
		_active_game = null
	_menu_layer.visible = true
	_apply_theme(dark_mode)
	_refresh_continue_btn()
