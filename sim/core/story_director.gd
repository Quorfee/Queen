# res://sim/core/story_director.gd
class_name StoryDirector
extends RefCounted

## Deterministic Story Mode narrative & milestone engine for Queen Hatshepsut's reign.
## Evaluates TurnState to surface 8 historical royal decrees with meaningful strategic
## choices across military unification, diplomacy, Nile famines, and monumental works.

static func evaluate_pending_event(state: TurnState, seen_ids: Array[StringName]) -> Dictionary:
	if state == null or not state.is_story_mode or state.players.is_empty():
		return {}

	var p0: Dictionary = state.players[0]
	var owned: Array[NomeData] = MatchSimulator.get_owned_nomes(state, 0)
	var season: SeasonConfig.Season = DeityRegistry.season_for_week(state.week)
	var monuments: int = int(p0.get("monuments", 0))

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

	# 3. Memphis & Giza Apex control
	var holds_memphis: bool = (
		(state.nomes.has(&"memphis") and state.nomes[&"memphis"].owner_id == 0)
		or (state.nomes.has(&"giza") and state.nomes[&"giza"].owner_id == 0)
	)
	if holds_memphis and not (&"memphis_apex" in seen_ids):
		return {
			"id": &"memphis_apex",
			"title": "White Walls of Memphis",
			"body": "Your banners rise where the Nile splits into the Delta. Merchants and masons await your charter.",
			"choices": [
				{
					"id": &"memphis_garrison",
					"label": "Fortify the Apex (+4 troops at Memphis/Giza)",
					"effect": "memphis_garrison",
				},
				{
					"id": &"delta_tolls",
					"label": "Levy Delta Tolls (+28 gold, +10 farmers)",
					"effect": "delta_tolls",
				},
			],
		}

	# 4. Expedition to Punt when player controls Koptos, Red Sea Pass, or 7+ Nomes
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

	# 5. Obelisks of Karnak when player controls Thebes or builds a Monumental Work
	var holds_thebes: bool = state.nomes.has(&"thebes") and state.nomes[&"thebes"].owner_id == 0
	if (holds_thebes or monuments >= 1) and not (&"karnak_obelisks" in seen_ids):
		return {
			"id": &"karnak_obelisks",
			"title": "Obelisks of Karnak",
			"body": "Red granite from Aswan awaits carving in honor of the gods. A towering monument will echo for millennia.",
			"choices": [
				{
					"id": &"raise_obelisks",
					"label": "Raise Twin Obelisks (+1 Monument, -25% unrest everywhere)",
					"effect": "monument_glory",
				},
				{
					"id": &"tribute_coffer",
					"label": "Collect Temple Tribute (+25 gold, +2 levies)",
					"effect": "temple_tribute",
				},
			],
		}

	# 6. Gold of Kush & Nubia at First Cataract
	var holds_nubia: bool = (
		(state.nomes.has(&"elephantine") and state.nomes[&"elephantine"].owner_id == 0)
		or (state.nomes.has(&"philae") and state.nomes[&"philae"].owner_id == 0)
	)
	if holds_nubia and not (&"nubian_gold" in seen_ids):
		return {
			"id": &"nubian_gold",
			"title": "Gold of Kush & the First Cataract",
			"body": "Caravans from Nubia arrive at the river cataracts bearing river-gold and bowmen.",
			"choices": [
				{
					"id": &"kush_gold",
					"label": "Mint Nubian Gold (+32 gold for monuments & granaries)",
					"effect": "kush_gold",
				},
				{
					"id": &"medjay_scouts",
					"label": "Recruit Medjay Archers (+5 levies ready to deploy)",
					"effect": "punt_levies",
				},
			],
		}

	# 7. First Famine Resilience Decree
	if int(p0.get("famines", 0)) >= 1 and not (&"lean_shemu" in seen_ids):
		return {
			"id": &"lean_shemu",
			"title": "The Lean Years of Shemu",
			"body": "Low waters and wartime losses have emptied provincial silos. The people look to the throne for relief.",
			"choices": [
				{
					"id": &"open_silos",
					"label": "Open Royal Silos (+25 granary & +15 farmers across realm)",
					"effect": "famine_relief",
				},
				{
					"id": &"import_grain",
					"label": "Import Levantine Grain (+15 gold, +12 granary everywhere)",
					"effect": "import_grain",
				},
			],
		}

	# 8. Unification Prelude when reaching 15+ Nomes or 3+ Monuments
	if (owned.size() >= 15 or monuments >= 3) and not (&"two_lands_prelude" in seen_ids):
		return {
			"id": &"two_lands_prelude",
			"title": "Crown of the Two Lands in Sight",
			"body": "Rival nomarchs waver as your banners and monuments span the valley. One final push will unite Egypt.",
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
		"memphis_garrison":
			if state.nomes.has(&"memphis") and state.nomes[&"memphis"].owner_id == 0:
				state.nomes[&"memphis"].troops += 4
			elif state.nomes.has(&"giza") and state.nomes[&"giza"].owner_id == 0:
				state.nomes[&"giza"].troops += 4
			return "Fortified the Delta apex (+4 royal garrison troops)."
		"delta_tolls":
			p0["treasury"] = int(p0.get("treasury", 0)) + 28
			for n in owned:
				n.farmers = mini(120, n.farmers + 10)
			return "Delta merchants paid royal tolls (+28 gold, +10 farmers)."
		"punt_trade":
			p0["treasury"] = int(p0.get("treasury", 0)) + 30
			for n in owned:
				n.unrest = maxf(0.0, n.unrest - 0.15)
			return "Ships returned from Punt laden with myrrh (+30 gold, unrest eased)."
		"punt_levies":
			p0["reinforcements"] = int(p0.get("reinforcements", 0)) + 5
			return "Elite frontier guard mustered (+5 levies ready to deploy)."
		"monument_glory":
			p0["monuments"] = int(p0.get("monuments", 0)) + 1
			for n in owned:
				n.unrest = maxf(0.0, n.unrest - 0.25)
			return "Twin Obelisks rose at Karnak! (+1 Monument, unrest plummeted)."
		"temple_tribute":
			p0["treasury"] = int(p0.get("treasury", 0)) + 25
			p0["reinforcements"] = int(p0.get("reinforcements", 0)) + 2
			return "Temples delivered tribute (+25 gold, +2 levies)."
		"kush_gold":
			p0["treasury"] = int(p0.get("treasury", 0)) + 32
			return "Nubian river-gold filled the treasury (+32 gold)."
		"famine_relief":
			for n in owned:
				n.granary = mini(120, n.granary + 25)
				n.farmers = mini(120, n.farmers + 15)
				n.unrest = maxf(0.0, n.unrest - 0.15)
			return "Royal silos opened across Egypt (+25 granary, +15 farmers)."
		"import_grain":
			p0["treasury"] = int(p0.get("treasury", 0)) + 15
			for n in owned:
				n.granary = mini(120, n.granary + 12)
			return "Levantine grain ships docked (+15 gold, +12 granary everywhere)."
		"final_guard":
			p0["reinforcements"] = int(p0.get("reinforcements", 0)) + 6
			return "The Royal Guard rallies for unification (+6 levies)."
		"royal_amnesty":
			for n in owned:
				n.farmers = mini(120, n.farmers + 15)
				n.unrest = maxf(0.0, n.unrest - 0.25)
			return "Royal amnesty restored farms (+15 farmers, unrest quelled)."
	return "Royal decree enacted."
