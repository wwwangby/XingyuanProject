# scenes/overlays.py — 全局 overlay 场景：开场动画 / 标题 / 存档 / 读档 / 设置
"""
统一把开场动画、标题界面、存档、读档、设置四个 overlay 场景放在这里。
这些都是全局功能，负责主程序调度全局。
"""
from __future__ import annotations
import pygame
from scenes.base_scene import BaseScene
from settings import (
    SCREEN_HEIGHT, SCREEN_WIDTH, make_font, WHITE, INK, GOLD, PINK, MINT,
    FONT_TITLE, FONT_H1, FONT_H2, FONT_BODY, BTN_HEIGHT, MAX_SAVE_SLOTS,
)
from ui_theme import (
    draw_gradient, draw_panel, draw_fitted_text, draw_fitted_center,
    Button, fit_font, wrap_text, draw_text, draw_scene_layer,
)
from save_manager import SaveManager, SettingsStore, DEFAULT_SETTINGS


# ================================================================
# 1. OpeningScene — 开场动画（厂牌 + 游玩提示，渐显渐隐）
# ================================================================
class OpeningScene(BaseScene):
    """
    阶段：
      0-90 帧：黑 → 渐显厂牌文字
      90-210 帧：停留
      210-300：淡出
      300-420：第二张提示画面渐显
      ...循环...
      全部结束后自动切到标题场景。
    """
    STEPS = [
        {"duration": 300, "title": "星缘制作组", "subtitle": "XINGYUAN STUDIO · 2026", "hint": "按任意键跳过"},
        {"duration": 260, "title": "游玩提示", "subtitle": "使用方向键或 WASD 移动 · F 或 空格 交互 · ESC 返回", "hint": "按任意键跳过"},
        {"duration": 260, "title": "提示", "subtitle": "对话中 C 键开启数值面板，底部按钮支持存档 / 读档 / 设置", "hint": "按任意键跳过"},
    ]

    def __init__(self, game_state, global_ctx=None):
        super().__init__(game_state, global_ctx=global_ctx)
        self.stage = 0
        self.frame = 0
        self.skip_requested = False

    def handle_events(self, events):
        for event in events:
            if event.type == pygame.KEYDOWN or (event.type == pygame.MOUSEBUTTONDOWN and event.button == 1):
                self.skip_requested = True

    def update(self):
        # 若已经请求切换场景或结束，就不再推进，避免 draw 中 stage 越界
        if self.next_scene is not None:
            return
        if self.stage >= len(self.STEPS):
            self.switch_to("title")
            return
        self.frame += 1
        if self.skip_requested:
            self.switch_to("title")
            return
        step = self.STEPS[self.stage]
        if self.frame >= step["duration"]:
            self.frame = 0
            self.stage += 1
            if self.stage >= len(self.STEPS):
                self.switch_to("title")

    def _alpha(self, duration):
        fade_in = duration // 3
        fade_stay = duration // 3
        # fade_out = 剩余
        if self.frame < fade_in:
            return int(255 * self.frame / max(1, fade_in))
        if self.frame < fade_in + fade_stay:
            return 255
        fade_out_start = fade_in + fade_stay
        ratio = 1 - (self.frame - fade_out_start) / max(1, duration - fade_out_start)
        return max(0, int(255 * ratio))

    def draw(self, screen):
        screen.fill((0, 0, 0))
        if self.stage >= len(self.STEPS):
            return
        step = self.STEPS[self.stage]
        alpha = self._alpha(step["duration"])
        if alpha <= 0:
            return
        title_f = make_font(FONT_TITLE)
        sub_f = make_font(FONT_H2)
        hint_f = make_font(FONT_BODY)
        title_surf = title_f.render(step["title"], True, (255, 240, 210))
        sub_surf = sub_f.render(step["subtitle"], True, (230, 210, 230))
        hint_surf = hint_f.render(step["hint"], True, (180, 180, 200))
        title_surf.set_alpha(alpha)
        sub_surf.set_alpha(alpha)
        hint_surf.set_alpha(alpha)
        screen.blit(title_surf, title_surf.get_rect(center=(SCREEN_WIDTH // 2, SCREEN_HEIGHT // 2 - 60)).topleft)
        screen.blit(sub_surf, sub_surf.get_rect(center=(SCREEN_WIDTH // 2, SCREEN_HEIGHT // 2 + 10)).topleft)
        screen.blit(hint_surf, hint_surf.get_rect(center=(SCREEN_WIDTH // 2, SCREEN_HEIGHT - 80)).topleft)


# ================================================================
# 2. TitleScene — 标题界面（任意键 + 右侧文字按钮：新游戏/读档/设置/退出）
# ================================================================
class TitleScene(BaseScene):
    def __init__(self, game_state, global_ctx=None, save_manager: SaveManager = None,
                 settings_store: SettingsStore = None):
        super().__init__(game_state, global_ctx=global_ctx)
        self.save_manager = save_manager or SaveManager()
        self.settings_store = settings_store or SettingsStore()

        # 右侧四个按钮
        btn_w, btn_h = 200, 46
        x = SCREEN_WIDTH - btn_w - 80
        def mk(btn_id):
            return pygame.Rect(x, 0, btn_w, btn_h)
        self.buttons = [
            Button(mk(0), "新游戏", self._on_new_game, font_size=22),
            Button(mk(0), "读档",   self._on_load, font_size=22),
            Button(mk(0), "设置",   self._on_settings, font_size=22),
            Button(mk(0), "退出",   self._on_quit, font_size=22),
        ]
        y = SCREEN_HEIGHT // 2 - 2 * (btn_h + 14)
        for b in self.buttons:
            b.rect.y = y
            y += btn_h + 14

    def _on_new_game(self, _btn):
        """新游戏：清空所有实时状态 + 删除 latest.json，避免按任意键又读旧档。"""
        self.game_state.reset_for_new_game()
        # 清最新档：下次按任意键会走新游戏流程
        try:
            if self.save_manager.has_latest():
                self.save_manager.latest_path.unlink()
        except OSError:
            pass
        self.switch_to("chapter", chapter_id="prologue", return_map_id="campus_main")

    def _on_load(self, _btn):
        self.switch_to("overlay_load", from_scene="title")

    def _on_settings(self, _btn):
        self.switch_to("overlay_settings", from_scene="title")

    def _on_quit(self, _btn):
        self.request_quit()

    def handle_events(self, events):
        mouse_pos = pygame.mouse.get_pos()
        for event in events:
            if event.type == pygame.KEYDOWN:
                if event.key == pygame.K_ESCAPE:
                    # 标题 ESC 即退出
                    self.request_quit()
                    return
                # 按 N / Ctrl+N：强制新游戏（忽略 latest 存档）
                if event.key == pygame.K_n:
                    self.game_state.reset_for_new_game()
                    try:
                        if self.save_manager.has_latest():
                            self.save_manager.latest_path.unlink()
                    except OSError:
                        pass
                    self.switch_to("chapter", chapter_id="prologue", return_map_id="campus_main")
                    return
                # 其它任意键：有存档 → 读最新档；无存档 → 新游戏
                #   latest.json 结构：{"summary":..., "realtime": GameState.snapshot_realtime(), "progress":...}
                #   读取时直接恢复 realtime 字段（位置、已触发触发器、数值、flags），再按 current_scene 跳转
                if self.save_manager.has_latest():
                    snap = self.save_manager.load_latest() or {}
                    realtime = snap.get("realtime", {}) or {}
                    # 容错：latest 如果损坏或 realtime 为空 → 当新游戏
                    if not realtime:
                        self.game_state.reset_for_new_game()
                        self.switch_to("chapter", chapter_id="prologue", return_map_id="campus_main")
                        return
                    self.game_state.restore_realtime(realtime)
                    # 一致性修复：若 trig_enable_stats 已被"已触发"记录，但数值面板没被启用（可能是旧存档、
                    # 状态中途出错或 action 未真正执行），则清掉该记录让玩家重新触发拾取
                    if ("trig_enable_stats" in self.game_state.triggered_ids
                            and not self.game_state.stats.enabled):
                        self.game_state.triggered_ids.discard("trig_enable_stats")
                    # 按 current_scene 恢复（chapter → 回到对应节点；minigame → 重新开一局；map → 切回对应地图）
                    self._restore_from_latest(realtime)
                else:
                    self.game_state.reset_for_new_game()
                    self.switch_to("chapter", chapter_id="prologue", return_map_id="campus_main")
            elif event.type == pygame.MOUSEMOTION:
                for b in self.buttons:
                    b.update_mouse(mouse_pos)
            elif event.type == pygame.MOUSEBUTTONDOWN and event.button == 1:
                for b in self.buttons:
                    if b.handle_click(mouse_pos):
                        return

    def _restore_from_latest(self, realtime):
        """根据 latest.realtime.current_scene 跳回对应场景（读档或按任意键继续入口）。"""
        scene = realtime.get("current_scene", "map")
        if scene == "chapter":
            # 对话：恢复章节ID + 节点ID，return_map_id 用存档时的 current_map_id
            cid = realtime.get("chapter_progress", {}).get("chapter_id", "prologue")
            node = realtime.get("chapter_progress", {}).get("node_id")
            mid = realtime.get("current_map_id") or "campus_main"
            self.switch_to("chapter", chapter_id=cid, return_map_id=mid, start_node=node)
        elif scene == "minigame":
            # 小游戏：无法精确恢复到中间帧，直接重开一局（minigame 的 save 为“结束后返回该地图”语义）
            mid = realtime.get("chapter_progress", {}).get("minigame_id", "catch")
            mp = realtime.get("current_map_id") or "campus_main"
            self.switch_to("minigame", minigame_id=mid, return_map_id=mp)
        else:  # map
            mid = realtime.get("current_map_id") or "campus_main"
            self.switch_to("map", map_id=mid, returning=True)

    def update(self):
        pass

    def draw(self, screen):
        draw_gradient(screen, (18, 24, 56), (104, 63, 105))
        # 星空装饰
        stars = ((74, 92, 2), (264, 178, 1), (478, 68, 2), (684, 114, 2),
                 (742, 262, 1), (592, 48, 1), (468, 250, 2), (360, 34, 1))
        for x, y, r in stars:
            pygame.draw.circle(screen, (255, 229, 180), (x, y), r)
        pygame.draw.circle(screen, (255, 224, 173), (SCREEN_WIDTH - 198, 156), 78)
        pygame.draw.circle(screen, (72, 51, 91), (SCREEN_WIDTH - 166, 128), 70)
        pygame.draw.arc(screen, (255, 205, 150), (SCREEN_WIDTH - 290, 40, 200, 200), 0.4, 2.4, 2)
        # Logo & 副标题
        draw_fitted_center(screen, "星   缘", (SCREEN_WIDTH // 2 - 120, 200), 480, 108, WHITE, 40, True)
        draw_fitted_center(screen, "一段关于相遇与选择的校园故事",
                           (SCREEN_WIDTH // 2 - 120, 280), 560, 28, (255, 220, 198), 18)
        draw_fitted_center(screen, "按任意键开始 / 读最新档   ·   按 N 强制新游戏",
                           (SCREEN_WIDTH // 2 - 120, SCREEN_HEIGHT - 180), 620, 24, GOLD, 14)
        draw_fitted_center(screen, "XINGYUAN  ·  PROLOGUE",
                           (SCREEN_WIDTH // 2, SCREEN_HEIGHT - 52), SCREEN_WIDTH - 40, 18, (222, 196, 208))
        for b in self.buttons:
            b.draw(screen)


# ================================================================
# 3. OverlaySave — 存档界面
# ================================================================
class OverlaySave(BaseScene):
    def __init__(self, game_state, global_ctx=None, save_manager=None, from_scene="map"):
        super().__init__(game_state, global_ctx=global_ctx)
        self.save_manager = save_manager or SaveManager()
        self.from_scene = from_scene
        self.slots = self.save_manager.list_slots()
        self.buttons = []
        self._build()

    def _build(self):
        card_w, card_h = 560, 88
        start_x = (SCREEN_WIDTH - card_w) // 2
        start_y = 110
        for slot in self.slots:
            rect = pygame.Rect(start_x, start_y, card_w, card_h)
            slot_num = slot["index"]
            btn_save = Button(pygame.Rect(rect.right - 170, rect.y + 16, 150, 30),
                              "保存到此", self._save_handler, font_size=16)
            btn_save.tag = slot_num
            btn_del = Button(pygame.Rect(rect.right - 170, rect.y + 48, 150, 30),
                             "删除", self._del_handler, font_size=16,
                             fill=(90, 50, 60))
            btn_del.tag = slot_num
            slot["_rect"] = rect
            slot["_btn_save"] = btn_save
            slot["_btn_del"] = btn_del
            self.buttons.extend([btn_save, btn_del])
            start_y += card_h + 10
        # 顶部返回
        self.btn_back = Button(pygame.Rect(20, 20, 140, 38),
                               "返回", self._back, font_size=18)

    def _save_handler(self, btn):
        slot_idx = btn.tag
        realtime = self.game_state.snapshot_realtime()
        snap = {
            "summary": f"{realtime.get('current_scene')} · {realtime.get('current_map_id','')}",
            "realtime": realtime,
            "progress": {
                "chapter": realtime.get("chapter_progress", {}),
                "flags": realtime.get("flags", {}),
            }
        }
        self.save_manager.save_slot(slot_idx, snap)
        # 顺便保存“最新档”
        self.save_manager.save_latest(snap)
        # 重新读取槽位并重绘按钮——否则 list_slots 返回的新 dict 没有 _rect/_btn_save/_btn_del，draw 会 KeyError
        self.slots = self.save_manager.list_slots()
        self.buttons = []
        self._build()

    def _del_handler(self, btn):
        self.save_manager.delete_slot(btn.tag)
        self.slots = self.save_manager.list_slots()
        self.buttons = []
        self._build()

    def _back(self, _btn=None):
        # 回到之前场景；若 from_scene 是 title 就回 title，否则根据 from_scene 还原（这里统一 title / map 选择）
        if self.from_scene == "title":
            self.switch_to("title")
        else:
            mid = self.game_state.current_map_id or "campus_main"
            self.switch_to("map", map_id=mid, returning=True)

    def handle_events(self, events):
        mouse_pos = pygame.mouse.get_pos()
        for event in events:
            if event.type == pygame.KEYDOWN and event.key == pygame.K_ESCAPE:
                self._back()
            elif event.type == pygame.MOUSEMOTION:
                for b in self.buttons:
                    b.update_mouse(mouse_pos)
                self.btn_back.update_mouse(mouse_pos)
            elif event.type == pygame.MOUSEBUTTONDOWN and event.button == 1:
                if self.btn_back.handle_click(mouse_pos):
                    return
                for b in self.buttons:
                    if b.handle_click(mouse_pos):
                        # 保存或删除后回到当前界面
                        return

    def update(self):
        pass

    def draw(self, screen):
        draw_gradient(screen, (22, 28, 58), (52, 38, 78))
        draw_fitted_center(screen, "存档 · Save", (SCREEN_WIDTH // 2, 56), 640, 42, WHITE)
        self.btn_back.draw(screen)
        for slot in self.slots:
            rect = slot["_rect"]
            draw_panel(screen, rect, (30, 36, 68), (248, 203, 170), radius=12)
            title = slot["title"] if slot["exists"] else f"存档槽 {slot['index']}  ·  空"
            draw_fitted_text(screen, title, (rect.x + 16, rect.y + 10, rect.width - 200, 28), 22, WHITE, 14)
            sub = slot["timestamp"] or ""
            if slot["exists"] and slot["scene"]:
                sub += f"   {slot['scene']}"
            draw_fitted_text(screen, sub, (rect.x + 16, rect.y + 44, rect.width - 200, 24), 16, (230, 220, 235), 12)
            slot["_btn_save"].draw(screen)
            slot["_btn_del"].draw(screen)


# ================================================================
# 4. OverlayLoad — 读档界面
# ================================================================
class OverlayLoad(BaseScene):
    def __init__(self, game_state, global_ctx=None, save_manager=None, from_scene="map"):
        super().__init__(game_state, global_ctx=global_ctx)
        self.save_manager = save_manager or SaveManager()
        self.from_scene = from_scene
        self.slots = self.save_manager.list_slots()
        self.buttons = []
        self._build()

    def _build(self):
        card_w, card_h = 560, 88
        start_x = (SCREEN_WIDTH - card_w) // 2
        start_y = 110
        for slot in self.slots:
            rect = pygame.Rect(start_x, start_y, card_w, card_h)
            slot_num = slot["index"]
            btn_load = Button(pygame.Rect(rect.right - 170, rect.y + 16, 150, 30),
                              "读取", self._load_handler, font_size=16)
            btn_load.tag = slot_num
            btn_del = Button(pygame.Rect(rect.right - 170, rect.y + 48, 150, 30),
                             "删除", self._del_handler, font_size=16,
                             fill=(90, 50, 60))
            btn_del.tag = slot_num
            slot["_rect"] = rect
            slot["_btn_load"] = btn_load
            slot["_btn_del"] = btn_del
            self.buttons.extend([btn_load, btn_del])
            start_y += card_h + 10
        self.btn_back = Button(pygame.Rect(20, 20, 140, 38),
                               "返回", self._back, font_size=18)

    def _load_handler(self, btn):
        snap = self.save_manager.load_slot(btn.tag)
        if not snap:
            return
        self.game_state.restore_realtime(snap.get("realtime", {}))
        # 一致性修复：身份牌已"记录已触发"但 stats 未解锁 → 清记录让玩家重试
        if ("trig_enable_stats" in self.game_state.triggered_ids
                and not self.game_state.stats.enabled):
            self.game_state.triggered_ids.discard("trig_enable_stats")
        self.save_manager.save_latest(snap)  # 读档同时更新最新档
        # 根据恢复到的场景跳转
        rt = snap.get("realtime", {})
        cur = rt.get("current_scene", "map")
        if cur == "chapter":
            cid = rt.get("chapter_progress", {}).get("chapter_id", "prologue")
            node = rt.get("chapter_progress", {}).get("node_id")
            mid = rt.get("current_map_id") or "campus_main"
            self.switch_to("chapter", chapter_id=cid, return_map_id=mid, start_node=node)
        elif cur == "minigame":
            mid = rt.get("chapter_progress", {}).get("minigame_id", "catch")
            mp = rt.get("current_map_id") or "campus_main"
            self.switch_to("minigame", minigame_id=mid, return_map_id=mp)
        else:
            mid = rt.get("current_map_id") or "campus_main"
            self.switch_to("map", map_id=mid, returning=True)

    def _del_handler(self, btn):
        self.save_manager.delete_slot(btn.tag)
        # list_slots 每次都返回全新 dict，必须重跑 _build 来重新绑定 _rect/_btn_load/_btn_del
        self.slots = self.save_manager.list_slots()
        self.buttons = []
        self._build()

    def _back(self, _btn=None):
        if self.from_scene == "title":
            self.switch_to("title")
        else:
            mid = self.game_state.current_map_id or "campus_main"
            self.switch_to("map", map_id=mid, returning=True)

    def handle_events(self, events):
        mouse_pos = pygame.mouse.get_pos()
        for event in events:
            if event.type == pygame.KEYDOWN and event.key == pygame.K_ESCAPE:
                self._back()
            elif event.type == pygame.MOUSEMOTION:
                for b in self.buttons:
                    b.update_mouse(mouse_pos)
                self.btn_back.update_mouse(mouse_pos)
            elif event.type == pygame.MOUSEBUTTONDOWN and event.button == 1:
                if self.btn_back.handle_click(mouse_pos):
                    return
                for b in self.buttons:
                    if b.handle_click(mouse_pos):
                        return

    def update(self):
        pass

    def draw(self, screen):
        draw_gradient(screen, (22, 28, 58), (52, 38, 78))
        draw_fitted_center(screen, "读档 · Load", (SCREEN_WIDTH // 2, 56), 640, 42, WHITE)
        self.btn_back.draw(screen)
        for slot in self.slots:
            rect = slot["_rect"]
            draw_panel(screen, rect, (30, 36, 68), (248, 203, 170), radius=12)
            title = slot["title"] if slot["exists"] else f"存档槽 {slot['index']}  ·  空"
            draw_fitted_text(screen, title, (rect.x + 16, rect.y + 10, rect.width - 200, 28), 22, WHITE, 14)
            sub = slot["timestamp"] or ""
            if slot["exists"] and slot["scene"]:
                sub += f"   {slot['scene']}"
            draw_fitted_text(screen, sub, (rect.x + 16, rect.y + 44, rect.width - 200, 24), 16, (230, 220, 235), 12)
            slot["_btn_load"].draw(screen)
            slot["_btn_del"].draw(screen)


# ================================================================
# 5. OverlaySettings — 设置界面（音量/文字速度/自动间隔）
# ================================================================
class OverlaySettings(BaseScene):
    def __init__(self, game_state, global_ctx=None, settings_store=None, from_scene="map"):
        super().__init__(game_state, global_ctx=global_ctx)
        self.settings_store = settings_store or SettingsStore()
        self.from_scene = from_scene
        self.btn_back = Button(pygame.Rect(20, 20, 140, 38),
                               "保存并返回", self._back, font_size=18)
        self.rows = []  # (label, key, min, max, step)
        items = [
            ("主音量",         "master_volume", 0.0, 1.0, 0.05),
            ("BGM 音量",       "bgm_volume", 0.0, 1.0, 0.05),
            ("音效音量",       "se_volume", 0.0, 1.0, 0.05),
            ("文字速度 (1~5)", "text_speed",  1,   5,   1),
            ("自动播放间隔(秒)","auto_interval", 0.5, 6.0, 0.25),
        ]
        for label, key, mn, mx, step in items:
            self.rows.append({"label": label, "key": key, "min": mn, "max": mx, "step": step})

    def _back(self, _btn=None):
        self.settings_store.save()
        if self.from_scene == "title":
            self.switch_to("title")
        else:
            mid = self.game_state.current_map_id or "campus_main"
            self.switch_to("map", map_id=mid, returning=True)

    def handle_events(self, events):
        mouse_pos = pygame.mouse.get_pos()
        for event in events:
            if event.type == pygame.KEYDOWN and event.key == pygame.K_ESCAPE:
                self._back()
            elif event.type == pygame.MOUSEMOTION:
                self.btn_back.update_mouse(mouse_pos)
            elif event.type == pygame.MOUSEBUTTONDOWN and event.button == 1:
                if self.btn_back.handle_click(mouse_pos):
                    return
                self._handle_slider_click(mouse_pos, +1 if event.button == 1 else -1)
            elif event.type == pygame.MOUSEBUTTONDOWN and event.button == 3:
                self._handle_slider_click(mouse_pos, -1)
            elif event.type == pygame.KEYDOWN:
                # 1-5 快捷键：文字速度
                if pygame.K_1 <= event.key <= pygame.K_5:
                    self.settings_store.data["text_speed"] = event.key - pygame.K_0

    def _handle_slider_click(self, mouse_pos, dir_sign):
        y = 130
        for row in self.rows:
            rect = pygame.Rect(240, y, 800, 28)
            if rect.collidepoint(mouse_pos):
                key = row["key"]
                cur = self.settings_store.data.get(key, DEFAULT_SETTINGS.get(key, 0))
                step = row["step"] * (1 if dir_sign > 0 else -1)
                new = min(row["max"], max(row["min"], cur + step))
                if isinstance(DEFAULT_SETTINGS.get(key), int):
                    new = int(round(new))
                self.settings_store.data[key] = new
                return
            y += 56

    def update(self):
        pass

    def draw(self, screen):
        draw_gradient(screen, (22, 28, 58), (52, 38, 78))
        draw_fitted_center(screen, "设置 · Settings", (SCREEN_WIDTH // 2, 56), 640, 42, WHITE)
        self.btn_back.draw(screen)
        y = 130
        for row in self.rows:
            key = row["key"]
            val = self.settings_store.data.get(key, DEFAULT_SETTINGS.get(key, 0))
            label_rect = (60, y, 180, 28)
            draw_fitted_text(screen, row["label"], label_rect, 22, WHITE, 14)
            bar_rect = pygame.Rect(240, y, 800, 28)
            draw_panel(screen, bar_rect, (40, 46, 78), (180, 160, 200), radius=8, shadow=False)
            span = row["max"] - row["min"]
            ratio = 0 if span == 0 else (val - row["min"]) / span
            fill_rect = pygame.Rect(bar_rect.x + 2, bar_rect.y + 2,
                                    max(0, int((bar_rect.width - 4) * ratio)), bar_rect.height - 4)
            pygame.draw.rect(screen, GOLD, fill_rect, border_radius=4)
            # 数值
            val_str = f"{val:.2f}" if isinstance(val, float) else f"{val}"
            draw_fitted_text(screen, val_str, (bar_rect.right + 20, y, 100, 28), 20, WHITE, 12)
            # 提示：点击加减
            draw_fitted_text(screen, "左键 +  右键 -",
                             (bar_rect.right + 20, y + 28, 140, 20), 12, (210, 210, 220), 10)
            y += 56
