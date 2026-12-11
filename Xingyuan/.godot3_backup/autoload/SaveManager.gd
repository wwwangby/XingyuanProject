extends Node
## 存档（第 6 节）：序列化 GameState + TimeManager + EventManager + StatusEffectManager
## 为 JSON，存 user://save.json。

const SAVE_PATH = "user://save.json"

func save_game():
	var payload = {
		"version": 1,
		"timestamp": OS.get_datetime(),
		"game_state": GameState.to_dict(),
		"time": TimeManager.to_dict(),
		"events": EventManager.to_dict(),
		"status_effects": StatusEffectManager.to_dict()
	}
	var file = File.new()
	if file.open(SAVE_PATH, File.WRITE) != OK:
		push_error("SaveManager: 无法写入存档 " + SAVE_PATH)
		return false
	file.store_string(JSON.print(payload, "\t"))
	file.close()
	print("[SaveManager] 已保存 ", SAVE_PATH)
	return true

func load_game():
	var file = File.new()
	if not file.file_exists(SAVE_PATH):
		push_warning("SaveManager: 存档不存在 " + SAVE_PATH)
		return false
	if file.open(SAVE_PATH, File.READ) != OK:
		push_error("SaveManager: 无法读取存档 " + SAVE_PATH)
		return false
	var text = file.get_as_text()
	file.close()
	var parsed = parse_json(text)
	if parsed == null or not (parsed is Dictionary):
		push_error("SaveManager: 存档解析失败")
		return false
	GameState.from_dict(_dget(parsed, "game_state", {}))
	TimeManager.from_dict(_dget(parsed, "time", {}))
	EventManager.from_dict(_dget(parsed, "events", {}))
	StatusEffectManager.from_dict(_dget(parsed, "status_effects", {}))
	print("[SaveManager] 已读取 ", SAVE_PATH)
	return true

func has_save():
	var file = File.new()
	return file.file_exists(SAVE_PATH)

func _dget(dict, key, fallback = null):
	if dict is Dictionary and dict.has(key):
		return dict[key]
	return fallback
