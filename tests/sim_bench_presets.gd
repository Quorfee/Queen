# res://tests/sim_bench_presets.gd
extends SceneTree

## Headless balance sweep across every Skirmish preset (Standard / Blitz / Shattered).
## Each preset runs GAMES_PER_PRESET 4-deity matches drawn from all 12 deities, and also
## reports win rates, seat bias, game length and famines. Draw rate is a hard gate; deity win-rate
## outliers are warnings (informational) until presets are tuned.
## Usage: godot --headless --path . --script res://tests/sim_bench_presets.gd [-- --games=300]

const DEFAULT_GAMES := 300
const MAX_WEEKS := 312
const MIN_WIN_PCT := 12.0
const MAX_WIN_PCT := 40.0
const MAX_DRAW_PCT := 8.0

func _initialize() -> void:
	var games: int = DEFAULT_GAMES
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--games="):
			games = maxi(24, int(a.get_slice("=", 1)))

	var deities := DeityRegistry.load_all_deities()
	var seasons := DeityRegistry.load_seasons()
	var order := DeityRegistry.DEITY_ORDER
	if deities.size() != 12:
		push_error("Expected 12 deities, found %d" % deities.size())
		quit(1)
		return

	var presets := [
		MatchSimulator.SkirmishPreset.STANDARD,
		MatchSimulator.SkirmishPreset.BLITZ,
		MatchSimulator.SkirmishPreset.SHATTERED,
	]
	var ok := true
	for preset in presets:
		ok = _run_preset(preset, games, deities, seasons, order) and ok

	if not ok:
		quit(1)
		return
	print("PASS: All skirmish presets within healthy balance bands.")
	quit(0)

func _run_preset(preset: int, games: int, deities: Dictionary, seasons: Dictionary, order: Array) -> bool:
	var appearances: Dictionary = {}
	var wins: Dictionary = {}
	for d_id in order:
		appearances[d_id] = 0
		wins[d_id] = 0
	var wins_by_seat: Array[int] = [0, 0, 0, 0]
	var draws := 0
	var total_weeks := 0
	var total_famines := 0
	var max_year := 1
	var deck_rng := RandomNumberGenerator.new()
	deck_rng.seed = 20261221 + preset
	var shuffled: Array[StringName] = []

	for g in range(games):
		var slot: int = g % 3
		if slot == 0:
			shuffled = order.duplicate()
			for i in range(shuffled.size() - 1, 0, -1):
				var j: int = deck_rng.randi_range(0, i)
				var tmp: StringName = shuffled[i]
				shuffled[i] = shuffled[j]
				shuffled[j] = tmp
		var rng := RandomNumberGenerator.new()
		rng.seed = 90000 + preset * 100000 + g
		var lineup: Array[DeityData] = []
		for seat in range(4):
			var d_id: StringName = shuffled[slot * 4 + (seat + g) % 4]
			appearances[d_id] = int(appearances[d_id]) + 1
			lineup.append((deities[d_id] as DeityData).duplicate(true))
		var state := MatchSimulator.create_match_state(lineup, rng, [], AIController.Difficulty.MODERATE, false, preset)
		var res := MatchSimulator.simulate_full_match(state, seasons, rng, MAX_WEEKS)
		var w_seat: int = int(res["winner_seat"])
		total_weeks += int(res["weeks"])
		total_famines += int(res["famines"])
		max_year = maxi(max_year, state.year)
		if w_seat >= 0 and w_seat < 4:
			wins_by_seat[w_seat] += 1
			var w_deity: StringName = res["winner_deity_id"]
			wins[w_deity] = int(wins[w_deity]) + 1
		else:
			draws += 1

	var label := MatchSimulator.skirmish_preset_label(preset)
	print("=== Preset: %s (%d games) ===" % [label, games])
	print("Avg Weeks: %.1f | Draws: %d (%.1f%%) | Famines/Game: %.2f | Longest: Year %d" % [
		float(total_weeks) / games, draws, 100.0 * draws / games, float(total_famines) / games, max_year
	])
	print("Wins by Seat: S0=%d S1=%d S2=%d S3=%d" % [wins_by_seat[0], wins_by_seat[1], wins_by_seat[2], wins_by_seat[3]])
	var ok := true
	if 100.0 * draws / games > MAX_DRAW_PCT:
		push_error("[%s] draw rate %.1f%% exceeds %.1f%%" % [label, 100.0 * draws / games, MAX_DRAW_PCT])
		ok = false
	for d_id in order:
		var app: int = maxi(1, int(appearances[d_id]))
		var pct: float = 100.0 * float(wins[d_id]) / float(app)
		print("  %-8s | Games: %3d | Wins: %3d (%5.1f%%)" % [String(d_id).capitalize(), app, int(wins[d_id]), pct])
		if pct < MIN_WIN_PCT or pct > MAX_WIN_PCT:
			push_warning("[%s] %s win rate %.1f%% outside [%.1f%%, %.1f%%]" % [label, String(d_id).capitalize(), pct, MIN_WIN_PCT, MAX_WIN_PCT])
	return ok
