# scenes/title_scene.py
import pygame
from scenes.base_scene import BaseScene
from settings import *
from ui_theme import *

class TitleScene(BaseScene):
    def __init__(self, game_state, content=None):
        super().__init__(game_state)
        self.title_font = font(78)
        self.subtitle_font = font(25)
        self.menu_font = font(30)
        self.title_text = "星缘"

    def handle_events(self, events):
        for event in events:
            if event.type == pygame.KEYDOWN:
                self.switch_to("explore")#捕捉键盘操作，配置切换场景

    def update(self):
        pass

    def draw(self, screen):
        draw_gradient(screen, (18, 24, 56), (104, 63, 105))
        for x, y, radius in ((74, 92, 2), (164, 178, 1), (278, 68, 2),
                             (684, 94, 2), (742, 212, 1), (592, 48, 1),
                             (468, 150, 2), (360, 34, 1)):
            pygame.draw.circle(screen, (255, 229, 180), (x, y), radius)

        pygame.draw.circle(screen, (255, 224, 173), (SCREEN_WIDTH - 138, 116), 58)
        pygame.draw.circle(screen, (72, 51, 91), (SCREEN_WIDTH - 116, 98), 58)
        pygame.draw.arc(screen, (255, 205, 150), (SCREEN_WIDTH - 210, 24, 150, 150), 0.4, 2.4, 2)

        draw_fitted_center(screen, self.title_text, (SCREEN_WIDTH // 2, 180), 360, 78, WHITE, 30, True)
        draw_fitted_center(screen, "一段关于相遇与选择的校园故事", (SCREEN_WIDTH // 2, 250), 620, 25, (255, 220, 198), 14)

        menu_rect = pygame.Rect(SCREEN_WIDTH // 2 - 180, 315, 360, 94)
        draw_panel(screen, menu_rect, (35, 35, 68), (248, 203, 170), 14)
        draw_fitted_center(screen, "开始游戏", (SCREEN_WIDTH // 2, 350), menu_rect.width - 30, 30, WHITE)
        draw_fitted_center(screen, "按任意键进入", (SCREEN_WIDTH // 2, 385), menu_rect.width - 30, 25, GOLD)
        draw_fitted_center(screen, "XINGYUAN  ·  PROLOGUE", (SCREEN_WIDTH // 2, 548), SCREEN_WIDTH - 40, 16, (222, 196, 208))