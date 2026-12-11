# sprites/player.py — 玩家精灵（新尺寸）
from __future__ import annotations
import os
import pygame
from settings import SCREEN_WIDTH, SCREEN_HEIGHT


class Player(pygame.sprite.Sprite):
    WIDTH = 48
    HEIGHT = 64

    def __init__(self, pos, image_path=None):
        super().__init__()
        project_root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
        if image_path is None:
            image_path = os.path.join(project_root, "player.jpg")
        try:
            self.image = pygame.image.load(image_path)
            orig_w, orig_h = self.image.get_size()
            ratio = self.WIDTH / orig_w
            target_h = max(self.HEIGHT // 2, int(orig_h * ratio))
            self.image = pygame.transform.smoothscale(self.image, (self.WIDTH, target_h))
            self.HEIGHT = target_h
        except (OSError, pygame.error, ValueError):
            self.image = pygame.Surface((self.WIDTH, self.HEIGHT), pygame.SRCALPHA)
            pygame.draw.rect(self.image, (80, 130, 220), (4, 4, self.WIDTH - 8, self.HEIGHT - 8), border_radius=10)
            pygame.draw.rect(self.image, (255, 230, 200), (self.WIDTH // 4, 4, self.WIDTH // 2, self.HEIGHT // 3), border_radius=8)
        self.rect = self.image.get_rect()
        self.rect.x, self.rect.y = int(pos[0]), int(pos[1])

    def copy_rect(self):
        return self.rect.copy()
