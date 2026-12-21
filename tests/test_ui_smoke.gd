# res://tests/test_ui_smoke.gd
extends SceneTree

func _fail(msg: String) -> void:
	push_error("FAIL: %s" % msg)
	quit(1)

func _initialize() -> void:
	# Ensure clean preference & records state for deterministic test run
	SettingsAdapter.delete_settings()
	RecordsAdapter.delete_records()

	# 0a. Verify IntroScreen instantiates cleanly and runs procedural fallback
	var intro_packed := load("res://scenes/intro_screen.tscn") as PackedScene
	if intro_packed == null:
		_fail("Could not load res://scenes/intro_screen.tscn")
		return
	var intro_node := intro_packed.instantiate() as IntroScreen
	root.add_child(intro_node)
	await process_frame
	if intro_node._using_video or not intro_node._center_box.visible:
		_fail("IntroScreen should show procedural two-tone splash when intro.ogv is absent")
		return
	intro_node.queue_free()
	await process_frame

	var main_packed := load("res://scenes/main.tscn") as PackedScene
	if main_packed == null:
		_fail("Could not load res://scenes/main.tscn")
		return

	var main_node := main_packed.instantiate() as MainMenu
	root.add_child(main_node)
	await process_frame

	# 0b. Verify Royal Codex and Hall of Pharaohs modals open & dismiss cleanly
	main_node._codex_overlay.open(0)
	main_node._codex_overlay.show_tab(1)
	main_node._codex_overlay.show_tab(2)
	if not main_node._codex_overlay._body_label.text.contains("Bastet"):
		_fail("Codex 12 Deities tab missing expected deity entries")
		return
	main_node._codex_overlay.visible = false

	main_node._on_open_hall()
	if not main_node._hall_overlay.visible or not main_node._hall_body.text.contains("DYNASTIC CAREER RECORD"):
		_fail("Hall of Pharaohs overlay failed to open with career summary")
		return
	main_node.handle_back_request()
	if main_node._hall_overlay.visible:
		_fail("Back gesture did not close Hall of Pharaohs overlay")
		return

	# 1. Verify Custom Seed + Story Mode launch, Coronation decree, Guided Tutorial, Keyboard Shortcuts, and Save Slot
	main_node._seed_input.text = "hatshepsut"
	var expected_seed: int = MainMenu.parse_seed_text("hatshepsut")
	main_node._on_start_pressed()
	await process_frame

	var game: GameScreen = main_node._active_game
	if game == null or game.state == null or game.state.rng_seed != expected_seed:
		_fail("GameScreen failed to initialize with custom deterministic seed")
		return

	if not game._story_overlay.visible or not game._story_title.text.begins_with("Decree 1/14 — "):
		_fail("Expected Story Mode Coronation overlay with Decree 1/14 progress title")
		return
	game._resolve_story_choice(1)
	await process_frame
	if game._story_overlay.visible:
		_fail("Story overlay did not dismiss after choosing decree")
		return

	# Verify guided first-turn tutorial advances via Keyboard N (Next Front) -> Deploy -> Undo Levy -> Deploy
	if game._tutorial_step != 0 or not game._tutorial_row.visible:
		_fail("Expected Guided Tutorial Step 0 after Coronation")
		return
	if not game.handle_shortcut_key(KEY_N) or game._selected_id == &"" or game._tutorial_step != 1:
		_fail("Keyboard N (Next Front) did not select an owned frontier Nome and advance tutorial to Step 1")
		return
	if not game._battle_report_label.visible or not game._battle_report_label.text.begins_with("Odds vs "):
		_fail("Selecting frontier Nome did not display Pre-Attack Odds preview")
		return

	var pool_before: int = int(game.state.players[0]["reinforcements"])
	game._deploy_to_selected(1)
	if game._tutorial_step != 2 or int(game.state.players[0]["reinforcements"]) != pool_before - 1:
		_fail("Tutorial did not advance to Step 2 after deploying levies")
		return
	if not game.handle_shortcut_key(KEY_U) or int(game.state.players[0]["reinforcements"]) != pool_before:
		_fail("Keyboard U (Undo Levy) did not return deployed troop to reinforcement pool")
		return
	if not game.handle_shortcut_key(KEY_H) or not game._battle_report_label.text.begins_with("Advisor: "):
		_fail("Keyboard H (Advisor Hint) did not display Royal Advisor suggestion")
		return
	game._deploy_to_selected(1)

	# Verify Portrait vs Landscape responsive switch
	game.size = Vector2(1080, 1920)
	game._update_responsive_layout()
	if game.is_landscape_layout() or not game._content_split.vertical:
		_fail("Portrait viewport should use vertical BoxContainer layout")
		return

	game.size = Vector2(1920, 1080)
	game._update_responsive_layout()
	if not game.is_landscape_layout() or game._content_split.vertical:
		_fail("Landscape viewport should use horizontal BoxContainer layout")
		return

	# Verify Theme, Mute, AI Speed cycle, SeasonTimelineBar sync, Keyboard I/Esc for Intel/Chronicle, Save Slot 1, and Turn advance
	game.apply_theme(false)
	game.apply_theme(true)
	if game._season_timeline == null or not game._season_timeline.dark_mode or game._season_timeline.current_week != game.state.week:
		_fail("SeasonTimelineBar did not sync theme or current week")
		return
	game._on_toggle_mute()
	game._on_toggle_music()
	if game._sfx.music_enabled or game._music_btn.text != "NoMus":
		_fail("Music toggle did not disable ambient music and update button label")
		return
	game._on_toggle_haptics()
	if game._sfx.haptics_enabled or game._haptics_btn.text != "NoVib":
		_fail("Haptics toggle did not disable haptics and update button label")
		return
	game._board_view.spawn_popup(game._selected_id, "CAPTURED!", true)
	if game._board_view._popups.is_empty():
		_fail("BoardView.spawn_popup did not enqueue floating callout")
		return
	game._sfx.play_season_turn(SeasonConfig.Season.AKHET)
	game._sfx.play_season_turn(SeasonConfig.Season.SHEMU)
	game._sfx.play_raid()
	game._sfx.play_revolt()
	game._sfx.play_decree()
	game._on_cycle_ai_speed()
	if game._ai_speed != SettingsAdapter.AISpeed.FAST:
		_fail("AI Speed cycle did not advance from NORMAL to FAST")
		return

	# Exercise Akhet flood badge / Nile shimmer draw path safely
	var saved_week: int = game.state.week
	game.state.week = 5
	game._refresh_ui()
	await process_frame
	if game._season_timeline.current_week != 5:
		_fail("SeasonTimelineBar did not reflect Akhet week update")
		return
	game.state.week = saved_week
	game._refresh_ui()

	game.handle_shortcut_key(KEY_I)
	if not game._intel_overlay.visible or game._intel_body.text.is_empty():
		_fail("Keyboard I did not open Diplomacy & Intel drawer")
		return
	if not game._intel_body.text.contains("Active Resource Perks:") or not game._intel_body.text.contains("Story Campaign: 1/14"):
		_fail("Diplomacy & Intel drawer missing Active Resource Perks or Story Campaign progress readout")
		return
	game.state.players[0]["treasury"] = 40
	var pact_forged := MatchSimulator.forge_border_pact(game.state, 0, &"libya", false, game._rng)
	if not pact_forged["ok"]:
		_fail("Failed to forge test border pact for UI smoke check")
		return
	game.show_intel_tab(0)
	if game._scout_rivals_btn.disabled or game._break_pact_btn.disabled:
		_fail("Expected Scout Rivals and Break Pact buttons to be enabled in Diplomacy tab")
		return
	game._on_scout_rivals()
	if not game._scout_rivals_btn.disabled:
		_fail("Scout Rivals button should disable after scouting once per turn")
		return
	game._on_break_pact()
	if MatchSimulator.has_active_pact(game.state, 0, &"libya"):
		_fail("Break Pact button did not terminate active Libya pact")
		return
	game.show_intel_tab(1)
	if not game._intel_body.text.contains("TERRITORY CONTROL") or not game._intel_body.text.contains("ROYAL CHRONICLE"):
		_fail("Chronicle & Map Share tab failed to render territory bars and history")
		return
	# Android Back closes open overlay first, then opens Return-to-Menu confirmation
	main_node.handle_back_request()
	if game._intel_overlay.visible or game._confirm_menu_overlay.visible:
		_fail("Back gesture should close Intel overlay before opening Return-to-Menu modal")
		return
	main_node.handle_back_request()
	if not game._confirm_menu_overlay.visible:
		_fail("Back gesture with no modals open should show Return-to-Menu confirmation")
		return
	main_node.handle_back_request()
	if game._confirm_menu_overlay.visible:
		_fail("Second Back gesture should dismiss Return-to-Menu confirmation")
		return

	# Verify Map Layer cycling via Keyboard M (Factions -> Granary -> Sacred -> Factions)
	if game._board_view.map_layer != BoardView.MapLayer.FACTIONS:
		_fail("Map layer should start on FACTIONS")
		return
	game.handle_shortcut_key(KEY_M)
	if game._board_view.map_layer != BoardView.MapLayer.GRANARY or game._map_layer_btn.text != "Map: Granary":
		_fail("Keyboard M did not cycle Map Layer to GRANARY")
		return
	game.handle_shortcut_key(KEY_M)
	if game._board_view.map_layer != BoardView.MapLayer.SACRED_RESOURCES or game._map_layer_btn.text != "Map: Sacred":
		_fail("Keyboard M did not cycle Map Layer to SACRED_RESOURCES")
		return
	game.handle_shortcut_key(KEY_M)
	if game._board_view.map_layer != BoardView.MapLayer.FACTIONS or game._map_layer_btn.text != "Map: Factions":
		_fail("Keyboard M did not wrap Map Layer back to FACTIONS")
		return

	game._on_save_pressed()
	if not game._save_overlay.visible:
		_fail("Save Slot modal failed to open")
		return
	game._on_save_to_slot(1)
	if not StorageAdapter.has_slot(1):
		_fail("Failed to save campaign to Slot 1")
		return

	# Verify 2-Tap Attack Confirmation (first tap arms reticle & odds, Esc disarms, second tap strikes)
	if not game._confirm_attack or game._strike_mode_btn.text != "2-Tap":
		_fail("Expected 2-Tap strike confirmation enabled by default")
		return
	if not game._board_view.valid_targets.is_empty():
		var atk_from: StringName = game._selected_id
		var atk_to: StringName = game._board_view.valid_targets[0]
		var dst_troops_before: int = game.state.nomes[atk_to].troops
		game._on_attack_requested(atk_from, atk_to)
		if game._armed_target_id != atk_to or not game._battle_report_label.text.contains("again to STRIKE"):
			_fail("First tap in 2-Tap mode should arm target and display STRIKE confirmation odds")
			return
		if game.state.nomes[atk_to].troops != dst_troops_before:
			_fail("First tap in 2-Tap mode should not resolve combat before confirmation")
			return
		game._on_cycle_commit_mode()
		if game._armed_target_id != atk_to:
			_fail("Cycling commit mode should preserve armed target with live refreshed odds")
			return
		game.handle_shortcut_key(KEY_ESCAPE)
		if game._armed_target_id != &"":
			_fail("Escape should disarm armed attack target")
			return
		game._on_attack_requested(atk_from, atk_to)
		game._on_attack_requested(atk_from, atk_to)
		if game._armed_target_id != &"":
			_fail("Second tap on armed target should resolve attack and clear armed lock")
			return
		if game._story_overlay.visible:
			game._resolve_story_choice(0)
	game._on_toggle_strike_mode()
	if game._confirm_attack or game._strike_mode_btn.text != "1-Tap":
		_fail("Strike mode toggle did not switch from 2-Tap to 1-Tap")
		return
	game._on_toggle_strike_mode()

	game._on_toggle_fortify_mode()

	# Verify Unspent Levies End-Turn Guard modal (Stay vs Auto-Deploy & End)
	var start_week: int = game.state.week
	if int(game.state.players[0]["reinforcements"]) <= 0:
		game.state.players[0]["reinforcements"] = 1
		game._refresh_ui()
	if not game._end_turn_btn.text.contains("levies left"):
		_fail("EndTurnBtn should show remaining unspent levies count")
		return
	game._on_end_turn()
	if not game._confirm_end_turn_overlay.visible or game.state.week != start_week:
		_fail("End Turn with unspent levies should open Unspent Royal Levies confirmation modal")
		return
	game._on_confirm_end_turn_stay()
	if game._confirm_end_turn_overlay.visible or game.state.week != start_week:
		_fail("Stay & Deploy should dismiss modal without ending the turn")
		return
	game._on_end_turn()
	game._on_confirm_end_turn_auto()
	await process_frame

	if game.state.week == start_week or game._tutorial_step != -1:
		_fail("Auto-Deploy & End did not advance week or complete first-turn tutorial")
		return

	# Contextual tips: Akhet flood omen tip fires once, then is persisted as seen
	game.state.week = 5
	game._active_tip = ""
	game._tips_seen = []
	game._story_overlay.visible = false
	game._update_context_tip()
	if game._active_tip != "flood" or not game._tutorial_row.visible or not game._tutorial_label.text.begins_with("Tip: Akhet"):
		_fail("Akhet flood contextual tip did not display (tip=%s modal=%s step=%d win=%d)" % [game._active_tip, game._has_modal_open(), game._tutorial_step, game._winner_seat])
		return
	game._dismiss_tip()
	if not ("flood" in game._tips_seen) or game._tutorial_row.visible:
		_fail("Dismissing contextual tip did not persist it as seen")
		return

	# Verify Territory History sparklines & Round Recap integration in Chronicle tab
	var spark := GameScreen.build_sparkline([3, 5, 8, 12, 18, 24])
	if spark.length() != 6:
		_fail("GameScreen.build_sparkline did not render expected 6-point sparkline")
		return
	if game._territory_history.size() < 2:
		_fail("Advancing a week did not record a second Territory History snapshot")
		return
	var chron_txt := game.build_chronicle_summary()
	if not chron_txt.contains("TERRITORY TRAJECTORY"):
		_fail("Chronicle summary missing TERRITORY TRAJECTORY sparkline readout")
		return
	if game._story_overlay.visible:
		game._resolve_story_choice(0)
	game._round_recap_events = ["Horus +1 Nome", "Season → Peret"]
	game._round_recap_focus_id = &"memphis"
	game._recap_dismissed = false
	game._refresh_ui()
	if not game._recap_row.visible or not game._recap_label.text.contains("Last Round: Horus +1 Nome") or not game._recap_ping_btn.visible:
		_fail("Round Recap banner did not display between-turn digest and Locate Ping button")
		return
	game._recap_ping_btn.emit_signal("pressed")
	game._recap_history_btn.emit_signal("pressed")
	if not game._intel_overlay.visible or game._intel_tab != 1:
		_fail("Round Recap History button did not open Chronicle & Territory History tab")
		return
	game._intel_overlay.visible = false
	game._recap_dismiss_btn.emit_signal("pressed")
	if game._recap_row.visible:
		_fail("Round Recap Hide button did not dismiss recap banner")
		return

	# 2. Verify Main Menu Android Back exit confirmation, Daily Royal Challenge launch, & 2-Player Hotseat draft
	main_node._on_return_to_menu()
	await process_frame
	main_node.handle_back_request()
	if not main_node._confirm_exit_overlay.visible:
		_fail("Main Menu Back gesture should open Exit Confirmation modal")
		return
	main_node.handle_back_request()
	if main_node._confirm_exit_overlay.visible:
		_fail("Second Main Menu Back gesture should dismiss Exit Confirmation modal")
		return

	var daily_cfg := DailyChallenge.get_challenge_for_date()
	if not main_node._daily_btn.text.contains(String(daily_cfg["date_key"])):
		_fail("Main Menu Daily Royal Challenge button missing today's date key")
		return
	main_node._on_daily_challenge_pressed()
	await process_frame
	var daily_game: GameScreen = main_node._active_game
	if daily_game == null or daily_game.state.rng_seed != int(daily_cfg["seed"]) or not daily_game._header_label.text.contains("[Daily]"):
		_fail("Daily Royal Challenge did not launch with canonical daily seed and [Daily] header badge")
		return
	for sacred_id in [&"memphis", &"giza", &"heliopolis", &"thebes"]:
		daily_game.state.nomes[sacred_id].owner_id = 0
	daily_game.state.players[0]["monuments"] = MatchSimulator.MONUMENT_VICTORY_COUNT
	if not daily_game._check_match_end() or not daily_game._result_summary.text.contains("CAMPAIGN TRAJECTORY") or not daily_game._result_summary.text.contains("Daily Royal Challenge:") or not daily_game._result_summary.text.contains("Royal Seals Unlocked"):
		_fail("Daily Royal Challenge victory missing CAMPAIGN TRAJECTORY, Daily Challenge summary, or Royal Seals")
		return
	main_node._on_return_to_menu()
	await process_frame
	if not main_node._daily_btn.text.begins_with("★ Daily Cleared"):
		_fail("Main Menu Daily button did not update to ★ Daily Cleared after victory")
		return

	# Verify Blitz preset selection in MainMenu
	main_node._on_preset_changed(1)
	main_node._on_mode_changed(1)
	main_node._on_lock_draft_pressed()
	main_node._on_lock_draft_pressed()
	if main_node._drafted_deities.size() != 2 or main_node._drafted_deities[0] == main_node._drafted_deities[1]:
		_fail("2P Hotseat draft did not lock 2 distinct deities")
		return

	main_node._on_start_pressed()
	await process_frame
	var hs_game: GameScreen = main_node._active_game
	if hs_game == null or hs_game._active_seat != 0 or not hs_game._stats_label.text.contains("/18"):
		_fail("2P Hotseat Blitz failed to start on Seat 0 with 18-Nome target")
		return

	# Deploy all levies first so End Turn proceeds directly without modal
	hs_game._on_next_front()
	hs_game._deploy_to_selected(-1)
	hs_game._on_end_turn()
	await process_frame
	if hs_game._active_seat != 1 or not hs_game._handoff_overlay.visible:
		_fail("2P Hotseat End Turn should hand off to Seat 1 with Pass-the-Throne overlay")
		return
	hs_game._on_take_command()
	await process_frame
	if hs_game._handoff_overlay.visible:
		_fail("Pass-the-Throne overlay did not dismiss on Take Command")
		return

	# 3. Verify Victory breakdown, Copy Map Seed, and Hall of Pharaohs auto-recording
	for sacred_id in [&"memphis", &"giza", &"heliopolis", &"thebes"]:
		hs_game.state.nomes[sacred_id].owner_id = 0
	hs_game.state.players[0]["monuments"] = MatchSimulator.MONUMENT_VICTORY_COUNT
	if not hs_game._check_match_end() or not hs_game._result_overlay.visible:
		_fail("Monumental Works victory did not display ResultOverlay")
		return
	if not hs_game._result_summary.text.contains("FINAL STANDINGS") or not hs_game._result_summary.text.contains("Map Seed:"):
		_fail("ResultOverlay missing 4-faction FINAL STANDINGS or Map Seed")
		return
	hs_game._on_copy_seed()
	if not hs_game._copy_seed_btn.text.begins_with("Seed Copied: "):
		_fail("Copy Map Seed button did not confirm copied seed")
		return
	var saved_rec := RecordsAdapter.load_records()
	if int(saved_rec["matches_played"]) < 2 or int(saved_rec["human_wins"]) < 2:
		_fail("Victory did not auto-record into Hall of Pharaohs RecordsAdapter")
		return

	StorageAdapter.delete_slot(0)
	StorageAdapter.delete_slot(1)
	SettingsAdapter.delete_settings()
	RecordsAdapter.delete_records()
	print("PASS: IntroScreen, Hall of Pharaohs, Daily Royal Challenge, Round Recap, Territory Sparklines, Victory Breakdown, Map Layers, Android Back modals, Codex, Save Slots, and 2P Hotseat verified!")
	quit(0)
