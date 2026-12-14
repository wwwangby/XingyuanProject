extends Node
## 地图运行时：加载 data/game/maps/*.json，暴露碰撞盒/装饰/触发器，分发 action 给场景层。

signal map_loaded(map_id: String, map_data: Dictionary)
signal action_requested(action_type: String, payload: Dictionary)
signal data_reloaded()

const MAP_ROOT := "res://data/game/maps"

var maps: Dictionary = {}
var current_map_id: String = ""
var current_map: Dictionary = {}
var trigger_flags: Dictionary = {}

func _ready() -> void:
	load_maps()
	GameState.runtime_reset.connect(_on_runtime_reset)

func _on_runtime_reset() -> void:
	# 读档/重置后只信存档中的 flag，不能保留本局旧的一次性触发器缓存。
	trigger_flags.clear()

func load_maps() -> void:
	maps = {}
	var dir := DirAccess.open(MAP_ROOT)
	if dir == null:
		push_warning("MapManager: 找不到地图目录 " + MAP_ROOT)
		return
	for file_name in dir.get_files():
		if not file_name.ends_with(".json"):
			continue
		var doc := _load_json(MAP_ROOT + "/" + file_name)
		if doc.is_empty():
			continue
		var map_id := str(_dget(doc, "id", file_name.substr(0, file_name.length() - 5)))
		maps[map_id] = doc
	data_reloaded.emit()

func get_map_ids() -> Array:
	return maps.keys()

func load_map(map_id: String) -> bool:
	var doc: Dictionary = _dget(maps, map_id, {})
	if doc.is_empty():
		push_warning("MapManager: 找不到地图 " + map_id)
		return false
	current_map_id = map_id
	current_map = doc
	map_loaded.emit(map_id, doc)
	return true

func get_spawn() -> Vector2:
	var spawn: Variant = _dget(current_map, "spawn", [0, 0])
	if spawn is Array and spawn.size() >= 2:
		return Vector2(float(spawn[0]), float(spawn[1]))
	return Vector2.ZERO

func get_world_size() -> Vector2:
	var size: Variant = _dget(current_map, "world_size", [1280, 720])
	if size is Array and size.size() >= 2:
		return Vector2(float(size[0]), float(size[1]))
	return Vector2(1280, 720)

func get_background_color() -> Color:
	var rgb: Variant = _dget(current_map, "background_color", [43, 43, 51])
	if rgb is Array and rgb.size() >= 3:
		return Color(float(rgb[0]) / 255.0, float(rgb[1]) / 255.0, float(rgb[2]) / 255.0)
	return Color("#2b2b33")

func get_collision_boxes() -> Array:
	var boxes: Variant = _dget(current_map, "collision_boxes", [])
	return boxes if boxes is Array else []

func get_decorations() -> Array:
	var items: Variant = _dget(current_map, "decorations", [])
	return items if items is Array else []

func get_buildings() -> Array:
	var items: Variant = _dget(current_map, "buildings", [])
	return items if items is Array else []

func get_triggers() -> Array:
	var items: Variant = _dget(current_map, "triggers", [])
	return items if items is Array else []

func is_trigger_active(trigger_id: String, default_active: bool = true) -> bool:
	var key := current_map_id + ":" + trigger_id
	if trigger_flags.has(key):
		return bool(trigger_flags[key])
	var save_flag := "trigger_active:" + key
	if GameState.has_flag(save_flag):
		return bool(GameState.get_flag(save_flag, default_active))
	for trigger in get_triggers():
		if trigger is Dictionary and str(_dget(trigger, "id", "")) == trigger_id:
			return bool(_dget(trigger, "active", default_active))
	return default_active

func set_trigger_active(trigger_id: String, active: bool) -> void:
	var key := current_map_id + ":" + trigger_id
	trigger_flags[key] = active
	# 用 GameState.flags 持久化，一次性门/剧情点读档后不会复活。
	GameState.set_flag("trigger_active:" + key, active)

func check_triggers(player_pos: Vector2) -> Array:
	var hits: Array = []
	for trigger in get_triggers():
		if not (trigger is Dictionary):
			continue
		var tid := str(_dget(trigger, "id", ""))
		if not is_trigger_active(tid, bool(_dget(trigger, "active", true))):
			continue
		var rect: Variant = _dget(trigger, "rect", [])
		if not (rect is Array) or rect.size() < 4:
			continue
		var r := Rect2(float(rect[0]), float(rect[1]), float(rect[2]), float(rect[3]))
		if not r.has_point(player_pos):
			continue
		var repeatable := bool(_dget(trigger, "repeatable", false))
		if not repeatable:
			set_trigger_active(tid, false)
		hits.append(trigger)
	return hits

## 只查询、不产生副作用（不冻结一次性触发器）。供「踩到 → 按 F 交互」模型使用。
func get_triggers_at(player_pos: Vector2) -> Array:
	var hits: Array = []
	for trigger in get_triggers():
		if not (trigger is Dictionary):
			continue
		var tid := str(_dget(trigger, "id", ""))
		if not is_trigger_active(tid, bool(_dget(trigger, "active", true))):
			continue
		var rect: Variant = _dget(trigger, "rect", [])
		if not (rect is Array) or rect.size() < 4:
			continue
		var r := Rect2(float(rect[0]), float(rect[1]), float(rect[2]), float(rect[3]))
		if r.has_point(player_pos):
			hits.append(trigger)
	return hits

func apply_actions(actions: Array, context: Dictionary = {}) -> void:
	for action in actions:
		if not (action is Dictionary):
			continue
		var kind := str(_dget(action, "type", ""))
		var payload := {"action": action, "context": context, "map_id": current_map_id}
		match kind:
			"stat", "stats_enable", "flag", "mark_triggered", "trigger_active":
				StoryManager.apply_actions([action])
			_:
				action_requested.emit(kind, payload)

func _load_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_warning("MapManager: 缺少 " + path)
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	return parsed if parsed is Dictionary else {}

func _dget(dict: Variant, key: Variant, fallback: Variant = null) -> Variant:
	if dict is Dictionary and dict.has(key):
		return dict[key]
	return fallback
