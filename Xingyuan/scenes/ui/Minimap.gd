extends Control
## 校园小地图（M）：按世界坐标等比缩放，显示墙体、交互点、玩家和当前任务目标。

const PANEL_SIZE := Vector2(260, 190)

var player: Node2D
var _enabled := true
var _font: Font
var _style: StyleBoxFlat


func _ready() -> void:
	size = PANEL_SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font = load("res://assets/fonts/simkai.ttf") as Font
	if _font == null:
		_font = ThemeDB.fallback_font
	_style = StyleBoxFlat.new()
	_style.bg_color = Color(0.045, 0.06, 0.10, 0.86)
	_style.set_corner_radius_all(12)
	_style.set_border_width_all(1)
	_style.border_color = Color(0.65, 0.77, 0.95, 0.55)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_minimap"):
		_enabled = not _enabled
		get_viewport().set_input_as_handled()


func _process(_delta: float) -> void:
	position = get_viewport_rect().size - PANEL_SIZE - Vector2(18, 18)
	visible = _enabled and StoryManager.current_node_id == "" and not DialogueManager.is_playing()
	if visible:
		queue_redraw()


func _draw() -> void:
	if _font == null or MapManager.current_map.is_empty():
		return
	draw_style_box(_style, Rect2(Vector2.ZERO, PANEL_SIZE))
	var map_name := str(MapManager.current_map.get("name", MapManager.current_map_id))
	draw_string(_font, Vector2(13, 21), map_name, HORIZONTAL_ALIGNMENT_LEFT, 210, 14, Color(0.90, 0.94, 1.0))
	draw_string(_font, Vector2(232, 21), "M", HORIZONTAL_ALIGNMENT_LEFT, 18, 13, Color(0.60, 0.74, 0.92))
	var world := MapManager.get_world_size()
	var area := Rect2(Vector2(12, 31), PANEL_SIZE - Vector2(24, 43))
	var scale_factor: float = minf(area.size.x / maxf(world.x, 1.0), area.size.y / maxf(world.y, 1.0))
	var draw_size := world * scale_factor
	var origin := area.position + (area.size - draw_size) * 0.5
	var map_rect := Rect2(origin, draw_size)
	draw_rect(map_rect, Color(0.18, 0.23, 0.25, 0.95), true)
	draw_rect(map_rect, Color(0.54, 0.64, 0.69, 0.65), false, 1.0)
	for box in MapManager.get_collision_boxes():
		if box is Array and box.size() >= 4:
			var rect := _scaled_rect(box, origin, scale_factor)
			draw_rect(rect, Color(0.34, 0.30, 0.29, 0.95), true)
	for trigger in MapManager.get_triggers():
		if not (trigger is Dictionary):
			continue
		var tid := str(trigger.get("id", ""))
		if not MapManager.is_trigger_active(tid, bool(trigger.get("active", true))):
			continue
		var rect_data: Variant = trigger.get("rect", [])
		if not (rect_data is Array) or rect_data.size() < 4:
			continue
		var center := origin + Vector2(float(rect_data[0]) + float(rect_data[2]) * 0.5, float(rect_data[1]) + float(rect_data[3]) * 0.5) * scale_factor
		var color := Color(0.35, 0.83, 1.0)
		if str(trigger.get("kind", "")) in ["door", "teleport", "map"]:
			color = Color(1.0, 0.72, 0.30)
		draw_circle(center, 2.2, color)
	var target: Variant = QuestManager.get_target_for_map(MapManager.current_map_id)
	if target is Vector2:
		var quest_pos: Vector2 = origin + target * scale_factor
		var diamond := PackedVector2Array([quest_pos + Vector2(0, -6), quest_pos + Vector2(5, 0), quest_pos + Vector2(0, 6), quest_pos + Vector2(-5, 0), quest_pos + Vector2(0, -6)])
		draw_polyline(diamond, Color(1.0, 0.87, 0.30), 2.0, true)
	if player != null:
		var p := origin + player.position * scale_factor
		draw_circle(p, 4.0, Color(0.04, 0.05, 0.08))
		draw_circle(p, 2.7, Color(1.0, 1.0, 1.0))


func _scaled_rect(data: Array, origin: Vector2, factor: float) -> Rect2:
	return Rect2(origin + Vector2(float(data[0]), float(data[1])) * factor, Vector2(float(data[2]), float(data[3])) * factor)
