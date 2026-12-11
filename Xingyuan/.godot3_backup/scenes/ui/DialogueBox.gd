extends CanvasLayer
## 对话 UI：只负责显示 DialogueManager 派发的台词，推进由玩家输入触发。
## 提示文本从 data/ui_text.json 读取（硬约束 12）。

var _panel
var _speaker
var _text

func _ready():
	layer = 50
	visible = false
	_panel = PanelContainer.new()
	_panel.rect_position = Vector2(80, 500)
	_panel.rect_min_size = Vector2(1120, 170)
	add_child(_panel)
	var margin = MarginContainer.new()
	margin.add_constant_override("margin_left", 20)
	margin.add_constant_override("margin_right", 20)
	margin.add_constant_override("margin_top", 12)
	margin.add_constant_override("margin_bottom", 12)
	_panel.add_child(margin)
	var box = VBoxContainer.new()
	margin.add_child(box)
	_speaker = Label.new()
	_text = Label.new()
	_text.autowrap = true
	_text.rect_min_size = Vector2(1060, 0)
	var hint = Label.new()
	hint.text = GameState.ui_text("dialogue_hint")
	hint.align = Label.ALIGN_RIGHT
	box.add_child(_speaker)
	box.add_child(_text)
	box.add_child(hint)

	DialogueManager.connect("dialogue_started", self, "_on_started")
	DialogueManager.connect("line_advanced", self, "_on_line_advanced")
	DialogueManager.connect("dialogue_finished", self, "_on_finished")

func _unhandled_input(event):
	if not visible:
		return
	if event.is_action_pressed("ui_accept"):
		DialogueManager.advance()
		get_viewport().set_input_as_handled()

func _on_started(_dialogue_id, _lines):
	visible = true

func _on_line_advanced(_index, line):
	visible = true
	_speaker.text = str(_dget(line, "speaker", ""))
	_text.text = str(_dget(line, "text", ""))

func _on_finished(_dialogue_id):
	visible = false

func _dget(dict, key, fallback = null):
	if dict is Dictionary and dict.has(key):
		return dict[key]
	return fallback
