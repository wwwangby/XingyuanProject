# scenes/dialogue_scene.py — 对话模块（章节公开ID）
"""
新对话模块职责：
- 章节公开ID（chapter:xxx）加载章节 JSON（新格式）。
- 逐节点显示：
    角色立绘（FileID），默认不标识则保留上一张；
    背景图 / CG（FileID），CG 时隐藏立绘；
    BGM（FileID），不标识则不变；
    文本（打字机）；
    options 分支选择；
    on_enter / on_exit / options[*].effects → action_runner。
- 左上：章节名小字；右上：数值面板（C键）。
- 底部按钮：存档、读档、播放/暂停（自动）、上一句、自动、快进、快退（-）、下一选项、上一选项、跳过（ESC）、设置。
- 章节结束时：
    若 return_map_id 存在 → 返回地图；
    若章节 next → 跳到下一 chapter:xxx；
    否则 → 返回地图或标题。
"""
from __future__ import annotations
import pygame
from scenes.base_scene import BaseScene
from settings import SCREEN_HEIGHT, SCREEN_WIDTH, make_font, WHITE, INK
from ui_theme import (
    Button, make_bottom_bar, draw_scene_layer, draw_stats_panel,
    draw_inventory_panel,
    draw_panel, draw_fitted_text, draw_fitted_center, draw_wrapped_text,
    draw_gradient, fit_font, wrap_text, draw_text, draw_choice_button,
)
from content_manager import ContentManager
from action_runner import run_actions


class DialogueScene(BaseScene):
    def __init__(self, game_state, chapter_id="prologue", content=None,
                 global_ctx=None, return_map_id=None, start_node=None,
                 return_scene=None):
        super().__init__(game_state, global_ctx=global_ctx)
        self.content = content or ContentManager()
        self.chapter_id = chapter_id
        self.chapter_data = self.content.load_chapter(chapter_id)
        self.chapter_title = self.chapter_data.get("title", chapter_id)
        self.return_map_id = return_map_id
        self.return_scene = return_scene
        self.game_state.current_scene = "chapter"
        self.game_state.chapter_progress = {
            "chapter_id": chapter_id,
            "node_id": self.chapter_data.get("start_node", "start"),
        }

        self.nodes = self.chapter_data.get("nodes", {})
        self.start_node = start_node or self.chapter_data.get("start_node", "start")
        self.current_node_id = self.start_node
        self._enter_node(self.current_node_id, effects=True)

        # 显示状态
        self.state = "typing"  # typing | full | options | ended
        self.display_text = ""
        self.char_index = 0
        self.typing_timer = 0
        _ss = self.global_ctx.get("settings_store")
        _ts = _ss.data.get("text_speed", 3) if _ss else 3
        self.text_speed_frames = max(1, 7 - int(_ts))
        self.auto = False
        self.auto_timer = 0
        self.auto_interval = float(_ss.data.get("auto_interval", 2.0)) if _ss else 2.0
        self.fast_forward = False
        self.selected_option = 0
        self.options = None
        self.stats_visible = False
        self.inventory_visible = False
        self.history: list = []  # 节点历史栈（存 node_id + 文本快照），支持上一句

        # 背景 / 立绘 / BGM 状态
        self.current_bg = None         # 背景 pygame.Surface
        self.current_bg_file_id = None
        self.current_is_cg = False
        self.current_portrait = None   # 立绘 pygame.Surface
        self.current_portrait_name = None
        self.current_bgm_name = None
        self._apply_node_display(self.current_node, first=True)
        self._build_bottom_buttons()

    # -------------- 节点 --------------
    def _node(self, node_id=None):
        return self.nodes.get(node_id or self.current_node_id, {})

    @property
    def current_node(self):
        return self._node(self.current_node_id)

    def _enter_node(self, node_id, effects=True):
        self.current_node_id = node_id
        node = self.nodes.get(node_id, {})
        self.state = "typing"
        self.display_text = ""
        self.char_index = 0
        self.options = None
        if effects:
            run_actions(self.game_state, node.get("on_enter", []))
        self.game_state.chapter_progress["node_id"] = node_id

    def _exit_node(self):
        run_actions(self.game_state, self.current_node.get("on_exit", []))

    # -------------- 立绘/背景/BGM --------------
    def _apply_node_display(self, node, first=False):
        if node is None:
            return
        # 背景
        bg_id = node.get("background")
        cg_id = node.get("cg")
        if cg_id:
            self.current_is_cg = True
            self.current_portrait = None
            self.current_portrait_name = None
            if cg_id != self.current_bg_file_id:
                self.current_bg_file_id = cg_id
                self.current_bg = self.content.load_image(cg_id)
        elif bg_id and bg_id != self.current_bg_file_id:
            self.current_is_cg = False
            self.current_bg_file_id = bg_id
            self.current_bg = self.content.load_image(bg_id)
        # 立绘（CG模式不显示立绘；portrait=null 表“保留上一张”）
        if not self.current_is_cg and "portrait" in node and node["portrait"] is not False:
            p = node.get("portrait")
            if p is None:
                # None → 不改变
                pass
            elif p == "":
                self.current_portrait = None
                self.current_portrait_name = ""
            else:
                if p != self.current_portrait_name:
                    self.current_portrait = self.content.load_image(p)
                    self.current_portrait_name = p
        # BGM
        bgm_id = node.get("bgm")
        if bgm_id:
            self.current_bgm_name = bgm_id
            # 实际播放由主程序或 sound_manager 统一处理；此处保留状态供外部使用

    # -------------- 底部按钮 --------------
    def _build_bottom_buttons(self):
        labels = [
            ("存档", lambda _b: self.switch_to("overlay_save")),
            ("读档", lambda _b: self.switch_to("overlay_load")),
            ("暂停", self._toggle_auto),
            ("上一句", lambda _b: self._prev_sentence()),
            ("自动", lambda _b: self._toggle_auto(True)),
            ("快进", lambda _b: self._toggle_ff()),
            ("下一选项", lambda _b: self._move_option(1)),
            ("上一选项", lambda _b: self._move_option(-1)),
            ("跳过", lambda _b: self._skip_or_end()),
            ("设置", lambda _b: self.switch_to("overlay_settings")),
        ]
        self.bottom_buttons = make_bottom_bar(SCREEN_WIDTH, SCREEN_HEIGHT - 46, labels, height=36)

    def _toggle_auto(self, _btn_or_force=None, force=None):
        if isinstance(_btn_or_force, bool):
            force = _btn_or_force
        if force is None:
            self.auto = not self.auto
        else:
            self.auto = force
        self.auto_timer = 0

    def _toggle_ff(self):
        self.fast_forward = not self.fast_forward
        self.auto = False

    def _move_option(self, delta):
        if self.state == "options" and self.options:
            self.selected_option = (self.selected_option + delta) % len(self.options)

    def _skip_or_end(self):
        # 直接结束章节
        self.state = "ended"
        self._on_end()

    def _prev_sentence(self):
        if not self.history:
            return
        entry = self.history.pop()
        self.current_node_id = entry["node_id"]
        self.state = "full"
        self.display_text = entry["text"]
        self.char_index = len(self.display_text)
        self.options = entry.get("options")
        self.selected_option = 0
        self._apply_node_display(self.current_node)

    # -------------- 事件 --------------
    def handle_events(self, events):
        mouse_pos = pygame.mouse.get_pos()
        for event in events:
            if event.type == pygame.KEYDOWN:
                if event.key == pygame.K_ESCAPE:
                    self._on_end()
                    return
                if event.key == pygame.K_c:
                    self.stats_visible = not self.stats_visible
                elif event.key == pygame.K_b:
                    if self.game_state.inventory.enabled:
                        self.inventory_visible = not self.inventory_visible
                elif event.key == pygame.K_LEFT:
                    self._move_option(-1)
                elif event.key == pygame.K_RIGHT or event.key == pygame.K_DOWN:
                    self._move_option(1)
                elif event.key == pygame.K_UP:
                    self._move_option(-1)
                elif event.key == pygame.K_SPACE or event.key == pygame.K_RETURN:
                    self._advance_main()
                elif event.key == pygame.K_BACKSPACE:
                    self._prev_sentence()
                elif event.key == pygame.K_TAB:
                    self._toggle_ff()
            elif event.type == pygame.MOUSEMOTION:
                for b in self.bottom_buttons:
                    b.update_mouse(mouse_pos)
            elif event.type == pygame.MOUSEBUTTONDOWN and event.button == 1:
                for b in self.bottom_buttons:
                    if b.handle_click(mouse_pos):
                        return
                # 点击对话框也可推进
                if event.pos[1] < SCREEN_HEIGHT - 56:
                    self._advance_main()

    def _advance_main(self):
        if self.state == "typing":
            node = self.current_node
            full = node.get("text", "")
            if self.char_index < len(full):
                self.display_text = full
                self.char_index = len(full)
                self.state = "full"
            else:
                self._advance_node()
        elif self.state == "full":
            self._advance_node()
        elif self.state == "options":
            self._confirm_option()
        elif self.state == "ended":
            self._on_end()

    def _advance_node(self):
        node = self.current_node
        if node.get("options"):
            self.options = node["options"]
            self.selected_option = 0
            self.state = "options"
            return
        self._exit_node()
        # 记录历史
        self.history.append({"node_id": self.current_node_id, "text": self.display_text,
                             "options": node.get("options", [])})
        nxt = node.get("next")
        if nxt is None or nxt not in self.nodes:
            self.state = "ended"
            self._on_end()
            return
        self._enter_node(nxt, effects=True)
        self._apply_node_display(self.current_node)

    def _confirm_option(self):
        if not self.options:
            return
        opt = self.options[self.selected_option]
        # 选项副作用
        run_actions(self.game_state, opt.get("effects", []))
        self.history.append({"node_id": self.current_node_id, "text": self.display_text,
                             "options": self.options})
        nxt = opt.get("next")
        if nxt and nxt in self.nodes:
            self._enter_node(nxt)
            self._apply_node_display(self.current_node)
        else:
            self.state = "ended"
            self._on_end()

    def _on_end(self):
        # 章节结束 → 若节点/章节 on_enter 动作已要求切到其它场景，优先尊重 pending
        final_node = self.current_node
        # 章节级 next
        chapter_next = self.chapter_data.get("next")
        return_to = self.chapter_data.get("return_to", "map")
        # 尝试用 action_runner 分派章节级 next
        if chapter_next:
            from identifier import parse_public
            if ":" in str(chapter_next):
                cat, name = parse_public(str(chapter_next))
                if cat == "chapter":
                    self.switch_to("chapter", chapter_id=name,
                                   return_map_id=self.return_map_id)
                    return
                if cat == "map":
                    self.switch_to("map", map_id=name)
                    return
                if cat == "minigame":
                    self.switch_to("minigame", minigame_id=name,
                                   return_map_id=self.return_map_id)
                    return
            else:
                # 内部章节名
                self.switch_to("chapter", chapter_id=chapter_next,
                               return_map_id=self.return_map_id)
                return
        # 否则按 return_map_id / return_to
        if self.return_scene == "classroom":
            self.switch_to("classroom", building_id=self.return_map_id or "classroom_main")
            return
        if self.return_map_id:
            self.switch_to("map", map_id=self.return_map_id, returning=True)
        elif return_to == "title":
            self.switch_to("title")
        else:
            self.switch_to("title")

    # -------------- 更新 --------------
    def update(self):
        if self.state == "typing":
            node = self.current_node or {}
            full = node.get("text", "")
            if self.char_index < len(full):
                speed = 1 if self.fast_forward else self.text_speed_frames
                self.typing_timer += 1
                if self.typing_timer % speed == 0:
                    self.display_text += full[self.char_index]
                    self.char_index += 1
                    if self.char_index >= len(full):
                        self.state = "full"
        elif self.state == "full" and (self.auto or self.fast_forward):
            if self.auto and not self.fast_forward:
                self.auto_timer += 1 / 60
                if self.auto_timer >= self.auto_interval:
                    self.auto_timer = 0
                    self._advance_node()
            elif self.fast_forward:
                self._advance_node()

    # -------------- 绘制 --------------
    def draw(self, screen):
        # 背景
        if self.current_bg is not None:
            bg = self.current_bg
            if self.current_is_cg:
                # CG 缩到全屏
                bg = pygame.transform.smoothscale(bg, (SCREEN_WIDTH, SCREEN_HEIGHT))
                screen.blit(bg, (0, 0))
            else:
                bg = pygame.transform.smoothscale(bg, (SCREEN_WIDTH, SCREEN_HEIGHT))
                screen.blit(bg, (0, 0))
        else:
            draw_gradient(screen, (32, 38, 74), (91, 57, 93))

        # 立绘（非 CG 模式）
        if not self.current_is_cg and self.current_portrait is not None:
            try:
                w, h = self.current_portrait.get_size()
                ratio = SCREEN_HEIGHT * 0.9 / h
                size = (int(w * ratio), int(h * ratio))
                img = pygame.transform.smoothscale(self.current_portrait, size)
                screen.blit(img, (SCREEN_WIDTH - size[0] - 60, SCREEN_HEIGHT - size[1] - 160))
            except pygame.error:
                pass
        elif not self.current_is_cg:
            # 无立绘时画一个占位角色框
            pass

        # 对话框
        dialogue_rect = pygame.Rect(40, SCREEN_HEIGHT - 220, SCREEN_WIDTH - 80, 160)
        draw_panel(screen, dialogue_rect, (245, 241, 236, 245), (255, 216, 186), 16)
        # 说话人
        speaker = self.current_node.get("speaker", "") if self.current_node else ""
        if speaker:
            name_f = fit_font(speaker, 240, 28, 14)
            name_w = min(280, max(140, name_f.size(speaker)[0] + 40))
            name_rect = pygame.Rect(60, dialogue_rect.y - 50, name_w, 46)
            draw_panel(screen, name_rect, (244, 193, 102), None, 12, shadow=False)
            draw_fitted_text(screen, speaker, (name_rect.x + 14, name_rect.y + 6, name_rect.width - 28, 34),
                             26, INK, 12, align="center")
        # 正文
        show_text = self.display_text if self.display_text else " "
        draw_wrapped_text(screen, show_text,
                          pygame.Rect(dialogue_rect.x + 22, dialogue_rect.y + 20,
                                      dialogue_rect.width - 44, dialogue_rect.height - 50),
                          make_font(22), INK, 4)
        # 打字提示 / 选项提示
        tip = ""
        if self.state == "typing":
            tip = "按空格加速..."
        elif self.state == "full":
            tip = "按空格继续..."
        if tip:
            draw_text(screen, tip, (dialogue_rect.right - make_font(16).size(tip)[0] - 22,
                                    dialogue_rect.bottom - 30),
                      make_font(16), (171, 76, 111))

        # 选项
        if self.state == "options" and self.options:
            y = 200
            for i, opt in enumerate(self.options):
                rect = pygame.Rect(SCREEN_WIDTH // 2 - 320, y, 640, 58)
                draw_choice_button(screen, i, opt.get("text", ""), rect,
                                   selected=(i == self.selected_option))
                y += 70
            draw_fitted_text(screen, "↑↓ 选择 · 空格确认",
                             (SCREEN_WIDTH - 260, SCREEN_HEIGHT - 76, 240, 28),
                             16, (255, 220, 198), 12, align="center")

        # UI
        draw_scene_layer(screen, f"章节 · {self.chapter_title}")
        draw_stats_panel(screen, self.game_state.stats, self.stats_visible)
        # 背包面板放在左上角层级小字下方
        draw_inventory_panel(screen, self.game_state.inventory, self.inventory_visible,
                             top_left=(20, 64))

        # 底部按钮
        bar = pygame.Rect(0, SCREEN_HEIGHT - 56, SCREEN_WIDTH, 56)
        draw_panel(screen, bar, (20, 24, 44, 210), (244, 193, 102), radius=0, shadow=False)
        for b in self.bottom_buttons:
            b.draw(screen)

        # 结束提示
        if self.state == "ended":
            draw_fitted_center(screen, "本章结束 · 按任意键继续",
                               (SCREEN_WIDTH // 2, SCREEN_HEIGHT // 2), 640, 28, WHITE)
