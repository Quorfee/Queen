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
	_test_border_resources_and_raids()
	_test_safe_area_helper()
	_test_ui_scale()
	_test_nile_visual_helpers()
	_test_counter_intel_betrayal_and_revolts()
	_test_records_adapter()
	_test_sound_fx_and_haptics()
	_test_ai_personalities_and_advisor()
	_test_daily_challenge_and_streaks()
	_test_flood_presets_seals_and_music()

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

	var base_seen: Array[StringName] = [
		&"coronation", &"first_akhet", &"memphis_apex", &"punt_expedition",
		&"karnak_obelisks", &"nubian_gold", &"lean_shemu", &"two_lands_prelude",
	]
	state.players[0]["monuments"] = 2
	var bahari_ev := StoryDirector.evaluate_pending_event(state, base_seen)
	_assert_true(not bahari_ev.is_empty() and bahari_ev["id"] == &"deir_el_bahari", "StoryDirector triggers Terraces of Deir el-Bahari at 2+ Monuments")
	StoryDirector.apply_choice(state, "terraces_monument")
	_assert_true(int(state.players[0]["monuments"]) == 3, "Deir el-Bahari choice commissions +1 Monument")

	base_seen.append(&"deir_el_bahari")
	state.nomes[&"canopus"].owner_id = 0
	var cedar_ev := StoryDirector.evaluate_pending_event(state, base_seen)
	_assert_true(not cedar_ev.is_empty() and cedar_ev["id"] == &"byblos_cedar", "StoryDirector triggers Cedar Barges of Byblos when holding a Coast/Cedar Nome")

	base_seen.append(&"byblos_cedar")
	state.week = 40
	state.nomes[&"taposiris"].owner_id = 0
	var watch_ev := StoryDirector.evaluate_pending_event(state, base_seen)
	_assert_true(not watch_ev.is_empty() and watch_ev["id"] == &"frontier_watch", "StoryDirector triggers Frontier Watchfires during Shemu on unpact'd border")

	base_seen.append(&"frontier_watch")
	state.active_clues.append("Whispers along the Levant border.")
	var court_ev := StoryDirector.evaluate_pending_event(state, base_seen)
	_assert_true(not court_ev.is_empty() and court_ev["id"] == &"whispers_at_court", "StoryDirector triggers Whispers in the Vizier's Court when intel clues exist")
	state.players[0]["scouts_left"] = 0
	StoryDirector.apply_choice(state, "royal_spymaster")
	_assert_true(int(state.players[0]["scouts_left"]) >= 1, "Royal Spymaster decree refreshes counter-intel scouts")

	base_seen.append(&"whispers_at_court")
	state.nomes[&"bahariya"].owner_id = 0
	var oasis_ev := StoryDirector.evaluate_pending_event(state, base_seen)
	_assert_true(not oasis_ev.is_empty() and oasis_ev["id"] == &"oases_caravan", "StoryDirector triggers Incense Roads of the Western Oases when holding an Oasis")

	base_seen.append(&"oases_caravan")
	state.nomes[&"memphis"].unrest = 0.72
	var opet_ev := StoryDirector.evaluate_pending_event(state, base_seen)
	_assert_true(not opet_ev.is_empty() and opet_ev["id"] == &"festival_of_opet", "StoryDirector triggers Great Festival of Opet when unrest >= 65%%")
	StoryDirector.apply_choice(state, "opet_procession")
	_assert_true(state.nomes[&"memphis"].unrest <= 0.35, "Festival of Opet Golden Barque calms unrest across Egypt")

	state.players[0]["story_events_seen"] = base_seen
	var prog := StoryDirector.get_story_progress(state)
	_assert_true(int(prog["total"]) == 14 and int(prog["seen"]) == base_seen.size(), "StoryDirector.get_story_progress tracks X/14 enacted decrees")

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
		"haptics": false,
		"confirm_attack": false,
		"ai_speed": SettingsAdapter.AISpeed.FAST,
		"tutorial_seen": true,
		"tips_seen": ["flood"],
	}, cfg_path)
	_assert_true(err == OK, "SettingsAdapter saved user preferences to ConfigFile")
	var loaded := SettingsAdapter.load_settings(cfg_path)
	_assert_true(
		not bool(loaded["dark_mode"])
		and bool(loaded["muted"])
		and not bool(loaded["haptics"])
		and not bool(loaded["confirm_attack"])
		and int(loaded["ai_speed"]) == SettingsAdapter.AISpeed.FAST
		and bool(loaded["tutorial_seen"]),
		"SettingsAdapter reloaded all preference flags accurately"
	)
	_assert_true(
		(loaded["tips_seen"] as Array) == ["flood"] and (SettingsAdapter.defaults()["tips_seen"] as Array).is_empty(),
		"SettingsAdapter persists one-shot contextual tips_seen"
	)
	_assert_true(SettingsAdapter.ai_step_delay(SettingsAdapter.AISpeed.INSTANT) == 0.0, "AISpeed.INSTANT returns 0.0s replay delay")
	SettingsAdapter.delete_settings(cfg_path)

func _test_bundled_fonts() -> void:
	var d_font := ThemePalette.display_font()
	var b_font := ThemePalette.body_font()
	_assert_true(d_font is FontVariation and b_font is FontVariation, "Bundled Cinzel and Inter FontVariations load cleanly")

func _test_border_resources_and_raids() -> void:
	var seasons := DeityRegistry.load_seasons()
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var lineup: Array[DeityData] = [
		DeityRegistry.instantiate_deity(&"ra"),
		DeityRegistry.instantiate_deity(&"osiris"),
		DeityRegistry.instantiate_deity(&"isis"),
		DeityRegistry.instantiate_deity(&"anubis"),
	]
	var state := MatchSimulator.create_match_state(lineup, rng)

	# Clear all Nomes for Seat 0, then grant known resource Nomes
	for n_id in state.nomes:
		var n: NomeData = state.nomes[n_id]
		if n.owner_id == 0:
			n.owner_id = 1

	var gold_nomes: Array[NomeData] = []
	var cedar_nome: NomeData = null
	var copper_nome: NomeData = null
	var luxury_nome: NomeData = null
	var raid_nome: NomeData = null
	for n_id in state.nomes:
		var n: NomeData = state.nomes[n_id]
		if BoardGenerator.is_impassable(n):
			continue
		if n.supplied_resource == &"gold":
			gold_nomes.append(n)
		elif n.supplied_resource == &"cedar" and cedar_nome == null:
			cedar_nome = n
		elif n.supplied_resource == &"copper" and copper_nome == null:
			copper_nome = n
		elif n.supplied_resource in [&"incense", &"myrrh", &"natron", &"ivory", &"olive", &"turquoise"] and luxury_nome == null:
			luxury_nome = n
		if n.border_nation_id != &"" and n.raid_exposure > 0.0 and raid_nome == null:
			raid_nome = n

	_assert_true(
		not gold_nomes.is_empty() and cedar_nome != null and copper_nome != null and luxury_nome != null and raid_nome != null,
		"Board includes Gold, Cedar, Copper, Luxury, and Raid-exposed border Nomes"
	)

	if gold_nomes.is_empty() or cedar_nome == null or copper_nome == null or luxury_nome == null or raid_nome == null:
		return

	# Check baseline granary cost without Cedar
	var base_nome: NomeData = state.nomes[&"memphis"]
	base_nome.owner_id = 0
	state.players[0]["treasury"] = 100
	var base_imp := MatchSimulator.improve_granary(state, 0, &"memphis")
	var base_cost: int = int(base_imp["cost"])

	# Grant all 4 resource categories
	for gn in gold_nomes:
		gn.owner_id = 0
	cedar_nome.owner_id = 0
	copper_nome.owner_id = 0
	luxury_nome.owner_id = 0

	var perks := MatchSimulator.get_player_resource_perks(state, 0)
	_assert_true(int(perks["gold_bonus"]) >= 3 and int(perks["gold_bonus"]) <= 6, "Gold resource perk grants +3g/Nome capped at +6g (%d)" % int(perks["gold_bonus"]))
	_assert_true(is_equal_approx(float(perks["cedar_cost_mult"]), 0.85), "Cedar resource perk grants 0.85x build cost multiplier")
	_assert_true(int(perks["copper_levy_bonus"]) == 1, "Copper resource perk grants +1 levy bonus")
	_assert_true(float(perks["luxury_unrest_relief"]) > 0.0, "Luxury resource perk grants weekly unrest relief")

	var cedar_imp := MatchSimulator.improve_granary(state, 0, &"memphis")
	_assert_true(int(cedar_imp["cost"]) < base_cost, "Cedar discount lowers improve_granary cost (%d < %d)" % [int(cedar_imp["cost"]), base_cost])

	# Test Shemu Week 40 frontier raid firing without pact, then deterred by active pact
	raid_nome.owner_id = 0
	raid_nome.raid_exposure = 1.0
	raid_nome.troops = 5
	raid_nome.granary = 70
	var raid_fired := false
	for attempt in range(25):
		state.week = 39
		raid_nome.troops = 5
		raid_nome.granary = 70
		var trial_rng := RandomNumberGenerator.new()
		trial_rng.seed = 3000 + attempt
		var rep := MatchSimulator.advance_week(state, seasons, trial_rng)
		for r in rep.get("raids", []):
			if r["nome_id"] == raid_nome.id:
				raid_fired = true
				break
		if raid_fired:
			break
	_assert_true(raid_fired, "Unprotected border Nome triggers Shemu Week 40 frontier raid")

	# Forge an active Open Pact with raid_nome's border nation and confirm 100% raid immunity
	state.players[0]["treasury"] = 100
	var pact_res := MatchSimulator.forge_border_pact(state, 0, raid_nome.border_nation_id, false, rng)
	_assert_true(pact_res["ok"] and MatchSimulator.has_active_pact(state, 0, raid_nome.border_nation_id), "Active border pact registered for %s" % String(raid_nome.border_nation_id))

	var raided_with_pact := false
	for attempt in range(25):
		state.week = 39
		var trial_rng := RandomNumberGenerator.new()
		trial_rng.seed = 3000 + attempt
		var rep := MatchSimulator.advance_week(state, seasons, trial_rng)
		for r in rep.get("raids", []):
			if r["nome_id"] == raid_nome.id:
				raided_with_pact = true
				break
	_assert_true(not raided_with_pact, "Active border pact completely deters Shemu frontier raids on %s" % raid_nome.display_name)

func _test_safe_area_helper() -> void:
	var notched := SafeAreaHelper.compute_margins(Rect2i(0, 96, 1080, 1760), Vector2i(1080, 1920), 10)
	_assert_true(
		int(notched["top"]) == 106 and int(notched["bottom"]) == 74 and int(notched["left"]) == 10 and int(notched["right"]) == 10,
		"SafeAreaHelper computes notch top/bottom insets accurately (top=%d, bottom=%d)" % [int(notched["top"]), int(notched["bottom"])]
	)
	var scaled := SafeAreaHelper.compute_margins(Rect2i(0, 96, 1080, 1760), Vector2i(1080, 1920), 10, Vector2(540, 960))
	_assert_true(
		int(scaled["top"]) == 58 and int(scaled["bottom"]) == 42,
		"SafeAreaHelper scales display cutouts proportionally to viewport size (top=%d, bottom=%d)" % [int(scaled["top"]), int(scaled["bottom"])]
	)
	var empty := SafeAreaHelper.compute_margins(Rect2i(), Vector2i(), 12)
	_assert_true(
		int(empty["top"]) == 12 and int(empty["bottom"]) == 12 and int(empty["left"]) == 12 and int(empty["right"]) == 12,
		"SafeAreaHelper falls back to base margin when safe area is unavailable"
	)

func _test_ui_scale() -> void:
	_assert_true(
		UiScale.short_side_for(Vector2i(1080, 2400), 420, true) == 411
		and UiScale.short_side_for(Vector2i(2400, 1080), 420, true) == 411,
		"UiScale gives a 1080p Android phone the same readable scale in both orientations"
	)
	_assert_true(
		UiScale.short_side_for(Vector2i(720, 1600), 320, true) == UiScale.PHONE_MIN_SHORT
		and UiScale.short_side_for(Vector2i(1600, 2560), 320, true) == UiScale.TABLET_MAX_SHORT,
		"UiScale clamps small phones and tablets"
	)
	_assert_true(
		UiScale.short_side_for(Vector2i(540, 960), 96, false) == 540
		and UiScale.short_side_for(Vector2i(1920, 1080), 96, false) == UiScale.DESKTOP_MAX_SHORT,
		"UiScale maps desktop windows close to 1:1"
	)

func _test_nile_visual_helpers() -> void:
	var raw := PackedVector2Array([Vector2(0, 0), Vector2(40, 20), Vector2(80, 0)])
	var smoothed := BoardView.smooth_polyline(raw, 2)
	_assert_true(
		smoothed.size() > raw.size() and smoothed[0] == raw[0] and smoothed[smoothed.size() - 1] == raw[raw.size() - 1],
		"BoardView.smooth_polyline subdivides river curve while preserving endpoints (%d pts)" % smoothed.size()
	)
	var r1: float = SeasonTimelineBar.week_progress_ratio(1)
	var r52: float = SeasonTimelineBar.week_progress_ratio(52)
	_assert_true(r1 > 0.0 and r1 < r52 and r52 < 1.0, "SeasonTimelineBar.week_progress_ratio spans (0, 1) monotonically")
	_assert_true(SeasonTimelineBar.describe_next_milestone(5).contains("Peret in 13w"), "SeasonTimelineBar milestone for Akhet Wk 5 counts down to Peret")
	_assert_true(SeasonTimelineBar.describe_next_milestone(20).contains("Shemu in 15w"), "SeasonTimelineBar milestone for Peret Wk 20 counts down to Shemu")
	_assert_true(SeasonTimelineBar.describe_next_milestone(36).contains("Raid check Wk 40"), "SeasonTimelineBar milestone for Shemu Wk 36 warns of Wk 40 Raid check")
	_assert_true(SeasonTimelineBar.describe_next_milestone(42).contains("Famine check Wk 44"), "SeasonTimelineBar milestone for Shemu Wk 42 warns of Wk 44 Famine check")

func _test_counter_intel_betrayal_and_revolts() -> void:
	var seasons := DeityRegistry.load_seasons()
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var lineup: Array[DeityData] = [
		DeityRegistry.instantiate_deity(&"ra"),
		DeityRegistry.instantiate_deity(&"maat"),
		DeityRegistry.instantiate_deity(&"seth"),
		DeityRegistry.instantiate_deity(&"hathor"),
	]
	var state := MatchSimulator.create_match_state(lineup, rng)

	# 1. Rival (Seth, Seat 2) forges a Stealth Pact; Ma'at (Seat 1) scouts and unmasks it
	state.players[2]["treasury"] = 50
	var sp := MatchSimulator.forge_border_pact(state, 2, &"levant", true, rng)
	_assert_true(sp["ok"] and MatchSimulator.has_active_pact(state, 2, &"levant"), "Seth forged covert Stealth Pact with Levant")

	state.nomes[&"avaris"].owner_id = 2
	state.nomes[&"avaris"].unrest = 0.0
	var unmasked := false
	for attempt in range(15):
		state.players[1]["treasury"] = 30
		state.players[1]["scouts_left"] = 1
		var trial_rng := RandomNumberGenerator.new()
		trial_rng.seed = 6000 + attempt
		var sc := MatchSimulator.scout_rival_pacts(state, 1, trial_rng)
		if sc["ok"] and int(sc.get("exposed_count", 0)) > 0:
			unmasked = true
			break
	_assert_true(unmasked and not MatchSimulator.has_active_pact(state, 2, &"levant"), "Ma'at royal scouts unmasked Seth's covert Levant pact")
	_assert_true(state.nomes[&"avaris"].unrest >= 0.35, "Ma'at counter-intel exposure inflicts heavy Judgment unrest on rival frontier (%.2f)" % state.nomes[&"avaris"].unrest)

	# 2. Seat 0 (Ra) forges then breaks an Open Pact while Ma'at is alive -> Ma'at condemns betrayal
	state.players[0]["treasury"] = 40
	state.nomes[&"taposiris"].owner_id = 0
	state.nomes[&"taposiris"].unrest = 0.0
	var op := MatchSimulator.forge_border_pact(state, 0, &"libya", false, rng)
	_assert_true(op["ok"], "Seat 0 forged Open Trade Pact with Libya")
	var maat_gold_before: int = int(state.players[1]["treasury"])
	var brk := MatchSimulator.break_border_pact(state, 0, &"libya")
	_assert_true(
		brk["ok"] and bool(brk["maat_condemned"]) and not MatchSimulator.has_active_pact(state, 0, &"libya"),
		"Breaking Open Pact while Ma'at is active triggers Ma'at betrayal condemnation"
	)
	_assert_true(
		int(state.players[1]["treasury"]) == maat_gold_before + 5 and state.nomes[&"taposiris"].unrest >= 0.30,
		"Ma'at receives +5g diplomatic favor and oathbreaker border suffers heavy unrest"
	)

	# 3. High-unrest rebellion triggers at >= 85% unrest and vents unrest after crackdown
	var revolt_nome: NomeData = state.nomes[&"memphis"]
	revolt_nome.owner_id = 0
	revolt_nome.troops = 5
	revolt_nome.unrest = 0.96
	state.players[0]["treasury"] = 20
	var revolted := false
	for attempt in range(25):
		state.week = 22
		revolt_nome.unrest = 0.96
		revolt_nome.troops = 5
		state.players[0]["treasury"] = 20
		var trial_rng := RandomNumberGenerator.new()
		trial_rng.seed = 7000 + attempt
		var rep := MatchSimulator.advance_week(state, seasons, trial_rng)
		for rv in rep.get("revolts", []):
			if rv["nome_id"] == &"memphis":
				revolted = true
				break
		if revolted:
			break
	_assert_true(revolted and revolt_nome.unrest < 0.70, "High-unrest Nome (>=85%%) triggers revolt and vents unrest afterward (%.2f)" % revolt_nome.unrest)

func _test_records_adapter() -> void:
	var rec_path := "user://test_hall_records.json"
	RecordsAdapter.delete_records(rec_path)

	var rng := RandomNumberGenerator.new()
	rng.seed = 8888
	var lineup: Array[DeityData] = [
		DeityRegistry.instantiate_deity(&"ra"),
		DeityRegistry.instantiate_deity(&"isis"),
		DeityRegistry.instantiate_deity(&"horus"),
		DeityRegistry.instantiate_deity(&"maat"),
	]
	var state := MatchSimulator.create_match_state(lineup, rng, [0], AIController.Difficulty.MODERATE, true)
	state.year = 1
	state.week = 40
	state.players[0]["monuments"] = 5

	var rec1 := RecordsAdapter.record_match_outcome(state, 0, "monuments", rec_path)
	_assert_true(
		int(rec1["matches_played"]) == 1 and int(rec1["human_wins"]) == 1 and int(rec1["fastest_win_weeks"]) == 40 and int(rec1["total_monuments"]) == 5,
		"RecordsAdapter records human Monumental Works victory accurately"
	)

	state.year = 1
	state.week = 26
	state.players[0]["monuments"] = 2
	var rec2 := RecordsAdapter.record_match_outcome(state, 1, "hegemony", rec_path)
	_assert_true(
		int(rec2["matches_played"]) == 2 and int(rec2["ai_wins"]) == 1 and int(rec2["fastest_win_weeks"]) == 40 and int(rec2["total_monuments"]) == 7,
		"RecordsAdapter tracks AI defeat without overwriting human fastest_win_weeks"
	)

	var reloaded := RecordsAdapter.load_records(rec_path)
	var summary := RecordsAdapter.format_hall_summary(reloaded)
	_assert_true(
		summary.contains("Pantheon Crowned: 1 / 12") and summary.contains("★ Ra: 1") and summary.contains("Seed 8888"),
		"RecordsAdapter.format_hall_summary renders pantheon honors and recent reign seed"
	)
	RecordsAdapter.delete_records(rec_path)

func _test_sound_fx_and_haptics() -> void:
	var all_ok := true
	for ev in [&"deploy", &"clash", &"capture", &"monument", &"decree", &"raid", &"revolt", &"famine", &"victory"]:
		var prof := SoundFX.haptic_profile(ev)
		if int(prof["duration_ms"]) <= 0 or float(prof["amplitude"]) <= 0.0:
			all_ok = false
	_assert_true(all_ok, "SoundFX.haptic_profile provides calibrated tactile durations for all 9 game events")
	_assert_true(
		int(SoundFX.haptic_profile(&"victory")["duration_ms"]) > int(SoundFX.haptic_profile(&"deploy")["duration_ms"]),
		"Victory haptic duration exceeds light deploy tap"
	)
	var harp := SoundFX._synth_harp([293.66, 392.0, 440.0, 587.33], 0.08, 0.32)
	var raid := SoundFX._synth_raid_alarm()
	_assert_true(
		harp != null and harp.data.size() > 4000 and raid != null and raid.data.size() > 4000,
		"Procedural Egyptian harp and raid alarm WAV synthesizers generate valid 16-bit audio buffers"
	)

func _test_ai_personalities_and_advisor() -> void:
	var unique_titles: Dictionary = {}
	for d_id in DeityRegistry.DEITY_ORDER:
		var prof := AIController.get_deity_personality(d_id)
		unique_titles[String(prof["title"])] = true
	_assert_true(unique_titles.size() == 12, "All 12 Patron Deities have distinct AI personality archetypes (%d/12)" % unique_titles.size())
	_assert_true(float(AIController.get_deity_personality(&"maat")["stealth_pref"]) == 0.0, "Ma'at AI never uses Stealth Pacts")
	_assert_true(float(AIController.get_deity_personality(&"amun")["monument_chance"]) >= 0.5, "Amun AI prioritizes Monumental Works")
	_assert_true(float(AIController.get_deity_personality(&"sekhmet")["aggression"]) >= 2.0, "Sekhmet AI exhibits high offensive aggression")

	var rng := RandomNumberGenerator.new()
	rng.seed = 9001
	var lineup: Array[DeityData] = [
		DeityRegistry.instantiate_deity(&"ra"),
		DeityRegistry.instantiate_deity(&"amun"),
		DeityRegistry.instantiate_deity(&"maat"),
		DeityRegistry.instantiate_deity(&"seth"),
	]
	var state := MatchSimulator.create_match_state(lineup, rng, [0], AIController.Difficulty.MODERATE, true)

	# 1. Recommends DEPLOY when levies are unspent
	state.players[0]["reinforcements"] = 4
	var rec_deploy := AIController.recommend_player_action(state, 0)
	_assert_true(String(rec_deploy["type"]) == "DEPLOY" and rec_deploy.has("nome"), "Royal Advisor prioritizes DEPLOY when levies are unspent")

	# 2. Recommends GRANARY when a Nome faces imminent revolt
	state.players[0]["reinforcements"] = 0
	state.players[0]["treasury"] = 40
	var first_owned := MatchSimulator.get_owned_nomes(state, 0)[0]
	first_owned.unrest = 0.84
	var rec_gran := AIController.recommend_player_action(state, 0)
	_assert_true(String(rec_gran["type"]) == "GRANARY" and rec_gran["nome"] == first_owned.id, "Royal Advisor recommends GRANARY to avert imminent revolt")

	# 3. Recommends MONUMENT when holding 3+ Sacred Sites with gold
	first_owned.unrest = 0.0
	for s_id in [&"memphis", &"giza", &"heliopolis"]:
		state.nomes[s_id].owner_id = 0
		state.nomes[s_id].unrest = 0.0
		state.nomes[s_id].granary = 80
	state.players[0]["treasury"] = 50
	var rec_mon := AIController.recommend_player_action(state, 0)
	_assert_true(String(rec_mon["type"]) == "MONUMENT", "Royal Advisor recommends MONUMENT when holding 3+ Sacred Sites with gold")

	# 4. Recommends ATTACK when holding a dominant frontier army and low gold
	state.players[0]["treasury"] = 5
	state.nomes[&"memphis"].troops = 12
	state.nomes[&"tura"].owner_id = 1
	state.nomes[&"tura"].troops = 2
	var rec_atk := AIController.recommend_player_action(state, 0)
	_assert_true(String(rec_atk["type"]) == "ATTACK" and rec_atk.has("from") and rec_atk.has("to"), "Royal Advisor recommends favorable ATTACK when troops dominate frontier")

func _test_daily_challenge_and_streaks() -> void:
	_assert_true(DailyChallenge.days_from_civil(1970, 1, 1) == 0, "DailyChallenge.days_from_civil epoch 1970-01-01 == 0")
	_assert_true(DailyChallenge.weekday_from_day_index(0) == 4, "1970-01-01 computes as Thursday (4)")

	var mon := DailyChallenge.get_challenge_for_date({"year": 2026, "month": 12, "day": 21})
	var mon_repeat := DailyChallenge.get_challenge_for_date({"year": 2026, "month": 12, "day": 21})
	var sun := DailyChallenge.get_challenge_for_date({"year": 2026, "month": 12, "day": 20})
	_assert_true(
		int(mon["seed"]) == int(mon_repeat["seed"]) and mon["deity_id"] == mon_repeat["deity_id"],
		"DailyChallenge generates bit-identical seed and featured deity for same date"
	)
	_assert_true(
		not bool(mon["is_weekend"]) and mon["difficulty"] == AIController.Difficulty.MODERATE,
		"Weekday Daily Challenge uses Moderate difficulty"
	)
	_assert_true(
		bool(sun["is_weekend"]) and sun["difficulty"] == AIController.Difficulty.HARD,
		"Weekend Daily Challenge escalates to Hard Trial"
	)

	var seen_deities: Dictionary = {}
	for d in range(1, 13):
		var c := DailyChallenge.get_challenge_for_date({"year": 2026, "month": 12, "day": d})
		seen_deities[c["deity_id"]] = true
	_assert_true(seen_deities.size() == 12, "12 consecutive Daily Challenges rotate cleanly through all 12 Patron Deities")

	var st := DailyChallenge.compute_streaks(
		["2026-12-16", "2026-12-17", "2026-12-19", "2026-12-20", "2026-12-21"],
		"2026-12-21"
	)
	_assert_true(
		int(st["current_streak"]) == 3 and int(st["best_streak"]) == 3 and int(st["total_clears"]) == 5,
		"DailyChallenge.compute_streaks tracks consecutive runs and gap resets accurately"
	)

	var rec_path := "user://test_daily_records.json"
	RecordsAdapter.delete_records(rec_path)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(mon["seed"])
	var lineup: Array[DeityData] = [
		DeityRegistry.instantiate_deity(mon["deity_id"]),
		DeityRegistry.instantiate_deity(&"seth"),
		DeityRegistry.instantiate_deity(&"horus"),
		DeityRegistry.instantiate_deity(&"osiris"),
	]
	var state := MatchSimulator.create_match_state(lineup, rng, [0], AIController.Difficulty.MODERATE, true)
	RecordsAdapter.record_match_outcome(state, 0, "hegemony", rec_path, "2026-12-20")
	RecordsAdapter.record_match_outcome(state, 0, "monuments", rec_path, "2026-12-21")
	_assert_true(
		RecordsAdapter.has_completed_daily("2026-12-21", rec_path),
		"RecordsAdapter persists Daily Royal Challenge completion dates"
	)
	var summary := RecordsAdapter.format_hall_summary(RecordsAdapter.load_records(rec_path), "2026-12-21")
	_assert_true(
		summary.contains("Daily Royal Challenges: 2 Cleared") and summary.contains("Streak: 2 (Best 2)"),
		"Hall of Pharaohs displays Daily Royal Challenge clears and consecutive streak"
	)
	RecordsAdapter.delete_records(rec_path)

func _test_flood_presets_seals_and_music() -> void:
	var seasons := DeityRegistry.load_seasons()
	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	var lineup: Array[DeityData] = [
		DeityRegistry.instantiate_deity(&"ra"),
		DeityRegistry.instantiate_deity(&"horus"),
		DeityRegistry.instantiate_deity(&"seth"),
		DeityRegistry.instantiate_deity(&"isis"),
	]

	# 1. Blitz preset lowers victory thresholds to 18 Nomes / 4 Monuments + 3 Sacred Sites
	var blitz := MatchSimulator.create_match_state(lineup, rng, [0], AIController.Difficulty.MODERATE, true, MatchSimulator.SkirmishPreset.BLITZ)
	var b_targets := MatchSimulator.get_victory_targets(blitz)
	_assert_true(
		int(b_targets["nomes"]) == 18 and int(b_targets["monuments"]) == 4 and int(blitz.players[0]["treasury"]) == 32,
		"Blitz skirmish preset configures 18-Nome / 4-Monument victory targets and 32g treasury"
	)

	# 2. Shattered Kingdom preset assigns all 42 playable Nomes from Turn 1
	var shat := MatchSimulator.create_match_state(lineup, rng, [0], AIController.Difficulty.MODERATE, false, MatchSimulator.SkirmishPreset.SHATTERED)
	var owned_total := 0
	for seat in range(4):
		owned_total += MatchSimulator.get_owned_nomes(shat, seat).size()
	var seat_nomes: Array[int] = []
	for seat in range(4):
		seat_nomes.append(MatchSimulator.get_owned_nomes(shat, seat).size())
	_assert_true(seat_nomes == [10, 10, 11, 11], "Shattered leftover Nomes go to the last seats (%s)" % str(seat_nomes))
	var caps_ok := true
	for p in shat.players:
		caps_ok = caps_ok and (p["deity"] as DeityData).defend_roll_mod <= MatchSimulator.SHATTERED_MAX_DEFEND_MOD
	var bastet := DeityRegistry.instantiate_deity(&"bastet")
	var bastet_lineup: Array[DeityData] = [bastet]
	var shat_b := MatchSimulator.create_match_state(bastet_lineup, rng, [], AIController.Difficulty.MODERATE, false, MatchSimulator.SkirmishPreset.SHATTERED)
	_assert_true(
		caps_ok and (shat_b.players[0]["deity"] as DeityData).defend_roll_mod == 1 and bastet.defend_roll_mod == 3,
		"Shattered caps Defend bonuses at +1 without mutating the deity template"
	)

	# Turn-order garrison applies to skirmish/hotseat only
	var garrison_ok := true
	for story in [false, true]:
		var g_state := MatchSimulator.create_match_state(lineup, rng, [0], AIController.Difficulty.MODERATE, story)
		for seat in range(4):
			var total := 0
			for n in MatchSimulator.get_owned_nomes(g_state, seat):
				total += n.troops
			var bonus: int = 0 if story else MatchSimulator.TURN_ORDER_GARRISON[seat]
			garrison_ok = garrison_ok and total == 14 + bonus
	_assert_true(garrison_ok, "Later seats open with +2/+3/+4 capital troops in skirmish, none in solo")

	_assert_true(owned_total == 42, "Shattered Kingdom preset distributes all 42 playable Nomes at match start (%d)" % owned_total)

	# 3. Annual NileFlood variance rolls on Akhet Week 1 and modulates Nile silt gain
	var s_high := MatchSimulator.create_match_state(lineup, rng, [0], AIController.Difficulty.MODERATE, true)
	s_high.week = 52
	var rep_y2 := MatchSimulator.advance_week(s_high, seasons, rng)
	_assert_true(
		bool(rep_y2.get("nile_flood_changed", false)) and s_high.year == 2 and s_high.week == 1,
		"Advancing past Week 52 rolls annual Nile Flood omen at Akhet Week 1"
	)
	MatchSimulator.set_nile_flood(s_high, MatchSimulator.NileFlood.HIGH)
	var nile_nome: NomeData = s_high.nomes[&"memphis"]
	nile_nome.owner_id = 0
	nile_nome.granary = 40
	s_high.week = 4
	MatchSimulator.advance_week(s_high, seasons, rng)
	var high_grain: int = nile_nome.granary

	MatchSimulator.set_nile_flood(s_high, MatchSimulator.NileFlood.LOW)
	nile_nome.granary = 40
	s_high.week = 4
	MatchSimulator.advance_week(s_high, seasons, rng)
	var low_grain: int = nile_nome.granary
	_assert_true(high_grain > low_grain, "High Flood deposits strictly more Akhet silt grain than Low Nile (%d > %d)" % [high_grain, low_grain])

	# 4. Royal Seals offline achievements unlock & render in Hall of Pharaohs
	var seal_path := "user://test_seals_records.json"
	RecordsAdapter.delete_records(seal_path)
	var u_res := RecordsAdapter.unlock_seal("shadow_catcher", seal_path)
	var u_dup := RecordsAdapter.unlock_seal("shadow_catcher", seal_path)
	_assert_true(bool(u_res["newly_unlocked"]) and not bool(u_dup["newly_unlocked"]), "RecordsAdapter.unlock_seal unlocks once and prevents duplicates")
	blitz.year = 1
	blitz.week = 12
	blitz.players[0]["famines"] = 0
	var out := RecordsAdapter.record_match_outcome(blitz, 0, "monuments", seal_path, "2026-12-21")
	var unlocked_now: Array = out.get("newly_unlocked_seals", [])
	_assert_true(
		unlocked_now.size() >= 4,
		"Victory auto-evaluates Royal Seals (Unifier, Architect, Blitz, Granary Sovereign, Daily Champion: %d unlocked)" % unlocked_now.size()
	)
	var hall_txt := RecordsAdapter.format_hall_summary(RecordsAdapter.load_records(seal_path), "2026-12-21")
	_assert_true(hall_txt.contains("ROYAL SEALS") and hall_txt.contains("★ Eye of Ma'at"), "Hall of Pharaohs displays Royal Seals section")
	RecordsAdapter.delete_records(seal_path)

	# 5. Procedural ambient Egyptian harp loop synthesizes seamless looping 16-bit WAV
	var amb := SoundFX._synth_ambient_nile_loop()
	_assert_true(
		amb != null and amb.loop_mode == AudioStreamWAV.LOOP_FORWARD and amb.data.size() > 200000,
		"SoundFX._synth_ambient_nile_loop generates valid seamless looping Egyptian harp WAV"
	)
