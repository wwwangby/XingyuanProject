extends Node
## 事件调度器：进入新场景 / 时段跳转 / 状态变化 / 对话结束四个时机重新扫描 events.json。
## 条件判断走 type -> 函数字典分发，新增条件类型只改 CONDITION_HANDLERS 不改扫描逻辑。

signal event_fired(event_id, dialogue_id)
signal scan_finished(candidate_count)

const PRIORITY_MAIN := 100
const PRIORITY_CHAR := 50
const PRIORITY_AMBIENT := 10

const CONDITION_HANDLERS := {
	"has_status": "_cond_has_status", "not_status": "_cond_not_status",
	"time_slot": "_cond_time_slot", "chapter": "_cond_chapter",
	"flag": "_cond_flag", "not_flag": "_cond_not_flag", "route": "_cond_route",
	"scene": "_cond_scene", "has_item": "_cond_has_item", "stat": "_cond_stat",
	"affection": "_cond_affection", "trust": "_cond_trust",
	"buff_level": "_cond_buff_level"
}

var current_scene_id := ""
var fired: Dictionary = {}
var _recent: Dictionary = {}
var _firing := false

func _ready() -> void:
	TimeManager.slot_changed.connect(_on_slot_changed)
	TimeManager.day_changed.connect(_on_day_changed)
	GameState.status_changed.connect(_on_status_changed)
	GameState.route_changed.connect(_on_route_changed)
	DialogueManager.dialogue_finished.connect(_on_dialogue_finished)

func enter_scene(scene_id: String) -> void:
	current_scene_id = scene_id
	scan(scene_id)

func scan(scene_id: String = "", _slot: String = "") -> void:
	if _firing:
		return
	if scene_id == "":
		scene_id = current_scene_id
	if scene_id == "":
		return
	var candidates: Array = []
	for event_data in _dget(GameState.data, "events", []):
		if not (event_data is Dictionary):
			continue
		var event_scene := str(_dget(event_data, "scene", ""))
		if event_scene != scene_id and event_scene != "*":
			continue
		var event_id := str(_dget(event_data, "id", ""))
		if bool(_dget(event_data, "once", false)) and fired.has(event_id):
			continue
		if _recent.has(event_id):
			continue
		if not _all_conditions_met(_dget(event_data, "conditions", [])):
			continue
		candidates.append(event_data)
	candidates.sort_custom(_sort_by_priority_desc)
	scan_finished.emit(candidates.size())
	if candidates.is_empty():
		return
	_fire(candidates[0])

func _sort_by_priority_desc(a: Variant, b: Variant) -> bool:
	return int(_dget(a, "priority", 0)) > int(_dget(b, "priority", 0))

func _sort_by_affection_desc(a: Variant, b: Variant) -> bool:
	return float(_dget(a, "min_affection", 0.0)) > float(_dget(b, "min_affection", 0.0))

func _fire(event_data: Dictionary) -> bool:
	var variant := _pick_variant(_dget(event_data, "variants", []))
	if variant.is_empty():
		return false
	_firing = true
	var played := DialogueManager.play(str(_dget(variant, "dialogue", "")))
	_firing = false
	if not played:
		return false
	var event_id := str(_dget(event_data, "id", ""))
	var dialogue_id := str(_dget(variant, "dialogue", ""))
	if bool(_dget(event_data, "once", false)):
		fired[event_id] = true
	else:
		_recent[event_id] = true
	_remove_instant_statuses(event_data)
	event_fired.emit(event_id, dialogue_id)
	return true

func _remove_instant_statuses(event_data: Dictionary) -> void:
	var effects: Dictionary = _dget(GameState.data, "status_effects", {})
	for condition in _dget(event_data, "conditions", []):
		if not (condition is Dictionary):
			continue
		if str(_dget(condition, "type", "")) != "has_status":
			continue
		var status_id := str(_dget(condition, "value", ""))
		if not effects.has(status_id):
			continue
		var definition: Dictionary = _dget(effects, status_id, {})
		if str(_dget(definition, "category", "")) == "instant":
			StatusEffectManager.remove(status_id)

## variants 从高到低取第一个满足好感档位、且对话存在的档位。
func _pick_variant(variants: Variant) -> Dictionary:
	var sorted_variants: Array = variants.duplicate()
	sorted_variants.sort_custom(_sort_by_affection_desc)
	for variant in sorted_variants:
		if not (variant is Dictionary):
			continue
		var char_id := str(_dget(variant, "char", ""))
		var affection := 0.0
		if char_id != "":
			affection = GameState.get_affection(char_id)
		if affection < float(_dget(variant, "min_affection", 0.0)):
			continue
		var dialogue_id := str(_dget(variant, "dialogue", ""))
		var dialogues: Dictionary = _dget(GameState.data, "dialogues", {})
		if not dialogues.has(dialogue_id):
			push_warning("EventManager: 对话未实现，跳过档位 " + dialogue_id)
			continue
		return variant
	return {}

func _all_conditions_met(conditions: Variant) -> bool:
	for condition in conditions:
		if not (condition is Dictionary):
			continue
		var condition_type := str(_dget(condition, "type", ""))
		if not CONDITION_HANDLERS.has(condition_type):
			push_warning("EventManager: 未知条件类型 " + condition_type)
			return false
		var method_name := str(CONDITION_HANDLERS[condition_type])
		if not call(method_name, condition):
			return false
	return true

# ---------- 条件分发 ----------

func _cond_has_status(condition: Dictionary) -> bool:
	return GameState.has_status(str(_dget(condition, "value", "")))
func _cond_not_status(condition: Dictionary) -> bool:
	return not GameState.has_status(str(_dget(condition, "value", "")))
func _cond_time_slot(condition: Dictionary) -> bool:
	var value = _dget(condition, "value", "")
	var current := TimeManager.get_slot()
	if value is Array:
		return value.has(current)
	return str(value) == current
func _cond_chapter(condition: Dictionary) -> bool:
	return _compare(GameState.chapter, _dget(condition, "value", 0))
func _cond_flag(condition: Dictionary) -> bool:
	return GameState.get_flag(str(_dget(condition, "value", "")), false) != false
func _cond_not_flag(condition: Dictionary) -> bool:
	return GameState.get_flag(str(_dget(condition, "value", "")), false) == false
func _cond_route(condition: Dictionary) -> bool:
	var value = _dget(condition, "value", "")
	if value is Array:
		return value.has(GameState.current_route)
	return str(value) == GameState.current_route
func _cond_scene(condition: Dictionary) -> bool:
	return str(_dget(condition, "value", "")) == current_scene_id
func _cond_has_item(condition: Dictionary) -> bool:
	return GameState.has_item(str(_dget(condition, "value", "")), int(_dget(condition, "count", 1)))
func _cond_stat(condition: Dictionary) -> bool:
	var stat_name := str(_dget(condition, "stat", ""))
	if not GameState.player.has(stat_name):
		return false
	return _compare(GameState.player[stat_name], _dget(condition, "value", 0))
func _cond_affection(condition: Dictionary) -> bool:
	return _compare(GameState.get_affection(str(_dget(condition, "char", ""))), _dget(condition, "value", 0))
func _cond_trust(condition: Dictionary) -> bool:
	return _compare(GameState.get_trust(str(_dget(condition, "char", ""))), _dget(condition, "value", 0))
func _cond_buff_level(condition: Dictionary) -> bool:
	return _compare(StatusEffectManager.get_level(str(_dget(condition, "value", ""))), _dget(condition, "level", 1))

## 支持 ">=2" / "<=60" / "==true" 这类字符串表达式。
func _compare(actual: Variant, expected: Variant) -> bool:
	if typeof(expected) == TYPE_STRING:
		var expression := String(expected).strip_edges()
		if expression.begins_with(">="):
			return float(actual) >= expression.substr(2).strip_edges().to_float()
		if expression.begins_with("<="):
			return float(actual) <= expression.substr(2).strip_edges().to_float()
		if expression.begins_with("!="):
			return float(actual) != expression.substr(2).strip_edges().to_float()
		if expression.begins_with("=="):
			return float(actual) == expression.substr(2).strip_edges().to_float()
		if expression.begins_with(">"):
			return float(actual) > expression.substr(1).strip_edges().to_float()
		if expression.begins_with("<"):
			return float(actual) < expression.substr(1).strip_edges().to_float()
		return String(actual) == expression
	return actual == expected

# ---------- 四个扫描时机 ----------

func _on_slot_changed(_new_slot: String, _old_slot: String) -> void:
	scan(current_scene_id)
func _on_day_changed(_day: int) -> void:
	_recent.clear()
	scan(current_scene_id)
func _on_status_changed(_active_statuses: Array) -> void:
	_recent.clear()
	scan(current_scene_id)
func _on_route_changed(_route_id: String) -> void:
	_recent.clear()
	scan(current_scene_id)
func _on_dialogue_finished(_dialogue_id: String) -> void:
	scan(current_scene_id)

func to_dict() -> Dictionary:
	return {"fired": fired.duplicate(true), "current_scene_id": current_scene_id}

func from_dict(saved: Variant) -> void:
	fired.clear()
	var saved_fired = _dget(saved, "fired", {})
	if saved_fired is Dictionary:
		fired = saved_fired.duplicate(true)
	current_scene_id = str(_dget(saved, "current_scene_id", ""))
	_recent.clear()

func _dget(dict: Variant, key: Variant, fallback: Variant = null) -> Variant:
	if dict is Dictionary and dict.has(key):
		return dict[key]
	return fallback
