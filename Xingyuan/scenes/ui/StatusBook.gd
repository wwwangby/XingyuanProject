extends CanvasLayer
## 状态书：只读视图，实时从 GameState / TimeManager 读取；persistent buff 等级必须可见。

const PANEL_SIZE := Vector2(500, 560)

var _panel: PanelContainer
var _label: Label

func _ready() -> void:
	layer = 40
	visible = false
	_panel = PanelContainer.new()
	_panel.position = Vector2(760, 60)
	_panel.custom_minimum_size = PANEL_SIZE
	add_child(_panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	_panel.add_child(margin)
	_label = Label.new()
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.custom_minimum_size = Vector2(PANEL_SIZE.x - 24, 0)
	margin.add_child(_label)

	GameState.stat_changed.connect(_on_triple)
	GameState.affection_changed.connect(_on_triple)
	GameState.trust_changed.connect(_on_triple)
	GameState.status_changed.connect(_on_single)
	GameState.route_changed.connect(_on_single)
	GameState.flag_changed.connect(_on_double)
	TimeManager.slot_changed.connect(_on_double)
	TimeManager.day_changed.connect(_on_single)
	_refresh()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_book"):
		visible = not visible
		_refresh()

func _on_single(_a: Variant) -> void:
	_refresh()
func _on_double(_a: Variant, _b: Variant) -> void:
	_refresh()
func _on_triple(_a: Variant, _b: Variant, _c: Variant) -> void:
	_refresh()

func _refresh() -> void:
	if _label == null:
		return
	var labels := GameState.ui_dict("stat_labels")
	var lines: PackedStringArray = PackedStringArray()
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
		_l(labels, "iq"), GameState.get_stat("iq"), GameState.get_iq_segment_text()])
	lines.append("")
	lines.append("状态：" + _status_text())
	lines.append("")
	lines.append(GameState.ui_text("chars_header"))
	for char_id in GameState.chars.keys():
		var char_data: Dictionary = GameState.chars[char_id]
		lines.append("%s  %s %.0f  %s %.0f" % [
			str(GameState._dget(char_data, "name", char_id)),
			GameState.ui_text("affection_label"), float(GameState._dget(char_data, "affection", 0.0)),
			GameState.ui_text("trust_label"), float(GameState._dget(char_data, "trust", 0.0))])
	lines.append("")
	if GameState.current_route == "":
		lines.append(GameState.ui_text("route_common"))
	else:
		var routes: Dictionary = GameState._dget(GameState.data, "routes", {})
		var route_data: Dictionary = GameState._dget(routes, GameState.current_route, {})
		lines.append(GameState.ui_text("route_prefix") + str(GameState._dget(route_data, "name", GameState.current_route)))
	_label.text = "\n".join(lines)

func _l(labels: Dictionary, key: String) -> String:
	return str(labels[key]) if labels.has(key) else key

func _status_text() -> String:
	if GameState.statuses.is_empty():
		return GameState.ui_text("no_status")
	var parts: PackedStringArray = PackedStringArray()
	for status_id in GameState.statuses:
		var definition := StatusEffectManager._definition(status_id)
		var display := str(StatusEffectManager._dget(definition, "name", status_id))
		parts.append(display + StatusEffectManager.get_remaining_text(status_id))
	return "、".join(parts)