# ui_theme.py — 主题色、字体、面板、按钮、渐变、自适应文本
"""
新 UI 工具集：
- 支持按钮控件（绘制+命中检测）
- 底部按钮栏绘制
- 场景左上角层级小字
- 数值面板绘制
"""
from __future__ import annotations
import pygame
from settings import (
    FONT_PATH, SCREEN_HEIGHT, SCREEN_WIDTH, INK, NIGHT, NIGHT_LIGHT, PANEL,
    PINK, PINK_DARK, GOLD, MINT, WHITE, GRAY, MUTED, RED, BLUE, make_font, BTN_HEIGHT, BTN_PADDING_X,
)


# ============== 基础绘制 ==============
def draw_gradient(screen, top, bottom):
    height = max(1, SCREEN_HEIGHT - 1)
    for y in range(SCREEN_HEIGHT):
        ratio = y / height
        color = tuple(int(top[i] * (1 - ratio) + bottom[i] * ratio) for i in range(3))
        pygame.draw.line(screen, color, (0, y), (SCREEN_WIDTH, y))


def day_night_tint(minute_of_day):
    """Return a smoothly interpolated RGBA tint for the current time of day."""
    keyframes = (
        (0, (14, 22, 54, 112)),
        (4 * 60, (14, 22, 54, 105)),
        (6 * 60, (238, 126, 78, 58)),
        (8 * 60, (255, 239, 210, 0)),
        (17 * 60, (255, 244, 220, 0)),
        (19 * 60, (239, 126, 74, 62)),
        (21 * 60, (25, 34, 76, 105)),
        (24 * 60, (14, 22, 54, 112)),
    )
    minute = minute_of_day % (24 * 60)
    for (start, start_color), (end, end_color) in zip(keyframes, keyframes[1:]):
        if start <= minute <= end:
            ratio = (minute - start) / (end - start)
            return tuple(round(a + (b - a) * ratio) for a, b in zip(start_color, end_color))
    return keyframes[0][1]


def draw_panel(screen, rect, fill=PANEL, border=None, radius=18, shadow=True):
    rect = pygame.Rect(rect)
    if shadow:
        shadow_rect = rect.move(0, 5)
        pygame.draw.rect(screen, (12, 16, 34, 120), shadow_rect, border_radius=radius)
    pygame.draw.rect(screen, fill, rect, border_radius=radius)
    if border:
        pygame.draw.rect(screen, border, rect, width=2, border_radius=radius)


def draw_game_clock(screen, minute_of_day, rect):
    rect = pygame.Rect(rect)
    hours, minutes = divmod(minute_of_day % (24 * 60), 60)
    draw_panel(screen, rect, (24, 30, 58, 220), (255, 216, 172), radius=8, shadow=False)
    draw_fitted_text(screen, f"{hours:02d}:{minutes:02d}", rect, 18, WHITE, 12, align="center")


def draw_text(screen, text, position, text_font, color=INK, shadow=False):
    if shadow:
        shadow_surface = text_font.render(str(text), True, (15, 18, 38))
        screen.blit(shadow_surface, (position[0] + 2, position[1] + 3))
    surface = text_font.render(str(text), True, color)
    screen.blit(surface, position)
    return surface.get_rect(topleft=position)


def center_text(screen, text, center, text_font, color=WHITE, shadow=False):
    surface = text_font.render(str(text), True, color)
    rect = surface.get_rect(center=center)
    if shadow:
        shadow_surface = text_font.render(str(text), True, (15, 18, 38))
        screen.blit(shadow_surface, rect.move(2, 3))
    screen.blit(surface, rect)
    return rect


def fit_font(text, max_width, max_size, min_size=14):
    size = max_size
    while size > min_size:
        f = make_font(size)
        if f.size(str(text))[0] <= max_width:
            return f
        size -= 1
    return make_font(min_size)


def wrap_text(text, text_font, max_width):
    lines = []
    current = ""
    for ch in str(text):
        cand = current + ch
        if current and text_font.size(cand)[0] > max_width:
            lines.append(current)
            current = ch
        else:
            current = cand
    if current:
        lines.append(current)
    return lines or [""]


def draw_wrapped_text(screen, text, rect, text_font, color=INK, line_gap=6, max_lines=None):
    lines = wrap_text(text, text_font, rect.width)
    if max_lines is not None:
        lines = lines[:max_lines]
    line_height = text_font.get_linesize() + line_gap
    for i, line in enumerate(lines):
        draw_text(screen, line, (rect.x, rect.y + i * line_height), text_font, color)
    return len(lines), line_height


def draw_fitted_text(screen, text, rect, max_size, color=INK, min_size=12, shadow=False, align="left"):
    rect = pygame.Rect(rect)
    text_font = fit_font(text, max(1, rect.width), max_size, min_size)
    if align == "center":
        target = text_font.render(str(text), True, color)
        pos = target.get_rect(center=rect.center).topleft
    else:
        pos = (rect.x, rect.y + max(0, (rect.height - text_font.get_linesize()) // 2))
    return draw_text(screen, text, pos, text_font, color, shadow)


def draw_fitted_center(screen, text, center, max_width, max_size, color=WHITE, min_size=12, shadow=False):
    text_font = fit_font(text, max_width, max_size, min_size)
    return center_text(screen, text, center, text_font, color, shadow)


# ============== 按钮控件 ==============
class Button:
    """简单按钮：绘制 + 命中"""

    def __init__(self, rect, text, on_click=None,
                 fill=(35, 35, 68), fill_hover=(64, 58, 98),
                 border=(248, 203, 170), color=WHITE, radius=10,
                 font_size=20, shadow=True, tag=None):
        self.rect = pygame.Rect(rect)
        self.text = text
        self.on_click = on_click
        self.fill = fill
        self.fill_hover = fill_hover
        self.border = border
        self.color = color
        self.radius = radius
        self.font_size = font_size
        self.shadow = shadow
        self.hover = False
        self.tag = tag
        self.enabled = True

    def update_mouse(self, mouse_pos):
        self.hover = self.enabled and self.rect.collidepoint(mouse_pos)

    def handle_click(self, mouse_pos):
        if self.enabled and self.rect.collidepoint(mouse_pos):
            if self.on_click:
                self.on_click(self)
            return True
        return False

    def draw(self, screen):
        fill = self.fill if (not self.hover or not self.enabled) else self.fill_hover
        if not self.enabled:
            fill = (60, 60, 80)
        draw_panel(screen, self.rect, fill=fill, border=self.border,
                   radius=self.radius, shadow=self.shadow)
        draw_fitted_text(screen, self.text,
                         (self.rect.x, self.rect.y, self.rect.width, self.rect.height),
                         self.font_size, self.color, 12, align="center")


def make_bottom_bar(screen_width, y, labels_and_callbacks, height=BTN_HEIGHT,
                    gap=8, left_margin=12):
    """生成一排底部按钮，自动分布在底部左侧"""
    buttons = []
    x = left_margin
    for label, cb in labels_and_callbacks:
        f = make_font(18)
        text_w = f.size(label)[0]
        w = text_w + 2 * BTN_PADDING_X
        rect = (x, y, w, height)
        buttons.append(Button(rect, label, cb, font_size=18))
        x += w + gap
        if x > screen_width - 12:
            break
    return buttons


# ============== 场景层级小字（左上） ==============
def draw_scene_layer(screen, text, padding=(14, 14), width=None):
    f = make_font(16)
    surf = f.render(text, True, WHITE)
    w = width or max(220, surf.get_width() + 32)
    rect = pygame.Rect(padding[0], padding[1], w, 30)
    draw_panel(screen, rect, (24, 30, 58, 180), GOLD, radius=8, shadow=False)
    draw_text(screen, text, (padding[0] + 12, padding[1] + 6), f, WHITE)


# ============== 数值面板（右上，按C键显示/隐藏） ==============
def draw_stats_panel(screen, stats, visible, top_right=(SCREEN_WIDTH - 14, 14), width=260):
    # 未解锁或未按 C 时什么也不显示，避免干扰主画面
    if not visible or not stats.enabled:
        return
    line_h = 28
    n = len(stats.stats)
    h = line_h * (n + 1) + 16
    rect = pygame.Rect(top_right[0] - width, top_right[1], width, h)
    draw_panel(screen, rect, (252, 247, 239, 235), GOLD, radius=12)
    title_rect = pygame.Rect(rect.x + 12, rect.y + 8, rect.width - 24, 24)
    draw_fitted_text(screen, "玩家数值", title_rect, 20, INK, 14, align="center")
    y = rect.y + 36
    for key, entry in stats.stats.items():
        name = entry.get("name", key)
        val = entry.get("value", 0)
        mx = entry.get("max")
        if mx:
            text = f"{name}  {val}/{mx}"
            # 进度条
            bar_rect = pygame.Rect(rect.x + 160, y + 6, 84, 14)
            pygame.draw.rect(screen, (220, 220, 230), bar_rect, border_radius=4)
            fill_w = max(0, min(84, int(84 * (val / mx))))
            if fill_w:
                fill_rect = pygame.Rect(bar_rect.x, bar_rect.y, fill_w, bar_rect.height)
                color = RED if "hp" in key.lower() else MINT if "体力" in name or "stamina" in key.lower() else BLUE
                pygame.draw.rect(screen, color, fill_rect, border_radius=4)
        else:
            text = f"{name}  {val}"
        draw_fitted_text(screen, text, (rect.x + 12, y, 140, line_h - 6), 16, INK, 12)
        y += line_h


# ============== 背包面板（按B键显示/隐藏） ==============
def draw_inventory_panel(screen, inventory, visible,
                          top_left=(20, 110), width=320):
    """4 格背包：上衣兜 2 格（上排）+ 裤兜 2 格（下排）。

    与 stats 联动：只有 inventory.enabled=True 且按 B 后才显示。
    未解锁或未按 B 时什么也不显示，避免干扰主画面。
    """
    if not visible or not inventory.enabled:
        return

    slot_w = (width - 14 * 2 - 12) // 2   # 两格 + 中间 12 间隔
    slot_h = 96
    gap = 12
    pad_x, pad_y = 14, 14
    title_h = 36
    label_h = 16
    h = title_h + pad_y + 2 * slot_h + gap + label_h + pad_y
    rect = pygame.Rect(top_left[0], top_left[1], width, h)
    draw_panel(screen, rect, (252, 247, 239, 235), GOLD, radius=12)
    title_rect = pygame.Rect(rect.x + 12, rect.y + 8, rect.width - 24, 24)
    draw_fitted_text(screen, "背包", title_rect, 20, INK, 14, align="center")

    upper_y = rect.y + title_h + pad_y
    lower_y = upper_y + slot_h + gap
    start_x = rect.x + pad_x

    slot_positions = [
        ("upper_1", "上衣兜 · 左", start_x,            upper_y),
        ("upper_2", "上衣兜 · 右", start_x + slot_w + gap, upper_y),
        ("lower_1", "裤兜 · 左",   start_x,            lower_y),
        ("lower_2", "裤兜 · 右",   start_x + slot_w + gap, lower_y),
    ]
    for slot_id, label, sx, sy in slot_positions:
        slot_rect = pygame.Rect(sx, sy, slot_w, slot_h)
        item = inventory.slots.get(slot_id)
        bg_color = (235, 220, 200) if item else (218, 208, 192)
        pygame.draw.rect(screen, bg_color, slot_rect, border_radius=6)
        pygame.draw.rect(screen, (180, 150, 110), slot_rect, 2, border_radius=6)
        # 格子名小标签
        f_lbl = make_font(11)
        draw_text(screen, label, (sx + 4, sy + 2), f_lbl, (110, 90, 70))
        if item:
            name = str(item.get("name", "?"))
            # 物品名（自动缩字号）
            f_item = fit_font(name, slot_w - 10, 18, 12)
            draw_fitted_center(screen, name,
                               (slot_rect.centerx, slot_rect.centery - 8),
                               slot_w - 8, 18, INK, 11)
            # 等级标签（若有）
            level = item.get("level")
            if level:
                f_lvl = make_font(13)
                lvl_color = GOLD if level in ("高级", "进阶", "金色") else MUTED
                lvl_surf = f_lvl.render(f"[{level}]", True, lvl_color)
                screen.blit(lvl_surf,
                            (slot_rect.centerx - lvl_surf.get_width() // 2,
                             slot_rect.bottom - 20))
        else:
            # 空格提示
            f_empty = make_font(12)
            empty_surf = f_empty.render("— 空 —", True, (160, 150, 140))
            screen.blit(empty_surf,
                        (slot_rect.centerx - empty_surf.get_width() // 2,
                         slot_rect.centery - 6))


# ============== 对话选项按钮 ==============
def draw_choice_button(screen, index, option_text, rect, selected, font_size=22):
    if selected:
        draw_panel(screen, rect, (61, 49, 88), (255, 205, 165), radius=10, shadow=False)
    else:
        draw_panel(screen, rect, (40, 44, 78), (180, 160, 200), radius=10, shadow=False)
    text = f"{index + 1}. {option_text}"
    draw_wrapped_text(screen, text,
                      pygame.Rect(rect.x + 14, rect.y + 8, rect.width - 28, rect.height - 16),
                      fit_font(text, rect.width - 28, font_size, 14),
                      WHITE if selected else (230, 225, 240), line_gap=3)
