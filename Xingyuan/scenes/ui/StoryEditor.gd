extends CanvasLayer
## 剧情节点编辑器（Godot 4.7）：F7 显隐。
## 左侧选章节/对话图，中间列节点，右侧编辑台词、立绘、背景、下一节点、选项与 effects。
## 保存写入 story_edits/<graph_id>.json（Storage 目录，默认 user://，不覆盖 res:// 原始文件），
## StoryManager.load_game_data() 会自动把覆盖层贴回内存，保存后立刻生效。

signal changed()
signal saved(graph_id: String, kind: String)
signal request_play(graph_id: String, kind: String)

const EDIT_DIR := "story_edits"   # 相对 Storage.base_dir
const FONT_PATH := "res://assets/fonts/simkai.ttf"

var _active := false
var _kind := ""
var _graph_id := ""
var _doc: Dictionary = {}
var _node_id := ""
var _dirty := false
var _syncing := false

var _root: PanelContainer
var _graph_list: ItemList
var _node_list: ItemList
var _title: Label
var _start_label: Label
var _status: Label
var _f_speaker: LineEdit
var _f_portrait: LineEdit
var _f_bg: LineEdit
var _f_text: TextEdit
var _f_next: OptionButton
var _f_onenter: TextEdit
var _opt_box: VBoxContainer
var _new_dialog: AcceptDialog
var _new_id: LineEdit
var _new_is_chapter: CheckBox


func _ready() -> void:
	layer = 60   # 高于 DialogueBox(50)：编辑器是模态工作区，不能被对话框盖住
	_build()
	set_active(false)


func _build() -> void:
	_root = PanelContainer.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.offset_left = 24
	_root.offset_top = 24
	_root.offset_right = -24
	_root.offset_bottom = -24
	# 不透明底板：编辑器是模态工作区，不该透出下面的地图与 HUD
	var backdrop := StyleBoxFlat.new()
	backdrop.bg_color = Color(0.075, 0.075, 0.105, 0.985)
	backdrop.set_corner_radius_all(14)
	backdrop.set_border_width_all(1)
	backdrop.border_color = Color(0.62, 0.72, 0.96, 0.35)
	backdrop.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	backdrop.shadow_size = 18
	backdrop.set_content_margin_all(16)
	_root.add_theme_stylebox_override("panel", backdrop)
	add_child(_root)

	var outer := VBoxContainer.new()
	_root.add_child(outer)

	var head := HBoxContainer.new()
	outer.add_child(head)
	var t := Label.new()
	t.text = "剧情节点编辑器"
	t.add_theme_font_size_override("font_size", 20)
	head.add_child(t)
	_title = Label.new()
	_title.text = "（未选择）"
	head.add_child(_title)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(spacer)
	var close := Button.new()
	close.text = "关闭（F7）"
	close.connect("pressed", Callable(self, "_on_close"))
	head.add_child(close)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(body)

	# 左：图列表
	var col1 := VBoxContainer.new()
	col1.custom_minimum_size = Vector2(220, 0)
	body.add_child(col1)
	col1.add_child(_mk_label("章节 / 对话图"))
	_graph_list = ItemList.new()
	_graph_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_graph_list.connect("item_selected", Callable(self, "_on_graph_picked"))
	col1.add_child(_graph_list)
	var b_new := Button.new()
	b_new.text = "新建章节…"
	b_new.connect("pressed", Callable(self, "_on_new_graph"))
	col1.add_child(b_new)
	var b_reload := Button.new()
	b_reload.text = "重新扫描数据"
	b_reload.connect("pressed", Callable(self, "_refresh_graphs"))
	col1.add_child(b_reload)

	# 中：节点列表
	var col2 := VBoxContainer.new()
	col2.custom_minimum_size = Vector2(200, 0)
	body.add_child(col2)
	_start_label = _mk_label("起始节点：-")
	col2.add_child(_start_label)
	_node_list = ItemList.new()
	_node_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_node_list.connect("item_selected", Callable(self, "_on_node_picked"))
	col2.add_child(_node_list)
	var nb := HBoxContainer.new()
	col2.add_child(nb)
	var b_add_node := Button.new()
	b_add_node.text = "加节点"
	b_add_node.connect("pressed", Callable(self, "_on_add_node"))
	nb.add_child(b_add_node)
	var b_del_node := Button.new()
	b_del_node.text = "删节点"
	b_del_node.connect("pressed", Callable(self, "_on_del_node"))
	nb.add_child(b_del_node)
	var b_start := Button.new()
	b_start.text = "设为起始"
	b_start.connect("pressed", Callable(self, "_on_set_start"))
	col2.add_child(b_start)

	# 右：节点属性
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(scroll)
	var col3 := VBoxContainer.new()
	col3.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col3.custom_minimum_size = Vector2(520, 0)
	scroll.add_child(col3)

	var r1 := HBoxContainer.new()
	col3.add_child(r1)
	r1.add_child(_mk_label("说话人"))
	_f_speaker = LineEdit.new()
	_f_speaker.custom_minimum_size = Vector2(200, 0)
	r1.add_child(_f_speaker)
	r1.add_child(_mk_label("  立绘"))
	_f_portrait = LineEdit.new()
	_f_portrait.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r1.add_child(_f_portrait)

	var r2 := HBoxContainer.new()
	col3.add_child(r2)
	r2.add_child(_mk_label("背景"))
	_f_bg = LineEdit.new()
	_f_bg.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r2.add_child(_f_bg)

	col3.add_child(_mk_label("台词"))
	_f_text = TextEdit.new()
	_f_text.custom_minimum_size = Vector2(0, 96)
	col3.add_child(_f_text)

	var r3 := HBoxContainer.new()
	col3.add_child(r3)
	r3.add_child(_mk_label("下一节点"))
	_f_next = OptionButton.new()
	_f_next.custom_minimum_size = Vector2(220, 0)
	r3.add_child(_f_next)
	r3.add_child(_mk_label("  进入时 effects（JSON 数组）"))
	var dummy := Control.new()
	r3.add_child(dummy)

	_f_onenter = TextEdit.new()
	_f_onenter.custom_minimum_size = Vector2(0, 64)
	col3.add_child(_f_onenter)

	var r4 := HBoxContainer.new()
	col3.add_child(r4)
	r4.add_child(_mk_label("选项"))
	var b_add_opt := Button.new()
	b_add_opt.text = "加选项"
	b_add_opt.connect("pressed", Callable(self, "_on_add_option"))
	r4.add_child(b_add_opt)
	var b_del_opt := Button.new()
	b_del_opt.text = "删末项"
	b_del_opt.connect("pressed", Callable(self, "_on_del_option"))
	r4.add_child(b_del_opt)

	_opt_box = VBoxContainer.new()
	col3.add_child(_opt_box)

	var bar := HBoxContainer.new()
	outer.add_child(bar)
	_status = Label.new()
	_status.text = "就绪"
	_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(_status)
	var b_apply := Button.new()
	b_apply.text = "应用字段到节点"
	b_apply.connect("pressed", Callable(self, "_on_apply_fields"))
	bar.add_child(b_apply)
	var b_save := Button.new()
	b_save.text = "保存（覆盖层）"
	b_save.connect("pressed", Callable(self, "_on_save"))
	bar.add_child(b_save)
	var b_play := Button.new()
	b_play.text = "立即试玩"
	b_play.connect("pressed", Callable(self, "_on_play"))
	bar.add_child(b_play)
	var b_export := Button.new()
	b_export.text = "写回 res://"
	b_export.connect("pressed", Callable(self, "_on_write_back"))
	bar.add_child(b_export)

	_new_dialog = AcceptDialog.new()
	_new_dialog.title = "新建章节"
	_new_dialog.ok_button_text = "创建"
	add_child(_new_dialog)
	var nv := VBoxContainer.new()
	_new_dialog.add_child(nv)
	_new_id = LineEdit.new()
	_new_id.placeholder_text = "章节 id，例如 chapter_02"
	_new_id.custom_minimum_size = Vector2(320, 0)
	nv.add_child(_new_id)
	_new_is_chapter = CheckBox.new()
	_new_is_chapter.text = "作为章节（勾选）／对话图（不勾）"
	_new_is_chapter.button_pressed = true
	nv.add_child(_new_is_chapter)
	# 统一输入框外观（深色底板上默认边框不可见）
	for c in [_f_speaker, _f_portrait, _f_bg, _new_id]:
		_style_input(c)
	for c in [_f_text, _f_onenter]:
		_style_input(c, true)
	_new_dialog.confirmed.connect(_on_new_graph_confirmed)


func _style_input(c: Control, tall: bool = false) -> void:
	# 深色底板上 LineEdit/TextEdit 默认边框几乎看不见，手动补一层
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.13, 0.14, 0.19, 1.0)
	normal.set_corner_radius_all(6)
	normal.set_border_width_all(1)
	normal.border_color = Color(0.42, 0.48, 0.66, 0.55)
	normal.set_content_margin_all(6)
	var focus := normal.duplicate() as StyleBoxFlat
	focus.border_color = Color(0.55, 0.78, 1.0, 0.95)
	focus.bg_color = Color(0.16, 0.18, 0.24, 1.0)
	if c is LineEdit:
		c.add_theme_stylebox_override("normal", normal)
		c.add_theme_stylebox_override("focus", focus)
		c.add_theme_color_override("font_color", Color(0.95, 0.96, 1.0, 1.0))
		c.add_theme_color_override("font_placeholder_color", Color(0.62, 0.66, 0.78, 0.9))
		c.custom_minimum_size.y = 30 if not tall else 64
	elif c is TextEdit:
		c.add_theme_stylebox_override("normal", normal)
		c.add_theme_stylebox_override("focus", focus)
		c.add_theme_color_override("font_color", Color(0.95, 0.96, 1.0, 1.0))


func _mk_label(text: String) -> Label:
	var lb := Label.new()
	lb.text = text
	return lb


func set_active(value: bool) -> void:
	_active = value
	visible = value
	if value:
		_refresh_graphs()


func is_active() -> bool:
	return _active


func _on_close() -> void:
	set_active(false)


func _refresh_graphs() -> void:
	_graph_list.clear()
	for id in StoryManager.get_chapter_ids():
		_graph_list.add_item("章节 · " + str(id))
		_graph_list.set_item_metadata(_graph_list.item_count - 1, {"kind": "chapter", "id": str(id)})
	for id in StoryManager.get_dialogue_ids():
		_graph_list.add_item("对话 · " + str(id))
		_graph_list.set_item_metadata(_graph_list.item_count - 1, {"kind": "dialogue", "id": str(id)})
	_status.text = "共 %d 个图（%d 章节 / %d 对话）" % [
		_graph_list.item_count, StoryManager.get_chapter_ids().size(), StoryManager.get_dialogue_ids().size()]


func _on_graph_picked(index: int) -> void:
	var meta: Variant = _graph_list.get_item_metadata(index)
	if not (meta is Dictionary):
		return
	_kind = str(meta.get("kind", "chapter"))
	_graph_id = str(meta.get("id", ""))
	var src: Dictionary = {}
	if _kind == "chapter":
		src = StoryManager.chapters.get(_graph_id, {})
	else:
		src = StoryManager.game_dialogues.get(_graph_id, {})
	_doc = src.duplicate(true)
	if not _doc.has("nodes"):
		_doc["nodes"] = {}
	_node_id = ""
	_title.text = "— " + _graph_id
	_refresh_nodes()
	_clear_fields()


func _refresh_nodes() -> void:
	_node_list.clear()
	var nodes: Dictionary = _doc.get("nodes", {})
	var ids: Array = nodes.keys()
	ids.sort()
	for nid in ids:
		var n: Variant = nodes[nid]
		var preview := ""
		if n is Dictionary:
			preview = str(n.get("text", ""))
			if preview.length() > 18:
				preview = preview.substr(0, 18) + "…"
		_node_list.add_item(str(nid) + "  " + preview)
		_node_list.set_item_metadata(_node_list.item_count - 1, str(nid))
	_start_label.text = "起始节点：" + str(_doc.get("start_node", "-"))
	_status.text = "%s · %d 个节点" % [_graph_id, ids.size()]


func _on_node_picked(index: int) -> void:
	var nid := str(_node_list.get_item_metadata(index))
	if nid == "":
		return
	_node_id = nid
	_load_fields()


func _clear_fields() -> void:
	_syncing = true
	_f_speaker.text = ""
	_f_portrait.text = ""
	_f_bg.text = ""
	_f_text.text = ""
	_f_onenter.text = "[]"
	_f_next.clear()
	_f_next.add_item("（结束：null）", 0)
	for child in _opt_box.get_children():
		child.queue_free()
	_syncing = false


func _load_fields() -> void:
	var nodes: Dictionary = _doc.get("nodes", {})
	var node: Dictionary = nodes.get(_node_id, {}) if nodes.get(_node_id) is Dictionary else {}
	_syncing = true
	_f_speaker.text = str(node.get("speaker", ""))
	_f_portrait.text = str(node.get("portrait", "")) if node.get("portrait", null) != null else ""
	_f_bg.text = str(node.get("background", ""))
	_f_text.text = str(node.get("text", ""))
	var oe: Variant = node.get("on_enter", [])
	_f_onenter.text = JSON.stringify(oe if oe is Array else [], "  ")

	_f_next.clear()
	_f_next.add_item("（结束：null）", 0)
	var ids: Array = nodes.keys()
	ids.sort()
	var sel := 0
	for i in range(ids.size()):
		var nid := str(ids[i])
		_f_next.add_item(nid, i + 1)
		_f_next.set_item_metadata(i + 1, nid)
		if nid == str(node.get("next", "")):
			sel = i + 1
	_f_next.select(sel)

	for child in _opt_box.get_children():
		child.queue_free()
	var opts: Variant = node.get("options", [])
	if opts is Array:
		for o in opts:
			if o is Dictionary:
				_add_option_row(o, ids)
	_syncing = false


func _add_option_row(opt: Dictionary, ids: Array) -> void:
	var row := VBoxContainer.new()
	var h1 := HBoxContainer.new()
	row.add_child(h1)
	var txt := LineEdit.new()
	txt.text = str(opt.get("text", ""))
	txt.placeholder_text = "选项文本"
	txt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h1.add_child(txt)
	var nxt := OptionButton.new()
	nxt.add_item("（结束）", 0)
	nxt.custom_minimum_size = Vector2(150, 0)
	var sel := 0
	for i in range(ids.size()):
		nxt.add_item(str(ids[i]), i + 1)
		nxt.set_item_metadata(i + 1, str(ids[i]))
		if str(ids[i]) == str(opt.get("next", "")):
			sel = i + 1
	nxt.select(sel)
	h1.add_child(nxt)
	var eff := LineEdit.new()
	var ev: Variant = opt.get("effects", [])
	eff.text = JSON.stringify(ev if ev is Array else [], "")
	eff.placeholder_text = "effects JSON 数组（可留空 []）"
	row.add_child(eff)
	_opt_box.add_child(row)


func _collect_options() -> Array:
	var out: Array = []
	for row in _opt_box.get_children():
		if not (row is VBoxContainer):
			continue
		var h1 := row.get_child(0) as HBoxContainer
		if h1 == null or h1.get_child_count() < 2:
			continue
		var txt := h1.get_child(0) as LineEdit
		var nxt := h1.get_child(1) as OptionButton
		var eff := row.get_child(1) as LineEdit if row.get_child_count() > 1 else null
		var o := {"text": txt.text if txt != null else ""}
		var target := ""
		if nxt != null and nxt.selected > 0:
			target = str(nxt.get_item_metadata(nxt.selected))
			if target == "":
				target = nxt.get_item_text(nxt.selected)
		o["next"] = target
		var parsed: Variant = JSON.parse_string(eff.text) if eff != null else null
		if parsed is Array:
			o["effects"] = parsed
		out.append(o)
	return out


func _on_apply_fields() -> void:
	if _graph_id == "" or _node_id == "":
		_status.text = "先选一个节点"
		return
	var nodes: Dictionary = _doc.get("nodes", {})
	if not (nodes.get(_node_id) is Dictionary):
		return
	var node: Dictionary = nodes[_node_id]
	node["speaker"] = _f_speaker.text
	var portrait := _f_portrait.text.strip_edges()
	node["portrait"] = null if portrait == "" else portrait
	var bg := _f_bg.text.strip_edges()
	if bg == "":
		node.erase("background")
	else:
		node["background"] = bg
	node["text"] = _f_text.text
	var target := ""
	if _f_next.selected > 0:
		target = str(_f_next.get_item_metadata(_f_next.selected))
	if target == "":
		node["next"] = null
	else:
		node["next"] = target
	var oe: Variant = JSON.parse_string(_f_onenter.text)
	if oe is Array and oe.size() > 0:
		node["on_enter"] = oe
	else:
		node.erase("on_enter")
	var opts := _collect_options()
	if opts.size() > 0:
		node["options"] = opts
	else:
		node.erase("options")
	_doc["nodes"] = nodes
	_dirty = true
	changed.emit()
	_refresh_nodes()
	_status.text = "已应用到节点 " + _node_id + "（还没落盘，点保存）"


func _on_add_node() -> void:
	if _graph_id == "":
		_status.text = "先选一个章节或对话图"
		return
	var nodes: Dictionary = _doc.get("nodes", {})
	var nid := "n_" + str(Time.get_ticks_usec())
	nodes[nid] = {"speaker": "旁白", "text": "", "next": null}
	_doc["nodes"] = nodes
	if str(_doc.get("start_node", "")) == "":
		_doc["start_node"] = nid
	_dirty = true
	_refresh_nodes()
	_node_id = nid
	_load_fields()
	_status.text = "已加节点 " + nid


func _on_del_node() -> void:
	if _node_id == "":
		return
	var nodes: Dictionary = _doc.get("nodes", {})
	if not nodes.has(_node_id):
		return
	nodes.erase(_node_id)
	for nid in nodes.keys():
		var n: Variant = nodes[nid]
		if not (n is Dictionary):
			continue
		if str(n.get("next", "")) == _node_id:
			n["next"] = null
		var opts: Variant = n.get("options", [])
		if opts is Array:
			for o in opts:
				if o is Dictionary and str(o.get("next", "")) == _node_id:
					o["next"] = ""
	_doc["nodes"] = nodes
	if str(_doc.get("start_node", "")) == _node_id:
		var keys: Array = nodes.keys()
		_doc["start_node"] = str(keys[0]) if keys.size() > 0 else ""
	_node_id = ""
	_dirty = true
	_refresh_nodes()
	_clear_fields()
	_status.text = "已删除节点（引用已清理）"


func _on_set_start() -> void:
	if _node_id == "":
		return
	_doc["start_node"] = _node_id
	_dirty = true
	_refresh_nodes()
	_status.text = "起始节点 → " + _node_id


func _on_add_option() -> void:
	if _node_id == "":
		return
	_on_apply_fields()
	var nodes: Dictionary = _doc.get("nodes", {})
	var node: Dictionary = nodes.get(_node_id, {})
	var opts: Variant = node.get("options", [])
	var arr: Array = opts if opts is Array else []
	arr.append({"text": "新选项", "next": "", "effects": []})
	node["options"] = arr
	nodes[_node_id] = node
	_doc["nodes"] = nodes
	_dirty = true
	_load_fields()


func _on_del_option() -> void:
	if _node_id == "":
		return
	_on_apply_fields()
	var nodes: Dictionary = _doc.get("nodes", {})
	var node: Dictionary = nodes.get(_node_id, {})
	var opts: Variant = node.get("options", [])
	if opts is Array and opts.size() > 0:
		opts.remove_at(opts.size() - 1)
		if opts.size() == 0:
			node.erase("options")
		else:
			node["options"] = opts
		nodes[_node_id] = node
		_doc["nodes"] = nodes
		_dirty = true
	_load_fields()


func _on_new_graph() -> void:
	_new_id.text = ""
	_new_dialog.popup_centered(Vector2(380, 160))


func _on_new_graph_confirmed() -> void:
	var nid := _new_id.text.strip_edges()
	if nid == "":
		return
	var is_chapter := _new_is_chapter.button_pressed
	_kind = "chapter" if is_chapter else "dialogue"
	_graph_id = nid
	var first := "n1"
	_doc = {
		"id": nid,
		"title": nid,
		"start_node": first,
		"nodes": {
			first: {"speaker": "旁白", "text": "（新章节的第一句话。）", "next": null},
		},
	}
	if is_chapter:
		_doc["next"] = "map:campus_main"
	_dirty = true
	_save_payload()
	_refresh_graphs()
	_refresh_nodes()
	_node_id = first
	_load_fields()
	_status.text = "已创建 " + nid + "（记得在 registry.json 登记章节 id 才能被剧情引用）"


func _save_payload() -> bool:
	if _graph_id == "":
		return false
	var payload := {"kind": _kind, "id": _graph_id, "doc": _doc}
	var rel := EDIT_DIR + "/" + _graph_id + ".json"
	if not Storage.write_text(rel, JSON.stringify(payload, "  ")):
		_status.text = "写入失败：" + Storage.path(rel)
		return false
	_dirty = false
	saved.emit(_graph_id, _kind)
	return true



func _on_save() -> void:
	if _node_id != "":
		_on_apply_fields()
	if _save_payload():
		StoryManager.load_game_data()
		_status.text = "已保存到 " + Storage.display(EDIT_DIR + "/" + _graph_id + ".json") + " 并热重载"


func _on_play() -> void:
	if _graph_id == "":
		return
	request_play.emit(_graph_id, _kind)


func _on_write_back() -> void:
	if _graph_id == "":
		return
	_on_apply_fields()
	var path := ""
	if _kind == "chapter":
		for entry in StoryManager.registry.get("chapters", []):
			if entry is Dictionary and str(entry.get("id", "")) == _graph_id:
				var fn := str(entry.get("file", ""))
				if fn.begins_with("chapters/"):
					path = "res://data/game/" + fn
				elif fn != "":
					path = "res://data/game/chapters/" + fn
				break
	else:
		path = "res://data/game/dialogues/" + _graph_id + ".json"
	if path == "":
		_status.text = "写回失败：registry 里没有 " + _graph_id
		return
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		_status.text = "写回失败（res:// 只读，请用覆盖层保存）"
		return
	f.store_string(JSON.stringify(_doc, "  "))
	f.close()
	_status.text = "已写回 " + path


func has_edits() -> bool:
	return _dirty

func get_current_graph_id() -> String:
	return _graph_id

func get_current_graph_kind() -> String:
	return _kind

func get_current_node_id() -> String:
	return _node_id


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key := event as InputEventKey
		if key.physical_keycode == KEY_F7:
			set_active(not _active)
			get_viewport().set_input_as_handled()
