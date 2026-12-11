# action_runner.py — 触发器 / 对话副作用的动作执行器
"""
触发器 actions 或对话节点的 on_enter / on_exit / options[*].effects 全部走本模块。

支持的动作类型：
    {"type": "chapter", "id": "chapter:prologue"}
        → 切换到对话章节

    {"type": "map", "id": "map:campus_main"}
        → 切换到地图；可选 {"spawn": [x,y]} 单独 spawn 动作覆盖

    {"type": "minigame", "id": "minigame:catch"}
        → 切换到小游戏

    {"type": "classroom", "id": "map:classroom_main"}
        → 进入教室场景

    {"type": "spawn", "value": [x, y]}
        → 不切场景，只设置玩家当前位置（一般配合 map action 前后使用）

    {"type": "spawn_at", "map": "campus_main", "value": [x, y]}
        → 设置指定地图的存档坐标

    {"type": "return_map"}
        → 回到 parent_map_id；用于建筑出口触发器

    {"type": "score", "id": "score_id", "value": 20}
        → 向 game_state.total_score 加分（防重复）

    {"type": "mark_triggered", "id": "trigger_id"}
        → 把 trigger_id 记入 triggered_ids（对 repeatable:false 的一次性触发器非常有用）

    {"type": "trigger_active", "map": "campus_main", "id": "trig_x", "value": true|false}
        → 设置某个触发器冻结/活动

    {"type": "flag", "key": "route", "value": "senpai"}
        → 写入剧情分支标志

    {"type": "stat", "op": "set|add|max|reset|enable", "stat": "hp", "value": 100}
        → 修改玩家数值

    {"type": "stats_enable"}
        → 启用数值面板（按C）

    {"type": "inventory_enable"}
        → 启用背包面板（按B）

    {"type": "inventory", "op": "add|remove|upgrade|enable", "item": {...}, "slot": "...", "id": "...", "level": "..."}
        → 修改玩家背包；item 形如 {"id":"student_card","name":"学生牌","level":"初级"}

    {"type": "goto", "id": "chapter:prologue"}
        → 通用公开ID跳转（由调用方 resolve 后处理 chapter/map/minigame）

返回结果：
    None：无跳转
    {"scene": "chapter"|"map"|"minigame"|"overlay"|"return_map", **kwargs}
"""
from __future__ import annotations
from typing import Any, Dict, List, Optional, Tuple
from identifier import parse_public


class ActionResult:
    def __init__(self, scene=None, **kwargs):
        self.scene = scene
        self.kwargs = kwargs or {}

    def __bool__(self):
        return self.scene is not None


def _split_map_public(map_id: str) -> str:
    """把 map:campus_main / campus_main 都转成 campus_main"""
    if ":" in map_id:
        cat, name = parse_public(map_id)
        if cat == "map":
            return name
    return map_id.lstrip("map:")


def run_actions(game_state, actions: List[Dict[str, Any]],
                ctx: Optional[Dict[str, Any]] = None) -> ActionResult:
    """
    ctx 可选字段：
      current_map_id : 当前地图
      pending_spawn  : 供切到地图时使用
    """
    ctx = ctx or {}
    pending_scene: Optional[str] = None
    pending_kwargs: Dict[str, Any] = {}
    pending_spawn = None

    for act in actions or []:
        t = act.get("type", "")
        if t == "chapter":
            cid = act["id"]
            if cid.startswith("chapter:"):
                cid = cid.split(":", 1)[1]
            pending_scene = "chapter"
            pending_kwargs = {"chapter_id": cid}
        elif t == "map":
            mid = _split_map_public(act["id"])
            pending_scene = "map"
            pending_kwargs = {"map_id": mid}
        elif t == "minigame":
            mid = act["id"]
            if mid.startswith("minigame:"):
                mid = mid.split(":", 1)[1]
            pending_scene = "minigame"
            pending_kwargs = {"minigame_id": mid}
        elif t == "classroom":
            mid = act.get("id", "classroom_main")
            if mid.startswith("map:"):
                mid = mid.split(":", 1)[1]
            pending_scene = "classroom"
            pending_kwargs = {"map_id": mid}
        elif t == "return_map":
            pending_scene = "map"
            back = game_state.parent_map_id or "campus_main"
            pending_kwargs = {"map_id": back, "returning": True}
        elif t == "spawn":
            pending_spawn = list(act["value"])
            ctx["pending_spawn"] = pending_spawn
        elif t == "spawn_at":
            mid = act.get("map") or ctx.get("current_map_id") or game_state.current_map_id or "campus_main"
            mid = _split_map_public(mid)
            game_state.save_position(mid, act["value"])
        elif t == "score":
            sid = act.get("id", "score")
            game_state.add_map_score(sid, int(act.get("value", 0)))
        elif t == "mark_triggered":
            game_state.triggered_ids.add(act["id"])
        elif t == "trigger_active":
            mid = act.get("map") or ctx.get("current_map_id") or game_state.current_map_id or "campus_main"
            mid = _split_map_public(mid)
            game_state.set_trigger_active(mid, act["id"], bool(act.get("value", True)))
        elif t == "flag":
            # 支持用 key 或 id 作为字段名，统一成一个入口
            k = act.get("key") or act.get("id")
            if k is not None:
                game_state.flags[k] = act.get("value")
        elif t == "stat":
            mod = [{
                "op": act.get("op", "add"),
                "stat": act.get("stat"),
                "value": act.get("value", 0),
            }]
            game_state.stats.apply_modifications(mod)
        elif t == "stats_enable":
            game_state.stats.enable()
        elif t == "inventory_enable":
            game_state.inventory.enable()
        elif t == "inventory":
            # 支持单个 inventory action 直接展开为 mods 调用
            mod = {
                "op": act.get("op", "add"),
                "item": act.get("item", {}),
                "slot": act.get("slot"),
                "id": act.get("id"),
                "level": act.get("level"),
            }
            game_state.inventory.apply_modifications([mod])
        elif t == "goto":
            pub = act["id"]
            cat, name = parse_public(pub)
            if cat == "chapter":
                pending_scene = "chapter"
                pending_kwargs = {"chapter_id": name}
            elif cat == "map":
                pending_scene = "map"
                pending_kwargs = {"map_id": name}
            elif cat == "minigame":
                pending_scene = "minigame"
                pending_kwargs = {"minigame_id": name}

    # 把挂起的 spawn 填到 pending_kwargs
    if pending_scene == "map" and pending_spawn is not None:
        pending_kwargs.setdefault("spawn", pending_spawn)

    return ActionResult(scene=pending_scene, **pending_kwargs)
