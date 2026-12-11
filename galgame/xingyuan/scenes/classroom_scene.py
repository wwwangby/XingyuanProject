# scenes/classroom_scene.py
import pygame
from scenes.base_scene import BaseScene
from settings import *
from sprites.player import Player
from sprites.trigger import Trigger
from ui_theme import *
from content_manager import ContentManager
from map_runtime import MapWorld
from action_runner import run_actions


class ClassroomScene(BaseScene):
    # 这个构造函数负责初始化教室场景，包括玩家位置、范围和出口门的位置。
    def __init__(self, game_state, map_config=None, building_id="classroom_main", content=None,
                 global_ctx=None, return_map_id=None):
        super().__init__(game_state, global_ctx=global_ctx)
        # 教室场景不需要文字输入，禁用 IME 组合，
        # 这样中文输入法下 WASD / 方向键也能被 pygame 正常捕获。
        try:
            pygame.key.stop_text_input()
        except Exception:
            pass
        self.content = content or ContentManager()
        self.map_config = map_config or {}
        try:
            classroom_config = self.content.load_map(building_id)
        except Exception:
            try:
                self.map_config = self.content.load_map("explore")
            except Exception:
                self.map_config = {}
            buildings = self.map_config.get("explore", {}).get("buildings", [])
            if not buildings:
                buildings = self.map_config.get("buildings", [])
            classroom_config = next((item for item in buildings if item.get("id") == building_id), None)
            classroom_config = classroom_config or self.map_config.get("classroom", {})
        if not classroom_config.get("entrance"):
            try:
                legacy = self.content.load_map_config()
                classroom_config = next(
                    (item for item in legacy.get("buildings", [])
                     if item.get("id") == building_id),
                    classroom_config,
                )
            except Exception:
                pass
        if not self.map_config:
            try:
                self.map_config = self.content.load_map("campus_main")
            except Exception:
                self.map_config = {}
        self.building_id = building_id
        self.return_map_id = return_map_id or "campus_main"
        self.building_name = classroom_config.get("name", "建筑内部")
        self.game_state.current_map = building_id
        entry_spawn = tuple(classroom_config.get(
            "entry_spawn", classroom_config.get("spawn", (600, 560))
        ))
        saved_position = game_state.scene_positions.get(building_id, entry_spawn)
        # 出生点位于右下门口内侧，进入场景后可以立即看到出口和走廊。
        self.player = Player(saved_position)
        # room_rect 表示教学楼内部边界，防止角色跑出画面。
        self.interior = classroom_config.get("interior", {})
        self.room_rect = pygame.Rect(self.interior.get("room", ()))
        # 中央天井是不可进入的开放空间，四周墙体组成回字形走廊。
        self.courtyard_rect = pygame.Rect(self.interior.get("courtyard", ()))
        self.courtyard_walls = [pygame.Rect(wall) for wall in self.interior.get("courtyard_walls", [])]
        indoor_data = dict(classroom_config)
        indoor_data["collision_boxes"] = list(classroom_config.get("collision_boxes", []))
        indoor_data["collision_boxes"].extend(self.interior.get("courtyard_walls", []))
        self.world = MapWorld(indoor_data)
        # exit_rect 表示教室门/出口区域，碰到它就离开教学楼。
        exit_rect = classroom_config.get("exit")
        if not exit_rect:
            for trigger in classroom_config.get("triggers", []):
                actions = trigger.get("actions", [])
                if any(action.get("type") == "map" and
                       action.get("id") == "map:campus_main" for action in actions):
                    exit_rect = trigger.get("rect")
                    break
        self.exit_rect = pygame.Rect(exit_rect or (0, 0, 1, 1))
        entrance = pygame.Rect(classroom_config.get("entrance", (0, 0, 1, 1)))
        return_entrance = pygame.Rect(classroom_config.get("return_entrance", entrance))
        self.return_position = self._find_safe_return_position(return_entrance)
        # 返回点位于入口外侧，且按玩家宽度居中，避免回到校园后卡在墙内。
        self.npc_triggers = self.world.interactors
        self.current_interaction = None
        self.inventory_visible = False
        self._lighting_surface = pygame.Surface(
            (SCREEN_WIDTH, SCREEN_HEIGHT), pygame.SRCALPHA
        )
        self._lighting_minute = None
        # 创建提示文字，显示当前在教室中并提示出口位置。
        self.font = make_font(38)
        self.tip = classroom_config.get("exit_tip", "走到门口离开建筑")

    def _find_safe_return_position(self, entrance):
        """从入口外侧向下寻找不与校园建筑墙体重叠的出生点。"""
        outdoor_world = MapWorld(self.map_config)
        x = entrance.centerx - self.player.rect.width // 2
        for distance in range(8, 208, 8):
            candidate = pygame.Rect(x, entrance.bottom + distance, self.player.rect.width, self.player.rect.height)
            if not any(candidate.colliderect(box) for box in outdoor_world.collision_boxes):
                return candidate.topleft
        return (x, entrance.bottom + 8)

    # 处理键盘事件和玩家移动，控制教室内走动。
    def handle_events(self, events):
        event_dx = event_dy = 0
        direction_event = False
        # 监听 ESC 键，直接返回校园地图。
        for event in events:
            if event.type == pygame.KEYDOWN:
                if event.key == pygame.K_ESCAPE:
                    self.switch_to("map", map_id=self.return_map_id or "main_building",
                                   returning=True, spawn=self.return_position)
                elif event.key == pygame.K_b:
                    # 拾取学生身份牌后解锁背包，按 B 切换背包面板
                    if self.game_state.inventory.enabled:
                        self.inventory_visible = not self.inventory_visible
                elif event.key == pygame.K_f or event.key == pygame.K_RETURN or event.key == pygame.K_SPACE:
                    self._refresh_interaction()
                    self._activate_interaction()
                # WASD 与方向键等效；用 event.key（物理键码）而非 event.unicode，
                # 这样无论中/英文输入法都能稳定识别。
                elif event.key in (pygame.K_LEFT, pygame.K_a):
                    event_dx -= PLAYER_SPEED
                    direction_event = True
                elif event.key in (pygame.K_RIGHT, pygame.K_d):
                    event_dx += PLAYER_SPEED
                    direction_event = True
                elif event.key in (pygame.K_UP, pygame.K_w):
                    event_dy -= PLAYER_SPEED
                    direction_event = True
                elif event.key in (pygame.K_DOWN, pygame.K_s):
                    event_dy += PLAYER_SPEED
                    direction_event = True

        # 读取方向键，计算下一步移动值。
        if direction_event:
            dx, dy = event_dx, event_dy
        else:
            keys = pygame.key.get_pressed()
            # WASD 与方向键等效，支持持续按住移动
            dx = (PLAYER_SPEED if keys[pygame.K_RIGHT] or keys[pygame.K_d] else 0) - (PLAYER_SPEED if keys[pygame.K_LEFT] or keys[pygame.K_a] else 0)
            dy = (PLAYER_SPEED if keys[pygame.K_DOWN] or keys[pygame.K_s] else 0) - (PLAYER_SPEED if keys[pygame.K_UP] or keys[pygame.K_w] else 0)
        self.player.rect = self.world.move_with_collision(self.player.rect, dx, dy)

        # 保存角色位置，供返回校园时使用。
        self.game_state.save_position(self.building_id, (self.player.rect.x, self.player.rect.y))

    def _activate_interaction(self):
        if self.current_interaction == "exit":
            self.game_state.player_pos = self.return_position
            self.switch_to("map", map_id=self.return_map_id or "campus_main", returning=True)
            return
        if self.current_interaction is not None:
            result = run_actions(
                self.game_state,
                self.current_interaction.actions,
                ctx={"current_map_id": self.building_id},
            )
            if result.scene == "chapter":
                self.switch_to("chapter", return_map_id=self.building_id,
                               return_scene="classroom", **result.kwargs)
            elif result.scene == "map":
                self.switch_to("map", **result.kwargs)

    def _refresh_interaction(self):
        self.current_interaction = None
        if self.player.rect.colliderect(self.exit_rect):
            self.current_interaction = "exit"
            return
        self.current_interaction = self.world.find_interaction(
            self.player.rect, self.game_state, self.building_id
        )

    # 每一帧检查是否进入交互区域，不直接执行交互。
    def update(self):
        self._refresh_interaction()

    # 随机绘制教室布局与出口，并把玩家渲染到场景中。
    def draw(self, screen):
        # 填充室内背景，外圈走廊围绕中央天井形成回字形动线。
        draw_gradient(screen, (241, 229, 215), (198, 178, 169))
        pygame.draw.rect(screen, (227, 211, 196), self.room_rect, border_radius=8)
        pygame.draw.rect(screen, (198, 178, 169), self.courtyard_rect, border_radius=5)
        pygame.draw.rect(screen, (116, 148, 143), self.courtyard_rect, 5, border_radius=5)

        # 四面墙体既表现天井栏杆，也作为实际碰撞箱。
        for wall in self.courtyard_walls:
            pygame.draw.rect(screen, (111, 132, 137), wall, border_radius=3)
            pygame.draw.rect(screen, (242, 202, 157), wall, 2, border_radius=3)

        # 室内门和装饰线均来自地图 JSON，场景只负责绘制。
        for door in self.interior.get("doors", []):
            pygame.draw.rect(screen, (174, 137, 110), door, border_radius=4)
            pygame.draw.rect(screen, (117, 87, 78), door, 2, border_radius=4)

        for line in self.interior.get("lines", []):
            # 门和装饰线只是表现层数据，不参与碰撞判断。
            pygame.draw.line(screen, (178, 153, 143), line[0], line[1], line[2] if len(line) > 2 else 3)
        # 绘制出口门，使用深灰色来区分门体。
        pygame.draw.rect(screen, (104, 74, 75), self.exit_rect, border_radius=5)
        pygame.draw.rect(screen, GOLD, self.exit_rect, 3, border_radius=5)
        # 把人物精灵画到当前屏幕上，并用高亮圆环确保角色清晰可见。
        pygame.draw.ellipse(screen, (255, 218, 142), self.player.rect.inflate(16, 8), 2)
        screen.blit(self.player.image, self.player.rect)
        for trigger in self.npc_triggers:
            pygame.draw.ellipse(screen, (225, 126, 154), trigger.rect, 2)
            draw_text(screen, trigger.label or "同学", (trigger.rect.x, trigger.rect.y - 24), make_font(15), WHITE)
        if self._lighting_minute != self.game_state.game_time_minutes:
            self._lighting_surface.fill(day_night_tint(self.game_state.game_time_minutes))
            self._lighting_minute = self.game_state.game_time_minutes
        screen.blit(self._lighting_surface, (0, 0))
        if self.current_interaction:
            prompt = pygame.Rect(SCREEN_WIDTH // 2 - 150, SCREEN_HEIGHT - 126, 300, 42)
            draw_panel(screen, prompt, (31, 45, 70), (255, 216, 172), 12, shadow=False)
            draw_fitted_center(screen, "按 F 交互", (SCREEN_WIDTH // 2, SCREEN_HEIGHT - 105), 270, 20, WHITE, 12)
        # 显示提示文案：你在当前建筑内部、门口在哪里。
        header = pygame.Rect(25, 20, 370, 86)
        draw_panel(screen, header, (252, 247, 239, 235), (255, 216, 186), 12, shadow=False)
        draw_fitted_text(screen, self.building_name, (45, 28, 330, 36), 34, INK, 18, True)
        draw_fitted_text(screen, "教室 · 与同学交流可提升好感度", (45, 70, 330, 24), 16, MUTED, 10)
        draw_game_clock(
            screen, self.game_state.game_time_minutes,
            pygame.Rect(SCREEN_WIDTH - 168, 20, 135, 36),
        )
        # 背包面板放在 header 右侧，避免遮挡教室内部动线
        draw_inventory_panel(screen, self.game_state.inventory, self.inventory_visible,
                             top_left=(410, 20))
        footer = pygame.Rect(24, SCREEN_HEIGHT - 62, SCREEN_WIDTH - 48, 42)
        draw_panel(screen, footer, (31, 45, 70, 215), (255, 216, 172), 10, shadow=False)
        draw_fitted_text(screen, "方向键 / WASD 移动  ·  F 与同学聊天  ·  B 背包  ·  ESC 返回教学楼",
                 (44, SCREEN_HEIGHT - 54, 620, 26), 17, WHITE, 11)
        draw_fitted_text(screen, f"好感度 {self.game_state.stats.get('charisma')}  ·  总分 {self.game_state.total_score}",
                 (SCREEN_WIDTH - 330, SCREEN_HEIGHT - 54, 280, 26), 17, (255, 220, 170), 11, align="center")