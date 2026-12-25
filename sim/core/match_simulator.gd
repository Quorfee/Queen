# res://sim/core/match_simulator.gd
class_name MatchSimulator
extends RefCounted

## Deterministic, rendering-free core simulation engine for Queen of the Nile.
## Drives both the interactive game UI and the headless 500-game balance bench.

const HEGEMONY_RATIO := 0.55 # 24 of 42 playable Nomes achieves unification
const MONUMENT_VICTORY_COUNT := 5
const MONUMENT_VICTORY_SACRED_SITES := 4
const BLITZ_VICTORY_NOMES := 18
const BLITZ_MONUMENT_VICTORY_COUNT := 4
const BLITZ_MONUMENT_SACRED_SITES := 3
const MAX_ATTACKS_PER_TURN := 5
const SCOUT_COST := 8
const REVOLT_UNREST_THRESHOLD := 0.85
## Extra opening troops in each seat's capital, offsetting the tempo of moving earlier in the round.
## Skirmish / Hotseat only: solo matches (is_story_mode) keep the human's first-move edge.
const TURN_ORDER_GARRISON: Array[int] = [0, 2, 3, 4]
## Shattered starts with every Nome garrisoned, so defense bonuses compound; cap them there.
const SHATTERED_MAX_DEFEND_MOD := 1

enum NileFlood { LOW = 0, NORMAL = 1, HIGH = 2 }
enum SkirmishPreset { STANDARD = 0, BLITZ = 1, SHATTERED = 2 }

static func get_nile_flood(state: TurnState) -> NileFlood:
	if state == null or state.players.is_empty():
		return NileFlood.NORMAL
	return clampi(int(state.players[0].get("nile_flood", NileFlood.NORMAL)), 0, 2) as NileFlood

static func set_nile_flood(state: TurnState, flood: NileFlood) -> void:
	if state != null and not state.players.is_empty():
		state.players[0]["nile_flood"] = int(flood)

static func nile_flood_label(flood: NileFlood) -> String:
	match flood:
		NileFlood.LOW:
			return "Low Nile"
		NileFlood.HIGH:
			return "High Flood"
		_:
			return "Normal Nile"

static func get_skirmish_preset(state: TurnState) -> SkirmishPreset:
	if state == null or state.players.is_empty():
		return SkirmishPreset.STANDARD
	return clampi(int(state.players[0].get("skirmish_preset", SkirmishPreset.STANDARD)), 0, 2) as SkirmishPreset

static func skirmish_preset_label(preset: SkirmishPreset) -> String:
	match preset:
		SkirmishPreset.BLITZ:
			return "Blitz (18 Nomes)"
		SkirmishPreset.SHATTERED:
			return "Shattered (42 Nomes)"
		_:
			return "Standard"

static func get_victory_targets(state: TurnState) -> Dictionary:
	var playable_count: int = BoardGenerator.get_playable_ids(state.nomes).size() if state != null else 42
	if get_skirmish_preset(state) == SkirmishPreset.BLITZ:
		return {
			"nomes": mini(playable_count, BLITZ_VICTORY_NOMES),
			"monuments": BLITZ_MONUMENT_VICTORY_COUNT,
			"sacred_sites": BLITZ_MONUMENT_SACRED_SITES,
		}
	return {
		"nomes": int(ceil(float(playable_count) * HEGEMONY_RATIO)),
		"monuments": MONUMENT_VICTORY_COUNT,
		"sacred_sites": MONUMENT_VICTORY_SACRED_SITES,
	}

static func create_match_state(
	lineup: Array[DeityData],
	rng: RandomNumberGenerator,
	human_seats: Array[int] = [],
	ai_difficulty: AIController.Difficulty = AIController.Difficulty.MODERATE,
	is_story_mode: bool = false,
	preset: SkirmishPreset = SkirmishPreset.STANDARD
) -> TurnState:
	var state := TurnState.new()
	state.rng_seed = rng.seed
	state.week = 18 # Start in Peret (Growth) so opening campaigns can cross Nile borders immediately
	state.year = 1
	state.current_player_idx = 0
	state.is_story_mode = is_story_mode
	state.nomes = BoardGenerator.build_board()
	state.players = []
	state.pacts = []
	state.active_clues = []

	var start_gold: int = 32 if preset == SkirmishPreset.BLITZ else 20
	var seat_count: int = lineup.size()
	for seat in range(seat_count):
		var deity_copy := lineup[seat].duplicate(true) as DeityData
		if preset == SkirmishPreset.SHATTERED:
			deity_copy.defend_roll_mod = mini(deity_copy.defend_roll_mod, SHATTERED_MAX_DEFEND_MOD)
		var is_ai: bool = not (seat in human_seats)
		var title: String = "Queen Hatshepsut" if (is_story_mode and not is_ai) else deity_copy.display_name
		state.players.append({
			"id": seat,
			"name": title,
			"is_ai": is_ai,
			"difficulty": ai_difficulty,
			"deity": deity_copy,
			"treasury": start_gold,
			"reinforcements": 0,
			"rerolls_left": deity_copy.rerolls_per_turn,
			"eliminated": false,
			"famines": 0,
			"monuments": 0,
			"fortifies_left": 1,
			"story_events_seen": [],
		})
	if not state.players.is_empty():
		state.players[0]["nile_flood"] = int(NileFlood.NORMAL)
		state.players[0]["skirmish_preset"] = int(preset)

	# Shuffle starting quadrants deterministically via rng to prevent fixed-seat geography bias.
	var cluster_indices: Array[int] = [0, 1, 2, 3]
	for i in range(cluster_indices.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var tmp: int = cluster_indices[i]
		cluster_indices[i] = cluster_indices[j]
		cluster_indices[j] = tmp

	var cap_troops: int = 7 if preset == SkirmishPreset.BLITZ else 6
	var sub_troops: int = 5 if preset == SkirmishPreset.BLITZ else 4
	for seat in range(min(seat_count, BoardGenerator.START_CLUSTERS.size())):
		var cluster: Array = BoardGenerator.START_CLUSTERS[cluster_indices[seat]]
		for idx in range(cluster.size()):
			var nome_id: StringName = cluster[idx]
			var nome: NomeData = state.nomes[nome_id]
			nome.owner_id = seat
			nome.troops = cap_troops if idx == 0 else sub_troops
			if idx == 0 and not is_story_mode:
				nome.troops += TURN_ORDER_GARRISON[seat]
			nome.farmers = 95
			nome.granary = 75
			nome.unrest = 0.0

	if preset == SkirmishPreset.SHATTERED and seat_count > 0:
		var unassigned: Array[StringName] = []
		for nid in BoardGenerator.get_playable_ids(state.nomes):
			if state.nomes[nid].owner_id < 0:
				unassigned.append(nid)
		for i in range(unassigned.size() - 1, 0, -1):
			var j: int = rng.randi_range(0, i)
			var tmp: StringName = unassigned[i]
			unassigned[i] = unassigned[j]
			unassigned[j] = tmp
		for idx in range(unassigned.size()):
			var seat: int = idx % seat_count
			if not is_story_mode:
				seat = seat_count - 1 - seat # Leftover Nomes go to the latest seats, not the first movers
			var nome: NomeData = state.nomes[unassigned[idx]]
			nome.owner_id = seat
			nome.troops = rng.randi_range(2, 4)
			nome.farmers = 85
			nome.granary = 60
			nome.unrest = 0.0

	return state

static func get_season_config(week: int, seasons: Dictionary) -> SeasonConfig:
	var key: SeasonConfig.Season = DeityRegistry.season_for_week(week)
	if seasons.has(key):
		return seasons[key]
	var fallback := SeasonConfig.new()
	fallback.season = key
	fallback.nile_march_allowed = (key != SeasonConfig.Season.AKHET)
	return fallback

static func can_attack(state: TurnState, from_id: StringName, to_id: StringName, player_idx: int) -> Dictionary:
	if not state.nomes.has(from_id) or not state.nomes.has(to_id):
		return {"ok": false, "reason": "Unknown Nome."}
	var src: NomeData = state.nomes[from_id]
	var dst: NomeData = state.nomes[to_id]
	if src.owner_id != player_idx:
		return {"ok": false, "reason": "You do not control %s." % src.display_name}
	if dst.owner_id == player_idx:
		return {"ok": false, "reason": "%s is already under your banner." % dst.display_name}
	if BoardGenerator.is_impassable(dst):
		return {"ok": false, "reason": "%s is impassable terrain." % dst.display_name}
	if not (to_id in src.neighbors):
		return {"ok": false, "reason": "%s is not adjacent to %s." % [dst.display_name, src.display_name]}
	if src.troops < 2:
		return {"ok": false, "reason": "At least 2 troops are required to launch an attack."}
	var season: SeasonConfig.Season = DeityRegistry.season_for_week(state.week)
	if season == SeasonConfig.Season.AKHET and src.is_nile_border:
		return {"ok": false, "reason": "Akhet inundation floods Nile marches from %s." % src.display_name}
	return {"ok": true, "reason": ""}

static func begin_player_turn(state: TurnState, player_idx: int, seasons: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var player: Dictionary = state.players[player_idx]
	var deity: DeityData = player["deity"]
	var season_cfg: SeasonConfig = get_season_config(state.week, seasons)
	player["rerolls_left"] = deity.rerolls_per_turn
	player["fortifies_left"] = 1
	player["scouts_left"] = 1

	var owned: Array[NomeData] = get_owned_nomes(state, player_idx)
	if owned.is_empty():
		player["eliminated"] = true
		return {"replenished": 0, "clues": [], "exposed_pacts": 0}

	# Base replenish roll + owned fertility + deity & pact bonuses
	var base_roll: int = rng.randi_range(1, 4)
	if deity.rerolls_per_turn > 0 and base_roll <= 2:
		base_roll = maxi(base_roll, rng.randi_range(1, 4))

	var fertility_sum: float = 0.0
	var religious_sum: int = 0
	var healthy_granaries: int = 0
	for nome in owned:
		var mult: float = season_cfg.nile_fertility_yield_mult if nome.is_nile_border else 1.0
		fertility_sum += float(nome.base_fertility) * mult * (1.0 - nome.unrest * 0.4)
		religious_sum += nome.religious_value
		if nome.granary >= 35:
			healthy_granaries += 1

	var pact_bonus: int = _get_pact_replenish_bonus(state, player_idx)
	var perks := get_player_resource_perks(state, player_idx)
	var granary_bonus: float = float(healthy_granaries) * 0.35
	var raw_levies: float = (
		float(owned.size()) * 0.45
		+ fertility_sum / 65.0
		+ granary_bonus
		+ float(base_roll) * 0.4
		+ float(deity.replenish_roll_mod) * 1.15
		+ float(pact_bonus)
		+ float(perks["copper_levy_bonus"])
	) * season_cfg.campaign_levy_mult

	var troops_to_add: int = maxi(2, int(round(raw_levies)))
	player["reinforcements"] = troops_to_add
	var base_gold: int = maxi(2, owned.size() + int(religious_sum / 5) + int(healthy_granaries / 3))
	player["treasury"] = int(player.get("treasury", 0)) + base_gold + int(perks["gold_bonus"])

	# Auto-manage border pacts & tick stealth exposure
	var pact_report := tick_pacts_for_player(state, player_idx, rng)
	return {
		"replenished": troops_to_add,
		"clues": pact_report["clues"],
		"exposed_pacts": pact_report["exposed"],
		"resource_perks": perks,
	}

static func deploy_reinforcements_auto(state: TurnState, player_idx: int, rng: RandomNumberGenerator) -> void:
	var player: Dictionary = state.players[player_idx]
	var pool: int = int(player.get("reinforcements", 0))
	if pool <= 0:
		return

	var owned: Array[NomeData] = get_owned_nomes(state, player_idx)
	if owned.is_empty():
		player["reinforcements"] = 0
		return

	var frontier: Array[NomeData] = []
	for nome in owned:
		for n_id in nome.neighbors:
			var adj: NomeData = state.nomes[n_id]
			if adj.owner_id != player_idx and not BoardGenerator.is_impassable(adj):
				frontier.append(nome)
				break

	var targets: Array[NomeData] = frontier if not frontier.is_empty() else owned
	while pool > 0:
		var pick: NomeData = targets[rng.randi_range(0, targets.size() - 1)]
		pick.troops += 1
		pool -= 1
	player["reinforcements"] = 0

static func deploy_reinforcement_to_nome(state: TurnState, player_idx: int, nome_id: StringName, amount: int = 1) -> bool:
	var player: Dictionary = state.players[player_idx]
	var pool: int = int(player.get("reinforcements", 0))
	if pool < amount or amount <= 0 or not state.nomes.has(nome_id):
		return false
	var nome: NomeData = state.nomes[nome_id]
	if nome.owner_id != player_idx:
		return false
	nome.troops += amount
	player["reinforcements"] = pool - amount
	return true

static func improve_granary(state: TurnState, player_idx: int, nome_id: StringName) -> Dictionary:
	if not state.nomes.has(nome_id):
		return {"ok": false, "reason": "Unknown Nome."}
	var nome: NomeData = state.nomes[nome_id]
	if nome.owner_id != player_idx:
		return {"ok": false, "reason": "You do not control %s." % nome.display_name}
	var player: Dictionary = state.players[player_idx]
	var deity: DeityData = player["deity"]
	var perks := get_player_resource_perks(state, player_idx)
	var cost: int = maxi(5, int(round(12.0 * deity.improvement_cost_mult * float(perks["cedar_cost_mult"]))))
	if int(player.get("treasury", 0)) < cost:
		return {"ok": false, "reason": "Need %d gold (have %d)." % [cost, int(player.get("treasury", 0))]}
	player["treasury"] = int(player["treasury"]) - cost
	nome.granary = mini(120, nome.granary + 25)
	nome.farmers = mini(120, nome.farmers + int(round(10.0 * deity.farmer_recovery_mult)))
	nome.unrest = maxf(0.0, nome.unrest - 0.12)
	return {"ok": true, "cost": cost}

static func build_monument(state: TurnState, player_idx: int, nome_id: StringName) -> Dictionary:
	if not state.nomes.has(nome_id):
		return {"ok": false, "reason": "Unknown Nome."}
	var nome: NomeData = state.nomes[nome_id]
	if nome.owner_id != player_idx:
		return {"ok": false, "reason": "You do not control %s." % nome.display_name}
	if not nome.is_religious_site:
		return {"ok": false, "reason": "Monuments require a sacred religious site."}
	var player: Dictionary = state.players[player_idx]
	var deity: DeityData = player["deity"]
	var perks := get_player_resource_perks(state, player_idx)
	var cost: int = maxi(12, int(round(24.0 * deity.improvement_cost_mult * float(perks["cedar_cost_mult"]))))
	if int(player.get("treasury", 0)) < cost:
		return {"ok": false, "reason": "Need %d gold to raise a monument (have %d)." % [cost, int(player.get("treasury", 0))]}
	player["treasury"] = int(player["treasury"]) - cost
	player["monuments"] = int(player.get("monuments", 0)) + 1
	player["reinforcements"] = int(player.get("reinforcements", 0)) + 2
	nome.religious_value += 3
	for owned in get_owned_nomes(state, player_idx):
		owned.unrest = maxf(0.0, owned.unrest - 0.15)
	return {"ok": true, "cost": cost, "monuments": int(player["monuments"])}

static func can_fortify(state: TurnState, from_id: StringName, to_id: StringName, player_idx: int) -> Dictionary:
	if not state.nomes.has(from_id) or not state.nomes.has(to_id):
		return {"ok": false, "reason": "Unknown Nome."}
	if int(state.players[player_idx].get("fortifies_left", 0)) <= 0:
		return {"ok": false, "reason": "Already fortified once this turn."}
	var src: NomeData = state.nomes[from_id]
	var dst: NomeData = state.nomes[to_id]
	if src.owner_id != player_idx or dst.owner_id != player_idx:
		return {"ok": false, "reason": "Both Nomes must be under your banner to fortify."}
	if from_id == to_id or not (to_id in src.neighbors):
		return {"ok": false, "reason": "%s is not adjacent to %s." % [dst.display_name, src.display_name]}
	if src.troops < 2:
		return {"ok": false, "reason": "Need at least 2 troops to relocate garrisons."}
	var season: SeasonConfig.Season = DeityRegistry.season_for_week(state.week)
	if season == SeasonConfig.Season.AKHET and src.is_nile_border:
		return {"ok": false, "reason": "Akhet inundation locks Nile crossings from %s." % src.display_name}
	return {"ok": true, "reason": ""}

static func fortify_troops(state: TurnState, from_id: StringName, to_id: StringName, player_idx: int, amount: int) -> Dictionary:
	var check := can_fortify(state, from_id, to_id, player_idx)
	if not check["ok"]:
		return check
	var src: NomeData = state.nomes[from_id]
	var dst: NomeData = state.nomes[to_id]
	var moved: int = clampi(amount, 1, src.troops - 1)
	src.troops -= moved
	dst.troops += moved
	state.players[player_idx]["fortifies_left"] = int(state.players[player_idx].get("fortifies_left", 1)) - 1
	return {"ok": true, "moved": moved, "from": from_id, "to": to_id}

static func forge_border_pact(state: TurnState, player_idx: int, border_nation_id: StringName, is_stealth: bool, rng: RandomNumberGenerator) -> Dictionary:
	if border_nation_id == &"":
		return {"ok": false, "reason": "No border nation present."}
	var player: Dictionary = state.players[player_idx]
	var cost: int = 14 if is_stealth else 10
	if int(player.get("treasury", 0)) < cost:
		return {"ok": false, "reason": "Need %d gold." % cost}

	for existing in state.pacts:
		if existing.faction_id == player_idx and existing.border_nation_id == border_nation_id and not existing.is_exposed:
			return {"ok": false, "reason": "Active pact already exists with %s." % String(border_nation_id)}

	player["treasury"] = int(player["treasury"]) - cost
	var pact := StealthPact.new()
	pact.id = StringName("pact_%d_%s_%d" % [player_idx, String(border_nation_id), state.week])
	pact.faction_id = player_idx
	pact.border_nation_id = border_nation_id
	pact.is_stealth = is_stealth
	pact.is_exposed = false
	pact.turns_active = 0
	if is_stealth:
		pact.type = StealthPact.PactType.COVERT_SMUGGLE if rng.randf() < 0.5 else StealthPact.PactType.PROXY_RAID
		pact.exposure_chance_per_turn = 0.12
		pact.attack_mod = 1
		pact.troop_replenish_bonus = 1
	else:
		pact.type = StealthPact.PactType.OPEN_TRADE
		pact.exposure_chance_per_turn = 0.0
		pact.defend_mod = 1
		pact.troop_replenish_bonus = 1
	state.pacts.append(pact)
	return {"ok": true, "pact": pact}

static func scout_rival_pacts(state: TurnState, player_idx: int, rng: RandomNumberGenerator) -> Dictionary:
	var player: Dictionary = state.players[player_idx]
	if int(player.get("scouts_left", 0)) <= 0:
		return {"ok": false, "reason": "Royal scouts already dispatched this turn."}
	if int(player.get("treasury", 0)) < SCOUT_COST:
		return {"ok": false, "reason": "Need %d gold to dispatch royal scouts." % SCOUT_COST}

	player["treasury"] = int(player["treasury"]) - SCOUT_COST
	player["scouts_left"] = int(player.get("scouts_left", 1)) - 1

	var deity: DeityData = player["deity"]
	var detect_chance: float = 0.78 if (deity.id == &"maat" or deity.id == &"thoth") else 0.55

	var rival_stealth: Array[StealthPact] = []
	for pact in state.pacts:
		if pact.faction_id != player_idx and pact.is_stealth and not pact.is_exposed:
			rival_stealth.append(pact)

	if rival_stealth.is_empty():
		return {
			"ok": true,
			"exposed_count": 0,
			"found_rumor": false,
			"message": "Royal scouts report no covert rival pacts along the frontiers.",
		}

	var exposed_names: Array[String] = []
	var exposed_count: int = 0
	var is_maat_exposer: bool = (deity.id == &"maat")
	for pact in rival_stealth:
		if rng.randf() < detect_chance:
			pact.is_exposed = true
			exposed_count += 1
			var rival_name: String = state.players[pact.faction_id]["name"]
			var border_name: String = String(pact.border_nation_id).capitalize()
			exposed_names.append("%s (%s)" % [rival_name, border_name])
			var penalty: float = 0.38 if is_maat_exposer else 0.25
			for nome in get_owned_nomes(state, pact.faction_id):
				if nome.border_nation_id == pact.border_nation_id:
					nome.unrest = clampf(nome.unrest + penalty, 0.0, 1.0)
			var msg := "Counter-Intel! %s unmasked %s's stealth pact with %s%s!" % [
				player["name"], rival_name, border_name,
				" (Ma'at's Judgment: heavy unrest!)" if is_maat_exposer else ""
			]
			state.active_clues.append(msg)

	while state.active_clues.size() > 8:
		state.active_clues.pop_front()

	if exposed_count > 0:
		var reward: int = exposed_count * 4
		player["treasury"] = int(player["treasury"]) + reward
		return {
			"ok": true,
			"exposed_count": exposed_count,
			"found_rumor": true,
			"reward": reward,
			"message": "Unmasked %d covert pact(s): %s (+%dg prestige)." % [exposed_count, ", ".join(exposed_names), reward],
		}

	var hinted: StealthPact = rival_stealth[rng.randi_range(0, rival_stealth.size() - 1)]
	var rumor := "Scouts spotted unmarked caravans near %s, but proof slipped away." % String(hinted.border_nation_id).capitalize()
	state.active_clues.append(rumor)
	while state.active_clues.size() > 8:
		state.active_clues.pop_front()
	return {
		"ok": true,
		"exposed_count": 0,
		"found_rumor": true,
		"message": rumor,
	}

static func break_border_pact(state: TurnState, player_idx: int, border_nation_id: StringName) -> Dictionary:
	var target: StealthPact = null
	for pact in state.pacts:
		if pact.faction_id == player_idx and pact.border_nation_id == border_nation_id and not pact.is_exposed:
			target = pact
			break
	if target == null:
		return {"ok": false, "reason": "No active pact with %s to renounce." % String(border_nation_id).capitalize()}

	target.is_exposed = true
	var was_open: bool = not target.is_stealth
	var base_penalty: float = 0.18 if was_open else 0.10

	# Ma'at's Cosmic Order condemns treaty betrayal if any living rival is Ma'at
	var maat_condemned := false
	for seat in range(state.players.size()):
		if seat == player_idx or bool(state.players[seat].get("eliminated", false)):
			continue
		var r_deity: DeityData = state.players[seat]["deity"]
		if r_deity.id == &"maat":
			maat_condemned = true
			state.players[seat]["treasury"] = int(state.players[seat].get("treasury", 0)) + 5

	var total_penalty: float = base_penalty + (0.15 if maat_condemned else 0.0)
	var affected := 0
	for nome in get_owned_nomes(state, player_idx):
		if nome.border_nation_id == border_nation_id:
			nome.unrest = clampf(nome.unrest + total_penalty, 0.0, 1.0)
			affected += 1
	if affected == 0:
		for nome in get_owned_nomes(state, player_idx):
			nome.unrest = clampf(nome.unrest + total_penalty * 0.5, 0.0, 1.0)

	var p_name: String = state.players[player_idx]["name"]
	var b_name: String = String(border_nation_id).capitalize()
	var msg := "%s broke %s pact with %s%s." % [
		p_name, "an open" if was_open else "a covert", b_name,
		" — Ma'at condemned the betrayal!" if maat_condemned else ""
	]
	state.active_clues.append(msg)
	while state.active_clues.size() > 8:
		state.active_clues.pop_front()

	return {
		"ok": true,
		"was_open": was_open,
		"maat_condemned": maat_condemned,
		"unrest_added": total_penalty,
		"message": msg,
	}

static func resolve_attack(
	state: TurnState,
	from_id: StringName,
	to_id: StringName,
	player_idx: int,
	commit_troops: int,
	rng: RandomNumberGenerator
) -> Dictionary:
	var check := can_attack(state, from_id, to_id, player_idx)
	if not check["ok"]:
		return {"ok": false, "reason": check["reason"]}

	var src: NomeData = state.nomes[from_id]
	var dst: NomeData = state.nomes[to_id]
	var atk_troops: int = clampi(commit_troops, 1, src.troops - 1)
	src.troops -= atk_troops

	var atk_player: Dictionary = state.players[player_idx]
	var atk_deity: DeityData = atk_player["deity"]
	var def_owner: int = dst.owner_id
	var def_deity: DeityData = state.players[def_owner]["deity"] if def_owner >= 0 else null

	var atk_pact_mod: int = _get_pact_combat_mod(state, player_idx, true)
	var def_pact_mod: int = _get_pact_combat_mod(state, def_owner, false) if def_owner >= 0 else 0

	var atk_losses: int = 0
	var def_losses: int = 0
	var catastrophe_triggered: bool = false
	var atk_rerolls_used: int = 0
	var def_rerolls_used: int = 0
	var total_atk_mod: int = atk_deity.attack_roll_mod + atk_pact_mod
	var total_def_mod: int = (def_deity.defend_roll_mod if def_deity != null else 0) + def_pact_mod
	var round_log: Array[Dictionary] = []

	var rounds: int = 0
	while atk_troops > 0 and dst.troops > 0 and rounds < 8:
		rounds += 1
		var atk_roll: int = rng.randi_range(1, 6)
		# Risk-style multi-die advantage when attacker outnumbers defender
		if atk_troops >= 3:
			atk_roll = maxi(atk_roll, rng.randi_range(1, 6))
		if atk_troops >= dst.troops * 2 and atk_troops >= 4:
			atk_roll = maxi(atk_roll, rng.randi_range(1, 6))
		if int(atk_player.get("rerolls_left", 0)) > 0 and atk_roll <= 3:
			atk_player["rerolls_left"] = int(atk_player["rerolls_left"]) - 1
			atk_rerolls_used += 1
			atk_roll = maxi(atk_roll, rng.randi_range(1, 6))

		var def_roll: int = rng.randi_range(1, 6)
		if dst.troops >= 2:
			def_roll = maxi(def_roll, rng.randi_range(1, 6))
		if def_owner >= 0 and int(state.players[def_owner].get("rerolls_left", 0)) > 0 and def_roll <= 3:
			state.players[def_owner]["rerolls_left"] = int(state.players[def_owner]["rerolls_left"]) - 1
			def_rerolls_used += 1
			def_roll = maxi(def_roll, rng.randi_range(1, 6))

		# Catastrophe backfire check scaled by deity catastrophe_risk_mult
		var round_catastrophe := false
		if atk_roll <= 2 and rng.randf() < clampf(0.16 * atk_deity.catastrophe_risk_mult, 0.02, 0.55):
			catastrophe_triggered = true
			round_catastrophe = true
			atk_troops = maxi(0, atk_troops - 1)
			atk_losses += 1
			if atk_troops == 0:
				round_log.append({"atk_roll": atk_roll, "def_roll": def_roll, "winner": "def", "catastrophe": true})
				break

		var atk_total: float = float(atk_roll) + float(total_atk_mod) * 0.22
		var def_total: float = float(def_roll) + float(total_def_mod) * 0.22 + 0.10

		if atk_total > def_total:
			dst.troops -= 1
			def_losses += 1
			round_log.append({"atk_roll": atk_roll, "def_roll": def_roll, "winner": "atk", "catastrophe": round_catastrophe})
		else:
			atk_troops -= 1
			atk_losses += 1
			round_log.append({"atk_roll": atk_roll, "def_roll": def_roll, "winner": "def", "catastrophe": round_catastrophe})

	# Battle in agricultural Nomes harms farmers & granaries (feeding next-inundation famine risk)
	var battle_intensity: int = atk_losses + def_losses
	if dst.base_fertility >= 12 and battle_intensity > 0:
		dst.farmers = maxi(0, dst.farmers - battle_intensity * 8)
		dst.granary = maxi(0, dst.granary - battle_intensity * 4)
		dst.unrest = clampf(dst.unrest + 0.08 * float(battle_intensity), 0.0, 1.0)

	var captured: bool = false
	if dst.troops <= 0 and atk_troops > 0:
		captured = true
		dst.owner_id = player_idx
		dst.troops = atk_troops
		dst.unrest = clampf(dst.unrest + 0.15, 0.0, 1.0)
	elif atk_troops > 0:
		# Surviving attackers fall back to source Nome
		src.troops += atk_troops

	# Check elimination of defender
	if captured and def_owner >= 0:
		if get_owned_nomes(state, def_owner).is_empty():
			state.players[def_owner]["eliminated"] = true

	return {
		"ok": true,
		"captured": captured,
		"from": from_id,
		"to": to_id,
		"atk_losses": atk_losses,
		"def_losses": def_losses,
		"catastrophe": catastrophe_triggered,
		"atk_mod": total_atk_mod,
		"def_mod": total_def_mod,
		"atk_rerolls_used": atk_rerolls_used,
		"def_rerolls_used": def_rerolls_used,
		"round_log": round_log,
	}

static func tick_pacts_for_player(state: TurnState, player_idx: int, rng: RandomNumberGenerator) -> Dictionary:
	var deity: DeityData = state.players[player_idx]["deity"]
	var new_clues: Array[String] = []
	var exposed_count: int = 0

	for pact in state.pacts:
		if pact.faction_id != player_idx or pact.is_exposed:
			continue
		pact.turns_active += 1
		if not pact.is_stealth:
			continue

		var expose_prob: float = clampf(pact.exposure_chance_per_turn * deity.stealth_exposure_mult, 0.02, 0.65)
		var roll: float = rng.randf()
		if roll < expose_prob:
			pact.is_exposed = true
			exposed_count += 1
			var msg: String = "Scandal! %s's covert pact with %s was exposed!" % [
				state.players[player_idx]["name"], String(pact.border_nation_id).capitalize()
			]
			new_clues.append(msg)
			state.active_clues.append(msg)
			# Penalty: unrest across owned border Nomes
			for nome in get_owned_nomes(state, player_idx):
				if nome.border_nation_id == pact.border_nation_id:
					nome.unrest = clampf(nome.unrest + 0.25, 0.0, 1.0)
		elif roll < expose_prob * 2.2:
			var clue: String = "Whispers along the %s border hint at secret caravans." % String(pact.border_nation_id).capitalize()
			new_clues.append(clue)
			state.active_clues.append(clue)

	while state.active_clues.size() > 8:
		state.active_clues.pop_front()

	return {"clues": new_clues, "exposed": exposed_count}

static func advance_week(state: TurnState, seasons: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	state.week += 1
	var flood_changed := false
	if state.week > 52:
		state.week = 1
		state.year += 1
		var f_roll: float = rng.randf()
		var next_flood: NileFlood = NileFlood.LOW if f_roll < 0.25 else (NileFlood.HIGH if f_roll >= 0.75 else NileFlood.NORMAL)
		set_nile_flood(state, next_flood)
		flood_changed = true

	var cur_flood: NileFlood = get_nile_flood(state)
	var season_cfg: SeasonConfig = get_season_config(state.week, seasons)
	var famines_this_week: Dictionary = {}
	var famine_nomes: Array[Dictionary] = []
	var total_famines: int = 0
	var raids_this_week: Array[Dictionary] = []
	var revolts_this_week: Array[Dictionary] = []

	var player_unrest_relief: Dictionary = {}
	for seat in range(state.players.size()):
		player_unrest_relief[seat] = float(get_player_resource_perks(state, seat)["luxury_unrest_relief"])

	for nome_id in state.nomes:
		var nome: NomeData = state.nomes[nome_id]
		if BoardGenerator.is_impassable(nome) or nome.owner_id < 0:
			continue

		var owner_idx: int = nome.owner_id
		var player: Dictionary = state.players[owner_idx]
		var deity: DeityData = player["deity"]
		var deity_calm: float = 0.02 if (deity.id == &"hathor" or deity.id == &"maat") else 0.0
		var passive_calm: float = float(player_unrest_relief.get(owner_idx, 0.0)) + deity_calm

		match season_cfg.season:
			SeasonConfig.Season.AKHET:
				# Inundation enriches Nile granaries and fertility, modulated by annual Nile flood level
				if nome.is_nile_border:
					var flood_delta: int = 2 if cur_flood == NileFlood.HIGH else (-2 if cur_flood == NileFlood.LOW else 0)
					var silt_gain: int = maxi(1, int(round(4.0 * season_cfg.nile_fertility_yield_mult)) + flood_delta)
					nome.granary = mini(120, nome.granary + silt_gain)
				else:
					nome.granary = mini(120, nome.granary + (2 if cur_flood == NileFlood.HIGH else 1))
				nome.unrest = maxf(0.0, nome.unrest - 0.02 - passive_calm)

			SeasonConfig.Season.PERET:
				# Growth & farmer recovery tied to granary health
				if nome.granary >= 30:
					var gain: int = maxi(1, int(round(12.0 * season_cfg.farmer_regen_rate * deity.farmer_recovery_mult * (float(nome.granary) / 60.0))))
					nome.farmers = mini(110, nome.farmers + gain)
					nome.granary = maxi(0, nome.granary - 2)
				else:
					nome.farmers = maxi(0, nome.farmers - 3)
				nome.unrest = maxf(0.0, nome.unrest - 0.03 - passive_calm)

			SeasonConfig.Season.SHEMU:
				# Harvest feeds granaries; armies consume grain during campaign season
				var flood_harvest_bonus: int = 1 if (cur_flood == NileFlood.HIGH and nome.is_nile_border) else 0
				var harvest: int = int(round((float(nome.farmers) / 100.0) * float(nome.base_fertility) * 0.35)) + flood_harvest_bonus
				var consumption: int = maxi(1, int(round(float(nome.troops) * 0.35 + 1.5)))
				nome.granary = clampi(nome.granary + harvest - consumption, 0, 120)
				if passive_calm > 0.0:
					nome.unrest = maxf(0.0, nome.unrest - passive_calm)

				# Evaluate famine at mid-harvest (week 44) and end-of-year (week 52)
				if (state.week == 44 or state.week == 52) and (nome.farmers < 42 or nome.granary <= 20):
					var flood_famine_mult: float = 1.30 if cur_flood == NileFlood.LOW else (0.72 if cur_flood == NileFlood.HIGH else 1.0)
					var famine_prob: float = clampf(0.28 * deity.catastrophe_risk_mult * flood_famine_mult, 0.05, 0.72)
					if rng.randf() < famine_prob:
						total_famines += 1
						famines_this_week[deity.id] = int(famines_this_week.get(deity.id, 0)) + 1
						player["famines"] = int(player.get("famines", 0)) + 1
						nome.troops = maxi(1, nome.troops - 1)
						nome.farmers = maxi(10, nome.farmers - 8)
						nome.unrest = clampf(nome.unrest + 0.18, 0.0, 1.0)
						famine_nomes.append({
							"nome_id": nome.id,
							"nome_name": nome.display_name,
							"owner_id": owner_idx,
						})

				# Border nation raids during dry Shemu (weeks 40 & 48) if no active pact protects the frontier
				if (state.week == 40 or state.week == 48) and nome.border_nation_id != &"" and nome.raid_exposure > 0.0:
					if not has_active_pact(state, owner_idx, nome.border_nation_id):
						var raid_prob: float = clampf(nome.raid_exposure * 0.45 * deity.catastrophe_risk_mult, 0.04, 0.35)
						if rng.randf() < raid_prob:
							var troop_lost := 0
							if nome.troops > 1:
								nome.troops -= 1
								troop_lost = 1
							nome.granary = maxi(0, nome.granary - 10)
							nome.unrest = clampf(nome.unrest + 0.10, 0.0, 1.0)
							raids_this_week.append({
								"nome_id": nome.id,
								"nome_name": nome.display_name,
								"border_nation": nome.border_nation_id,
								"owner_id": owner_idx,
								"troop_lost": troop_lost,
							})

		# High-unrest rebellion check across all seasons (unrest >= 85%)
		if nome.unrest >= REVOLT_UNREST_THRESHOLD:
			var revolt_prob: float = clampf((nome.unrest - 0.70) * 0.75 * deity.catastrophe_risk_mult, 0.08, 0.45)
			if rng.randf() < revolt_prob:
				var troop_lost := 0
				if nome.troops > 1:
					nome.troops -= 1
					troop_lost = 1
				var gold_lost: int = mini(4, int(player.get("treasury", 0)))
				player["treasury"] = int(player.get("treasury", 0)) - gold_lost
				nome.unrest = maxf(0.25, nome.unrest - 0.35)
				revolts_this_week.append({
					"nome_id": nome.id,
					"nome_name": nome.display_name,
					"owner_id": owner_idx,
					"troop_lost": troop_lost,
					"gold_lost": gold_lost,
				})

	return {
		"total_famines": total_famines,
		"famines_by_deity": famines_this_week,
		"famine_nomes": famine_nomes,
		"raids": raids_this_week,
		"revolts": revolts_this_week,
		"nile_flood": int(cur_flood),
		"nile_flood_changed": flood_changed,
		"nile_flood_label": nile_flood_label(cur_flood),
	}

static func run_ai_turn(state: TurnState, player_idx: int, seasons: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	var player: Dictionary = state.players[player_idx]
	if player.get("eliminated", false):
		return {"actions": []}

	begin_player_turn(state, player_idx, seasons, rng)
	deploy_reinforcements_auto(state, player_idx, rng)

	var deity: DeityData = player["deity"]
	var prof := AIController.get_deity_personality(deity.id)
	var difficulty: AIController.Difficulty = player.get("difficulty", AIController.Difficulty.MODERATE)
	var actions: Array[Dictionary] = []

	# Optional economy / granary improvement guided by deity personality
	var g_thresh: int = int(prof["granary_threshold"])
	if difficulty != AIController.Difficulty.EASY and int(player.get("treasury", 0)) >= 14:
		for nome in get_owned_nomes(state, player_idx):
			if nome.granary < g_thresh or nome.farmers < 40 or nome.unrest >= 0.72:
				var imp := improve_granary(state, player_idx, nome.id)
				if imp["ok"]:
					actions.append({"type": "IMPROVE", "nome": nome.id})
					break

	# Optional Monumental Work construction (mid/late-game threat for temple/builder deities)
	if (
		difficulty != AIController.Difficulty.EASY
		and (state.year >= 2 or state.week >= 35)
		and int(player.get("treasury", 0)) >= 42
		and count_owned_sacred_sites(state, player_idx) >= 3
		and rng.randf() < float(prof["monument_chance"]) * 0.45
	):
		for nome in get_owned_nomes(state, player_idx):
			if nome.is_religious_site:
				var m_res := build_monument(state, player_idx, nome.id)
				if m_res["ok"]:
					actions.append({"type": "MONUMENT", "nome": nome.id})
					break

	# Optional border pact formation shaped by deity diplomacy & stealth profile
	if int(player.get("treasury", 0)) >= 18 and rng.randf() < float(prof["pact_chance"]):
		for nome in get_owned_nomes(state, player_idx):
			if nome.border_nation_id != &"":
				var stealth_pref: float = float(prof["stealth_pref"])
				var stealth_chance: float = 0.0 if difficulty == AIController.Difficulty.EASY else (stealth_pref * (1.2 if difficulty == AIController.Difficulty.HARD else 0.85))
				var stealth: bool = rng.randf() < clampf(stealth_chance, 0.0, 0.85)
				var p_res := forge_border_pact(state, player_idx, nome.border_nation_id, stealth, rng)
				if p_res["ok"]:
					actions.append({"type": "PACT", "border": nome.border_nation_id, "stealth": stealth})
					break

	# Optional counter-intel scouting (heavily favored by Ma'at & Thoth)
	if difficulty != AIController.Difficulty.EASY and int(player.get("treasury", 0)) >= 20 and rng.randf() < float(prof["scout_chance"]):
		var has_rival_stealth := false
		for pact in state.pacts:
			if pact.faction_id != player_idx and pact.is_stealth and not pact.is_exposed:
				has_rival_stealth = true
				break
		if has_rival_stealth:
			var s_res := scout_rival_pacts(state, player_idx, rng)
			if s_res["ok"] and int(s_res.get("exposed_count", 0)) > 0:
				actions.append({"type": "SCOUT", "exposed": int(s_res["exposed_count"])})

	# Attack loop using AIController
	var min_score: float = (9.5 if difficulty == AIController.Difficulty.EASY else 14.5) - clampf(float(prof["aggression"]) * 0.35, -0.8, 0.8)
	for _step in range(MAX_ATTACKS_PER_TURN):
		var choice: Dictionary = AIController.choose_attack(state, player_idx, difficulty, rng)
		if choice.get("type", "PASS") != "ATTACK" or float(choice.get("score", -999.0)) < min_score:
			break
		var res: Dictionary = resolve_attack(
			state,
			choice["from"],
			choice["to"],
			player_idx,
			int(choice["commit"]),
			rng
		)
		if res["ok"]:
			actions.append(res)
		else:
			break

	return {"actions": actions}

static func count_owned_sacred_sites(state: TurnState, player_idx: int) -> int:
	var count := 0
	for nome in get_owned_nomes(state, player_idx):
		if nome.is_religious_site:
			count += 1
	return count

static func get_victory_info(state: TurnState) -> Dictionary:
	var targets := get_victory_targets(state)
	var hegemony_target: int = int(targets["nomes"])
	var mon_target: int = int(targets["monuments"])
	var sacred_target: int = int(targets["sacred_sites"])
	var alive_seats: Array[int] = []

	for seat in range(state.players.size()):
		var count: int = get_owned_nomes(state, seat).size()
		if count >= hegemony_target:
			return {"winner_seat": seat, "reason": "hegemony"}
		var monuments: int = int(state.players[seat].get("monuments", 0))
		if monuments >= mon_target and count_owned_sacred_sites(state, seat) >= sacred_target:
			return {"winner_seat": seat, "reason": "monuments"}
		if count > 0:
			alive_seats.append(seat)

	if alive_seats.size() == 1:
		return {"winner_seat": alive_seats[0], "reason": "elimination"}
	return {"winner_seat": -1, "reason": "none"}

static func check_winner(state: TurnState) -> int:
	return int(get_victory_info(state)["winner_seat"])

static func simulate_full_match(state: TurnState, seasons: Dictionary, rng: RandomNumberGenerator, max_weeks: int = 312) -> Dictionary:
	var total_famines: int = 0
	var famines_by_deity: Dictionary = {}
	var weeks_elapsed: int = 0
	var winner_seat: int = -1

	while weeks_elapsed < max_weeks:
		weeks_elapsed += 1
		for seat in range(state.players.size()):
			state.current_player_idx = seat
			run_ai_turn(state, seat, seasons, rng)
			winner_seat = check_winner(state)
			if winner_seat >= 0:
				break
		if winner_seat >= 0:
			break

		var week_report := advance_week(state, seasons, rng)
		total_famines += int(week_report["total_famines"])
		var week_f: Dictionary = week_report["famines_by_deity"]
		for d_id in week_f:
			famines_by_deity[d_id] = int(famines_by_deity.get(d_id, 0)) + int(week_f[d_id])

	var winner_deity_id: StringName = &"draw"
	if winner_seat >= 0 and winner_seat < state.players.size():
		var w_deity: DeityData = state.players[winner_seat]["deity"]
		winner_deity_id = w_deity.id

	return {
		"winner_seat": winner_seat,
		"winner_deity_id": winner_deity_id,
		"weeks": weeks_elapsed,
		"famines": total_famines,
		"famines_by_deity": famines_by_deity,
	}

static func get_owned_nomes(state: TurnState, player_idx: int) -> Array[NomeData]:
	var result: Array[NomeData] = []
	for nome_id in state.nomes:
		var nome: NomeData = state.nomes[nome_id]
		if nome.owner_id == player_idx and not BoardGenerator.is_impassable(nome):
			result.append(nome)
	return result

static func get_frontier_nomes(state: TurnState, player_idx: int) -> Array[StringName]:
	var actionable: Array[NomeData] = []
	var fallback: Array[NomeData] = []
	for nome in get_owned_nomes(state, player_idx):
		var has_enemy_neighbor := false
		for n_id in nome.neighbors:
			var adj: NomeData = state.nomes[n_id]
			if adj.owner_id != player_idx and not BoardGenerator.is_impassable(adj):
				has_enemy_neighbor = true
				break
		if has_enemy_neighbor:
			if nome.troops >= 2:
				actionable.append(nome)
			else:
				fallback.append(nome)

	var chosen: Array[NomeData] = actionable if not actionable.is_empty() else fallback
	chosen.sort_custom(func(a: NomeData, b: NomeData) -> bool:
		if a.axial_coord.y != b.axial_coord.y:
			return a.axial_coord.y < b.axial_coord.y
		return a.axial_coord.x < b.axial_coord.x
	)
	var ids: Array[StringName] = []
	for n in chosen:
		ids.append(n.id)
	return ids

static func estimate_attack_odds(
	state: TurnState,
	from_id: StringName,
	to_id: StringName,
	player_idx: int,
	commit_troops: int
) -> Dictionary:
	var check := can_attack(state, from_id, to_id, player_idx)
	if not check["ok"]:
		return {"ok": false, "reason": check["reason"]}
	var src: NomeData = state.nomes[from_id]
	var dst: NomeData = state.nomes[to_id]
	var commit: int = clampi(commit_troops, 1, src.troops - 1)
	var atk_player: Dictionary = state.players[player_idx]
	var atk_deity: DeityData = atk_player["deity"]
	var def_owner: int = dst.owner_id
	var def_deity: DeityData = state.players[def_owner]["deity"] if def_owner >= 0 else null
	var atk_mod: int = atk_deity.attack_roll_mod + _get_pact_combat_mod(state, player_idx, true)
	var def_mod: int = (def_deity.defend_roll_mod if def_deity != null else 0) + (_get_pact_combat_mod(state, def_owner, false) if def_owner >= 0 else 0)

	var atk_power: float = float(commit) + float(atk_mod) * 0.45 + (0.6 if int(atk_player.get("rerolls_left", 0)) > 0 else 0.0)
	var def_power: float = maxf(0.8, float(dst.troops) + float(def_mod) * 0.45 + 0.35)
	var ratio: float = atk_power / def_power
	var label := "Even"
	if ratio >= 2.0:
		label = "Overwhelming"
	elif ratio >= 1.35:
		label = "Favorable"
	elif ratio < 0.72:
		label = "Desperate"
	elif ratio < 0.95:
		label = "Risky"

	return {
		"ok": true,
		"commit": commit,
		"def_troops": dst.troops,
		"atk_mod": atk_mod,
		"def_mod": def_mod,
		"atk_rerolls": int(atk_player.get("rerolls_left", 0)),
		"advantage_label": label,
		"fertile_risk": dst.base_fertility >= 12,
	}

static func has_active_pact(state: TurnState, player_idx: int, border_nation_id: StringName) -> bool:
	for pact in state.pacts:
		if pact.faction_id == player_idx and pact.border_nation_id == border_nation_id and not pact.is_exposed:
			return true
	return false

static func get_player_resource_perks(state: TurnState, player_idx: int) -> Dictionary:
	var gold_count := 0
	var has_cedar := false
	var has_copper := false
	var has_luxury := false
	for nome in get_owned_nomes(state, player_idx):
		match nome.supplied_resource:
			&"gold":
				gold_count += 1
			&"cedar":
				has_cedar = true
			&"copper":
				has_copper = true
			&"incense", &"myrrh", &"natron", &"ivory", &"olive", &"turquoise":
				has_luxury = true
	return {
		"gold_bonus": mini(6, gold_count * 3),
		"cedar_cost_mult": 0.85 if has_cedar else 1.0,
		"copper_levy_bonus": 1 if has_copper else 0,
		"luxury_unrest_relief": 0.03 if has_luxury else 0.0,
	}

static func _get_pact_replenish_bonus(state: TurnState, player_idx: int) -> int:
	var bonus: int = 0
	for pact in state.pacts:
		if pact.faction_id == player_idx and not pact.is_exposed:
			bonus += pact.troop_replenish_bonus
	return bonus

static func _get_pact_combat_mod(state: TurnState, player_idx: int, is_attack: bool) -> int:
	var mod: int = 0
	for pact in state.pacts:
		if pact.faction_id == player_idx and not pact.is_exposed:
			mod += pact.attack_mod if is_attack else pact.defend_mod
	return mod
