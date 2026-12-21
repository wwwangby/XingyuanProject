extends Node2D
## 数据驱动校园场景：地图/碰撞/装饰/触发器/章节全部来自 data/game。Godot 4.7。

const StatusBookScript := preload("res://scenes/ui/StatusBook.gd")
const DialogueBoxScript := preload("res://scenes/ui/DialogueBox.gd")
const DebugPanelScript := preload("res://scenes/ui/DebugPanel.gd")
const MapEditorScript := preload("res://scenes/ui/MapEditor.gd")
const StoryEditorScript := preload("res://scenes/ui/StoryEditor.gd")
const MinigameLayerScript := preload("res://scenes/minigame/MinigameLayer.gd")
const JournalScript := preload("res://scenes/ui/Journal.gd")
const StatsHudScript := preload("res://scenes/ui/StatsHud.gd")
const MinimapScript := preload("res://scenes/ui/Minimap.gd")
const WorldMarkersScript := preload("res://scenes/ui/WorldMarkers.gd")

const PLAYER_SPEED := 250.0
const SPRINT_SPEED := 460.0
const SPRINT_TIRED_SECONDS := 30.0
const STAMINA_DRAIN := 8.0
const STAMINA_REGEN := 12.0
const PLAYER_TEXTURE_PATH := "res://assets/images/player_top.png"
const PLAYER_SPRITE_SCALE := 0.87

var current_scene_id := ""
var current_map_id := ""
var current_form := "normal"
var current_overlay: Variant = null
var _view: Vector2 = Vector2.ZERO
var _cam_pos: Vector2 = Vector2.ZERO
var _cam_init := false
var _world: Node2D
var _scenery_layer: Node2D
var _collision_layer: Node2D
var _trigger_layer: Node2D
var _markers: Node2D
var _journal: CanvasLayer
var _minimap: Control
var _objective_label: Label
var _toast_label: Label
var _toast_time := 0.0
var _last_quest_step := ""
var _pending_spawn := Vector2.ZERO
var _has_pending_spawn := false
var _sprint_accum := 0.0
var _player: CharacterBody2D
var _room_label: Label
var _form_label: Label
var _map_label: Label
var _hint_label: Label
var _interact_label: Label
var _active_trigger: Dictionary = {}
var _player_sprite: Sprite2D
var _controls_label: Label
var _dialogue_box: CanvasLayer
var _fired_events: Array = []
var _smoke_dialogue_id := ""
var _scene_queue: Array = []
var _dialogue_source := "story"
var _map_editor: Node2D
var _editor_hint: Label
var _story_hint_label: Label
var _minigame: CanvasLayer = null
var _minigame_active := false
var _story_editor: CanvasLayer
var _sel_hint: Label
var skip_intro := false

func _ready() -> void:
	_build_world()
	_build_hud()
	apply_form("normal")
	StoryManager.data_reloaded.connect(_on_story_reloaded)
	MapManager.map_loaded.connect(_on_map_loaded)
	MapManager.action_requested.connect(_on_map_action)
	StoryManager.action_scene_requested.connect(_on_story_action)
	StoryManager.chapter_started.connect(_on_story_chapter_started)
	StoryManager.node_entered.connect(_on_story_node_entered)
	StoryManager.chapter_finished.connect(_on_story_finished)
	EventManager.event_fired.connect(_on_event_fired)
	DialogueManager.dialogue_started.connect(_on_dialogue_manager_started)
	GameState.load_all_data()
	var first_map := "campus_main"
	var ids := MapManager.get_map_ids()
	if ids.size() > 0:
		first_map = str(ids[0])
	load_map(first_map)
	var cli := OS.get_cmdline_args() + OS.get_cmdline_user_args()
	var chapter_ids := StoryManager.get_chapter_ids()
	if chapter_ids.size() > 0 and str(chapter_ids[0]) == "prologue" and "--map-smoke" not in cli and "--shot-world" not in cli and not skip_intro:
		_call_deferred_queue("chapter", {"id": "prologue"})
	if "--smoke" in cli:
		call_deferred("run_smoke_test")
	if "--map-smoke" in cli:
		call_deferred("run_map_smoke_test")
	if "--editor-smoke" in cli:
		call_deferred("run_editor_smoke_test")
	if "--shot" in cli:
		call_deferred("run_shot")
	if "--shot-editors" in cli:
		call_deferred("run_editor_shot")
	if "--shot-world" in cli:
		call_deferred("run_world_shot")

func _build_world() -> void:
	_view = get_viewport_rect().size
	_world = Node2D.new()
	_world.name = "World"
	add_child(_world)
	_scenery_layer = Node2D.new()
	_scenery_layer.name = "Scenery"
	_world.add_child(_scenery_layer)
	_collision_layer = Node2D.new()
	_trigger_layer = Node2D.new()
	_world.add_child(_collision_layer)
	_world.add_child(_trigger_layer)
	_player = CharacterBody2D.new()
	_player.name = "Player"
	# 立牌贴图：32x48 逻辑尺寸，柔光描边
	var body_sprite := Sprite2D.new()
	body_sprite.name = "Body"
	var player_tex := load(PLAYER_TEXTURE_PATH) as Texture2D
	if player_tex != null:
		body_sprite.texture = player_tex
		body_sprite.centered = true
		body_sprite.scale = Vector2(PLAYER_SPRITE_SCALE, PLAYER_SPRITE_SCALE)
		body_sprite.position = Vector2(0, -3)
		body_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		_player.add_child(body_sprite)
	else:
		var body_rect := ColorRect.new()
		body_rect.color = Color("#f0e2c8")
		body_rect.position = Vector2(-13, -23)
		body_rect.size = Vector2(26, 46)
		_player.add_child(body_rect)
	_player_sprite = body_sprite
	var collider := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(26, 46)
	collider.shape = shape
	_player.add_child(collider)
	_world.add_child(_player)
	_markers = WorldMarkersScript.new()
	_markers.name = "WorldMarkers"
	_markers.player = _player
	_world.add_child(_markers)

func _style_hud_label(lb: Label, size: int) -> void:
	lb.add_theme_font_size_override("font_size", size)
	lb.add_theme_color_override("font_color", Color(0.97, 0.98, 1.0, 1.0))
	lb.add_theme_color_override("font_outline_color", Color(0.05, 0.05, 0.08, 1.0))
	lb.add_theme_constant_override("outline_size", 5)

func _build_hud() -> void:
	var hud := CanvasLayer.new()
	hud.layer = 10
	add_child(hud)
	# 圆角柔和底板（StyleBoxFlat），替代硬边 ColorRect
	var plate := Panel.new()
	plate.name = "HudPlate"
	plate.position = Vector2(12, 12)
	plate.size = Vector2(452, 158)
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var plate_style := StyleBoxFlat.new()
	plate_style.bg_color = Color(0.16, 0.14, 0.19, 0.62)
	plate_style.set_corner_radius_all(10)
	plate_style.set_border_width_all(1)
	plate_style.border_color = Color(0.82, 0.76, 0.94, 0.26)
	plate_style.shadow_color = Color(0.10, 0.08, 0.12, 0.22)
	plate_style.shadow_size = 8
	plate.add_theme_stylebox_override("panel", plate_style)
	hud.add_child(plate)
	_room_label = Label.new()
	_room_label.position = Vector2(24, 20)
	hud.add_child(_room_label)
	_form_label = Label.new()
	_form_label.position = Vector2(24, 47)
	hud.add_child(_form_label)
	_map_label = Label.new()
	_map_label.position = Vector2(24, 74)
	hud.add_child(_map_label)
	_hint_label = Label.new()
	_hint_label.position = Vector2(24, 103)
	_story_hint_label = Label.new()
	_story_hint_label.position = Vector2(24, 128)
	hud.add_child(_story_hint_label)
	hud.add_child(_hint_label)
	for _lb in [_room_label, _form_label, _map_label]:
		_style_hud_label(_lb, 18)
	_style_hud_label(_hint_label, 15)
	_style_hud_label(_story_hint_label, 15)
	_story_hint_label.add_theme_color_override("font_color", Color(1.0, 0.86, 0.62, 0.95))
	_hint_label.add_theme_color_override("font_color", Color(0.68, 0.80, 0.96, 1.0))
	_hint_label.text = "WASD 移动 · Shift 疾跑 · B 状态书 · F9 开发面板 · F8 地图编辑 · F7 剧情编辑"

	_objective_label = Label.new()
	_objective_label.position = Vector2(478, 58)
	_objective_label.size = Vector2(360, 84)
	_objective_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_objective_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_style_hud_label(_objective_label, 16)
	_objective_label.add_theme_color_override("font_color", Color(1.0, 0.91, 0.58, 1.0))
	hud.add_child(_objective_label)
	_toast_label = Label.new()
	_toast_label.position = Vector2(478, 18)
	_toast_label.size = Vector2(360, 34)
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_style_hud_label(_toast_label, 17)
	_toast_label.add_theme_color_override("font_color", Color(0.65, 1.0, 0.78, 1.0))
	_toast_label.visible = false
	hud.add_child(_toast_label)

	# 触发器交互提示（底部居中）：站在触发器里才出现，按 F 触发。
	_interact_label = Label.new()
	_interact_label.name = "InteractHint"
	_interact_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_interact_label.size = Vector2(720, 34)
	_interact_label.visible = false
	_style_hud_label(_interact_label, 20)
	_interact_label.add_theme_color_override("font_color", Color(1.0, 0.93, 0.55, 1.0))
	_interact_label.add_theme_color_override("font_outline_color", Color(0.08, 0.06, 0.02, 1.0))
	_interact_label.add_theme_constant_override("outline_size", 6)
	hud.add_child(_interact_label)

	_controls_label = Label.new()
	_controls_label.name = "ControlsHint"
	_controls_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_controls_label.position = Vector2(-438, 20)
	_controls_label.size = Vector2(420, 24)
	_controls_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_style_hud_label(_controls_label, 14)
	_controls_label.add_theme_color_override("font_color", Color(0.80, 0.87, 0.98, 0.85))
	_controls_label.text = "WASD 移动 · F 交互 · Tab 手账 · M 小地图 · C 星脑 · F9 面板"
	hud.add_child(_controls_label)
	add_child(StatusBookScript.new())
	add_child(StatsHudScript.new())
	_journal = JournalScript.new()
	_journal.name = "Journal"
	add_child(_journal)
	var minimap_canvas := CanvasLayer.new()
	minimap_canvas.layer = 11
	add_child(minimap_canvas)
	_minimap = MinimapScript.new()
	_minimap.player = _player
	minimap_canvas.add_child(_minimap)
	QuestManager.quest_changed.connect(_on_quest_changed)
	_last_quest_step = str(QuestManager.get_current_step().get("id", ""))
	_update_quest_hud()
	_dialogue_box = DialogueBoxScript.new()
	_dialogue_box.node_selected.connect(_on_story_node_selected)
	add_child(_dialogue_box)
	var debug_panel := DebugPanelScript.new()
	debug_panel.request_scene.connect(_on_debug_scene)
	debug_panel.request_form.connect(apply_form)
	debug_panel.request_map.connect(load_map)
	debug_panel.request_map_save.connect(_on_request_map_save)
	debug_panel.request_map_load.connect(_on_request_map_load)
	debug_panel.request_editor_toggle.connect(_on_request_editor_toggle)
	debug_panel.request_pixel_rebuild.connect(_on_request_pixel_rebuild)
	debug_panel.request_pixel_export.connect(_on_request_pixel_export)
	debug_panel.request_minigame.connect(start_minigame)
	debug_panel.request_story_editor.connect(_on_request_story_editor)
	debug_panel.request_story_overlay_drop.connect(_on_request_overlay_drop)
	add_child(debug_panel)

	_story_editor = StoryEditorScript.new()
	_story_editor.name = "StoryEditor"
	_story_editor.request_play.connect(_on_story_editor_play)
	_story_editor.saved.connect(_on_story_editor_saved)
	add_child(_story_editor)

	_map_editor = MapEditorScript.new()
	_map_editor.name = "MapEditor"
	_map_editor.selection_changed.connect(_on_editor_selection)
	_map_editor.active_changed.connect(_on_map_editor_active_changed)
	_world.add_child(_map_editor)
	_editor_hint = Label.new()
	_editor_hint.position = Vector2(24, 178)
	_editor_hint.visible = false
	_style_hud_label(_editor_hint, 16)
	_editor_hint.add_theme_color_override("font_color", Color(0.55, 0.95, 1.0, 1.0))
	hud.add_child(_editor_hint)
	_sel_hint = Label.new()
	_sel_hint.position = Vector2(24, 206)
	_sel_hint.visible = false
	_style_hud_label(_sel_hint, 15)
	_sel_hint.add_theme_color_override("font_color", Color(1.0, 0.85, 0.45, 1.0))
	hud.add_child(_sel_hint)

func _gameplay_blocked() -> bool:
	if DialogueManager.is_playing() or StoryManager.current_node_id != "" or _minigame_active:
		return true
	if _journal != null and _journal.visible:
		return true
	if _map_editor != null and _map_editor.is_active():
		return true
	if _story_editor != null and _story_editor.is_active():
		return true
	return false


func _process(delta: float) -> void:
	if _objective_label != null:
		_objective_label.visible = not _gameplay_blocked()
	# F8 直开编辑器时同步提示条（此前只有 F9 面板按钮会更新它）。
	if _editor_hint != null and _editor_hint.visible and _map_editor != null:
		_editor_hint.text = ("地图编辑中（" + _map_editor.get_mode_name() + "）· 1/2 画笔 · 左键拖拽新建 / 点选拖动 · 拖边缘改大小 · 滚轮缩放 %.1fx · WASD 平移 · T 改判 · E 属性 · D 复制 · Del 删除 · F8 退出") % _map_editor.get_zoom()
	if _toast_time > 0.0:
		_toast_time -= delta
		_toast_label.visible = true
		_toast_label.modulate.a = clampf(_toast_time, 0.0, 1.0)
	elif _toast_label != null:
		_toast_label.visible = false


func _update_quest_hud() -> void:
	if _objective_label == null:
		return
	var step := QuestManager.get_current_step()
	if step.is_empty():
		_objective_label.text = "星缘手账 [Tab]\n" + QuestManager.get_objective_text()
		return
	var target: Variant = QuestManager.get_target_for_map(current_map_id)
	var route_text := ""
	if target is Vector2:
		var delta_pos: Vector2 = target - _player.position
		route_text = "\n%s · %d m" % [_direction_text(delta_pos), int(delta_pos.length() / 50.0)]
	elif str(step.get("map", "")) != "":
		var target_map: Dictionary = MapManager.maps.get(str(step.get("map", "")), {})
		route_text = "\n前往 " + str(target_map.get("name", step.get("map", "")))
	_objective_label.text = "星缘手账 [Tab]\n" + str(step.get("text", "继续探索")) + route_text


func _direction_text(direction: Vector2) -> String:
	if direction.length() < 30.0:
		return "就在附近"
	var angle := direction.angle()
	if angle >= -PI * 0.25 and angle < PI * 0.25:
		return "向东 →"
	if angle >= PI * 0.25 and angle < PI * 0.75:
		return "向南 ↓"
	if angle >= -PI * 0.75 and angle < -PI * 0.25:
		return "向北 ↑"
	return "向西 ←"


func _on_quest_changed(step_id: String) -> void:
	if _last_quest_step != "" and step_id != _last_quest_step:
		_show_toast("目标更新 · " + QuestManager.get_objective_text())
	_last_quest_step = step_id
	_update_quest_hud()


func _show_toast(text: String) -> void:
	if _toast_label == null:
		return
	_toast_label.text = text
	_toast_time = 3.2
	_toast_label.modulate.a = 1.0
	_toast_label.visible = true


func _physics_process(delta: float) -> void:
	if _gameplay_blocked():
		_player.velocity = Vector2.ZERO
		if _interact_label != null:
			_interact_label.visible = false
		if _markers != null:
			_markers.active_trigger_id = ""
		return
	var direction := Vector2.ZERO
	if Input.is_action_pressed("move_left"):
		direction.x -= 1.0
	if Input.is_action_pressed("move_right"):
		direction.x += 1.0
	if Input.is_action_pressed("move_up"):
		direction.y -= 1.0
	if Input.is_action_pressed("move_down"):
		direction.y += 1.0
	if direction == Vector2.ZERO:
		_player.velocity = Vector2.ZERO
		GameState.add_stat("stamina", STAMINA_REGEN * delta)
	else:
		direction = direction.normalized()
		var sprinting := Input.is_action_pressed("sprint") and GameState.get_stat("stamina") > 0.0
		var speed := SPRINT_SPEED if sprinting else PLAYER_SPEED
		_player.velocity = direction * speed
		_player.move_and_slide()
		_keep_player_in_view()
		if sprinting:
			GameState.add_stat("stamina", -STAMINA_DRAIN * delta)
			_sprint_accum += delta
			if _sprint_accum >= SPRINT_TIRED_SECONDS:
				_sprint_accum = 0.0
				StatusEffectManager.apply("tired")
		else:
			GameState.add_stat("stamina", STAMINA_REGEN * delta)
	# 触发器 = 「踩进区域 → 底部提示 → 按 F 触发」。不再自动触发。
	_update_trigger_prompt()
	_update_quest_hud()
	_markers.active_trigger_id = str(_active_trigger.get("id", ""))
	if Input.is_action_just_pressed("interact"):
		_try_interact()

## 刷新「踩到触发器」的底部提示。编辑器打开时不提示，避免和编辑指令打架。
func _update_trigger_prompt() -> void:
	if _interact_label == null:
		return
	if _map_editor != null and _map_editor.is_active():
		_interact_label.visible = false
		_active_trigger = {}
		return
	var hits := MapManager.get_triggers_at(_player.position)
	if hits.is_empty():
		_active_trigger = {}
		_interact_label.visible = false
		return
	var trigger: Dictionary = hits[0]
	_active_trigger = trigger
	var label := str(trigger.get("label", trigger.get("id", "")))
	if label == "":
		label = str(trigger.get("id", "交互点"))
	var type_name := _trigger_type_name(trigger)
	var vp := get_viewport_rect().size
	_interact_label.position = Vector2(vp.x * 0.5 - _interact_label.size.x * 0.5, vp.y - 104.0)
	_interact_label.text = "按 F " + type_name + " · " + label
	_interact_label.visible = true

## 触发器语义分类：传送（切地图/教室/小游戏/位移）vs 对话（章节/节点图）。
func _trigger_type_name(trigger: Dictionary) -> String:
	var kind := str(trigger.get("kind", ""))
	if kind in ["teleport", "door", "map"]:
		return "传送"
	if kind in ["dialogue", "npc", "chapter"]:
		return "对话"
	var actions: Variant = trigger.get("actions", [])
	if actions is Array:
		for action in actions:
			if not (action is Dictionary):
				continue
			var ty := str(action.get("type", ""))
			if ty in ["map", "classroom", "minigame", "spawn", "spawn_at", "move", "return_map"]:
				return "传送"
			if ty in ["chapter", "dialogue"]:
				return "对话"
	return "交互"

## 按 F 触发当前所在触发器：执行 actions；一次性触发器随即冻结。
func _try_interact() -> void:
	if _map_editor != null and _map_editor.is_active():
		return
	var hits := MapManager.get_triggers_at(_player.position)
	if hits.is_empty():
		return
	var trigger: Dictionary = hits[0]
	var actions: Variant = trigger.get("actions", [])
	if actions is Array and not actions.is_empty():
		MapManager.apply_actions(actions, {"trigger_id": str(trigger.get("id", "")), "label": str(trigger.get("label", ""))})
	if not bool(trigger.get("repeatable", false)):
		MapManager.set_trigger_active(str(trigger.get("id", "")), false)
	_active_trigger = {}
	_interact_label.visible = false

func load_map(map_id: String) -> void:
	if not MapManager.load_map(map_id):
		return
	current_map_id = map_id
	current_scene_id = map_id
	# 先让编辑器把 map_edits 覆盖层合入 current_map，再据此重建可视/碰撞体。
	if _map_editor != null:
		_map_editor.bind_map(map_id)
	_rebuild_map_visuals()

func _on_map_loaded(_map_id: String, _map_data: Dictionary) -> void:
	if _has_pending_spawn:
		_player.position = _pending_spawn
		_has_pending_spawn = false
	else:
		_player.position = MapManager.get_spawn()
	GameState.set_flag("visited:" + _map_id, true)
	_cam_init = false
	_keep_player_in_view()
	_room_label.text = GameState.ui_text("current_area") + str(MapManager._dget(MapManager.current_map, "name", _map_id))
	_map_label.text = "地图 " + str(_map_id)

func _rebuild_map_visuals() -> void:
	for child in _collision_layer.get_children():
		child.queue_free()
	for child in _trigger_layer.get_children():
		child.queue_free()
	for child in _scenery_layer.get_children():
		child.queue_free()
	var bg := ColorRect.new()
	bg.name = "Background"
	bg.color = MapManager.get_background_color()
	bg.size = MapManager.get_world_size()
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scenery_layer.add_child(bg)
	var interior: Dictionary = MapManager.current_map.get("interior", {})
	# 室内没有底图时走程序化房间，不再把校园室外图拉伸进教室。
	var default_bg := "" if not interior.is_empty() else "res://assets/images/campus_pixel.png"
	var bg_path := str(MapManager.current_map.get("background_image", default_bg))
	var bg_tex: Texture2D = null
	if bg_path.begins_with("res://"):
		bg_tex = load(bg_path) as Texture2D
	if bg_tex != null:
		var bg_sprite := Sprite2D.new()
		bg_sprite.name = "BackgroundImage"
		bg_sprite.texture = bg_tex
		bg_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		var ws: Vector2 = MapManager.get_world_size()
		bg_sprite.position = ws * 0.5
		bg_sprite.scale = Vector2(ws.x / float(bg_tex.get_width()), ws.y / float(bg_tex.get_height()))
		_scenery_layer.add_child(bg_sprite)
	if not interior.is_empty():
		_build_interior(interior)
	elif bg_tex == null:
		for decoration in MapManager.get_decorations():
			_draw_decoration(decoration)
	for box in MapManager.get_collision_boxes():
		_draw_rect(_collision_layer, box, Color(0.95, 0.72, 0.42, 0.10))
		_add_collision_body(box)
	for trigger in MapManager.get_triggers():
		var rect: Variant = trigger.get("rect", []) if trigger is Dictionary else []
		if rect is Array and rect.size() >= 4:
			_draw_rect(_trigger_layer, rect, Color(0.45, 0.82, 1.0, 0.09))
	_hint_label.text = "触发器 " + str(MapManager.get_triggers().size()) + " · 碰撞 " + str(MapManager.get_collision_boxes().size())


func _build_interior(interior: Dictionary) -> void:
	var room: Variant = interior.get("room", [40, 60, 1200, 600])
	if room is Array and room.size() >= 4:
		var r := Rect2(float(room[0]), float(room[1]), float(room[2]), float(room[3]))
		_draw_rect(_scenery_layer, [r.position.x - 20, r.position.y - 20, r.size.x + 40, r.size.y + 40], Color("6e5145"))
		_draw_rect(_scenery_layer, room, Color("ead9bd"))
		# 木地板与走廊砖缝，让无贴图室内也有清晰尺度感。
		var x := r.position.x + 40.0
		while x < r.end.x:
			_add_scenery_line([Vector2(x, r.position.y), Vector2(x, r.end.y)], Color(0.43, 0.32, 0.25, 0.10), 1.0)
			x += 40.0
		var y := r.position.y + 40.0
		while y < r.end.y:
			_add_scenery_line([Vector2(r.position.x, y), Vector2(r.end.x, y)], Color(0.43, 0.32, 0.25, 0.10), 1.0)
			y += 40.0
	var courtyard: Variant = interior.get("courtyard", [])
	if courtyard is Array and courtyard.size() >= 4 and float(courtyard[2]) > 0.0:
		_draw_rect(_scenery_layer, courtyard, Color("b7c59a"))
	for wall in interior.get("courtyard_walls", []):
		_draw_rect(_scenery_layer, wall, Color("76564a"))
	for door in interior.get("doors", []):
		_draw_rect(_scenery_layer, door, Color("bd8548"))
		if door is Array and door.size() >= 4:
			_draw_rect(_scenery_layer, [float(door[0]) + 8, float(door[1]) + 7, maxf(0, float(door[2]) - 16), maxf(0, float(door[3]) - 14)], Color("ecd29b"))
	for line in interior.get("lines", []):
		if line is Array and line.size() >= 2:
			_add_scenery_line(line, Color(0.40, 0.28, 0.22, 0.28), float(line[2]) if line.size() > 2 else 2.0)
	# 碰撞箱同时获得木质家具外观，墙体与课桌的位置就是真实碰撞位置。
	for box in MapManager.get_collision_boxes():
		if box is Array and box.size() >= 4:
			_draw_rect(_scenery_layer, box, Color("8a624b"))
			_draw_rect(_scenery_layer, [float(box[0]) + 3, float(box[1]) + 3, maxf(0, float(box[2]) - 6), minf(8, float(box[3]))], Color("c39868"))
	# 门、楼梯与 NPC 使用世界内短标签；场景标题只保留 HUD 一处。
	for trigger in MapManager.get_triggers():
		if not (trigger is Dictionary):
			continue
		var data: Variant = trigger.get("rect", [])
		if data is Array and data.size() >= 4 and str(trigger.get("kind", "")) in ["door", "teleport", "npc"]:
			_world_text(str(trigger.get("label", "")), Vector2(float(data[0]), float(data[1]) - 8), 14, Color("503c48"))


func _add_scenery_line(points: Variant, color: Color, width: float) -> void:
	if not (points is Array) or points.size() < 2:
		return
	var line := Line2D.new()
	for point in points:
		if point is Array and point.size() >= 2:
			line.add_point(Vector2(float(point[0]), float(point[1])))
		elif point is Vector2:
			line.add_point(point)
	line.default_color = color
	line.width = width
	_scenery_layer.add_child(line)


func _world_text(text: String, at: Vector2, font_size: int, color: Color) -> void:
	var label := Label.new()
	label.text = text
	label.position = at
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scenery_layer.add_child(label)

func _draw_decoration(decoration: Variant) -> void:
	if not (decoration is Dictionary):
		return
	var kind := str(decoration.get("type", ""))
	var rgb: Variant = decoration.get("color", [120, 120, 120])
	var color := Color(0.5, 0.5, 0.5)
	if rgb is Array and rgb.size() >= 3:
		color = Color(float(rgb[0]) / 255.0, float(rgb[1]) / 255.0, float(rgb[2]) / 255.0)
	if kind == "rect":
		_draw_rect(_scenery_layer, decoration.get("rect", []), color)
	elif kind == "circle":
		var center: Variant = decoration.get("center", [0, 0])
		var radius := float(decoration.get("radius", 0))
		if center is Array and center.size() >= 2 and radius > 0.0:
			var circle := Polygon2D.new()
			var pts := PackedVector2Array()
			for k in range(28):
				var ang := TAU * float(k) / 28.0
				pts.append(Vector2(cos(ang), sin(ang)) * radius)
			circle.polygon = pts
			circle.color = color
			circle.position = Vector2(float(center[0]), float(center[1]))
			_scenery_layer.add_child(circle)

func _draw_rect(parent: Node2D, rect: Variant, color: Color) -> void:
	if not (rect is Array) or rect.size() < 4:
		return
	var r := ColorRect.new()
	r.position = Vector2(float(rect[0]), float(rect[1]))
	r.size = Vector2(float(rect[2]), float(rect[3]))
	r.color = color
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)

## 把 collision_boxes 里的 [x,y,w,h] 真正建成 StaticBody2D 墙体，玩家 move_and_slide 无法穿过。
func _add_collision_body(box: Variant) -> void:
	if not (box is Array) or box.size() < 4:
		return
	var w := float(box[2])
	var h := float(box[3])
	if w <= 0.0 or h <= 0.0:
		return
	var body := StaticBody2D.new()
	body.name = "Wall"
	body.collision_layer = 1
	body.collision_mask = 1
	var shape := CollisionShape2D.new()
	var rect_shape := RectangleShape2D.new()
	rect_shape.size = Vector2(w, h)
	shape.shape = rect_shape
	body.position = Vector2(float(box[0]) + w * 0.5, float(box[1]) + h * 0.5)
	body.add_child(shape)
	_collision_layer.add_child(body)

func _keep_player_in_view() -> void:
	var world_size := MapManager.get_world_size()
	_player.position.x = clampf(_player.position.x, 20.0, maxf(20.0, world_size.x - 20.0))
	_player.position.y = clampf(_player.position.y, 60.0, maxf(60.0, world_size.y - 20.0))
	var view := get_viewport_rect().size
	# 必须用 _player.position（_world 局部坐标）；用 global_position 会把相机偏移
	# 再算进来一次，形成自反馈漂移，相机跑到边界后玩家就走出画面。
	var cam_target := _player.position - view * 0.5
	cam_target.x = clampf(cam_target.x, 0.0, maxf(0.0, world_size.x - view.x))
	cam_target.y = clampf(cam_target.y, 0.0, maxf(0.0, world_size.y - view.y))
	if not _cam_init:
		_cam_pos = cam_target
		_cam_init = true
		_world.position = -_cam_pos.round()
		return
	else:
		_cam_pos = _cam_pos.lerp(cam_target, 1.0 - exp(-12.0 * get_physics_process_delta_time()))
	_world.position = -_cam_pos.round()

func enter_scene(scene_id: String) -> void:
	if MapManager.maps.has(scene_id):
		load_map(scene_id)
		return
	if scene_id == "classroom" and MapManager.maps.has("classroom_main"):
		load_map("classroom_main")
		return
	if scene_id == "campus" and MapManager.maps.has("campus_main"):
		load_map("campus_main")
		return
	current_scene_id = scene_id
	EventManager.enter_scene(scene_id)

func apply_form(form_id: String) -> void:
	var forms: Dictionary = GameState._dget(GameState.data, "campus_forms", {})
	var config: Variant = GameState._dget(forms, form_id, {})
	if not (config is Dictionary) or config.is_empty():
		push_warning("CampusScene: 未定义形态 " + form_id)
		return
	current_form = form_id
	current_overlay = config.get("overlay", null)
	_world.modulate = _hex_color(str(config.get("tint", "#FFFFFF")))
	_form_label.text = GameState.ui_text("form_prefix") + str(config.get("name", form_id))

func _hex_color(hex: String) -> Color:
	if hex.begins_with("#"):
		hex = hex.substr(1)
	if hex.length() == 6:
		hex += "FF"
	return Color.from_string("#" + hex, Color.WHITE)

func _on_story_chapter_started(chapter_id: String, title: String) -> void:
	_dialogue_source = "story"
	_hint_label.text = "章节：" + title

func _queue_dialogue(dialogue_id: String, _title: String) -> void:
	# 单一真相源：装配 StoryManager 节点图，UI 由 node_entered 信号驱动。
	_dialogue_source = "story"
	if StoryManager.play_graph(dialogue_id):
		_story_hint_label.text = "对话：" + dialogue_id

func _on_story_node_selected(dialogue_id: String, node_id: String, option_index: int) -> void:
	if _dialogue_source == "manager":
		DialogueManager.advance()
		return
	# UI 只回传意图；上下文已在 StoryManager 内，按选项索引推进即可。
	if option_index < 0:
		StoryManager.advance()
	else:
		StoryManager.choose_option(option_index)

func _on_dialogue_manager_started(dialogue_id: String, lines: Array) -> void:
	_dialogue_source = "manager"
	var display_lines: Array = []
	for i in range(lines.size()):
		var line: Dictionary = lines[i] if lines[i] is Dictionary else {}
		display_lines.append({
			"speaker": str(line.get("speaker", "")),
			"text": str(line.get("text", "")),
			"portrait": str(line.get("pose", "")),
			"node_id": str(i),
			"options": [],
		})
	if display_lines.size() > 0:
		_dialogue_box.start_data(display_lines, dialogue_id)
		_story_hint_label.text = "对话：" + dialogue_id

func _on_story_node_entered(node_id: String, node: Dictionary) -> void:
	if _dialogue_source != "story":
		return
	var display: Dictionary = node.duplicate()
	display["node_id"] = node_id
	_dialogue_box.show_node(StoryManager.current_id, node_id, display)
	var opts: Variant = node.get("options", [])
	_story_hint_label.text = "对话：" + StoryManager.current_id + " · 节点 " + node_id + (" · 请选择" if opts is Array and opts.size() > 0 else "")

func _on_story_finished(chapter_id: String) -> void:
	if chapter_id != "":
		GameState.set_flag("chapter:" + chapter_id, true)
	_dialogue_box.hide()

func _on_story_reloaded() -> void:
	pass

func _call_deferred_queue(scene_name: String, payload: Dictionary) -> void:
	_scene_queue.append([scene_name, payload])
	if _scene_queue.size() == 1:
		call_deferred("_process_scene_queue")

func _process_scene_queue() -> void:
	while _scene_queue.size() > 0:
		var item: Array = _scene_queue[0]
		_handle_scene_request(str(item[0]), item[1])
		_scene_queue.pop_front()

func _on_story_action(scene_name: String, payload: Dictionary) -> void:
	_call_deferred_queue(scene_name, payload)

func _on_map_action(action_type: String, payload: Dictionary) -> void:
	var action: Dictionary = payload.get("action", {})
	match action_type:
		"chapter":
			var ref := str(action.get("id", ""))
			var id := ref.substr(8) if ref.begins_with("chapter:") else ref
			_call_deferred_queue("chapter", {"id": id})
		"dialogue":
			var ref := str(action.get("id", ""))
			var id := ref.substr(9) if ref.begins_with("dialogue:") else ref
			_call_deferred_queue("dialogue", {"id": id})
		"minigame":
			var ref := str(action.get("id", ""))
			var id := ref.substr(9) if ref.begins_with("minigame:") else ref
			_call_deferred_queue("minigame", {"id": id})
		"map":
			var ref := str(action.get("id", ""))
			var id := ref.substr(4) if ref.begins_with("map:") else ref
			_call_deferred_queue("map", {"id": id})
		"classroom":
			_call_deferred_queue("classroom", {})
		"spawn", "spawn_at":
			var value: Variant = action.get("value", null)
			if value is Array and value.size() >= 2:
				_pending_spawn = Vector2(float(value[0]), float(value[1]))
				_has_pending_spawn = true
				_player.position = _pending_spawn
		"trigger_active":
			var tid := str(action.get("id", ""))
			MapManager.set_trigger_active(tid, bool(action.get("value", true)))
		_:
			_hint_label.text = "未处理动作：" + action_type

func _handle_scene_request(scene_name: String, payload: Dictionary) -> void:
	match scene_name:
		"chapter":
			var id := str(payload.get("id", ""))
			_dialogue_source = "story"
			if StoryManager.play_chapter(id):
				GameState.set_chapter(maxi(GameState.chapter, 1))
		"dialogue":
			_queue_dialogue(str(payload.get("id", "")), "")
		"map":
			var id := str(payload.get("id", ""))
			if id == "":
				id = "campus_main"
			load_map(id)
			_hint_label.text = ""
		"classroom":
			load_map("classroom_main")
			EventManager.enter_scene("classroom")
			_hint_label.text = "进入教室"
		"minigame":
			start_minigame(str(payload.get("id", "")))
		"spawn":
			var value: Variant = payload.get("value", null)
			if value is Array and value.size() >= 2:
				_player.position = Vector2(float(value[0]), float(value[1]))
				_has_pending_spawn = false
		_:
			push_warning("CampusScene: 未知场景请求 " + scene_name)

func _on_event_fired(event_id: String, dialogue_id: String) -> void:
	_fired_events.append(event_id)
	_smoke_dialogue_id = dialogue_id
	# 对话由 DialogueManager.play 启动，经 dialogue_started 信号显示

func _on_debug_scene(scene_id: String) -> void:
	_handle_scene_request(scene_id, {})

func _on_map_editor_active_changed(active: bool) -> void:
	if _editor_hint == null or _sel_hint == null:
		return
	_editor_hint.visible = active
	_sel_hint.visible = active
	if active:
		_editor_hint.text = ("地图编辑中（" + _map_editor.get_mode_name() + "）· 1/2 画笔 · 左键拖拽新建 / 点选拖动 · 拖边缘改大小 · 滚轮缩放 %.1fx · WASD 平移 · T 改判 · E 属性 · D 复制 · Del 删除 · F8 退出") % _map_editor.get_zoom()
		_hint_label.text = ""
	else:
		_hint_label.text = "地图编辑已关闭"
		# 退出编辑器：恢复世界缩放与相机，避免残留缩放/平移。
		_world.scale = Vector2.ONE
		_cam_init = false
		_keep_player_in_view()


func _on_request_editor_toggle() -> void:
	if _map_editor == null:
		return
	_map_editor.set_active(not _map_editor.is_active())


func _on_request_map_save() -> void:
	if _map_editor != null and _map_editor.save_edits():
		_rebuild_map_visuals()
		_hint_label.text = "地图编辑已保存到 " + Storage.display("map_edits/" + current_map_id + ".json")
	else:
		_hint_label.text = "保存失败：未绑定地图"


func _on_request_map_load() -> void:
	if _map_editor != null and _map_editor.load_edits(current_map_id):
		_hint_label.text = "已读取地图编辑"
	else:
		_hint_label.text = "没有该地图的编辑存档"


func _on_request_pixel_rebuild() -> void:
	var src := "res://assets/images/YYDS.png"
	var dst := "res://assets/images/campus_pixel.png"
	var script := "res://tools/map_pixelize.py"
	var py := "C:/Users/admin/.dsh/dsh-runtimes/dsh-next-primary-runtime/dependencies/python/python.exe"
	if not FileAccess.file_exists(script):
		_hint_label.text = "像素脚本缺失：" + script
		return
	var args := [ProjectSettings.globalize_path(script), ProjectSettings.globalize_path(src), ProjectSettings.globalize_path(dst), "5"]
	var output: Array = []
	var code := OS.execute(py, args, output, true)
	if code == 0:
		_rebuild_map_visuals()
		_hint_label.text = "像素地图已重建"
	else:
		_hint_label.text = "像素重建失败 code=" + str(code)


func _on_request_pixel_export() -> void:
	if _map_editor == null:
		return
	var path: String = _map_editor.export_full_map()
	_hint_label.text = "地图导出：" + (path if path != "" else "失败")


func _on_editor_selection(info: Dictionary) -> void:
	if not _map_editor.is_active():
		_sel_hint.visible = false
		return
	_sel_hint.visible = true
	if info.is_empty():
		_sel_hint.text = "未选中 · 拖拽新建矩形"
		return
	var kind := "触发器" if str(info.get("kind", "")) == "trigger" else "碰撞箱"
	var r: Variant = info.get("rect", Rect2())
	var rid := str(info.get("id", ""))
	if rid == "":
		rid = "#" + str(info.get("index", 0))
	_sel_hint.text = "已选 " + kind + " " + rid + " · %d,%d %dx%d · T 改判 · E 属性 · D 复制 · Del 删除" % [int(r.position.x), int(r.position.y), int(r.size.x), int(r.size.y)]

func _on_request_story_editor() -> void:
	if _story_editor == null:
		return
	var opening: bool = not _story_editor.is_active()
	_story_editor.set_active(opening)
	if opening and _map_editor != null and _map_editor.is_active():
		_map_editor.set_active(false)
		_editor_hint.visible = false
		_sel_hint.visible = false
	_hint_label.text = "剧情编辑器已打开（F7 关闭）" if opening else "剧情编辑器已关闭"

func _on_request_overlay_drop() -> void:
	var gid: String = _story_editor.get_current_graph_id() if _story_editor != null else ""
	if gid == "":
		_hint_label.text = "先在剧情编辑器里选一个图"
		return
	if StoryManager.drop_overlay(gid):
		_hint_label.text = "已丢弃覆盖层：" + gid + "（回到 res:// 原稿）"
	else:
		_hint_label.text = "该图没有覆盖层：" + gid

func _on_story_editor_play(graph_id: String, kind: String) -> void:
	if kind == "dialogue":
		if StoryManager.play_graph(graph_id):
			_story_editor.set_active(false)
	else:
		if StoryManager.play_chapter(graph_id):
			_story_editor.set_active(false)

func _on_story_editor_saved(graph_id: String, kind: String) -> void:
	_hint_label.text = "剧情已保存：" + graph_id + "（" + kind + "，" + Storage.display("story_edits/" + graph_id + ".json") + "）"

func start_minigame(minigame_id: String) -> void:
	if minigame_id == "":
		return
	if _minigame != null:
		return
	var registered: Array = []
	if FileAccess.file_exists("res://data/game/registry.json"):
		var f := FileAccess.open("res://data/game/registry.json", FileAccess.READ)
		if f != null:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			f.close()
			if parsed is Dictionary:
				var list: Variant = parsed.get("minigames", [])
				if list is Array:
					for item in list:
						if item is Dictionary:
							registered.append(str(item.get("id", "")))
	if not registered.has(minigame_id):
		push_warning("CampusScene: 未注册的小游戏 " + minigame_id)
		_hint_label.text = "未注册的小游戏：" + minigame_id
		return
	_minigame = MinigameLayerScript.new()
	_minigame.name = "MinigameLayer"
	_minigame.finished.connect(_on_minigame_finished)
	_minigame.closed.connect(_on_minigame_closed)
	add_child(_minigame)
	_minigame_active = true
	_player.velocity = Vector2.ZERO
	_hint_label.text = "小游戏进行中：" + minigame_id + " · ESC 放弃"
	_minigame.start(minigame_id)


func _on_minigame_finished(minigame_id: String, win: bool, score: int, detail: Dictionary) -> void:
	if win:
		match minigame_id:
			"quiz", "memory":
				GameState.add_iq("academic", 0.2)
			"battle", "chase":
				GameState.add_stat("reputation", 2.0)
			"bird":
				GameState.add_stat("star_energy", 3.0)
			_:
				GameState.add_stat("star_energy", 1.0)
		GameState.add_affection("xingqi", 1.0)
	_hint_label.text = "小游戏 · %s · 得分 %d · %s" % [
		"通过" if win else "失败", score, str(detail.get("kind", minigame_id))]


func _on_minigame_closed() -> void:
	_minigame = null
	_minigame_active = false


func _smoke_key(kc: int) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = kc
	event.physical_keycode = kc
	event.pressed = true
	return event


func _smoke_check_binding(action: String, expected: int) -> bool:
	if not InputMap.has_action(action):
		return false
	for event in InputMap.action_get_events(action):
		if event is InputEventKey:
			var key_event := event as InputEventKey
			if key_event.physical_keycode == expected or key_event.keycode == expected:
				return true
	return false


func run_editor_smoke_test() -> void:
	print("[EDITOR] chain: keybindings -> map rect -> convert -> save -> story node -> overlay")
	var bind_ok := _smoke_check_binding("map_editor_toggle", KEY_F8) \
		and _smoke_check_binding("ui_debug_panel", KEY_F9) \
		and _smoke_check_binding("story_editor_toggle", KEY_F7)
	print("[EDITOR] keybindings map_editor=F8 debug=F9 story=F7 -> ", bind_ok)
	# 直接走 MapEditor._unhandled_input，验证 F8 开关与 1/2 切画笔的真实输入路径。
	var input_ok := false
	if _map_editor != null:
		_map_editor.set_active(false)
		_map_editor._unhandled_input(_smoke_key(KEY_F8))
		var f8_opens: bool = _map_editor.is_active()
		var hint_open: bool = _editor_hint.visible
		_map_editor._unhandled_input(_smoke_key(KEY_1))
		var mode1: bool = _map_editor.get_mode_name() == "触发器"
		_map_editor._unhandled_input(_smoke_key(KEY_2))
		var mode2: bool = _map_editor.get_mode_name() == "碰撞箱"
		_map_editor._unhandled_input(_smoke_key(KEY_F8))
		var f8_closes: bool = not _map_editor.is_active()
		var hint_closed: bool = not _editor_hint.visible
		input_ok = f8_opens and hint_open and mode1 and mode2 and f8_closes and hint_closed
		print("[EDITOR] input f8_open=", f8_opens, " hint=", hint_open, " mode1=", mode1, " mode2=", mode2, " f8_close=", f8_closes)
	# 缩放 / 拖边缘改大小
	var zoom_ok := false
	var resize_ok := false
	if _map_editor != null:
		_map_editor.set_active(true)
		_map_editor._zoom_at(Vector2(400, 300), 1.5)
		zoom_ok = _map_editor.get_zoom() > 1.1
		var probe := Rect2(Vector2(300, 300), Vector2(120, 80))
		_map_editor.create_rect(probe, false)
		var handle_hit: String = _map_editor._handle_at(probe.position)
		_map_editor._resize_handle = "br"
		_map_editor._resize_orig = probe
		_map_editor._resize_to(probe.end + Vector2(50, 40))
		var after: Rect2 = _map_editor.get_selection()["rect"]
		resize_ok = handle_hit == "tl" and after.size.x > probe.size.x and after.size.y > probe.size.y
		_map_editor.set_active(false)
		print("[EDITOR] zoom_ok=", zoom_ok, " handle_hit=", handle_hit, " resize_ok=", resize_ok)
	var ok_rect := false
	var ok_conv := false
	var ok_sel := false
	var ok_map_save := false
	if _map_editor != null:
		var before: int = _map_editor.current_triggers().size()
		var sel: Dictionary = _map_editor.create_rect(Rect2(Vector2(120, 140), Vector2(96, 64)), true)
		ok_rect = _map_editor.current_triggers().size() == before + 1 and not sel.is_empty()
		var new_id := str(sel.get("id", ""))
		ok_conv = _map_editor.convert_selected_to("box")
		var box_count: int = _map_editor.current_boxes().size()
		ok_sel = _map_editor.select_box(box_count - 1)
		print("[EDITOR] rect_ok=", ok_rect, " convert_ok=", ok_conv, " select_ok=", ok_sel, " new_id=", new_id)
		ok_map_save = _map_editor.save_edits()
		print("[EDITOR] map_save_ok=", ok_map_save, " path=", _map_editor._edit_path(current_map_id))
		_map_editor.clear_edits()
		_map_editor.apply_to_map()
		# 自检不留副作用：删掉刚写出的 map_edits，避免下次启动读到污染数据。
		var cleanup_path := Storage.path("map_edits/" + current_map_id + ".json")
		if FileAccess.file_exists(cleanup_path):
			DirAccess.remove_absolute(cleanup_path)
		_rebuild_map_visuals()
	var ok_story := false
	var ok_overlay := false
	if _story_editor != null:
		var gid := "smoke_story"
		_story_editor._kind = "chapter"
		_story_editor._graph_id = gid
		var opt_a := {"text": "选项A", "next": ""}
		var opt_b := {"text": "选项B", "next": "n1"}
		var node_2 := {"speaker": "星琪", "text": "自检第二句", "next": null, "options": [opt_a, opt_b]}
		var node_1 := {"speaker": "旁白", "text": "自检第一句", "next": "n2"}
		var nodes: Dictionary = {"n1": node_1, "n2": node_2}
		_story_editor._doc = {"id": gid, "title": "自检", "start_node": "n1", "nodes": nodes}
		ok_story = _story_editor._save_payload()
		StoryManager.load_game_data()
		ok_overlay = StoryManager.has_overlay(gid) and StoryManager.chapters.has(gid)
		print("[EDITOR] story_save_ok=", ok_story, " overlay_applied=", ok_overlay)
		StoryManager.drop_overlay(gid)
		var stored := StoryManager.chapters.has(gid)
		print("[EDITOR] overlay_dropped=", not stored)
		ok_overlay = ok_overlay and not stored
	var passed := bind_ok and input_ok and zoom_ok and resize_ok and ok_rect and ok_conv and ok_sel and ok_map_save and ok_story and ok_overlay
	print("[EDITOR] RESULT: ", "PASS" if passed else "FAIL")
	get_tree().quit(0 if passed else 1)


func run_map_smoke_test() -> void:
	print("[MAP] chain: quest -> collision -> teleport -> story -> minigame")
	var boxes := MapManager.get_collision_boxes()
	var bodies := 0
	for child in _collision_layer.get_children():
		if child is StaticBody2D and not child.is_queued_for_deletion():
			bodies += 1
	var collision_ok := bodies == boxes.size() and boxes.size() > 0
	var prompt_ok := _smoke_enter_trigger("trig_greeting_gate")
	_try_interact()
	await get_tree().process_frame
	await get_tree().process_frame
	var fire_ok := StoryManager.current_id == "greeting_gate"
	_smoke_advance_story()
	var quest_volunteer_ok := str(QuestManager.get_current_step().get("id", "")) == "activate_student_card"

	_smoke_enter_trigger("trig_enable_stats")
	_try_interact()
	await get_tree().process_frame
	var stats_ok := bool(GameState.get_flag("stats_enabled", false))
	var quest_card_ok := str(QuestManager.get_current_step().get("id", "")) == "enter_main_building"

	_smoke_enter_trigger("door_main_building")
	_try_interact()
	await get_tree().process_frame
	await get_tree().process_frame
	var main_ok := current_map_id == "main_building" and _player.position.distance_to(Vector2(620, 580)) < 1.0
	# 真正驱动 CharacterBody2D 向墙移动，确认物理碰撞而不是仅有 StaticBody2D 节点。
	var wall_ok := false
	_journal.visible = true
	_player.position = Vector2(600, 10)
	for i in range(16):
		_player.velocity = Vector2(0, 240)
		_player.move_and_slide()
		await get_tree().physics_frame
	wall_ok = _player.position.y < 39.0
	_journal.visible = false
	_player.position = Vector2(620, 580)
	main_ok = main_ok and wall_ok
	_smoke_enter_trigger("enter_classroom_101")
	_try_interact()
	await get_tree().process_frame
	await get_tree().process_frame
	var classroom_ok := current_map_id == "classroom_main"
	_smoke_enter_trigger("start_class_selfintroduce")
	_try_interact()
	await get_tree().process_frame
	await get_tree().process_frame
	var intro_started := StoryManager.current_id == "start_class_selfintroduce"
	_smoke_advance_story()
	var intro_ok := bool(GameState.get_flag("chapter:start_class_selfintroduce", false)) and QuestManager.is_complete()
	# 序列化再恢复，确认旧的一次性触发器缓存不会覆盖存档状态。
	GameState.from_dict(GameState.to_dict())
	var persistence_ok := not MapManager.is_trigger_active("start_class_selfintroduce", true)

	_smoke_enter_trigger("classroom_exit")
	_try_interact()
	await get_tree().process_frame
	await get_tree().process_frame
	var exit_ok := current_map_id == "main_building" and _player.position.distance_to(Vector2(380, 300)) < 1.0
	_smoke_enter_trigger("go_to_2f")
	_try_interact()
	await get_tree().process_frame
	await get_tree().process_frame
	var library_ok := current_map_id == "main_building_2f"
	_smoke_enter_trigger("go_to_1f")
	_try_interact()
	await get_tree().process_frame
	await get_tree().process_frame
	library_ok = library_ok and current_map_id == "main_building"
	_smoke_enter_trigger("exit_to_campus")
	_try_interact()
	await get_tree().process_frame
	await get_tree().process_frame
	var campus_return_ok := current_map_id == "campus_main" and _player.position.distance_to(Vector2(1170, 1160)) < 1.0

	_smoke_enter_trigger("door_science_building")
	_try_interact()
	await get_tree().process_frame
	await get_tree().process_frame
	var science_ok := current_map_id == "science_building"
	_smoke_enter_trigger("exit_to_campus")
	_try_interact()
	await get_tree().process_frame
	await get_tree().process_frame
	science_ok = science_ok and current_map_id == "campus_main" and _player.position.distance_to(Vector2(1620, 1210)) < 1.0

	_smoke_enter_trigger("trig_catch_minigame")
	_try_interact()
	await get_tree().process_frame
	await get_tree().process_frame
	var minigame_ok := _minigame_active and _minigame != null
	if _minigame != null:
		_minigame._close()
		await get_tree().process_frame
	minigame_ok = minigame_ok and not _minigame_active
	MapManager.set_trigger_active("trig_catch_minigame", false)
	GameState.reset_runtime()
	var reset_ok := MapManager.is_trigger_active("trig_catch_minigame", true) and not bool(GameState.get_flag("stats_enabled", false))

	print("[MAP] collision=", collision_ok, " prompt=", prompt_ok, " dialogue=", fire_ok,
		" quest=", quest_volunteer_ok and quest_card_ok and intro_ok, " stats=", stats_ok)
	print("[MAP] main=", main_ok, " classroom=", classroom_ok, " intro_started=", intro_started,
		" exit=", exit_ok, " library=", library_ok, " campus_return=", campus_return_ok,
		" science=", science_ok, " minigame=", minigame_ok, " persistence=", persistence_ok, " reset=", reset_ok)
	var passed := collision_ok and prompt_ok and fire_ok and quest_volunteer_ok and quest_card_ok and stats_ok and main_ok and classroom_ok and intro_started and intro_ok and exit_ok and library_ok and campus_return_ok and science_ok and minigame_ok and persistence_ok and reset_ok
	print("[MAP] RESULT: ", "PASS" if passed else "FAIL")
	get_tree().quit(0 if passed else 1)


func _smoke_enter_trigger(trigger_id: String) -> bool:
	for trigger in MapManager.get_triggers():
		if trigger is Dictionary and str(trigger.get("id", "")) == trigger_id:
			var rect: Array = trigger["rect"]
			_player.position = Vector2(float(rect[0]) + float(rect[2]) * 0.5, float(rect[1]) + float(rect[3]) * 0.5)
			_update_trigger_prompt()
			return _interact_label.visible and str(_active_trigger.get("id", "")) == trigger_id
	print("[MAP] missing trigger ", current_map_id, ":", trigger_id)
	return false


func _smoke_advance_story() -> void:
	var guard := 0
	while StoryManager.current_node_id != "" and guard < 100:
		if not StoryManager.current_options.is_empty():
			StoryManager.choose_option(0)
		else:
			StoryManager.advance()
		guard += 1
	if guard >= 100:
		push_warning("[MAP] story advance guard exhausted")


func run_smoke_test() -> void:
	print("[SMOKE] chain: status -> scene -> event -> dialogue -> on_end")
	_fired_events.clear()
	var tier_targets := {
		"xq_tired_75": 80, "xq_tired_60": 65, "xq_tired_40": 45,
		"xq_tired_20": 25, "xq_tired_0": 0
	}
	var dialog_order := ["xq_tired_75", "xq_tired_60", "xq_tired_40", "xq_tired_20", "xq_tired_0"]
	var tier_ok := true
	for dialogue_id in dialog_order:
		var target := int(tier_targets[dialogue_id])
		GameState.add_affection("xingqi", target - GameState.get_affection("xingqi"))
		StatusEffectManager.apply("tired")
		EventManager.enter_scene("classroom")
		var guard := 0
		while DialogueManager.is_playing() and guard < 50:
			DialogueManager.advance()
			guard += 1
		var hit = _smoke_dialogue_id == dialogue_id
		tier_ok = tier_ok and hit
		print("[SMOKE] affection=", target, " -> ", _smoke_dialogue_id, " hit=", hit)
	var tired_removed := not GameState.has_status("tired")
	var social_blocked := GameState.add_iq("social", 0.5) == 0.0
	var academic_added := GameState.add_iq("academic", 0.5) == 0.5
	var influence_ok := GameState.get_stat("influence") == 0.0
	print("[SMOKE] tier_ok=", tier_ok, " tired_removed=", tired_removed,
		" iq social_blocked=", social_blocked, " academic_added=", academic_added,
		" influence_ok=", influence_ok)
	var passed := tier_ok and tired_removed and social_blocked and academic_added and influence_ok
	print("[SMOKE] RESULT: ", "PASS" if passed else "FAIL")
	get_tree().quit(0 if passed else 1)


func run_shot() -> void:
	for i in 120:
		await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	img.save_png("C:/Files/XingyuanProject/tools/shot_campus.png")
	print("[SHOT] saved ", img.get_width(), "x", img.get_height())
	get_tree().quit()


func run_editor_shot() -> void:
	for i in 90:
		await get_tree().process_frame
	_on_request_story_editor()
	for i in 20:
		await get_tree().process_frame
	_save_shot("shot_story_editor.png")
	_on_request_story_editor()
	_on_request_editor_toggle()
	for i in 20:
		await get_tree().process_frame
	_save_shot("shot_map_editor.png")
	get_tree().quit()


func run_world_shot() -> void:
	GameState.set_flag("triggered:trig_greeting_gate", true)
	GameState.set_flag("triggered:trig_enable_stats", true)
	GameState.set_flag("stats_enabled", true)
	_player.position = Vector2(1170, 1160)
	_update_trigger_prompt()
	_update_quest_hud()
	for i in 60:
		await get_tree().process_frame
	_save_shot("shot_expanded_campus.png")
	load_map("main_building")
	for i in 30:
		await get_tree().process_frame
	_save_shot("shot_expanded_main.png")
	_journal.visible = true
	_journal._refresh()
	for i in 12:
		await get_tree().process_frame
	_save_shot("shot_journal.png")
	_journal.visible = false
	load_map("classroom_main")
	for i in 30:
		await get_tree().process_frame
	_save_shot("shot_expanded_classroom.png")
	get_tree().quit()


func _save_shot(file_name: String) -> void:
	var path := "C:/Files/XingyuanProject/tools/" + file_name
	var img := get_viewport().get_texture().get_image()
	img.save_png(path)
	print("[SHOT] ", path, " ", img.get_width(), "x", img.get_height())
