extends SceneTree
## 集成自检：加载主场景 -> 逐个 start_minigame -> 推进 -> 关闭，验证接入链路。
## 用法：Godot --headless --path Xingyuan --script res://tools/integration_smoke.gd

const IDS := ["catch", "dodge", "bird", "chase", "memory", "quiz", "battle"]
const MAX_FRAMES := 600


func _initialize() -> void:
	run.call_deferred()


func _settle(tree: SceneTree, n: int) -> void:
	for i in range(n):
		await tree.process_frame


func run() -> void:
	var packed: PackedScene = load("res://scenes/campus/CampusScene.tscn")
	if packed == null:
		print("[IT] RESULT: FAIL load scene")
		quit(1)
		return
	var scene: Node = packed.instantiate()
	root.add_child(scene)
	await _settle(self, 3)
	if not scene.has_method("start_minigame"):
		print("[IT] RESULT: FAIL 缺少 start_minigame")
		quit(1)
		return
	var all_ok := true
	for id in IDS:
		var mounted_ok := false
		var closed_ok := false
		var settled := false
		scene.call("start_minigame", id)
		await _settle(self, 2)
		var node: Variant = scene.get("_minigame")
		var active := bool(scene.get("_minigame_active"))
		mounted_ok = node != null and active
		if mounted_ok:
			var mg: Node = node
			for i in range(MAX_FRAMES):
				if bool(mg.get("game_over")):
					break
				mg.call("_physics_process", 1.0 / 60.0)
			settled = bool(mg.get("game_over"))
			mg.call("_close")
			await _settle(self, 2)
			closed_ok = scene.get("_minigame") == null and not bool(scene.get("_minigame_active"))
		var ok := mounted_ok and closed_ok
		all_ok = all_ok and ok
		print("[IT] %-7s 挂载=%s 关闭=%s 结算=%s" % [id, str(mounted_ok), str(closed_ok), str(settled)])
	print("[IT] RESULT: ", "PASS" if all_ok else "FAIL")
	quit(0 if all_ok else 1)
