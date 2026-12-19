# res://sim/core/deity_registry.gd
class_name DeityRegistry
extends RefCounted

const DEITY_ORDER: Array[StringName] = [
	&"ra", &"amun", &"osiris", &"isis",
	&"horus", &"anubis", &"seth", &"thoth",
	&"hathor", &"maat", &"sekhmet", &"bastet",
]

const DEITY_PATHS := {
	&"ra": "res://sim/data/deities/ra.tres",
	&"amun": "res://sim/data/deities/amun.tres",
	&"osiris": "res://sim/data/deities/osiris.tres",
	&"isis": "res://sim/data/deities/isis.tres",
	&"horus": "res://sim/data/deities/horus.tres",
	&"anubis": "res://sim/data/deities/anubis.tres",
	&"seth": "res://sim/data/deities/seth.tres",
	&"thoth": "res://sim/data/deities/thoth.tres",
	&"hathor": "res://sim/data/deities/hathor.tres",
	&"maat": "res://sim/data/deities/maat.tres",
	&"sekhmet": "res://sim/data/deities/sekhmet.tres",
	&"bastet": "res://sim/data/deities/bastet.tres",
}

const SEASON_PATHS := {
	SeasonConfig.Season.AKHET: "res://sim/data/seasons/akhet.tres",
	SeasonConfig.Season.PERET: "res://sim/data/seasons/peret.tres",
	SeasonConfig.Season.SHEMU: "res://sim/data/seasons/shemu.tres",
}

static func load_all_deities() -> Dictionary:
	var result: Dictionary = {}
	for deity_id in DEITY_ORDER:
		var res := load(DEITY_PATHS[deity_id]) as DeityData
		if res != null:
			result[deity_id] = res
	return result

static func instantiate_deity(deity_id: StringName) -> DeityData:
	if not DEITY_PATHS.has(deity_id):
		return null
	var template := load(DEITY_PATHS[deity_id]) as DeityData
	if template == null:
		return null
	# Never mutate shared .tres templates at runtime
	return template.duplicate(true) as DeityData

static func load_seasons() -> Dictionary:
	var result: Dictionary = {}
	for season_key in SEASON_PATHS:
		var res := load(SEASON_PATHS[season_key]) as SeasonConfig
		if res != null:
			result[season_key] = res
	return result

static func season_for_week(week: int) -> SeasonConfig.Season:
	if week <= 17:
		return SeasonConfig.Season.AKHET
	if week <= 34:
		return SeasonConfig.Season.PERET
	return SeasonConfig.Season.SHEMU

static func season_name(season: SeasonConfig.Season) -> String:
	match season:
		SeasonConfig.Season.AKHET:
			return "Akhet (Inundation)"
		SeasonConfig.Season.PERET:
			return "Peret (Growth)"
		SeasonConfig.Season.SHEMU:
			return "Shemu (Harvest)"
	return "Unknown"
