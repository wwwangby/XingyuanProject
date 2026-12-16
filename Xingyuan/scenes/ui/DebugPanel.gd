extends CanvasLayer
## 前端开发工具面板（Godot 4.7）：F9 显隐，数据驱动按钮，实时运行时遥测。
## 仅工具层：所有写操作都走 GameState / TimeManager / StatusEffectManager 的公开接口。

signal request_scene(scene_id)
signal request_form(form_id)
signal request_map(map_id)
signal request_map_save()
signal request_map_load()
signal request_editor_toggle()
signal request_pixel_rebuild()
signal request_pixel_export()
signal request_minigame(minigame_id)
signal request_story_editor()
signal request_story_overlay_drop()

const REFRESH_INTERVAL := 0.25

var _info: RichTextLabel
var _tel: Label
var _visible_in_debug := false
var _accum := 0.0

func _ready() -> void:
	layer = 20
	var panel := PanelContainer.new()
	panel.position = Vector2(16, 108)
	panel.custom_minimum_size = Vector2(330, 520)
	add_child(panel)
	var box := VBoxContainer.new()
	panel.add_child(box)

	_tel = Label.new()
	_tel.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_tel)

	_info = RichTextLabel.new()
	_info.bbcode_enabled = true
	_info.fit_content = true
	_info.custom_minimum_size = Vector2(0, 96)
	box.add_child(_info)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(300, 300)
	box.add_child(scroll)
	var actions := VBoxContainer.new()
	scroll.add_child(actions)

	_add_section(actions, "状态 / Status")
	_add_button(actions, "获得状态：好累", "status_apply", "tired")
	_add_button(actions, "获得状态：脑子疼", "status_apply", "headache")
	_add_button(actions, "获得状态：想睡觉", "status_apply", "drowsy")
	_add_button(actions, "移除状态：好累", "status_remove", "tired")
	_add_button(actions, "移除全部状态", "status_clear", null)

	_add_section(actions, "角色 / Characters")
	_add_button(actions, "星琪 好感 +20", "affection", "xingqi")
	_add_button(actions, "星琪 信任 +20", "trust", "xingqi")
	_add_button(actions, "IQ 学术 +0.5", "iq", "academic")
	_add_button(actions, "IQ 社会 +0.5", "iq", "social")

	_add_section(actions, "场景 / 形态")
	_add_button(actions, "进入：教室", "scene", "classroom")
	_add_button(actions, "进入：操场", "scene", "campus")
	var forms: Dictionary = GameState._dget(GameState.data, "campus_forms", {})
	for form_id in forms.keys():
		var form_data: Dictionary = forms[form_id]
		_add_button(actions, "形态：" + str(GameState._dget(form_data, "name", form_id)), "form", str(form_id))

	_add_section(actions, "时间 / Clock")
	_add_button(actions, "下一时段", "next_slot", null)
	_add_button(actions, "上课速率 0.45", "mode", TimeManager.MODE_CLASS)
	_add_button(actions, "自由速率 1.0", "mode", TimeManager.MODE_FREE)
	_add_button(actions, "暂停 / 继续", "toggle_running", null)


	_add_section(actions, "剧情 / 地图 / Debug")
	_add_button(actions, "序章：prologue", "story_chapter", "prologue")
	_add_button(actions, "章节：greeting_gate", "story_chapter", "greeting_gate")
	_add_button(actions, "章节：librarian_talk", "story_chapter", "librarian_talk")
	_add_button(actions, "章节：council_talk", "story_chapter", "council_talk")
	_add_button(actions, "章节：researcher_talk", "story_chapter", "researcher_talk")
	_add_button(actions, "章节：start_class_selfintroduce", "story_chapter", "start_class_selfintroduce")
	_add_button(actions, "对话：greeting", "story_dialogue", "greeting")
	_add_button(actions, "对话：librarian", "story_dialogue", "librarian")
	_add_button(actions, "地图：campus_main", "map", "campus_main")
	_add_button(actions, "地图：main_building", "map", "main_building")
	_add_button(actions, "地图：science_building", "map", "science_building")
	_add_button(actions, "地图：classroom_main", "map", "classroom_main")
	_add_button(actions, "地图：main_building_2f", "map", "main_building_2f")
	_add_button(actions, "重载剧情/地图数据", "reload_data", null)

	_add_section(actions, "小游戏 / Minigame")
	_add_button(actions, "catch · 星光接物", "minigame", "catch")
	_add_button(actions, "dodge · 星尘躲避", "minigame", "dodge")
	_add_button(actions, "bird · 飞鸟挑战", "minigame", "bird")
	_add_button(actions, "chase · 追鸟挑战", "minigame", "chase")
	_add_button(actions, "memory · 数字记忆", "minigame", "memory")
	_add_button(actions, "quiz · 星缘问答", "minigame", "quiz")
	_add_button(actions, "battle · 深渊魔像", "minigame", "battle")

	_add_section(actions, "存档 / 自检")
	_add_button(actions, "保存存档", "save", null)
	_add_button(actions, "读取存档", "load", null)
	_add_button(actions, "重置运行时", "reset", null)
	_add_button(actions, "运行链路自检", "smoke", null)

	_add_section(actions, "地图编辑器 / Map Editor")
	_add_button(actions, "编辑触发器 / 碰撞箱（F8）", "editor_toggle", null)
	_add_button(actions, "保存地图编辑", "map_save", null)
	_add_button(actions, "读取地图编辑", "map_load", null)
	_add_button(actions, "重建像素地图", "pixel_rebuild", null)
	_add_button(actions, "导出像素地图 PNG", "pixel_export", null)

	_add_section(actions, "剧情编辑器 / Story Editor")
	_add_button(actions, "编辑剧情节点（F7）", "story_editor", null)
	_add_button(actions, "丢弃当前图的覆盖层", "overlay_drop", null)

	_refresh()
	visible = OS.is_debug_build() and _visible_in_debug

func _add_section(parent: VBoxContainer, title: String) -> void:
	var label := Label.new()
	label.text = "── " + title + " ──"
	parent.add_child(label)

func _add_button(parent: VBoxContainer, text: String, action: String, arg: Variant) -> void:
	var button := Button.new()
	button.text = text
	button.connect("pressed", Callable(self, "_on_action").bind(action, arg))
	parent.add_child(button)

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_debug_panel"):
		_visible_in_debug = not _visible_in_debug
		visible = _visible_in_debug
		get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if not visible:
		return
	_accum += delta
	if _accum >= REFRESH_INTERVAL:
		_accum = 0.0
		_refresh()

func _on_action(action: String, arg: Variant) -> void:
	match action:
		"status_apply":
			StatusEffectManager.apply(str(arg))
		"status_remove":
			StatusEffectManager.remove(str(arg))
		"status_clear":
			for status_id in GameState.statuses.duplicate():
				StatusEffectManager.remove(str(status_id))
		"affection":
			GameState.add_affection(str(arg), 20.0)
		"trust":
			GameState.add_trust(str(arg), 20.0)
		"iq":
			GameState.add_iq(str(arg), 0.5)
		"scene":
			request_scene.emit(str(arg))
		"form":
			request_form.emit(str(arg))
		"next_slot":
			TimeManager.next_slot()
		"mode":
			TimeManager.set_mode(str(arg))
		"toggle_running":
			TimeManager.set_running(not TimeManager.running)
		"save":
			SaveManager.save_game()
		"load":
			SaveManager.load_game()
		"reset":
			GameState.reset_runtime()

		"story_chapter":
			StoryManager.play_chapter(str(arg))
		"story_dialogue":
			StoryManager.play_graph(str(arg))
		"map":
			request_map.emit(str(arg))
		"editor_toggle":
			request_editor_toggle.emit()
		"map_save":
			request_map_save.emit()
		"map_load":
			request_map_load.emit()
		"pixel_rebuild":
			request_pixel_rebuild.emit()
		"pixel_export":
			request_pixel_export.emit()
		"story_editor":
			request_story_editor.emit()
		"overlay_drop":
			request_story_overlay_drop.emit()
		"reload_data":
			StoryManager.load_game_data()
			MapManager.load_maps()

		"smoke":
			var target: Node = get_tree().current_scene
			if target != null and not target.has_method("run_smoke_test"):
				target = _find_runner(target)
			if target != null and target.has_method("run_smoke_test"):
				target.call("run_smoke_test")
	_refresh()

func _find_runner(root: Node) -> Node:
	for child in root.find_children("*", "", true, false):
		if child.has_method("run_smoke_test"):
			return child
	return null


func _refresh() -> void:
	var status_text := ", ".join(GameState.statuses)
	var telemetry := [
	"FPS  %d" % int(Performance.get_monitor(Performance.TIME_PROCESS)),
		"GPU  %s   Mem %d MB" % [
			ProjectSettings.get_setting("rendering/renderer/rendering_method", "?"),
			int(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0)],
		"Godot %s" % str(Engine.get_version_info().get("string", "?")),
		"剧情 %s · 节点 %s · 选项 %d" % [StoryManager.current_id if StoryManager.current_id != "" else "空闲", StoryManager.current_node_id, StoryManager.current_options.size()],
		"地图 %s · 触发器 %d" % [MapManager.current_map_id, MapManager.get_triggers().size()],
		"第 %d 天 · %s · %s" % [TimeManager.day, TimeManager.get_slot(), TimeManager.get_clock_string()],
		"速率 %s · 运行 %s" % [TimeManager.mode, str(TimeManager.running)],
		"场景 %s · 形态 %s" % [GameState.current_route if GameState.current_route != "" else "共通", "见 HUD"],
		"IQ %.1f (%s)" % [GameState.get_stat("iq"), GameState.get_iq_segment_text()],
		"状态 [%s]" % (status_text if status_text != "" else "无")
	]
	_tel.text = "\n".join(PackedStringArray(telemetry))
	_info.text = "[b]开发工具 · F9 开关[/b]\n按钮全部走公开接口，改动即时生效。"
