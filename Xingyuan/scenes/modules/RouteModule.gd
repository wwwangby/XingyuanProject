@tool
extends Node
## 线路玩法模块基类：current_route 指向谁，谁被 activate()，其余休眠。
## 不用 class_name；派生模块用 preload("res://scenes/modules/RouteModule.gd") 挂载。

@export var route_id: String = ""

var active := false

func activate() -> void:
	if active:
		return
	active = true
	on_enter()

func deactivate() -> void:
	if not active:
		return
	on_exit()
	active = false

func on_enter() -> void:
	pass
func on_scene(_scene_id: String) -> void:
	pass
func on_day_end() -> void:
	pass
func on_exit() -> void:
	pass
