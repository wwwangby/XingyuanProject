extends Node
## 唯一真相源 + data/ 的 JSON 装载。Godot 4.7 / GDScript 2.0。
## 角色、剧情均来自数据；本文件只实现机制。

signal stat_changed(stat_name, old_value, new_value)
signal affection_changed(char_id, old_value, new_value)
signal trust_changed(char_id, old_value, new_value)
signal status_changed(active_statuses)
signal flag_changed(flag, value)
signal route_changed(route_id)
signal inventory_changed(inventory)
signal chapter_changed(chapter)
signal runtime_reset()

const DATA_ROOT := "res://data"
const IQ_ACADEMIC_CAP := 5.0

## 玩家属性总表。前 8 项是 Godot 版主数值；wisdom / charisma 是 PyGame 版
## DEFAULT_STATS 遗留的通用属性（无实际上限），地图/章节里的 stat 动作仍在用，
## 因此一并定义，保证 data/**/*.json 里的每一种 stat 都有落地字段。
const PLAYER_DEFAULTS := {
	"hp": 100.0, "hunger": 100.0, "mental": 100.0, "stamina": 100.0,
	"star_energy": 0.0, "reputation": 0.0, "influence": 0.0, "iq": 0.0,
	"wisdom": 10.0, "charisma": 10.0
}
const STAT_BOUNDS := {
	"hp": [0.0, 100.0], "hunger": [0.0, 100.0], "mental": [0.0, 100.0],
	"reputation": [0.0, 999.0], "stamina": [0.0, 100.0],
	"star_energy": [0.0, 999.0], "influence": [0.0, 9999.0], "iq": [0.0, 10.0],
	"wisdom": [0.0, 9999.0], "charisma": [0.0, 9999.0]
}
const INPUT_ACTIONS := {
	"move_left": KEY_A, "move_right": KEY_D, "move_up": KEY_W, "move_down": KEY_S,
	"sprint": KEY_SHIFT, "toggle_book": KEY_B,
	"interact": KEY_F, "toggle_stats": KEY_C,
	"toggle_journal": KEY_TAB, "toggle_minimap": KEY_M,
	"ui_debug_panel": KEY_F9, "map_editor_toggle": KEY_F8, "story_editor_toggle": KEY_F7
}

var data: Dictionary = {}
var player: Dictionary = {}
var chars: Dictionary = {}
var flags: Dictionary = {}
var statuses: Array = []
var current_route := ""
var inventory: Dictionary = {}
var chapter := 1

func _ready() -> void:
	load_all_data()
	reset_runtime()
	_ensure_input_actions()
	var characters: Dictionary = _dget(data, "characters", {})
	print("[GameState] 角色ID已载入: ", characters.keys())
	if characters.has("xingqi"):
		print("[GameState] xingqi 初始数据 = ", characters["xingqi"])

func load_all_data() -> void:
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

func _load_json(file_name: String) -> Variant:
	var path := DATA_ROOT + "/" + file_name
	if not FileAccess.file_exists(path):
		push_warning("GameState: 缺少数据文件 " + path)
		return null
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("GameState: 无法读取 %s (%s)" % [path, error_string(FileAccess.get_open_error())])
		return null
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if parsed == null:
		push_error("GameState: JSON 解析失败 " + path)
	return parsed

func _load_dict(file_name: String) -> Dictionary:
	var parsed = _load_json(file_name)
	return parsed if parsed is Dictionary else {}

func _load_array(file_name: String) -> Array:
	var parsed = _load_json(file_name)
	return parsed if parsed is Array else []

func _load_dialogues() -> Dictionary:
	var result := {}
	var dir := DirAccess.open(DATA_ROOT + "/dialogues")
	if dir == null:
		push_warning("GameState: 找不到对话目录 " + DATA_ROOT + "/dialogues")
		return result
	for file_name in dir.get_files():
		if file_name.ends_with(".json"):
			var parsed = _load_json("dialogues/" + file_name)
			if parsed is Dictionary:
				for key in parsed.keys():
					result[key] = parsed[key]
	return result

func _dget(dict: Variant, key: Variant, fallback: Variant = null) -> Variant:
	if dict is Dictionary and dict.has(key):
		return dict[key]
	return fallback

func ui_text(key: String) -> String:
	return str(_dget(_dget(data, "ui_text", {}), key, key))

func ui_dict(key: String) -> Dictionary:
	var value = _dget(_dget(data, "ui_text", {}), key, {})
	return value if value is Dictionary else {}

# ---------- 玩家属性 ----------

func get_stat(stat_name: String) -> float:
	return float(_dget(player, stat_name, 0.0))

func add_stat(stat_name: String, value: float) -> float:
	if not player.has(stat_name):
		push_warning("GameState: 未定义属性 " + stat_name)
		return 0.0
	var old_value := float(player[stat_name])
	var new_value := old_value + value
	if STAT_BOUNDS.has(stat_name):
		var bounds: Array = STAT_BOUNDS[stat_name]
		new_value = clampf(new_value, float(bounds[0]), float(bounds[1]))
	player[stat_name] = new_value
	stat_changed.emit(stat_name, old_value, new_value)
	return new_value

## IQ 双轨：学术段(0~5)只吃 academic，社会段(5~10)只吃 social，分段严格拦截。
func add_iq(source: String, value: float) -> float:
	var current := get_stat("iq")
	if source == "academic":
		if current >= IQ_ACADEMIC_CAP:
			return current
		var new_value := minf(current + value, IQ_ACADEMIC_CAP)
		player["iq"] = new_value
		stat_changed.emit("iq", current, new_value)
		return new_value
	elif source == "social":
		if current < IQ_ACADEMIC_CAP:
			return current
		var new_value := minf(current + value, 10.0)
		player["iq"] = new_value
		stat_changed.emit("iq", current, new_value)
		return new_value
	push_warning("GameState: 未知 IQ 来源 " + source)
	return current

func get_iq_segment_text() -> String:
	return ui_text("iq_segment_academic") if get_stat("iq") < IQ_ACADEMIC_CAP else ui_text("iq_segment_social")

# ---------- 角色关系 ----------

func get_affection(char_id: String) -> float:
	return float(_dget(_dget(chars, char_id, {}), "affection", 0.0))

func add_affection(char_id: String, value: float) -> float:
	if not chars.has(char_id):
		push_warning("GameState: 未知角色 " + char_id)
		return 0.0
	var char_data: Dictionary = chars[char_id]
	var old_value := float(_dget(char_data, "affection", 0.0))
	var new_value := clampf(old_value + value, 0.0, 100.0)
	char_data["affection"] = new_value
	affection_changed.emit(char_id, old_value, new_value)
	return new_value

func get_trust(char_id: String) -> float:
	return float(_dget(_dget(chars, char_id, {}), "trust", 0.0))

func add_trust(char_id: String, value: float) -> float:
	if not chars.has(char_id):
		push_warning("GameState: 未知角色 " + char_id)
		return 0.0
	var char_data: Dictionary = chars[char_id]
	var old_value := float(_dget(char_data, "trust", 0.0))
	var new_value := clampf(old_value + value, 0.0, 100.0)
	char_data["trust"] = new_value
	trust_changed.emit(char_id, old_value, new_value)
	return new_value

func get_char_name(char_id: String) -> String:
	return str(_dget(_dget(chars, char_id, {}), "name", char_id))

func get_special(char_id: String, key: String, default_value: Variant = null) -> Variant:
	return _dget(_dget(_dget(chars, char_id, {}), "special", {}), key, default_value)

func set_special(char_id: String, key: String, value: Variant) -> void:
	if not chars.has(char_id):
		return
	var char_data: Dictionary = chars[char_id]
	var special: Dictionary = _dget(char_data, "special", {})
	special[key] = value
	char_data["special"] = special

# ---------- flag ----------

func set_flag(flag: String, value: Variant = true) -> void:
	flags[flag] = value
	flag_changed.emit(flag, value)

func get_flag(flag: String, default_value: Variant = false) -> Variant:
	return _dget(flags, flag, default_value)

func has_flag(flag: String) -> bool:
	return flags.has(flag)

# ---------- 状态持有（计时在 StatusEffectManager） ----------

func add_status(status_id: String) -> bool:
	if statuses.has(status_id):
		return false
	statuses.append(status_id)
	status_changed.emit(statuses.duplicate())
	return true

func remove_status(status_id: String) -> bool:
	var index := statuses.find(status_id)
	if index == -1:
		return false
	statuses.remove_at(index)
	status_changed.emit(statuses.duplicate())
	return true

func has_status(status_id: String) -> bool:
	return statuses.has(status_id)

# ---------- 物品 / 线路 ----------

func add_item(item_id: String, count: int = 1) -> void:
	var new_count := int(_dget(inventory, item_id, 0)) + count
	if new_count <= 0:
		inventory.erase(item_id)
	else:
		inventory[item_id] = new_count
	inventory_changed.emit(inventory.duplicate(true))

func has_item(item_id: String, count: int = 1) -> bool:
	return int(_dget(inventory, item_id, 0)) >= count

func lock_route(route_id: String) -> bool:
	if current_route != "" and current_route != route_id:
		push_warning("GameState: 已锁定线路 " + current_route)
		return false
	current_route = route_id
	route_changed.emit(current_route)
	return true

func set_chapter(new_chapter: int) -> void:
	chapter = new_chapter
	chapter_changed.emit(chapter)

# ---------- 运行时 / 存档 ----------

func reset_runtime() -> void:
	player = PLAYER_DEFAULTS.duplicate(true)
	chars.clear()
	var characters: Dictionary = _dget(data, "characters", {})
	for char_id in characters.keys():
		var template: Variant = characters[char_id]
		if not (template is Dictionary):
			continue
		var char_data: Dictionary = template.duplicate(true)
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
	route_changed.emit(current_route)
	runtime_reset.emit()

func to_dict() -> Dictionary:
	return {
		"player": player.duplicate(true), "chars": chars.duplicate(true),
		"flags": flags.duplicate(true), "statuses": statuses.duplicate(),
		"current_route": current_route, "inventory": inventory.duplicate(true),
		"chapter": chapter
	}

func from_dict(saved: Variant) -> void:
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
			if saved_chars[char_id] is Dictionary:
				chars[char_id] = saved_chars[char_id].duplicate(true)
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
	route_changed.emit(current_route)
	runtime_reset.emit()

func _ensure_input_actions() -> void:
	for action_name in INPUT_ACTIONS.keys():
		if InputMap.has_action(action_name):
			continue
		InputMap.add_action(action_name)
		var key_event := InputEventKey.new()
		key_event.keycode = INPUT_ACTIONS[action_name]
		InputMap.action_add_event(action_name, key_event)
