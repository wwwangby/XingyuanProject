extends Node
## 剧情运行时：加载 data/game 的 registry/chapters/dialogues/map_config，
## 按节点图推进章节与对话，处理 options/effects/actions，并把场景切换请求发给场景层。

signal chapter_started(chapter_id: String, title: String)
signal node_entered(node_id: String, node: Dictionary)
signal options_presented(options: Array)
signal chapter_finished(chapter_id: String)
signal action_scene_requested(scene_name: String, payload: Dictionary)
signal data_reloaded()

const GAME_ROOT := "res://data/game"
const EDIT_DIR := "user://story_edits"

var registry: Dictionary = {}
var chapters: Dictionary = {}
var game_dialogues: Dictionary = {}
var map_config: Dictionary = {}
var overlays: Dictionary = {}   # graph_id -> kind（被覆盖层改过的图）

var current_id: String = ""
var current_graph: Dictionary = {}
var current_node_id: String = ""
var current_options: Array = []
var is_chapter: bool = false

func _ready() -> void:
	load_game_data()

func load_game_data() -> void:
	registry = _load_json("registry.json")
	chapters = {}
	game_dialogues = {}
	map_config = _load_json("map_config.json")
	for entry in _dget(registry, "chapters", []):
		if not (entry is Dictionary):
			continue
		var file_name := str(_dget(entry, "file", ""))
		if file_name == "":
			continue
		var doc := _load_json(file_name if file_name.begins_with("chapters/") else ("chapters/" + file_name))
		if not doc.is_empty():
			chapters[str(_dget(entry, "id", file_name))] = doc
	var dir := DirAccess.open(GAME_ROOT + "/dialogues")
	if dir != null:
		for file_name in dir.get_files():
			if not file_name.ends_with(".json"):
				continue
			var doc := _load_json("dialogues/" + file_name)
			if doc.is_empty():
				continue
			game_dialogues[file_name.substr(0, file_name.length() - 5)] = doc
	_apply_story_overlays()
	data_reloaded.emit()

func _apply_story_overlays() -> void:
	overlays = {}
	var dir := DirAccess.open(EDIT_DIR)
	if dir == null:
		return
	for file_name in dir.get_files():
		if not file_name.ends_with(".json"):
			continue
		var file := FileAccess.open(EDIT_DIR + "/" + file_name, FileAccess.READ)
		if file == null:
			continue
		var parsed: Variant = JSON.parse_string(file.get_as_text())
		file.close()
		if not (parsed is Dictionary):
			continue
		var kind := str(parsed.get("kind", "chapter"))
		var gid := str(parsed.get("id", file_name.substr(0, file_name.length() - 5)))
		var doc: Variant = parsed.get("doc", null)
		if not (doc is Dictionary) or (doc as Dictionary).is_empty():
			continue
		if kind == "dialogue":
			game_dialogues[gid] = doc
		else:
			chapters[gid] = doc
		overlays[gid] = kind
	if overlays.size() > 0:
		print("[StoryManager] 已套用 %d 个剧情覆盖层" % overlays.size())

func has_overlay(graph_id: String) -> bool:
	return overlays.has(graph_id)

func get_overlay_count() -> int:
	return overlays.size()

func drop_overlay(graph_id: String) -> bool:
	var path := EDIT_DIR + "/" + graph_id + ".json"
	if not FileAccess.file_exists(path):
		return false
	var abs_path := ProjectSettings.globalize_path(EDIT_DIR + "/" + graph_id + ".json")
	DirAccess.remove_absolute(abs_path)
	load_game_data()
	return true

func get_chapter_ids() -> Array:
	return chapters.keys()

func get_dialogue_ids() -> Array:
	return game_dialogues.keys()

func get_map_ids() -> Array:
	var result: Array = []
	for entry in _dget(registry, "maps", []):
		if entry is Dictionary:
			result.append(str(_dget(entry, "id", "")))
	return result

func get_minigame_ids() -> Array:
	var result: Array = []
	for entry in _dget(registry, "minigames", []):
		if entry is Dictionary:
			result.append(str(_dget(entry, "id", "")))
	return result

func play_chapter(chapter_id: String) -> bool:
	var doc: Dictionary = _dget(chapters, chapter_id, {})
	if doc.is_empty():
		push_warning("StoryManager: 找不到章节 " + chapter_id)
		return false
	current_id = chapter_id
	current_graph = _dget(doc, "nodes", {})
	current_node_id = str(_dget(doc, "start_node", ""))
	current_options = []
	is_chapter = true
	chapter_started.emit(chapter_id, str(_dget(doc, "title", chapter_id)))
	_enter_node()
	return true

func play_graph(graph_id: String) -> bool:
	if chapters.has(graph_id):
		return play_chapter(graph_id)
	var doc: Dictionary = _dget(game_dialogues, graph_id, {})
	if doc.is_empty():
		push_warning("StoryManager: 找不到节点图 " + graph_id)
		return false
	current_id = graph_id
	current_graph = _dget(doc, "nodes", {})
	current_node_id = str(_dget(doc, "start_node", ""))
	current_options = []
	is_chapter = false
	chapter_started.emit(graph_id, graph_id)
	_enter_node()
	return true

func advance() -> void:
	if current_graph.is_empty() or current_node_id == "":
		return
	if not current_options.is_empty():
		return
	var node: Dictionary = _dget(current_graph, current_node_id, {})
	var next_id: Variant = _dget(node, "next", null)
	if next_id == null or str(next_id) == "":
		_finish()
		return
	current_node_id = str(next_id)
	_enter_node()

func choose_option(index: int) -> void:
	if index < 0 or index >= current_options.size():
		return
	var option: Dictionary = current_options[index]
	_apply_effects(_dget(option, "effects", []) as Array)
	var next_id := str(_dget(option, "next", ""))
	current_options = []
	if next_id == "":
		_finish()
		return
	current_node_id = next_id
	_enter_node()

func _enter_node() -> void:
	var node: Dictionary = _dget(current_graph, current_node_id, {})
	if node.is_empty():
		push_warning("StoryManager: 找不到节点 " + current_node_id)
		_finish()
		return
	_apply_effects(_dget(node, "on_enter", []) as Array)
	var opts: Variant = _dget(node, "options", [])
	current_options = opts.duplicate() if opts is Array else []
	node_entered.emit(current_node_id, node)
	if not current_options.is_empty():
		options_presented.emit(current_options)

func _finish() -> void:
	var finished_id := current_id
	var doc: Dictionary = chapters.get(finished_id, {}) if is_chapter else {}
	current_graph = {}
	current_node_id = ""
	current_options = []
	current_id = ""
	chapter_finished.emit(finished_id)
	if is_chapter and not doc.is_empty():
		var next_ref := str(_dget(doc, "next", ""))
		if next_ref != "":
			_apply_ref(next_ref)
	is_chapter = false


func set_context(dialogue_id: String, node_id: String) -> void:
	current_id = dialogue_id
	current_node_id = node_id
	var doc: Dictionary = {}
	if chapters.has(dialogue_id):
		doc = chapters[dialogue_id]
		is_chapter = true
	elif game_dialogues.has(dialogue_id):
		doc = game_dialogues[dialogue_id]
		is_chapter = false
	else:
		return
	current_graph = doc.get("nodes", {})
	var node: Dictionary = current_graph.get(node_id, {})
	var opts: Variant = node.get("options", [])
	current_options = opts.duplicate() if opts is Array else []

func _apply_ref(ref: String) -> void:
	var parts := ref.split(":", true, 1)
	if parts.size() < 2:
		return
	var kind := parts[0]
	var target := parts[1]
	match kind:
		"map":
			action_scene_requested.emit("map", {"id": target})
		"chapter":
			action_scene_requested.emit("chapter", {"id": target})
		"minigame":
			action_scene_requested.emit("minigame", {"id": target})
		"classroom":
			action_scene_requested.emit("classroom", {})
		_:
			push_warning("StoryManager: 未知场景引用 " + ref)

func apply_actions(actions: Array) -> void:
	for action in actions:
		if not (action is Dictionary):
			continue
		var kind := str(_dget(action, "type", ""))
		match kind:
			"chapter":
				action_scene_requested.emit("chapter", {"id": _clean_ref(str(_dget(action, "id", "")), "chapter")})
			"map":
				action_scene_requested.emit("map", {"id": _clean_ref(str(_dget(action, "id", "")), "map")})
			"minigame":
				action_scene_requested.emit("minigame", {"id": _clean_ref(str(_dget(action, "id", "")), "minigame")})
			"classroom":
				action_scene_requested.emit("classroom", {})
			"spawn":
				action_scene_requested.emit("spawn", {"value": _dget(action, "value", [0, 0])})
			"stat", "stats_enable", "flag", "mark_triggered", "trigger_active":
				_apply_effects([action])
			_:
				push_warning("StoryManager: 未处理 action " + kind)

func _apply_effects(effects: Array) -> void:
	for effect in effects:
		if not (effect is Dictionary):
			continue
		var kind := str(_dget(effect, "type", ""))
		match kind:
			"stat":
				_apply_stat_action(effect)
			"stats_enable":
				pass
			"flag":
				GameState.set_flag(str(_dget(effect, "key", "")), _dget(effect, "value", true))
			"add_affection":
				GameState.add_affection(str(_dget(effect, "char", "")), float(_dget(effect, "value", 0.0)))
			"add_trust":
				GameState.add_trust(str(_dget(effect, "char", "")), float(_dget(effect, "value", 0.0)))
			"add_stat":
				GameState.add_stat(str(_dget(effect, "stat", "")), float(_dget(effect, "value", 0.0)))
			"add_iq":
				GameState.add_iq(str(_dget(effect, "source", "academic")), float(_dget(effect, "value", 0.0)))
			"add_status":
				StatusEffectManager.apply(str(_dget(effect, "status", "")))
			"remove_status":
				StatusEffectManager.remove(str(_dget(effect, "status", "")))
			"add_item":
				GameState.add_item(str(_dget(effect, "item", "")), int(_dget(effect, "value", 1)))
			"set_flag":
				GameState.set_flag(str(_dget(effect, "flag", "")), _dget(effect, "value", true))
			"mark_triggered":
				GameState.set_flag("triggered:" + str(_dget(effect, "id", "")), true)
			_:
				push_warning("StoryManager: 未处理 effect " + kind)

func _apply_stat_action(effect: Dictionary) -> void:
	var stat := str(_dget(effect, "stat", ""))
	if stat == "":
		return
	var op := str(_dget(effect, "op", "add"))
	var value := float(_dget(effect, "value", 0.0))
	match op:
		"add":
			GameState.add_stat(stat, value)
		"set":
			GameState.add_stat(stat, value - GameState.get_stat(stat))
		"max":
			if GameState.get_stat(stat) < value:
				GameState.add_stat(stat, value - GameState.get_stat(stat))
		"reset", "enable":
			pass
		_:
			GameState.add_stat(stat, value)

func _clean_ref(ref: String, prefix: String) -> String:
	if ref.begins_with(prefix + ":"):
		return ref.substr(prefix.length() + 1)
	return ref

func _load_json(relative_path: String) -> Dictionary:
	var path := GAME_ROOT + "/" + relative_path
	if not FileAccess.file_exists(path):
		push_warning("StoryManager: 缺少 " + path)
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	return parsed if parsed is Dictionary else {}

func _dget(dict: Variant, key: Variant, fallback: Variant = null) -> Variant:
	if dict is Dictionary and dict.has(key):
		return dict[key]
	return fallback
