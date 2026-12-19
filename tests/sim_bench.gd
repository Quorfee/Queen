# res://tests/sim_bench.gd
extends SceneTree

const GAMES := 500
const MAX_WEEKS := 312
const CSV_PATH := "user://sim_bench_results.csv"

const DEITY_PATHS := {
	&"ra": "res://sim/data/deities/ra.tres",
	&"osiris": "res://sim/data/deities/osiris.tres",
	&"seth": "res://sim/data/deities/seth.tres",
	&"sekhmet": "res://sim/data/deities/sekhmet.tres",
}

var _seasons: Dictionary = {}

func _initialize() -> void:
	_seasons = DeityRegistry.load_seasons()
	var deities: Dictionary = {}
	for deity_id in DEITY_PATHS:
		var res := load(DEITY_PATHS[deity_id]) as DeityData
		if res == null:
			push_error("Failed to load deity: %s" % DEITY_PATHS[deity_id])
			quit(1)
			return
		deities[deity_id] = res

	var csv_file := FileAccess.open(CSV_PATH, FileAccess.WRITE)
	if csv_file == null:
		push_error("Failed to open CSV for writing: %s (err=%d)" % [CSV_PATH, FileAccess.get_open_error()])
		quit(1)
		return

	csv_file.store_csv_line(PackedStringArray([
		"game_idx", "seed", "weeks", "winner_seat", "winner_deity",
		"seat_0_deity", "seat_1_deity", "seat_2_deity", "seat_3_deity",
		"total_famines", "famines_ra", "famines_osiris", "famines_seth", "famines_sekhmet",
	]))

	var wins_by_deity: Dictionary = {&"ra": 0, &"osiris": 0, &"seth": 0, &"sekhmet": 0, &"draw": 0}
	var wins_by_seat: Array[int] = [0, 0, 0, 0]
	var draws := 0
	var famines_by_deity_total: Dictionary = {&"ra": 0, &"osiris": 0, &"seth": 0, &"sekhmet": 0}
	var total_weeks := 0
	var total_famines := 0

	var deity_ids: Array = deities.keys()
	for game_idx in range(GAMES):
		var rng := RandomNumberGenerator.new()
		rng.seed = 10000 + game_idx

		var lineup: Array[DeityData] = []
		for seat in range(4):
			var id: StringName = deity_ids[(seat + game_idx) % deity_ids.size()]
			lineup.append((deities[id] as DeityData).duplicate(true))

		var state := _create_match_state(lineup, rng)
		var result := _simulate_match(state, rng)

		var winner_seat: int = int(result["winner_seat"])
		var winner_id: StringName = result["winner_deity_id"]
		var game_weeks: int = int(result["weeks"])
		var game_famines: int = int(result["famines"])
		var game_famines_by_deity: Dictionary = result["famines_by_deity"]

		wins_by_deity[winner_id] = wins_by_deity.get(winner_id, 0) + 1
		if winner_seat >= 0 and winner_seat < 4:
			wins_by_seat[winner_seat] += 1
		else:
			draws += 1

		total_weeks += game_weeks
		total_famines += game_famines
		for d_id in famines_by_deity_total:
			famines_by_deity_total[d_id] += int(game_famines_by_deity.get(d_id, 0))

		csv_file.store_csv_line(PackedStringArray([
			str(game_idx), str(state.rng_seed), str(game_weeks), str(winner_seat), String(winner_id),
			String(lineup[0].id), String(lineup[1].id), String(lineup[2].id), String(lineup[3].id),
			str(game_famines),
			str(game_famines_by_deity.get(&"ra", 0)),
			str(game_famines_by_deity.get(&"osiris", 0)),
			str(game_famines_by_deity.get(&"seth", 0)),
			str(game_famines_by_deity.get(&"sekhmet", 0)),
		]))

	csv_file.flush()
	csv_file.close()

	print("=== Queen of the Nile — Headless 500-Game Balance Summary ===")
	print("Games: %d | Avg Weeks: %.1f | Draws: %d | Total Famines: %d" % [
		GAMES, float(total_weeks) / float(GAMES), draws, total_famines
	])
	print("Wins by Deity: Ra=%d (%.1f%%), Osiris=%d (%.1f%%), Seth=%d (%.1f%%), Sekhmet=%d (%.1f%%)" % [
		wins_by_deity[&"ra"], 100.0 * wins_by_deity[&"ra"] / GAMES,
		wins_by_deity[&"osiris"], 100.0 * wins_by_deity[&"osiris"] / GAMES,
		wins_by_deity[&"seth"], 100.0 * wins_by_deity[&"seth"] / GAMES,
		wins_by_deity[&"sekhmet"], 100.0 * wins_by_deity[&"sekhmet"] / GAMES,
	])
	print("Wins by Seat:  S0=%d, S1=%d, S2=%d, S3=%d" % [
		wins_by_seat[0], wins_by_seat[1], wins_by_seat[2], wins_by_seat[3]
	])
	print("Famines by Deity: Ra=%d, Osiris=%d, Seth=%d, Sekhmet=%d" % [
		famines_by_deity_total[&"ra"], famines_by_deity_total[&"osiris"],
		famines_by_deity_total[&"seth"], famines_by_deity_total[&"sekhmet"]
	])
	print("CSV exported to: %s" % ProjectSettings.globalize_path(CSV_PATH))
	quit(0)

func _create_match_state(lineup: Array[DeityData], rng: RandomNumberGenerator) -> TurnState:
	return MatchSimulator.create_match_state(lineup, rng, [], AIController.Difficulty.MODERATE, false)

func _simulate_match(state: TurnState, rng: RandomNumberGenerator) -> Dictionary:
	return MatchSimulator.simulate_full_match(state, _seasons, rng, MAX_WEEKS)
