extends CanvasLayer
## 调试面板：只用于眼下跑通链路，正式版可整体删除。
## 按钮文本一律从 JSON 取（硬约束 1 / 12）；角色仅以数据 ID 引用。

signal request_scene(scene_id)
signal request_form(form_id)

var _info

func _ready():
	layer = 20
	var panel = PanelContainer.new()
	panel.rect_position = Vector2(20, 120)
	add_child(panel)
	var box = VBoxContainer.new()
	panel.add_child(box)
	_info = Label.new()
	box.add_child(_info)

	var status_effects = GameState._dget(GameState.data, "status_effects", {})
	var tired_name = "tired"
	if status_effects.has("tired"):
		tired_name = str(GameState._dget(status_effects["tired"], "name", "tired"))
	_add_button(box, GameState.ui_text("debug_add_status") % tired_name, "tired", null)
	_add_button(box, GameState.ui_text("debug_add_affection") % GameState.get_char_name("xingqi"), "aff", null)
	_add_button(box, GameState.ui_text("debug_enter_scene") % GameState.ui_text("room_classroom"), "scene", "classroom")
	_add_button(box, GameState.ui_text("debug_enter_scene") % GameState.ui_text("room_campus"), "scene", "campus")
	_add_button(box, GameState.ui_text("debug_next_slot"), "next_slot", null)
	_add_button(box, GameState.ui_text("debug_save"), "save", null)
	_add_button(box, GameState.ui_text("debug_load"), "load", null)

	var form_row = HBoxContainer.new()
	box.add_child(form_row)
	var forms = GameState._dget(GameState.data, "campus_forms", {})
	for form_id in forms.keys():
		var form_data = forms[form_id]
		if form_data is Dictionary:
			_add_button(form_row, str(GameState._dget(form_data, "name", form_id)), "form", str(form_id))

	TimeManager.connect("slot_changed", self, "_on_double")
	TimeManager.connect("day_changed", self, "_on_single")
	GameState.connect("status_changed", self, "_on_single")
	_refresh()

func _add_button(parent, text, action, arg = null):
	var button = Button.new()
	button.text = text
	button.connect("pressed", self, "_on_action", [action, arg])
	parent.add_child(button)

func _on_action(action, arg):
	match action:
		"tired":
			StatusEffectManager.apply("tired")
		"aff":
			GameState.add_affection("xingqi", 20.0)
		"scene":
			emit_signal("request_scene", arg)
		"form":
			emit_signal("request_form", arg)
		"next_slot":
			TimeManager.next_slot()
		"save":
			SaveManager.save_game()
		"load":
			SaveManager.load_game()

func _on_single(_a):
	_refresh()

func _on_double(_a, _b):
	_refresh()

func _refresh():
	_info.text = "第 %d 天 · %s · %s" % [
		TimeManager.day, TimeManager.get_slot(), TimeManager.get_clock_string()]
