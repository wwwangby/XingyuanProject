# scenes/editor_scene.py
"""前端编辑工具：角色图片修改、尺寸调整、预览。

功能：
  - 浏览本地图片文件替换角色立绘
  - 实时预览角色在地图中的效果
  - 调整角色宽高
  - 恢复默认
  - 保存设置
"""
from __future__ import annotations
import os
import shutil
import json
import pygame
from scenes.base_scene import BaseScene
from settings import (
    SCREEN_WIDTH, SCREEN_HEIGHT, BASE_DIR,
    INK, WHITE, PANEL, PINK, PINK_DARK, GOLD, MINT, MUTED, NIGHT, NIGHT_LIGHT,
)
from ui_theme import (
    Button, draw_gradient, draw_panel, draw_fitted_text,
    draw_fitted_center, font, draw_text,
)
import sprites.player as player_module


PLAYER_IMG_PATH = os.path.join(BASE_DIR, "sprites", "player.jpg")
EDITOR_CFG_PATH = os.path.join(BASE_DIR, "data", "editor_config.json")


def _load_editor_cfg():
    """加载编辑器配置（角色宽高等）。"""
    default = {"player_width": 48, "player_height": 64}
    try:
        with open(EDITOR_CFG_PATH, encoding="utf-8") as f:
            cfg = json.load(f)
            default.update(cfg)
    except (OSError, json.JSONDecodeError):
        pass
    return default


def _save_editor_cfg(cfg):
    os.makedirs(os.path.dirname(EDITOR_CFG_PATH), exist_ok=True)
    with open(EDITOR_CFG_PATH, "w", encoding="utf-8") as f:
        json.dump(cfg, f, ensure_ascii=False, indent=2)


def _pick_image_file():
    """用 tkinter 弹出文件选择对话框，返回选中路径或 None。"""
    try:
        import tkinter as tk
        from tkinter import filedialog
        root = tk.Tk()
        root.withdraw()
        root.attributes("-topmost", True)
        path = filedialog.askopenfilename(
            title="选择角色图片",
            filetypes=[
                ("图片文件", "*.png *.jpg *.jpeg *.bmp *.gif *.webp"),
                ("所有文件", "*.*"),
            ],
        )
        root.destroy()
        return path if path else None
    except Exception:
        return None


class EditorScene(BaseScene):
    """前端编辑工具主场景。"""

    def __init__(self, game_state, content=None, global_ctx=None, **kwargs):
        super().__init__(game_state, global_ctx=global_ctx)
        self.content = content
        self.cfg = _load_editor_cfg()
        self.p_width = self.cfg.get("player_width", 48)
        self.p_height = self.cfg.get("player_height", 64)
        self.preview_image = None
        self.preview_error = ""
        self.status_msg = ""
        self._load_preview()

        # UI 按钮
        btn_y = SCREEN_HEIGHT - 80
        self.buttons = [
            Button((140, btn_y, 200, 50), "选择图片", self._on_pick_image,
                   font_size=20, fill=PINK, hover_fill=PINK_DARK),
            Button((380, btn_y, 160, 50), "恢复默认", self._on_reset,
                   font_size=18, fill=MUTED, hover_fill=(160, 160, 180)),
            Button(SCREEN_WIDTH - 360, btn_y, 160, 50, "保存并返回",
                   self._on_save, font_size=18, fill=(80, 200, 120), hover_fill=(100, 220, 140)),
            Button(SCREEN_WIDTH - 170, btn_y, 120, 50, "取消",
                   self._on_cancel, font_size=18, fill=(200, 80, 80), hover_fill=(220, 100, 100)),
        ]
        # 尺寸调整按钮
        self.size_buttons = [
            Button((700, 300, 50, 40), "←", lambda btn: self._adjust_width(-4),
                   font_size=20, fill=NIGHT_LIGHT),
            Button((860, 300, 50, 40), "→", lambda btn: self._adjust_width(4),
                   font_size=20, fill=NIGHT_LIGHT),
            Button((700, 370, 50, 40), "←", lambda btn: self._adjust_height(-4),
                   font_size=20, fill=NIGHT_LIGHT),
            Button((860, 370, 50, 40), "→", lambda btn: self._adjust_height(4),
                   font_size=20, fill=NIGHT_LIGHT),
        ]

        self.pressed_keys = set()
        self.small_font = font(16)
        self.title_font = font(36)

    # -------------- 图片加载 --------------
    def _load_preview(self):
        """从 player.jpg 加载预览图。"""
        self.preview_error = ""
        try:
            img = pygame.image.load(PLAYER_IMG_PATH)
            orig_w, orig_h = img.get_size()
            ratio = self.p_width / max(1, orig_w)
            target_h = max(self.p_height // 2, int(orig_h * ratio))
            self.preview_image = pygame.transform.smoothscale(img, (self.p_width, target_h))
            self.preview_actual_h = target_h
        except Exception as e:
            self.preview_image = None
            self.preview_error = f"加载失败: {e}"

    # -------------- 按钮回调 --------------
    def _on_pick_image(self, _btn):
        path = _pick_image_file()
        if not path:
            self.status_msg = "未选择文件"
            return
        try:
            # 复制到 sprites/player.jpg
            ext = os.path.splitext(path)[1].lower()
            if ext in (".jpg", ".jpeg", ".png", ".bmp", ".gif", ".webp"):
                shutil.copy2(path, PLAYER_IMG_PATH)
                self._load_preview()
                self.status_msg = f"已替换: {os.path.basename(path)}"
            else:
                self.status_msg = "不支持的格式"
        except Exception as e:
            self.status_msg = f"替换失败: {e}"

    def _on_reset(self, _btn):
        # 恢复默认尺寸
        self.p_width = 48
        self.p_height = 64
        self._load_preview()
        self.status_msg = "已恢复默认尺寸"

    def _on_save(self, _btn):
        self.cfg["player_width"] = self.p_width
        self.cfg["player_height"] = self.p_height
        _save_editor_cfg(self.cfg)
        # 同步到 Player 类
        player_module.Player.WIDTH = self.p_width
        player_module.Player.HEIGHT = self.p_height
        self.status_msg = "已保存"
        self.switch_to("title")

    def _on_cancel(self, _btn):
        self.switch_to("title")

    def _adjust_width(self, delta):
        self.p_width = max(16, min(200, self.p_width + delta))
        self._load_preview()

    def _adjust_height(self, delta):
        self.p_height = max(16, min(300, self.p_height + delta))
        self._load_preview()

    # -------------- 事件 --------------
    def handle_events(self, events):
        mouse_pos = pygame.mouse.get_pos()
        for btn in self.buttons + self.size_buttons:
            btn.update_mouse(mouse_pos)

        for event in events:
            if event.type == pygame.KEYDOWN:
                if event.key == pygame.K_ESCAPE:
                    self.switch_to("title")
                    return
            elif event.type == pygame.MOUSEBUTTONDOWN and event.button == 1:
                for btn in self.buttons + self.size_buttons:
                    if btn.handle_click(event.pos):
                        break

    def update(self):
        pass

    # -------------- 绘制 --------------
    def draw(self, screen):
        draw_gradient(screen, NIGHT, (40, 50, 90))

        # 标题
        draw_panel(screen, (0, 0, SCREEN_WIDTH, 70), fill=(28, 35, 60), border=None, radius=0, shadow=False)
        draw_fitted_center(screen, "角色编辑器", (SCREEN_WIDTH // 2, 35), 400, 36, WHITE, 20)

        # 左侧预览区
        preview_panel = pygame.Rect(60, 100, 480, 500)
        draw_panel(screen, preview_panel, fill=(30, 38, 58), border=(60, 80, 120), radius=16, shadow=False)
        draw_fitted_text(screen, "角色预览", (80, 115, 200, 30), 22, WHITE, 14)

        if self.preview_image:
            preview_rect = self.preview_image.get_rect()
            preview_rect.center = (preview_panel.centerx, preview_panel.centery + 20)
            # 棋盘格背景
            grid_size = 20
            for gy in range(0, preview_rect.height + grid_size, grid_size):
                for gx in range(0, preview_rect.width + grid_size, grid_size):
                    shade = 40 if (gy // grid_size + gx // grid_size) % 2 == 0 else 50
                    pygame.draw.rect(screen, (shade, shade, shade + 10),
                                     (preview_rect.x + gx, preview_rect.y + gy,
                                      min(grid_size, preview_rect.width - gx),
                                      min(grid_size, preview_rect.height - gy)))
            screen.blit(self.preview_image, preview_rect)
            pygame.draw.rect(screen, GOLD, preview_rect, 2)
            draw_fitted_center(screen, f"{self.p_width} x {self.preview_actual_h}",
                               (preview_panel.centerx, preview_panel.bottom - 25),
                               200, 18, MUTED, 14)
        elif self.preview_error:
            draw_fitted_center(screen, self.preview_error,
                               (preview_panel.centerx, preview_panel.centery),
                               400, 20, (220, 100, 100), 14)
        else:
            draw_fitted_center(screen, "无图片",
                               (preview_panel.centerx, preview_panel.centery),
                               200, 20, MUTED, 14)

        # 右侧设置区
        settings_panel = pygame.Rect(600, 100, 620, 500)
        draw_panel(screen, settings_panel, fill=(30, 38, 58), border=(60, 80, 120), radius=16, shadow=False)
        draw_fitted_text(screen, "角色设置", (620, 115, 200, 30), 22, WHITE, 14)

        # 宽度
        draw_fitted_text(screen, "宽度 (WIDTH)", (620, 260, 120, 40), 18, MUTED, 12)
        w_label = font(28).render(str(self.p_width), True, GOLD)
        screen.blit(w_label, (790, 260))
        # 高度
        draw_fitted_text(screen, "高度 (HEIGHT)", (620, 330, 120, 40), 18, MUTED, 12)
        h_label = font(28).render(str(self.p_height), True, GOLD)
        screen.blit(h_label, (790, 330))

        # 文件信息
        info_y = 440
        draw_fitted_text(screen, "当前图片:", (620, info_y, 100, 24), 16, MUTED, 12)
        img_name = os.path.basename(PLAYER_IMG_PATH) if os.path.exists(PLAYER_IMG_PATH) else "(无)"
        draw_fitted_text(screen, img_name, (730, info_y, 300, 24), 16, WHITE, 12)

        exists = os.path.exists(PLAYER_IMG_PATH)
        size_str = f"{os.path.getsize(PLAYER_IMG_PATH) // 1024}KB" if exists else "N/A"
        draw_fitted_text(screen, f"文件大小: {size_str}", (620, info_y + 30, 200, 24), 16, MUTED, 12)

        # 状态消息
        if self.status_msg:
            draw_fitted_center(screen, self.status_msg,
                               (settings_panel.centerx, settings_panel.bottom - 30),
                               400, 18, MINT, 14)

        # 提示
        draw_fitted_text(screen, "提示: 选择图片后自动替换，保存后生效。ESC 取消",
                         (620, 530, 580, 24), 14, MUTED, 10)

        # 按钮
        for btn in self.buttons + self.size_buttons:
            btn.draw(screen)

        # 底部操作说明
        hint_y = SCREEN_HEIGHT - 25
        draw_fitted_center(screen, "鼠标点击操作  ·  ESC 返回标题",
                           (SCREEN_WIDTH // 2, hint_y), 500, 16, MUTED, 12)
