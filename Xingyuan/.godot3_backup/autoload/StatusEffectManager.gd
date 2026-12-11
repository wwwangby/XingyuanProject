extends Node
## 状态计时与结算：定义来自 data/status_effects.json，持有的状态列表存在 GameState。
## duration_clock = "real" 按现实秒计时；= "game" 按游戏内分钟计时（双时钟严格分离）。
## category = instant / scene / persistent（3.3 节）；时段跳转 = 课后结算点（3.4 节）。

signal buff_escalated(status_id, level)
signal forced_sleep_triggered(status_id)
signal teacher_scold_triggered(status_id)

## 累积惩罚阈值（3.4 节）：3 级强制睡眠跳过下课；4 级睡半节 + teacher_scold 事件。
const FORCED_SLEEP_LEVEL = 3
const TEACHER_SCOLD_LEVEL = 4

var _timers = {}
var _levels = {}
var _sleep_marked = {}
var _scold_marked = {}

func _ready():
	TimeManager.connect("real_tick", self, "_on_real_tick")
	TimeManager.connect("game_minute", self, "_on_game_minute")
	TimeManager.connect("slot_changed", self, "_on_slot_changed")

## 时段跳转 = 一节课/一个时段结束的结算点（日程表系统就绪后可换更细粒度信号）。
## 结算规则：clear_on_period_end == true 的 buff 统一清空；persistent 累积 escalate_per_period。
func _on_slot_changed(_new_slot, _old_slot):
	var ids = GameState.statuses.duplicate()
	for status_id in ids:
		var definition = _definition(status_id)
		if definition.empty():
			continue
		var clear_on_end = false
		if definition.has("clear_on_period_end"):
			clear_on_end = bool(definition["clear_on_period_end"])
		if clear_on_end:
			remove(status_id)
			continue
		var escalate = int(_dget(definition, "escalate_per_period", 0))
		if escalate != 0 and _category_of(definition) == "persistent":
			var level = get_level(status_id) + escalate
			_levels[status_id] = level
			emit_signal("buff_escalated", status_id, level)
			if level >= FORCED_SLEEP_LEVEL and not _sleep_marked.has(status_id):
				_sleep_marked[status_id] = true
				emit_signal("forced_sleep_triggered", status_id)
			if level >= TEACHER_SCOLD_LEVEL and not _scold_marked.has(status_id):
				_scold_marked[status_id] = true
				emit_signal("teacher_scold_triggered", status_id)

func apply(status_id):
	var definition = _definition(status_id)
	if definition.empty():
		push_warning("StatusEffectManager: 未定义状态 " + status_id)
		return false
	if GameState.has_status(status_id):
		if _timers.has(status_id):
			if bool(_dget(definition, "stackable", false)):
				_timers[status_id]["remaining"] = float(_timers[status_id]["remaining"]) + float(_dget(definition, "duration", 0.0))
			else:
				_timers[status_id]["remaining"] = float(_dget(definition, "duration", 0.0))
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

func remove(status_id):
	_timers.erase(status_id)
	_levels.erase(status_id)
	_sleep_marked.erase(status_id)
	_scold_marked.erase(status_id)
	GameState.remove_status(status_id)

func has(status_id):
	return GameState.has_status(status_id)

func get_level(status_id):
	if _levels.has(status_id):
		return int(_levels[status_id])
	return 0

func get_remaining_text(status_id):
	var text = ""
	if _timers.has(status_id):
		var timer = _timers[status_id]
		if str(timer["clock"]) == "real":
			text = "（剩 %ds）" % int(timer["remaining"])
		else:
			text = "（剩 %d 游戏分钟）" % int(timer["remaining"])
	var level = get_level(status_id)
	if level > 0:
		text += " Lv%d" % level
	return text

## 进入对话时可读的状态标签，供 DialogueManager / UI 取用。
func get_dialogue_tags():
	var tags = []
	for status_id in GameState.statuses:
		var definition = _definition(status_id)
		var tag = str(_dget(definition, "on_enter_dialogue_tag", ""))
		if tag != "":
			tags.append(tag)
	return tags

func _definition(status_id):
	var effects = _dget(GameState.data, "status_effects", {})
	return _dget(effects, status_id, {})

func _category_of(definition):
	return str(_dget(definition, "category", "instant"))

func _dget(dict, key, fallback = null):
	if dict is Dictionary and dict.has(key):
		return dict[key]
	return fallback

func _on_real_tick(delta):
	for status_id in _timers.keys():
		var timer = _timers[status_id]
		if str(timer["clock"]) == "real":
			timer["remaining"] = float(timer["remaining"]) - delta
			if float(timer["remaining"]) <= 0.0:
				remove(str(status_id))

func _on_game_minute(_total_minutes):
	for status_id in _timers.keys():
		var timer = _timers[status_id]
		if str(timer["clock"]) == "game":
			timer["remaining"] = float(timer["remaining"]) - 1.0
			if float(timer["remaining"]) <= 0.0:
				remove(str(status_id))

func to_dict():
	return {
		"timers": _timers.duplicate(true),
		"levels": _levels.duplicate(true)
	}

func from_dict(saved):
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
		var level = int(_levels[status_id])
		if level >= FORCED_SLEEP_LEVEL:
			_sleep_marked[status_id] = true
		if level >= TEACHER_SCOLD_LEVEL:
			_scold_marked[status_id] = true
