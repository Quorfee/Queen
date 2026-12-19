# res://sim/core/story_director.gd
class_name StoryDirector
extends RefCounted

## Deterministic Story Mode narrative & milestone engine for Queen Hatshepsut's reign.
## Evaluates TurnState to surface historical royal decrees with meaningful strategic choices
## without mutating the canonical schema contracts.

static func evaluate_pending_event(state: TurnState, seen_ids: Array[StringName]) -> Dictionary:
	if state == null or not state.is_story_mode or state.players.is_empty():
		return {}

	var p0: Dictionary = state.players[0]
	var owned: Array[NomeData] = MatchSimulator.get_owned_nomes(state, 0)
	var season: SeasonConfig.Season = DeityRegistry.season_for_week(state.week)

	# 1. Opening coronation decree on Week 18 (match start)
	if not (&"coronation" in seen_ids):
		return {
			"id": &"coronation",
			"title": "Coronation at the Double Throne",
			"body": "The court of Upper and Lower Egypt watches your first decree as female Pharaoh. How shall your reign begin?",
			"choices": [
				{
					"id": &"levies",
					"label": "Summon Royal Levies (+4 troops to capital)",
					"effect": "troops",
				},
				{
					"id": &"granaries",
					"label": "Fill Royal Granaries (+20 gold, +15 granary in all Nomes)",
					"effect": "granaries",
				},
			],
		}

	# 2. First Akhet Inundation warning & blessing
	if season == SeasonConfig.Season.AKHET and not (&"first_akhet" in seen_ids):
		return {
			"id": &"first_akhet",
			"title": "Waters of Akhet Rise",
			"body": "The Nile swells across its banks, locking river marches while enriching the black silt. Direct the royal scribes.",
			"choices": [
				{
					"id": &"silt_canals",
					"label": "Dig Flood Canals (+20 granary to Nile Nomes)",
					"effect": "flood_canals",
				},
				{
					"id": &"desert_scouts",
					"label": "Hire Desert Scouts (+18 gold for flanking campaigns)",
					"effect": "gold_boost",
				},
			],
		}

	# 3. Expedition to Punt when player controls Koptos, Red Sea Pass, or 7+ Nomes
	var holds_red_sea: bool = (
		(state.nomes.has(&"koptos") and state.nomes[&"koptos"].owner_id == 0)
		or (state.nomes.has(&"red_sea_pass") and state.nomes[&"red_sea_pass"].owner_id == 0)
	)
	if (holds_red_sea or owned.size() >= 7) and not (&"punt_expedition" in seen_ids):
		return {
			"id": &"punt_expedition",
			"title": "Expedition to the Land of Punt",
			"body": "Your ships stand ready to sail down the Red Sea for myrrh, frankincense, and gold.",
			"choices": [
				{
					"id": &"launch_punt",
					"label": "Sponsor the Fleet (+30 gold & calm unrest)",
					"effect": "punt_trade",
				},
				{
					"id": &"arm_marines",
					"label": "Commission Red Sea Guard (+5 levies ready to deploy)",
					"effect": "punt_levies",
				},
			],
		}

	# 4. Obelisks of Karnak when player controls Thebes or builds a Monumental Work
	var holds_thebes: bool = state.nomes.has(&"thebes") and state.nomes[&"thebes"].owner_id == 0
	var monuments: int = int(p0.get("monuments", 0))
	if (holds_thebes or monuments >= 1) and not (&"karnak_obelisks" in seen_ids):
		return {
			"id": &"karnak_obelisks",
			"title": "Obelisks of Karnak",
			"body": "Red granite from Aswan awaits carving in honor of the gods. A towering monument will echo for millennia.",
			"choices": [
				{
					"id": &"raise_obelisks",
					"label": "Raise Twin Obelisks (+1 Monument, -0.25 unrest everywhere)",
					"effect": "monument_glory",
				},
				{
					"id": &"tribute_coffer",
					"label": "Collect Temple Tribute (+25 gold, +2 levies)",
					"effect": "temple_tribute",
				},
			],
		}

	# 5. Unification Prelude when reaching 15+ Nomes
	if owned.size() >= 15 and not (&"two_lands_prelude" in seen_ids):
		return {
			"id": &"two_lands_prelude",
			"title": "Crown of the Two Lands in Sight",
			"body": "Rival nomarchs waver as your banners span the valley. One final push will unite Egypt.",
			"choices": [
				{
					"id": &"royal_guard",
					"label": "Rally the Royal Guard (+6 levies ready to deploy)",
					"effect": "final_guard",
				},
				{
					"id": &"amnesty",
					"label": "Proclaim Royal Amnesty (+15 farmers & calm unrest)",
					"effect": "royal_amnesty",
				},
			],
		}

	return {}

static func apply_choice(state: TurnState, choice_effect: String) -> String:
	if state == null or state.players.is_empty():
		return ""
	var p0: Dictionary = state.players[0]
	var owned: Array[NomeData] = MatchSimulator.get_owned_nomes(state, 0)

	match choice_effect:
		"troops":
			if not owned.is_empty():
				owned[0].troops += 4
				return "Royal levies reinforced %s (+4 troops)." % owned[0].display_name
		"granaries":
			p0["treasury"] = int(p0.get("treasury", 0)) + 20
			for n in owned:
				n.granary = mini(120, n.granary + 15)
			return "Royal granaries stocked (+20 gold, +15 granary across your realm)."
		"flood_canals":
			for n in owned:
				if n.is_nile_border:
					n.granary = mini(120, n.granary + 20)
			return "Flood canals enriched all Nile-border Nomes (+20 granary)."
		"gold_boost":
			p0["treasury"] = int(p0.get("treasury", 0)) + 18
			return "Desert scouts secured trade routes (+18 gold)."
		"punt_trade":
			p0["treasury"] = int(p0.get("treasury", 0)) + 30
			for n in owned:
				n.unrest = maxf(0.0, n.unrest - 0.15)
			return "Ships returned from Punt laden with myrrh (+30 gold, unrest eased)."
		"punt_levies":
			p0["reinforcements"] = int(p0.get("reinforcements", 0)) + 5
			return "Red Sea Guard mustered (+5 levies ready to deploy)."
		"monument_glory":
			p0["monuments"] = int(p0.get("monuments", 0)) + 1
			for n in owned:
				n.unrest = maxf(0.0, n.unrest - 0.25)
			return "Twin Obelisks rose at Karnak! Unrest plummeted across Egypt."
		"temple_tribute":
			p0["treasury"] = int(p0.get("treasury", 0)) + 25
			p0["reinforcements"] = int(p0.get("reinforcements", 0)) + 2
			return "Temples delivered tribute (+25 gold, +2 levies)."
		"final_guard":
			p0["reinforcements"] = int(p0.get("reinforcements", 0)) + 6
			return "The Royal Guard rallies for unification (+6 levies)."
		"royal_amnesty":
			for n in owned:
				n.farmers = mini(120, n.farmers + 15)
				n.unrest = maxf(0.0, n.unrest - 0.25)
			return "Royal amnesty restored farms (+15 farmers, unrest quelled)."
	return "Royal decree enacted."
