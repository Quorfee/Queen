# res://tests/sim_bench_12_deities.gd
extends SceneTree

## Headless 600-game balance sweep covering ALL 12 Patron Deities.
## Every deity appears in 200 matches evenly rotated across seats 0..3.

const GAMES := 600
const MAX_WEEKS := 312
const CSV_PATH := "user://sim_bench_12_deities.csv"

func _initialize() -> void:
	var deities := DeityRegistry.load_all_deities()
	var seasons := DeityRegistry.load_seasons()
	var order := DeityRegistry.DEITY_ORDER

	if deities.size() != 12:
		push_error("Expected 12 deities, found %d" % deities.size())
		quit(1)
		return

	var csv_file := FileAccess.open(CSV_PATH, FileAccess.WRITE)
	if csv_file == null:
		push_error("Failed to open CSV: %s" % CSV_PATH)
		quit(1)
		return

	csv_file.store_csv_line(PackedStringArray([
		"game_idx", "seed", "weeks", "winner_seat", "winner_deity",
		"seat_0", "seat_1", "seat_2", "seat_3", "total_famines"
	]))

	var appearances: Dictionary = {}
	var wins: Dictionary = {}
	var famines: Dictionary = {}
	for d_id in order:
		appearances[d_id] = 0
		wins[d_id] = 0
		famines[d_id] = 0

	var wins_by_seat: Array[int] = [0, 0, 0, 0]
	var draws := 0
	var total_weeks := 0
	var total_famines := 0

	var deck_rng := RandomNumberGenerator.new()
	deck_rng.seed = 20261219
	var shuffled_order: Array[StringName] = []

	for game_idx in range(GAMES):
		var pod_slot: int = game_idx % 3
		if pod_slot == 0:
			shuffled_order = order.duplicate()
			for i in range(shuffled_order.size() - 1, 0, -1):
				var j: int = deck_rng.randi_range(0, i)
				var tmp: StringName = shuffled_order[i]
				shuffled_order[i] = shuffled_order[j]
				shuffled_order[j] = tmp

		var rng := RandomNumberGenerator.new()
		rng.seed = 50000 + game_idx

		var base_offset: int = pod_slot * 4
		var picked: Array[StringName] = [
			shuffled_order[base_offset],
			shuffled_order[base_offset + 1],
			shuffled_order[base_offset + 2],
			shuffled_order[base_offset + 3],
		]

		# Rotate seat order per game_idx for fair seat balance
		var lineup: Array[DeityData] = []
		for seat in range(4):
			var d_id: StringName = picked[(seat + game_idx) % 4]
			appearances[d_id] = int(appearances[d_id]) + 1
			lineup.append((deities[d_id] as DeityData).duplicate(true))

		var state := MatchSimulator.create_match_state(lineup, rng, [], AIController.Difficulty.MODERATE, false)
		var res := MatchSimulator.simulate_full_match(state, seasons, rng, MAX_WEEKS)

		var w_seat: int = int(res["winner_seat"])
		var w_deity: StringName = res["winner_deity_id"]
		var wks: int = int(res["weeks"])
		var fams: int = int(res["famines"])
		var fams_by_d: Dictionary = res["famines_by_deity"]

		total_weeks += wks
		total_famines += fams
		if w_seat >= 0 and w_seat < 4:
			wins_by_seat[w_seat] += 1
			wins[w_deity] = int(wins[w_deity]) + 1
		else:
			draws += 1

		for d_id in fams_by_d:
			famines[d_id] = int(famines.get(d_id, 0)) + int(fams_by_d[d_id])

		csv_file.store_csv_line(PackedStringArray([
			str(game_idx), str(state.rng_seed), str(wks), str(w_seat), String(w_deity),
			String(lineup[0].id), String(lineup[1].id), String(lineup[2].id), String(lineup[3].id),
			str(fams)
		]))

	csv_file.flush()
	csv_file.close()

	print("=== Queen of the Nile — All 12 Patron Deities Balance Sweep (%d Games) ===" % GAMES)
	print("Avg Weeks: %.1f | Draws: %d (%.1f%%) | Total Famines: %d" % [
		float(total_weeks) / float(GAMES), draws, 100.0 * draws / GAMES, total_famines
	])
	print("Wins by Seat: S0=%d, S1=%d, S2=%d, S3=%d" % [
		wins_by_seat[0], wins_by_seat[1], wins_by_seat[2], wins_by_seat[3]
	])
	var balance_ok := true
	if float(draws) / float(GAMES) > 0.05:
		push_error("Balance gate failed: draw rate %.1f%% exceeds 5.0%%" % (100.0 * draws / GAMES))
		balance_ok = false
	for d_id in order:
		var app: int = maxi(1, int(appearances[d_id]))
		var w: int = int(wins[d_id])
		var f: int = int(famines[d_id])
		var pct: float = 100.0 * float(w) / float(app)
		print("  %-8s | Games: %3d | Wins: %3d (%5.1f%%) | Avg Famines/Game: %.2f" % [
			String(d_id).capitalize(), app, w, pct, float(f) / float(app)
		])
		if pct < 16.0 or pct > 35.0:
			push_error("Balance gate failed: %s win rate %.1f%% outside [16.0%%, 35.0%%]" % [String(d_id).capitalize(), pct])
			balance_ok = false
	print("CSV exported to: %s" % ProjectSettings.globalize_path(CSV_PATH))
	if not balance_ok:
		quit(1)
		return
	print("PASS: All 12 Patron Deities within healthy [16.0%%, 35.0%%] win-rate band!")
	quit(0)
