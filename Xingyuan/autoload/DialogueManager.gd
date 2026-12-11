extends Node
## 对话播报器：只按 data/dialogues/*.json 推进台词与结算 on_end 效果，零剧情硬编码。

signal dialogue_started(dialogue_id, lines)
signal line_advanced(index, line)
signal dialogue_finished(dialogue_id)

const EFFECT_HANDLERS := {
	"add_affection": "_fx_add_affection", "add_trust": "_fx_add_trust",
	"add_stat": "_fx_add_stat", "add_iq": "_fx_add_iq", "set_flag": "_fx_set_flag",
	"add_status": "_fx_add_status", "remove_status": "_fx_remove_status",
	"add_item": "_fx_add_item", "lock_route": "_fx_lock_route",
	"set_chapter": "_fx_set_chapter"
}

var current_id := ""
var _lines: Array = []
var _index := -1

func is_playing() -> bool:
	return _index >= 0

func play(dialogue_id: String) -> bool:
	var all_dialogues: Dictionary = _dget(GameState.data, "dialogues", {})
	var data: Variant = _dget(all_dialogues, dialogue_id, {})
	if not (data is Dictionary) or data.is_empty():
		push_warning("DialogueManager: 找不到对话 " + dialogue_id)
		return false
	current_id = dialogue_id
	_lines = _dget(data, "lines", []).duplicate()
	_index = 0
	dialogue_started.emit(current_id, _lines)
	if _lines.is_empty():
		_finish()
	else:
		line_advanced.emit(0, _lines[0])
	return true

func advance() -> void:
	if _index < 0:
		return
	_index += 1
	if _index >= _lines.size():
		_finish()
	else:
		line_advanced.emit(_index, _lines[_index])

func _finish() -> void:
	var finished_id := current_id
	current_id = ""
	_index = -1
	_lines = []
	_apply_on_end(finished_id)
	dialogue_finished.emit(finished_id)

func _apply_on_end(dialogue_id: String) -> void:
	var all_dialogues: Dictionary = _dget(GameState.data, "dialogues", {})
	var data: Variant = _dget(all_dialogues, dialogue_id, {})
	if not (data is Dictionary):
		return
	for effect in _dget(data, "on_end", []):
		if not (effect is Dictionary):
			continue
		var effect_type := str(_dget(effect, "type", ""))
		if not EFFECT_HANDLERS.has(effect_type):
			push_warning("DialogueManager: 未知效果类型 " + effect_type)
			continue
		var method_name := str(EFFECT_HANDLERS[effect_type])
		if has_method(method_name):
			call(method_name, effect)

func _fx_add_affection(effect: Dictionary) -> void:
	GameState.add_affection(str(_dget(effect, "char", "")), float(_dget(effect, "value", 0.0)))
func _fx_add_trust(effect: Dictionary) -> void:
	GameState.add_trust(str(_dget(effect, "char", "")), float(_dget(effect, "value", 0.0)))
func _fx_add_stat(effect: Dictionary) -> void:
	GameState.add_stat(str(_dget(effect, "stat", "")), float(_dget(effect, "value", 0.0)))
func _fx_add_iq(effect: Dictionary) -> void:
	GameState.add_iq(str(_dget(effect, "source", "academic")), float(_dget(effect, "value", 0.0)))
func _fx_set_flag(effect: Dictionary) -> void:
	GameState.set_flag(str(_dget(effect, "flag", "")), _dget(effect, "value", true))
func _fx_add_status(effect: Dictionary) -> void:
	StatusEffectManager.apply(str(_dget(effect, "status", "")))
func _fx_remove_status(effect: Dictionary) -> void:
	StatusEffectManager.remove(str(_dget(effect, "status", "")))
func _fx_add_item(effect: Dictionary) -> void:
	GameState.add_item(str(_dget(effect, "item", "")), int(_dget(effect, "value", 1)))
func _fx_lock_route(effect: Dictionary) -> void:
	GameState.lock_route(str(_dget(effect, "route", "")))
func _fx_set_chapter(effect: Dictionary) -> void:
	GameState.set_chapter(int(_dget(effect, "value", 1)))

func _dget(dict: Variant, key: Variant, fallback: Variant = null) -> Variant:
	if dict is Dictionary and dict.has(key):
		return dict[key]
	return fallback