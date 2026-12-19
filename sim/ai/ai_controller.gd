# res://sim/ai/ai_controller.gd
class_name AIController
extends RefCounted

enum Difficulty { EASY, MODERATE, HARD }

static func choose_attack(state: TurnState, player_idx: int, difficulty: Difficulty, rng: RandomNumberGenerator) -> Dictionary:
	var me: Dictionary = state.players[player_idx]
	var deity: DeityData = me["deity"]
	var season: SeasonConfig.Season = _get_season(state.week)
	var best_action: Dictionary = {"type": "PASS", "score": -999.0}

	for nome_id in state.nomes:
		var src: NomeData = state.nomes[nome_id]
		if src.owner_id != player_idx or src.troops < 2:
			continue
		if season == SeasonConfig.Season.AKHET and src.is_nile_border:
			continue # Respect inundation movement lock

		for target_id in src.neighbors:
			var dst: NomeData = state.nomes[target_id]
			if dst.owner_id == player_idx or dst.terrain in [NomeData.Terrain.IMPASSABLE_DESERT, NomeData.Terrain.IMPASSABLE_SWAMP]:
				continue

			var score: float = _score_attack(state, src, dst, deity, season, difficulty, rng)
			if score > best_action["score"]:
				best_action = {
					"type": "ATTACK",
					"from": nome_id,
					"to": target_id,
					"commit": _decide_commit_troops(src, dst, difficulty),
					"score": score
				}
	return best_action

static func _score_attack(
	state: TurnState,
	src: NomeData,
	dst: NomeData,
	deity: DeityData,
	season: SeasonConfig.Season,
	difficulty: Difficulty,
	rng: RandomNumberGenerator
) -> float:
	var effective_atk: float = float(src.troops - 1) + float(deity.attack_roll_mod) * 1.2
	var effective_def: float = max(1.0, float(dst.troops))
	var odds_score: float = (effective_atk / effective_def) * 10.0

	if difficulty == Difficulty.EASY:
		return odds_score + rng.randf_range(-4.0, 4.0)

	var value_score: float = float(dst.base_fertility) * 0.2 + float(dst.religious_value) * 0.4
	if dst.border_nation_id != &"":
		value_score += 4.0
	if dst.terrain == NomeData.Terrain.OASIS:
		value_score += 3.0

	var farmer_penalty: float = 0.0
	if season != SeasonConfig.Season.AKHET and src.farmers < 40:
		farmer_penalty = -5.0

	var total: float = odds_score + value_score + farmer_penalty
	if difficulty == Difficulty.MODERATE:
		return total + rng.randf_range(-1.5, 1.5)

	var enemy_counter_risk: float = _estimate_counterattack_risk(state, src, dst)
	var choke_bonus: float = 3.5 if dst.neighbors.size() <= 3 else 0.0
	return total + choke_bonus - enemy_counter_risk

static func _decide_commit_troops(src: NomeData, dst: NomeData, difficulty: Difficulty) -> int:
	if difficulty == Difficulty.EASY:
		return src.troops - 1
	return clampi(int(ceil(float(dst.troops) * 1.6)), 1, src.troops - 1)

static func _estimate_counterattack_risk(state: TurnState, src: NomeData, dst: NomeData) -> float:
	var threat: float = 0.0
	for adj_id in src.neighbors:
		var adj: NomeData = state.nomes[adj_id]
		if adj.owner_id != src.owner_id and adj.owner_id != -1 and adj_id != dst.id:
			threat += float(adj.troops) * 0.8
	return threat

static func _get_season(week: int) -> SeasonConfig.Season:
	if week <= 17:
		return SeasonConfig.Season.AKHET
	if week <= 34:
		return SeasonConfig.Season.PERET
	return SeasonConfig.Season.SHEMU
