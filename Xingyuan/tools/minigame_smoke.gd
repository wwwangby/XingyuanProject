extends SceneTree
## 小游戏运行时自检（Godot 4.7）
## 逐个 start，逐帧推进；交互型玩法用脚本模拟玩家操作，验证 7 种玩法都能走到结算。
## 用法：Godot --headless --path Xingyuan --script res://tools/minigame_smoke.gd

const IDS := ["catch", "dodge", "bird", "chase", "memory", "quiz", "battle"]
const MAX_FRAMES := 1200


func _initialize() -> void:
	run.call_deferred()


func _cheat(layer: CanvasLayer, id: String) -> void:
	match id:
		"chase":
			# 把玩家瞬移贴住鸽子，触发相交胜利
			layer._chase_player.position = layer._chase_bird.position
		"memory":
			# 输入相位直接填入正确数字并判定
			if layer._phase == "input" and layer._typed != layer._number:
				layer._typed = layer._number
				layer._judge_memory()
		"quiz":
			# 未作答时点正确答案
			if not layer._answered and layer._q_index < layer._quiz.size():
				var q: Dictionary = layer._quiz[layer._q_index]
				layer._submit_quiz(int(q.get("c", 0)))
		"battle":
			# 连续劈砍
			layer._attack_timer = 0
			layer._attack()
		"bird":
			# 一直拍翅，避免撞地
			if layer._bird.position.y > 300.0:
				layer._bird_vy = layer._flap


func run() -> void:
	await process_frame
	var Layer: GDScript = load("res://scenes/minigame/MinigameLayer.gd")
	if Layer == null:
		print("[MG] RESULT: FAIL load MinigameLayer.gd")
		quit(1)
		return
	var all_ok := true
	for id in IDS:
		var layer: CanvasLayer = Layer.new()
		root.add_child(layer)
		await process_frame
		var reported: Array = []
		layer.finished.connect(func(mg_id, win, score, detail): reported.append([mg_id, win, score, detail]))
		layer.start(id)
		var ok_start: bool = layer.kind == id
		var steps := 0
		for i in range(MAX_FRAMES):
			if layer.game_over:
				break
			_cheat(layer, id)
			layer._physics_process(1.0 / 60.0)
			steps += 1
		var ok_report: bool = reported.size() == 1
		var info := "未结算"
		if ok_report:
			var r: Array = reported[0]
			info = "win=%s score=%d" % [str(r[1]), int(r[2])]
		var ok: bool = ok_start and ok_report
		all_ok = all_ok and ok
		print("[MG] %-7s start=%s report=%s frames=%d %s" % [id, str(ok_start), str(ok_report), steps, info])
		layer.queue_free()
		await process_frame
	print("[MG] RESULT: ", "PASS" if all_ok else "FAIL")
	quit(0 if all_ok else 1)
