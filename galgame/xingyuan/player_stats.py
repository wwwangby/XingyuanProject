# player_stats.py — 玩家数值（实时信息）
"""
玩家数值面板：
- 实时更新；存档时整体保存。
- 支持修改 add / set / max / reset
- 默认值由 settings.DEFAULT_STATS 定义
"""
from __future__ import annotations
from typing import Dict, Any, Optional
from settings import DEFAULT_STATS


class PlayerStats:
    def __init__(self, data: Optional[Dict[str, Any]] = None):
        self.stats: Dict[str, Dict[str, Any]] = {}
        self.enabled = False  # 是否解锁数值面板
        if data is None:
            for key, conf in DEFAULT_STATS.items():
                self.stats[key] = dict(conf)
        else:
            self.enabled = bool(data.get("enabled", False))
            self.stats = dict(data.get("stats", {}))

    # -------------- 导出 / 导入 --------------
    def to_dict(self) -> Dict[str, Any]:
        return {"enabled": self.enabled, "stats": self.stats}

    def enable(self):
        self.enabled = True

    # -------------- 操作 --------------
    def _ensure(self, key: str):
        if key not in self.stats:
            self.stats[key] = {"name": key, "icon": None, "max": None, "value": 0}

    def set_value(self, key: str, value):
        self._ensure(key)
        self.stats[key]["value"] = value
        self._clamp(key)

    def add(self, key: str, delta):
        self._ensure(key)
        self.stats[key].setdefault("value", 0)
        self.stats[key]["value"] += delta
        self._clamp(key)

    def set_max(self, key: str, new_max):
        self._ensure(key)
        self.stats[key]["max"] = new_max
        self._clamp(key)

    def get(self, key: str):
        self._ensure(key)
        return self.stats[key].get("value", 0)

    def reset(self, key: Optional[str] = None):
        if key is None:
            for k, conf in DEFAULT_STATS.items():
                self.stats[k] = dict(conf)
            for k in list(self.stats.keys()):
                if k not in DEFAULT_STATS:
                    self.stats[k]["value"] = 0
                    if self.stats[k].get("max") is not None:
                        self.stats[k]["value"] = self.stats[k].get("max", 0)
            return
        self._ensure(key)
        mx = self.stats[key].get("max")
        if mx is None and key in DEFAULT_STATS:
            mx = DEFAULT_STATS[key].get("max")
        self.stats[key]["value"] = mx if mx is not None else 0

    def _clamp(self, key: str):
        entry = self.stats[key]
        mx = entry.get("max")
        if mx is not None and entry.get("value") is not None:
            if entry["value"] > mx:
                entry["value"] = mx
            if entry["value"] < 0:
                entry["value"] = 0

    # -------------- 批量应用副作用 --------------
    def apply_modifications(self, mods: list):
        """
        mods 元素示例：
            {"op": "set", "stat": "hp", "value": 100}
            {"op": "add", "stat": "wisdom", "value": 5}
            {"op": "max", "stat": "hp", "value": 200}
            {"op": "reset", "stat": "hp"}
            {"op": "enable"}
        """
        if not mods:
            return
        for m in mods:
            op = m.get("op")
            if op == "enable":
                self.enable()
            elif op == "set":
                self.set_value(m["stat"], m["value"])
            elif op == "add":
                self.add(m["stat"], m["value"])
            elif op == "max":
                self.set_max(m["stat"], m["value"])
            elif op == "reset":
                self.reset(m.get("stat"))
