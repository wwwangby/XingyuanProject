extends CanvasLayer
## 对话 UI（galgame 风格）：圆角半透明底板 + 姓名条 + 立绘 + 选项按钮。
## 选项/推进通过 node_selected 信号回传场景层；不直接改剧情状态。

signal node_selected(dialogue_id: String, node_id: String, option_index: int)

const TEXT_COLOR := Color(0.96, 0.95, 0.93, 1.0)
const NAME_COLOR := Color(1.0, 0.88, 0.68, 1.0)
const HINT_COLOR := Color(0.80, 0.78, 0.84, 0.9)
const PANEL_BG := Color(0.11, 0.10, 0.14, 0.83)
const PANEL_BORDER := Color(0.86, 0.80, 0.96, 0.30)
const OPTION_BG := Color(0.20, 0.18, 0.26, 0.92)
const OPTION_BG_HOVER := Color(0.34, 0.28, 0.42, 0.96)

var _panel: PanelContainer
var _name_plate: PanelContainer
var _speaker: Label
var _text: Label
var _options: VBoxContainer
var _hint: Label
var _lines: Array = []
var _dialogue_id := ""
var _index := 0
var _awaiting_choice := false
var _story_mode := false
var _portrait: TextureRect
var _portrait_marks := {"xingqi": "player", "星琪": "player", "星颖": "player", "主角": "player", "汪": "player"}


func _make_portrait() -> void:
	if _portrait != null and is_instance_valid(_portrait):
		return
	_portrait = TextureRect.new()
	_portrait.name = "Portrait"
	_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_portrait.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_portrait.visible = false
	add_child(_portrait)


func _set_portrait(mark: String) -> void:
	_make_portrait()
	if mark == "":
		_portrait.visible = false
		_portrait.texture = null
		return
	var path := "res://assets/images/" + mark + ".png"
	if not FileAccess.file_exists(path):
		path = "res://assets/images/" + mark + ".jpg"
	if not FileAccess.file_exists(path):
		_portrait.visible = false
		_portrait.texture = null
		return
	var tex := load(path) as Texture2D
	if tex == null:
		_portrait.visible = false
		return
	_portrait.texture = tex
	var target_h := 430.0
	var ratio := target_h / float(maxi(1, tex.get_height()))
	_portrait.size = Vector2(float(tex.get_width()) * ratio, target_h)
	_portrait.position = Vector2(96.0, 470.0 - target_h)
	_portrait.visible = true


func _style_panel(panel: PanelContainer, bg: Color, border: Color, radius: int) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(radius)
	sb.set_border_width_all(1)
	sb.border_color = border
	sb.shadow_color = Color(0.06, 0.05, 0.08, 0.30)
	sb.shadow_size = 10
	panel.add_theme_stylebox_override("panel", sb)


func _ready() -> void:
	layer = 50
	visible = false
	_make_portrait()
	_panel = PanelContainer.new()
	_panel.position = Vector2(80, 470)
	_panel.custom_minimum_size = Vector2(1120, 210)
	_style_panel(_panel, PANEL_BG, PANEL_BORDER, 16)
	add_child(_panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 34)
	margin.add_theme_constant_override("margin_right", 34)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 16)
	_panel.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	margin.add_child(box)
	_speaker = Label.new()
	_speaker.add_theme_font_size_override("font_size", 26)
	_speaker.add_theme_color_override("font_color", NAME_COLOR)
	_speaker.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.55))
	_speaker.add_theme_constant_override("shadow_offset_y", 2)
	_text = Label.new()
	_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text.custom_minimum_size = Vector2(1050, 0)
	_text.add_theme_font_size_override("font_size", 22)
	_text.add_theme_color_override("font_color", TEXT_COLOR)
	_text.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.45))
	_text.add_theme_constant_override("shadow_offset_y", 1)
	_options = VBoxContainer.new()
	_options.add_theme_constant_override("separation", 6)
	_hint = Label.new()
	_hint.text = "空格 / 点击继续"
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_hint.add_theme_font_size_override("font_size", 15)
	_hint.add_theme_color_override("font_color", HINT_COLOR)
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


func _pick_portrait(line: Dictionary) -> String:
	var mark := str(line.get("portrait", ""))
	if mark != "":
		return mark
	var speaker := str(line.get("speaker", ""))
	for key in _portrait_marks.keys():
		if speaker.find(str(key)) >= 0:
			return str(_portrait_marks[key])
	return ""


func _make_option_button(text: String, idx: int) -> Button:
	var button := Button.new()
	button.text = text
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_font_size_override("font_size", 20)
	button.add_theme_color_override("font_color", TEXT_COLOR)
	button.add_theme_color_override("font_hover_color", Color(1, 1, 1, 1))
	var normal := StyleBoxFlat.new()
	normal.bg_color = OPTION_BG
	normal.set_corner_radius_all(8)
	normal.content_margin_left = 16
	normal.content_margin_right = 16
	normal.content_margin_top = 8
	normal.content_margin_bottom = 8
	var hover := StyleBoxFlat.new()
	hover.bg_color = OPTION_BG_HOVER
	hover.set_corner_radius_all(8)
	hover.set_border_width_all(1)
	hover.border_color = PANEL_BORDER
	hover.content_margin_left = 16
	hover.content_margin_right = 16
	hover.content_margin_top = 8
	hover.content_margin_bottom = 8
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", hover)
	button.add_theme_stylebox_override("focus", hover)
	button.pressed.connect(_on_option_pressed.bind(idx))
	return button


func _show_line() -> void:
	_clear_options()
	if _index < 0 or _index >= _lines.size():
		visible = false
		return
	var line: Dictionary = _lines[_index]
	_speaker.text = str(line.get("speaker", ""))
	_speaker.visible = _speaker.text != ""
	_set_portrait(_pick_portrait(line))
	_text.text = str(line.get("text", ""))
	var opts: Variant = line.get("options", [])
	_awaiting_choice = opts is Array and opts.size() > 0
	if _awaiting_choice:
		_hint.text = "请选择（1-9）"
		for i in range(opts.size()):
			var option: Dictionary = opts[i]
			_options.add_child(_make_option_button(str(i + 1) + ". " + str(option.get("text", "")), i))
	else:
		_hint.text = "空格 / 点击继续"


func _clear_options() -> void:
	for child in _options.get_children():
		_options.remove_child(child)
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
