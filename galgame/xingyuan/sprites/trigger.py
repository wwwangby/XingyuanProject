# sprites/trigger.py — 触发器精灵（新协议）
"""
新触发器：
    - 按 trigger 字典初始化
    - 支持 active(活动)/frozen(冻结) 两种状态
    - 渲染为半透明带色方块 + 标签文字
"""
from __future__ import annotations
import pygame
from settings import make_font, PINK, GOLD, MINT, WHITE, INK, YELLOW


ACTION_COLORS = {
    "chapter": PINK,
    "map": MINT,
    "minigame": GOLD,
    "score": YELLOW,
}


def _color_for_actions(actions):
    if not actions:
        return YELLOW
    type_rank = ["chapter", "minigame", "map", "score"]
    for t in type_rank:
        for a in actions:
            if a.get("type") == t:
                return ACTION_COLORS.get(t, YELLOW)
    return YELLOW


class Trigger(pygame.sprite.Sprite):
    def __init__(self, cfg: dict):
        super().__init__()
        rect = cfg.get("rect", [0, 0, 40, 40])
        self.cfg = cfg
        self.trigger_id = cfg.get("id", f"trig_{id(self)}")
        self.label = cfg.get("label", "")
        self.kind = cfg.get("kind", "")
        self.active = bool(cfg.get("active", True))
        self.repeatable = bool(cfg.get("repeatable", False))
        self.actions = cfg.get("actions", [])
        self.rect = pygame.Rect(rect)
        self._build_surface()

    # -------------- 状态 --------------
    def set_active(self, value):
        self.active = bool(value)
        self._build_surface()

    def _build_surface(self):
        w, h = max(1, self.rect.width), max(1, self.rect.height)
        self.image = pygame.Surface((w, h), pygame.SRCALPHA)
        color = _color_for_actions(self.actions) if self.active else (90, 90, 100)
        # NPC：画成小人形象（圆头 + 身体），背景透明
        if self.kind == "npc":
            self._draw_npc(w, h, color)
            return
        # 默认：半透明色块 + 边框
        alpha = 110 if self.active else 0
        self.image.fill((*color[:3], alpha))
        if self.active:
            pygame.draw.rect(self.image, (*color[:3], 220),
                             pygame.Rect(0, 0, w, h),
                             width=2, border_radius=4)

    def _draw_npc(self, w, h, color):
        """绘制小人：圆头 + 圆角身体，背景透明。"""
        if not self.active:
            return
        body_color = tuple(color[:3])
        head_r = max(6, min(w, h) // 4)
        cx = w // 2
        head_cy = head_r + 2
        # 身体
        body_w = max(8, w - max(0, w // 4))
        body_h = max(10, h - head_r * 2 - 4)
        body_x = (w - body_w) // 2
        body_y = head_cy + head_r
        body_rect = pygame.Rect(body_x, body_y, body_w, body_h)
        pygame.draw.rect(self.image, body_color, body_rect, border_radius=6)
        # 头
        pygame.draw.circle(self.image, (255, 222, 190), (cx, head_cy), head_r)
        pygame.draw.circle(self.image, body_color, (cx, head_cy), head_r, 2)
        # 边框提示（细线，便于辨识交互范围）
        pygame.draw.rect(self.image, (*body_color, 80),
                         pygame.Rect(0, 0, w, h), width=1, border_radius=4)

    # -------------- 标签（外部 draw_label 调用） --------------
    def draw_label(self, screen, screen_rect):
        if not self.active:
            return
        if not self.label:
            return
        f = make_font(14)
        surf = f.render(self.label, True, INK)
        w = surf.get_width() + 16
        panel = pygame.Rect(screen_rect.x + screen_rect.width // 2 - w // 2,
                            screen_rect.y - 24, w, 22)
        pygame.draw.rect(screen, (252, 247, 239), panel, border_radius=6)
        pygame.draw.rect(screen, (244, 193, 102), panel, width=1, border_radius=6)
        screen.blit(surf, (panel.x + 8, panel.y + 2))
