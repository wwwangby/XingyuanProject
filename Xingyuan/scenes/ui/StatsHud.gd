extends CanvasLayer
## 星脑快捷面板（C）：stats_enable 解锁后显示；完整角色信息仍在 B 状态书。

var _enabled := true
var _panel: PanelContainer
var _label: Label


func _ready() -> void:
	layer = 12
	_panel = PanelContainer.new()
	_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_panel.offset_left = -286
	_panel.offset_right = -18
	_panel.offset_top = 58
	_panel.offset_bottom = 250
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.09, 0.15, 0.82)
	style.set_corner_radius_all(12)
	style.set_border_width_all(1)
	style.border_color = Color(0.43, 0.80, 1.0, 0.52)
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	_panel.add_theme_stylebox_override("panel", style)
	add_child(_panel)
	_label = Label.new()
	_label.add_theme_font_size_override("font_size", 16)
	_label.add_theme_color_override("font_color", Color(0.88, 0.95, 1.0))
	_panel.add_child(_label)
	GameState.stat_changed.connect(_on_stat_changed)
	GameState.flag_changed.connect(_on_flag_changed)
	GameState.runtime_reset.connect(_refresh)
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_stats") and bool(GameState.get_flag("stats_enabled", false)):
		_enabled = not _enabled
		_refresh()
		get_viewport().set_input_as_handled()


func _on_stat_changed(_name: String, _old: float, _new: float) -> void:
	_refresh()


func _on_flag_changed(_flag: String, _value: Variant) -> void:
	_refresh()


func _refresh() -> void:
	if _label == null:
		return
	visible = _enabled and bool(GameState.get_flag("stats_enabled", false))
	_label.text = "星脑 · 快捷状态  [C]\nHP  %03d / 100    体力  %03d\n精神 %03d       饱食  %03d\nIQ  %.1f         星之力 %03d\n智力 %.0f       魅力   %.0f\n声誉 %.0f       动员度 %.0f" % [
		int(GameState.get_stat("hp")), int(GameState.get_stat("stamina")),
		int(GameState.get_stat("mental")), int(GameState.get_stat("hunger")),
		GameState.get_stat("iq"), int(GameState.get_stat("star_energy")),
		GameState.get_stat("wisdom"), GameState.get_stat("charisma"),
		GameState.get_stat("reputation"), int(GameState.get_stat("influence"))]
