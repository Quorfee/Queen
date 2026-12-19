# res://sim/schema/nome_data.gd
class_name NomeData
extends Resource

enum Terrain { FERTILE_NILE, ARID_BORDER, OASIS, DELTA_MARSH, COAST, IMPASSABLE_DESERT, IMPASSABLE_SWAMP }

@export var id: StringName = &""
@export var display_name: String = ""
@export var axial_coord: Vector2i = Vector2i.ZERO # Hex axial (q, r)
@export var neighbors: Array[StringName] = []     # IDs only (avoids cyclic refs)

@export var terrain: Terrain = Terrain.ARID_BORDER
@export var is_nile_border: bool = false
@export var is_religious_site: bool = false
@export var border_nation_id: StringName = &""    # e.g., &"nubia", &"levant", or &""
@export var supplied_resource: StringName = &""   # e.g., &"cedar", &"gold"

@export var base_fertility: int = 10
@export var religious_value: int = 0
@export var raid_exposure: float = 0.0            # 0.0 to 1.0

# Runtime mutable state (lives on the duplicated match copy)
@export var owner_id: int = -1                    # -1 = neutral/unclaimed
@export var troops: int = 0
@export var farmers: int = 100
@export var granary: int = 50
@export var unrest: float = 0.0                   # 0.0 to 1.0
