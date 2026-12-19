# res://sim/schema/deity_data.gd
class_name DeityData
extends Resource

@export var id: StringName = &""
@export var display_name: String = ""
@export_multiline var lore_summary: String = ""

# Core roll modifiers (applied as flat adjust or reroll allowance)
@export var replenish_roll_mod: int = 0
@export var attack_roll_mod: int = 0
@export var defend_roll_mod: int = 0
@export var rerolls_per_turn: int = 0

# Strategic bias multipliers (1.0 = baseline)
@export var improvement_cost_mult: float = 1.0
@export var farmer_recovery_mult: float = 1.0
@export var catastrophe_risk_mult: float = 1.0
@export var stealth_exposure_mult: float = 1.0
