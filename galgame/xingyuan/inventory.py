# inventory.py — 玩家背包（实时信息）
"""
玩家背包面板：
- 固定 4 格：上衣兜 2 格 + 裤兜 2 格
- 物品按放入顺序填入；每格至多 1 件
- 学生牌等关键道具带等级（初级 / 高级），供后续判定使用
- 实时更新；存档时整体保存
- 与 stats 联动：拾取学生身份牌后才解锁背包（按 B 可见）
"""
from __future__ import annotations
from typing import Dict, Any, Optional


# 背包格子定义：上衣兜 2 格在上排，裤兜 2 格在下排
SLOT_DEFS = [
    {"id": "upper_1", "name": "上衣兜 · 左", "kind": "upper"},
    {"id": "upper_2", "name": "上衣兜 · 右", "kind": "upper"},
    {"id": "lower_1", "name": "裤兜 · 左",   "kind": "lower"},
    {"id": "lower_2", "name": "裤兜 · 右",   "kind": "lower"},
]


class Inventory:
    def __init__(self, data: Optional[Dict[str, Any]] = None):
        # slots: {"upper_1": item_dict | None, ...}
        self.slots: Dict[str, Optional[Dict[str, Any]]] = {s["id"]: None for s in SLOT_DEFS}
        self.enabled = False  # 是否解锁背包面板（与学生牌联动）
        if data:
            self.enabled = bool(data.get("enabled", False))
            saved_slots = data.get("slots", {}) or {}
            for slot_id in self.slots:
                if slot_id in saved_slots and saved_slots[slot_id]:
                    self.slots[slot_id] = dict(saved_slots[slot_id])

    # -------------- 导出 / 导入 --------------
    def to_dict(self) -> Dict[str, Any]:
        return {
            "enabled": self.enabled,
            "slots": {k: (dict(v) if v else None) for k, v in self.slots.items()},
        }

    def enable(self):
        self.enabled = True

    # -------------- 物品操作 --------------
    def add_item(self, item: Dict[str, Any]) -> Optional[str]:
        """加入物品到第一个匹配的空格。返回 slot_id 或 None（满了）。

        item 形如：
            {"id":"student_card","name":"学生牌","level":"初级","kind":"student_card"}
        可选字段 slot_kind: "upper"|"lower" 指定优先兜位（默认 upper）。
        """
        if not item:
            return None
        slot_kind = item.get("slot_kind") or item.get("kind") or "upper"
        # 重要道具（学生牌等）优先放上衣兜，普通道具按指定兜位
        if slot_kind == "lower":
            order = ["lower_1", "lower_2", "upper_1", "upper_2"]
        else:
            order = ["upper_1", "upper_2", "lower_1", "lower_2"]
        for slot_id in order:
            if self.slots[slot_id] is None:
                # 复制并剥离临时调度字段
                stored = {k: v for k, v in item.items() if k != "slot_kind"}
                self.slots[slot_id] = stored
                return slot_id
        return None

    def remove_item(self, slot_id: str) -> Optional[Dict[str, Any]]:
        item = self.slots.get(slot_id)
        if slot_id in self.slots:
            self.slots[slot_id] = None
        return item

    def find_item(self, item_id: str) -> Optional[Dict[str, Any]]:
        for slot_id, item in self.slots.items():
            if item and item.get("id") == item_id:
                return item
        return None

    def upgrade_item(self, item_id: str, new_level: str) -> bool:
        """升级某物品的等级（如学生牌初级→高级）。返回是否成功。"""
        item = self.find_item(item_id)
        if item:
            item["level"] = new_level
            return True
        return False

    def has_item(self, item_id: str, level: Optional[str] = None) -> bool:
        item = self.find_item(item_id)
        if item is None:
            return False
        if level is None:
            return True
        return item.get("level") == level

    # -------------- 批量应用副作用 --------------
    def apply_modifications(self, mods: list):
        """mods 元素示例：
            {"op": "enable"}
            {"op": "add", "item": {...}}
            {"op": "remove", "slot": "upper_1"}
            {"op": "upgrade", "id": "student_card", "level": "高级"}
        """
        if not mods:
            return
        for m in mods:
            op = m.get("op")
            if op == "enable":
                self.enable()
            elif op == "add":
                self.add_item(m.get("item", {}))
            elif op == "remove":
                self.remove_item(m.get("slot", ""))
            elif op == "upgrade":
                self.upgrade_item(m.get("id", ""), m.get("level", ""))
