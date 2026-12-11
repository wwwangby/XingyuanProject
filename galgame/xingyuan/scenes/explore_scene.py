# scenes/explore_scene.py — 地图冒险模块（主地图 / 建筑内部 统一）
"""
新地图冒险模块：
- 玩家始终居中，地图滚动；世界大小不限。
- 底图：FileID (bg_file_id) 或旧 background_image 或纯色。
- 碰撞箱 + 建筑 walls + 室内 room/courtyard 自动生成。
- 触发器：按 actions 多动作分派（chapter/map/minigame/spawn/score/stat/...）。
- 左上场景层级小字；右上数值面板（C 键开关）。
- 底部：存档 / 读档 / 设置 按钮。
"""
from __future__ import annotations
import random
import pygame
from scenes.base_scene import BaseScene
from settings import SCREEN_HEIGHT, SCREEN_WIDTH, FPS, CAMERA_PLAYER_CENTER, WORLD_SCALE, PLAYER_SPEED, make_font, WHITE
from sprites.player import Player
from sprites.trigger import Trigger
from ui_theme import (
    Button, make_bottom_bar, draw_scene_layer, draw_stats_panel,
    draw_inventory_panel,
    draw_fitted_center, draw_panel, draw_fitted_text, day_night_tint,
    draw_game_clock,
)
from content_manager import ContentManager, ContentError
from map_runtime import MapWorld
from action_runner import run_actions


class ExploreScene(BaseScene):
    def __init__(self, game_state, map_id: str = "campus_main", content=None,
                 global_ctx=None, spawn=None, returning=False):
        super().__init__(game_state, global_ctx=global_ctx)
        # 地图场景不需要文字输入，禁用 IME 组合，
        # 这样中文输入法下 WASD / 方向键也能被 pygame 正常捕获。
        try:
            pygame.key.stop_text_input()
        except Exception:
            pass
        self.content = content or ContentManager()
        self.map_id = map_id
        # 若未存在 map:xxx 数据，尝试由旧 explore 升级兼容
        try:
            map_data = self.content.load_map(map_id)
        except ContentError:
            if map_id == "campus_main":
                map_data = self.content.load_map("explore")
            else:
                raise

        self.world = MapWorld(map_data, center_player=CAMERA_PLAYER_CENTER,
                              fallback_root=str(self.content.content_root),
                              scale=WORLD_SCALE)
        # 兼容旧场景/工具读取的公开属性；真实运行逻辑统一使用 self.world。
        self.buildings = map_data.get("buildings", [])
        if not self.buildings:
            # 仅供旧工具/旧调用读取建筑逻辑；不写回主地图，也不交给运行时绘制。
            try:
                legacy = self.content.load_map_config()
                self.buildings = legacy.get("buildings", [])
            except Exception:
                pass
        self.triggers = list(self.world.interactors)
        for trigger in self.triggers:
            trigger.building_id = None
            for action in trigger.actions:
                target = action.get("id", "")
                if action.get("type") == "map" and target.startswith("map:"):
                    trigger.building_id = target[4:]
                    break
        # 旧调用方仍会从 scene.triggers 查询建筑入口；这些兼容触发器不参与新运行时。
        if not map_data.get("buildings"):
            for building in self.buildings:
                entrance = building.get("entrance")
                if not entrance:
                    continue
                trigger = Trigger({
                    "id": f"enter_{building.get('id', 'building')}",
                    "rect": entrance,
                    "label": building.get("name", ""),
                    "actions": [{"type": "map", "id": f"map:{building.get('id')}"}],
                })
                trigger.building_id = building.get("id")
                self.triggers.append(trigger)
        self.building_walls = self.world.collision_boxes
        # 若配置了 FileID 底图，用 content 加载
        bg_file_id = map_data.get("bg_file_id")
        if bg_file_id:
            surf = self.content.load_image(bg_file_id)
            if surf is not None:
                # 缩放到世界尺寸 * scale，与 camera 缩放一致
                w, h = self.world.world_size
                s = self.world.scale
                surf = pygame.transform.smoothscale(surf, (int(w * s), int(h * s)))
                self.world.set_bg_image(surf)

        game_state.current_scene = "map"
        game_state.current_map_id = map_id

        # 玩家位置
        if spawn:
            pos = tuple(spawn)
        else:
            saved = game_state.get_position(map_id)
            if not saved:
                saved = getattr(game_state, "player_pos", None)
            if saved:
                pos = saved
            else:
                pos = tuple(map_data.get("spawn", [100, 100]))
        self.player = Player(pos)
        # 分场景进入时：若父地图为空，记录父地图（从主地图进入时外部会先设置 parent_map_id）
        self.returning = returning
        if returning and game_state.parent_map_id:
            # 回主地图时，清空当前分场景坐标
            pass
        self.stats_visible = False
        self.inventory_visible = False
        self.current_interaction = None
        self._lighting_surface = pygame.Surface(
            (SCREEN_WIDTH, SCREEN_HEIGHT), pygame.SRCALPHA
        )
        self._lighting_minute = None
        self._build_buttons()

        # ---- 关键一次性触发器一致性修复（身份牌）----
        # 如果 trig_enable_stats 被标记为已触发但 stats 实际未解锁（脏存档/中途出错），
        # 清掉记录让玩家能重新走到身份牌拾取
        if ("trig_enable_stats" in self.game_state.triggered_ids
                and not self.game_state.stats.enabled):
            self.game_state.triggered_ids.discard("trig_enable_stats")
        # ---- 旧存档迁移（背包功能加入前已拾过学生牌）—— 防御性双重检查 ----
        # restore_realtime 已做一次，这里再做一次保证无论从哪条路径进入地图都生效
        if (self.game_state.stats.enabled
                and not self.game_state.inventory.enabled
                and "trig_enable_stats" in self.game_state.triggered_ids):
            self.game_state.inventory.enable()
            if not self.game_state.inventory.has_item("student_card"):
                self.game_state.inventory.add_item({
                    "id": "student_card",
                    "name": "学生牌",
                    "level": "初级",
                    "kind": "student_card",
                    "description": "星缘学院学生身份牌（初级）。可解锁校园内多项功能。",
                })

        # ---- 飞鸟追逐实体（仅主地图 campus_main 上出现）----
        # 飞鸟不受碰撞限制，可飞过建筑/天井，玩家靠近后按 F 可开启飞鸟追逐小游戏
        self.bird = None
        if map_id == "campus_main":
            self.bird = self._init_world_bird(map_data)

    # -------------- 按钮 --------------
    def _build_buttons(self):
        def on_save(_btn):
            self.switch_to("overlay_save")
        def on_load(_btn):
            self.switch_to("overlay_load")
        def on_settings(_btn):
            self.switch_to("overlay_settings")
        self.bottom_buttons = make_bottom_bar(
            SCREEN_WIDTH, SCREEN_HEIGHT - 48,
            [("存档 / 退出", on_save), ("读档", on_load), ("设置", on_settings)],
        )

    # -------------- 飞鸟（世界自由飞鸟，可穿墙/进天井，玩家追它触发小游戏）--------------
    def _init_world_bird(self, map_data):
        """在主地图上创建一只自由飞的鸟。"""
        ws = map_data.get("world_size", [2400, 1600])
        bird_cfg = self.game_state.flags.get("bird_world_pos")
        if bird_cfg:
            pos = [bird_cfg.get("x", 1500), bird_cfg.get("y", 820)]
        else:
            # 默认在地图右下区域开始飞行
            pos = [1500, 820]
        return {
            "rect": pygame.Rect(pos[0], pos[1], 36, 28),
            "speed": 2.2,   # 像素/帧
            "timer": 0,
            "dx": random.choice([-1, 1, 0.7, -0.7, 0]),
            "dy": random.choice([-0.8, 0.8, 0.3, -0.3, 0]),
            "world_w": ws[0],
            "world_h": ws[1],
            "next_dir_frames": random.randint(90, 240),
            "approach_countdown": 0,  # 玩家靠近触发追逐时的冷却
            "captured": False,
        }

    def _update_world_bird(self):
        if not self.bird or self.bird.get("captured"):
            return
        b = self.bird
        b["timer"] += 1
        # 定时改变方向（模拟自由飞翔），玩家距离较近会尝试逃跑
        pcx, pcy = self.player.rect.centerx, self.player.rect.centery
        bcx, bcy = b["rect"].centerx, b["rect"].centery
        dist = ((pcx - bcx) ** 2 + (pcy - bcy) ** 2) ** 0.5
        if dist < 240:
            # 玩家接近 → 远离玩家（加一点随机性）
            bdx = bcx - pcx
            bdy = bcy - pcy
            if abs(bdx) < 1 and abs(bdy) < 1:
                bdx = random.choice([-1, 1])
                bdy = random.choice([-1, 1])
            norm = max(0.001, (bdx * bdx + bdy * bdy) ** 0.5)
            spd = b["speed"] * 1.6
            b["dx"] = bdx / norm * spd
            b["dy"] = bdy / norm * spd
            # 再加随机抖动
            b["dx"] += random.uniform(-0.3, 0.3)
            b["dy"] += random.uniform(-0.3, 0.3)
            b["next_dir_frames"] = max(10, b["next_dir_frames"] - 1)
        else:
            b["next_dir_frames"] -= 1
            if b["next_dir_frames"] <= 0:
                b["dx"] = random.uniform(-1, 1) * b["speed"]
                b["dy"] = random.uniform(-0.7, 0.7) * b["speed"]
                b["next_dir_frames"] = random.randint(120, 320)

        # 移动（不受碰撞箱限制，世界边界内反弹）
        b["rect"].x += int(b["dx"])
        b["rect"].y += int(b["dy"])
        # 世界边界反弹（飞鸟不会飞太远）
        if b["rect"].left < 20:
            b["rect"].left = 20
            b["dx"] = abs(b["dx"])
        if b["rect"].right > b["world_w"] - 20:
            b["rect"].right = b["world_w"] - 20
            b["dx"] = -abs(b["dx"])
        if b["rect"].top < 20:
            b["rect"].top = 20
            b["dy"] = abs(b["dy"])
        if b["rect"].bottom > b["world_h"] - 20:
            b["rect"].bottom = b["world_h"] - 20
            b["dy"] = -abs(b["dy"])

        # 冷却
        if b["approach_countdown"] > 0:
            b["approach_countdown"] -= 1

    def _is_bird_nearby(self):
        if not self.bird or self.bird.get("captured"):
            return False
        pc = pygame.Vector2(self.player.rect.center)
        bc = pygame.Vector2(self.bird["rect"].center)
        return pc.distance_to(bc) < 90

    def _draw_world_bird(self, screen):
        if not self.bird or self.bird.get("captured"):
            return
        b = self.bird
        r = self.world.camera.to_screen(b["rect"])
        # 身子（黄色椭圆）
        pygame.draw.ellipse(screen, (253, 216, 106), r)
        # 眼睛
        eye_x = r.centerx - 4 if b["dx"] >= 0 else r.centerx + 4
        pygame.draw.circle(screen, (255, 255, 255), (eye_x, r.centery - 4), 4)
        pygame.draw.circle(screen, (60, 48, 40), (eye_x, r.centery - 4), 2)
        # 喙（方向取决于飞行方向）
        if b["dx"] >= 0:
            pts = [(r.right, r.centery), (r.right + 10, r.centery - 3), (r.right, r.centery + 3)]
        else:
            pts = [(r.left, r.centery), (r.left - 10, r.centery - 3), (r.left, r.centery + 3)]
        pygame.draw.polygon(screen, (232, 104, 68), pts)
        # 翅膀扇动（按 timer%8 在两个位置间切换）
        phase = b["timer"] % 12
        up = phase < 6
        if up:
            wing_pts = [
                (r.centerx, r.centery - 6),
                (r.centerx + 10, r.centery - 16),
                (r.centerx - 2, r.centery - 2),
            ]
        else:
            wing_pts = [
                (r.centerx, r.centery + 4),
                (r.centerx + 12, r.centery + 10),
                (r.centerx - 2, r.centery - 2),
            ]
        pygame.draw.polygon(screen, (236, 188, 78), wing_pts)

    # -------------- 事件 --------------
    def handle_events(self, events):
        event_dx = event_dy = 0
        key_event = False
        mouse_pos = pygame.mouse.get_pos()
        for event in events:
            if event.type == pygame.KEYDOWN:
                key_event = True
                if event.key == pygame.K_ESCAPE:
                    # ESC 返回：若有 parent_map_id 且当前非主地图→回父地图；否则回标题
                    if self.game_state.parent_map_id and self.map_id != self.game_state.parent_map_id:
                        self.switch_to("map", map_id=self.game_state.parent_map_id, returning=True)
                    else:
                        self.switch_to("title")
                elif event.key in (pygame.K_f, pygame.K_RETURN, pygame.K_SPACE):
                    self._refresh_interaction()
                    # 若玩家靠近世界飞鸟（自由飞鸟），且当前 trigger 没有更高优先级（身份牌/NPC/进出门等
                    # chapter 类型动作），则优先进入追鸟挑战。这样就算鸟飞到普通 trigger 上方，
                    # 只要不是必要交互就优先追鸟。
                    is_bird_nearby = self._is_bird_nearby()
                    trig_is_high_priority = False
                    if self.current_interaction is not None:
                        actions = self.current_interaction.actions or []
                        for a in actions:
                            t = a.get("type", "")
                            if t in ("chapter", "map", "stats_enable", "enter_scene"):
                                trig_is_high_priority = True
                                break
                    if is_bird_nearby and not trig_is_high_priority:
                        self._activate_bird_chase()
                    elif self.current_interaction is None and is_bird_nearby:
                        self._activate_bird_chase()
                    else:
                        self._activate_interaction()
                elif event.key == pygame.K_c:
                    # 只有拾取学生身份牌（stats.enabled）后才能按 C 开关数值面板
                    if self.game_state.stats.enabled:
                        self.stats_visible = not self.stats_visible
                elif event.key == pygame.K_b:
                    # 拾取学生身份牌后解锁背包，按 B 切换背包面板
                    if self.game_state.inventory.enabled:
                        self.inventory_visible = not self.inventory_visible
                # WASD 与方向键等效；用 event.key（物理键码）而非 event.unicode，
                # 这样无论中/英文输入法都能稳定识别。
                elif event.key in (pygame.K_LEFT, pygame.K_a):
                    event_dx -= PLAYER_SPEED
                elif event.key in (pygame.K_RIGHT, pygame.K_d):
                    event_dx += PLAYER_SPEED
                elif event.key in (pygame.K_UP, pygame.K_w):
                    event_dy -= PLAYER_SPEED
                elif event.key in (pygame.K_DOWN, pygame.K_s):
                    event_dy += PLAYER_SPEED
            elif event.type == pygame.MOUSEMOTION:
                for b in self.bottom_buttons:
                    b.update_mouse(mouse_pos)
            elif event.type == pygame.MOUSEBUTTONDOWN and event.button == 1:
                for b in self.bottom_buttons:
                    if b.handle_click(mouse_pos):
                        return

        if key_event and (event_dx or event_dy):
            dx, dy = event_dx, event_dy
        else:
            k = pygame.key.get_pressed()
            dx = PLAYER_SPEED if k[pygame.K_RIGHT] or k[pygame.K_d] else 0
            dx -= PLAYER_SPEED if k[pygame.K_LEFT] or k[pygame.K_a] else 0
            dy = PLAYER_SPEED if k[pygame.K_DOWN] or k[pygame.K_s] else 0
            dy -= PLAYER_SPEED if k[pygame.K_UP] or k[pygame.K_w] else 0
        self.player.rect = self.world.move_with_collision(self.player.rect, dx, dy)
        self.game_state.save_position(self.map_id, (self.player.rect.x, self.player.rect.y))

    # -------------- 交互 --------------
    def _refresh_interaction(self):
        self.current_interaction = self.world.find_interaction(
            self.player.rect, self.game_state, self.map_id
        )

    def _activate_interaction(self):
        trig = self.current_interaction
        if trig is None:
            return
        if not trig.repeatable and trig.trigger_id in self.game_state.triggered_ids:
            return
        # 进入子地图前，记录父地图
        ctx = {"current_map_id": self.map_id}
        result = run_actions(self.game_state, trig.actions, ctx=ctx)
        # 一次性触发器写入 triggered_ids（避免 map 动作还没走就先跳过）
        if not trig.repeatable:
            self.game_state.triggered_ids.add(trig.trigger_id)
        if result.scene == "map":
            target = result.kwargs.get("map_id")
            # 进入非父地图 = 分场景，记录 parent_map_id
            if target and target != self.map_id and target != self.game_state.parent_map_id:
                self.game_state.parent_map_id = self.map_id
            self.switch_to("map", **result.kwargs)
        elif result.scene == "chapter":
            # 对话结束默认回到本地图
            self.switch_to("chapter", return_map_id=self.map_id, **result.kwargs)
        elif result.scene == "minigame":
            self.switch_to("minigame", return_map_id=self.map_id, **result.kwargs)
        elif result.scene == "classroom":
            self.switch_to("classroom", return_map_id=self.map_id, **result.kwargs)

    def _activate_bird_chase(self):
        """玩家在世界地图接近飞鸟时，进入'追鸟挑战'小游戏。"""
        if not self.bird or self.bird.get("captured"):
            return
        # 记录鸟的当前位置（结束后可重新恢复到被追后的位置）
        b = self.bird
        self.game_state.flags["bird_world_pos"] = {"x": b["rect"].x, "y": b["rect"].y}
        # 进入 chase（追鸟）新模式的小游戏
        self.switch_to("minigame", minigame_id="chase", return_map_id=self.map_id)

    # -------------- 更新 --------------
    def update(self):
        self.world.update_camera(self.player.rect)
        self._refresh_interaction()
        self._update_world_bird()

    # -------------- 绘制 --------------
    def draw(self, screen):
        self.world.draw_background(screen)
        self.world.draw_interior(screen)
        self.world.draw_buildings(screen)
        # 画玩家（始终在屏幕中心，因为相机跟随）
        player_screen = self.world.camera.to_screen(self.player.rect)
        screen.blit(self.player.image, player_screen)
        # 世界自由飞鸟（在玩家上方图层绘制，有扇动翅膀动画）
        self._draw_world_bird(screen)
        self.world.draw_interactors(screen, self.game_state, self.map_id)

        if self._lighting_minute != self.game_state.game_time_minutes:
            self._lighting_surface.fill(day_night_tint(self.game_state.game_time_minutes))
            self._lighting_minute = self.game_state.game_time_minutes
        screen.blit(self._lighting_surface, (0, 0))

        # UI：用轻量标题栏和状态徽章统一校园的视觉层级。
        draw_scene_layer(screen, self.world.layer)
        # 数值面板放在右上角徽章下方，避免被徽章遮挡顶部
        draw_stats_panel(screen, self.game_state.stats, self.stats_visible,
                         top_right=(SCREEN_WIDTH - 14, 68))
        # 背包面板放在左上角层级小字下方，避免与右上数值面板重叠
        draw_inventory_panel(screen, self.game_state.inventory, self.inventory_visible,
                             top_left=(20, 64))
        score_rect = pygame.Rect(SCREEN_WIDTH // 2 - 120, 14, 240, 34)
        draw_panel(screen, score_rect, (24, 30, 58, 220), (255, 216, 172), radius=8, shadow=False)
        draw_fitted_text(screen, f"校园探索  ·  总分 {self.game_state.total_score}", score_rect, 18, WHITE, 11, align="center")
        draw_game_clock(
            screen, self.game_state.game_time_minutes,
            pygame.Rect(SCREEN_WIDTH // 2 - 250, 14, 110, 34),
        )
        badge = pygame.Rect(SCREEN_WIDTH - 228, 14, 210, 46)
        badge_color = (83, 166, 139) if self.game_state.stats.enabled else (84, 87, 112)
        draw_panel(screen, badge, badge_color, (255, 220, 170), radius=10, shadow=False)
        badge_text = "学生证已激活  ·  C 属性  ·  B 背包" if self.game_state.stats.enabled else "学生身份牌  ·  找到它解锁属性"
        draw_fitted_text(screen, badge_text, (badge.x + 8, badge.y + 5, badge.width - 16, 36), 16, WHITE, 10, align="center")

        # 交互提示（身份牌 / NPC / 进出门 / 小游戏 trigger / 追鸟挑战）
        prompt_text = None
        # 判断当前 trigger 是否"高优先级"（比追鸟更重要的交互）
        trig_high = False
        if self.current_interaction is not None:
            for a in (self.current_interaction.actions or []):
                if a.get("type") in ("chapter", "map", "stats_enable", "enter_scene"):
                    trig_high = True; break
        bird_nearby = self._is_bird_nearby()

        if self.current_interaction and (trig_high or not bird_nearby):
            label = self.current_interaction.label or "交互"
            if self.current_interaction.trigger_id == "trig_enable_stats":
                prompt_text = "按 F 领取学生身份牌 · 解锁属性面板"
            else:
                prompt_text = f"按 F 与 {label} 互动"
        elif bird_nearby:
            prompt_text = "按 F 挑战这只飞鸟！追上它 ~"
        elif self.current_interaction:
            label = self.current_interaction.label or "交互"
            prompt_text = f"按 F 与 {label} 互动"
        if prompt_text:
            prompt = pygame.Rect(SCREEN_WIDTH // 2 - 170, SCREEN_HEIGHT - 120, 340, 44)
            draw_panel(screen, prompt, (31, 45, 70), (255, 216, 172), 12, shadow=False)
            draw_fitted_center(screen, prompt_text,
                               (SCREEN_WIDTH // 2, SCREEN_HEIGHT - 98), 320, 18, WHITE)

        # 底部按钮栏
        bar_bg = pygame.Rect(0, SCREEN_HEIGHT - 56, SCREEN_WIDTH, 56)
        draw_panel(screen, bar_bg, (20, 24, 44, 210), (244, 193, 102), radius=0, shadow=False)
        for b in self.bottom_buttons:
            b.draw(screen)
