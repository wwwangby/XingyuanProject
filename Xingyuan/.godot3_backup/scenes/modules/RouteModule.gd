extends Node
## 线路玩法模块基类：current_route 指向谁，谁就被 activate()，其余休眠（第 6 节）。
## 不用 class_name；派生模块用 preload("res://scenes/modules/RouteModule.gd") 挂载。
## 具体玩法（战斗 / 医院 / 黑客 / 药田 / 商店 / 动员）由各线子类实现。

export var route_id = ""

var active = false

func activate():
	if active:
		return
	active = true
	on_enter()

func deactivate():
	if not active:
		return
	on_exit()
	active = false

func on_enter():
	pass

func on_scene(_scene_id):
	pass

func on_day_end():
	pass

func on_exit():
	pass
