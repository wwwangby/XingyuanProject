extends Node
## 存档：GameState + TimeManager + EventManager + StatusEffectManager 序列化到 user://save.json。

const SAVE_PATH := "user://save.json"

func save_game() -> bool:
	var payload := {
		"version": 1,
		"timestamp": Time.get_datetime_dict_from_system(),
		"game_state": GameState.to_dict(),
		"time": TimeManager.to_dict(),
		"events": EventManager.to_dict(),
		"status_effects": StatusEffectManager.to_dict()
	}
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_error("SaveManager: 无法写入存档 %s (%s)" % [SAVE_PATH, error_string(FileAccess.get_open_error())])
		return false
	file.store_string(JSON.stringify(payload, "\t"))
	file.close()
	print("[SaveManager] 已保存 ", SAVE_PATH)
	return true

func load_game() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		push_warning("SaveManager: 存档不存在 " + SAVE_PATH)
		return false
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		push_error("SaveManager: 无法读取存档 " + SAVE_PATH)
		return false
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if not (parsed is Dictionary):
		push_error("SaveManager: 存档解析失败")
		return false
	GameState.from_dict(_dget(parsed, "game_state", {}))
	TimeManager.from_dict(_dget(parsed, "time", {}))
	EventManager.from_dict(_dget(parsed, "events", {}))
	StatusEffectManager.from_dict(_dget(parsed, "status_effects", {}))
	print("[SaveManager] 已读取 ", SAVE_PATH)
	return true

func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)

func _dget(dict: Variant, key: Variant, fallback: Variant = null) -> Variant:
	if dict is Dictionary and dict.has(key):
		return dict[key]
	return fallback