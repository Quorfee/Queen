# res://scenes/game_screen.gd
class_name GameScreen
extends Control

## Playable Strategy Match Screen for Queen of the Nile.
## Drives human taps + AI opponent turns over MatchSimulator with local auto-saves.

signal return_to_menu_requested

var state: TurnState = null
var dark_mode: bool = false
var _seasons: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _selected_id: StringName = &""
var _winner_seat: int = -1
var _log_lines: Array[String] = []

@onready var _bg_rect: ColorRect = $BgRect
@onready var _header_label: Label = $RootMargin/MainVBox/TopBar/TopHBox/HeaderLabel
@onready var _stats_label: Label = $RootMargin/MainVBox/TopBar/TopHBox/StatsLabel
@onready var _theme_btn: Button = $RootMargin/MainVBox/TopBar/TopHBox/ThemeBtn
@onready var _save_btn: Button = $RootMargin/MainVBox/TopBar/TopHBox/SaveBtn
@onready var _menu_btn: Button = $RootMargin/MainVBox/TopBar/TopHBox/MenuBtn
@onready var _board_view: BoardView = $RootMargin/MainVBox/BoardView
@onready var _zoom_in_btn: Button = $RootMargin/MainVBox/BoardOverlay/ZoomInBtn
@onready var _zoom_out_btn: Button = $RootMargin/MainVBox/BoardOverlay/ZoomOutBtn
@onready var _reset_cam_btn: Button = $RootMargin/MainVBox/BoardOverlay/ResetCamBtn
@onready var _nome_info_label: Label = $RootMargin/MainVBox/BottomPanel/BottomVBox/NomeInfoLabel
@onready var _chronicle_label: Label = $RootMargin/MainVBox/BottomPanel/BottomVBox/ChronicleLabel
@onready var _deploy_one_btn: Button = $RootMargin/MainVBox/BottomPanel/BottomVBox/ActionRow/DeployOneBtn
@onready var _deploy_all_btn: Button = $RootMargin/MainVBox/BottomPanel/BottomVBox/ActionRow/DeployAllBtn
@onready var _granary_btn: Button = $RootMargin/MainVBox/BottomPanel/BottomVBox/ActionRow/GranaryBtn
@onready var _pact_btn: Button = $RootMargin/MainVBox/BottomPanel/BottomVBox/ActionRow/PactBtn
@onready var _end_turn_btn: Button = $RootMargin/MainVBox/BottomPanel/BottomVBox/ActionRow/EndTurnBtn

func _ready() -> void:
	_seasons = DeityRegistry.load_seasons()
	_board_view.nome_selected.connect(_on_nome_selected)
	_board_view.attack_requested.connect(_on_attack_requested)
	_theme_btn.pressed.connect(_on_toggle_theme)
	_save_btn.pressed.connect(_on_save_pressed)
	_menu_btn.pressed.connect(func() -> void: return_to_menu_requested.emit())
	_zoom_in_btn.pressed.connect(func() -> void: _board_view.adjust_zoom(1.18))
	_zoom_out_btn.pressed.connect(func() -> void: _board_view.adjust_zoom(0.84))
	_reset_cam_btn.pressed.connect(func() -> void: _board_view.reset_camera())
	_deploy_one_btn.pressed.connect(func() -> void: _deploy_to_selected(1))
	_deploy_all_btn.pressed.connect(func() -> void: _deploy_to_selected(-1))
	_granary_btn.pressed.connect(_on_improve_granary)
	_pact_btn.pressed.connect(_on_forge_pact)
	_end_turn_btn.pressed.connect(_on_end_turn)
	apply_theme(dark_mode)

func start_new_match(
	player_deity_id: StringName,
	difficulty: AIController.Difficulty,
	is_story_mode: bool,
	seed_val: int = 0
) -> void:
	_rng = RandomNumberGenerator.new()
	if seed_val == 0:
		_rng.randomize()
	else:
		_rng.seed = seed_val

	var lineup: Array[DeityData] = []
	var player_deity := DeityRegistry.instantiate_deity(player_deity_id)
	if player_deity == null:
		player_deity = DeityRegistry.instantiate_deity(&"ra")
	lineup.append(player_deity)

	# Pick 3 distinct AI patron deities deterministically
	var pool: Array[StringName] = []
	for d_id in DeityRegistry.DEITY_ORDER:
		if d_id != player_deity.id:
			pool.append(d_id)
	for _i in range(3):
		var pick_idx: int = _rng.randi_range(0, pool.size() - 1)
		lineup.append(DeityRegistry.instantiate_deity(pool[pick_idx]))
		pool.remove_at(pick_idx)

	state = MatchSimulator.create_match_state(lineup, _rng, [0], difficulty, is_story_mode)
	_winner_seat = -1
	_selected_id = &""
	_log_lines.clear()

	var report := MatchSimulator.begin_player_turn(state, 0, _seasons, _rng)
	_push_log("Reign begins under %s! +%d levies ready to deploy." % [player_deity.display_name, int(report["replenished"])])
	_board_view.set_state(state)
	_board_view.reset_camera()
	_refresh_ui()

func load_existing_match(loaded_state: TurnState) -> void:
	state = loaded_state
	_rng = RandomNumberGenerator.new()
	_rng.seed = state.rng_seed + state.year * 100 + state.week
	_winner_seat = MatchSimulator.check_winner(state)
	_selected_id = &""
	_log_lines.clear()
	_push_log("Campaign resumed — Year %d, Week %d." % [state.year, state.week])
	_board_view.set_state(state)
	_board_view.reset_camera()
	_refresh_ui()

func apply_theme(is_dark: bool) -> void:
	dark_mode = is_dark
	theme = ThemePalette.build_theme(dark_mode)
	if _bg_rect != null:
		_bg_rect.color = ThemePalette.bg(dark_mode)
	if _board_view != null:
		_board_view.set_dark_mode(dark_mode)
	if _theme_btn != null:
		_theme_btn.text = "Light" if dark_mode else "Dark"

func _on_toggle_theme() -> void:
	apply_theme(not dark_mode)

func _on_save_pressed() -> void:
	if state == null:
		return
	var err := StorageAdapter.save_state(state)
	if err == OK:
		_push_log("Campaign saved locally.")
	else:
		_push_log("Save failed (code %d)." % err)
	_refresh_ui()

func _on_nome_selected(nome_id: StringName) -> void:
	_selected_id = nome_id
	_refresh_selection_highlights()
	_refresh_ui()

func _on_attack_requested(from_id: StringName, to_id: StringName) -> void:
	if state == null or _winner_seat >= 0:
		return
	var src: NomeData = state.nomes[from_id]
	var dst: NomeData = state.nomes[to_id]
	var commit: int = maxi(1, src.troops - 1)
	var res := MatchSimulator.resolve_attack(state, from_id, to_id, 0, commit, _rng)
	if not res["ok"]:
		_push_log(res["reason"])
	else:
		var verb := "captured" if res["captured"] else "clashed at"
		var msg := "You %s %s (lost %d, enemy lost %d)%s." % [
			verb, dst.display_name, int(res["atk_losses"]), int(res["def_losses"]),
			" — storm backfire!" if res["catastrophe"] else ""
		]
		_push_log(msg)
		if res["captured"]:
			_selected_id = to_id
		_check_match_end()
	_refresh_selection_highlights()
	_refresh_ui()

func _deploy_to_selected(amount: int) -> void:
	if state == null or _selected_id == &"" or _winner_seat >= 0:
		return
	var pool: int = int(state.players[0].get("reinforcements", 0))
	var to_place: int = pool if amount < 0 else mini(amount, pool)
	if MatchSimulator.deploy_reinforcement_to_nome(state, 0, _selected_id, to_place):
		var nome: NomeData = state.nomes[_selected_id]
		_push_log("Deployed +%d levies to %s." % [to_place, nome.display_name])
		_refresh_selection_highlights()
		_refresh_ui()

func _on_improve_granary() -> void:
	if state == null or _selected_id == &"" or _winner_seat >= 0:
		return
	var res := MatchSimulator.improve_granary(state, 0, _selected_id)
	if res["ok"]:
		var nome: NomeData = state.nomes[_selected_id]
		_push_log("Expanded granaries in %s (-%d gold)." % [nome.display_name, int(res["cost"])])
	else:
		_push_log(res["reason"])
	_refresh_ui()

func _on_forge_pact() -> void:
	if state == null or _selected_id == &"" or _winner_seat >= 0:
		return
	var nome: NomeData = state.nomes[_selected_id]
	var res := MatchSimulator.forge_border_pact(state, 0, nome.border_nation_id, true, _rng)
	if res["ok"]:
		_push_log("Forged stealth pact with %s!" % String(nome.border_nation_id).capitalize())
	else:
		_push_log(res["reason"])
	_refresh_ui()

func _on_end_turn() -> void:
	if state == null or _winner_seat >= 0:
		return

	# Auto-deploy any leftover human reinforcements to frontier Nomes
	MatchSimulator.deploy_reinforcements_auto(state, 0, _rng)

	# Run AI opponent turns (seats 1..3)
	for seat in range(1, state.players.size()):
		state.current_player_idx = seat
		var ai_res := MatchSimulator.run_ai_turn(state, seat, _seasons, _rng)
		var captures := 0
		for act in ai_res["actions"]:
			if act.get("captured", false):
				captures += 1
		if captures > 0:
			_push_log("%s captured %d Nome(s)." % [state.players[seat]["name"], captures])
		if _check_match_end():
			_refresh_selection_highlights()
			_refresh_ui()
			return

	# Advance week & resolve seasonal inundation / recovery / harvest / famine
	var week_rep := MatchSimulator.advance_week(state, _seasons, _rng)
	if int(week_rep["total_famines"]) > 0:
		_push_log("Famine struck %d Nome(s) across the valley!" % int(week_rep["total_famines"]))

	# Start next human turn
	state.current_player_idx = 0
	var turn_rep := MatchSimulator.begin_player_turn(state, 0, _seasons, _rng)
	for clue in turn_rep["clues"]:
		_push_log(clue)
	_push_log("Week %d (%s): +%d levies ready." % [
		state.week,
		DeityRegistry.season_name(DeityRegistry.season_for_week(state.week)),
		int(turn_rep["replenished"])
	])

	StorageAdapter.save_state(state)
	_check_match_end()
	_refresh_selection_highlights()
	_refresh_ui()

func _check_match_end() -> bool:
	_winner_seat = MatchSimulator.check_winner(state)
	if _winner_seat >= 0:
		var winner_name: String = state.players[_winner_seat]["name"]
		if _winner_seat == 0:
			_push_log("VICTORY! %s has unified Upper and Lower Egypt!" % winner_name)
		else:
			_push_log("DEFEAT! %s claimed hegemony over the Nile." % winner_name)
		return true
	return false

func _refresh_selection_highlights() -> void:
	var targets: Array[StringName] = []
	if state != null and _selected_id != &"" and _winner_seat < 0 and state.nomes.has(_selected_id):
		var src: NomeData = state.nomes[_selected_id]
		if src.owner_id == 0:
			for adj_id in src.neighbors:
				if MatchSimulator.can_attack(state, _selected_id, adj_id, 0)["ok"]:
					targets.append(adj_id)
	_board_view.set_selection(_selected_id, targets)

func _refresh_ui() -> void:
	if state == null:
		return
	var season: SeasonConfig.Season = DeityRegistry.season_for_week(state.week)
	var p0: Dictionary = state.players[0]
	var deity: DeityData = p0["deity"]
	var owned_count: int = MatchSimulator.get_owned_nomes(state, 0).size()

	_header_label.text = "Year %d · Wk %d · %s" % [state.year, state.week, DeityRegistry.season_name(season)]
	_stats_label.text = "%s (%s) | Nomes: %d/24 | Gold: %d | Levies: %d" % [
		p0["name"], deity.display_name, owned_count, int(p0.get("treasury", 0)), int(p0.get("reinforcements", 0))
	]

	if _selected_id != &"" and state.nomes.has(_selected_id):
		var n: NomeData = state.nomes[_selected_id]
		var owner_txt := "Neutral"
		if n.owner_id >= 0 and n.owner_id < state.players.size():
			owner_txt = "%s (%s)" % [state.players[n.owner_id]["name"], ThemePalette.faction_sigil(n.owner_id)]
		var border_txt := "" if n.border_nation_id == &"" else " | Border: %s" % String(n.border_nation_id).capitalize()
		var nile_txt := " | Nile" if n.is_nile_border else ""
		_nome_info_label.text = "%s [%s] — Troops: %d | Farmers: %d | Granary: %d | Fertility: %d%s%s" % [
			n.display_name, owner_txt, n.troops, n.farmers, n.granary, n.base_fertility, nile_txt, border_txt
		]
	else:
		_nome_info_label.text = "Tap one of your Nomes (Sigil I) to deploy levies, improve granaries, or tap a ringed neighbor to attack."

	var pool: int = int(p0.get("reinforcements", 0))
	var is_mine: bool = (_selected_id != &"" and state.nomes.has(_selected_id) and state.nomes[_selected_id].owner_id == 0)
	var has_border: bool = (is_mine and state.nomes[_selected_id].border_nation_id != &"")

	_deploy_one_btn.disabled = not (is_mine and pool > 0 and _winner_seat < 0)
	_deploy_all_btn.disabled = not (is_mine and pool > 0 and _winner_seat < 0)
	_granary_btn.disabled = not (is_mine and _winner_seat < 0)
	_pact_btn.disabled = not (has_border and _winner_seat < 0)
	_end_turn_btn.disabled = (_winner_seat >= 0)

	_chronicle_label.text = " · ".join(_log_lines.slice(maxi(0, _log_lines.size() - 2)))
	_board_view.queue_redraw()

func _push_log(msg: String) -> void:
	_log_lines.append(msg)
	while _log_lines.size() > 16:
		_log_lines.pop_front()
