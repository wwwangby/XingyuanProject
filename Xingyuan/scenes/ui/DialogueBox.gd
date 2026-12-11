extends CanvasLayer
## 对话 UI：显示数据驱动台词，提供选项按钮；选项/推进通过 node_selected 回传场景层。

signal node_selected(dialogue_id: String, node_id: String, option_index: int)

var _panel: PanelContainer
var _speaker: Label
var _text: Label
var _options: VBoxContainer
var _hint: Label
var _lines: Array = []
var _dialogue_id := ""
var _index := 0
var _awaiting_choice := false
var _story_mode := false
var _portrait: Sprite2D
var _portrait_marks := {"xingqi": "player"}


func _make_portrait() -> void:
	if _portrait != null and is_instance_valid(_portrait):
		return
	_portrait = Sprite2D.new()
	_portrait.name = "Portrait"
	_portrait.position = Vector2(135, -115)
	add_child(_portrait)


func _set_portrait(mark: String) -> void:
	_make_portrait()
	if not FileAccess.file_exists("res://assets/images/" + mark + ".jpg"):
		mark = "player"
	var path: String = "res://assets/images/" + mark + ".jpg"
	var tex := load(path) as Texture2D
	if tex == null:
		_portrait.texture = null
		return
	_portrait.texture = tex
	var target_h := 180.0
	_portrait.scale = Vector2(target_h / float(tex.get_height()), target_h / float(tex.get_height()))
	_portrait.position.x = 135.0

func _ready() -> void:
	layer = 50
	visible = false
	_panel = PanelContainer.new()
	_panel.position = Vector2(80, 480)
	_panel.custom_minimum_size = Vector2(1120, 200)
	add_child(_panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 20)
	margin.add_theme_constant_override("margin_right", 20)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	_panel.add_child(margin)
	var box := VBoxContainer.new()
	margin.add_child(box)
	_speaker = Label.new()
	_text = Label.new()
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size = Vector2(1060, 0)
	_options = VBoxContainer.new()
	_hint = Label.new()
	_hint.text = "空格 / 点击继续"
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	box.add_child(_speaker)
	box.add_child(_text)
	box.add_child(_options)
	box.add_child(_hint)

## 事件驱动模式：每次只显示 StoryManager 当前节点，推进由 node_entered 信号驱动。
func show_node(dialogue_id: String, node_id: String, node: Dictionary) -> void:
	_story_mode = true
	_dialogue_id = dialogue_id
	_lines = [{
		"speaker": str(node.get("speaker", "")),
		"text": str(node.get("text", "")),
		"portrait": str(node.get("portrait", "")),
		"node_id": node_id,
		"options": node.get("options", []),
	}]
	_index = 0
	visible = true
	_show_line()

func start_data(lines: Array, dialogue_id: String) -> void:
	_story_mode = false
	_lines = lines.duplicate()
	_dialogue_id = dialogue_id
	_index = 0
	visible = true
	_show_line()

func _show_line() -> void:
	_clear_options()
	if _index < 0 or _index >= _lines.size():
		visible = false
		return
	var line: Dictionary = _lines[_index]
	_speaker.text = str(line.get("speaker", ""))
	var mark := str(line.get("portrait", ""))
	if mark == "":
		var speaker := str(line.get("speaker", ""))
		for key in _portrait_marks.keys():
			if speaker.find(str(key)) >= 0:
				mark = str(_portrait_marks[key])
				break
	_set_portrait(mark)
	_text.text = str(line.get("text", ""))
	var opts: Variant = line.get("options", [])
	_awaiting_choice = opts is Array and opts.size() > 0
	if _awaiting_choice:
		_hint.text = "请选择（1-9）："
		for i in range(opts.size()):
			var option: Dictionary = opts[i]
			var button := Button.new()
			button.text = str(i + 1) + ". " + str(option.get("text", ""))
			var idx := i
			button.pressed.connect(_on_option_pressed.bind(idx))
			_options.add_child(button)
	else:
		_hint.text = "空格 / 点击继续"

func _clear_options() -> void:
	for child in _options.get_children():
		child.queue_free()

func _on_option_pressed(index: int) -> void:
	if not _awaiting_choice:
		return
	_awaiting_choice = false
	var line: Dictionary = _lines[_index]
	node_selected.emit(_dialogue_id, str(line.get("node_id", "")), index)
	_advance_local()

func _advance_local() -> void:
	if _story_mode:
		return
	_index += 1
	if _index >= _lines.size():
		visible = false
		return
	_show_line()

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if _awaiting_choice and event is InputEventKey:
		var key := event as InputEventKey
		if key.pressed and key.keycode >= KEY_1 and key.keycode <= KEY_9:
			var idx := key.keycode - KEY_1
			var line: Dictionary = _lines[_index]
			var opts: Variant = line.get("options", [])
			if opts is Array and idx < opts.size():
				_on_option_pressed(idx)
			get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("ui_accept"):
		if not _awaiting_choice:
			var line: Dictionary = _lines[_index]
			node_selected.emit(_dialogue_id, str(line.get("node_id", "")), -1)
			_advance_local()
		get_viewport().set_input_as_handled()
