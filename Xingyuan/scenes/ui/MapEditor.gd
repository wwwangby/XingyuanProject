extends Node2D
## 触发器 / 碰撞箱 前端编辑器（Godot 4.7）：F8 显隐，鼠标拖拽画矩形，右键删除。
## 编辑以差分保存到 user://map_edits/<map_id>.json，不改动原始 res:// 数据（保留原文件）。

signal changed()
signal saved(map_id: String)

enum MODE { TRIGGER, COLLISION }

var _map_id := ""
var _mode: int = MODE.TRIGGER
var _active := false
var _drawing := false
var _start := Vector2.ZERO
var _cur := Vector2.ZERO

var _add_triggers: Array = []
var _add_boxes: Array = []
var _del_triggers: Array = []
var _del_boxes: Array = []


func _ready() -> void:
	z_index = 100
	set_process_unhandled_input(true)


func bind_map(map_id: String) -> void:
	_map_id = map_id
	clear_edits()
	load_edits(map_id)


func set_active(value: bool) -> void:
	_active = value
	visible = value
	queue_redraw()


func is_active() -> bool:
	return _active


func get_mode_name() -> String:
	return "触发器" if _mode == MODE.TRIGGER else "碰撞箱"


func clear_edits() -> void:
	_add_triggers.clear()
	_add_boxes.clear()
	_del_triggers.clear()
	_del_boxes.clear()
	queue_redraw()


func current_triggers() -> Array:
	var out: Array = []
	for t in MapManager.get_triggers():
		if t is Dictionary and _del_triggers.has(str(t.get("id", ""))):
			continue
		out.append(t)
	for t in _add_triggers:
		out.append(t)
	return out


func current_boxes() -> Array:
	var out: Array = []
	for b in MapManager.get_collision_boxes():
		if _del_boxes.has(b):
			continue
		out.append(b)
	for b in _add_boxes:
		out.append(b)
	return out


func _edit_path(map_id: String) -> String:
	return "user://map_edits/" + map_id + ".json"


func load_edits(map_id: String) -> bool:
	var path: String = _edit_path(map_id)
	if not FileAccess.file_exists(path):
		return false
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return false
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if not (parsed is Dictionary):
		return false
	_add_triggers = _arr(parsed.get("add_triggers", []))
	_add_boxes = _arr(parsed.get("add_boxes", []))
	_del_triggers = _arr(parsed.get("del_triggers", []))
	_del_boxes = _arr(parsed.get("del_boxes", []))
	apply_to_map()
	return true


func save_edits() -> bool:
	if _map_id == "":
		return false
	var dir := DirAccess.open("user://")
	if dir != null and not dir.dir_exists("map_edits"):
		dir.make_dir("map_edits")
	var payload := {
		"map_id": _map_id,
		"version": 1,
		"add_triggers": _add_triggers,
		"add_boxes": _add_boxes,
		"del_triggers": _del_triggers,
		"del_boxes": _del_boxes,
	}
	var f := FileAccess.open(_edit_path(_map_id), FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(payload, "\t"))
	f.close()
	apply_to_map()
	saved.emit(_map_id)
	return true


func export_full_map() -> String:
	if _map_id == "":
		return ""
	apply_to_map()
	var doc := MapManager.current_map.duplicate(true)
	doc["triggers"] = current_triggers()
	doc["collision_boxes"] = current_boxes()
	var dir := DirAccess.open("user://")
	if dir != null and not dir.dir_exists("map_exports"):
		dir.make_dir("map_exports")
	var path: String = "user://map_exports/" + _map_id + ".json"
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return ""
	f.store_string(JSON.stringify(doc, "\t"))
	f.close()
	return path


func apply_to_map() -> void:
	if _map_id == "" or MapManager.current_map_id != _map_id:
		return
	MapManager.current_map["triggers"] = current_triggers()
	MapManager.current_map["collision_boxes"] = current_boxes()
	changed.emit()
	queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("map_editor_toggle"):
		set_active(not _active)
		get_viewport().set_input_as_handled()
		return
	if not _active:
		return
	if event is InputEventKey and event.pressed:
		var key := event as InputEventKey
		if key.keycode == KEY_1:
			_mode = MODE.TRIGGER
			get_viewport().set_input_as_handled()
			return
		if key.keycode == KEY_2:
			_mode = MODE.COLLISION
			get_viewport().set_input_as_handled()
			return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		var p := get_global_mouse_position() - _world_origin()
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_drawing = true
				_start = p
				_cur = p
			elif _drawing:
				_drawing = false
				_commit_rect(_start, p)
			get_viewport().set_input_as_handled()
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			_delete_at(p)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and _drawing:
		_cur = get_global_mouse_position() - _world_origin()
		queue_redraw()


func _world_origin() -> Vector2:
	var world := get_parent() as Node2D
	return world.global_position if world != null else Vector2.ZERO


func _commit_rect(a: Vector2, b: Vector2) -> void:
	var r := Rect2(a, b - a).abs()
	if r.size.x < 8.0 or r.size.y < 8.0:
		return
	var vals := [int(r.position.x), int(r.position.y), int(r.size.x), int(r.size.y)]
	if _mode == MODE.TRIGGER:
		var id := "edit_trigger_" + str(Time.get_unix_time_from_system()).replace(".", "_")
		_add_triggers.append({
			"id": id, "kind": "edited", "rect": vals,
			"label": "编辑触发器", "active": true, "repeatable": true, "actions": [],
		})
	else:
		_add_boxes.append(vals)
	apply_to_map()


func _delete_at(p: Vector2) -> void:
	if _mode == MODE.TRIGGER:
		var triggers := current_triggers()
		for i in range(triggers.size() - 1, -1, -1):
			var t: Dictionary = triggers[i]
			var rect: Variant = t.get("rect", [])
			if rect is Array and rect.size() >= 4 and Rect2(float(rect[0]), float(rect[1]), float(rect[2]), float(rect[3])).has_point(p):
				var tid := str(t.get("id", ""))
				if _add_triggers.has(t):
					_add_triggers.erase(t)
				else:
					_del_triggers.append(tid)
				apply_to_map()
				return
	else:
		var boxes := current_boxes()
		for i in range(boxes.size() - 1, -1, -1):
			var b: Variant = boxes[i]
			if b is Array and b.size() >= 4 and Rect2(float(b[0]), float(b[1]), float(b[2]), float(b[3])).has_point(p):
				if _add_boxes.has(b):
					_add_boxes.erase(b)
				else:
					_del_boxes.append(b)
				apply_to_map()
				return


func _arr(v: Variant) -> Array:
	return v.duplicate(true) if v is Array else []


func _draw() -> void:
	if not _active:
		return
	var ws := MapManager.get_world_size()
	var grid := 64.0
	var x := 0.0
	while x <= ws.x:
		draw_line(Vector2(x, 0), Vector2(x, ws.y), Color(1, 1, 1, 0.07), 1.0)
		x += grid
	var y := 0.0
	while y <= ws.y:
		draw_line(Vector2(0, y), Vector2(ws.x, y), Color(1, 1, 1, 0.07), 1.0)
		y += grid
	for t in current_triggers():
		if t is Dictionary:
			var rect: Variant = t.get("rect", [])
			if rect is Array and rect.size() >= 4:
				_draw_box(Rect2(float(rect[0]), float(rect[1]), float(rect[2]), float(rect[3])), Color(0.2, 0.75, 1.0, 0.85))
	for b in current_boxes():
		if b is Array and b.size() >= 4:
			_draw_box(Rect2(float(b[0]), float(b[1]), float(b[2]), float(b[3])), Color(1.0, 0.45, 0.2, 0.85))
	if _drawing:
		_draw_box(Rect2(_start, _cur - _start).abs(), Color(1, 1, 0, 0.9))


func _draw_box(r: Rect2, c: Color) -> void:
	draw_rect(r, Color(c.r, c.g, c.b, 0.12), true)
	var edge := Vector2(2, 2)
	draw_rect(Rect2(r.position, Vector2(r.size.x, edge.y)), c)
	draw_rect(Rect2(r.position + Vector2(0, r.size.y - edge.y), Vector2(r.size.x, edge.y)), c)
	draw_rect(Rect2(r.position, Vector2(edge.x, r.size.y)), c)
	draw_rect(Rect2(r.position + Vector2(r.size.x - edge.x, 0), Vector2(edge.x, r.size.y)), c)
