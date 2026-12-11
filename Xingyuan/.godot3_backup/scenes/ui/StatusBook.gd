extends CanvasLayer
## 状态书 UI：纯只读视图，不持有任何权威数据，全部实时从 GameState / TimeManager 读取（硬约束 6）。
## 硬性要求（3.4 节）：persistent buff 必须实时显示累积等级（如「脑子疼 Lv2」），禁止隐藏。
## UI 文本全部来自 data/ui_text.json（硬约束 12）。

const PANEL_SIZE = Vector2(500, 560)

var _panel
var _label

func _ready():
	layer = 40
	visible = false
	_panel = PanelContainer.new()
	_panel.rect_position = Vector2(760, 60)
	_panel.rect_min_size = PANEL_SIZE
	add_child(_panel)
	var margin = MarginContainer.new()
	margin.add_constant_override("margin_left", 12)
	margin.add_constant_override("margin_right", 12)
	margin.add_constant_override("margin_top", 10)
	margin.add_constant_override("margin_bottom", 10)
	_panel.add_child(margin)
	_label = Label.new()
	_label.autowrap = true
	_label.rect_min_size = Vector2(PANEL_SIZE.x - 24, 0)
	margin.add_child(_label)

	GameState.connect("stat_changed", self, "_on_triple")
	GameState.connect("affection_changed", self, "_on_triple")
	GameState.connect("trust_changed", self, "_on_triple")
	GameState.connect("status_changed", self, "_on_single")
	GameState.connect("route_changed", self, "_on_single")
	GameState.connect("flag_changed", self, "_on_double")
	TimeManager.connect("slot_changed", self, "_on_double")
	TimeManager.connect("day_changed", self, "_on_single")
	_refresh()

func _unhandled_input(event):
	if event.is_action_pressed("toggle_book"):
		visible = not visible
		_refresh()

func _on_single(_a):
	_refresh()

func _on_double(_a, _b):
	_refresh()

func _on_triple(_a, _b, _c):
	_refresh()

func _refresh():
	if _label == null:
		return
	var labels = GameState.ui_dict("stat_labels")
	var lines = PoolStringArray()
	lines.append(GameState.ui_text("book_title"))
	lines.append("第 %d 天  %s  %s" % [TimeManager.day, TimeManager.get_slot(), TimeManager.get_clock_string()])
	lines.append("")
	lines.append("%s %.0f    %s %.0f    %s %.0f" % [
		_l(labels, "hp"), GameState.get_stat("hp"),
		_l(labels, "hunger"), GameState.get_stat("hunger"),
		_l(labels, "mental"), GameState.get_stat("mental")])
	lines.append("%s %.0f    %s %.0f    %s %.0f" % [
		_l(labels, "stamina"), GameState.get_stat("stamina"),
		_l(labels, "star_energy"), GameState.get_stat("star_energy"),
		_l(labels, "reputation"), GameState.get_stat("reputation")])
	lines.append("%s %.0f    %s %.1f（%s）" % [
		_l(labels, "influence"), GameState.get_stat("influence"),
		_l(labels, "iq"), GameState.get_stat("iq"),
		GameState.get_iq_segment_text()])
	lines.append("")
	lines.append("状态：" + _status_text())
	lines.append("")
	lines.append(GameState.ui_text("chars_header"))
	for char_id in GameState.chars.keys():
		var char_data = GameState.chars[char_id]
		lines.append("%s  %s %.0f  %s %.0f" % [
			str(GameState._dget(char_data, "name", char_id)),
			GameState.ui_text("affection_label"),
			float(GameState._dget(char_data, "affection", 0.0)),
			GameState.ui_text("trust_label"),
			float(GameState._dget(char_data, "trust", 0.0))])
	lines.append("")
	if GameState.current_route == "":
		lines.append(GameState.ui_text("route_common"))
	else:
		var routes = GameState._dget(GameState.data, "routes", {})
		var route_data = GameState._dget(routes, GameState.current_route, {})
		lines.append(GameState.ui_text("route_prefix") + str(GameState._dget(route_data, "name", GameState.current_route)))
	_label.text = lines.join("\n")

func _l(labels, key):
	if labels is Dictionary and labels.has(key):
		return str(labels[key])
	return key

func _status_text():
	if GameState.statuses.empty():
		return GameState.ui_text("no_status")
	var parts = PoolStringArray()
	for status_id in GameState.statuses:
		var definition = StatusEffectManager._definition(status_id)
		var display = str(StatusEffectManager._dget(definition, "name", status_id))
		parts.append(display + StatusEffectManager.get_remaining_text(status_id))
	return parts.join("、")
