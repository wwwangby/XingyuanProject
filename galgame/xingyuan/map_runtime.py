# map_runtime.py — 地图世界运行时（新协议）
"""
新 MapWorld
- 摄像机：玩家始终居中（默认），世界不限大小，相机限制在世界边界
- 加载底图：优先 FileID (bg_file_id)，兼容旧 background_image
- 碰撞箱：collision_boxes + building walls（当有 walls 时）
- 触发器：加载 triggers[]，并按 GameState 的 trigger_active 同步冻结状态
"""
from __future__ import annotations
import os
import pygame
from settings import SCREEN_HEIGHT, SCREEN_WIDTH
from sprites.trigger import Trigger


class Camera:
    def __init__(self, viewport_size, world_size, center_player=True, scale=1.0):
        self.viewport = pygame.Vector2(viewport_size)
        self.world_size = pygame.Vector2(world_size)
        self.offset = pygame.Vector2(0, 0)
        self.center_player = center_player
        # 世界→屏幕缩放系数：>1 时地图元素放大，玩家相对变小，比例更合理
        self.scale = float(scale)

    def follow(self, target_rect):
        # 玩家在屏幕上居中：offset = 玩家世界中心 * scale - viewport/2
        if self.center_player:
            target = pygame.Vector2(target_rect.center) * self.scale - self.viewport / 2
        else:
            target = pygame.Vector2(target_rect.topleft) * self.scale
        # 世界在屏幕上的可视范围 = world_size * scale
        max_offset = self.world_size * self.scale - self.viewport
        # 若世界比视口小，则居中显示
        if max_offset.x < 0:
            target.x = (self.world_size.x * self.scale - self.viewport.x) / 2
        else:
            target.x = max(0, min(target.x, max_offset.x))
        if max_offset.y < 0:
            target.y = (self.world_size.y * self.scale - self.viewport.y) / 2
        else:
            target.y = max(0, min(target.y, max_offset.y))
        self.offset.x, self.offset.y = target.x, target.y

    def to_screen(self, value):
        if isinstance(value, pygame.Rect):
            # 矩形整体缩放：先按 scale 放大尺寸与坐标，再减 offset
            x = round(value.x * self.scale - self.offset.x)
            y = round(value.y * self.scale - self.offset.y)
            w = round(value.width * self.scale)
            h = round(value.height * self.scale)
            return pygame.Rect(x, y, w, h)
        if isinstance(value, (tuple, list, pygame.Vector2)):
            return (round(value[0] * self.scale - self.offset.x),
                    round(value[1] * self.scale - self.offset.y))
        return value * self.scale - self.offset

    def to_world(self, screen_pos):
        # 屏幕坐标 → 世界坐标：(screen + offset) / scale
        return ((screen_pos[0] + self.offset.x) / self.scale,
                (screen_pos[1] + self.offset.y) / self.scale)


class MapWorld:
    def __init__(self, map_data: dict, viewport_size=(SCREEN_WIDTH, SCREEN_HEIGHT),
                 center_player=True, fallback_root=None, scale=1.0):
        self.data = map_data
        self.map_id = map_data.get("id", "map")
        self.layer = map_data.get("layer", map_data.get("name", "地图"))
        self.world_size = tuple(map_data.get("world_size", viewport_size))
        self.scale = float(scale)
        self.camera = Camera(viewport_size, self.world_size, center_player=center_player, scale=self.scale)
        self.fallback_root = fallback_root

        self.collision_boxes = self._load_collision_boxes()
        self.interactors: list[Trigger] = self._load_interactors()
        self.background_image = self._load_background_image()
        self.background_color = tuple(map_data.get("background_color", (50, 150, 50)))

    # -------------- 碰撞 --------------
    def _load_collision_boxes(self):
        """
        汇总三类碰撞箱：
          1) map_data.collision_boxes          — 世界外框、单独摆放的障碍、教学楼主内部方框等（用户自定义）
          2) buildings[*].walls / outer        — 若建筑写了 walls 数组则用它；否则当 solid_collision=True 退化为 outer
          3) interior.room + courtyard_walls   — 分场景（教学楼内部）专属：庭院四面墙 + room 外框环
        室内的 courtyard_walls 在 main_building 的出口位置需要手动在数组里挖洞，否则玩家被困在庭院里。
        """
        boxes = [pygame.Rect(item) for item in self.data.get("collision_boxes", [])]
        for building in self.data.get("buildings", []):
            walls = building.get("walls", [])
            if walls:
                boxes.extend(pygame.Rect(w) for w in walls)
            elif building.get("solid_collision", True):
                outer = building.get("outer")
                if outer:
                    boxes.append(pygame.Rect(outer))
        # 分场景特有：室内 room + courtyard
        interior = self.data.get("interior")
        if interior:
            cw = interior.get("courtyard_walls", [])
            boxes.extend(pygame.Rect(w) for w in cw)
            # 如果没有定义 walls，则用 room 周围做边界
            room = interior.get("room")
            if room:
                rx, ry, rw, rh = room
                walls_ring = [
                    (rx, ry, rw, 4),
                    (rx, ry + rh - 4, rw, 4),
                    (rx, ry, 4, rh),
                    (rx + rw - 4, ry, 4, rh),
                ]
                for w in walls_ring:
                    # 不要重复加已有同样大小的
                    r = pygame.Rect(w)
                    if not any(r == b for b in boxes):
                        boxes.append(r)
        return boxes

    # -------------- 触发器 --------------
    def _load_interactors(self):
        result = []
        for cfg in self.data.get("triggers", []):
            result.append(Trigger(cfg))
        return result

    def sync_active(self, game_state, map_id: str):
        for trig in self.interactors:
            # 默认按 trigger 配置 active；如有 trigger_active 覆盖则以它为准
            default = bool(trig.cfg.get("active", True))
            active = game_state.is_trigger_active(map_id, trig.trigger_id, default=default)
            trig.set_active(active)

    # -------------- 底图 --------------
    def _load_background_image(self):
        file_id = self.data.get("bg_file_id")
        if file_id:
            # 交给上层 content_manager 加载；这里暂返回占位，由场景代码使用 content.load_image 后再 set_bg_image
            return None
        # 兼容旧字段：直接路径
        image_id = self.data.get("background_image")
        if not image_id:
            return None
        candidates = [image_id]
        if self.fallback_root:
            candidates.insert(0, os.path.join(self.fallback_root, image_id))
        for p in candidates:
            if os.path.exists(p):
                try:
                    image = pygame.image.load(p).convert()
                    # 底图缩放到世界大小 * scale，与 camera 缩放一致
                    target_size = (int(self.world_size[0] * self.scale),
                                   int(self.world_size[1] * self.scale))
                    if image.get_size() != target_size:
                        image = pygame.transform.smoothscale(image, target_size)
                    return image
                except (OSError, pygame.error):
                    return None
        return None

    def set_bg_image(self, surf):
        self.background_image = surf

    # -------------- 交互 --------------
    def find_interaction(self, player_rect, game_state, map_id: str):
        """
        找玩家当前碰撞到的第一个“可用”触发器，返回 Trigger 或 None。
        筛选规则：
          1) sync_active 先从 game_state.trigger_active 同步冻结状态（对话副作用会改这个）
          2) trig.active = False 跳过（被主动禁用）
          3) 一次性触发器（repeatable=False）若已在 triggered_ids 里跳过
          4) 玩家矩形与 trigger.rect 相交才算“站到”（因此身份牌/ NPC trigger rect 太小会导致“交互无提示”）
        """
        self.sync_active(game_state, map_id)
        for trig in self.interactors:
            if not trig.active:
                continue
            if not trig.repeatable and trig.trigger_id in game_state.triggered_ids:
                continue
            if player_rect.colliderect(trig.rect):
                return trig
        return None

    # -------------- 移动 --------------
    def move_with_collision(self, player_rect, dx, dy):
        """
        轴向分离（X / Y 分别尝试）的扫掠式碰撞：
          - 先沿 X 轴移动 candidate，如果不撞任何 box，更新 X；
          - 再沿 Y 轴移动 candidate，不撞就更新 Y。
        这样可以“贴墙滑动”，不会因为同时撞 X/Y 而原地卡住。
        bounds = 世界边界（clamp_ip 限制玩家不出地图）。
        """
        bounds = pygame.Rect(0, 0, *self.world_size)
        for axis, distance in (("x", dx), ("y", dy)):
            if distance == 0:
                continue
            cand = player_rect.copy()
            if axis == "x":
                cand.x += distance
            else:
                cand.y += distance
            cand.clamp_ip(bounds)
            if not any(cand.colliderect(b) for b in self.collision_boxes):
                player_rect = cand
        return player_rect

    def update_camera(self, player_rect):
        self.camera.follow(player_rect)

    # -------------- 绘制 --------------
    def draw_background(self, screen):
        screen.fill(self.background_color)
        if self.background_image:
            screen.blit(self.background_image, self.camera.to_screen((0, 0)))
        for item in self.data.get("background_rects", []):
            rect = pygame.Rect(item["rect"]).move(-round(self.camera.offset.x), -round(self.camera.offset.y))
            pygame.draw.rect(screen, tuple(item.get("color", (228, 211, 166))), rect)
        for item in self.data.get("decorations", []):
            color = tuple(item.get("color", (255, 255, 255)))
            if item.get("type") == "circle":
                pygame.draw.circle(screen, color, self.camera.to_screen(item["center"]), item["radius"])
            elif item.get("type") == "rect":
                pygame.draw.rect(screen, color, self.camera.to_screen(pygame.Rect(item["rect"])))

    def draw_buildings(self, screen):
        for building in self.data.get("buildings", []):
            outer = self.camera.to_screen(pygame.Rect(building.get("outer", (0, 0, 0, 0))))
            courtyard = self.camera.to_screen(pygame.Rect(building.get("courtyard", (0, 0, 0, 0))))
            pygame.draw.rect(screen, (178, 106, 101), outer, border_radius=8)
            if courtyard.width and courtyard.height:
                pygame.draw.rect(screen, (239, 205, 164), courtyard, border_radius=4)
                pygame.draw.rect(screen, (132, 91, 91), courtyard, 4, border_radius=4)
            entrance = self.camera.to_screen(pygame.Rect(building.get("entrance", (0, 0, 0, 0))))
            pygame.draw.rect(screen, (92, 67, 72), entrance, border_radius=3)
            pygame.draw.rect(screen, (248, 211, 157), outer, 3, border_radius=8)
            # 建筑名
            from ui_theme import fit_font, draw_text
            from settings import WHITE, make_font
            name = building.get("name", building.get("id", "建筑"))
            f = fit_font(name, max(1, outer.width - 16), 18, 10)
            text_surf = f.render(name, True, WHITE)
            screen.blit(text_surf, (outer.x + 8, outer.y + 8))

    def draw_interior(self, screen):
        """
        绘制分场景（建筑内部）的室内布局：
          - room 边框、courtyard 天井、courtyard_walls 墙体、doors 门、lines 装饰线
          - 全部使用相机坐标转换，与外景一致
        若没有 interior 字段则什么都不画。
        """
        interior = self.data.get("interior")
        if not interior:
            return
        from ui_theme import fit_font, draw_text
        from settings import WHITE
        # 房间底色与边框
        room = interior.get("room")
        if room:
            room_r = self.camera.to_screen(pygame.Rect(room))
            pygame.draw.rect(screen, (227, 211, 196), room_r, border_radius=8)
        # 天井
        courtyard = interior.get("courtyard")
        if courtyard and (courtyard[2] or courtyard[3]):
            cy_r = self.camera.to_screen(pygame.Rect(courtyard))
            pygame.draw.rect(screen, (198, 178, 169), cy_r, border_radius=5)
            pygame.draw.rect(screen, (116, 148, 143), cy_r, 5, border_radius=5)
        # 四面墙体（实际碰撞箱）
        for wall in interior.get("courtyard_walls", []):
            w_r = self.camera.to_screen(pygame.Rect(wall))
            pygame.draw.rect(screen, (111, 132, 137), w_r, border_radius=3)
            pygame.draw.rect(screen, (242, 202, 157), w_r, 2, border_radius=3)
        # 门
        for door in interior.get("doors", []):
            d_r = self.camera.to_screen(pygame.Rect(door))
            pygame.draw.rect(screen, (174, 137, 110), d_r, border_radius=4)
            pygame.draw.rect(screen, (117, 87, 78), d_r, 2, border_radius=4)
        # 装饰线
        for line in interior.get("lines", []):
            p1 = self.camera.to_screen(line[0])
            p2 = self.camera.to_screen(line[1])
            width = line[2] if len(line) > 2 else 3
            pygame.draw.line(screen, (178, 153, 143), p1, p2, width)

    def draw_interactors(self, screen, game_state, map_id: str):
        self.sync_active(game_state, map_id)
        for trig in self.interactors:
            screen_r = self.camera.to_screen(trig.rect)
            screen.blit(trig.image, screen_r)
            trig.draw_label(screen, screen_r)
