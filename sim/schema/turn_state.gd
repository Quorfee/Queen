# res://sim/schema/turn_state.gd
class_name TurnState
extends Resource

@export var rng_seed: int = 42
@export var week: int = 1                  # 1..52 wrapping annually
@export var year: int = 1
@export var current_player_idx: int = 0
@export var is_story_mode: bool = false

@export var nomes: Dictionary = {}         # StringName -> NomeData
@export var players: Array[Dictionary] = []# {id, is_ai, difficulty, deity: DeityData, treasury, ...}
@export var pacts: Array[StealthPact] = []
@export var active_clues: Array[String] = [] # Surfaced rumor strings before stealth exposure
