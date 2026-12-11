extends Node2D
## 校园场景占位实现（Godot 3.5.3）：一套地图 + 四套形态配置（tint / npcs / enemies / overlay）。
## 硬约束 4：四形态共用一套场景，用配置切换，禁止复制场景。
## 这里只搭跑通「好累进教室」事件链路的最小世界，美术与地图在编辑器里替换。

const StatusBookScript = preload("res://scenes/ui/StatusBook.gd")
const DialogueBoxScript = preload("res://scenes/ui/DialogueBox.gd")
const DebugPanelScript = preload("res://scenes/ui/DebugPanel.gd")

const PLAYER_SPEED = 160.0
const SPRINT_SPEED = 320.0
const SPRINT_TIRED_SECONDS = 30.0
const STAMINA_DRAIN = 8.0
const STAMINA_REGEN = 12.0
const CLASSROOM_START_X = 800.0

var current_scene_id = ""
var current_form = "normal"
var current_overlay = null

var _world
var _sprint_accum = 0.0
var _player
var _room_label
var _form_label

# 自检用
var _fired_events = []
var _smoke_dialogue_id = ""

func _ready():
	_build_world()
	_build_hud()
	apply_form("normal")
	current_scene_id = ""
	enter_scene("campus")
	if "--smoke" in OS.get_cmdline_args():
		call_deferred("_run_smoke_test")

func _physics_process(delta):
	if DialogueManager.is_playing():
		return
	var direction = Vector2.ZERO
	if Input.is_action_pressed("move_left"):
		direction.x -= 1.0
	if Input.is_action_pressed("move_right"):
		direction.x += 1.0
	if Input.is_action_pressed("move_up"):
		direction.y -= 1.0
	if Input.is_action_pressed("move_down"):
		direction.y += 1.0
	if direction == Vector2.ZERO:
		GameState.add_stat("stamina", STAMINA_REGEN * delta)
		return
	direction = direction.normalized()
	var sprinting = Input.is_action_pressed("sprint") and GameState.get_stat("stamina") > 0.0
	var speed = SPRINT_SPEED if sprinting else PLAYER_SPEED
	_player.move_and_slide(direction * speed)
	_keep_player_in_view()
	if sprinting:
		GameState.add_stat("stamina", -STAMINA_DRAIN * delta)
		_sprint_accum += delta
		if _sprint_accum >= SPRINT_TIRED_SECONDS:
			_sprint_accum = 0.0
			StatusEffectManager.apply("tired")
	else:
		GameState.add_stat("stamina", STAMINA_REGEN * delta)

func enter_scene(scene_id):
	if current_scene_id == scene_id and scene_id != "":
		return
	current_scene_id = scene_id
	if scene_id == "classroom":
		_room_label.text = GameState.ui_text("current_area") + GameState.ui_text("room_classroom")
	else:
		_room_label.text = GameState.ui_text("current_area") + GameState.ui_text("room_campus")
	EventManager.enter_scene(scene_id)

## 四形态切换：tint 走世界 modulate，enemies 走分组显隐，npcs/overlay 留待后续系统。
func apply_form(form_id):
	var forms = GameState._dget(GameState.data, "campus_forms", {})
	var config = GameState._dget(forms, form_id, {})
	if not (config is Dictionary) or config.empty():
		push_warning("CampusScene: 未定义形态 " + form_id)
		return
	current_form = form_id
	current_overlay = GameState._dget(config, "overlay", null)
	_world.modulate = Color(str(GameState._dget(config, "tint", "#FFFFFF")))
	var enemies_enabled = bool(GameState._dget(config, "enemies", false))
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy is CanvasItem:
			enemy.visible = enemies_enabled
	_form_label.text = GameState.ui_text("form_prefix") + str(GameState._dget(config, "name", form_id))

# ---------- 场景搭建 ----------

func _build_world():
	var view = get_viewport_rect().size
	_world = Node2D.new()
	_world.name = "World"
	add_child(_world)

	var background = ColorRect.new()
	background.name = "Background"
	background.rect_position = Vector2.ZERO
	background.rect_size = view
	background.color = Color("#2b2b33")
	_world.add_child(background)

	var classroom_visual = ColorRect.new()
	classroom_visual.name = "ClassroomVisual"
	classroom_visual.rect_position = Vector2(CLASSROOM_START_X, 0)
	classroom_visual.rect_size = Vector2(view.x - CLASSROOM_START_X, view.y)
	classroom_visual.color = Color("#3a3140")
	_world.add_child(classroom_visual)

	var sign_label = Label.new()
	sign_label.text = GameState.ui_text("classroom_sign")
	sign_label.rect_position = Vector2(CLASSROOM_START_X + 160, 40)
	_world.add_child(sign_label)

	_player = KinematicBody2D.new()
	_player.name = "Player"
	_player.position = Vector2(240, 520)
	var collider = CollisionShape2D.new()
	var shape = RectangleShape2D.new()
	shape.extents = Vector2(13, 23)
	collider.shape = shape
	_player.add_child(collider)
	var body_rect = ColorRect.new()
	body_rect.color = Color("#f0e2c8")
	body_rect.rect_position = Vector2(-13, -23)
	body_rect.rect_size = Vector2(26, 46)
	_player.add_child(body_rect)
	_world.add_child(_player)

	var classroom_area = Area2D.new()
	classroom_area.name = "ClassroomArea"
	classroom_area.position = Vector2(CLASSROOM_START_X + (view.x - CLASSROOM_START_X) * 0.5, view.y * 0.5)
	var area_collider = CollisionShape2D.new()
	var area_shape = RectangleShape2D.new()
	area_shape.extents = Vector2((view.x - CLASSROOM_START_X) * 0.5, view.y * 0.5)
	area_collider.shape = area_shape
	classroom_area.add_child(area_collider)
	classroom_area.connect("body_entered", self, "_on_classroom_body_entered")
	_world.add_child(classroom_area)

func _build_hud():
	var hud = CanvasLayer.new()
	hud.layer = 10
	add_child(hud)
	_room_label = Label.new()
	_room_label.rect_position = Vector2(24, 20)
	hud.add_child(_room_label)
	_form_label = Label.new()
	_form_label.rect_position = Vector2(24, 46)
	hud.add_child(_form_label)
	var hint = Label.new()
	hint.text = GameState.ui_text("hud_hint")
	hint.rect_position = Vector2(24, 72)
	hud.add_child(hint)

	add_child(StatusBookScript.new())
	add_child(DialogueBoxScript.new())
	var debug_panel = DebugPanelScript.new()
	debug_panel.visible = OS.is_debug_build()
	debug_panel.connect("request_scene", self, "enter_scene")
	debug_panel.connect("request_form", self, "apply_form")
	add_child(debug_panel)

# ---------- 交互 ----------

func _on_classroom_body_entered(body):
	if body == _player:
		enter_scene("classroom")

func _keep_player_in_view():
	var view = get_viewport_rect().size
	_player.position.x = clamp(_player.position.x, 20.0, view.x - 20.0)
	_player.position.y = clamp(_player.position.y, 60.0, view.y - 20.0)

# ---------- 自检：godot --headless --path F:\Xingyuan -- --smoke ----------

func _run_smoke_test():
	print("[SMOKE] chain: status -> scene -> event -> dialogue -> on_end")
	_fired_events.clear()
	EventManager.connect("event_fired", self, "_on_smoke_event_fired")
	# 验收第 3 条：好感 0/25/45/65/80 分别触发对应档位对话
	var tier_targets = {
		"xq_tired_75": 80,
		"xq_tired_60": 65,
		"xq_tired_40": 45,
		"xq_tired_20": 25,
		"xq_tired_0": 0
	}
	var tier_ok = true
	for dialogue_id in ["xq_tired_75", "xq_tired_60", "xq_tired_40", "xq_tired_20", "xq_tired_0"]:
		var target = int(tier_targets[dialogue_id])
		var delta = target - GameState.get_affection("xingqi")
		GameState.add_affection("xingqi", delta)
		StatusEffectManager.apply("tired")
		EventManager.enter_scene("classroom")
		var guard = 0
		while DialogueManager.is_playing() and guard < 50:
			DialogueManager.advance()
			guard += 1
		var hit = _smoke_dialogue_id == dialogue_id
		tier_ok = tier_ok and hit
		print("[SMOKE] affection=", target, " -> ", _smoke_dialogue_id, " hit=", hit)
	var tired_removed = not GameState.has_status("tired")
	# IQ 双轨：学术段(0~5)拦社交来源，放行学术来源；influence 独立存在（硬约束 7）
	var social_blocked = GameState.add_iq("social", 0.5) == 0.0
	var academic_added = GameState.add_iq("academic", 0.5) == 0.5
	var influence_ok = GameState.get_stat("influence") == 0.0
	print("[SMOKE] tier_ok=", tier_ok, " tired_removed=", tired_removed, " iq social_blocked=", social_blocked, " academic_added=", academic_added, " influence_ok=", influence_ok)
	var passed = tier_ok and tired_removed and social_blocked and academic_added and influence_ok
	print("[SMOKE] RESULT: ", "PASS" if passed else "FAIL")
	get_tree().quit(0 if passed else 1)

func _on_smoke_event_fired(event_id, dialogue_id):
	_fired_events.append(event_id)
	_smoke_dialogue_id = dialogue_id
