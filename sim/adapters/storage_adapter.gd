# res://sim/adapters/storage_adapter.gd
class_name StorageAdapter
extends RefCounted

## Local-first persistence adapter (user://) supporting Autosave (slot 0),
## 3 named campaign save slots (slots 1..3), and JSONL turn logs.

const DEFAULT_SAVE_PATH := "user://queen_autosave.tres"
const DEFAULT_LOG_PATH := "user://queen_turn_log.jsonl"
const SLOT_COUNT := 4 # 0 = Autosave, 1..3 = Manual Slots

static func slot_path(slot_idx: int) -> String:
	if slot_idx <= 0:
		return DEFAULT_SAVE_PATH
	return "user://queen_slot_%d.tres" % clampi(slot_idx, 1, 3)

static func slot_label(slot_idx: int) -> String:
	if slot_idx <= 0:
		return "Autosave"
	return "Slot %d" % clampi(slot_idx, 1, 3)

static func save_state(state: TurnState, path: String = DEFAULT_SAVE_PATH) -> Error:
	if state == null:
		return ERR_INVALID_PARAMETER
	return ResourceSaver.save(state, path)

static func load_state(path: String = DEFAULT_SAVE_PATH) -> TurnState:
	if not FileAccess.file_exists(path):
		return null
	var loaded := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
	if loaded is TurnState:
		return (loaded as TurnState).duplicate(true) as TurnState
	return null

static func has_save(path: String = DEFAULT_SAVE_PATH) -> bool:
	return FileAccess.file_exists(path)

static func delete_save(path: String = DEFAULT_SAVE_PATH) -> Error:
	if not FileAccess.file_exists(path):
		return OK
	return DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

static func save_slot(slot_idx: int, state: TurnState) -> Error:
	return save_state(state, slot_path(slot_idx))

static func load_slot(slot_idx: int) -> TurnState:
	return load_state(slot_path(slot_idx))

static func has_slot(slot_idx: int) -> bool:
	return has_save(slot_path(slot_idx))

static func delete_slot(slot_idx: int) -> Error:
	return delete_save(slot_path(slot_idx))

static func has_any_save() -> bool:
	for s in range(SLOT_COUNT):
		if has_slot(s):
			return true
	return false

static func list_save_slots() -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	for s in range(SLOT_COUNT):
		var exists := has_slot(s)
		var summary := "Empty"
		if exists:
			var st := load_slot(s)
			if st != null and not st.players.is_empty():
				var cur_idx := clampi(st.current_player_idx, 0, st.players.size() - 1)
				var p: Dictionary = st.players[cur_idx]
				var deity_name := "Ra"
				if p.get("deity", null) is DeityData:
					deity_name = (p["deity"] as DeityData).display_name
				var mode_tag := "Story" if st.is_story_mode else "Hotseat"
				var owned := MatchSimulator.get_owned_nomes(st, cur_idx).size()
				summary = "%s · Yr %d Wk %d · %s (%d Nomes)" % [mode_tag, st.year, st.week, deity_name, owned]
		entries.append({
			"slot": s,
			"label": slot_label(s),
			"exists": exists,
			"summary": summary,
		})
	return entries

static func append_turn_log(entry: Dictionary, path: String = DEFAULT_LOG_PATH) -> Error:
	var mode := FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE
	var file := FileAccess.open(path, mode)
	if file == null:
		return FileAccess.get_open_error()
	file.seek_end()
	file.store_line(JSON.stringify(entry))
	file.close()
	return OK
