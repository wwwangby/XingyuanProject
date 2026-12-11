# identifier.py — 统一标识符与公开/内部/文件 ID 解析
"""
标识符规范
-----------
PublicID（公开标识符）：
    格式：<category>:<name>
    用途：触发器、对话节点、存档、任何跨模块跳转都直接使用 PublicID。
    类别：
        chapter    — 对话章节
        map        — 地图场景
        minigame   — 小游戏
        trigger    — 触发器（供对话副作用使用）
        stat       — 玩家数值
        action     — 通用动作（特殊公共处理，如 save、load、settings）
        file       — 任意文件资源（不常用，优先使用 FileID）

InternalID（内部标识符）：
    仅在同一文件内部使用，用于对话节点跳转等。推荐命名 d1 / d2 / opt_a。

FileID（文件标识符）：
    格式：<category>/<path_without_ext>，例如：
        bg/campus_day          →  assets/backgrounds/campus_day.png
        cg/ending1             →  assets/cg/ending1.png
        sprite/hero_smile      →  assets/sprites/hero_smile.png
        bgm/title              →  assets/bgm/title.mp3
        se/click               →  assets/se/click.mp3
        map_bg/exterior        →  assets/maps/exterior.png
        icon/hp                →  assets/icons/hp.png

category 与目录映射在 settings.ASSET_CATEGORIES 中定义。
缺失扩展时按常见扩展名依次尝试（png/jpg/webp/ogg/mp3/wav）。
"""
from __future__ import annotations
from typing import Dict, Tuple, Optional, List
import os
from settings import ASSET_CATEGORIES


# ============== PublicID ==============
def make_public(category: str, name: str) -> str:
    return f"{category}:{name}"


def parse_public(public_id: str) -> Tuple[str, str]:
    if ":" not in public_id:
        raise ValueError(f"非法 PublicID：{public_id}，应为 category:name")
    cat, _, name = public_id.partition(":")
    return cat.strip(), name.strip()


# ============== FileID ==============
IMAGE_EXTS = (".png", ".jpg", ".jpeg", ".webp", ".bmp")
AUDIO_EXTS = (".ogg", ".mp3", ".wav", ".flac")


def parse_file_id(file_id: str) -> Tuple[str, str]:
    """拆分 FileID 为 (category, relative_path_stem)"""
    if "/" not in file_id:
        raise ValueError(f"非法 FileID：{file_id}，应为 category/path")
    cat, _, path = file_id.partition("/")
    if cat not in ASSET_CATEGORIES:
        raise ValueError(f"未知 FileID 类别：{cat}，可选：{list(ASSET_CATEGORIES)}")
    return cat, path


def resolve_file_id(file_id: str, asset_root: str) -> Optional[str]:
    """在 asset_root 下根据 FileID 查找实际文件路径"""
    cat, rel = parse_file_id(file_id)
    base_dir = os.path.join(asset_root, ASSET_CATEGORIES[cat])
    base = os.path.join(base_dir, rel)
    # 尝试直接指定了扩展名
    if os.path.isfile(base):
        return base
    if cat in ("bgm", "se"):
        exts = AUDIO_EXTS
    else:
        exts = IMAGE_EXTS
    for ext in exts:
        cand = base + ext
        if os.path.isfile(cand):
            return cand
    return None


# ============== 公开动作表 ==============
class ActionRegistry:
    """
    存放公开动作 → 处理函数（返回字符串指示结果，或 None）。
    所有跨模块跳转都建议使用公开 ID：
      chapter:xxx → 打开对应章节
      map:xxx     → 切换到对应地图
      minigame:xxx → 打开对应小游戏
      trigger:xxx → 强制触发某个触发器副作用（不依赖玩家位置）
    """

    def __init__(self):
        self._handlers: Dict[str, callable] = {}

    def register(self, public_id: str, handler):
        self._handlers[public_id] = handler

    def dispatch(self, public_id: str, **context) -> Optional[str]:
        if public_id not in self._handlers:
            return f"未注册公开动作：{public_id}"
        try:
            return self._handlers[public_id](**context)
        except TypeError:
            # 兼容无参数处理器
            return self._handlers[public_id]()


ACTION_REGISTRY = ActionRegistry()
