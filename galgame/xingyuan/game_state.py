# game_state.py — 全局游戏状态（实时信息）
"""
实时信息清单：
    current_scene       — 当前场景字符串（title / map / chapter / minigame / settings / save / load）
    current_map_id      — 当前地图 PublicID（map:xxx）或 None
    scene_positions     — 不同地图 id → (x, y)；进入分场景后主地图冻结，回来后恢复
    triggered_ids       — 一次性触发器触发过的集合
    trigger_active      — 每个地图 id → {trigger_id: 是否活动}，对话/触发器副作用可以 set_active
    flags               — 剧情分支节点标志（key: val）
    stats               — PlayerStats 玩家数值
    inventory           — Inventory 玩家背包（4 格，按 B 显示）
    chapter_progress    — 当前章节进度：{"chapter_id":..., "node_id":..., "state":...}
    history_stack       — 对话历史栈，支持“上一句”
    total_score         — 进入建筑/交互奖励分
    map_scores          — 防重复计分 {map_id: value}
    parent_map_id       — 从哪个地图进入当前分场景，返回时切回它
"""
from __future__ import annotations
from typing import Any, Dict, List, Optional, Tuple
from player_stats import PlayerStats
from inventory import Inventory


class GameState:
    def __init__(self):
        self.current_scene: str = "title"
        self.current_map_id: Optional[str] = None
        self.parent_map_id: Optional[str] = None  # 进入分场景前的主地图
        self.scene_positions: Dict[str, Tuple[int, int]] = {}
        self.triggered_ids: set = set()
        self.trigger_active: Dict[str, Dict[str, bool]] = {}
        self.flags: Dict[str, Any] = {}
        self.stats: PlayerStats = PlayerStats()
        self.inventory: Inventory = Inventory()
        self.chapter_progress: Dict[str, Any] = {}
        self.history_stack: List[Any] = []
        self.total_score = 0
        self.map_scores: Dict[str, int] = {}
        self.player_pos = (380, 520)
        self.explore_initialized = False
        self.initialized = False
        self.game_time_minutes = 8 * 60
        self.game_time_second_progress = 0.0

    def advance_game_time(self, real_seconds: float):
        if real_seconds <= 0:
            return
        self.game_time_second_progress += real_seconds
        elapsed_minutes = int(self.game_time_second_progress + 1e-9)
        if elapsed_minutes:
            self.game_time_minutes = (self.game_time_minutes + elapsed_minutes) % (24 * 60)
            self.game_time_second_progress = max(
                0.0, self.game_time_second_progress - elapsed_minutes
            )

    def reset_game_time(self):
        self.game_time_minutes = 8 * 60
        self.game_time_second_progress = 0.0

    # -------------- 位置 --------------
    def get_position(self, map_id: str, fallback=None):
        return self.scene_positions.get(map_id, fallback)

    def save_position(self, map_id: str, position):
        self.scene_positions[map_id] = (int(position[0]), int(position[1]))

    # -------------- 触发器活动/冻结 --------------
    def is_trigger_active(self, map_id: str, trigger_id: str, default=True) -> bool:
        bucket = self.trigger_active.setdefault(map_id, {})
        if trigger_id in bucket:
            return bucket[trigger_id]
        return default

    def set_trigger_active(self, map_id: str, trigger_id: str, active: bool):
        self.trigger_active.setdefault(map_id, {})[trigger_id] = bool(active)

    # -------------- 计分 --------------
    def add_map_score(self, map_id: str, value: int) -> bool:
        if value <= 0 or map_id in self.map_scores:
            return False
        self.map_scores[map_id] = value
        self.total_score += value
        return True

    # -------------- 快照（存档） --------------
    def snapshot_realtime(self) -> Dict[str, Any]:
        return {
            "current_scene": self.current_scene,
            "current_map_id": self.current_map_id,
            "parent_map_id": self.parent_map_id,
            "scene_positions": {k: list(v) for k, v in self.scene_positions.items()},
            "triggered_ids": sorted(self.triggered_ids),
            "trigger_active": self.trigger_active,
            "flags": self.flags,
            "stats": self.stats.to_dict(),
            "inventory": self.inventory.to_dict(),
            "chapter_progress": self.chapter_progress,
            "total_score": self.total_score,
            "map_scores": self.map_scores,
            "player_pos": list(getattr(self, "player_pos", (380, 520))),
            "explore_initialized": bool(getattr(self, "explore_initialized", False)),
            "game_time_minutes": self.game_time_minutes,
            "game_time_second_progress": self.game_time_second_progress,
        }

    def restore_realtime(self, data: Dict[str, Any]):
        if not data:
            return
        self.current_scene = data.get("current_scene", self.current_scene)
        self.current_map_id = data.get("current_map_id")
        self.parent_map_id = data.get("parent_map_id")
        self.scene_positions = {k: tuple(v) for k, v in data.get("scene_positions", {}).items()}
        self.triggered_ids = set(data.get("triggered_ids", []))
        self.trigger_active = data.get("trigger_active", {})
        self.flags = data.get("flags", {})
        self.stats = PlayerStats(data.get("stats", {}))
        self.inventory = Inventory(data.get("inventory", {}))
        self.chapter_progress = data.get("chapter_progress", {})
        self.total_score = data.get("total_score", 0)
        self.map_scores = data.get("map_scores", {})
        # 恢复玩家坐标与地图初始化标志，避免读档后位置丢失
        pp = data.get("player_pos")
        if pp is not None:
            self.player_pos = tuple(pp)
        self.explore_initialized = bool(data.get("explore_initialized", False))
        self.game_time_minutes = int(data.get("game_time_minutes", 8 * 60)) % (24 * 60)
        self.game_time_second_progress = float(data.get("game_time_second_progress", 0.0)) % 1.0
        self.initialized = True
        # ---- 旧存档迁移：背包功能加入前已拾过学生牌的存档补发背包与物品 ----
        # 判定：stats 已解锁（学生牌拾取流程走过）但 inventory 未解锁，
        # 且 trig_enable_stats 已触发过（一次性触发器无法重跑）→ 自动补齐
        if (self.stats.enabled
                and not self.inventory.enabled
                and "trig_enable_stats" in self.triggered_ids):
            self.inventory.enable()
            if not self.inventory.has_item("student_card"):
                self.inventory.add_item({
                    "id": "student_card",
                    "name": "学生牌",
                    "level": "初级",
                    "kind": "student_card",
                    "description": "星缘学院学生身份牌（初级）。可解锁校园内多项功能。",
                })

    # -------------- 新游戏 --------------
    def reset_for_new_game(self):
        self.current_scene = "title"
        self.current_map_id = None
        self.parent_map_id = None
        self.scene_positions.clear()
        self.triggered_ids.clear()
        self.trigger_active.clear()
        self.flags.clear()
        self.stats = PlayerStats()
        self.inventory = Inventory()
        self.chapter_progress = {}
        self.history_stack.clear()
        self.total_score = 0
        self.map_scores.clear()
        self.player_pos = (380, 520)
        self.explore_initialized = False
        self.initialized = False
        self.reset_game_time()
