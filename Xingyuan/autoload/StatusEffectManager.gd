extends Node
## 状态计时与结算。定义来自 data/status_effects.json；持有列表在 GameState.statuses。
## category: instant / scene / persistent；duration_clock: real / game。

signal buff_escalated(status_id, level)
signal forced_sleep_triggered(status_id)
signal teacher_scold_triggered(status_id)

const FORCED_SLEEP_LEVEL := 3
const TEACHER_SCOLD_LEVEL := 4

var _timers: Dictionary = {}
var _levels: Dictionary = {}
var _sleep_marked: Dictionary = {}
var _scold_marked: Dictionary = {}

func _ready() -> void:
	TimeManager.real_tick.connect(_on_real_tick)
	TimeManager.game_minute.connect(_on_game_minute)
	TimeManager.slot_changed.connect(_on_slot_changed)

## 时段跳转 = 课后结算点：clear_on_period_end 清空；persistent escalate_per_period 累积。
func _on_slot_changed(_new_slot: String, _old_slot: String) -> void:
	var ids := GameState.statuses.duplicate()
	for status_id in ids:
		var definition := _definition(status_id)
		if definition.is_empty():
			continue
		if bool(_dget(definition, "clear_on_period_end", false)):
			remove(status_id)
			continue
		var escalate := int(_dget(definition, "escalate_per_period", 0))
		if escalate != 0 and _category_of(definition) == "persistent":
			var level := get_level(status_id) + escalate
			_levels[status_id] = level
			buff_escalated.emit(status_id, level)
			if level >= FORCED_SLEEP_LEVEL and not _sleep_marked.has(status_id):
				_sleep_marked[status_id] = true
				forced_sleep_triggered.emit(status_id)
			if level >= TEACHER_SCOLD_LEVEL and not _scold_marked.has(status_id):
				_scold_marked[status_id] = true
				teacher_scold_triggered.emit(status_id)

func apply(status_id: String) -> bool:
	var definition := _definition(status_id)
	if definition.is_empty():
		push_warning("StatusEffectManager: 未定义状态 " + status_id)
		return false
	if GameState.has_status(status_id):
		if _timers.has(status_id):
			var timer: Dictionary = _timers[status_id]
			timer["remaining"] = float(timer["remaining"]) + (float(_dget(definition, "duration", 0.0)) if bool(_dget(definition, "stackable", false)) else 0.0)
			if not bool(_dget(definition, "stackable", false)):
				timer["remaining"] = float(_dget(definition, "duration", 0.0))
		return false
	GameState.add_status(status_id)
	if definition.has("duration"):
		_timers[status_id] = {
			"remaining": float(definition["duration"]),
			"clock": str(_dget(definition, "duration_clock", "real"))
		}
	if _category_of(definition) == "persistent":
		_levels[status_id] = 1
	return true

func remove(status_id: String) -> void:
	_timers.erase(status_id)
	_levels.erase(status_id)
	_sleep_marked.erase(status_id)
	_scold_marked.erase(status_id)
	GameState.remove_status(status_id)

func has(status_id: String) -> bool:
	return GameState.has_status(status_id)

func get_level(status_id: String) -> int:
	return int(_levels.get(status_id, 0))

func get_remaining_text(status_id: String) -> String:
	var text := ""
	if _timers.has(status_id):
		var timer: Dictionary = _timers[status_id]
		if str(timer["clock"]) == "real":
			text = "（剩 %ds）" % int(timer["remaining"])
		else:
			text = "（剩 %d 游戏分钟）" % int(timer["remaining"])
	var level := get_level(status_id)
	if level > 0:
		text += " Lv%d" % level
	return text

func get_dialogue_tags() -> Array:
	var tags: Array = []
	for status_id in GameState.statuses:
		var tag := str(_dget(_definition(status_id), "on_enter_dialogue_tag", ""))
		if tag != "":
			tags.append(tag)
	return tags

func _definition(status_id: String) -> Dictionary:
	var effects: Dictionary = _dget(GameState.data, "status_effects", {})
	var value = _dget(effects, status_id, {})
	return value if value is Dictionary else {}

func _category_of(definition: Dictionary) -> String:
	return str(_dget(definition, "category", "instant"))

func _dget(dict: Variant, key: Variant, fallback: Variant = null) -> Variant:
	if dict is Dictionary and dict.has(key):
		return dict[key]
	return fallback

func _on_real_tick(delta: float) -> void:
	for status_id in _timers.keys():
		var timer: Dictionary = _timers[status_id]
		if str(timer["clock"]) == "real":
			timer["remaining"] = float(timer["remaining"]) - delta
			if float(timer["remaining"]) <= 0.0:
				remove(str(status_id))

func _on_game_minute(_total_minutes: int) -> void:
	for status_id in _timers.keys():
		var timer: Dictionary = _timers[status_id]
		if str(timer["clock"]) == "game":
			timer["remaining"] = float(timer["remaining"]) - 1.0
			if float(timer["remaining"]) <= 0.0:
				remove(str(status_id))

func to_dict() -> Dictionary:
	return {"timers": _timers.duplicate(true), "levels": _levels.duplicate(true)}

func from_dict(saved: Variant) -> void:
	_timers.clear()
	_levels.clear()
	_sleep_marked.clear()
	_scold_marked.clear()
	var saved_timers = _dget(saved, "timers", {})
	if saved_timers is Dictionary:
		_timers = saved_timers.duplicate(true)
	var saved_levels = _dget(saved, "levels", {})
	if saved_levels is Dictionary:
		_levels = saved_levels.duplicate(true)
	for status_id in _levels.keys():
		if int(_levels[status_id]) >= FORCED_SLEEP_LEVEL:
			_sleep_marked[status_id] = true
		if int(_levels[status_id]) >= TEACHER_SCOLD_LEVEL:
			_scold_marked[status_id] = true
