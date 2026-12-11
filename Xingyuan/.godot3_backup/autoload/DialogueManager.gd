extends Node
## 对话播报器：只负责按 data/dialogues/*.json 推进台词与结算 on_end 效果。
## 具体台词一律来自 JSON，本文件不出现任何剧情文本。

signal dialogue_started(dialogue_id, lines)
signal line_advanced(index, line)
signal dialogue_finished(dialogue_id)

## on_end 效果分发（新增类型只需在这里加一条）
const EFFECT_HANDLERS = {
	"add_affection": "_fx_add_affection",
	"add_trust": "_fx_add_trust",
	"add_stat": "_fx_add_stat",
	"add_iq": "_fx_add_iq",
	"set_flag": "_fx_set_flag",
	"add_status": "_fx_add_status",
	"remove_status": "_fx_remove_status",
	"add_item": "_fx_add_item",
	"lock_route": "_fx_lock_route",
	"set_chapter": "_fx_set_chapter"
}

var current_id = ""

var _lines = []
var _index = -1

func is_playing():
	return _index >= 0

func play(dialogue_id):
	var all_dialogues = _dget(GameState.data, "dialogues", {})
	var data = _dget(all_dialogues, dialogue_id, {})
	if not (data is Dictionary) or data.empty():
		push_warning("DialogueManager: 找不到对话 " + dialogue_id)
		return false
	current_id = dialogue_id
	_lines = _dget(data, "lines", []).duplicate()
	_index = 0
	emit_signal("dialogue_started", current_id, _lines)
	if _lines.empty():
		_finish()
	else:
		emit_signal("line_advanced", 0, _lines[0])
	return true

func advance():
	if _index < 0:
		return
	_index += 1
	if _index >= _lines.size():
		_finish()
	else:
		emit_signal("line_advanced", _index, _lines[_index])

func _finish():
	var finished_id = current_id
	current_id = ""
	_index = -1
	_lines = []
	_apply_on_end(finished_id)
	emit_signal("dialogue_finished", finished_id)

func _apply_on_end(dialogue_id):
	var all_dialogues = _dget(GameState.data, "dialogues", {})
	var data = _dget(all_dialogues, dialogue_id, {})
	if not (data is Dictionary):
		return
	for effect in _dget(data, "on_end", []):
		if not (effect is Dictionary):
			continue
		var effect_type = str(_dget(effect, "type", ""))
		if not EFFECT_HANDLERS.has(effect_type):
			push_warning("DialogueManager: 未知效果类型 " + effect_type)
			continue
		var method_name = EFFECT_HANDLERS[effect_type]
		if has_method(method_name):
			call(method_name, effect)

# ---------- on_end 效果实现 ----------

func _fx_add_affection(effect):
	GameState.add_affection(str(_dget(effect, "char", "")), float(_dget(effect, "value", 0.0)))

func _fx_add_trust(effect):
	GameState.add_trust(str(_dget(effect, "char", "")), float(_dget(effect, "value", 0.0)))

func _fx_add_stat(effect):
	GameState.add_stat(str(_dget(effect, "stat", "")), float(_dget(effect, "value", 0.0)))

func _fx_add_iq(effect):
	GameState.add_iq(str(_dget(effect, "source", "academic")), float(_dget(effect, "value", 0.0)))

func _fx_set_flag(effect):
	GameState.set_flag(str(_dget(effect, "flag", "")), _dget(effect, "value", true))

func _fx_add_status(effect):
	StatusEffectManager.apply(str(_dget(effect, "status", "")))

func _fx_remove_status(effect):
	StatusEffectManager.remove(str(_dget(effect, "status", "")))

func _fx_add_item(effect):
	GameState.add_item(str(_dget(effect, "item", "")), int(_dget(effect, "value", 1)))

func _fx_lock_route(effect):
	GameState.lock_route(str(_dget(effect, "route", "")))

func _fx_set_chapter(effect):
	GameState.set_chapter(int(_dget(effect, "value", 1)))

func _dget(dict, key, fallback = null):
	if dict is Dictionary and dict.has(key):
		return dict[key]
	return fallback
