# content_manager.py — 统一内容加载入口（新协议）
"""
新协议 data/ 目录
------------------
data/
├─ maps/                      # 地图定义（每个地图公开 ID 对应一个 JSON）
│   ├─ campus_main.json       # 对应 map:campus_main
│   └─ interior_main.json     # 对应 map:interior_main
├─ chapters/                  # 对话章节定义（章节公开 ID 对应一个 JSON）
│   ├─ prologue.json          # 对应 chapter:prologue
│   ├─ greeting_gate.json
│   └─ ...
├─ registry.json              # 公开ID注册信息（告诉程序哪些 map/chapter/minigame 可用）
├─ assets/
│   ├─ backgrounds/           # bg/<name>
│   ├─ cg/                    # cg/<name>
│   ├─ sprites/               # sprite/<name>
│   ├─ icons/                 # icon/<name>
│   ├─ maps/                  # map_bg/<name>   地图底图
│   ├─ bgm/                   # bgm/<name>
│   └─ se/                    # se/<name>
└─ dialogues/                 # 兼容：旧对话文件，迁移后可移除

registry.json 格式：
{
  "maps": ["campus_main", "interior_main"],
  "chapters": [
    {"id": "prologue", "file": "chapters/prologue.json", "next": null, "start_map": "campus_main"},
    {"id": "greeting_gate", "file": "chapters/greeting_gate.json", "next": null}
  ],
  "minigames": [{"id": "catch", "file": null, "config": {}}]
}
"""
from __future__ import annotations
import json
import os
import sys
from pathlib import Path
from typing import Any, Dict, List, Optional
from settings import DEFAULT_CONTENT_ROOT
from identifier import resolve_file_id


class ContentError(Exception):
    """内容包格式或文件读取失败"""


class ContentManager:
    """统一管理可替换的地图/章节/资源内容，向 registry 提供懒加载。"""

    def __init__(self, content_root: Optional[str] = None):
        self.project_root = Path(__file__).resolve().parent
        self.content_root = Path(content_root or DEFAULT_CONTENT_ROOT).resolve()
        self.maps_root = self.content_root / "maps"
        self.chapters_root = self.content_root / "chapters"
        self.assets_root = self.content_root / "assets"
        self.dialogues_root = self.content_root / "dialogues"
        self.registry_path = self.content_root / "registry.json"

        self._registry_data: Optional[Dict[str, Any]] = None
        self._chapters_file_index: Dict[str, str] = {}  # chapter_id -> 相对路径
        self._maps_file_index: Dict[str, str] = {}
        self._cached_maps: Dict[str, Any] = {}
        self._cached_chapters: Dict[str, Any] = {}

    # ============== registry.json ==============
    def load_registry(self) -> Dict[str, Any]:
        if self._registry_data is not None:
            return self._registry_data
        if not self.registry_path.exists():
            # 兼容旧结构：若无 registry.json，则从 maps/ chapters/ 目录扫描
            self._registry_data = self._scan_as_registry()
            return self._registry_data
        try:
            with open(self.registry_path, "r", encoding="utf-8") as f:
                data = json.load(f)
        except (OSError, json.JSONDecodeError) as e:
            raise ContentError(f"registry.json 读取失败：{e}") from e
        # 建立索引
        for entry in data.get("chapters", []):
            cid = entry.get("id")
            path = entry.get("file")
            if cid and path:
                self._chapters_file_index[cid] = path
        for entry in data.get("maps", []):
            mid = entry.get("id")
            path = entry.get("file")
            if mid and path:
                self._maps_file_index[mid] = path
        self._registry_data = data
        return data

    def _scan_as_registry(self) -> Dict[str, Any]:
        data: Dict[str, Any] = {"maps": [], "chapters": [], "minigames": []}
        for p in sorted(self.maps_root.glob("*.json")) if self.maps_root.exists() else []:
            mid = p.stem
            data["maps"].append({"id": mid, "file": f"maps/{p.name}"})
            self._maps_file_index[mid] = f"maps/{p.name}"
        for p in sorted(self.chapters_root.glob("*.json")) if self.chapters_root.exists() else []:
            cid = p.stem
            data["chapters"].append({"id": cid, "file": f"chapters/{p.name}"})
            self._chapters_file_index[cid] = f"chapters/{p.name}"
        return data

    # ============== 章节加载 ==============
    def load_chapter(self, chapter_id: str) -> Dict[str, Any]:
        if chapter_id in self._cached_chapters:
            return self._cached_chapters[chapter_id]
        self.load_registry()
        rel = self._chapters_file_index.get(chapter_id)
        if rel:
            path = self.content_root / rel
        else:
            path = self.chapters_root / f"{chapter_id}.json"
            if not path.exists():
                # 兼容旧 dialogues/
                old = self.dialogues_root / f"{chapter_id}.json"
                if old.exists():
                    data = self._read_json(old)
                    return self._upgrade_old_dialogue(chapter_id, data)
                raise ContentError(f"找不到章节：chapter:{chapter_id}")
        data = self._read_json(path)
        self._cached_chapters[chapter_id] = data
        return data

    @staticmethod
    def _upgrade_old_dialogue(chapter_id: str, data: Dict[str, Any]) -> Dict[str, Any]:
        """把旧格式（start_node + nodes）升级为新章节格式"""
        return {
            "id": chapter_id,
            "title": chapter_id,
            "start_node": data.get("start_node", "start"),
            "next": data.get("next"),
            "return_to": data.get("return_to", "map"),
            "nodes": data.get("nodes", {}),
        }

    # ============== 地图加载 ==============
    def load_map(self, map_id: str) -> Dict[str, Any]:
        if map_id in self._cached_maps:
            return self._cached_maps[map_id]
        self.load_registry()
        rel = self._maps_file_index.get(map_id)
        if rel:
            path = self.content_root / rel
        else:
            # 兼容旧 map_config.json：map_id == "explore" → 取它的 explore 部分
            legacy_path = self.content_root / "map_config.json"
            if legacy_path.exists() and map_id == "explore":
                legacy = self._read_json(legacy_path)
                explore = legacy.get("explore", {})
                minigames = legacy.get("minigames", {})
                upgraded = self._upgrade_legacy_explore(explore, minigames)
                self._cached_maps[map_id] = upgraded
                return upgraded
            path = self.maps_root / f"{map_id}.json"
            if not path.exists():
                raise ContentError(f"找不到地图：map:{map_id}")
        data = self._read_json(path)
        self._cached_maps[map_id] = data
        return data

    def load_map_config(self) -> Dict[str, Any]:
        """兼容旧代码：返回升级后的旧版 explore 地图配置。"""
        path = self.content_root / "map_config.json"
        if not path.exists():
            raise ContentError(f"找不到旧地图配置：{path}")
        legacy = self._read_json(path)
        return self._upgrade_legacy_explore(
            legacy.get("explore", {}), legacy.get("minigames", {})
        )

    @staticmethod
    def _upgrade_legacy_explore(explore: Dict[str, Any], minigames: Dict[str, Any]) -> Dict[str, Any]:
        """把旧版 explore 升成新地图结构"""
        buildings = explore.get("buildings", [])
        # 旧版 triggers → 新版 triggers；旧版 building.entrance → 单独 trigger
        triggers = []
        for idx, t in enumerate(explore.get("triggers", explore.get("interactors", []))):
            rect = t.get("rect")
            if not rect:
                continue
            new_t = {
                "id": t.get("task_id") or t.get("event") or f"trig_{idx}",
                "rect": rect,
                "label": t.get("event", ""),
                "active": t.get("visible", True),
                "repeatable": t.get("repeatable", False),
                "actions": [],
            }
            action = t.get("action") or t.get("type") or "event"
            if action == "dialogue":
                did = t.get("dialogue_id")
                if did:
                    new_t["actions"].append({"type": "chapter", "id": f"chapter:{did}"})
            elif action == "minigame":
                mid = t.get("minigame_id", "catch")
                new_t["actions"].append({"type": "minigame", "id": f"minigame:{mid}"})
            elif action == "enter_scene":
                new_t["actions"].append({"type": "map", "id": f"map:{t.get('building_id') or 'interior_main'}"})
                if t.get("entry_spawn"):
                    new_t["actions"].append({"type": "spawn", "value": t["entry_spawn"]})
            new_t["actions"].append({"type": "mark_triggered", "id": new_t["id"]})
            triggers.append(new_t)
        # 建筑物
        buildings_new = []
        for b in buildings:
            bn = dict(b)
            entrance = b.get("entrance")
            if entrance:
                bid = b.get("id", "building")
                trig = {
                    "id": f"enter_{bid}",
                    "rect": entrance,
                    "label": b.get("name", bid),
                    "active": True,
                    "repeatable": True,
                    "actions": [
                        {"type": "score", "id": bid, "value": b.get("score_value", 0)},
                        {"type": "map", "id": f"map:{bid}"},
                        {"type": "spawn", "value": b.get("entry_spawn", [0, 0])},
                    ],
                }
                triggers.append(trig)
            buildings_new.append(bn)

        return {
            "id": "campus_main",
            "name": explore.get("name", "校园"),
            "layer": "校园 · 主地图",
            "world_size": explore.get("world_size", [1600, 1000]),
            "spawn": explore.get("spawn", [380, 520]),
            "background_image": explore.get("background_image"),  # 旧字段：图片路径
            "bg_file_id": explore.get("bg_file_id"),
            "background_color": explore.get("background_color", [50, 150, 50]),
            "background_rects": explore.get("background_rects", []),
            "decorations": explore.get("decorations", []),
            "collision_boxes": explore.get("collision_boxes", []),
            "buildings": buildings_new,
            "triggers": triggers,
            "minigames": minigames,
        }

    # ============== 资源路径 ==============
    def resolve(self, file_id: str) -> Optional[str]:
        """按 FileID 在 content_root/assets 下解析，找不到回退项目根目录 assets"""
        result = resolve_file_id(file_id, str(self.assets_root))
        if result is None:
            fallback = Path(__file__).resolve().parent / "assets"
            result = resolve_file_id(file_id, str(fallback))
        return result

    def load_image(self, file_id: str, convert: bool = True):
        """延迟加载 pygame，避免非游戏模块导入 pygame"""
        import pygame  # pylint: disable=import-outside-toplevel
        path = self.resolve(file_id)
        if path is None:
            return None
        try:
            surf = pygame.image.load(path)
            return surf.convert_alpha() if convert else surf.convert()
        except (OSError, pygame.error):
            return None

    def load_audio(self, file_id: str):
        import pygame  # pylint: disable=import-outside-toplevel
        path = self.resolve(file_id)
        if path is None:
            return None
        try:
            return pygame.mixer.Sound(path)
        except (OSError, pygame.error):
            return None

    # ============== 校验 ==============
    def validate(self) -> List[str]:
        errors: List[str] = []
        try:
            reg = self.load_registry()
        except (OSError, json.JSONDecodeError, ContentError) as e:
            return [str(e)]
        # 章节
        for ch in reg.get("chapters", []):
            cid = ch.get("id")
            try:
                data = self.load_chapter(cid)
                nodes = data.get("nodes", {})
                start = data.get("start_node")
                if start not in nodes:
                    errors.append(f"章节 chapter:{cid}: start_node 不存在 -> {start}")
                for nid, node in nodes.items():
                    nxt = node.get("next")
                    if nxt is not None and nxt not in nodes:
                        errors.append(f"chapter:{cid}:{nid}: next 指向不存在 -> {nxt}")
                    for i, opt in enumerate(node.get("options", [])):
                        t = opt.get("next")
                        if t and t not in nodes:
                            errors.append(f"chapter:{cid}:{nid}: 选项 {i+1} 指向不存在 -> {t}")
            except ContentError as e:
                errors.append(str(e))
        # 地图
        for m in reg.get("maps", []):
            mid = m.get("id")
            try:
                self.load_map(mid)
            except ContentError as e:
                errors.append(str(e))
        return errors

    # ============== 基础 IO ==============
    @staticmethod
    def _read_json(path: Path) -> Any:
        with open(path, "r", encoding="utf-8") as f:
            return json.load(f)

    def reload(self):
        self._registry_data = None
        self._cached_maps.clear()
        self._cached_chapters.clear()
        self._chapters_file_index.clear()
        self._maps_file_index.clear()
