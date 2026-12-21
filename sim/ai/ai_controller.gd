# res://sim/ai/ai_controller.gd
class_name AIController
extends RefCounted

## Tactical AI decision engine with 12 distinct Patron Deity strategic personalities
## and a deterministic Royal Advisor recommendation engine for human players.

enum Difficulty { EASY, MODERATE, HARD }

static func get_deity_personality(deity_id: StringName) -> Dictionary:
	var base := {
		"title": "Balanced Sovereign",
		"aggression": 0.0,
		"sacred_bias": 1.0,
		"fertility_bias": 0.5,
		"border_bias": 1.0,
		"oasis_bias": 0.5,
		"resource_bias": 1.0,
		"weak_target_bias": 0.5,
		"granary_threshold": 30,
		"monument_chance": 0.25,
		"pact_chance": 0.25,
		"stealth_pref": 0.25,
		"scout_chance": 0.22,
	}
	match deity_id:
		&"ra":
			base["title"] = "Solar Sovereign"
			base["aggression"] = 0.5
			base["sacred_bias"] = 1.6
		&"amun":
			base["title"] = "Temple Builder"
			base["sacred_bias"] = 3.5
			base["monument_chance"] = 0.55
			base["stealth_pref"] = 0.20
		&"osiris":
			base["title"] = "Lord of the Harvest"
			base["aggression"] = -0.35
			base["fertility_bias"] = 2.6
			base["granary_threshold"] = 36
			base["stealth_pref"] = 0.10
		&"isis":
			base["title"] = "Valley Protector"
			base["aggression"] = -0.1
			base["sacred_bias"] = 2.0
			base["granary_threshold"] = 34
			base["monument_chance"] = 0.35
			base["stealth_pref"] = 0.15
			base["scout_chance"] = 0.26
		&"horus":
			base["title"] = "Falcon Strategist"
			base["aggression"] = 0.9
			base["border_bias"] = 2.0
			base["monument_chance"] = 0.20
			base["stealth_pref"] = 0.20
			base["scout_chance"] = 0.30
		&"anubis":
			base["title"] = "Shadow Warden"
			base["aggression"] = 0.7
			base["weak_target_bias"] = 2.2
			base["monument_chance"] = 0.20
			base["stealth_pref"] = 0.60
			base["scout_chance"] = 0.25
		&"seth":
			base["title"] = "Storm Raider"
			base["aggression"] = 2.0
			base["oasis_bias"] = 3.2
			base["monument_chance"] = 0.10
			base["stealth_pref"] = 0.70
			base["scout_chance"] = 0.14
		&"thoth":
			base["title"] = "Master Scribe"
			base["sacred_bias"] = 2.2
			base["resource_bias"] = 2.6
			base["monument_chance"] = 0.42
			base["scout_chance"] = 0.55
		&"hathor":
			base["title"] = "Joyous Diplomat"
			base["aggression"] = -0.5
			base["resource_bias"] = 2.4
			base["pact_chance"] = 0.42
			base["stealth_pref"] = 0.05
			base["monument_chance"] = 0.35
		&"maat":
			base["title"] = "Keeper of Truth"
			base["sacred_bias"] = 2.0
			base["pact_chance"] = 0.40
			base["stealth_pref"] = 0.0
			base["monument_chance"] = 0.40
			base["scout_chance"] = 0.65
		&"sekhmet":
			base["title"] = "Lioness of War"
			base["aggression"] = 2.2
			base["weak_target_bias"] = 1.8
			base["monument_chance"] = 0.10
			base["stealth_pref"] = 0.35
			base["scout_chance"] = 0.14
		&"bastet":
			base["title"] = "Hearth Guardian"
			base["aggression"] = -0.25
			base["border_bias"] = 2.2
			base["granary_threshold"] = 34
			base["monument_chance"] = 0.30
			base["stealth_pref"] = 0.10
			base["scout_chance"] = 0.26
	return base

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

static func recommend_player_action(state: TurnState, player_idx: int) -> Dictionary:
	if state == null or player_idx < 0 or player_idx >= state.players.size():
		return {"type": "END_TURN", "message": "No active match."}

	var player: Dictionary = state.players[player_idx]
	var deity: DeityData = player["deity"]
	var owned: Array[NomeData] = MatchSimulator.get_owned_nomes(state, player_idx)
	if owned.is_empty():
		return {"type": "END_TURN", "message": "No Nomes remain under your banner."}

	var treasury: int = int(player.get("treasury", 0))
	var pool: int = int(player.get("reinforcements", 0))
	var season: SeasonConfig.Season = _get_season(state.week)
	var perks := MatchSimulator.get_player_resource_perks(state, player_idx)

	# 1. Deploy unspent levies to the strongest / most pressured frontier Nome
	if pool > 0:
		var fronts: Array[StringName] = MatchSimulator.get_frontier_nomes(state, player_idx)
		var pick_id: StringName = owned[0].id
		var best_priority: float = -999.0
		var candidates: Array[NomeData] = []
		if not fronts.is_empty():
			for f_id in fronts:
				candidates.append(state.nomes[f_id])
		else:
			candidates = owned
		for n in candidates:
			var pri: float = float(n.troops) * 0.5 + (3.0 if n.is_religious_site else 0.0) + (2.0 if n.border_nation_id != &"" else 0.0)
			for adj_id in n.neighbors:
				var adj: NomeData = state.nomes[adj_id]
				if adj.owner_id != player_idx and not BoardGenerator.is_impassable(adj):
					pri += float(adj.troops) * 0.6
			if pri > best_priority:
				best_priority = pri
				pick_id = n.id
		return {
			"type": "DEPLOY",
			"nome": pick_id,
			"message": "Deploy +%d levies to %s to reinforce your frontier." % [pool, state.nomes[pick_id].display_name],
		}

	# 2. Urgent revolt or famine prevention via Granary expansion
	var granary_cost: int = maxi(5, int(round(12.0 * deity.improvement_cost_mult * float(perks["cedar_cost_mult"]))))
	if treasury >= granary_cost:
		var worst_nome: NomeData = null
		var worst_score: float = 0.0
		var worst_reason := "famine risk"
		for n in owned:
			if n.unrest >= 0.78:
				var s: float = n.unrest * 100.0 + 40.0
				if s > worst_score:
					worst_score = s
					worst_nome = n
					worst_reason = "revolt (%d%% unrest)" % int(round(n.unrest * 100.0))
			elif (season == SeasonConfig.Season.SHEMU or state.week >= 30) and (n.granary <= 20 or n.farmers < 42):
				var s: float = float(50 - n.granary) + float(n.base_fertility)
				if s > worst_score:
					worst_score = s
					worst_nome = n
					worst_reason = "Shemu famine (G%d, F%d)" % [n.granary, n.farmers]
		if worst_nome != null:
			return {
				"type": "GRANARY",
				"nome": worst_nome.id,
				"message": "Expand Granary in %s (%dg) to avert %s." % [worst_nome.display_name, granary_cost, worst_reason],
			}

	# 3. Monumental Works race when holding 3+ Sacred Sites or already building Monuments
	var sacred_count: int = MatchSimulator.count_owned_sacred_sites(state, player_idx)
	var monuments: int = int(player.get("monuments", 0))
	var mon_cost: int = maxi(12, int(round(24.0 * deity.improvement_cost_mult * float(perks["cedar_cost_mult"]))))
	if treasury >= mon_cost and (sacred_count >= 3 or monuments >= 2):
		for n in owned:
			if n.is_religious_site:
				return {
					"type": "MONUMENT",
					"nome": n.id,
					"message": "Raise a Monument at %s (%dg) — advances to %d/5 Monumental Works." % [n.display_name, mon_cost, monuments + 1],
				}

	# 4. Best tactical attack using deterministic HARD evaluation
	var det_rng := RandomNumberGenerator.new()
	det_rng.seed = 101
	var atk := choose_attack(state, player_idx, Difficulty.HARD, det_rng)
	if atk.get("type", "PASS") == "ATTACK" and float(atk.get("score", -999.0)) >= 13.0:
		var from_id: StringName = atk["from"]
		var to_id: StringName = atk["to"]
		var odds := MatchSimulator.estimate_attack_odds(state, from_id, to_id, player_idx, int(atk["commit"]))
		var lbl: String = String(odds.get("advantage_label", "Favorable"))
		return {
			"type": "ATTACK",
			"from": from_id,
			"to": to_id,
			"message": "Strike %s from %s (%s odds)." % [state.nomes[to_id].display_name, state.nomes[from_id].display_name, lbl],
		}

	# 5. Border Pact deterrence before/during dry Shemu
	if treasury >= 10 and state.week >= 30:
		for n in owned:
			if n.border_nation_id != &"" and n.raid_exposure >= 0.15 and not MatchSimulator.has_active_pact(state, player_idx, n.border_nation_id):
				return {
					"type": "PACT",
					"nome": n.id,
					"message": "Forge a Border Pact at %s (%s) to deter Shemu raids and gain +1 levy." % [n.display_name, String(n.border_nation_id).capitalize()],
				}

	# 6. Counter-Intel Scouting if scouts ready and rumors or covert pacts exist
	if int(player.get("scouts_left", 0)) > 0 and treasury >= MatchSimulator.SCOUT_COST + 4:
		var rival_stealth := false
		for pact in state.pacts:
			if pact.faction_id != player_idx and pact.is_stealth and not pact.is_exposed:
				rival_stealth = true
				break
		if rival_stealth:
			return {
				"type": "SCOUT",
				"message": "Open Intel and dispatch Royal Scouts (%dg) — covert rival pacts are active." % MatchSimulator.SCOUT_COST,
			}

	# 7. Fortify idle interior troops forward to a frontier Nome
	if int(player.get("fortifies_left", 0)) > 0:
		var front_set: Dictionary = {}
		for f_id in MatchSimulator.get_frontier_nomes(state, player_idx):
			front_set[f_id] = true
		for n in owned:
			if not front_set.has(n.id) and n.troops >= 4:
				for adj_id in n.neighbors:
					if front_set.has(adj_id) and MatchSimulator.can_fortify(state, n.id, adj_id, player_idx)["ok"]:
						return {
							"type": "FORTIFY",
							"from": n.id,
							"to": adj_id,
							"message": "Fortify idle garrison from %s forward to %s." % [n.display_name, state.nomes[adj_id].display_name],
						}

	return {
		"type": "END_TURN",
		"message": "Position secure — tap End Turn to advance the Nile calendar.",
	}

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

	var prof := get_deity_personality(deity.id)
	var value_score: float = float(dst.base_fertility) * (0.18 + float(prof["fertility_bias"]) * 0.03)
	value_score += float(dst.religious_value) * (0.32 + float(prof["sacred_bias"]) * 0.06)
	if dst.is_religious_site:
		value_score += float(prof["sacred_bias"]) * 0.55
	if dst.border_nation_id != &"":
		value_score += 2.6 + float(prof["border_bias"]) * 0.55
	if dst.supplied_resource != &"":
		value_score += float(prof["resource_bias"]) * 0.45
	if dst.terrain == NomeData.Terrain.OASIS:
		value_score += 2.0 + float(prof["oasis_bias"]) * 0.55
	if dst.troops <= 2:
		value_score += float(prof["weak_target_bias"]) * 0.45

	var farmer_penalty: float = 0.0
	if season != SeasonConfig.Season.AKHET and src.farmers < 40:
		farmer_penalty = -5.0

	var total: float = odds_score + value_score + farmer_penalty + float(prof["aggression"]) * 0.45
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
