# res://sim/adapters/settings_adapter.gd
class_name SettingsAdapter
extends RefCounted

## Local-first user preferences persisted via Godot ConfigFile (user://settings.cfg).
## Stores Light/Dark theme, SFX mute, AI turn replay speed, and onboarding state.

const DEFAULT_PATH := "user://settings.cfg"

enum AISpeed { NORMAL = 0, FAST = 1, INSTANT = 2 }

static func defaults() -> Dictionary:
	return {
		"dark_mode": true,
		"muted": false,
		"music": true,
		"haptics": true,
		"confirm_attack": true,
		"ai_speed": AISpeed.NORMAL,
		"tutorial_seen": false,
		"tips_seen": [],
	}

static func load_settings(path: String = DEFAULT_PATH) -> Dictionary:
	var data := defaults()
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return data
	data["dark_mode"] = bool(cfg.get_value("ui", "dark_mode", data["dark_mode"]))
	data["muted"] = bool(cfg.get_value("audio", "muted", data["muted"]))
	data["music"] = bool(cfg.get_value("audio", "music", data["music"]))
	data["haptics"] = bool(cfg.get_value("audio", "haptics", data["haptics"]))
	data["confirm_attack"] = bool(cfg.get_value("gameplay", "confirm_attack", data["confirm_attack"]))
	data["ai_speed"] = clampi(int(cfg.get_value("gameplay", "ai_speed", data["ai_speed"])), 0, 2)
	data["tutorial_seen"] = bool(cfg.get_value("gameplay", "tutorial_seen", data["tutorial_seen"]))
	var raw_tips: Variant = cfg.get_value("gameplay", "tips_seen", [])
	var tips: Array = []
	if raw_tips is Array:
		for t in raw_tips:
			tips.append(String(t))
	data["tips_seen"] = tips
	return data

static func save_settings(data: Dictionary, path: String = DEFAULT_PATH) -> Error:
	var cfg := ConfigFile.new()
	cfg.set_value("ui", "dark_mode", bool(data.get("dark_mode", true)))
	cfg.set_value("audio", "muted", bool(data.get("muted", false)))
	cfg.set_value("audio", "music", bool(data.get("music", true)))
	cfg.set_value("audio", "haptics", bool(data.get("haptics", true)))
	cfg.set_value("gameplay", "confirm_attack", bool(data.get("confirm_attack", true)))
	cfg.set_value("gameplay", "ai_speed", clampi(int(data.get("ai_speed", AISpeed.NORMAL)), 0, 2))
	cfg.set_value("gameplay", "tutorial_seen", bool(data.get("tutorial_seen", false)))
	var tips_out: Array = []
	var raw_out: Variant = data.get("tips_seen", [])
	if raw_out is Array:
		for t in raw_out:
			tips_out.append(String(t))
	cfg.set_value("gameplay", "tips_seen", tips_out)
	return cfg.save(path)

static func delete_settings(path: String = DEFAULT_PATH) -> Error:
	if not FileAccess.file_exists(path):
		return OK
	return DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

static func ai_step_delay(speed_idx: int) -> float:
	match speed_idx:
		AISpeed.FAST:
			return 0.18
		AISpeed.INSTANT:
			return 0.0
		_:
			return 0.45

static func ai_speed_label(speed_idx: int) -> String:
	match speed_idx:
		AISpeed.FAST:
			return "AI: 2x"
		AISpeed.INSTANT:
			return "AI: Inst"
		_:
			return "AI: 1x"
