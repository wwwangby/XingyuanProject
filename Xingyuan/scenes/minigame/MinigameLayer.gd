extends CanvasLayer
## 小游戏运行时（Godot 4.7）：把 galgame/xingyuan/scenes/minigame_scene.py 的七种玩法
## 1:1 移植到 Godot。所有数值来自 data/game/registry.json 的 minigames[].config。
## 坐标系与 PyGame 版完全一致（1280x720，逐帧步进，60 帧/秒）。

signal finished(minigame_id: String, win: bool, score: int, detail: Dictionary)
signal closed()

const SCREEN_W := 1280.0
const SCREEN_H := 720.0
const FONT_PATH := "res://assets/fonts/simkai.ttf"
const REGISTRY_PATH := "res://data/game/registry.json"

const C_BG_TOP := Color("#1b1a24")
const C_BG_BOTTOM := Color("#2c2436")
const C_PANEL := Color("#151219")
const C_BORDER := Color("#7f6ea8")
const C_TEXT := Color("#f4f1ea")
const C_DIM := Color("#9a93a8")
const C_GOLD := Color("#f2c97d")
const C_PINK := Color("#f2a0c0")
const C_MINT := Color("#8fe0c8")
const C_BLUE := Color("#8fb8f2")
const C_RED := Color("#e06060")

const QUIZ_BANK := [
	{"q": "星缘学院中，负责管理校园大门志愿者的学生组织是？", "a": ["学生会", "志愿者协会", "社团联合会", "研究院"], "c": 1},
	{"q": "1, 1, 2, 3, 5, 8, 13, 下一个数是？", "a": ["17", "19", "21", "24"], "c": 2},
	{"q": "水的化学式是？", "a": ["H2O", "CO2", "O2", "H2SO4"], "c": 0},
	{"q": "下列哪种动物属于鸟类？", "a": ["蝙蝠", "海豚", "企鹅", "蜻蜓"], "c": 2},
	{"q": "中国的首都是？", "a": ["上海", "北京", "深圳", "西安"], "c": 1},
	{"q": "星缘学院实验楼里的研究员最喜欢的颜色是？", "a": ["蓝色", "绿色", "黄色", "橙色"], "c": 0},
	{"q": "2的10次方等于？", "a": ["512", "1024", "2048", "256"], "c": 1},
	{"q": "图书管理员最喜欢借给你的书是？", "a": ["菜谱大全", "高等数学", "占星术入门", "漫画"], "c": 1},
]

var minigame_id := ""
var kind := ""
var config: Dictionary = {}
var title := ""
var subtitle := ""

var target_score := 0
var score := 0
var frame := 0
var game_over := false
var win := false
var _reported := false

# catch / dodge
var _paddle := Rect2()
var _item_size := 20.0
var _player_speed := 30.0
var _spawn_interval := 45
var _fall_speed := 6.0
var _spawn_count := 1
var _items: Array = []

# bird
var _bird := Rect2()
var _bird_vy := 0.0
var _gravity := 0.55
var _flap := -8.0
var _pipe_gap := 140.0
var _pipe_speed := 3.0
var _pipe_interval := 90
var _pipe_w := 70.0
var _pipes: Array = []
var _scored: Array = []
var _pipe_uid := 0

# chase
var _chase_player := Rect2()
var _chase_bird := Rect2()
var _chase_bdx := 2.0
var _chase_bdy := 1.2
var _chase_bspeed := 3.0
var _chase_change := 60
var _time_limit := 30.0

# memory
var _max_lives := 3
var _lives := 3
var _digits := 3
var _target_rounds := 5
var _round := 0
var _phase := "show"
var _phase_timer := 0
var _show_duration := 120
var _number := ""
var _typed := ""
var _last_result := ""

# quiz
var _quiz: Array = []
var _q_index := 0
var _selected := -1
var _answered := false
var _right := 0
var _feedback := -1
var _fb_timer := 0

# battle
var _battle_player := Rect2()
var _battle_hp := 100.0
var _battle_max_hp := 100.0
var _enemy_hp := 2400.0
var _enemy_max_hp := 2400.0
var _enemy := Rect2()
var _attack_damage := 18.0
var _attack_cd := 8
var _attack_timer := 0
var _invincible := 0
var _shots: Array = []
var _slashes: Array = []
var _enemy_timer := 0
var _battle_phase := 1
var _battle_speed := 7.0
var _mouse := Vector2.ZERO

var _canvas: Control
var _font: Font


func _ready() -> void:
	layer = 60
	_font = load(FONT_PATH) as Font
	if _font == null:
		_font = ThemeDB.fallback_font
	_canvas = Control.new()
	_canvas.name = "Canvas"
	_canvas.position = Vector2.ZERO
	_canvas.size = Vector2(SCREEN_W, SCREEN_H)
	_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_canvas.draw.connect(_on_canvas_draw)
	add_child(_canvas)
	set_process_input(true)
	set_physics_process(true)


func load_config(mg_id: String) -> Dictionary:
	if not FileAccess.file_exists(REGISTRY_PATH):
		return {}
	var f := FileAccess.open(REGISTRY_PATH, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if not (parsed is Dictionary):
		return {}
	var list: Variant = parsed.get("minigames", [])
	if list is Array:
		for item in list:
			if item is Dictionary and str(item.get("id", "")) == mg_id:
				var cfg: Variant = item.get("config", {})
				return cfg if cfg is Dictionary else {}
	return {}


func start(mg_id: String) -> void:
	var raw := mg_id
	if raw.begins_with("minigame:"):
		raw = raw.substr(9)
	minigame_id = raw
	config = load_config(raw)
	kind = raw
	score = 0
	frame = 0
	game_over = false
	win = false
	_reported = false
	_items = []
	_pipes = []
	_scored = []
	_shots = []
	_slashes = []
	match raw:
		"catch":
			title = "星光接物"
			subtitle = "接住所有星光，漏掉一颗即失败"
			target_score = int(config.get("target_score", 30))
			_paddle = Rect2(SCREEN_W * 0.5 - 40.0, SCREEN_H - 60.0, 80.0, 20.0)
			_item_size = float(config.get("item_size", 20))
			_player_speed = float(config.get("player_speed", 30))
			_spawn_interval = int(config.get("spawn_interval", 45))
			_fall_speed = float(config.get("fall_speed", 6))
			_spawn_count = 1
		"dodge":
			title = "星尘躲避"
			subtitle = "躲开落下的星尘，被击中即失败"
			target_score = int(config.get("target_score", 300))
			_paddle = Rect2(SCREEN_W * 0.5 - 24.0, SCREEN_H - 72.0, 48.0, 24.0)
			_item_size = float(config.get("item_size", 28))
			_player_speed = float(config.get("player_speed", 9))
			_spawn_interval = int(config.get("spawn_interval", 16))
			_fall_speed = float(config.get("fall_speed", 9))
			_spawn_count = int(config.get("spawn_count", 3))
		"bird":
			title = "飞鸟挑战"
			subtitle = "空格 / W 拍翅，穿过星门"
			target_score = int(config.get("target_score", 20))
			_gravity = float(config.get("gravity", 0.55))
			_flap = float(config.get("flap", -8))
			_pipe_gap = float(config.get("pipe_gap", 140))
			_pipe_speed = float(config.get("pipe_speed", 3))
			_pipe_interval = int(config.get("pipe_interval", 90))
			_bird = Rect2(SCREEN_W / 3.0, SCREEN_H * 0.5 - 16.0, 36.0, 28.0)
			_bird_vy = 0.0
		"chase":
			title = "追鸟挑战"
			subtitle = "限时追上小白鸽"
			_time_limit = float(config.get("time_limit", 30.0))
			_chase_player = Rect2(SCREEN_W * 0.5 - 24.0, SCREEN_H * 0.5 - 32.0, 48.0, 64.0)
			_player_speed = float(config.get("player_speed", 5))
			_chase_bird = Rect2(SCREEN_W * 0.75 - 18.0, SCREEN_H * 0.25, 36.0, 28.0)
			_chase_bdx = 2.0
			_chase_bdy = 1.2
			_chase_bspeed = float(config.get("bird_speed", 3.0))
			_chase_change = 60
		"memory":
			title = "数字记忆"
			subtitle = "记住数字，消失后键入"
			_max_lives = 3
			_lives = _max_lives
			_digits = int(config.get("start_digits", 3))
			_target_rounds = int(config.get("target_rounds", 5))
			_show_duration = int(config.get("show_frames", 120))
			_round = 0
			_phase = "show"
			_phase_timer = 0
			_number = _rand_number(_digits)
			_typed = ""
			_last_result = ""
		"quiz":
			title = "星缘问答"
			subtitle = "五题单选，答对四题过关"
			_quiz = _pick_quiz(int(config.get("count", 5)))
			target_score = int(config.get("target_score", 4))
			_q_index = 0
			_selected = -1
			_answered = false
			_right = 0
			_feedback = -1
			_fb_timer = 0
		"battle":
			title = "深渊魔像"
			subtitle = "鼠标左键劈砍，躲开弹幕"
			_battle_player = Rect2(SCREEN_W * 0.5 - 18.0, SCREEN_H - 110.0, 36.0, 36.0)
			_battle_speed = float(config.get("player_speed", 7))
			_battle_hp = float(config.get("player_hp", 100))
			_battle_max_hp = _battle_hp
			_enemy_max_hp = float(config.get("enemy_hp", 2400))
			_enemy_hp = _enemy_max_hp
			_enemy = Rect2(SCREEN_W * 0.5 - 74.0, 145.0, 148.0, 92.0)
			_attack_damage = float(config.get("attack_damage", 18))
			_attack_cd = int(config.get("attack_cooldown", 8))
			_attack_timer = 0
			_invincible = 0
			_enemy_timer = 0
			_battle_phase = 1
		_:
			title = str(raw)
			subtitle = "未知玩法，按 ESC 返回"
			target_score = 0
	if _canvas != null:
		_canvas.queue_redraw()


func _pick_quiz(count: int) -> Array:
	# 优先读外部 data/questions.json（按难度），为空才回退内置 QUIZ_BANK。
	var bank: Array = []
	var qdata: Dictionary = GameState._dget(GameState.data, "questions", {})
	var qmap: Dictionary = GameState._dget(qdata, "questions", {})
	var difficulty := str(config.get("difficulty", ""))
	if difficulty == "":
		difficulty = str(GameState._dget(qdata, "default_difficulty", "normal"))
	var pool: Variant = GameState._dget(qmap, difficulty, [])
	if pool is Array:
		for item in pool:
			if item is Dictionary and item.has("q") and item.has("a") and item.has("c"):
				bank.append((item as Dictionary).duplicate(true))
	if bank.is_empty():
		bank = QUIZ_BANK.duplicate(true)
	for i in range(bank.size() - 1, 0, -1):
		var j := randi_range(0, i)
		var tmp: Variant = bank[i]
		bank[i] = bank[j]
		bank[j] = tmp
	return bank.slice(0, mini(count, bank.size()))


func _rand_number(n: int) -> String:
	var s := ""
	for i in range(maxi(1, n)):
		s += str(randi_range(0, 9))
	return s


func _physics_process(_delta: float) -> void:
	if kind == "":
		return
	if _canvas == null:
		return
	if not game_over:
		frame += 1
		match kind:
			"catch", "dodge":
				_update_falling()
			"bird":
				_update_bird()
			"chase":
				_update_chase()
			"memory":
				_update_memory()
			"quiz":
				_update_quiz()
			"battle":
				_update_battle()
	if _canvas != null:
		_canvas.queue_redraw()


func _report() -> void:
	if _reported:
		return
	_reported = true
	var detail := {
		"kind": kind,
		"score": score,
		"target_score": target_score,
		"frames": frame,
		"lives": _lives if kind == "memory" else -1,
		"hp_left": int(_battle_hp) if kind == "battle" else -1,
	}
	finished.emit(minigame_id, win, score, detail)


func _close() -> void:
	closed.emit()
	queue_free()


# ---------- catch / dodge ----------

func _update_falling() -> void:
	var dir := 0.0
	if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
		dir -= 1.0
	if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
		dir += 1.0
	_paddle.position.x += dir * _player_speed
	_paddle.position.x = clampf(_paddle.position.x, 0.0, SCREEN_W - _paddle.size.x)

	if frame % maxi(1, _spawn_interval) == 0:
		for i in range(maxi(1, _spawn_count)):
			var x := float(randi_range(0, int(maxf(1.0, SCREEN_W - _item_size))))
			_items.append(Vector2(x, -_item_size))

	var keep: Array = []
	for item in _items:
		var p: Vector2 = item
		p.y += _fall_speed
		if p.y > SCREEN_H:
			if kind == "catch":
				game_over = true
				win = false
				_report()
				return
			score += 1
			if score >= target_score:
				game_over = true
				win = true
				_report()
				return
			continue
		var r := Rect2(p, Vector2(_item_size, _item_size))
		if r.intersects(_paddle):
			if kind == "catch":
				score += 1
				if score >= target_score:
					game_over = true
					win = true
					_report()
					return
			else:
				game_over = true
				win = false
				_report()
				return
			continue
		keep.append(p)
	_items = keep


# ---------- bird ----------

func _update_bird() -> void:
	_bird_vy += _gravity
	_bird.position.y += _bird_vy
	if frame % maxi(1, _pipe_interval) == 0:
		var hi := int(maxf(120.0, SCREEN_H - 120.0 - _pipe_gap))
		_pipes.append({"x": SCREEN_W, "gap_top": float(randi_range(120, maxi(120, hi)))})
	var kept: Array = []
	for pipe in _pipes:
		var pp: Dictionary = pipe
		pp["x"] = float(pp["x"]) - _pipe_speed
		if float(pp["x"]) + _pipe_w > 0.0:
			kept.append(pp)
	_pipes = kept
	if _bird.position.y <= 0.0 or _bird.end.y >= SCREEN_H - 40.0:
		game_over = true
		win = false
		_report()
		return
	for i in range(_pipes.size()):
		var pp: Dictionary = _pipes[i]
		var top := Rect2(float(pp["x"]), 0.0, _pipe_w, float(pp["gap_top"]))
		var gap_top: float = float(pp["gap_top"])
		var bottom := Rect2(float(pp["x"]), gap_top + _pipe_gap, _pipe_w, SCREEN_H - 40.0 - (gap_top + _pipe_gap))
		if _bird.intersects(top) or _bird.intersects(bottom):
			game_over = true
			win = false
			_report()
			return
		if not _scored.has(i) and _bird.position.x > float(pp["x"]) + _pipe_w:
			_scored.append(i)
			score += 1
			if score >= target_score:
				game_over = true
				win = true
				_report()
				return


# ---------- chase ----------

func _update_chase() -> void:
	var dir := Vector2.ZERO
	if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
		dir.x -= 1.0
	if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
		dir.x += 1.0
	if Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W):
		dir.y -= 1.0
	if Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S):
		dir.y += 1.0
	_chase_player.position += dir * _player_speed
	_chase_player.position.x = clampf(_chase_player.position.x, 0.0, SCREEN_W - _chase_player.size.x)
	_chase_player.position.y = clampf(_chase_player.position.y, 0.0, SCREEN_H - _chase_player.size.y)

	var pcx := _chase_player.position.x + _chase_player.size.x * 0.5
	var pcy := _chase_player.position.y + _chase_player.size.y * 0.5
	var bcx := _chase_bird.position.x + _chase_bird.size.x * 0.5
	var bcy := _chase_bird.position.y + _chase_bird.size.y * 0.5
	var dist := Vector2(pcx - bcx, pcy - bcy).length()
	if dist < 220.0:
		var bdx := bcx - pcx
		var bdy := bcy - pcy
		if absf(bdx) < 1.0 and absf(bdy) < 1.0:
			bdx = float([-1, 1].pick_random())
			bdy = float([-1, 1].pick_random())
		var norm := maxf(0.001, sqrt(bdx * bdx + bdy * bdy))
		_chase_bdx = bdx / norm * _chase_bspeed * 1.2 + randf_range(-0.3, 0.3)
		_chase_bdy = bdy / norm * _chase_bspeed * 1.2 + randf_range(-0.3, 0.3)
		_chase_change = maxi(10, _chase_change - 1)
	else:
		_chase_change -= 1
		if _chase_change <= 0:
			_chase_bdx = randf_range(-1.0, 1.0) * _chase_bspeed
			_chase_bdy = randf_range(-0.8, 0.8) * _chase_bspeed
			_chase_change = randi_range(90, 240)
	_chase_bird.position.x += round(_chase_bdx)
	_chase_bird.position.y += round(_chase_bdy)
	if _chase_bird.position.x < 10.0:
		_chase_bird.position.x = 10.0
		_chase_bdx = absf(_chase_bdx)
	if _chase_bird.end.x > SCREEN_W - 10.0:
		_chase_bird.position.x = SCREEN_W - 10.0 - _chase_bird.size.x
		_chase_bdx = -absf(_chase_bdx)
	if _chase_bird.position.y < 10.0:
		_chase_bird.position.y = 10.0
		_chase_bdy = absf(_chase_bdy)
	if _chase_bird.end.y > SCREEN_H - 10.0:
		_chase_bird.position.y = SCREEN_H - 10.0 - _chase_bird.size.y
		_chase_bdy = -absf(_chase_bdy)

	if _chase_player.intersects(_chase_bird):
		game_over = true
		win = true
		score = 1
		_report()
		return
	if float(frame) / 60.0 >= _time_limit:
		game_over = true
		win = false
		_report()


# ---------- memory ----------

func _update_memory() -> void:
	if _phase == "show":
		_phase_timer += 1
		if _phase_timer >= _show_duration:
			_phase = "input"
			_phase_timer = 0


func _judge_memory() -> void:
	if _typed == _number:
		_round += 1
		score += 1
		_last_result = "right"
		_digits += 1
		if _round >= _target_rounds:
			game_over = true
			win = true
			_report()
			return
	else:
		_lives -= 1
		_last_result = "wrong"
		if _lives <= 0:
			game_over = true
			win = false
			_report()
			return
	_number = _rand_number(_digits)
	_typed = ""
	_phase = "show"
	_phase_timer = 0


# ---------- quiz ----------

func _update_quiz() -> void:
	if _fb_timer > 0:
		_fb_timer -= 1
		if _fb_timer <= 0 and _answered:
			# 答完最后一题也要推进，_next_question 会在越界时结算。
			_next_question()


func _submit_quiz(idx: int) -> void:
	if _answered or _q_index >= _quiz.size():
		return
	var q: Dictionary = _quiz[_q_index]
	var ok: bool = idx == int(q.get("c", 0))
	_answered = true
	_selected = idx
	_feedback = idx
	_fb_timer = 80
	if ok:
		_right += 1
		score += 1


func _next_question() -> void:
	_q_index += 1
	_selected = -1
	_answered = false
	_feedback = -1
	_fb_timer = 0
	if _q_index >= _quiz.size():
		game_over = true
		win = _right >= target_score
		_report()


# ---------- battle ----------

func _attack() -> void:
	if _attack_timer > 0 or game_over:
		return
	_attack_timer = _attack_cd
	_enemy_hp = maxf(0.0, _enemy_hp - _attack_damage)
	_slashes.append([_enemy.position.x + _enemy.size.x * 0.5, _enemy.position.y + _enemy.size.y * 0.5, 14])
	if _enemy_hp <= 0.0:
		game_over = true
		win = true
		score = int(_enemy_max_hp)
		_report()


func _update_battle() -> void:
	var dir := Vector2.ZERO
	if Input.is_key_pressed(KEY_LEFT) or Input.is_key_pressed(KEY_A):
		dir.x -= 1.0
	if Input.is_key_pressed(KEY_RIGHT) or Input.is_key_pressed(KEY_D):
		dir.x += 1.0
	if Input.is_key_pressed(KEY_UP) or Input.is_key_pressed(KEY_W):
		dir.y -= 1.0
	if Input.is_key_pressed(KEY_DOWN) or Input.is_key_pressed(KEY_S):
		dir.y += 1.0
	_battle_player.position += dir * _battle_speed
	_battle_player.position.x = clampf(_battle_player.position.x, 28.0, SCREEN_W - 28.0 - _battle_player.size.x)
	_battle_player.position.y = clampf(_battle_player.position.y, 118.0, SCREEN_H - 42.0 - _battle_player.size.y)

	_attack_timer = maxi(0, _attack_timer - 1)
	_invincible = maxi(0, _invincible - 1)
	var kept_slashes: Array = []
	for s in _slashes:
		var arr: Array = s
		arr[2] = int(arr[2]) - 1
		if int(arr[2]) > 0:
			kept_slashes.append(arr)
	_slashes = kept_slashes

	_enemy_timer += 1
	_battle_phase = 2 if _enemy_hp <= _enemy_max_hp * 0.55 else 1
	var interval := 23 if _battle_phase == 2 else 38
	if _enemy_timer % interval == 0:
		var origin := _enemy.position + _enemy.size * 0.5
		var target := (_battle_player.position + _battle_player.size * 0.5) - origin
		if target.length_squared() == 0.0:
			target = Vector2(0, 1)
		target = target.normalized()
		var angles: Array = [-0.22, 0.0, 0.22] if _battle_phase == 2 else [0.0]
		var spd := 5.0 if _battle_phase == 2 else 4.2
		for ang in angles:
			_shots.append({"pos": origin, "vel": target.rotated(float(ang)) * spd, "r": 9.0})

	var kept_shots: Array = []
	for shot in _shots:
		var d: Dictionary = shot
		var p: Vector2 = d["pos"]
		p += d["vel"]
		d["pos"] = p
		var r := float(d["r"])
		var rect := Rect2(p - Vector2(r, r), Vector2(r * 2.0, r * 2.0))
		# 屏幕外清理
		if p.x < -60.0 or p.x > SCREEN_W + 60.0 or p.y < -60.0 or p.y > SCREEN_H + 60.0:
			continue
		if rect.intersects(_battle_player):
			if _invincible == 0:
				_battle_hp = maxf(0.0, _battle_hp - 9.0)
				_invincible = 42
				if _battle_hp <= 0.0:
					game_over = true
					win = false
					_report()
					return
			continue
		kept_shots.append(d)
	_shots = kept_shots


# ---------- 输入 ----------

func _input(event: InputEvent) -> void:
	if kind == "":
		return
	if _canvas == null:
		return
	if event is InputEventMouseMotion:
		_mouse = event.position
		return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed and kind == "battle" and not game_over:
			_attack()
		return
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var key: int = event.keycode
	if key == KEY_ESCAPE:
		if game_over:
			_close()
		else:
			game_over = true
			win = false
			_report()
		get_viewport().set_input_as_handled()
		return
	if game_over:
		if key == KEY_SPACE or key == KEY_ENTER or key == KEY_KP_ENTER:
			_close()
			get_viewport().set_input_as_handled()
		return
	match kind:
		"bird":
			if key == KEY_SPACE or key == KEY_UP or key == KEY_W or key == KEY_J:
				_bird_vy = _flap
				get_viewport().set_input_as_handled()
		"memory":
			if _phase != "input":
				return
			if key == KEY_BACKSPACE:
				_typed = _typed.substr(0, maxi(0, _typed.length() - 1))
			elif key >= KEY_0 and key <= KEY_9:
				if _typed.length() < _digits:
					_typed += str(key - KEY_0)
			elif key >= KEY_KP_0 and key <= KEY_KP_9:
				if _typed.length() < _digits:
					_typed += str(key - KEY_KP_0)
			elif key == KEY_ENTER or key == KEY_KP_ENTER:
				if _typed.length() == _digits:
					_judge_memory()
			get_viewport().set_input_as_handled()
		"quiz":
			if _answered:
				if key == KEY_SPACE or key == KEY_ENTER or key == KEY_KP_ENTER:
					if _q_index >= _quiz.size() - 1:
						_next_question()
				return
			var idx := -1
			if key >= KEY_1 and key <= KEY_4:
				idx = key - KEY_1
			elif key >= KEY_KP_1 and key <= KEY_KP_4:
				idx = key - KEY_KP_1
			elif key == KEY_A:
				idx = 0
			elif key == KEY_B:
				idx = 1
			elif key == KEY_C:
				idx = 2
			elif key == KEY_D:
				idx = 3
			if idx >= 0 and _q_index < _quiz.size():
				var opts: Array = _quiz[_q_index].get("a", [])
				if idx < opts.size():
					_submit_quiz(idx)
					get_viewport().set_input_as_handled()


# ---------- 绘制 ----------

func _on_canvas_draw() -> void:
	if kind == "":
		return
	_draw_background()
	match kind:
		"catch":
			_draw_catch()
		"dodge":
			_draw_dodge()
		"bird":
			_draw_bird()
		"chase":
			_draw_chase()
		"memory":
			_draw_memory()
		"quiz":
			_draw_quiz()
		"battle":
			_draw_battle()
	_draw_hud()
	if game_over:
		_draw_result()


func _draw_background() -> void:
	var steps := 24
	var band := SCREEN_H / float(steps)
	for i in range(steps):
		var t := float(i) / float(maxi(1, steps - 1))
		var col := C_BG_TOP.lerp(C_BG_BOTTOM, t)
		_canvas.draw_rect(Rect2(0.0, float(i) * band, SCREEN_W, band + 1.0), col)
	for i in range(1, 8):
		var y := SCREEN_H * float(i) / 8.0
		_canvas.draw_line(Vector2(0, y), Vector2(SCREEN_W, y), Color(1, 1, 1, 0.03), 1.0)


func _text(pos: Vector2, content: String, size: int, color: Color) -> void:
	_canvas.draw_string(_font, pos, content, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _text_center(center_x: float, y: float, content: String, size: int, color: Color) -> void:
	var w := _font.get_string_size(content, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	_canvas.draw_string(_font, Vector2(center_x - w * 0.5, y), content, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _panel(rect: Rect2, fill: Color, border: Color, width: float = 2.0) -> void:
	_canvas.draw_rect(rect, fill)
	_canvas.draw_rect(rect, border, false, width)


func _draw_hud() -> void:
	_panel(Rect2(20.0, 16.0, 430.0, 62.0), Color(C_PANEL, 0.72), Color(C_BORDER, 0.55), 1.5)
	_text(Vector2(36.0, 44.0), "小游戏 · " + title, 22, C_GOLD)
	_text(Vector2(36.0, 68.0), subtitle, 15, C_DIM)
	var progress := ""
	match kind:
		"catch", "dodge", "bird":
			progress = "%d / %d" % [score, target_score]
		"chase":
			progress = "%.1f s / %.0f" % [_time_limit - float(frame) / 60.0, _time_limit]
		"memory":
			progress = "第 %d / %d 轮 · 生命 %d · %d 位" % [_round + 1, _target_rounds, _lives, _digits]
		"quiz":
			progress = "第 %d / %d 题 · 答对 %d / %d" % [mini(_q_index + 1, _quiz.size()), _quiz.size(), _right, target_score]
		"battle":
			progress = "魔像 %d / %d · 我方 %d / %d" % [int(_enemy_hp), int(_enemy_max_hp), int(_battle_hp), int(_battle_max_hp)]
	_text(Vector2(SCREEN_W - 40.0 - _font.get_string_size(progress, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x, 46.0), progress, 20, C_TEXT)
	_text_center(SCREEN_W * 0.5, SCREEN_H - 18.0, "ESC 立即退出 · 结算后 空格/回车 返回地图", 15, Color(C_DIM, 0.85))


func _draw_catch() -> void:
	_panel(_paddle, Color(C_MINT, 0.85), Color(C_MINT.lightened(0.3), 0.9), 2.0)
	for item in _items:
		var p: Vector2 = item
		var c := p + Vector2(_item_size, _item_size) * 0.5
		_draw_star(c, _item_size * 0.55, C_GOLD)


func _draw_dodge() -> void:
	_panel(_paddle, Color(C_BLUE, 0.85), Color(C_BLUE.lightened(0.3), 0.9), 2.0)
	for item in _items:
		var p: Vector2 = item
		var c := p + Vector2(_item_size, _item_size) * 0.5
		_canvas.draw_circle(c, _item_size * 0.45, Color(C_RED, 0.85))
		_canvas.draw_arc(c, _item_size * 0.45, 0.0, TAU, 24, Color(C_RED.lightened(0.35), 0.9), 2.0)


func _draw_star(c: Vector2, r: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for i in range(10):
		var ang := -PI * 0.5 + TAU * float(i) / 10.0
		var rad := r if i % 2 == 0 else r * 0.45
		pts.append(c + Vector2(cos(ang), sin(ang)) * rad)
	_canvas.draw_colored_polygon(pts, color)


func _draw_bird() -> void:
	var ground_y := SCREEN_H - 40.0
	_canvas.draw_rect(Rect2(0.0, ground_y, SCREEN_W, 40.0), Color("#3a3040"))
	for pipe in _pipes:
		var pp: Dictionary = pipe
		var x := float(pp["x"])
		var gap_top: float = float(pp["gap_top"])
		_panel(Rect2(x, 0.0, _pipe_w, gap_top), Color("#2f5f52"), Color("#66c2a4"), 2.0)
		_panel(Rect2(x, gap_top + _pipe_gap, _pipe_w, ground_y - (gap_top + _pipe_gap)), Color("#2f5f52"), Color("#66c2a4"), 2.0)
		_text(Vector2(x + 16.0, gap_top * 0.5), "星", 26, Color(1, 1, 1, 0.18))
	_canvas.draw_rect(_bird, Color("#f7f3e8"))
	_canvas.draw_rect(_bird, Color("#4a4256"), false, 2.0)
	var eye := Vector2(_bird.end.x - 9.0, _bird.position.y + 9.0)
	_canvas.draw_circle(eye, 2.6, Color("#201c26"))


func _draw_chase() -> void:
	_panel(_chase_player, Color(C_BLUE, 0.8), Color(C_BLUE.lightened(0.35), 0.95), 2.0)
	_canvas.draw_rect(_chase_bird, Color("#f7f3e8"))
	_canvas.draw_rect(_chase_bird, Color("#4a4256"), false, 2.0)
	var d := Vector2(_chase_player.position + _chase_player.size * 0.5 - _chase_bird.position - _chase_bird.size * 0.5).length()
	if d < 220.0:
		_canvas.draw_arc(_chase_bird.position + _chase_bird.size * 0.5, 30.0, 0.0, TAU, 32, Color(C_GOLD, 0.5), 2.0)


func _draw_memory() -> void:
	var box := Rect2(SCREEN_W * 0.5 - 300.0, 190.0, 600.0, 220.0)
	_panel(box, Color(C_PANEL, 0.85), Color(C_BORDER, 0.65), 2.0)
	if _phase == "show":
		_text_center(SCREEN_W * 0.5, 300.0, _number, 96, C_GOLD)
		var left := 1.0 - float(_phase_timer) / float(maxi(1, _show_duration))
		_canvas.draw_rect(Rect2(box.position.x + 30.0, box.end.y - 34.0, (box.size.x - 60.0) * clampf(left, 0.0, 1.0), 8.0), Color(C_MINT, 0.9))
	else:
		var shown := _typed
		while shown.length() < _digits:
			shown += "_"
		_text_center(SCREEN_W * 0.5, 300.0, shown, 84, C_TEXT)
	var msg := ""
	var col := C_DIM
	if _last_result == "right":
		msg = "正确！进入下一轮"
		col = C_MINT
	elif _last_result == "wrong":
		msg = "错误 · 剩余生命 %d" % _lives
		col = C_RED
	elif _phase == "input":
		msg = "键入数字 · 回车提交 · 退格删除"
	if msg != "":
		_text_center(SCREEN_W * 0.5, 440.0, msg, 22, col)
	_text_center(SCREEN_W * 0.5, 520.0, "目标 %d 轮 · 当前位数 %d" % [_target_rounds, _digits], 18, C_DIM)


func _draw_quiz() -> void:
	if _q_index >= _quiz.size():
		return
	var q: Dictionary = _quiz[_q_index]
	var box := Rect2(150.0, 140.0, SCREEN_W - 300.0, 420.0)
	_panel(box, Color(C_PANEL, 0.86), Color(C_BORDER, 0.65), 2.0)
	_text(Vector2(box.position.x + 32.0, box.position.y + 54.0), "Q%d. %s" % [_q_index + 1, str(q.get("q", ""))], 26, C_TEXT)
	var opts: Array = q.get("a", [])
	var correct := int(q.get("c", 0))
	for i in range(opts.size()):
		var r := Rect2(box.position.x + 32.0, box.position.y + 90.0 + float(i) * 72.0, box.size.x - 64.0, 58.0)
		var fill := Color(0.18, 0.16, 0.23, 0.92)
		var border := Color(C_BORDER, 0.45)
		if _answered:
			if i == correct:
				fill = Color(0.16, 0.42, 0.34, 0.95)
				border = C_MINT
			elif i == _selected:
				fill = Color(0.45, 0.18, 0.20, 0.95)
				border = C_RED
		_panel(r, fill, border, 2.0)
		_text(Vector2(r.position.x + 20.0, r.position.y + 38.0), "%d. %s" % [i + 1, str(opts[i])], 22, C_TEXT)
	if _answered and _fb_timer <= 0 and _q_index >= _quiz.size() - 1:
		_text_center(SCREEN_W * 0.5, box.end.y - 22.0, "按 空格 查看结算", 20, C_GOLD)


func _draw_battle() -> void:
	_panel(_enemy, Color("#3b2540"), Color("#a86fb8"), 3.0)
	_text_center(_enemy.position.x + _enemy.size.x * 0.5, _enemy.position.y + 60.0, "深渊魔像", 24, Color("#e6c8f0"))
	for s in _slashes:
		var arr: Array = s
		var ttl := float(arr[2]) / 14.0
		_canvas.draw_arc(Vector2(float(arr[0]), float(arr[1])), 42.0, 0.0, TAU, 40, Color(1.0, 0.95, 0.7, 0.75 * ttl), 3.0 + 2.0 * ttl)
	for shot in _shots:
		var d: Dictionary = shot
		var p: Vector2 = d["pos"]
		_canvas.draw_circle(p, float(d["r"]), Color(C_PINK, 0.9))
		_canvas.draw_circle(p, float(d["r"]) * 0.45, Color(1, 1, 1, 0.85))
	var flick := _invincible > 0 and frame % 8 < 4
	var pc := Color(C_BLUE, 0.95) if not flick else Color(C_BLUE, 0.35)
	_panel(_battle_player, pc, Color(C_BLUE.lightened(0.4), 0.9), 2.0)
	# 敌方血条
	_panel(Rect2(28.0, 96.0, 400.0, 14.0), Color(0.1, 0.09, 0.13, 0.9), Color(C_BORDER, 0.6), 1.0)
	var efill := clampf(_enemy_hp / maxf(1.0, _enemy_max_hp), 0.0, 1.0)
	_canvas.draw_rect(Rect2(30.0, 98.0, 396.0 * efill, 10.0), C_PINK if _battle_phase == 2 else Color("#c98fd0"))
	_text(Vector2(438.0, 110.0), "魔像 %d" % int(_enemy_hp), 16, C_DIM)
	# 我方血条
	_panel(Rect2(28.0, SCREEN_H - 76.0, 270.0, 14.0), Color(0.1, 0.09, 0.13, 0.9), Color(C_BORDER, 0.6), 1.0)
	var hfill := clampf(_battle_hp / maxf(1.0, _battle_max_hp), 0.0, 1.0)
	_canvas.draw_rect(Rect2(30.0, SCREEN_H - 74.0, 266.0 * hfill, 10.0), C_MINT if hfill > 0.35 else C_RED)
	_text(Vector2(308.0, SCREEN_H - 62.0), "%d / %d" % [int(_battle_hp), int(_battle_max_hp)], 16, C_DIM)
	if _battle_phase == 2:
		_text_center(SCREEN_W * 0.5, 132.0, "第二阶段 · 扇形弹幕", 20, C_RED)
	if _attack_timer > 0:
		_text(Vector2(28.0, SCREEN_H - 90.0), "冷却 %d" % _attack_timer, 16, C_DIM)


func _draw_result() -> void:
	var box := Rect2(SCREEN_W * 0.5 - 260.0, SCREEN_H * 0.5 - 150.0, 520.0, 300.0)
	_canvas.draw_rect(Rect2(0.0, 0.0, SCREEN_W, SCREEN_H), Color(0.05, 0.04, 0.07, 0.55))
	_panel(box, Color(C_PANEL, 0.96), C_GOLD if win else C_RED, 3.0)
	var head := "成功" if win else "失败"
	_text_center(SCREEN_W * 0.5, box.position.y + 74.0, head, 52, C_GOLD if win else C_RED)
	_text_center(SCREEN_W * 0.5, box.position.y + 122.0, title, 24, C_TEXT)
	var line := ""
	match kind:
		"battle":
			line = "造成伤害 %d · 剩余生命 %d" % [int(_enemy_max_hp - _enemy_hp), int(_battle_hp)]
		"memory":
			line = "通过 %d 轮 · 剩余生命 %d" % [_round, _lives]
		"quiz":
			line = "答对 %d / %d" % [_right, _quiz.size()]
		_:
			line = "得分 %d / %d" % [score, target_score]
	_text_center(SCREEN_W * 0.5, box.position.y + 168.0, line, 22, C_DIM)
	_text_center(SCREEN_W * 0.5, box.position.y + 226.0, "空格 / 回车 返回地图", 20, C_TEXT)
	_text_center(SCREEN_W * 0.5, box.position.y + 258.0, "ESC 关闭", 16, C_DIM)
