# save_manager.py — 存档槽管理 + 最新档 + 全局设置持久化
"""
SaveManager:
    - 存档槽：slot_1.json ~ slot_N.json
    - 最新档：latest.json（标题"按任意键"自动读取）
    - 每个存档是完整快照：{summary, timestamp, realtime, progress}

SettingsStore:
    - 全局设置：settings.json（音量、文字速度、自动播放间隔…）
    - data 字典 + save() 方法
"""
from __future__ import annotations
import json
import time
from pathlib import Path
from typing import Any, Dict, List, Optional

from settings import SAVE_DIR, SETTINGS_PATH, MAX_SAVE_SLOTS


# ============== 默认设置 ==============
DEFAULT_SETTINGS: Dict[str, Any] = {
    "master_volume": 0.8,
    "bgm_volume": 0.6,
    "se_volume": 0.8,
    "text_speed": 3,       # 1~5，越大越快
    "auto_interval": 2.0,   # 秒
}


# ============== 全局设置 ==============
class SettingsStore:
    """全局设置持久化（音量/文字速度/自动间隔…）"""

    def __init__(self, path: Optional[str] = None):
        self.path = Path(path or SETTINGS_PATH)
        self.data: Dict[str, Any] = dict(DEFAULT_SETTINGS)
        self._load()

    def _load(self):
        if self.path.exists():
            try:
                saved = json.loads(self.path.read_text(encoding="utf-8"))
                if isinstance(saved, dict):
                    self.data.update(saved)
            except (json.JSONDecodeError, OSError):
                pass

    def save(self):
        self.path.parent.mkdir(parents=True, exist_ok=True)
        self.path.write_text(json.dumps(self.data, ensure_ascii=False, indent=2), encoding="utf-8")

    def get(self, key, fallback=None):
        return self.data.get(key, fallback)

    def set(self, key, value):
        self.data[key] = value


# ============== 存档管理 ==============
class SaveManager:
    """管理存档槽 + 最新档。"""

    def __init__(self, save_dir: Optional[str] = None, slot_count: Optional[int] = None):
        self.save_dir = Path(save_dir or SAVE_DIR)
        self.slot_count = slot_count or MAX_SAVE_SLOTS
        self.save_dir.mkdir(parents=True, exist_ok=True)

    # -------------- 路径 --------------
    def _slot_path(self, slot: int) -> Path:
        if not 1 <= int(slot) <= self.slot_count:
            raise ValueError(f"存档槽位无效：{slot}")
        return self.save_dir / f"slot_{int(slot)}.json"

    @property
    def latest_path(self) -> Path:
        return self.save_dir / "latest.json"

    # -------------- 存档槽 --------------
    def exists(self, slot: int) -> bool:
        return self._slot_path(slot).exists()

    def save_slot(self, slot: int, snap: Dict[str, Any], title: Optional[str] = None) -> Path:
        """写入一个存档槽；snap 里会自动补 timestamp / title / scene 等信息。"""
        path = self._slot_path(slot)
        snap = dict(snap)  # 不修改调用方传入的原对象
        if title is not None:
            snap.setdefault("title", title)
        if "timestamp" not in snap:
            snap["timestamp"] = time.time()
        path.write_text(json.dumps(snap, ensure_ascii=False, indent=2), encoding="utf-8")
        return path

    def load_slot(self, slot: int) -> Optional[Dict[str, Any]]:
        path = self._slot_path(slot)
        if not path.exists():
            return None
        try:
            return json.loads(path.read_text(encoding="utf-8"))
        except (json.JSONDecodeError, OSError):
            return None

    def delete_slot(self, slot: int):
        path = self._slot_path(slot)
        if path.exists():
            path.unlink()

    def clear_player_profile(self):
        """清空玩家进度存档；全局设置不属于玩家进度，不在此删除。"""
        for slot in range(1, self.slot_count + 1):
            self.delete_slot(slot)
        if self.latest_path.exists():
            self.latest_path.unlink()

    def list_slots(self) -> List[Dict[str, Any]]:
        """返回每个槽位的展示信息：index/exists/title/timestamp/scene"""
        result = []
        for i in range(1, self.slot_count + 1):
            snap = self.load_slot(i)
            if snap:
                rt = snap.get("realtime", {})
                ts = snap.get("timestamp")
                if isinstance(ts, (int, float)):
                    ts_str = time.strftime("%Y-%m-%d %H:%M", time.localtime(ts))
                else:
                    ts_str = ""
                result.append({
                    "index": i,
                    "exists": True,
                    "title": snap.get("summary", f"存档 {i}"),
                    "timestamp": ts_str,
                    "scene": rt.get("current_scene", ""),
                })
            else:
                result.append({
                    "index": i,
                    "exists": False,
                    "title": "",
                    "timestamp": "",
                    "scene": "",
                })
        return result

    # -------------- 最新档 --------------
    def has_latest(self) -> bool:
        return self.latest_path.exists()

    def save_latest(self, snap: Dict[str, Any]):
        if "timestamp" not in snap:
            snap["timestamp"] = time.time()
        self.latest_path.write_text(
            json.dumps(snap, ensure_ascii=False, indent=2), encoding="utf-8"
        )

    def load_latest(self) -> Optional[Dict[str, Any]]:
        if not self.latest_path.exists():
            return None
        try:
            return json.loads(self.latest_path.read_text(encoding="utf-8"))
        except (json.JSONDecodeError, OSError):
            return None
