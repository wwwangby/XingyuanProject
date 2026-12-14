extends Node2D
## 世界空间交互标记：附近门/NPC 的小菱形、当前触发器的 F 徽章、任务目标星标。

var player: Node2D
var active_trigger_id := ""
var _font: Font
var _time := 0.0


func _ready() -> void:
	z_index = 24
	_font = load("res://assets/fonts/simkai.ttf") as Font
	if _font == null:
		_font = ThemeDB.fallback_font


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	if player == null or _font == null:
		return
	for trigger in MapManager.get_triggers():
		if not (trigger is Dictionary):
			continue
		var tid := str(trigger.get("id", ""))
		if not MapManager.is_trigger_active(tid, bool(trigger.get("active", true))):
			continue
		var data: Variant = trigger.get("rect", [])
		if not (data is Array) or data.size() < 4:
			continue
		var center := Vector2(float(data[0]) + float(data[2]) * 0.5, float(data[1]) + float(data[3]) * 0.5)
		if center.distance_to(player.position) > 430.0:
			continue
		var color := _color_for(trigger)
		if tid == active_trigger_id:
			var pulse := 1.0 + sin(_time * 5.0) * 0.10
			draw_arc(center, 25.0 * pulse, 0.0, TAU, 40, Color(color, 0.90), 2.4, true)
			var badge := center + Vector2(0, -38.0 - sin(_time * 4.0) * 4.0)
			draw_circle(badge, 15.0, Color(0.05, 0.07, 0.11, 0.94))
			draw_arc(badge, 15.0, 0.0, TAU, 28, color, 2.0, true)
			draw_string(_font, badge + Vector2(-5, 6), "F", HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color.WHITE)
		elif tid != "":
			_draw_diamond(center + Vector2(0, -12), 6.0, Color(color, 0.72), false)
	var target: Variant = QuestManager.get_target_for_map(MapManager.current_map_id)
	if target is Vector2:
		var bob := sin(_time * 3.0) * 4.0
		var p: Vector2 = target + Vector2(0, -44 + bob)
		_draw_diamond(p, 10.0, Color(1.0, 0.86, 0.25, 0.95), true)
		draw_line(p + Vector2(0, 11), p + Vector2(0, 25), Color(1.0, 0.86, 0.25, 0.60), 2.0, true)
		draw_string(_font, p + Vector2(-17, -17), "目标", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1.0, 0.93, 0.56))


func _draw_diamond(center: Vector2, radius: float, color: Color, filled: bool) -> void:
	var points := PackedVector2Array([center + Vector2(0, -radius), center + Vector2(radius, 0), center + Vector2(0, radius), center + Vector2(-radius, 0)])
	if filled:
		points.append(points[0])
		draw_colored_polygon(points, color)
	else:
		points.append(points[0])
		draw_polyline(points, color, 1.8, true)


func _color_for(trigger: Dictionary) -> Color:
	var kind := str(trigger.get("kind", ""))
	if kind in ["door", "teleport", "map"]:
		return Color(1.0, 0.69, 0.28)
	for action in trigger.get("actions", []):
		if action is Dictionary and str(action.get("type", "")) in ["map", "classroom", "minigame"]:
			return Color(1.0, 0.69, 0.28)
	return Color(0.30, 0.84, 1.0)
