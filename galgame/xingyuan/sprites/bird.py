import pygame


class Bird:
    """可穿过地图碰撞箱飞行的校园小鸟。"""

    def __init__(self, config):
        self.bird_id = config.get("id", "bird")
        self.task_id = config.get("task_id", f"catch_{self.bird_id}")
        self.position = pygame.Vector2(config.get("position", [0, 0]))
        self.speed = float(config.get("speed", 1.8))
        self.direction = pygame.Vector2(config.get("direction", [1, 0]))
        if self.direction.length_squared() == 0:
            self.direction = pygame.Vector2(1, 0)
        self.direction = self.direction.normalize()
        self.bounds = pygame.Rect(config.get("bounds", [0, 0, 800, 600]))
        self.size = int(config.get("size", 24))
        self.active = True

    @property
    def rect(self):
        return pygame.Rect(round(self.position.x), round(self.position.y), self.size, self.size)

    def update(self):
        if not self.active:
            return
        self.position += self.direction * self.speed
        rect = self.rect
        if rect.left <= self.bounds.left or rect.right >= self.bounds.right:
            self.direction.x *= -1
            self.position.x = max(self.bounds.left, min(self.position.x, self.bounds.right - self.size))
        if rect.top <= self.bounds.top or rect.bottom >= self.bounds.bottom:
            self.direction.y *= -1
            self.position.y = max(self.bounds.top, min(self.position.y, self.bounds.bottom - self.size))

    def draw(self, screen, camera):
        rect = camera.to_screen(self.rect)
        pygame.draw.ellipse(screen, (238, 190, 76), rect)
        pygame.draw.circle(screen, (245, 220, 125), (rect.right - 4, rect.y + 7), 7)
        pygame.draw.circle(screen, (28, 31, 52), (rect.right - 5, rect.y + 5), 2)
        pygame.draw.polygon(screen, (225, 126, 88), [(rect.right, rect.y + 7), (rect.right + 6, rect.y + 10), (rect.right, rect.y + 13)])
