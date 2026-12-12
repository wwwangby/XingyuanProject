extends Node
## 数据落盘层（Storage）：统一管存档 / 地图编辑 / 剧情覆盖层的写入目录。
## 背景：部分 Windows 环境（Defender 受控文件夹、组策略、无写权限的 AppData）会让 Godot
## 对 user:// 的写入返回 ERR_FILE_CANT_OPEN(12)，而 res:// 与 exe 同级目录可写。
## 启动时探测一次，优先级：
##   XINGYUAN_DATA_DIR 环境变量 -> user:// -> res://user_data -> <exe目录>/user_data -> user://
## 所有 IO 走绝对路径，避免再受 user:// 映射影响。

const PROBE_NAME := ".write_probe"
const LOCAL_DIR := "user_data"

var base_dir: String = ""
var using_fallback := false
var reason := ""


func _ready() -> void:
	_detect()
	var msg := "[Storage] 数据目录 = " + base_dir
	if using_fallback:
		msg += "（回落：" + reason + "）"
	print(msg)


func _detect() -> void:
	var env_dir := OS.get_environment("XINGYUAN_DATA_DIR")
	if env_dir != "" and _writable(env_dir):
		base_dir = _norm(env_dir)
		using_fallback = true
		reason = "环境变量 XINGYUAN_DATA_DIR"
		return
	var user_dir := _norm(ProjectSettings.globalize_path("user://"))
	if _writable(user_dir):
		base_dir = user_dir
		using_fallback = false
		reason = ""
		return
	var local_dir := _norm(ProjectSettings.globalize_path("res://" + LOCAL_DIR))
	if _writable(local_dir):
		base_dir = local_dir
		using_fallback = true
		reason = "user:// 不可写（error 12），改用项目内 " + LOCAL_DIR
		return
	var exe_dir := _norm(OS.get_executable_path().get_base_dir().path_join(LOCAL_DIR))
	if _writable(exe_dir):
		base_dir = exe_dir
		using_fallback = true
		reason = "user:// 不可写（error 12），改用引擎同级 " + LOCAL_DIR
		return
	base_dir = user_dir
	using_fallback = false
	reason = "所有候选目录均不可写，退回 user://"


func _norm(p: String) -> String:
	var out := p.replace("\\", "/")
	while out.ends_with("/") and out.length() > 3:
		out = out.substr(0, out.length() - 1)
	return out


func _writable(dir_path: String) -> bool:
	if dir_path == "":
		return false
	DirAccess.make_dir_recursive_absolute(dir_path)
	var probe := dir_path.path_join(PROBE_NAME)
	var f := FileAccess.open(probe, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string("1")
	f.close()
	DirAccess.remove_absolute(probe)
	return true


## 把相对路径（save.json / map_edits/campus_main.json）解析成绝对路径。
func path(rel: String) -> String:
	if rel.begins_with("res://") or rel.begins_with("user://") or rel.find(":/") >= 0:
		return rel
	return base_dir.path_join(rel)


func ensure_dir(rel: String) -> bool:
	var abs_path := path(rel)
	DirAccess.make_dir_recursive_absolute(abs_path)
	return DirAccess.dir_exists_absolute(abs_path)


func write_text(rel: String, text: String) -> bool:
	var abs_path := path(rel)
	var parent := abs_path.get_base_dir()
	if parent != "":
		DirAccess.make_dir_recursive_absolute(parent)
	var f := FileAccess.open(abs_path, FileAccess.WRITE)
	if f == null:
		push_error("[Storage] 写入失败 " + abs_path + " err=" + str(FileAccess.get_open_error()))
		return false
	f.store_string(text)
	f.close()
	return true


func read_text(rel: String) -> String:
	var abs_path := path(rel)
	if not FileAccess.file_exists(abs_path):
		return ""
	var f := FileAccess.open(abs_path, FileAccess.READ)
	if f == null:
		return ""
	var text := f.get_as_text()
	f.close()
	return text


func exists(rel: String) -> bool:
	return FileAccess.file_exists(path(rel))


func remove(rel: String) -> bool:
	var abs_path := path(rel)
	if not FileAccess.file_exists(abs_path):
		return false
	return DirAccess.remove_absolute(abs_path) == OK


## 列出目录下文件名（不带路径），ext 为空则全部。
func list_files(rel: String, ext: String = "") -> Array:
	var out: Array = []
	var dir := DirAccess.open(path(rel))
	if dir == null:
		return out
	for file_name in dir.get_files():
		if ext == "" or file_name.ends_with(ext):
			out.append(file_name)
	out.sort()
	return out


## UI 显示用：把绝对路径缩成 user:// 或项目内形式。
func display(rel: String) -> String:
	if using_fallback:
		return base_dir.path_join(rel)
	return "user://" + rel


## 首次运行迁移：老版本写在 user:// 的存档/覆盖层搬到新目录。
func migrate(old_rel: String) -> bool:
	var old_abs := _norm(ProjectSettings.globalize_path("user://")) + "/" + old_rel
	var new_abs := path(old_rel)
	if old_abs == new_abs:
		return false
	if not FileAccess.file_exists(old_abs) or FileAccess.file_exists(new_abs):
		return false
	var f := FileAccess.open(old_abs, FileAccess.READ)
	if f == null:
		return false
	var text := f.get_as_text()
	f.close()
	return write_text(old_rel, text)
