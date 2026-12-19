# res://sim/schema/season_config.gd
class_name SeasonConfig
extends Resource

enum Season { AKHET, PERET, SHEMU } # Inundation, Growth, Harvest

@export var season: Season = Season.AKHET
@export var start_week: int = 1      # e.g., 1..17 Akhet, 18..34 Peret, 35..52 Shemu
@export var end_week: int = 17
@export var nile_march_allowed: bool = false
@export var nile_fertility_yield_mult: float = 1.5
@export var farmer_regen_rate: float = 0.0
@export var campaign_levy_mult: float = 1.0
