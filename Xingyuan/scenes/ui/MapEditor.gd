extends Node2D
## 触发器 / 碰撞箱 前端编辑器（Godot 4.7）。
## F8 显隐。空白处左键拖拽 = 新建矩形；已有矩形上左键按下 = 选中并可拖动。
## 选中后：T 在「触发器 / 碰撞箱」之间改判，E 打开属性面板，Delete 删除，D 复制，Esc 取消。
## 编辑以差分保存到 user://map_edits/<map_id>.json，不改动 res:// 原始地图数据。

signal changed()
signal saved(map_id: String)
signal rects_changed()
signal selection_changed(info: Dictionary)

enum MODE { TRIGGER, COLLISION }

const MIN_SIZE := 8.0
const COPY_OFFSET := 16
const FONT_PATH := "res://assets/fonts/simkai.ttf"

const COL_TRIGGER := Color(0.2, 0.75, 1.0, 0.85)
const COL_BOX := Color(1.0, 0.45, 0.2, 0.85)
const COL_SEL := Color(0.35, 1.0, 0.55, 1.0)
const COL_DRAFT := Color(1.0, 0.95, 0.2, 0.9)

var _map_id := ""
var _mode: int = MODE.TRIGGER
var _active := false

var _drawing := false
var _start := Vector2.ZERO
var _cur := Vector2.ZERO

var _base_triggers: Array = []
var _base_boxes: Array = []
var _add_triggers: Array = []
var _add_boxes: Array = []
var _del_triggers: Array = []
var _del_boxes: Array = []

var _sel_kind := ""
var _sel_id := ""
var _sel_index := -1
var _moving := false
var _move_from := Vector2.ZERO
var _move_orig := Rect2()

var _ui: CanvasLayer
var _props: AcceptDialog
var _p_kind: OptionButton
var _p_label: LineEdit
var _p_active: CheckBox
var _p_repeat: CheckBox
var _p_actions: TextEdit
var _p_id: Label
var _r_x: LineEdit
var _r_y: LineEdit
var _r_w: LineEdit
var _r_h: LineEdit
var _font: Font = null


func _ready() -> void:
	z_index = 100
	set_process_unhandled_input(true)
	_font = load(FONT_PATH) as Font
	if _font == null:
		_font = ThemeDB.fallback_font
	_build_ui()
	set_active(false)


func _build_ui() -> void:
	_ui = CanvasLayer.new()
	_ui.layer = 18
	add_child(_ui)

	_props = AcceptDialog.new()
	_props.title = "矩形属性"
	_props.ok_button_text = "应用"
	_ui.add_child(_props)

	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(420, 0)
	_props.add_child(box)

	var row1 := HBoxContainer.new()
	box.add_child(row1)
	row1.add_child(_mk_label("类型"))
	_p_kind = OptionButton.new()
	_p_kind.add_item("触发器", 0)
	_p_kind.add_item("碰撞箱", 1)
	_p_kind.custom_minimum_size = Vector2(110, 0)
	row1.add_child(_p_kind)
	row1.add_child(_mk_label("  标签"))
	_p_label = LineEdit.new()
	_p_label.custom_minimum_size = Vector2(160, 0)
	row1.add_child(_p_label)

	var row2 := HBoxContainer.new()
	box.add_child(row2)
	row2.add_child(_mk_label("ID  "))
	_p_id = _mk_label("")
	row2.add_child(_p_id)

	var row3 := HBoxContainer.new()
	box.add_child(row3)
	row3.add_child(_mk_label("x"))
	_r_x = _mk_num(row3)
	row3.add_child(_mk_label(" y"))
	_r_y = _mk_num(row3)
	row3.add_child(_mk_label(" w"))
	_r_w = _mk_num(row3)
	row3.add_child(_mk_label(" h"))
	_r_h = _mk_num(row3)

	var row4 := HBoxContainer.new()
	box.add_child(row4)
	_p_active = CheckBox.new()
	_p_active.text = "激活"
	_p_active.button_pressed = true
	row4.add_child(_p_active)
	_p_repeat = CheckBox.new()
	_p_repeat.text = "可重复触发"
	_p_repeat.button_pressed = true
	row4.add_child(_p_repeat)

	box.add_child(_mk_label("actions（JSON 数组，踩到时按顺序执行）"))
	_p_actions = TextEdit.new()
	_p_actions.custom_minimum_size = Vector2(400, 130)
	box.add_child(_p_actions)

	var row5 := HBoxContainer.new()
	box.add_child(row5)
	var btn_del := Button.new()
	btn_del.text = "删除该矩形"
	btn_del.connect("pressed", Callable(self, "_on_props_delete"))
	row5.add_child(btn_del)
	var btn_copy := Button.new()
	btn_copy.text = "复制一份"
	btn_copy.connect("pressed", Callable(self, "_on_props_duplicate"))
	row5.add_child(btn_copy)

	_props.confirmed.connect(_apply_props)


func _mk_label(text: String) -> Label:
	var lb := Label.new()
	lb.text = text
	return lb


func _mk_num(parent: Node) -> LineEdit:
	var le := LineEdit.new()
	le.custom_minimum_size = Vector2(62, 0)
	parent.add_child(le)
	return le


func bind_map(map_id: String) -> void:
	_map_id = map_id
	clear_edits()
	_base_triggers = MapManager.get_triggers().duplicate(true)
	_base_boxes = MapManager.get_collision_boxes().duplicate(true)
	load_edits(map_id)


func set_active(value: bool) -> void:
	_active = value
	visible = value
	if not value and _props != null:
		_props.hide()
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
	_clear_selection()


func current_triggers() -> Array:
	var out: Array = []
	for t in _base_triggers:
		if t is Dictionary and _del_triggers.has(str(t.get("id", ""))):
			continue
		out.append(t)
	for t in _add_triggers:
		out.append(t)
	return out


func current_boxes() -> Array:
	var out: Array = []
	for b in _base_boxes:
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
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://map_edits"))
	var payload := {
		"map_id": _map_id,
		"version": 2,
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


func get_selection() -> Dictionary:
	if _sel_kind == "trigger":
		var t := _find_trigger(_sel_id)
		if not t.is_empty():
			return {"kind": "trigger", "id": _sel_id, "rect": _rect_of_trigger(t), "data": t}
	elif _sel_kind == "box":
		var boxes := current_boxes()
		if _sel_index >= 0 and _sel_index < boxes.size():
			return {"kind": "box", "index": _sel_index, "rect": _rect_of_box(boxes[_sel_index])}
	return {}


func _select(hit: Dictionary) -> void:
	_sel_kind = str(hit.get("kind", ""))
	_sel_id = str(hit.get("id", ""))
	_sel_index = int(hit.get("index", -1))
	queue_redraw()
	selection_changed.emit(get_selection())


func _clear_selection() -> void:
	_sel_kind = ""
	_sel_id = ""
	_sel_index = -1
	queue_redraw()
	selection_changed.emit({})


func _pick_at(p: Vector2) -> Dictionary:
	var triggers := current_triggers()
	for i in range(triggers.size() - 1, -1, -1):
		var t: Variant = triggers[i]
		if t is Dictionary:
			var r := _rect_of_trigger(t)
			if r.size.x > 0.0 and r.size.y > 0.0 and r.has_point(p):
				return {"kind": "trigger", "id": str(t.get("id", "")), "index": i, "rect": r}
	var boxes := current_boxes()
	for i in range(boxes.size() - 1, -1, -1):
		var br := _rect_of_box(boxes[i])
		if br.size.x > 0.0 and br.size.y > 0.0 and br.has_point(p):
			return {"kind": "box", "index": i, "rect": br}
	return {}


func _find_trigger(id: String) -> Dictionary:
	if id == "":
		return {}
	for t in current_triggers():
		if t is Dictionary and str(t.get("id", "")) == id:
			return t
	return {}


func _rect_of_trigger(t: Dictionary) -> Rect2:
	var rect: Variant = t.get("rect", [])
	if rect is Array and rect.size() >= 4:
		return Rect2(float(rect[0]), float(rect[1]), float(rect[2]), float(rect[3]))
	return Rect2()


func _rect_of_box(b: Variant) -> Rect2:
	if b is Array and b.size() >= 4:
		return Rect2(float(b[0]), float(b[1]), float(b[2]), float(b[3]))
	return Rect2()


func _rect_vals(r: Rect2) -> Array:
	return [int(r.position.x), int(r.position.y), int(r.size.x), int(r.size.y)]


func _new_trigger(r: Rect2) -> Dictionary:
	return {
		"id": "edit_trigger_" + str(Time.get_ticks_usec()),
		"kind": "edited",
		"rect": _rect_vals(r),
		"label": "编辑触发器",
		"active": true,
		"repeatable": true,
		"actions": [],
	}


## 程序化建矩形（供自检与外部调用）：as_trigger=true 建触发器，false 建碰撞箱。
func create_rect(r: Rect2, as_trigger: bool) -> Dictionary:
	var backup := _mode
	_mode = MODE.TRIGGER if as_trigger else MODE.COLLISION
	_commit_rect(r.position, r.position + r.size)
	_mode = backup
	return get_selection()


## 把当前选中的矩形转为指定类型（"trigger" / "box"）。
func convert_selected_to(target_kind: String) -> bool:
	return convert_selected(target_kind)


## 选中某个触发器（按 id）。
func select_trigger(id: String) -> bool:
	var t := _find_trigger(id)
	if t.is_empty():
		return false
	_select({"kind": "trigger", "id": id, "index": -1, "rect": _rect_of_trigger(t)})
	return true


## 选中第 idx 个碰撞箱。
func select_box(idx: int) -> bool:
	var boxes := current_boxes()
	if idx < 0 or idx >= boxes.size():
		return false
	_select({"kind": "box", "index": idx, "rect": _rect_of_box(boxes[idx])})
	return true


## 把选中矩形整块平移/改尺寸（供属性弹窗与自检）。
func resize_selected(r: Rect2) -> bool:
	if _sel_kind == "":
		return false
	_move_selected_to(r)
	return true

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("map_editor_toggle"):
		set_active(not _active)
		get_viewport().set_input_as_handled()
		return
	if not _active:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		var key := event as InputEventKey
		match key.keycode:
			KEY_1:
				_mode = MODE.TRIGGER
				get_viewport().set_input_as_handled()
				return
			KEY_2:
				_mode = MODE.COLLISION
				get_viewport().set_input_as_handled()
				return
			KEY_T:
				convert_selected("box" if _sel_kind == "trigger" else "trigger")
				get_viewport().set_input_as_handled()
				return
			KEY_E:
				open_props()
				get_viewport().set_input_as_handled()
				return
			KEY_DELETE, KEY_BACKSPACE:
				delete_selected()
				get_viewport().set_input_as_handled()
				return
			KEY_D:
				duplicate_selected()
				get_viewport().set_input_as_handled()
				return
			KEY_ESCAPE:
				if _props != null and _props.visible:
					_props.hide()
				else:
					_clear_selection()
				get_viewport().set_input_as_handled()
				return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		var p := get_global_mouse_position() - _world_origin()
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				var hit := _pick_at(p)
				if not hit.is_empty():
					_select(hit)
					_moving = true
					_move_from = p
					_move_orig = hit["rect"]
				else:
					_clear_selection()
					_drawing = true
					_start = p
					_cur = p
			else:
				if _drawing:
					_drawing = false
					_commit_rect(_start, p)
				elif _moving:
					_moving = false
					apply_to_map()
					rects_changed.emit()
			get_viewport().set_input_as_handled()
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			_delete_at(p)
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion:
		if _drawing:
			_cur = get_global_mouse_position() - _world_origin()
			queue_redraw()
		elif _moving:
			var mp := get_global_mouse_position() - _world_origin()
			var d := mp - _move_from
			if abs(d.x) >= 1.0 or abs(d.y) >= 1.0:
				_move_selected_to(Rect2(_move_orig.position + d, _move_orig.size))


func _world_origin() -> Vector2:
	var world := get_parent() as Node2D
	return world.global_position if world != null else Vector2.ZERO


func _commit_rect(a: Vector2, b: Vector2) -> void:
	var r := Rect2(a, b - a).abs()
	if r.size.x < MIN_SIZE or r.size.y < MIN_SIZE:
		return
	if _mode == MODE.TRIGGER:
		var t := _new_trigger(r)
		_add_triggers.append(t)
		apply_to_map()
		_select({"kind": "trigger", "id": str(t["id"]), "index": -1, "rect": r})
	else:
		_add_boxes.append(_rect_vals(r))
		apply_to_map()
		_select({"kind": "box", "index": current_boxes().size() - 1, "rect": r})
	rects_changed.emit()


func _move_selected_to(r: Rect2) -> void:
	var vals := _rect_vals(r)
	if _sel_kind == "trigger":
		var t := _find_trigger(_sel_id)
		if t.is_empty():
			return
		t["rect"] = vals
	elif _sel_kind == "box":
		var boxes := current_boxes()
		if _sel_index < 0 or _sel_index >= boxes.size():
			return
		var b: Variant = boxes[_sel_index]
		if not (b is Array) or b.size() < 4:
			return
		b[0] = vals[0]
		b[1] = vals[1]
		b[2] = vals[2]
		b[3] = vals[3]
	else:
		return
	apply_to_map()
	queue_redraw()


func convert_selected(target_kind: String) -> bool:
	var sel := get_selection()
	if sel.is_empty():
		return false
	var r: Rect2 = sel["rect"]
	if sel["kind"] == "trigger" and target_kind == "box":
		_remove_trigger(_sel_id)
		_add_boxes.append(_rect_vals(r))
		apply_to_map()
		_select({"kind": "box", "index": current_boxes().size() - 1, "rect": r})
		rects_changed.emit()
		return true
	if sel["kind"] == "box" and target_kind == "trigger":
		_remove_box_by_index(_sel_index)
		var t := _new_trigger(r)
		_add_triggers.append(t)
		apply_to_map()
		_select({"kind": "trigger", "id": str(t["id"]), "index": -1, "rect": r})
		rects_changed.emit()
		return true
	return false


func delete_selected() -> bool:
	if _sel_kind == "trigger":
		_remove_trigger(_sel_id)
	elif _sel_kind == "box":
		_remove_box_by_index(_sel_index)
	else:
		return false
	_sel_kind = ""
	_sel_id = ""
	_sel_index = -1
	apply_to_map()
	rects_changed.emit()
	selection_changed.emit({})
	return true


func duplicate_selected() -> bool:
	var sel := get_selection()
	if sel.is_empty():
		return false
	var r: Rect2 = sel["rect"]
	var moved := Rect2(r.position + Vector2(COPY_OFFSET, COPY_OFFSET), r.size)
	if sel["kind"] == "trigger":
		var src: Dictionary = sel["data"]
		var t := _new_trigger(moved)
		t["label"] = str(src.get("label", "编辑触发器"))
		t["active"] = bool(src.get("active", true))
		t["repeatable"] = bool(src.get("repeatable", true))
		var acts: Variant = src.get("actions", [])
		t["actions"] = acts.duplicate(true) if acts is Array else []
		_add_triggers.append(t)
		apply_to_map()
		_select({"kind": "trigger", "id": str(t["id"]), "index": -1, "rect": moved})
	else:
		_add_boxes.append(_rect_vals(moved))
		apply_to_map()
		_select({"kind": "box", "index": current_boxes().size() - 1, "rect": moved})
	rects_changed.emit()
	return true


func _remove_trigger(id: String) -> void:
	if id == "":
		return
	for i in range(_add_triggers.size() - 1, -1, -1):
		var t: Variant = _add_triggers[i]
		if t is Dictionary and str(t.get("id", "")) == id:
			_add_triggers.remove_at(i)
			return
	if not _del_triggers.has(id):
		_del_triggers.append(id)


func _remove_box_by_index(idx: int) -> void:
	var boxes := current_boxes()
	if idx < 0 or idx >= boxes.size():
		return
	var b: Variant = boxes[idx]
	for i in range(_add_boxes.size() - 1, -1, -1):
		if _add_boxes[i] == b:
			_add_boxes.remove_at(i)
			return
	if not _del_boxes.has(b):
		_del_boxes.append(b)


func _delete_at(p: Vector2) -> void:
	var hit := _pick_at(p)
	if hit.is_empty():
		_clear_selection()
		return
	_select(hit)
	delete_selected()


func open_props() -> void:
	var sel := get_selection()
	if sel.is_empty():
		return
	var r: Rect2 = sel["rect"]
	_r_x.text = str(int(r.position.x))
	_r_y.text = str(int(r.position.y))
	_r_w.text = str(int(r.size.x))
	_r_h.text = str(int(r.size.y))
	if sel["kind"] == "trigger":
		var t: Dictionary = sel["data"]
		_p_kind.select(0)
		_p_id.text = str(t.get("id", ""))
		_p_label.text = str(t.get("label", ""))
		_p_label.editable = true
		_p_active.button_pressed = bool(t.get("active", true))
		_p_repeat.button_pressed = bool(t.get("repeatable", true))
		var acts: Variant = t.get("actions", [])
		_p_actions.text = JSON.stringify(acts if acts is Array else [], "  ")
		_p_actions.editable = true
		_p_active.disabled = false
		_p_repeat.disabled = false
	else:
		_p_kind.select(1)
		_p_id.text = "collision_box（索引 " + str(_sel_index) + "）"
		_p_label.text = ""
		_p_label.editable = false
		_p_active.button_pressed = true
		_p_repeat.button_pressed = false
		_p_actions.text = "（碰撞箱没有 actions）"
		_p_actions.editable = false
		_p_active.disabled = true
		_p_repeat.disabled = true
	_props.popup_centered(Vector2(460, 470))


func _apply_props() -> void:
	var sel := get_selection()
	if sel.is_empty():
		return
	var target_kind: String = "trigger" if _p_kind.selected == 0 else "box"
	if target_kind != sel["kind"]:
		convert_selected(target_kind)
		sel = get_selection()
		if sel.is_empty():
			return
	var r := Rect2(
		float(_r_x.text.to_float()),
		float(_r_y.text.to_float()),
		maxf(MIN_SIZE, float(_r_w.text.to_float())),
		maxf(MIN_SIZE, float(_r_h.text.to_float())))
	_move_selected_to(r)
	if sel["kind"] == "trigger":
		var t := _find_trigger(_sel_id)
		if t.is_empty():
			return
		t["label"] = _p_label.text
		t["active"] = _p_active.button_pressed
		t["repeatable"] = _p_repeat.button_pressed
		var parsed: Variant = JSON.parse_string(_p_actions.text)
		if parsed is Array:
			t["actions"] = parsed
		apply_to_map()
	rects_changed.emit()


func _on_props_delete() -> void:
	_props.hide()
	delete_selected()


func _on_props_duplicate() -> void:
	_props.hide()
	duplicate_selected()


func selection_hint() -> String:
	var sel := get_selection()
	if sel.is_empty():
		return "未选中 · 画笔：" + get_mode_name() + " · 空白处拖拽新建"
	var r: Rect2 = sel["rect"]
	var kind_text := "触发器" if sel["kind"] == "trigger" else "碰撞箱"
	return "已选中 " + kind_text + " [%d,%d %dx%d] · T 改判 · E 属性 · D 复制 · Del 删除" % [int(r.position.x), int(r.position.y), int(r.size.x), int(r.size.y)]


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
	var sel := get_selection()
	var sel_rect := Rect2()
	if not sel.is_empty():
		sel_rect = sel["rect"]
	for t in current_triggers():
		if t is Dictionary:
			var r := _rect_of_trigger(t)
			if r.size.x > 0.0:
				_draw_box(r, COL_TRIGGER)
				_draw_label(str(t.get("id", "")), r.position + Vector2(3, -4), COL_TRIGGER)
	for b in current_boxes():
		var br := _rect_of_box(b)
		if br.size.x > 0.0:
			_draw_box(br, COL_BOX)
	if sel_rect.size.x > 0.0:
		_draw_selection(sel_rect)
	if _drawing:
		var draft := Rect2(_start, _cur - _start).abs()
		_draw_box(draft, COL_DRAFT)
		_draw_label("%d x %d" % [int(draft.size.x), int(draft.size.y)], draft.position + Vector2(3, -4), COL_DRAFT)


func _draw_selection(r: Rect2) -> void:
	draw_rect(r, Color(COL_SEL.r, COL_SEL.g, COL_SEL.b, 0.10), true)
	var pad := 3.0
	var outer := Rect2(r.position - Vector2(pad, pad), r.size + Vector2(pad * 2.0, pad * 2.0))
	draw_rect(outer, COL_SEL, false, 2.0)
	var hs := 5.0
	var corners := [
		outer.position,
		outer.position + Vector2(outer.size.x, 0),
		outer.position + Vector2(0, outer.size.y),
		outer.position + outer.size,
	]
	for corner in corners:
		draw_rect(Rect2(corner - Vector2(hs, hs), Vector2(hs * 2.0, hs * 2.0)), COL_SEL, true)


func _draw_box(r: Rect2, c: Color) -> void:
	draw_rect(r, Color(c.r, c.g, c.b, 0.12), true)
	var edge := Vector2(2, 2)
	draw_rect(Rect2(r.position, Vector2(r.size.x, edge.y)), c)
	draw_rect(Rect2(r.position + Vector2(0, r.size.y - edge.y), Vector2(r.size.x, edge.y)), c)
	draw_rect(Rect2(r.position, Vector2(edge.x, r.size.y)), c)
	draw_rect(Rect2(r.position + Vector2(r.size.x - edge.x, 0), Vector2(edge.x, r.size.y)), c)


func _draw_label(text: String, at: Vector2, color: Color) -> void:
	if _font == null or text == "":
		return
	draw_string(_font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 13, color)
