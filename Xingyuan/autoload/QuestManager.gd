extends Node
## 数据驱动的新手引导/任务运行时。任务完成度只读 GameState.flags，因此天然随存档恢复。

signal quest_changed(step_id: String)

const QUEST_PATH := "res://data/game/quests.json"

var quest: Dictionary = {}


func _ready() -> void:
	load_quest()
	GameState.flag_changed.connect(_on_flag_changed)
	GameState.runtime_reset.connect(_on_runtime_reset)


func _on_runtime_reset() -> void:
	quest_changed.emit(str(get_current_step().get("id", "")))


func load_quest() -> void:
	if not FileAccess.file_exists(QUEST_PATH):
		push_warning("QuestManager: 缺少 " + QUEST_PATH)
		quest = {}
		return
	var file := FileAccess.open(QUEST_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	quest = parsed if parsed is Dictionary else {}


func get_steps() -> Array:
	var steps: Variant = quest.get("steps", [])
	return steps if steps is Array else []


func get_current_step() -> Dictionary:
	for step in get_steps():
		if not (step is Dictionary):
			continue
		var flag := str(step.get("flag", ""))
		if flag == "" or not bool(GameState.get_flag(flag, false)):
			return step
	return {}


func get_step_index(step_id: String) -> int:
	var steps := get_steps()
	for i in range(steps.size()):
		if steps[i] is Dictionary and str(steps[i].get("id", "")) == step_id:
			return i
	return -1


func get_completed_count() -> int:
	var count := 0
	for step in get_steps():
		if step is Dictionary and bool(GameState.get_flag(str(step.get("flag", "")), false)):
			count += 1
	return count


func is_complete() -> bool:
	return not get_steps().is_empty() and get_current_step().is_empty()


func get_target_for_map(map_id: String) -> Variant:
	var step := get_current_step()
	if step.is_empty() or str(step.get("map", "")) != map_id:
		return null
	var target: Variant = step.get("target", [])
	if target is Array and target.size() >= 2:
		return Vector2(float(target[0]), float(target[1]))
	return null


func get_objective_text() -> String:
	if quest.is_empty():
		return "自由探索"
	if is_complete():
		return str(quest.get("complete_text", "自由探索 · 寻找七颗星的线索"))
	var step := get_current_step()
	return str(step.get("text", "继续探索"))


func _on_flag_changed(_flag: String, _value: Variant) -> void:
	quest_changed.emit(str(get_current_step().get("id", "")))
