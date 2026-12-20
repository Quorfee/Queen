# res://tests/test_sim_determinism.gd
extends SceneTree

var _failures: int = 0

func _assert_true(cond: bool, msg: String) -> void:
	if not cond:
		push_error("FAIL: %s" % msg)
		_failures += 1
	else:
		print("PASS: %s" % msg)

func _initialize() -> void:
	_test_deities_and_seasons()
	_test_board_topology()
	_test_akhet_inundation_lock()
	_test_fortify_and_monuments()
	_test_monumental_victory()
	_test_story_director()
	_test_google_play_adapter_offline()
	_test_determinism()
	_test_storage_roundtrip()
	_test_settings_adapter()
	_test_bundled_fonts()

	if _failures > 0:
		push_error("Test suite failed with %d error(s)." % _failures)
		quit(1)
	else:
		print("All simulation tests passed!")
		quit(0)

func _test_deities_and_seasons() -> void:
	var deities := DeityRegistry.load_all_deities()
	_assert_true(deities.size() == 12, "Loaded all 12 patron deities (%d)" % deities.size())
	var seasons := DeityRegistry.load_seasons()
	_assert_true(seasons.size() == 3, "Loaded all 3 Nile seasons (%d)" % seasons.size())

	var ra_copy := DeityRegistry.instantiate_deity(&"ra")
	ra_copy.attack_roll_mod = 99
	var ra_fresh := DeityRegistry.instantiate_deity(&"ra")
	_assert_true(ra_fresh.attack_roll_mod == 1, "Shared .tres deity template is never mutated")

func _test_board_topology() -> void:
	var nomes := BoardGenerator.build_board()
	var playable := BoardGenerator.get_playable_ids(nomes)
	_assert_true(playable.size() == 42, "Board has exactly 42 playable Nomes (%d)" % playable.size())
	_assert_true(nomes.size() == 48, "Board has 48 total hexes including 6 blockers (%d)" % nomes.size())

	var sym_ok := true
	for id_a in nomes:
		var a: NomeData = nomes[id_a]
		for id_b in a.neighbors:
			var b: NomeData = nomes[id_b]
			if not (id_a in b.neighbors):
				sym_ok = false
	_assert_true(sym_ok, "Hex adjacency graph is strictly symmetric")

	var visited: Dictionary = {}
	var queue: Array[StringName] = [&"memphis"]
	visited[&"memphis"] = true
	while not queue.is_empty():
		var cur: StringName = queue.pop_front()
		var node: NomeData = nomes[cur]
		for nxt in node.neighbors:
			if visited.has(nxt):
				continue
			if BoardGenerator.is_impassable(nomes[nxt]):
				continue
			visited[nxt] = true
			queue.append(nxt)
	_assert_true(visited.size() == 42, "All 42 playable Nomes form a single connected component (%d/42)" % visited.size())

func _test_akhet_inundation_lock() -> void:
	var lineup: Array[DeityData] = [
		DeityRegistry.instantiate_deity(&"ra"),
		DeityRegistry.instantiate_deity(&"osiris"),
		DeityRegistry.instantiate_deity(&"seth"),
		DeityRegistry.instantiate_deity(&"sekhmet"),
	]
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var state := MatchSimulator.create_match_state(lineup, rng)

	var memphis: NomeData = state.nomes[&"memphis"]
	var giza: NomeData = state.nomes[&"giza"]
	memphis.owner_id = 0
	memphis.troops = 10
	giza.owner_id = 1
	giza.troops = 2

	state.week = 5 # Akhet
	var akhet_check := MatchSimulator.can_attack(state, &"memphis", &"giza", 0)
	_assert_true(not akhet_check["ok"], "Akhet inundation blocks attacks from Nile-border Nomes")

	state.week = 22 # Peret
	var peret_check := MatchSimulator.can_attack(state, &"memphis", &"giza", 0)
	_assert_true(peret_check["ok"], "Peret season allows attacks from Nile-border Nomes")

func _test_fortify_and_monuments() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 404
	var lineup: Array[DeityData] = [
		DeityRegistry.instantiate_deity(&"amun"),
		DeityRegistry.instantiate_deity(&"ra"),
		DeityRegistry.instantiate_deity(&"seth"),
		DeityRegistry.instantiate_deity(&"osiris"),
	]
	var state := MatchSimulator.create_match_state(lineup, rng, [0], AIController.Difficulty.MODERATE, true)
	var memphis: NomeData = state.nomes[&"memphis"]
	var giza: NomeData = state.nomes[&"giza"]
	memphis.owner_id = 0
	memphis.troops = 8
	giza.owner_id = 0
	giza.troops = 3

	var fort := MatchSimulator.fortify_troops(state, &"memphis", &"giza", 0, 4)
	_assert_true(fort["ok"] and memphis.troops == 4 and giza.troops == 7, "Fortify moves troops between adjacent friendly Nomes")

	var second_fort := MatchSimulator.fortify_troops(state, &"giza", &"memphis", 0, 2)
	_assert_true(not second_fort["ok"], "Fortify is limited to once per turn")

	state.players[0]["treasury"] = 40
	var mon := MatchSimulator.build_monument(state, 0, &"memphis")
	_assert_true(mon["ok"] and int(state.players[0]["monuments"]) == 1, "Monumental Work builds on sacred religious site")

	var fronts := MatchSimulator.get_frontier_nomes(state, 0)
	_assert_true(not fronts.is_empty(), "get_frontier_nomes returns actionable frontier Nomes")

	state.nomes[&"tura"].owner_id = 1
	state.nomes[&"tura"].troops = 2
	var odds := MatchSimulator.estimate_attack_odds(state, &"memphis", &"tura", 0, 3)
	_assert_true(odds["ok"] and String(odds["advantage_label"]) != "", "estimate_attack_odds returns valid combat preview")

func _test_monumental_victory() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 414
	var lineup: Array[DeityData] = [
		DeityRegistry.instantiate_deity(&"amun"),
		DeityRegistry.instantiate_deity(&"ra"),
		DeityRegistry.instantiate_deity(&"seth"),
		DeityRegistry.instantiate_deity(&"osiris"),
	]
	var state := MatchSimulator.create_match_state(lineup, rng, [0], AIController.Difficulty.MODERATE, true)
	for sacred_id in [&"memphis", &"giza", &"heliopolis", &"thebes"]:
		state.nomes[sacred_id].owner_id = 0
	state.players[0]["monuments"] = MatchSimulator.MONUMENT_VICTORY_COUNT
	var v_info := MatchSimulator.get_victory_info(state)
	_assert_true(int(v_info["winner_seat"]) == 0 and String(v_info["reason"]) == "monuments", "5 Monuments + 4 Sacred Sites triggers Monumental Works victory")

func _test_story_director() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 505
	var lineup: Array[DeityData] = [
		DeityRegistry.instantiate_deity(&"ra"),
		DeityRegistry.instantiate_deity(&"isis"),
		DeityRegistry.instantiate_deity(&"horus"),
		DeityRegistry.instantiate_deity(&"bastet"),
	]
	var state := MatchSimulator.create_match_state(lineup, rng, [0], AIController.Difficulty.MODERATE, true)
	var ev := StoryDirector.evaluate_pending_event(state, [])
	_assert_true(not ev.is_empty() and ev["id"] == &"coronation", "StoryDirector triggers Coronation decree at Story Mode start")

	var gold_before: int = int(state.players[0]["treasury"])
	StoryDirector.apply_choice(state, "granaries")
	_assert_true(int(state.players[0]["treasury"]) == gold_before + 20, "StoryDirector decree choice applies treasury & granary bonus")

	state.nomes[&"memphis"].owner_id = 0
	var memphis_ev := StoryDirector.evaluate_pending_event(state, [&"coronation"])
	_assert_true(not memphis_ev.is_empty() and memphis_ev["id"] == &"memphis_apex", "StoryDirector triggers Memphis Delta decree when holding Memphis")

	state.players[0]["famines"] = 1
	var famine_ev := StoryDirector.evaluate_pending_event(state, [&"coronation", &"memphis_apex", &"punt_expedition", &"karnak_obelisks", &"nubian_gold"])
	_assert_true(not famine_ev.is_empty() and famine_ev["id"] == &"lean_shemu", "StoryDirector triggers Lean Shemu decree after first famine")

func _test_google_play_adapter_offline() -> void:
	var adapter := GooglePlayStoreAdapter.new()
	_assert_true(not adapter.is_store_available(), "GooglePlayStoreAdapter degrades cleanly to offline off-Android")
	var platform_adapter := GooglePlayStoreAdapter.create_for_current_platform()
	_assert_true(platform_adapter != null and platform_adapter.query_entitlements().is_empty(), "Store adapter factory returns valid offline-safe adapter")

func _test_determinism() -> void:
	var seasons := DeityRegistry.load_seasons()
	var results: Array[Dictionary] = []
	for _run in range(2):
		var rng := RandomNumberGenerator.new()
		rng.seed = 123456
		var lineup: Array[DeityData] = [
			DeityRegistry.instantiate_deity(&"ra"),
			DeityRegistry.instantiate_deity(&"isis"),
			DeityRegistry.instantiate_deity(&"horus"),
			DeityRegistry.instantiate_deity(&"sekhmet"),
		]
		var state := MatchSimulator.create_match_state(lineup, rng)
		var res := MatchSimulator.simulate_full_match(state, seasons, rng, 150)
		results.append(res)

	var same: bool = (
		results[0]["winner_seat"] == results[1]["winner_seat"]
		and results[0]["winner_deity_id"] == results[1]["winner_deity_id"]
		and results[0]["weeks"] == results[1]["weeks"]
		and results[0]["famines"] == results[1]["famines"]
	)
	_assert_true(same, "Identical RNG seed yields bit-identical match outcome")

func _test_storage_roundtrip() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 909
	var lineup: Array[DeityData] = [
		DeityRegistry.instantiate_deity(&"ra"),
		DeityRegistry.instantiate_deity(&"amun"),
		DeityRegistry.instantiate_deity(&"thoth"),
		DeityRegistry.instantiate_deity(&"bastet"),
	]
	var state := MatchSimulator.create_match_state(lineup, rng, [0], AIController.Difficulty.HARD, true)
	var err := StorageAdapter.save_slot(2, state)
	_assert_true(err == OK, "StorageAdapter saved TurnState to Slot 2")
	var slots := StorageAdapter.list_save_slots()
	_assert_true(slots.size() == 4 and bool(slots[2]["exists"]) and String(slots[2]["summary"]).contains("Story"), "StorageAdapter.list_save_slots reports Slot 2 metadata")
	var loaded := StorageAdapter.load_slot(2)
	_assert_true(loaded != null and loaded.rng_seed == 909 and loaded.is_story_mode and loaded.nomes.size() == 48, "StorageAdapter loaded Slot 2 TurnState with intact fields")
	StorageAdapter.delete_slot(2)

func _test_settings_adapter() -> void:
	var cfg_path := "user://test_settings_roundtrip.cfg"
	SettingsAdapter.delete_settings(cfg_path)
	var err := SettingsAdapter.save_settings({
		"dark_mode": false,
		"muted": true,
		"ai_speed": SettingsAdapter.AISpeed.FAST,
		"tutorial_seen": true,
	}, cfg_path)
	_assert_true(err == OK, "SettingsAdapter saved user preferences to ConfigFile")
	var loaded := SettingsAdapter.load_settings(cfg_path)
	_assert_true(
		not bool(loaded["dark_mode"])
		and bool(loaded["muted"])
		and int(loaded["ai_speed"]) == SettingsAdapter.AISpeed.FAST
		and bool(loaded["tutorial_seen"]),
		"SettingsAdapter reloaded all preference flags accurately"
	)
	_assert_true(SettingsAdapter.ai_step_delay(SettingsAdapter.AISpeed.INSTANT) == 0.0, "AISpeed.INSTANT returns 0.0s replay delay")
	SettingsAdapter.delete_settings(cfg_path)

func _test_bundled_fonts() -> void:
	var d_font := ThemePalette.display_font()
	var b_font := ThemePalette.body_font()
	_assert_true(d_font is FontVariation and b_font is FontVariation, "Bundled Cinzel and Inter FontVariations load cleanly")
