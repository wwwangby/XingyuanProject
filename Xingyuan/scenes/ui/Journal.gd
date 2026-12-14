extends CanvasLayer
## 星缘手账（Tab）：展示数据驱动的新手任务、完成进度与操作提示。

var _steps_box: VBoxContainer
var _title: Label
var _summary: Label
var _progress: Label
var _current: Label


func _ready() -> void:
	layer = 35
	visible = false
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.025, 0.03, 0.06, 0.76)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(shade)

	var panel := PanelContainer.new()
	panel.position = Vector2(250, 70)
	panel.custom_minimum_size = Vector2(780, 570)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.075, 0.08, 0.13, 0.98)
	style.set_corner_radius_all(18)
	style.set_border_width_all(2)
	style.border_color = Color(0.95, 0.77, 0.38, 0.72)
	style.shadow_color = Color(0, 0, 0, 0.45)
	style.shadow_size = 22
	style.content_margin_left = 28
	style.content_margin_right = 28
	style.content_margin_top = 22
	style.content_margin_bottom = 22
	panel.add_theme_stylebox_override("panel", style)
	root.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	_title = _label(box, 30, Color(1.0, 0.88, 0.56))
	_summary = _label(box, 17, Color(0.76, 0.80, 0.91))
	_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_progress = _label(box, 18, Color(0.55, 0.90, 1.0))
	_current = _label(box, 20, Color(1.0, 0.96, 0.79))
	_current.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_current.custom_minimum_size = Vector2(710, 76)
	_steps_box = VBoxContainer.new()
	_steps_box.add_theme_constant_override("separation", 7)
	box.add_child(_steps_box)
	var help := _label(box, 15, Color(0.62, 0.67, 0.79))
	help.text = "F 交互 · C 星脑 · M 小地图 · B 状态书 · F8 地图编辑 · Tab 收起手账"
	GameState.flag_changed.connect(_on_flag_changed)
	_refresh()


func _label(parent: Node, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_journal"):
		visible = not visible
		if visible:
			_refresh()
		get_viewport().set_input_as_handled()


func _on_flag_changed(_flag: String, _value: Variant) -> void:
	if visible:
		_refresh()


func _refresh() -> void:
	if _title == null:
		return
	_title.text = "星缘手账  /  " + str(QuestManager.quest.get("title", "自由探索"))
	_summary.text = str(QuestManager.quest.get("summary", "校园中还有许多尚未调查的地方。"))
	var total := QuestManager.get_steps().size()
	var done := QuestManager.get_completed_count()
	_progress.text = "探索进度  %d / %d" % [done, total]
	var step := QuestManager.get_current_step()
	if step.is_empty():
		_current.text = "当前目标\n" + QuestManager.get_objective_text()
	else:
		_current.text = "当前目标\n%s\n%s" % [str(step.get("text", "")), str(step.get("hint", ""))]
	for child in _steps_box.get_children():
		child.queue_free()
	for item in QuestManager.get_steps():
		if not (item is Dictionary):
			continue
		var complete := bool(GameState.get_flag(str(item.get("flag", "")), false))
		var row := _label(_steps_box, 17, Color(0.55, 0.95, 0.70) if complete else Color(0.88, 0.89, 0.94))
		row.text = ("✓  " if complete else "◇  ") + str(item.get("text", "未命名目标"))
