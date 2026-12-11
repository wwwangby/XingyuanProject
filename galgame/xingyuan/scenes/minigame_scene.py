# scenes/minigame_scene.py — 小游戏模块（新协议，按公开ID加载配置）
from __future__ import annotations
import random
import time
import pygame
from scenes.base_scene import BaseScene
from settings import SCREEN_HEIGHT, SCREEN_WIDTH, MINT, PINK, GOLD, WHITE, make_font, INK
from ui_theme import draw_gradient, draw_panel, draw_fitted_text, draw_fitted_center, draw_scene_layer


class MinigameScene(BaseScene):
    """两种基础小游戏：接物 catch / 躲避 dodge；配置从 map_config.minigames 或 registry.minigames 中读取。"""

    def __init__(self, game_state, minigame_id="catch", content=None,
                 global_ctx=None, return_map_id=None):
        super().__init__(game_state, global_ctx=global_ctx)
        self.content = content
        from content_manager import ContentManager
        self.content = self.content or ContentManager()
        self.minigame_id = minigame_id
        self.return_map_id = return_map_id
        self.game_state.current_scene = "minigame"

        cfg = self._load_config(minigame_id)
        self.config = cfg
        self.target_score = int(cfg.get("target_score", 30))
        self.score = 0
        self.game_over = False
        self.win = False

        if minigame_id == "dodge":
            self.kind = "dodge"
            self.player_rect = pygame.Rect(SCREEN_WIDTH // 2 - 24, SCREEN_HEIGHT - 72, 48, 24)
            self.dodge_player = self.player_rect
            self.item_size = int(cfg.get("item_size", 28))
            self.player_speed = int(cfg.get("player_speed", 9))
            self.items = []
            self.spawn_interval = int(cfg.get("spawn_interval", 16))
            self.fall_speed = int(cfg.get("fall_speed", 9))
            self.spawn_count = int(cfg.get("spawn_count", 1))
        elif minigame_id == "bird":
            self.kind = "bird"
            self.gravity = float(cfg.get("gravity", 0.55))
            self.flap = float(cfg.get("flap", -8))
            self.pipe_gap = int(cfg.get("pipe_gap", 140))
            self.pipe_speed = int(cfg.get("pipe_speed", 3))
            self.pipe_interval = int(cfg.get("pipe_interval", 90))
            self.pipe_w = 70
            self.bird_rect = pygame.Rect(SCREEN_WIDTH // 3, SCREEN_HEIGHT // 2 - 16, 36, 28)
            self.bird_vy = 0.0
            self.pipes = []  # [x, gap_top_y]
            self.scored_x = set()
        elif minigame_id == "chase":
            self.kind = "chase"
            # 追鸟挑战：屏幕上有一只自由飞的鸟，玩家控制角色（用方向键/WASD）去追上它
            # 追上即胜利，限时 30 秒，鸟会尝试逃跑
            self.time_limit = float(cfg.get("time_limit", 30.0))
            self._start_time = time.time()
            self.player_rect = pygame.Rect(SCREEN_WIDTH // 2 - 24, SCREEN_HEIGHT // 2 - 32, 48, 64)
            self.player_speed = int(cfg.get("player_speed", 5))
            # 屏幕内的飞鸟（不受碰撞，会逃跑）
            self.bird_rect = pygame.Rect(SCREEN_WIDTH * 3 // 4 - 18, SCREEN_HEIGHT // 4, 36, 28)
            self.bird_dx = 2.0
            self.bird_dy = 1.2
            self.bird_speed = float(cfg.get("bird_speed", 3.0))
            self.bird_change = 60
        elif minigame_id == "memory":
            # 数字记忆：屏幕显示 N 位数字（2 秒），消失后玩家键入，正确则晋级加一位，错3次失败
            self.kind = "memory"
            self.max_lives = 3
            self.lives = self.max_lives
            self.difficulty = int(cfg.get("start_digits", 3))
            self.target_rounds = int(cfg.get("target_rounds", 5))
            self.round = 0
            self._phase = "show"   # show -> input -> result
            self._phase_timer = 0
            self.show_duration = int(cfg.get("show_frames", 120))  # 帧 = 2s@60fps
            self.current_number = self._rand_number(self.difficulty)
            self.input_buffer = ""
            self._last_result = None  # "right"|"wrong"|None
        elif minigame_id == "quiz":
            # 猜谜问答：5 题单选题，对 4 题获胜
            self.kind = "quiz"
            self.questions = self._pick_quiz_questions(int(cfg.get("count", 5)))
            self.target_score = int(cfg.get("target_score", 4))
            self.q_index = 0
            self.selected = None
            self.answered = False
            self.right = 0
            self._feedback = None  # (ok_bool, correct_idx)
            self._fb_timer = 0
        elif minigame_id == "battle":
            self.kind = "battle"
            self.player_rect = pygame.Rect(SCREEN_WIDTH // 2 - 18, SCREEN_HEIGHT - 110, 36, 36)
            self.player_speed = int(cfg.get("player_speed", 7))
            self.player_hp = int(cfg.get("player_hp", 100))
            self.player_max_hp = self.player_hp
            self.enemy_max_hp = int(cfg.get("enemy_hp", 2400))
            self.enemy_hp = self.enemy_max_hp
            self.enemy_rect = pygame.Rect(SCREEN_WIDTH // 2 - 74, 145, 148, 92)
            self.attack_damage = int(cfg.get("attack_damage", 18))
            self.attack_cooldown = int(cfg.get("attack_cooldown", 8))
            self.attack_timer = 0
            self.invincible_timer = 0
            self.shots = []
            self.slashes = []
            self.enemy_timer = 0
            self.phase = 1
        else:  # catch
            self.kind = "catch"
            self.player_rect = pygame.Rect(SCREEN_WIDTH // 2 - 40, SCREEN_HEIGHT - 60, 80, 20)
            self.item_size = int(cfg.get("item_size", 20))
            self.player_speed = int(cfg.get("player_speed", 30))  # 从配置读取，默认30(此前18)
            self.items = []
            self.spawn_interval = int(cfg.get("spawn_interval", 45))
            self.fall_speed = int(cfg.get("fall_speed", 6))
            self.spawn_count = 1
        self.timer = 0

    def _load_config(self, minigame_id):
        try:
            maps = self.content.load_map("explore")
            # 兼容旧结构：upgrade_legacy_explore 带 minigames
            mg = maps.get("minigames", {})
            if minigame_id in mg:
                return mg[minigame_id]
        except Exception:
            pass
        try:
            reg = self.content.load_registry()
            for m in reg.get("minigames", []):
                if m.get("id") == minigame_id:
                    return m.get("config", {})
        except Exception:
            pass
        return {"target_score": 30, "spawn_interval": 45, "fall_speed": 6}

    # -------------- 事件 --------------
    def handle_events(self, events):
        for event in events:
            if event.type == pygame.KEYDOWN:
                if event.key == pygame.K_ESCAPE:
                    self._return()
                elif self.game_over and event.key in (pygame.K_SPACE, pygame.K_RETURN):
                    self._return()
                elif self.kind == "bird" and not self.game_over and event.key in (
                    pygame.K_SPACE, pygame.K_UP, pygame.K_w, pygame.K_j
                ):
                    self.bird_vy = self.flap
                elif self.kind == "memory" and not self.game_over:
                    self._handle_memory_key(event)
                elif self.kind == "quiz" and not self.game_over:
                    self._handle_quiz_key(event)
            elif (event.type == pygame.MOUSEBUTTONDOWN and event.button == 1
                  and self.kind == "battle" and not self.game_over):
                self._attack()

    # ---- memory 小游戏 ----
    @staticmethod
    def _rand_number(n):
        return "".join(str(random.randint(0, 9)) for _ in range(n))

    def _handle_memory_key(self, event):
        if self._phase == "show":
            return
        if event.key == pygame.K_BACKSPACE:
            self.input_buffer = self.input_buffer[:-1]
        elif event.unicode.isdigit() and len(self.input_buffer) < self.difficulty:
            self.input_buffer += event.unicode
        elif event.key in (pygame.K_RETURN, pygame.K_KP_ENTER):
            if len(self.input_buffer) == self.difficulty:
                self._judge_memory()

    def _judge_memory(self):
        if self.input_buffer == self.current_number:
            self.round += 1
            self.score += 1
            self._last_result = "right"
            self.difficulty += 1
            if self.round >= self.target_rounds:
                self.game_over = True
                self.win = True
                return
        else:
            self.lives -= 1
            self._last_result = "wrong"
            if self.lives <= 0:
                self.game_over = True
                self.win = False
                return
        # 下一轮
        self.current_number = self._rand_number(self.difficulty)
        self.input_buffer = ""
        self._phase = "show"
        self._phase_timer = 0

    # ---- quiz 小游戏 ----
    QUIZ_BANK = [
        {
            "q": "星缘学院中，负责管理校园大门志愿者的学生组织是？",
            "a": ["学生会", "志愿者协会", "社团联合会", "研究院"], "c": 1,
        },
        {
            "q": "1, 1, 2, 3, 5, 8, 13, 下一个数是？",
            "a": ["17", "19", "21", "24"], "c": 2,
        },
        {
            "q": "水的化学式是？",
            "a": ["H2O", "CO2", "O2", "H2SO4"], "c": 0,
        },
        {
            "q": "下列哪种动物属于鸟类？",
            "a": ["蝙蝠", "海豚", "企鹅", "蜻蜓"], "c": 2,
        },
        {
            "q": "中国的首都是？",
            "a": ["上海", "北京", "深圳", "西安"], "c": 1,
        },
        {
            "q": "星缘学院实验楼里的研究员最喜欢的颜色是？",
            "a": ["蓝色", "绿色", "黄色", "橙色"], "c": 0,
        },
        {
            "q": "2的10次方等于？",
            "a": ["512", "1024", "2048", "256"], "c": 1,
        },
        {
            "q": "图书管理员最喜欢借给你的书是？",
            "a": ["菜谱大全", "高等数学", "占星术入门", "漫画"], "c": 1,
        },
    ]

    def _pick_quiz_questions(self, count):
        bank = list(self.QUIZ_BANK)
        random.shuffle(bank)
        return bank[: min(count, len(bank))]

    def _handle_quiz_key(self, event):
        if self.answered:
            if event.key in (pygame.K_SPACE, pygame.K_RETURN):
                self._next_question()
            return
        # 1/2/3/4 或 小键盘 1234
        idx = None
        if pygame.K_1 <= event.key <= pygame.K_4:
            idx = event.key - pygame.K_1
        elif pygame.K_KP1 <= event.key <= pygame.K_KP4:
            idx = event.key - pygame.K_KP1
        elif event.key == pygame.K_a: idx = 0
        elif event.key == pygame.K_b: idx = 1
        elif event.key == pygame.K_c: idx = 2
        elif event.key == pygame.K_d: idx = 3
        if idx is not None and 0 <= idx < len(self.questions[self.q_index]["a"]):
            self._submit_quiz(idx)

    def _submit_quiz(self, idx):
        q = self.questions[self.q_index]
        ok = idx == q["c"]
        self.answered = True
        self.selected = idx
        self._feedback = (ok, q["c"])
        self._fb_timer = 80
        if ok:
            self.right += 1
            self.score += 1

    def _next_question(self):
        self.q_index += 1
        self.selected = None
        self.answered = False
        self._feedback = None
        self._fb_timer = 0
        if self.q_index >= len(self.questions):
            self.game_over = True
            self.win = self.right >= self.target_score
            return

    def _return(self):
        if self.return_map_id:
            self.switch_to("map", map_id=self.return_map_id, returning=True)
        else:
            self.switch_to("title")

    # -------------- 更新 --------------
    def update(self):
        """每帧更新：根据 self.kind 分派到不同小游戏。"""
        if self.game_over:
            return
        if self.kind == "bird":
            self._update_bird()
            return
        if self.kind == "chase":
            self._update_chase()
            return
        if self.kind == "memory":
            self._update_memory()
            return
        if self.kind == "quiz":
            self._update_quiz()
            return
        if self.kind == "battle":
            self._update_battle()
            return
        # catch / dodge 共用的“左右移动 + 下落物品”主循环
        keys = pygame.key.get_pressed()
        if keys[pygame.K_LEFT] or keys[pygame.K_a]:
            self.player_rect.x -= self.player_speed
        if keys[pygame.K_RIGHT] or keys[pygame.K_d]:
            self.player_rect.x += self.player_speed
        self.player_rect.clamp_ip(pygame.Rect(0, 0, SCREEN_WIDTH, SCREEN_HEIGHT))

        # 按 spawn_interval 生成一批物品
        self.timer += 1
        if self.timer % self.spawn_interval == 0:
            for _ in range(max(1, self.spawn_count)):
                x = random.randint(0, max(1, SCREEN_WIDTH - self.item_size))
                self.items.append(pygame.Rect(x, -self.item_size, self.item_size, self.item_size))

        # 物品下落 + 碰撞处理
        for it in self.items[:]:
            it.y += self.fall_speed
            if it.top > SCREEN_HEIGHT:
                self.items.remove(it)
                if self.kind == "catch":
                    # 星光接物：有一颗星星掉落没接住 → 整局失败
                    self.game_over = True
                    self.win = False
                    return
                else:
                    # 星尘躲避：躲过一个物品 +1 分，累计达到 target_score 获胜
                    self.score += 1
                    if self.score >= self.target_score:
                        self.game_over = True
                        self.win = True
                        return
            elif it.colliderect(self.player_rect):
                self.items.remove(it)
                if self.kind == "catch":
                    # 星光接物：接到一颗 +1，累计达到 target_score 获胜
                    self.score += 1
                    if self.score >= self.target_score:
                        self.game_over = True
                        self.win = True
                        return
                else:
                    # 星尘躲避：被星尘击中 → 失败
                    self.game_over = True
                    self.win = False
                    return

    # ---- chase（追鸟挑战）----
    def _update_chase(self):
        # 玩家上下左右四向移动
        keys = pygame.key.get_pressed()
        if keys[pygame.K_LEFT] or keys[pygame.K_a]:
            self.player_rect.x -= self.player_speed
        if keys[pygame.K_RIGHT] or keys[pygame.K_d]:
            self.player_rect.x += self.player_speed
        if keys[pygame.K_UP] or keys[pygame.K_w]:
            self.player_rect.y -= self.player_speed
        if keys[pygame.K_DOWN] or keys[pygame.K_s]:
            self.player_rect.y += self.player_speed
        self.player_rect.clamp_ip(pygame.Rect(0, 0, SCREEN_WIDTH, SCREEN_HEIGHT))

        # 飞鸟逃跑逻辑：若玩家接近就反方向加速，否则偶尔随机转向
        self.timer += 1
        pcx, pcy = self.player_rect.centerx, self.player_rect.centery
        bcx, bcy = self.bird_rect.centerx, self.bird_rect.centery
        dist = ((pcx - bcx) ** 2 + (pcy - bcy) ** 2) ** 0.5
        if dist < 220:
            # 逃离玩家
            bdx = bcx - pcx
            bdy = bcy - pcy
            if abs(bdx) < 1 and abs(bdy) < 1:
                bdx = random.choice([-1, 1]); bdy = random.choice([-1, 1])
            norm = max(0.001, (bdx * bdx + bdy * bdy) ** 0.5)
            self.bird_dx = bdx / norm * self.bird_speed * 1.2
            self.bird_dy = bdy / norm * self.bird_speed * 1.2
            self.bird_dx += random.uniform(-0.3, 0.3)
            self.bird_dy += random.uniform(-0.3, 0.3)
            self.bird_change = max(10, self.bird_change - 1)
        else:
            self.bird_change -= 1
            if self.bird_change <= 0:
                self.bird_dx = random.uniform(-1, 1) * self.bird_speed
                self.bird_dy = random.uniform(-0.8, 0.8) * self.bird_speed
                self.bird_change = random.randint(90, 240)
        self.bird_rect.x += int(self.bird_dx)
        self.bird_rect.y += int(self.bird_dy)
        # 屏幕边界反弹
        if self.bird_rect.left < 10:
            self.bird_rect.left = 10; self.bird_dx = abs(self.bird_dx)
        if self.bird_rect.right > SCREEN_WIDTH - 10:
            self.bird_rect.right = SCREEN_WIDTH - 10; self.bird_dx = -abs(self.bird_dx)
        if self.bird_rect.top < 10:
            self.bird_rect.top = 10; self.bird_dy = abs(self.bird_dy)
        if self.bird_rect.bottom > SCREEN_HEIGHT - 10:
            self.bird_rect.bottom = SCREEN_HEIGHT - 10; self.bird_dy = -abs(self.bird_dy)

        # 追上 = 玩家与鸟相交 → 胜利
        if self.player_rect.colliderect(self.bird_rect):
            self.game_over = True
            self.win = True
            return
        # 超时 → 失败
        elapsed = time.time() - self._start_time
        if elapsed >= self.time_limit:
            self.game_over = True
            self.win = False

    # ---- memory ----
    def _update_memory(self):
        if self._phase == "show":
            self._phase_timer += 1
            if self._phase_timer >= self.show_duration:
                self._phase = "input"
                self._phase_timer = 0
        elif self._phase == "result":
            self._phase_timer += 1
            if self._phase_timer >= 50:
                # 结果会在 _judge_memory 里自动切到下一轮 show，这里只做兜底
                pass

    # ---- quiz ----
    def _update_quiz(self):
        if self._fb_timer > 0:
            self._fb_timer -= 1
            if self._fb_timer <= 0 and self.answered and self.q_index < len(self.questions) - 1:
                self._next_question()
            elif self._fb_timer <= 0 and self.answered and self.q_index >= len(self.questions) - 1:
                # 最后一题 → 等待按空格才真正进入结算
                pass

    # ---- battle（鼠标弹幕战）----
    def _attack(self):
        if self.attack_timer > 0:
            return
        self.attack_timer = self.attack_cooldown
        self.enemy_hp = max(0, self.enemy_hp - self.attack_damage)
        self.slashes.append([self.enemy_rect.centerx, self.enemy_rect.centery, 14])
        if self.enemy_hp <= 0:
            self.game_over = True
            self.win = True

    def _update_battle(self):
        keys = pygame.key.get_pressed()
        dx = (1 if keys[pygame.K_RIGHT] or keys[pygame.K_d] else 0) - (1 if keys[pygame.K_LEFT] or keys[pygame.K_a] else 0)
        dy = (1 if keys[pygame.K_DOWN] or keys[pygame.K_s] else 0) - (1 if keys[pygame.K_UP] or keys[pygame.K_w] else 0)
        self.player_rect.x += dx * self.player_speed
        self.player_rect.y += dy * self.player_speed
        self.player_rect.clamp_ip(pygame.Rect(28, 118, SCREEN_WIDTH - 56, SCREEN_HEIGHT - 160))
        self.timer += 1
        self.attack_timer = max(0, self.attack_timer - 1)
        self.invincible_timer = max(0, self.invincible_timer - 1)
        for slash in self.slashes[:]:
            slash[2] -= 1
            if slash[2] <= 0:
                self.slashes.remove(slash)

        self.enemy_timer += 1
        self.phase = 2 if self.enemy_hp <= self.enemy_max_hp * 0.55 else 1
        # 第二阶段提高射速并发射扇形弹幕，玩家必须持续走位。
        interval = 23 if self.phase == 2 else 38
        if self.enemy_timer % interval == 0:
            target = pygame.Vector2(self.player_rect.center) - pygame.Vector2(self.enemy_rect.center)
            if target.length_squared() == 0:
                target = pygame.Vector2(0, 1)
            target = target.normalize()
            angles = (-0.22, 0, 0.22) if self.phase == 2 else (0,)
            for angle in angles:
                velocity = target.rotate(angle * 57.2958) * (5.0 if self.phase == 2 else 4.2)
                self.shots.append([pygame.Vector2(self.enemy_rect.center), velocity, 9])

        for shot in self.shots[:]:
            shot[0] += shot[1]
            shot_rect = pygame.Rect(int(shot[0].x - shot[2]), int(shot[0].y - shot[2]), shot[2] * 2, shot[2] * 2)
            if shot_rect.colliderect(self.player_rect):
                self.shots.remove(shot)
                if self.invincible_timer == 0:
                    self.player_hp = max(0, self.player_hp - 9)
                    self.invincible_timer = 42
                    if self.player_hp <= 0:
                        self.game_over = True
                        self.win = False
                        return
            elif not pygame.Rect(0, 100, SCREEN_WIDTH, SCREEN_HEIGHT - 100).colliderect(shot_rect):
                self.shots.remove(shot)

    def _update_bird(self):
        """飞鸟挑战（Flappy 风格）主循环。

        规则：
          - 小鸟初始在屏幕左 1/3，纵向速度 bird_vy；空格/W/↑/J 触发 flap（速度重置为负=向上跳）
          - 每帧 gravity 作用 bird_vy，bird_rect.y 随速度变化
          - 顶出 (top <= 0) 或掉地 (bottom >= SCREEN_HEIGHT - 40) 失败
          - 每 pipe_interval 帧生成一对管道；gap_top 随机（保证可通行）
          - 小鸟完全越过管道右侧即 +1 分（用 id(p) 去重，避免同管道累计多帧得分）
          - 碰到上下管道任一段 → 失败
          - 得分 >= target_score → 胜利并返回地图
        """
        # 物理：重力 + 速度
        self.bird_vy += self.gravity
        self.bird_rect.y += int(self.bird_vy)
        # 顶/底界外 = 失败
        if self.bird_rect.top <= 0 or self.bird_rect.bottom >= SCREEN_HEIGHT - 40:
            self.game_over = True
            self.win = False
            return

        self.timer += 1
        if self.timer % self.pipe_interval == 0:
            # 留出上下各 120px 空间再选 gap_top，确保至少能塞进一个 gap 高度
            gap_top = random.randint(120, max(120,
                SCREEN_HEIGHT - 120 - self.pipe_gap))
            self.pipes.append([SCREEN_WIDTH + 20, gap_top])

        for p in self.pipes[:]:
            p[0] -= self.pipe_speed
            x, gap_top = p
            # 过线得分：小鸟左边界超过管道右边界才算“穿过去”，按管道对象 id 去重
            if x + self.pipe_w < self.bird_rect.left and id(p) not in self.scored_x:
                self.scored_x.add(id(p))
                self.score += 1
                if self.score >= self.target_score:
                    self.game_over = True
                    self.win = True
                    return
            if x + self.pipe_w < -10:
                self.pipes.remove(p)
                continue
            # 碰撞检测：上管子 [x, 0, pipe_w, gap_top]，下管子 [x, gap_top+gap, pipe_w, SCREEN_HEIGHT-gap_top-gap-40]
            pipe_top = pygame.Rect(x, 0, self.pipe_w, gap_top)
            pipe_bottom_y = gap_top + self.pipe_gap
            pipe_bottom = pygame.Rect(x, pipe_bottom_y, self.pipe_w,
                                      max(0, SCREEN_HEIGHT - 40 - pipe_bottom_y))
            if self.bird_rect.colliderect(pipe_top) or self.bird_rect.colliderect(pipe_bottom):
                self.game_over = True
                self.win = False
                return

    # -------------- 绘制 --------------
    def draw(self, screen):
        if self.kind == "dodge":
            draw_gradient(screen, (24, 48, 70), (63, 104, 103))
            self._draw_hud(screen, "星尘躲避", f"躲开星尘直到 {self.target_score} 分")
        elif self.kind == "bird":
            draw_gradient(screen, (126, 196, 223), (240, 228, 187))
            self._draw_hud(screen, "飞鸟挑战", f"穿过 {self.target_score} 个管道")
            # 地面
            pygame.draw.rect(screen, (90, 68, 58),
                             pygame.Rect(0, SCREEN_HEIGHT - 40, SCREEN_WIDTH, 40))
            # 管道
            for x, gap_top in self.pipes:
                pygame.draw.rect(screen, (88, 172, 92),
                                 pygame.Rect(x, 0, self.pipe_w, gap_top),
                                 border_radius=6)
                pipe_bottom_y = gap_top + self.pipe_gap
                pygame.draw.rect(screen, (88, 172, 92),
                                 pygame.Rect(x, pipe_bottom_y, self.pipe_w,
                                             SCREEN_HEIGHT - 40 - pipe_bottom_y),
                                 border_radius=6)
                # 管帽
                pygame.draw.rect(screen, (64, 132, 68),
                                 pygame.Rect(x - 4, max(0, gap_top - 14), self.pipe_w + 8, 14),
                                 border_radius=3)
                cap_bottom = pygame.Rect(x - 4, pipe_bottom_y, self.pipe_w + 8, 14)
                pygame.draw.rect(screen, (64, 132, 68), cap_bottom, border_radius=3)
            # 小鸟（黄色椭圆身子 + 眼睛 + 橙色三角喙）
            r = self.bird_rect
            pygame.draw.ellipse(screen, (253, 216, 106), r)
            pygame.draw.circle(screen, (255, 255, 255), (r.centerx - 4, r.centery - 4), 4)
            pygame.draw.circle(screen, (60, 48, 40), (r.centerx - 4, r.centery - 4), 2)
            pygame.draw.polygon(screen, (232, 104, 68), [
                (r.right, r.centery), (r.right + 12, r.centery - 4), (r.right, r.centery + 4)
            ])
        elif self.kind == "chase":
            draw_gradient(screen, (116, 168, 224), (218, 220, 240))
            elapsed = time.time() - self._start_time
            left_s = max(0.0, self.time_limit - elapsed)
            self._draw_hud(screen, "追鸟挑战", f"追上飞鸟！剩余 {left_s:.1f}s")
            # 玩家（蓝色角色）
            pr = self.player_rect
            pygame.draw.rect(screen, (80, 130, 220),
                             pygame.Rect(pr.x + 4, pr.y + 4, pr.width - 8, pr.height - 8),
                             border_radius=10)
            pygame.draw.rect(screen, (255, 230, 200),
                             pygame.Rect(pr.x + pr.width // 4, pr.y + 4,
                                         pr.width // 2, pr.height // 3),
                             border_radius=8)
            # 飞鸟（带方向）
            r = self.bird_rect
            pygame.draw.ellipse(screen, (253, 216, 106), r)
            eye_x = r.centerx - 4 if self.bird_dx >= 0 else r.centerx + 4
            pygame.draw.circle(screen, (255, 255, 255), (eye_x, r.centery - 4), 4)
            pygame.draw.circle(screen, (60, 48, 40), (eye_x, r.centery - 4), 2)
            if self.bird_dx >= 0:
                pts = [(r.right, r.centery), (r.right + 10, r.centery - 3), (r.right, r.centery + 3)]
            else:
                pts = [(r.left, r.centery), (r.left - 10, r.centery - 3), (r.left, r.centery + 3)]
            pygame.draw.polygon(screen, (232, 104, 68), pts)
            # 翅膀
            phase = self.timer % 12
            if phase < 6:
                wing_pts = [(r.centerx, r.centery - 6),
                            (r.centerx + 10, r.centery - 16),
                            (r.centerx - 2, r.centery - 2)]
            else:
                wing_pts = [(r.centerx, r.centery + 4),
                            (r.centerx + 12, r.centery + 10),
                            (r.centerx - 2, r.centery - 2)]
            pygame.draw.polygon(screen, (236, 188, 78), wing_pts)
        elif self.kind == "memory":
            draw_gradient(screen, (44, 54, 98), (74, 82, 148))
            self._draw_memory(screen)
        elif self.kind == "quiz":
            draw_gradient(screen, (40, 86, 96), (80, 130, 130))
            self._draw_quiz(screen)
        elif self.kind == "battle":
            draw_gradient(screen, (19, 25, 55), (87, 38, 70))
            self._draw_hud(screen, "深渊魔像", "左键攻击 · WASD / 方向键走位 · 二阶段弹幕会强化")
            self._draw_battle(screen)
        else:  # catch
            draw_gradient(screen, (34, 45, 83), (101, 64, 98))
            self._draw_hud(screen, "星光接物", f"收集 {self.target_score} 颗星星")
            color = MINT
            pygame.draw.rect(screen, color, self.player_rect, border_radius=8)
            for it in self.items:
                pygame.draw.circle(screen, GOLD, it.center, it.width // 2)

        # dodge 也需要画玩家和掉落
        if self.kind == "dodge":
            color = MINT
            pygame.draw.rect(screen, color, self.player_rect, border_radius=8)
            for it in self.items:
                pygame.draw.circle(screen, PINK, it.center, it.width // 2)

        if self.game_over:
            # 胜负覆盖提示
            msg = "成功！按空格返回" if self.win else "失败！按空格返回"
            draw_fitted_center(screen, msg, (SCREEN_WIDTH // 2, SCREEN_HEIGHT // 2),
                               SCREEN_WIDTH - 80, 36, (255, 225, 190))

        # 操作提示
        if self.kind == "bird":
            tip = "空格 / ↑ / W 跳跃 | ESC 返回"
        elif self.kind == "chase":
            tip = "← → ↑ ↓ 或 WASD 追上飞鸟！| ESC 返回"
        elif self.kind == "memory":
            tip = "记住数字 → 键入数字并回车  | ESC 返回"
        elif self.kind == "quiz":
            tip = "按 1/2/3/4 或 A/B/C/D 选择答案 | ESC 返回"
        elif self.kind == "battle":
            tip = "鼠标左键攻击 | 躲开弹幕 | ESC 返回"
        else:
            tip = "← → 移动 | ESC 返回"
        draw_fitted_text(screen, tip, (16, SCREEN_HEIGHT - 50, 700, 30), 20, WHITE, 12)

    # ---- memory 绘制 ----
    def _draw_memory(self, screen):
        self._draw_hud(screen, "数字记忆",
                       f"第 {self.round + 1} / {self.target_rounds} 关   剩余 {self.lives} 次机会")
        # 中央大面板
        panel = pygame.Rect(SCREEN_WIDTH // 2 - 300, 180, 600, 260)
        draw_panel(screen, panel, (28, 32, 60, 230), (255, 222, 180), 18)
        if self._phase == "show":
            # 显示数字
            big_num = self.current_number
            # 剩余时间
            left = max(0, self.show_duration - self._phase_timer)
            pct = left / max(1, self.show_duration)
            # 剩余时间条
            bar = pygame.Rect(panel.x + 40, panel.y + 20, panel.width - 80, 10)
            draw_panel(screen, bar, (10, 16, 32, 220), (230, 210, 255), 5, shadow=False)
            bar2 = pygame.Rect(bar.x, bar.y, int(bar.width * pct), bar.height)
            pygame.draw.rect(screen, GOLD, bar2, border_radius=5)
            # 数字（大字号，逐字淡入效果略）
            font_sz = 96 if len(big_num) <= 5 else (72 if len(big_num) <= 7 else 56)
            draw_fitted_center(screen, big_num,
                               (SCREEN_WIDTH // 2, panel.y + 150),
                               panel.width - 40, font_sz, WHITE)
            draw_fitted_center(screen, "请记住这串数字…",
                               (SCREEN_WIDTH // 2, panel.y + 230), 400, 18, (230, 220, 255))
        else:
            # 输入阶段
            draw_fitted_center(screen, f"请输入 {self.difficulty} 位数字",
                               (SCREEN_WIDTH // 2, panel.y + 50), 500, 24, (250, 240, 220))
            filled = self.input_buffer.ljust(self.difficulty, "_")
            # 每字一格
            cell_w = min(70, (panel.width - 80) // self.difficulty)
            total_w = cell_w * self.difficulty
            start_x = SCREEN_WIDTH // 2 - total_w // 2
            for i, ch in enumerate(filled):
                r = pygame.Rect(start_x + i * cell_w + 2, panel.y + 90, cell_w - 4, 80)
                draw_panel(screen, r, (16, 24, 50, 240), (200, 220, 255), 10, shadow=False)
                if ch != "_":
                    draw_fitted_center(screen, ch, r.center, cell_w - 20, 48, GOLD)
            draw_fitted_center(screen, f"输入完毕按回车确认"
                               + (f"    上轮: {'正确 ✓' if self._last_result=='right' else '错误 ✗'}"
                                  if self._last_result else ""),
                               (SCREEN_WIDTH // 2, panel.y + 220), 520, 20,
                               (255, 220, 200))

    # ---- quiz 绘制 ----
    def _draw_quiz(self, screen):
        done = self.q_index + 1 if self.answered and self.q_index >= len(self.questions) - 1 else self.q_index
        self._draw_hud(screen, "星缘问答",
                       f"第 {min(self.q_index + 1, len(self.questions))} / {len(self.questions)} 题  "
                       f"对 {self.right} / 目标 {self.target_score}")
        # 问题面板
        if self.q_index < len(self.questions):
            q = self.questions[self.q_index]
            panel = pygame.Rect(SCREEN_WIDTH // 2 - 440, 120, 880, 200)
            draw_panel(screen, panel, (28, 46, 58, 230), (255, 222, 180), 16)
            draw_fitted_text(screen, q["q"],
                             (panel.x + 24, panel.y + 24, panel.width - 48, panel.height - 48),
                             28, WHITE, 18, True)
            # 4 个选项
            btn_w, btn_h = 820, 64
            bx = SCREEN_WIDTH // 2 - btn_w // 2
            base_y = 340
            opt_color = (240, 236, 220)
            for i, opt in enumerate(q["a"]):
                r = pygame.Rect(bx, base_y + i * (btn_h + 10), btn_w, btn_h)
                bg = (28, 46, 58, 230)
                outline = (230, 216, 170)
                # 选中 / 正确 / 错误高亮
                ok, correct = (False, None)
                if self._feedback is not None:
                    ok, correct = self._feedback
                border = (120, 220, 140) if (correct == i) else \
                         ((220, 110, 120) if (self.selected == i and correct != i) else outline)
                draw_panel(screen, r, bg, border, 12, shadow=False)
                label = f"{chr(ord('A')+i)}. {opt}"
                draw_fitted_text(screen, label,
                                 (r.x + 18, r.y + 10, r.width - 36, r.height - 20),
                                 24, opt_color, 14, True)
                # 按键提示
                draw_fitted_text(screen, f"{i+1}",
                                 (r.right - 48, r.y + 16, 32, r.height - 32),
                                 22, (180, 200, 255), 12, align="center")

            # 反馈文字
            if self._feedback is not None:
                ok, _c = self._feedback
                msg = "回答正确 ✓" if ok else f"正确答案是 {chr(ord('A')+_c)}"
                color = (140, 255, 170) if ok else (255, 170, 170)
                draw_fitted_center(screen, msg,
                                   (SCREEN_WIDTH // 2, base_y + 4 * (btn_h + 10) + 18),
                                   600, 24, color)
                if self.q_index < len(self.questions) - 1:
                    draw_fitted_center(screen, "按空格进入下一题",
                                       (SCREEN_WIDTH // 2, base_y + 4 * (btn_h + 10) + 46),
                                       600, 18, (230, 230, 255))
                else:
                    draw_fitted_center(screen, "按空格查看结果",
                                       (SCREEN_WIDTH // 2, base_y + 4 * (btn_h + 10) + 46),
                                       600, 18, (230, 230, 255))

    def _draw_hud(self, screen, title, subtitle):
        draw_scene_layer(screen, f"小游戏 · {title}")
        draw_fitted_text(screen, title, (24, 14, 300, 54), 40, WHITE, 20, True)
        draw_fitted_text(screen, subtitle, (30, 68, 800, 34), 22, (255, 220, 190), 12)
        # 右上角得分/进度（根据小游戏类型展示不同信息）
        if self.kind == "memory":
            txt = f"关卡: {self.round} / {self.target_rounds}   命: {self.lives}"
        elif self.kind == "quiz":
            txt = f"答对: {self.right}"
        elif self.kind == "chase":
            txt = "追!"
        elif self.kind == "battle":
            txt = f"阶段 {self.phase}"
        else:
            txt = f"得分: {self.score} / {self.target_score}"
        draw_fitted_text(screen, txt,
                         (SCREEN_WIDTH - 260, 18, 240, 54), 30, WHITE, 16, align="center")

    def _draw_battle(self, screen):
        # 敌人血条：宽度固定，避免血量变化导致布局跳动。
        bar = pygame.Rect(240, 92, 800, 20)
        pygame.draw.rect(screen, (34, 16, 35), bar, border_radius=8)
        hp_width = int(bar.width * self.enemy_hp / max(1, self.enemy_max_hp))
        pygame.draw.rect(screen, (238, 72, 103), (bar.x, bar.y, hp_width, bar.height), border_radius=8)
        pygame.draw.rect(screen, (255, 220, 182), bar, width=2, border_radius=8)
        draw_fitted_center(screen, f"魔像 {self.enemy_hp} / {self.enemy_max_hp}", (SCREEN_WIDTH // 2, 102), 500, 16, WHITE)
        # 敌人核心与装甲
        er = self.enemy_rect
        pygame.draw.ellipse(screen, (101, 42, 104), er)
        pygame.draw.ellipse(screen, (230, 83, 116), er.inflate(-34, -20))
        pygame.draw.circle(screen, (255, 226, 140), er.center, 18)
        pygame.draw.circle(screen, (255, 255, 220), er.center, 7)
        for shot in self.shots:
            pygame.draw.circle(screen, (255, 153, 94), (int(shot[0].x), int(shot[0].y)), shot[2])
            pygame.draw.circle(screen, (255, 236, 175), (int(shot[0].x), int(shot[0].y)), max(2, shot[2] // 3))
        for x, y, _ in self.slashes:
            pygame.draw.circle(screen, (255, 236, 174), (x, y), 42, width=4)
        pr = self.player_rect
        if self.invincible_timer == 0 or self.invincible_timer % 6 < 3:
            pygame.draw.polygon(screen, (110, 222, 208), [(pr.centerx, pr.top), (pr.right, pr.bottom), (pr.centerx, pr.bottom - 10), (pr.left, pr.bottom)])
            pygame.draw.circle(screen, (255, 230, 191), (pr.centerx, pr.centery - 4), 8)
        player_bar = pygame.Rect(28, SCREEN_HEIGHT - 76, 270, 14)
        pygame.draw.rect(screen, (33, 18, 38), player_bar, border_radius=7)
        pygame.draw.rect(screen, (108, 224, 158), (player_bar.x, player_bar.y, int(player_bar.width * self.player_hp / max(1, self.player_max_hp)), player_bar.height), border_radius=7)
        draw_fitted_text(screen, f"生命 {self.player_hp} / {self.player_max_hp}", (28, SCREEN_HEIGHT - 108, 280, 28), 18, WHITE, 12)
