# registry.py — 资源注册表（公开ID到数据的映射，支持“任何部分直接唤出进入”）
"""
资源注册表职责
--------------
- 通过公开ID（chapter:xxx / map:xxx / minigame:xxx / trigger:xxx）
  直接拿到对应资源的数据（或工厂函数）。
- 支持动态注册：游戏运行时（主程序/模块入口）调用 register_* 系列函数。
- 不保存 pygame 对象；仅保存：文件路径、JSON 数据、构造器所需参数字典。

公开ID查找顺序：
    1. registry._storage[cat][name]
    2. 如找不到，尝试使用 content_manager 懒加载（chapter/map 有文件映射）
"""
from __future__ import annotations
from typing import Any, Callable, Dict, List, Optional, Tuple
from identifier import parse_public


class ResourceRegistry:
    def __init__(self):
        self._storage: Dict[str, Dict[str, Any]] = {
            "chapter": {},
            "map": {},
            "minigame": {},
            "trigger": {},
            "action": {},
        }
        # 懒加载函数：当 registry 里不存在时，尝试这些回调
        self._loaders: Dict[str, Callable[[str], Optional[Any]]] = {}

    # -------------- 基础存取 --------------
    def register(self, category: str, name: str, payload: Any):
        self._storage.setdefault(category, {})[name] = payload

    def set_loader(self, category: str, loader: Callable[[str], Optional[Any]]):
        self._loaders[category] = loader

    def get(self, public_id: str) -> Optional[Any]:
        cat, name = parse_public(public_id)
        bucket = self._storage.get(cat, {})
        if name in bucket:
            return bucket[name]
        loader = self._loaders.get(cat)
        if loader:
            data = loader(name)
            if data is not None:
                bucket[name] = data
                return data
        return None

    def has(self, public_id: str) -> bool:
        return self.get(public_id) is not None

    def list_category(self, category: str) -> List[str]:
        return sorted(self._storage.get(category, {}).keys())

    # -------------- 便捷注册 --------------
    def register_chapter(self, chapter_id: str, payload: Dict[str, Any]):
        self.register("chapter", chapter_id, payload)

    def register_map(self, map_id: str, payload: Dict[str, Any]):
        self.register("map", map_id, payload)

    def register_minigame(self, minigame_id: str, payload: Dict[str, Any]):
        self.register("minigame", minigame_id, payload)

    def register_trigger(self, trigger_id: str, payload: Dict[str, Any]):
        self.register("trigger", trigger_id, payload)

    def register_action(self, action_name: str, handler: Callable):
        self.register("action", action_name, handler)


REGISTRY = ResourceRegistry()
