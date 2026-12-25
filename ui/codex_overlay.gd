# res://ui/codex_overlay.gd
class_name CodexOverlay
extends ModalOverlay

## Reusable stepped Rules, Nile Seasons, and 12-Deity Codex modal.
## Embedded in both MainMenu and GameScreen so players can inspect game rules
## and every patron deity's exact modifiers at any time offline.

signal closed

@onready var _tab_rules_btn: Button = $CodexPanel/CodexVBox/TabsRow/TabRulesBtn
@onready var _tab_seasons_btn: Button = $CodexPanel/CodexVBox/TabsRow/TabSeasonsBtn
@onready var _tab_deities_btn: Button = $CodexPanel/CodexVBox/TabsRow/TabDeitiesBtn
@onready var _steps: SteppedText = $CodexPanel/CodexVBox/Steps
@onready var _close_btn: Button = $CodexPanel/CodexVBox/HeaderRow/CloseBtn

var _active_tab: int = 0

func _ready() -> void:
	super()
	_tab_rules_btn.pressed.connect(func() -> void: show_tab(0))
	_tab_seasons_btn.pressed.connect(func() -> void: show_tab(1))
	_tab_deities_btn.pressed.connect(func() -> void: show_tab(2))
	_close_btn.pressed.connect(_close)
	_steps.finished.connect(_close)
	show_tab(0)

func _close() -> void:
	visible = false
	closed.emit()

func open(tab_idx: int = 0) -> void:
	visible = true
	show_tab(tab_idx)

func show_tab(tab_idx: int) -> void:
	_active_tab = clampi(tab_idx, 0, 2)
	_tab_rules_btn.disabled = (_active_tab == 0)
	_tab_seasons_btn.disabled = (_active_tab == 1)
	_tab_deities_btn.disabled = (_active_tab == 2)

	match _active_tab:
		0:
			_steps.set_text(_build_rules_text())
		1:
			_steps.set_text(_build_seasons_text())
		2:
			_steps.set_text(_build_deities_text())

static func _build_rules_text() -> String:
	var text := (
		"GOAL — THREE PATHS TO THE DOUBLE CROWN\n"
		+ "• Military Unification: Control 24 of the 42 playable Nomes.\n"
		+ "• Monumental Works: Raise 5 Monuments while holding 4+ Sacred Sites (◆/▲).\n"
		+ "• Elimination: Be the last Pharaoh standing along the Nile.\n\n"
		+ "TURN FLOW\n"
		+ "1. Deploy Levies: Tap your Nome (your Roman Sigil) and tap +1 Levy or All Levies.\n"
		+ "2. Attack (2-Tap Safe): With your Nome selected (2+ troops), tap a pulsing enemy/neutral neighbor once to inspect live win odds and arm the target, then tap again to strike (toggle 2-Tap / 1-Tap anytime). Use Attack: Max / Half / Safe to size your force.\n"
		+ "3. Fortify (1/turn): Toggle Fortify to shift troops to an adjacent friendly Nome.\n"
		+ "4. Build & Diplomacy: Expand Granaries to guard against famine, raise Monuments on Sacred Sites to calm unrest and earn levies, or forge Open/Stealth Pacts on Border Nomes (□).\n"
		+ "5. End Turn & Round Recap: Remaining seats act and the Nile calendar advances 1 week; a Round Recap summarizes rival captures, raids, and revolts.\n\n"
		+ "MODES & RECORDS\n"
		+ "• Skirmish Presets: Standard (24 Nomes), Blitz (18 Nomes / 4 Monuments, 32g start), or Shattered Kingdom (all 42 Nomes contested from Turn 1; Defend bonuses capped at +1).\n"
		+ "• Turn Order: In Hotseat, the 2nd, 3rd, and 4th Pharaohs start with +2, +3, and +4 troops in their capital to offset moving later.\n"
		+ "• Daily Royal Challenge & Royal Seals: Offline calendar-seeded campaign with rotating featured Patron Deity, streak tracking, and 10 unlockable Royal Seals in Hall of Pharaohs.\n\n"
		+ "MAP SYMBOLS\n"
		+ "• ▲ Pyramid   ·   ◆ Sacred Site   ·   ~ Port\n"
		+ "• □ Border Nome   ·   ● Low Grain\n"
		+ "• Pinch, or tap + and −, to zoom. Drag to move the map, and tap Fit to see all of it."
	)
	if OS.has_feature("mobile"):
		return text
	return text + (
		"\n\nDESKTOP KEYBOARD SHORTCUTS\n"
		+ "• N: Next Front   ·   H: Advisor Hint   ·   M: Map Layer   ·   F: Fortify   ·   U: Undo Levy\n"
		+ "• I: Intel / Territory History   ·   C: Royal Codex   ·   Enter: End Turn\n"
		+ "• + / −: Zoom Map   ·   0: Fit Map   ·   Esc: Disarm Target / Close Modal"
	)

static func _build_seasons_text() -> String:
	return (
		"THE THREE SEASONS OF THE NILE (52 WEEKS / YEAR)\n\n"
		+ "• AKHET — Inundation (Weeks 1–17)\n"
		+ "  Flooded Nile borders LOCK outgoing marches and fortifications from Nile Nomes, while depositing fertile black silt (+Granary). Each Year's Akhet rolls a historic Nile Flood Omen: High Flood (rich silt & safer harvests), Normal Nile, or Low Nile (lean silt & higher Shemu famine risk).\n\n"
		+ "• PERET — Growth (Weeks 18–34)\n"
		+ "  Floodwaters recede and Nile crossings reopen. Farmhands recover swiftly in Nomes with healthy granaries (30+).\n\n"
		+ "• SHEMU — Harvest & Campaigning (Weeks 35–52)\n"
		+ "  Peak campaign levies (×1.25), but battles in fertile Nomes kill farmers and drain silos. At Weeks 44 & 52, stressed Nomes risk FAMINE; at Weeks 40 & 48, unpact'd border Nomes risk FRONTIER RAIDS.\n\n"
		+ "BORDER RESOURCES & DIPLOMACY\n"
		+ "• Gold (Au): +3 gold/turn per Nome (up to +6).   • Cedar (Cd): −15% Granary & Monument cost.\n"
		+ "• Copper (Cu): +1 troop levy/turn.   • Luxuries (In/My/Nt/Iv/Ol/Tq): Calm empire unrest weekly.\n"
		+ "• Open Trade Pact (10g): Safe +1 Levy, +1 Defense, & raid immunity with that neighbor.\n"
		+ "• Stealth Pact (14g): +1 Levy, +1 Attack, & raid immunity, but rolls covert exposure risk each turn.\n"
		+ "• Counter-Intel Scout (8g, in Intel): Unmasks rival Stealth Pacts (strongest under Ma'at & Thoth) for +4g prestige and heavy rival unrest.\n"
		+ "• Breaking Pacts & Unrest: Breaking a pact sparks border unrest (condemned harshly if a rival serves Ma'at). Nomes at 85%+ unrest risk REVOLT (troop desertion & tax loss); calm unrest with Granaries, Monuments, Luxuries, Hathor, or Ma'at."
	)

static func _build_deities_text() -> String:
	var deities := DeityRegistry.load_all_deities()
	var lines: Array[String] = ["THE TWELVE PATRON DEITIES\n"]
	for d_id in DeityRegistry.DEITY_ORDER:
		var d: DeityData = deities.get(d_id, null)
		if d == null:
			continue
		var ai_title: String = String(AIController.get_deity_personality(d.id)["title"])
		lines.append("• %s [%s] — %s\n  Levies %+d · Attack %+d · Defence %+d · Rerolls %d\n  Cost ×%.2f · Recovery ×%.2f · Risk ×%.2f · Stealth ×%.2f" % [
			d.display_name, ai_title, d.lore_summary,
			d.replenish_roll_mod, d.attack_roll_mod, d.defend_roll_mod, d.rerolls_per_turn,
			d.improvement_cost_mult, d.farmer_recovery_mult, d.catastrophe_risk_mult, d.stealth_exposure_mult
		])
	return "\n".join(lines)
