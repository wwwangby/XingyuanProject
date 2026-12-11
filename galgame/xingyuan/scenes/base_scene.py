# scenes/base_scene.py
from __future__ import annotations
from abc import ABC, abstractmethod
import pygame
from typing import Any, Dict, Optional


class BaseScene(ABC):
    """场景基类：所有场景都要实现三个生命周期函数；
    - handle_events：事件处理（含按钮点击/鼠标）
    - update：逻辑更新（每帧）
    - draw：绘制（每帧）
    - switch_to：请求主循环切换到另一场景
    同时提供通用的事件/状态接口，用于 overlay（设置/存档 弹层）与暂停。
    """

    def __init__(self, game_state, global_ctx: Optional[Dict[str, Any]] = None):
        self.game_state = game_state
        self.global_ctx = global_ctx or {}
        self.next_scene = None  # (scene_name: str, kwargs: dict) 或 None
        self.quit_requested = False
        self.paused = False

    @abstractmethod
    def handle_events(self, events):
        pass

    @abstractmethod
    def update(self):
        pass

    @abstractmethod
    def draw(self, screen):
        pass

    def switch_to(self, scene_name: str, **kwargs):
        """请求主循环在本帧结束后切换到新场景"""
        self.next_scene = (scene_name, kwargs)

    def request_quit(self):
        self.quit_requested = True

    # -------------- 通用按键状态读取 --------------
    @staticmethod
    def direction_from_keys() -> tuple[int, int]:
        keys = pygame.key.get_pressed()
        dx = (1 if keys[pygame.K_RIGHT] or keys[pygame.K_d] else 0) - (1 if keys[pygame.K_LEFT] or keys[pygame.K_a] else 0)
        dy = (1 if keys[pygame.K_DOWN] or keys[pygame.K_s] else 0) - (1 if keys[pygame.K_UP] or keys[pygame.K_w] else 0)
        return dx, dy
