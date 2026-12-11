extends Node
## 双时钟（3.1 节）：现实时钟（1:1，管 buff 计时 / 技能冷却 / 限时谜题）
## 与游戏内时钟（日程 / 作息 / 时段）严格分离。
## 现实时钟派发 real_tick；游戏内时钟派发 game_minute / slot_changed / day_changed。

signal real_tick(delta)
signal game_minute(total_minutes)
signal slot_changed(new_slot, old_slot)
signal day_changed(day)

const SLOT_ORDER = ["morning", "noon", "afternoon", "evening", "night"]
const SLOT_RANGES = {
	"morning": [360, 690],
	"noon": [690, 810],
	"afternoon": [810, 1050],
	"evening": [1050, 1170],
	"night": [1170, 1439]
}
const MODE_CLASS = "class"
const MODE_FREE = "free"
## 游戏内分钟 / 现实秒：上课 40 分钟 ≈ 现实 1.5 分钟；自由探索接近 1:1。
const GAME_MINUTES_PER_REAL_SECOND = {
	"class": 0.45,
	"free": 1.0
}

var day = 1
var minutes_of_day = 360
var mode = MODE_FREE
var running = true

var _current_slot = "morning"
var _minute_accum = 0.0

func _ready():
	_current_slot = slot_for_minutes(minutes_of_day)

func _process(delta):
	if not running:
		return
	emit_signal("real_tick", delta)
	var rate = 1.0
	if GAME_MINUTES_PER_REAL_SECOND.has(mode):
		rate = float(GAME_MINUTES_PER_REAL_SECOND[mode])
	_minute_accum += delta * rate
	while _minute_accum >= 1.0:
		_minute_accum -= 1.0
		_advance_one_minute()

func _advance_one_minute():
	minutes_of_day += 1
	if minutes_of_day >= 1440:
		minutes_of_day = 0
		day += 1
		emit_signal("day_changed", day)
	emit_signal("game_minute", minutes_of_day)
	var new_slot = slot_for_minutes(minutes_of_day)
	if new_slot != _current_slot:
		var old_slot = _current_slot
		_current_slot = new_slot
		emit_signal("slot_changed", _current_slot, old_slot)

func slot_for_minutes(total_minutes):
	for slot_id in SLOT_ORDER:
		var ranges = SLOT_RANGES[slot_id]
		if total_minutes >= int(ranges[0]) and total_minutes <= int(ranges[1]):
			return slot_id
	return "night"

func get_slot():
	return _current_slot

func get_clock_string():
	return "%02d:%02d" % [minutes_of_day / 60, minutes_of_day % 60]

func set_mode(new_mode):
	if GAME_MINUTES_PER_REAL_SECOND.has(new_mode):
		mode = new_mode

func set_running(value):
	running = value

func skip_to_slot(slot_id):
	if not SLOT_RANGES.has(slot_id):
		return false
	minutes_of_day = int(SLOT_RANGES[slot_id][0])
	emit_signal("game_minute", minutes_of_day)
	var old_slot = _current_slot
	_current_slot = slot_id
	if old_slot != _current_slot:
		emit_signal("slot_changed", _current_slot, old_slot)
	return true

## 强制睡眠跳过下课时间段时使用（不等待，直接推时段）。
func skip_slot(slot_count = 1):
	for _i in range(slot_count):
		next_slot()
	return _current_slot

func next_slot():
	var index = SLOT_ORDER.find(_current_slot)
	var next_index = (index + 1) % SLOT_ORDER.size()
	if next_index == 0:
		day += 1
		emit_signal("day_changed", day)
	skip_to_slot(SLOT_ORDER[next_index])
	return _current_slot

func to_dict():
	return {
		"day": day,
		"minutes_of_day": minutes_of_day,
		"mode": mode
	}

func from_dict(saved):
	day = int(_dget(saved, "day", 1))
	minutes_of_day = int(_dget(saved, "minutes_of_day", 360))
	mode = str(_dget(saved, "mode", MODE_FREE))
	_current_slot = slot_for_minutes(minutes_of_day)

func _dget(dict, key, fallback = null):
	if dict is Dictionary and dict.has(key):
		return dict[key]
	return fallback
