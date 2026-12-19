# res://sim/schema/stealth_pact.gd
class_name StealthPact
extends Resource

enum PactType { OPEN_TRADE, MUTUAL_DEFENSE, COVERT_SMUGGLE, PROXY_RAID, BRIBED_GARRISON }

@export var id: StringName = &""
@export var faction_id: int = -1           # Human or AI player index (0..3)
@export var border_nation_id: StringName = &""
@export var type: PactType = PactType.OPEN_TRADE
@export var is_stealth: bool = false
@export var is_exposed: bool = false
@export var turns_active: int = 0
@export var exposure_chance_per_turn: float = 0.10

# Active stat adjustments until destroyed/exposed
@export var troop_replenish_bonus: int = 0
@export var attack_mod: int = 0
@export var defend_mod: int = 0
@export var resource_bonus: StringName = &""
