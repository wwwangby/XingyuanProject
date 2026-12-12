extends Node
## 存档：GameState + TimeManager + EventManager + StatusEffectManager 序列化为 save.json。
## 落盘路径由 autoload/Storage 决定：默认 user://，当本机禁写 AppData 时自动回落 res://user_data。

const SAVE_REL := "save.json"


func save_game() -> bool:
	var payload := {
		"version": 1,
		"timestamp": Time.get_datetime_dict_from_system(),
		"game_state": GameState.to_dict(),
		"time": TimeManager.to_dict(),
		"events": EventManager.to_dict(),
		"status_effects": StatusEffectManager.to_dict()
	}
	if not Storage.write_text(SAVE_REL, JSON.stringify(payload, "\t")):
		push_error("SaveManager: 无法写入存档 " + Storage.path(SAVE_REL))
		return false
	print("[SaveManager] 已保存 ", Storage.display(SAVE_REL))
	return true


func load_game() -> bool:
	if not Storage.exists(SAVE_REL):
		push_warning("SaveManager: 存档不存在 " + Storage.display(SAVE_REL))
		return false
	var parsed: Variant = JSON.parse_string(Storage.read_text(SAVE_REL))
	if not (parsed is Dictionary):
		push_error("SaveManager: 存档解析失败")
		return false
	GameState.from_dict(_dget(parsed, "game_state", {}))
	TimeManager.from_dict(_dget(parsed, "time", {}))
	EventManager.from_dict(_dget(parsed, "events", {}))
	StatusEffectManager.from_dict(_dget(parsed, "status_effects", {}))
	print("[SaveManager] 已读取 ", Storage.display(SAVE_REL))
	return true


func has_save() -> bool:
	return Storage.exists(SAVE_REL)


func delete_save() -> bool:
	return Storage.remove(SAVE_REL)


func _dget(dict: Variant, key: Variant, fallback: Variant = null) -> Variant:
	if dict is Dictionary and dict.has(key):
		return dict[key]
	return fallback
