# res://sim/adapters/storage_adapter.gd
class_name StorageAdapter
extends RefCounted

const DEFAULT_SAVE_PATH := "user://queen_autosave.tres"
const DEFAULT_LOG_PATH := "user://queen_turn_log.jsonl"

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

static func append_turn_log(entry: Dictionary, path: String = DEFAULT_LOG_PATH) -> Error:
	var mode := FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE
	var file := FileAccess.open(path, mode)
	if file == null:
		return FileAccess.get_open_error()
	file.seek_end()
	file.store_line(JSON.stringify(entry))
	file.close()
	return OK
