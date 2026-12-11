extends Node
## 唯一真相源 + 数据装载（六个 Autoload 之一，data/ 的 JSON 全部由这里读入）。
## 硬约束：不出现任何具体剧情、台词；角色仅以数据 ID 出现在调试/自检处。

signal stat_changed(stat_name, old_value, new_value)
signal affection_changed(char_id, old_value, new_value)
signal trust_changed(char_id, old_value, new_value)
signal status_changed(active_statuses)
signal flag_changed(flag, value)
signal route_changed(route_id)
signal inventory_changed(inventory)
signal chapter_changed(chapter)

const DATA_ROOT = "res://data"
## IQ 双轨分界（3.5 节）
const IQ_ACADEMIC_CAP = 5.0

const PLAYER_DEFAULTS = {
	"hp": 100.0,
	"hunger": 100.0,
	"mental": 100.0,
	"stamina": 100.0,
	"star_energy": 0.0,
	"reputation": 0.0,
	"influence": 0.0,
	"iq": 0.0
}
const STAT_BOUNDS = {
	"hp": [0.0, 100.0],
	"hunger": [0.0, 100.0],
	"mental": [0.0, 100.0],
	"reputation": [0.0, 999.0],
	"stamina": [0.0, 100.0],
	"star_energy": [0.0, 999.0],
	"influence": [0.0, 9999.0],
	"iq": [0.0, 10.0]
}
## 占位输入映射：正式版应搬进项目设置，这里保证工程开箱即可操作。
const INPUT_ACTIONS = {
	"move_left": KEY_A,
	"move_right": KEY_D,
	"move_up": KEY_W,
	"move_down": KEY_S,
	"sprint": KEY_SHIFT,
	"toggle_book": KEY_B
}

# 策划层数据（只读内容，来自 data/*.json）
var data = {}
# 运行时状态
var player = {}
var chars = {}
var flags = {}
var statuses = []
var current_route = ""
var inventory = {}
var chapter = 1

func _ready():
	load_all_data()
	reset_runtime()
	_ensure_input_actions()
	# 验收第 1 条：启动即打印 characters.json 载入的初始数据（数据驱动打印，非硬编码剧情）
	var characters = _dget(data, "characters", {})
	print("[GameState] 角色ID已载入: ", characters.keys())
	if characters.has("xingqi"):
		print("[GameState] xingqi 初始数据 = ", characters["xingqi"])

# ---------- 数据装载 ----------

func load_all_data():
	data = {
		"characters": _load_dict("characters.json"),
		"events": _load_array("events.json"),
		"status_effects": _load_dict("status_effects.json"),
		"skills": _load_dict("skills.json"),
		"items": _load_dict("items.json"),
		"routes": _load_dict("routes.json"),
		"questions": _load_dict("questions.json"),
		"lore_notes": _load_dict("lore_notes.json"),
		"campus_forms": _load_dict("campus_forms.json"),
		"ui_text": _load_dict("ui_text.json"),
		"dialogues": _load_dialogues()
	}

func _load_json(file_name):
	var path = DATA_ROOT + "/" + file_name
	var file = File.new()
	if not file.file_exists(path):
		push_warning("GameState: 缺少数据文件 " + path)
		return null
	if file.open(path, File.READ) != OK:
		push_error("GameState: 无法读取 " + path)
		return null
	var text = file.get_as_text()
	file.close()
	var parsed = parse_json(text)
	if parsed == null:
		push_error("GameState: JSON 解析失败 " + path)
	return parsed

func _load_dict(file_name):
	var result = {}
	var parsed = _load_json(file_name)
	if parsed is Dictionary:
		result = parsed
	return result

func _load_array(file_name):
	var result = []
	var parsed = _load_json(file_name)
	if parsed is Array:
		result = parsed
	return result

func _load_dialogues():
	var result = {}
	var dir = Directory.new()
	if dir.open(DATA_ROOT + "/dialogues") != OK:
		push_warning("GameState: 找不到对话目录 " + DATA_ROOT + "/dialogues")
		return result
	dir.list_dir_begin(true, true)
	var file_name = dir.get_next()
	while file_name != "":
		if file_name.ends_with(".json"):
			var parsed = _load_json("dialogues/" + file_name)
			if parsed is Dictionary:
				for key in parsed.keys():
					result[key] = parsed[key]
		file_name = dir.get_next()
	dir.list_dir_end()
	return result

## 字典安全取值：一律 has() 判定（交接文档第 7 节）。
func _dget(dict, key, fallback = null):
	if dict is Dictionary and dict.has(key):
		return dict[key]
	return fallback

# ---------- UI 文本（硬约束 12：UI 文本从 JSON 读取） ----------

func ui_text(key):
	return str(_dget(_dget(data, "ui_text", {}), key, key))

func ui_dict(key):
	var value = _dget(_dget(data, "ui_text", {}), key, {})
	if value is Dictionary:
		return value
	return {}

# ---------- 玩家属性 ----------

func get_stat(stat_name):
	return float(_dget(player, stat_name, 0.0))

func add_stat(stat_name, value):
	if not player.has(stat_name):
		push_warning("GameState: 未定义属性 " + stat_name)
		return 0.0
	var old_value = float(player[stat_name])
	var new_value = old_value + value
	if STAT_BOUNDS.has(stat_name):
		var bounds = STAT_BOUNDS[stat_name]
		new_value = clamp(new_value, float(bounds[0]), float(bounds[1]))
	player[stat_name] = new_value
	emit_signal("stat_changed", stat_name, old_value, new_value)
	return new_value

## IQ 双轨制：学术段(0~5)只吃 academic；社会段(5~10)只吃 social；分段严格拦截。
func add_iq(source, value):
	var current = get_stat("iq")
	if source == "academic":
		if current >= IQ_ACADEMIC_CAP:
			return current
		var new_value = min(current + value, IQ_ACADEMIC_CAP)
		player["iq"] = new_value
		emit_signal("stat_changed", "iq", current, new_value)
		return new_value
	elif source == "social":
		if current < IQ_ACADEMIC_CAP:
			return current
		var new_value = min(current + value, 10.0)
		player["iq"] = new_value
		emit_signal("stat_changed", "iq", current, new_value)
		return new_value
	push_warning("GameState: 未知 IQ 来源 " + str(source))
	return current

func get_iq_segment_text():
	if get_stat("iq") < IQ_ACADEMIC_CAP:
		return ui_text("iq_segment_academic")
	return ui_text("iq_segment_social")

# ---------- 角色关系 ----------

func get_affection(char_id):
	var char_data = _dget(chars, char_id, {})
	return float(_dget(char_data, "affection", 0.0))

func add_affection(char_id, value):
	if not chars.has(char_id):
		push_warning("GameState: 未知角色 " + char_id)
		return 0.0
	var char_data = chars[char_id]
	var old_value = float(_dget(char_data, "affection", 0.0))
	var new_value = clamp(old_value + value, 0.0, 100.0)
	char_data["affection"] = new_value
	emit_signal("affection_changed", char_id, old_value, new_value)
	return new_value

func get_trust(char_id):
	var char_data = _dget(chars, char_id, {})
	return float(_dget(char_data, "trust", 0.0))

func add_trust(char_id, value):
	if not chars.has(char_id):
		push_warning("GameState: 未知角色 " + char_id)
		return 0.0
	var char_data = chars[char_id]
	var old_value = float(_dget(char_data, "trust", 0.0))
	var new_value = clamp(old_value + value, 0.0, 100.0)
	char_data["trust"] = new_value
	emit_signal("trust_changed", char_id, old_value, new_value)
	return new_value

func get_char_name(char_id):
	var char_data = _dget(chars, char_id, {})
	return str(_dget(char_data, "name", char_id))

func get_special(char_id, key, default_value = null):
	var char_data = _dget(chars, char_id, {})
	var special = _dget(char_data, "special", {})
	return _dget(special, key, default_value)

func set_special(char_id, key, value):
	if not chars.has(char_id):
		push_warning("GameState: 未知角色 " + char_id)
		return
	var char_data = chars[char_id]
	var special = _dget(char_data, "special", {})
	special[key] = value
	char_data["special"] = special

# ---------- flag ----------

func set_flag(flag, value = true):
	flags[flag] = value
	emit_signal("flag_changed", flag, value)

func get_flag(flag, default_value = false):
	return _dget(flags, flag, default_value)

func has_flag(flag):
	return flags.has(flag)

# ---------- 状态持有关系（计时与结算逻辑在 StatusEffectManager） ----------

func add_status(status_id):
	if statuses.has(status_id):
		return false
	statuses.append(status_id)
	emit_signal("status_changed", statuses.duplicate())
	return true

func remove_status(status_id):
	var index = statuses.find(status_id)
	if index == -1:
		return false
	statuses.remove(index)
	emit_signal("status_changed", statuses.duplicate())
	return true

func has_status(status_id):
	return statuses.has(status_id)

# ---------- 物品 ----------

func add_item(item_id, count = 1):
	var new_count = int(_dget(inventory, item_id, 0)) + count
	if new_count <= 0:
		inventory.erase(item_id)
	else:
		inventory[item_id] = new_count
	emit_signal("inventory_changed", inventory.duplicate())

func has_item(item_id, count = 1):
	return int(_dget(inventory, item_id, 0)) >= count

# ---------- 线路 ----------

func lock_route(route_id):
	if current_route != "" and current_route != route_id:
		push_warning("GameState: 已锁定线路 " + current_route + "，无法再锁定 " + route_id)
		return false
	current_route = route_id
	emit_signal("route_changed", current_route)
	return true

func set_chapter(new_chapter):
	chapter = new_chapter
	emit_signal("chapter_changed", chapter)

# ---------- 运行时重置 / 存档 ----------

func reset_runtime():
	player = PLAYER_DEFAULTS.duplicate(true)
	chars.clear()
	var characters = _dget(data, "characters", {})
	for char_id in characters.keys():
		var template = characters[char_id]
		if not (template is Dictionary):
			continue
		var char_data = template.duplicate(true)
		char_data["id"] = char_id
		if not char_data.has("affection"):
			char_data["affection"] = 0.0
		if not char_data.has("trust"):
			char_data["trust"] = 0.0
		if not char_data.has("special"):
			char_data["special"] = {}
		chars[char_id] = char_data
	flags.clear()
	statuses.clear()
	inventory.clear()
	current_route = ""
	chapter = 1
	emit_signal("route_changed", current_route)

func to_dict():
	return {
		"player": player.duplicate(true),
		"chars": chars.duplicate(true),
		"flags": flags.duplicate(true),
		"statuses": statuses.duplicate(),
		"current_route": current_route,
		"inventory": inventory.duplicate(true),
		"chapter": chapter
	}

func from_dict(saved):
	player = PLAYER_DEFAULTS.duplicate(true)
	var saved_player = _dget(saved, "player", {})
	if saved_player is Dictionary:
		for key in saved_player.keys():
			if player.has(key):
				player[key] = float(saved_player[key])
	chars.clear()
	var saved_chars = _dget(saved, "chars", {})
	if saved_chars is Dictionary:
		for char_id in saved_chars.keys():
			var saved_char = saved_chars[char_id]
			if saved_char is Dictionary:
				chars[char_id] = saved_char.duplicate(true)
	flags.clear()
	var saved_flags = _dget(saved, "flags", {})
	if saved_flags is Dictionary:
		flags = saved_flags.duplicate(true)
	statuses.clear()
	var saved_statuses = _dget(saved, "statuses", [])
	if saved_statuses is Array:
		for status_id in saved_statuses:
			statuses.append(str(status_id))
	current_route = str(_dget(saved, "current_route", ""))
	inventory.clear()
	var saved_inventory = _dget(saved, "inventory", {})
	if saved_inventory is Dictionary:
		inventory = saved_inventory.duplicate(true)
	chapter = int(_dget(saved, "chapter", 1))
	emit_signal("route_changed", current_route)

# ---------- 输入占位 ----------

func _ensure_input_actions():
	for action_name in INPUT_ACTIONS.keys():
		if InputMap.has_action(action_name):
			continue
		InputMap.add_action(action_name)
		var key_event = InputEventKey.new()
		key_event.scancode = INPUT_ACTIONS[action_name]
		InputMap.action_add_event(action_name, key_event)
