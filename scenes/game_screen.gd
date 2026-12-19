# res://scenes/game_screen.gd
class_name GameScreen
extends Control

## Adaptive Portrait/Landscape Strategy Match Screen for Queen of the Nile.
## Drives human taps, fortify/attack/monument/pact actions, Story Mode decrees,
## offline AI turns, and local user:// auto-saves.

signal return_to_menu_requested

enum CommitMode { MAX, HALF, SAFE }

var state: TurnState = null
var dark_mode: bool = false
var _seasons: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _selected_id: StringName = &""
var _winner_seat: int = -1
var _fortify_mode: bool = false
var _commit_mode: CommitMode = CommitMode.MAX
var _log_lines: Array[String] = []
var _pending_story_event: Dictionary = {}
var _last_deity_id: StringName = &"ra"
var _last_difficulty: AIController.Difficulty = AIController.Difficulty.MODERATE
var _last_story_mode: bool = true

@onready var _bg_rect: ColorRect = $BgRect
@onready var _header_label: Label = $RootMargin/MainVBox/TopBar/TopVBox/TopRow/HeaderLabel
@onready var _stats_label: Label = $RootMargin/MainVBox/TopBar/TopVBox/StatsLabel
@onready var _theme_btn: Button = $RootMargin/MainVBox/TopBar/TopVBox/TopRow/ThemeBtn
@onready var _save_btn: Button = $RootMargin/MainVBox/TopBar/TopVBox/TopRow/SaveBtn
@onready var _menu_btn: Button = $RootMargin/MainVBox/TopBar/TopVBox/TopRow/MenuBtn
@onready var _content_split: BoxContainer = $RootMargin/MainVBox/ContentSplit
@onready var _standings_label: Label = $RootMargin/MainVBox/ContentSplit/BoardPane/StandingsLabel
@onready var _board_view: BoardView = $RootMargin/MainVBox/ContentSplit/BoardPane/BoardView
@onready var _zoom_in_btn: Button = $RootMargin/MainVBox/ContentSplit/BoardPane/BoardControls/ZoomInBtn
@onready var _zoom_out_btn: Button = $RootMargin/MainVBox/ContentSplit/BoardPane/BoardControls/ZoomOutBtn
@onready var _reset_cam_btn: Button = $RootMargin/MainVBox/ContentSplit/BoardPane/BoardControls/ResetCamBtn
@onready var _command_panel: PanelContainer = $RootMargin/MainVBox/ContentSplit/CommandPanel
@onready var _nome_info_label: Label = $RootMargin/MainVBox/ContentSplit/CommandPanel/CommandVBox/NomeInfoLabel
@onready var _chronicle_label: Label = $RootMargin/MainVBox/ContentSplit/CommandPanel/CommandVBox/ChronicleLabel
@onready var _deploy_one_btn: Button = $RootMargin/MainVBox/ContentSplit/CommandPanel/CommandVBox/MilitaryRow/DeployOneBtn
@onready var _deploy_all_btn: Button = $RootMargin/MainVBox/ContentSplit/CommandPanel/CommandVBox/MilitaryRow/DeployAllBtn
@onready var _commit_mode_btn: Button = $RootMargin/MainVBox/ContentSplit/CommandPanel/CommandVBox/MilitaryRow/CommitModeBtn
@onready var _fortify_btn: Button = $RootMargin/MainVBox/ContentSplit/CommandPanel/CommandVBox/MilitaryRow/FortifyBtn
@onready var _granary_btn: Button = $RootMargin/MainVBox/ContentSplit/CommandPanel/CommandVBox/CivicRow/GranaryBtn
@onready var _monument_btn: Button = $RootMargin/MainVBox/ContentSplit/CommandPanel/CommandVBox/CivicRow/MonumentBtn
@onready var _open_pact_btn: Button = $RootMargin/MainVBox/ContentSplit/CommandPanel/CommandVBox/CivicRow/OpenPactBtn
@onready var _stealth_pact_btn: Button = $RootMargin/MainVBox/ContentSplit/CommandPanel/CommandVBox/CivicRow/StealthPactBtn
@onready var _end_turn_btn: Button = $RootMargin/MainVBox/ContentSplit/CommandPanel/CommandVBox/EndTurnBtn

@onready var _story_overlay: CenterContainer = $StoryOverlay
@onready var _story_title: Label = $StoryOverlay/StoryPanel/StoryVBox/StoryTitle
@onready var _story_body: Label = $StoryOverlay/StoryPanel/StoryVBox/StoryBody
@onready var _choice_btn_a: Button = $StoryOverlay/StoryPanel/StoryVBox/ChoiceBtnA
@onready var _choice_btn_b: Button = $StoryOverlay/StoryPanel/StoryVBox/ChoiceBtnB

@onready var _result_overlay: CenterContainer = $ResultOverlay
@onready var _result_title: Label = $ResultOverlay/ResultPanel/ResultVBox/ResultTitle
@onready var _result_summary: Label = $ResultOverlay/ResultPanel/ResultVBox/ResultSummary
@onready var _play_again_btn: Button = $ResultOverlay/ResultPanel/ResultVBox/ResultButtons/PlayAgainBtn
@onready var _result_menu_btn: Button = $ResultOverlay/ResultPanel/ResultVBox/ResultButtons/ResultMenuBtn

func _ready() -> void:
	_seasons = DeityRegistry.load_seasons()
	resized.connect(_update_responsive_layout)
	_board_view.nome_selected.connect(_on_nome_selected)
	_board_view.attack_requested.connect(_on_attack_requested)
	_board_view.fortify_requested.connect(_on_fortify_requested)
	_theme_btn.pressed.connect(_on_toggle_theme)
	_save_btn.pressed.connect(_on_save_pressed)
	_menu_btn.pressed.connect(func() -> void: return_to_menu_requested.emit())
	_zoom_in_btn.pressed.connect(func() -> void: _board_view.adjust_zoom(1.18))
	_zoom_out_btn.pressed.connect(func() -> void: _board_view.adjust_zoom(0.84))
	_reset_cam_btn.pressed.connect(func() -> void: _board_view.reset_camera())
	_deploy_one_btn.pressed.connect(func() -> void: _deploy_to_selected(1))
	_deploy_all_btn.pressed.connect(func() -> void: _deploy_to_selected(-1))
	_commit_mode_btn.pressed.connect(_on_cycle_commit_mode)
	_fortify_btn.pressed.connect(_on_toggle_fortify_mode)
	_granary_btn.pressed.connect(_on_improve_granary)
	_monument_btn.pressed.connect(_on_build_monument)
	_open_pact_btn.pressed.connect(func() -> void: _on_forge_pact(false))
	_stealth_pact_btn.pressed.connect(func() -> void: _on_forge_pact(true))
	_end_turn_btn.pressed.connect(_on_end_turn)
	_choice_btn_a.pressed.connect(func() -> void: _resolve_story_choice(0))
	_choice_btn_b.pressed.connect(func() -> void: _resolve_story_choice(1))
	_play_again_btn.pressed.connect(func() -> void: start_new_match(_last_deity_id, _last_difficulty, _last_story_mode))
	_result_menu_btn.pressed.connect(func() -> void: return_to_menu_requested.emit())

	apply_theme(dark_mode)
	_update_responsive_layout()

func is_landscape_layout() -> bool:
	return size.x > size.y * 1.05

func _update_responsive_layout() -> void:
	if _content_split == null or _command_panel == null:
		return
	var landscape: bool = is_landscape_layout()
	_content_split.vertical = not landscape
	if landscape:
		_command_panel.custom_minimum_size = Vector2(clampf(size.x * 0.34, 320.0, 460.0), 0.0)
	else:
		_command_panel.custom_minimum_size = Vector2(0.0, 0.0)

func start_new_match(
	player_deity_id: StringName,
	difficulty: AIController.Difficulty,
	is_story_mode: bool,
	seed_val: int = 0
) -> void:
	_last_deity_id = player_deity_id
	_last_difficulty = difficulty
	_last_story_mode = is_story_mode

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
	_fortify_mode = false
	_pending_story_event = {}
	_story_overlay.visible = false
	_result_overlay.visible = false
	_log_lines.clear()

	var report := MatchSimulator.begin_player_turn(state, 0, _seasons, _rng)
	_push_log("Reign begins under %s! +%d levies ready." % [player_deity.display_name, int(report["replenished"])])
	_board_view.set_state(state)
	_board_view.reset_camera()
	_check_story_event()
	_refresh_selection_highlights()
	_refresh_ui()

func load_existing_match(loaded_state: TurnState) -> void:
	state = loaded_state
	_rng = RandomNumberGenerator.new()
	_rng.seed = state.rng_seed + state.year * 100 + state.week
	_winner_seat = MatchSimulator.check_winner(state)
	_selected_id = &""
	_fortify_mode = false
	_pending_story_event = {}
	_story_overlay.visible = false
	_result_overlay.visible = (_winner_seat >= 0)
	_log_lines.clear()
	_push_log("Campaign resumed — Year %d, Week %d." % [state.year, state.week])
	_board_view.set_state(state)
	_board_view.reset_camera()
	_refresh_selection_highlights()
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
	_push_log("Campaign saved locally." if err == OK else "Save failed (code %d)." % err)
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

func _on_toggle_fortify_mode() -> void:
	_fortify_mode = not _fortify_mode
	_fortify_btn.text = "Fortify: ON" if _fortify_mode else "Fortify"
	_refresh_selection_highlights()
	_refresh_ui()

func _on_nome_selected(nome_id: StringName) -> void:
	_selected_id = nome_id
	_refresh_selection_highlights()
	_refresh_ui()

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
	if state == null or _winner_seat >= 0 or _story_overlay.visible:
		return
	var src: NomeData = state.nomes[from_id]
	var dst: NomeData = state.nomes[to_id]
	var commit: int = _compute_commit_troops(src)
	var res := MatchSimulator.resolve_attack(state, from_id, to_id, 0, commit, _rng)
	if not res["ok"]:
		_push_log(res["reason"])
	else:
		_board_view.flash_nome(to_id)
		var verb := "captured" if res["captured"] else "clashed at"
		var msg := "You %s %s (lost %d, enemy lost %d)%s." % [
			verb, dst.display_name, int(res["atk_losses"]), int(res["def_losses"]),
			" — storm backfire!" if res["catastrophe"] else ""
		]
		_push_log(msg)
		if res["captured"]:
			_selected_id = to_id
		_check_match_end()
		if _winner_seat < 0:
			_check_story_event()
	_refresh_selection_highlights()
	_refresh_ui()

func _on_fortify_requested(from_id: StringName, to_id: StringName) -> void:
	if state == null or _winner_seat >= 0 or _story_overlay.visible:
		return
	var src: NomeData = state.nomes[from_id]
	var move_amt: int = _compute_commit_troops(src)
	var res := MatchSimulator.fortify_troops(state, from_id, to_id, 0, move_amt)
	if res["ok"]:
		_board_view.flash_nome(to_id)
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
	var pool: int = int(state.players[0].get("reinforcements", 0))
	var to_place: int = pool if amount < 0 else mini(amount, pool)
	if MatchSimulator.deploy_reinforcement_to_nome(state, 0, _selected_id, to_place):
		_board_view.flash_nome(_selected_id)
		_push_log("Deployed +%d levies to %s." % [to_place, state.nomes[_selected_id].display_name])
		_refresh_selection_highlights()
		_refresh_ui()

func _on_improve_granary() -> void:
	if state == null or _selected_id == &"" or _winner_seat >= 0:
		return
	var res := MatchSimulator.improve_granary(state, 0, _selected_id)
	if res["ok"]:
		_board_view.flash_nome(_selected_id)
		_push_log("Expanded granaries in %s (-%d gold)." % [state.nomes[_selected_id].display_name, int(res["cost"])])
	else:
		_push_log(res["reason"])
	_refresh_ui()

func _on_build_monument() -> void:
	if state == null or _selected_id == &"" or _winner_seat >= 0:
		return
	var res := MatchSimulator.build_monument(state, 0, _selected_id)
	if res["ok"]:
		_board_view.flash_nome(_selected_id)
		_push_log("Raised a Monument at %s (-%d gold, +2 levies, unrest calmed)!" % [
			state.nomes[_selected_id].display_name, int(res["cost"])
		])
		_check_story_event()
	else:
		_push_log(res["reason"])
	_refresh_ui()

func _on_forge_pact(is_stealth: bool) -> void:
	if state == null or _selected_id == &"" or _winner_seat >= 0:
		return
	var nome: NomeData = state.nomes[_selected_id]
	var res := MatchSimulator.forge_border_pact(state, 0, nome.border_nation_id, is_stealth, _rng)
	if res["ok"]:
		var kind := "stealth pact" if is_stealth else "open trade pact"
		_push_log("Forged %s with %s!" % [kind, String(nome.border_nation_id).capitalize()])
	else:
		_push_log(res["reason"])
	_refresh_ui()

func _on_end_turn() -> void:
	if state == null or _winner_seat >= 0 or _story_overlay.visible:
		return

	_fortify_mode = false
	_fortify_btn.text = "Fortify"
	MatchSimulator.deploy_reinforcements_auto(state, 0, _rng)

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

	var week_rep := MatchSimulator.advance_week(state, _seasons, _rng)
	if int(week_rep["total_famines"]) > 0:
		_push_log("Famine struck %d Nome(s) across the valley!" % int(week_rep["total_famines"]))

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
	StorageAdapter.append_turn_log({
		"year": state.year,
		"week": state.week,
		"nomes_p0": MatchSimulator.get_owned_nomes(state, 0).size(),
		"famines_week": int(week_rep["total_famines"]),
	})

	if not _check_match_end():
		_check_story_event()
	_refresh_selection_highlights()
	_refresh_ui()

func _check_story_event() -> void:
	if state == null or not state.is_story_mode or _winner_seat >= 0:
		return
	var seen_raw: Array = state.players[0].get("story_events_seen", [])
	var seen: Array[StringName] = []
	for item in seen_raw:
		seen.append(StringName(item))
	var ev := StoryDirector.evaluate_pending_event(state, seen)
	if ev.is_empty():
		return
	_pending_story_event = ev
	_story_title.text = ev["title"]
	_story_body.text = ev["body"]
	var choices: Array = ev["choices"]
	_choice_btn_a.text = choices[0]["label"]
	_choice_btn_b.text = choices[1]["label"]
	_story_overlay.visible = true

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
	_push_log(summary)
	_refresh_selection_highlights()
	_refresh_ui()

func _check_match_end() -> bool:
	_winner_seat = MatchSimulator.check_winner(state)
	if _winner_seat >= 0:
		var winner_name: String = state.players[_winner_seat]["name"]
		var p0: Dictionary = state.players[0]
		var owned_p0: int = MatchSimulator.get_owned_nomes(state, 0).size()
		if _winner_seat == 0:
			_result_title.text = "Unification of the Two Lands!"
			_push_log("VICTORY! %s has unified Upper and Lower Egypt!" % winner_name)
		else:
			_result_title.text = "Dynasty Fallen"
			_push_log("DEFEAT! %s claimed hegemony over the Nile." % winner_name)
		_result_summary.text = "Winner: %s\nYear %d, Week %d\nYour Nomes: %d/42 · Monuments: %d · Famines Survived: %d" % [
			winner_name, state.year, state.week, owned_p0, int(p0.get("monuments", 0)), int(p0.get("famines", 0))
		]
		_result_overlay.visible = true
		return true
	return false

func _refresh_selection_highlights() -> void:
	var atk_targets: Array[StringName] = []
	var fort_targets: Array[StringName] = []
	if state != null and _selected_id != &"" and _winner_seat < 0 and state.nomes.has(_selected_id):
		var src: NomeData = state.nomes[_selected_id]
		if src.owner_id == 0:
			for adj_id in src.neighbors:
				if MatchSimulator.can_attack(state, _selected_id, adj_id, 0)["ok"]:
					atk_targets.append(adj_id)
				if MatchSimulator.can_fortify(state, _selected_id, adj_id, 0)["ok"]:
					fort_targets.append(adj_id)
	_board_view.set_selection(_selected_id, atk_targets, fort_targets, _fortify_mode)

func _refresh_ui() -> void:
	if state == null:
		return
	var season: SeasonConfig.Season = DeityRegistry.season_for_week(state.week)
	var p0: Dictionary = state.players[0]
	var deity: DeityData = p0["deity"]
	var owned_count: int = MatchSimulator.get_owned_nomes(state, 0).size()

	_header_label.text = "Yr %d · Wk %d · %s" % [state.year, state.week, DeityRegistry.season_name(season)]
	_stats_label.text = "%s (%s) | Nomes: %d/24 | Gold: %d | Levies: %d | Monuments: %d" % [
		p0["name"], deity.display_name, owned_count, int(p0.get("treasury", 0)),
		int(p0.get("reinforcements", 0)), int(p0.get("monuments", 0))
	]

	var standing_parts: Array[String] = []
	for seat in range(state.players.size()):
		var cnt: int = MatchSimulator.get_owned_nomes(state, seat).size()
		var d_name: String = (state.players[seat]["deity"] as DeityData).display_name
		standing_parts.append("%s %s:%d" % [ThemePalette.faction_sigil(seat), d_name.left(4), cnt])
	_standings_label.text = "  ·  ".join(standing_parts)

	if _selected_id != &"" and state.nomes.has(_selected_id):
		var n: NomeData = state.nomes[_selected_id]
		var owner_txt := "Neutral"
		if n.owner_id >= 0 and n.owner_id < state.players.size():
			owner_txt = "%s (%s)" % [state.players[n.owner_id]["name"], ThemePalette.faction_sigil(n.owner_id)]
		var tags: Array[String] = []
		if n.is_nile_border:
			tags.append("Nile")
		if n.is_religious_site:
			tags.append("Sacred")
		if n.border_nation_id != &"":
			tags.append("Border: %s" % String(n.border_nation_id).capitalize())
		var tag_str := "" if tags.is_empty() else " [" + ", ".join(tags) + "]"
		_nome_info_label.text = "%s (%s)%s\nTroops: %d · Farmers: %d · Granary: %d · Fertility: %d · Unrest: %d%%" % [
			n.display_name, owner_txt, tag_str, n.troops, n.farmers, n.granary, n.base_fertility, int(round(n.unrest * 100.0))
		]
	else:
		_nome_info_label.text = "Tap one of your Nomes (Sigil I) to deploy levies, fortify, build, or tap a ringed neighbor to attack."

	var pool: int = int(p0.get("reinforcements", 0))
	var is_mine: bool = (_selected_id != &"" and state.nomes.has(_selected_id) and state.nomes[_selected_id].owner_id == 0)
	var is_sacred: bool = (is_mine and state.nomes[_selected_id].is_religious_site)
	var has_border: bool = (is_mine and state.nomes[_selected_id].border_nation_id != &"")
	var modal_open: bool = _story_overlay.visible or _result_overlay.visible
	var active: bool = (_winner_seat < 0 and not modal_open)

	_deploy_one_btn.disabled = not (is_mine and pool > 0 and active)
	_deploy_all_btn.disabled = not (is_mine and pool > 0 and active)
	_fortify_btn.disabled = not (active and int(p0.get("fortifies_left", 0)) > 0)
	_granary_btn.disabled = not (is_mine and active)
	_monument_btn.disabled = not (is_sacred and active)
	_open_pact_btn.disabled = not (has_border and active)
	_stealth_pact_btn.disabled = not (has_border and active)
	_end_turn_btn.disabled = not active

	_chronicle_label.text = " · ".join(_log_lines.slice(maxi(0, _log_lines.size() - 3)))
	_board_view.queue_redraw()

func _push_log(msg: String) -> void:
	_log_lines.append(msg)
	while _log_lines.size() > 20:
		_log_lines.pop_front()
