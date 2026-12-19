# res://sim/core/board_generator.gd
class_name BoardGenerator
extends RefCounted

## Canonical 42-Nome Ancient Egypt hex board + 6 impassable terrain blockers.
## Uses pointy-top axial hex coordinates (q, r) with North (Delta/Coast) at r=0
## and South (First Cataract / Nubia) at r=11.

const AXIAL_DIRS: Array[Vector2i] = [
	Vector2i(1, 0),
	Vector2i(-1, 0),
	Vector2i(0, 1),
	Vector2i(0, -1),
	Vector2i(1, -1),
	Vector2i(-1, 1),
]

## Starting quadrant clusters (each cluster contains 3 adjacent playable Nomes)
## balanced across North-West Delta, North-East Delta, Middle Nile, and Upper Nile.
const START_CLUSTERS: Array[Array] = [
	[&"sais", &"buto", &"canopus"],
	[&"tanis", &"bubastis", &"avaris"],
	[&"hermopolis", &"akhetaten", &"oxyrhynchus"],
	[&"thebes", &"dendera", &"edfu"],
]

static func build_board() -> Dictionary:
	var specs: Array[Dictionary] = _get_board_specs()
	var nomes: Dictionary = {}
	var coord_to_id: Dictionary = {}

	for spec in specs:
		var nome := NomeData.new()
		nome.id = spec["id"]
		nome.display_name = spec["name"]
		nome.axial_coord = spec["coord"]
		nome.terrain = spec["terrain"]
		nome.is_nile_border = spec.get("nile", false)
		nome.is_religious_site = spec.get("religious", false)
		nome.border_nation_id = spec.get("border", &"")
		nome.supplied_resource = spec.get("resource", &"")
		nome.base_fertility = spec.get("fertility", 10)
		nome.religious_value = spec.get("rel_val", 0)
		nome.raid_exposure = spec.get("raid", 0.0)
		nome.owner_id = -1

		if is_impassable(nome):
			nome.troops = 0
			nome.farmers = 0
			nome.granary = 0
		else:
			nome.troops = 2
			nome.farmers = 70 + int(nome.base_fertility * 1.5)
			nome.granary = 45 + nome.base_fertility

		nomes[nome.id] = nome
		coord_to_id[nome.axial_coord] = nome.id

	# Wire symmetric hex adjacencies using axial neighbor vectors.
	for nome_id in nomes:
		var nome: NomeData = nomes[nome_id]
		var adj: Array[StringName] = []
		for dir in AXIAL_DIRS:
			var n_coord: Vector2i = nome.axial_coord + dir
			if coord_to_id.has(n_coord):
				adj.append(coord_to_id[n_coord])
		nome.neighbors = adj

	return nomes

static func is_impassable(nome: NomeData) -> bool:
	return nome.terrain == NomeData.Terrain.IMPASSABLE_DESERT or nome.terrain == NomeData.Terrain.IMPASSABLE_SWAMP

static func get_playable_ids(nomes: Dictionary) -> Array[StringName]:
	var ids: Array[StringName] = []
	for nome_id in nomes:
		var nome: NomeData = nomes[nome_id]
		if not is_impassable(nome):
			ids.append(nome_id)
	return ids

static func _get_board_specs() -> Array[Dictionary]:
	var T := NomeData.Terrain
	return [
		# --- Row 0: Mediterranean Coast & Outer Delta (6 playable) ---
		{"id": &"taposiris", "name": "Taposiris", "coord": Vector2i(-3, 0), "terrain": T.COAST, "border": &"libya", "resource": &"olive", "fertility": 10, "raid": 0.25},
		{"id": &"canopus", "name": "Canopus", "coord": Vector2i(-2, 0), "terrain": T.COAST, "nile": true, "border": &"phoenicia", "resource": &"cedar", "fertility": 14, "raid": 0.15},
		{"id": &"buto", "name": "Buto", "coord": Vector2i(-1, 0), "terrain": T.DELTA_MARSH, "nile": true, "religious": true, "rel_val": 4, "fertility": 16, "raid": 0.10},
		{"id": &"mendes", "name": "Mendes", "coord": Vector2i(0, 0), "terrain": T.COAST, "nile": true, "border": &"phoenicia", "resource": &"cedar", "fertility": 15, "raid": 0.15},
		{"id": &"tanis", "name": "Tanis", "coord": Vector2i(1, 0), "terrain": T.DELTA_MARSH, "nile": true, "religious": true, "rel_val": 4, "fertility": 16, "raid": 0.15},
		{"id": &"pelusium", "name": "Pelusium", "coord": Vector2i(2, 0), "terrain": T.COAST, "border": &"levant", "resource": &"cedar", "fertility": 11, "raid": 0.30},

		# --- Row 1: Upper Delta (5 playable + 1 impassable swamp) ---
		{"id": &"mareotis", "name": "Mareotis", "coord": Vector2i(-3, 1), "terrain": T.ARID_BORDER, "border": &"libya", "resource": &"ivory", "fertility": 9, "raid": 0.25},
		{"id": &"sais", "name": "Sais", "coord": Vector2i(-2, 1), "terrain": T.DELTA_MARSH, "nile": true, "religious": true, "rel_val": 5, "fertility": 18, "raid": 0.05},
		{"id": &"swamp_papyrus", "name": "Papyrus Marshes", "coord": Vector2i(-1, 1), "terrain": T.IMPASSABLE_SWAMP, "fertility": 0},
		{"id": &"busiris", "name": "Busiris", "coord": Vector2i(0, 1), "terrain": T.FERTILE_NILE, "nile": true, "religious": true, "rel_val": 4, "fertility": 19, "raid": 0.05},
		{"id": &"bubastis", "name": "Bubastis", "coord": Vector2i(1, 1), "terrain": T.DELTA_MARSH, "nile": true, "religious": true, "rel_val": 5, "fertility": 17, "raid": 0.10},
		{"id": &"avaris", "name": "Avaris", "coord": Vector2i(2, 1), "terrain": T.ARID_BORDER, "border": &"levant", "resource": &"copper", "fertility": 12, "raid": 0.30},

		# --- Row 2: Inner Delta (5 playable + 1 impassable swamp) ---
		{"id": &"wadi_natrun", "name": "Wadi Natrun", "coord": Vector2i(-3, 2), "terrain": T.OASIS, "border": &"libya", "resource": &"natron", "fertility": 12, "raid": 0.20},
		{"id": &"letopolis", "name": "Letopolis", "coord": Vector2i(-2, 2), "terrain": T.FERTILE_NILE, "nile": true, "fertility": 18, "raid": 0.05},
		{"id": &"athribis", "name": "Athribis", "coord": Vector2i(-1, 2), "terrain": T.FERTILE_NILE, "nile": true, "fertility": 19, "raid": 0.05},
		{"id": &"swamp_bitter", "name": "Bitter Marshes", "coord": Vector2i(0, 2), "terrain": T.IMPASSABLE_SWAMP, "fertility": 0},
		{"id": &"heliopolis", "name": "Heliopolis", "coord": Vector2i(1, 2), "terrain": T.FERTILE_NILE, "nile": true, "religious": true, "rel_val": 7, "fertility": 17, "raid": 0.08},
		{"id": &"wadi_tumilat", "name": "Wadi Tumilat", "coord": Vector2i(2, 2), "terrain": T.ARID_BORDER, "border": &"levant", "resource": &"copper", "fertility": 10, "raid": 0.28},

		# --- Row 3: Apex of the Delta / Memphis (4 playable + 1 impassable desert) ---
		{"id": &"desert_qattara", "name": "Qattara Dunes", "coord": Vector2i(-3, 3), "terrain": T.IMPASSABLE_DESERT, "fertility": 0},
		{"id": &"giza", "name": "Giza", "coord": Vector2i(-2, 3), "terrain": T.FERTILE_NILE, "nile": true, "religious": true, "rel_val": 6, "fertility": 16, "raid": 0.05},
		{"id": &"memphis", "name": "Memphis", "coord": Vector2i(-1, 3), "terrain": T.FERTILE_NILE, "nile": true, "religious": true, "rel_val": 8, "fertility": 20, "raid": 0.05},
		{"id": &"tura", "name": "Tura", "coord": Vector2i(0, 3), "terrain": T.ARID_BORDER, "fertility": 11, "raid": 0.12},
		{"id": &"sinai_gate", "name": "Sinai Gate", "coord": Vector2i(1, 3), "terrain": T.ARID_BORDER, "border": &"levant", "resource": &"turquoise", "fertility": 9, "raid": 0.32},

		# --- Row 4: Fayum & Northern Valley (3 playable) ---
		{"id": &"bahariya", "name": "Bahariya Oasis", "coord": Vector2i(-4, 4), "terrain": T.OASIS, "border": &"libya", "resource": &"incense", "fertility": 13, "raid": 0.22},
		{"id": &"fayum", "name": "Fayum", "coord": Vector2i(-3, 4), "terrain": T.OASIS, "nile": true, "fertility": 20, "raid": 0.05},
		{"id": &"herakleopolis", "name": "Herakleopolis", "coord": Vector2i(-2, 4), "terrain": T.FERTILE_NILE, "nile": true, "religious": true, "rel_val": 4, "fertility": 18, "raid": 0.06},

		# --- Row 5: Middle Egypt North (3 playable + 1 impassable desert) ---
		{"id": &"desert_sand_sea", "name": "Great Sand Sea", "coord": Vector2i(-4, 5), "terrain": T.IMPASSABLE_DESERT, "fertility": 0},
		{"id": &"oxyrhynchus", "name": "Oxyrhynchus", "coord": Vector2i(-3, 5), "terrain": T.FERTILE_NILE, "nile": true, "fertility": 18, "raid": 0.05},
		{"id": &"cynopolis", "name": "Cynopolis", "coord": Vector2i(-2, 5), "terrain": T.FERTILE_NILE, "nile": true, "fertility": 17, "raid": 0.06},
		{"id": &"aphroditopolis", "name": "Aphroditopolis", "coord": Vector2i(-1, 5), "terrain": T.ARID_BORDER, "fertility": 11, "raid": 0.14},

		# --- Row 6: Hermopolis & Amarna (4 playable) ---
		{"id": &"farafra", "name": "Farafra Oasis", "coord": Vector2i(-5, 6), "terrain": T.OASIS, "border": &"libya", "resource": &"incense", "fertility": 12, "raid": 0.24},
		{"id": &"hermopolis", "name": "Hermopolis", "coord": Vector2i(-4, 6), "terrain": T.FERTILE_NILE, "nile": true, "religious": true, "rel_val": 6, "fertility": 19, "raid": 0.05},
		{"id": &"akhetaten", "name": "Akhetaten", "coord": Vector2i(-3, 6), "terrain": T.FERTILE_NILE, "nile": true, "religious": true, "rel_val": 5, "fertility": 17, "raid": 0.06},
		{"id": &"red_sea_pass", "name": "Red Sea Pass", "coord": Vector2i(-2, 6), "terrain": T.COAST, "border": &"punt", "resource": &"myrrh", "fertility": 10, "raid": 0.20},

		# --- Row 7: Lycopolis & Abydos (3 playable + 1 impassable desert) ---
		{"id": &"lycopolis", "name": "Lycopolis", "coord": Vector2i(-5, 7), "terrain": T.ARID_BORDER, "fertility": 12, "raid": 0.12},
		{"id": &"thinis", "name": "Thinis", "coord": Vector2i(-4, 7), "terrain": T.FERTILE_NILE, "nile": true, "fertility": 18, "raid": 0.05},
		{"id": &"abydos", "name": "Abydos", "coord": Vector2i(-3, 7), "terrain": T.FERTILE_NILE, "nile": true, "religious": true, "rel_val": 7, "fertility": 17, "raid": 0.05},
		{"id": &"desert_red_crags", "name": "Red Sea Crags", "coord": Vector2i(-2, 7), "terrain": T.IMPASSABLE_DESERT, "fertility": 0},

		# --- Row 8: Dendera & Koptos (3 playable) ---
		{"id": &"dakhla", "name": "Dakhla Oasis", "coord": Vector2i(-6, 8), "terrain": T.OASIS, "border": &"libya", "resource": &"ivory", "fertility": 13, "raid": 0.22},
		{"id": &"dendera", "name": "Dendera", "coord": Vector2i(-5, 8), "terrain": T.FERTILE_NILE, "nile": true, "religious": true, "rel_val": 6, "fertility": 19, "raid": 0.05},
		{"id": &"koptos", "name": "Koptos", "coord": Vector2i(-4, 8), "terrain": T.FERTILE_NILE, "nile": true, "border": &"punt", "resource": &"gold", "fertility": 16, "raid": 0.12},

		# --- Row 9: Thebes Heartland (2 playable + 1 impassable desert) ---
		{"id": &"desert_gilf", "name": "Gilf Wastes", "coord": Vector2i(-6, 9), "terrain": T.IMPASSABLE_DESERT, "fertility": 0},
		{"id": &"kharga", "name": "Kharga Oasis", "coord": Vector2i(-5, 9), "terrain": T.OASIS, "border": &"libya", "resource": &"incense", "fertility": 13, "raid": 0.20},
		{"id": &"thebes", "name": "Thebes", "coord": Vector2i(-4, 9), "terrain": T.FERTILE_NILE, "nile": true, "religious": true, "rel_val": 9, "fertility": 20, "raid": 0.05},

		# --- Row 10: Upper Valley South (2 playable) ---
		{"id": &"edfu", "name": "Edfu", "coord": Vector2i(-5, 10), "terrain": T.FERTILE_NILE, "nile": true, "religious": true, "rel_val": 6, "fertility": 17, "raid": 0.08},
		{"id": &"kom_ombo", "name": "Kom Ombo", "coord": Vector2i(-4, 10), "terrain": T.FERTILE_NILE, "nile": true, "religious": true, "rel_val": 5, "fertility": 16, "raid": 0.10},

		# --- Row 11: First Cataract & Nubian Frontier (2 playable) ---
		{"id": &"elephantine", "name": "Elephantine", "coord": Vector2i(-5, 11), "terrain": T.FERTILE_NILE, "nile": true, "border": &"nubia", "resource": &"gold", "fertility": 14, "raid": 0.25},
		{"id": &"philae", "name": "Philae", "coord": Vector2i(-4, 11), "terrain": T.FERTILE_NILE, "nile": true, "religious": true, "rel_val": 7, "border": &"nubia", "resource": &"gold", "fertility": 13, "raid": 0.28},
	]
