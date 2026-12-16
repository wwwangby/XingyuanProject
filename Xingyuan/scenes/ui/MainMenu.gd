extends Node
## 主菜单：新游戏 / 读取存档 / 设置 / 退出。自检参数直接进入游戏，保持 CI 行为不变。

const GAME_SCENE := "res://scenes/campus/CampusScene.tscn"
const SETTINGS_REL := "settings.json"

var _ui: Control
var _game: Node = null
var _toast: Label
var _toast_left := 0.0
var _settings_panel: Control
var _save_panel: Control
var _save_list: VBoxContainer
var _fs_check: CheckButton
var _vol_slider: HSlider
var _speed_slider: HSlider
var _settings: Dictionary = {"fullscreen": false, "volume": 0.8, "text_speed": 1.0}


func _ready() -> void:
	_load_settings()
	_apply_settings()
	var cli := OS.get_cmdline_args() + OS.get_cmdline_user_args()
	if cli.has("--shot-menu"):
		_build_ui()
		call_deferred("_run_menu_shot")
		return
	if cli.has("--menu-smoke"):
		_build_ui()
		call_deferred("_run_menu_smoke")
		return
	var passthrough: Array = ["--smoke", "--map-smoke", "--editor-smoke", "--shot", "--shot-editors", "--shot-world"]
	for flag in passthrough:
		if cli.has(str(flag)):
			_launch_game(false)
			return
	_build_ui()


func _process(delta: float) -> void:
	if _toast_left > 0.0 and _toast != null:
		_toast_left -= delta
		_toast.modulate.a = clampf(_toast_left, 0.0, 1.0)
		if _toast_left <= 0.0:
			_toast.visible = false


# ---------------- 界面 ----------------

func _build_ui() -> void:
	_ui = Control.new()
	_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_ui)

	var backdrop := ColorRect.new()
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.color = Color(0.05, 0.06, 0.09, 1.0)
	_ui.add_child(backdrop)

	var bg_path := "res://assets/images/campus_restyle.png"
	if ResourceLoader.exists(bg_path):
		var tex := load(bg_path) as Texture2D
		if tex != null:
			var bg := TextureRect.new()
			bg.texture = tex
			bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			bg.modulate = Color(1, 1, 1, 0.42)
			_ui.add_child(bg)

	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.03, 0.04, 0.08, 0.55)
	_ui.add_child(shade)

	var grad := ColorRect.new()
	grad.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	grad.size = Vector2(720, 720)
	grad.color = Color(0.03, 0.04, 0.08, 0.72)
	_ui.add_child(grad)

	var title := Label.new()
	title.text = "星  缘"
	title.add_theme_font_size_override("font_size", 88)
	title.add_theme_color_override("font_color", Color(1.0, 0.92, 0.62))
	title.add_theme_color_override("font_outline_color", Color(0.10, 0.07, 0.02))
	title.add_theme_constant_override("outline_size", 10)
	title.position = Vector2(120, 138)
	title.size = Vector2(560, 120)
	_ui.add_child(title)

	var sub := Label.new()
	sub.text = "XINGYUAN  ·  七颗星的校园"
	sub.add_theme_font_size_override("font_size", 22)
	sub.add_theme_color_override("font_color", Color(0.82, 0.86, 0.98))
	sub.position = Vector2(126, 244)
	sub.size = Vector2(620, 40)
	_ui.add_child(sub)

	var menu := VBoxContainer.new()
	menu.position = Vector2(128, 330)
	menu.size = Vector2(320, 330)
	menu.add_theme_constant_override("separation", 14)
	_ui.add_child(menu)
	_mk_button(menu, "新 游 戏", _on_new_game)
	_mk_button(menu, "读取存档", _on_load_game)
	_mk_button(menu, "设 置", _on_settings)
	_mk_button(menu, "退出游戏", _on_quit)

	var foot := Label.new()
	foot.text = "方向键移动 · F 交互 · Tab 手账 · M 小地图 · C 星脑 · F8 地图编辑"
	foot.add_theme_font_size_override("font_size", 15)
	foot.add_theme_color_override("font_color", Color(0.60, 0.66, 0.80))
	foot.position = Vector2(128, 676)
	foot.size = Vector2(980, 30)
	_ui.add_child(foot)

	_toast = Label.new()
	_toast.add_theme_font_size_override("font_size", 18)
	_toast.add_theme_color_override("font_color", Color(1.0, 0.86, 0.55))
	_toast.position = Vector2(128, 620)
	_toast.size = Vector2(900, 34)
	_toast.visible = false
	_ui.add_child(_toast)

	_build_settings_panel()
	_build_save_panel()


func _mk_button(parent: Node, text: String, cb: Callable) -> void:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(300, 58)
	button.add_theme_font_size_override("font_size", 24)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.12, 0.14, 0.22, 0.92)
	normal.set_corner_radius_all(10)
	normal.set_border_width_all(1)
	normal.border_color = Color(0.66, 0.76, 0.96, 0.35)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color(0.20, 0.24, 0.36, 0.96)
	hover.border_color = Color(1.0, 0.86, 0.55, 0.85)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", hover)
	button.connect("pressed", cb)
	parent.add_child(button)


func _build_settings_panel() -> void:
	_settings_panel = Control.new()
	_settings_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_settings_panel.visible = false
	_ui.add_child(_settings_panel)

	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.02, 0.03, 0.06, 0.78)
	_settings_panel.add_child(shade)

	var panel := PanelContainer.new()
	panel.position = Vector2(360, 170)
	panel.custom_minimum_size = Vector2(560, 380)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.075, 0.085, 0.135, 0.98)
	style.set_corner_radius_all(16)
	style.set_border_width_all(2)
	style.border_color = Color(0.95, 0.77, 0.38, 0.72)
	style.content_margin_left = 26
	style.content_margin_right = 26
	style.content_margin_top = 22
	style.content_margin_bottom = 22
	panel.add_theme_stylebox_override("panel", style)
	_settings_panel.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	panel.add_child(box)

	var head := Label.new()
	head.text = "设 置"
	head.add_theme_font_size_override("font_size", 28)
	head.add_theme_color_override("font_color", Color(1.0, 0.90, 0.60))
	box.add_child(head)

	_fs_check = CheckButton.new()
	_fs_check.text = "全屏显示"
	box.add_child(_fs_check)

	box.add_child(_mk_label("主音量"))
	_vol_slider = HSlider.new()
	_vol_slider.min_value = 0.0
	_vol_slider.max_value = 1.0
	_vol_slider.step = 0.05
	_vol_slider.custom_minimum_size = Vector2(480, 24)
	box.add_child(_vol_slider)

	box.add_child(_mk_label("文字速度"))
	_speed_slider = HSlider.new()
	_speed_slider.min_value = 0.5
	_speed_slider.max_value = 3.0
	_speed_slider.step = 0.1
	_speed_slider.custom_minimum_size = Vector2(480, 24)
	box.add_child(_speed_slider)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	box.add_child(row)
	var save_btn := Button.new()
	save_btn.text = "保存"
	save_btn.custom_minimum_size = Vector2(140, 44)
	save_btn.connect("pressed", _on_settings_save)
	row.add_child(save_btn)
	var close_btn := Button.new()
	close_btn.text = "返回"
	close_btn.custom_minimum_size = Vector2(140, 44)
	close_btn.connect("pressed", _on_settings_close)
	row.add_child(close_btn)

	var note := Label.new()
	note.text = "音量/文字速度会写入存档设置，供后续音频与文本系统读取。"
	note.add_theme_font_size_override("font_size", 13)
	note.add_theme_color_override("font_color", Color(0.62, 0.68, 0.80))
	box.add_child(note)


func _build_save_panel() -> void:
	_save_panel = Control.new()
	_save_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_save_panel.visible = false
	_ui.add_child(_save_panel)

	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.02, 0.03, 0.06, 0.78)
	_save_panel.add_child(shade)

	var panel := PanelContainer.new()
	panel.position = Vector2(340, 150)
	panel.custom_minimum_size = Vector2(600, 420)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.075, 0.085, 0.135, 0.98)
	style.set_corner_radius_all(16)
	style.set_border_width_all(2)
	style.border_color = Color(0.62, 0.80, 0.98, 0.72)
	style.content_margin_left = 26
	style.content_margin_right = 26
	style.content_margin_top = 22
	style.content_margin_bottom = 22
	panel.add_theme_stylebox_override("panel", style)
	_save_panel.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	panel.add_child(box)

	var head := Label.new()
	head.text = "读取存档"
	head.add_theme_font_size_override("font_size", 28)
	head.add_theme_color_override("font_color", Color(0.70, 0.90, 1.0))
	box.add_child(head)

	_save_list = VBoxContainer.new()
	_save_list.add_theme_constant_override("separation", 10)
	box.add_child(_save_list)

	var back := Button.new()
	back.text = "返回"
	back.custom_minimum_size = Vector2(140, 44)
	back.connect("pressed", _on_save_close)
	box.add_child(back)


func _refresh_save_list() -> void:
	if _save_list == null:
		return
	for child in _save_list.get_children():
		child.queue_free()
	if not SaveManager.has_save():
		var empty := Label.new()
		empty.text = "暂无存档。\n先「新游戏」进入，再在游戏内按 F9 →「保存存档」。"
		empty.add_theme_font_size_override("font_size", 18)
		empty.add_theme_color_override("font_color", Color(0.80, 0.84, 0.92))
		_save_list.add_child(empty)
		return
	var parsed: Variant = JSON.parse_string(Storage.read_text("save.json"))
	var text := "存档 1"
	if parsed is Dictionary:
		var ts: Variant = (parsed as Dictionary).get("timestamp", {})
		if ts is Dictionary:
			text += "    %04d-%02d-%02d %02d:%02d" % [
				int(ts.get("year", 0)), int(ts.get("month", 0)), int(ts.get("day", 0)),
				int(ts.get("hour", 0)), int(ts.get("minute", 0))]
		var gs: Variant = (parsed as Dictionary).get("game_state", {})
		if gs is Dictionary:
			text += "    第 %d 章" % int(gs.get("chapter", 1))
	var button := Button.new()
	button.text = text + "    [ 读 取 ]"
	button.custom_minimum_size = Vector2(540, 56)
	button.add_theme_font_size_override("font_size", 18)
	button.connect("pressed", _on_save_load_pressed)
	_save_list.add_child(button)


func _on_save_load_pressed() -> void:
	if SaveManager.load_game():
		_save_panel.visible = false
		_launch_game(true)
	else:
		_show_toast("读取存档失败")


func _on_save_close() -> void:
	_save_panel.visible = false


func _mk_label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 17)
	label.add_theme_color_override("font_color", Color(0.85, 0.89, 0.98))
	return label


# ---------------- 行为 ----------------

func _on_new_game() -> void:
	GameState.reset_runtime()
	_launch_game(false)


func _on_load_game() -> void:
	_settings_panel.visible = false
	_refresh_save_list()
	_save_panel.visible = true


func _on_settings() -> void:
	_save_panel.visible = false
	_fs_check.button_pressed = bool(_settings.get("fullscreen", false))
	_vol_slider.value = float(_settings.get("volume", 0.8))
	_speed_slider.value = float(_settings.get("text_speed", 1.0))
	_settings_panel.visible = true


func _on_settings_close() -> void:
	_settings_panel.visible = false


func _on_settings_save() -> void:
	_settings["fullscreen"] = _fs_check.button_pressed
	_settings["volume"] = _vol_slider.value
	_settings["text_speed"] = _speed_slider.value
	_apply_settings()
	Storage.write_text(SETTINGS_REL, JSON.stringify(_settings, "\t"))
	_settings_panel.visible = false
	_show_toast("设置已保存")


func _on_quit() -> void:
	get_tree().quit()


func _launch_game(skip_intro: bool) -> void:
	if _game != null:
		return
	if _ui != null:
		_ui.visible = false
	var packed := load(GAME_SCENE) as PackedScene
	if packed == null:
		push_error("MainMenu: 无法加载 " + GAME_SCENE)
		return
	_game = packed.instantiate()
	if skip_intro and _game != null:
		_game.set("skip_intro", true)
	add_child(_game)


func _run_menu_smoke() -> void:
	_on_load_game()
	await get_tree().process_frame
	var save_panel_ok: bool = _save_panel.visible and _save_list.get_child_count() >= 1
	_on_save_close()
	_on_settings()
	var settings_ok: bool = _settings_panel.visible
	_on_settings_close()
	print("[MENU] save_panel=", save_panel_ok, " settings_panel=", settings_ok, " has_save=", SaveManager.has_save())
	var passed := save_panel_ok and settings_ok
	print("[MENU] RESULT: ", "PASS" if passed else "FAIL")
	get_tree().quit(0 if passed else 1)


func _run_menu_shot() -> void:
	for i in range(90):
		await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	img.save_png("C:/Files/XingyuanProject/tools/shot_main_menu.png")
	print("[SHOT] main menu saved")
	get_tree().quit()


func _show_toast(text: String) -> void:
	if _toast == null:
		return
	_toast.text = text
	_toast.visible = true
	_toast.modulate.a = 1.0
	_toast_left = 2.6


# ---------------- 设置持久化 ----------------

func _load_settings() -> void:
	var text := Storage.read_text(SETTINGS_REL)
	if text == "":
		return
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		for key in _settings.keys():
			if (parsed as Dictionary).has(key):
				_settings[key] = (parsed as Dictionary)[key]


func _apply_settings() -> void:
	var fullscreen := bool(_settings.get("fullscreen", false))
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
	var vol := clampf(float(_settings.get("volume", 0.8)), 0.0, 1.0)
	var bus := AudioServer.get_bus_index("Master")
	AudioServer.set_bus_mute(bus, vol <= 0.001)
	AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(vol, 0.001)))
