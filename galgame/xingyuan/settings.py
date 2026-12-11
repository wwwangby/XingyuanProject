# settings.py — 全局设置与常量
"""
新架构 settings
- 统一窗口 / 帧率 / 基础路径
- 单位长度（TILE）用于前端编辑器和世界坐标对齐
- 颜色主题集中
- 存档 / 设置文件默认位置
"""
import os
import pygame

# ============== 基本路径 ==============
BASE_DIR = os.path.dirname(os.path.abspath(__file__))
FONT_PATH = os.path.join(BASE_DIR, "simkai.ttf")

# 数据根目录（可通过 ContentManager 的 content_root 覆盖）
DEFAULT_CONTENT_ROOT = os.path.join(BASE_DIR, "data")
# 存档与全局设置目录
USER_DIR = os.path.join(BASE_DIR, "user")
SAVE_DIR = os.path.join(USER_DIR, "saves")
SETTINGS_PATH = os.path.join(USER_DIR, "settings.json")
os.makedirs(SAVE_DIR, exist_ok=True)

# ============== 显示参数 ==============
SCREEN_WIDTH = 1280
SCREEN_HEIGHT = 720
FPS = 60
TILE = 32  # 世界坐标单位长度（像素），用于编辑器对齐
CAMERA_PLAYER_CENTER = True  # 玩家居中不动，地图滚动
WORLD_SCALE = 1.5  # 世界→屏幕绘制缩放：>1 放大地图元素，使玩家相对比例合理
PLAYER_SPEED = 2.5  # 玩家移动速度（像素/帧），地图与教室内统一

# ============== 字体默认尺寸 ==============
FONT_TITLE = 72
FONT_H1 = 42
FONT_H2 = 30
FONT_BODY = 22
FONT_SMALL = 16

# ============== 通用主题色 ==============
INK = (28, 31, 52)
NIGHT = (24, 30, 58)
NIGHT_LIGHT = (48, 57, 94)
PANEL = (252, 247, 239)
PINK = (225, 126, 154)
PINK_DARK = (171, 76, 111)
GOLD = (244, 193, 102)
MINT = (133, 202, 185)
WHITE = (255, 255, 255)
GRAY = (200, 200, 200)
MUTED = (116, 119, 139)
RED = (220, 80, 80)
GREEN = (80, 200, 120)
BLUE = (80, 130, 220)
YELLOW = (244, 220, 102)

# ============== 存档槽位数 ==============
MAX_SAVE_SLOTS = 10

# ============== 资源类别（用于 FileID 解析） ==============
ASSET_CATEGORIES = {
    "bg": "backgrounds",
    "cg": "cg",
    "sprite": "sprites",
    "icon": "icons",
    "bgm": "bgm",
    "se": "se",
    "map_bg": "maps",
}

# ============== 数值面板默认数值 ==============
DEFAULT_STATS = {
    "hp": {"name": "生命值", "icon": "icon_hp", "max": 100, "value": 100},
    "stamina": {"name": "体力", "icon": "icon_stamina", "max": 100, "value": 100},
    "wisdom": {"name": "智力", "icon": "icon_wisdom", "max": None, "value": 10},
    "charisma": {"name": "魅力", "icon": "icon_charisma", "max": None, "value": 10},
}

# ============== 按钮尺寸 ==============
BTN_HEIGHT = 36
BTN_PADDING_X = 14


def make_font(size):
    """统一字体工厂"""
    if not pygame.font.get_init():
        pygame.font.init()
    try:
        return pygame.font.Font(FONT_PATH, size)
    except pygame.error:
        return pygame.font.Font(None, size)
