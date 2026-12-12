# -*- coding: utf-8 -*-
"""make_player_sprite.py — 生成俯视小人立牌贴图（Galgame 柔光风格）

输出: Xingyuan/assets/images/player_top.png
用法: python tools/make_player_sprite.py [输出路径] [发色hex] [外套hex]
"""
import os, sys
from PIL import Image, ImageDraw, ImageFilter

base = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
dst = sys.argv[1] if len(sys.argv) > 1 else os.path.join(base, "Xingyuan", "assets", "images", "player_top.png")
hair = sys.argv[2] if len(sys.argv) > 2 else "#3a3442"
coat = sys.argv[3] if len(sys.argv) > 3 else "#f2f3f7"

def hx(s):
    s = s.lstrip("#")
    return tuple(int(s[i:i+2], 16) for i in (0, 2, 4))

HAIR = hx(hair)
HAIR_HI = tuple(min(255, c + 26) for c in HAIR)
COAT = hx(coat)
COAT_SH = tuple(max(0, c - 26) for c in COAT)
SKIN = (243, 220, 200)
SKIN_SH = (222, 192, 170)
PANTS = (66, 64, 84)
SHOE = (42, 40, 52)
OUTLINE = (44, 40, 52)

S = 4
W, H = 32 * S, 48 * S
def sc(*v): return tuple(int(x * S) for x in v)

im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
d = ImageDraw.Draw(im)

# 腿 / 裤
d.rounded_rectangle(sc(11, 31, 15, 43), radius=2 * S, fill=PANTS)
d.rounded_rectangle(sc(17, 31, 21, 43), radius=2 * S, fill=PANTS)
# 鞋
d.rounded_rectangle(sc(10, 41, 16, 46), radius=2 * S, fill=SHOE)
d.rounded_rectangle(sc(16, 41, 22, 46), radius=2 * S, fill=SHOE)
# 躯干（外套）
d.rounded_rectangle(sc(9, 18, 23, 33), radius=4 * S, fill=COAT)
# 衣摆阴影
d.rounded_rectangle(sc(9, 30, 23, 33), radius=3 * S, fill=COAT_SH)
# 内衬 V 领
d.polygon(sc(13, 19) + sc(19, 19) + sc(16, 25), fill=(206, 212, 226))
# 手臂
d.rounded_rectangle(sc(6, 20, 10, 30), radius=2 * S, fill=COAT)
d.rounded_rectangle(sc(22, 20, 26, 30), radius=2 * S, fill=COAT)
d.rounded_rectangle(sc(6, 27, 10, 30), radius=2 * S, fill=COAT_SH)
d.rounded_rectangle(sc(22, 27, 26, 30), radius=2 * S, fill=COAT_SH)
# 手
d.ellipse(sc(6, 28, 10, 32), fill=SKIN)
d.ellipse(sc(22, 28, 26, 32), fill=SKIN)
# 脖子
d.rectangle(sc(14, 15, 18, 19), fill=SKIN_SH)
# 头
d.ellipse(sc(9, 4, 23, 18), fill=SKIN)
# 头发：顶部盖 + 两侧鬓发（不遮眼）
d.chord(sc(8, 1, 24, 16), 180, 360, fill=HAIR)
d.rounded_rectangle(sc(8, 7, 11, 16), radius=2 * S, fill=HAIR)
d.rounded_rectangle(sc(21, 7, 24, 16), radius=2 * S, fill=HAIR)
# 刘海（短、分缝，露出眼睛）
d.polygon(sc(10, 7) + sc(16, 6) + sc(13, 11), fill=HAIR)
d.polygon(sc(22, 7) + sc(16, 6) + sc(19, 11), fill=HAIR)
# 发丝高光
d.line(sc(12, 3) + sc(15, 5), fill=HAIR_HI, width=S)
d.line(sc(20, 3) + sc(17, 5), fill=HAIR_HI, width=S)
# 眼睛
d.ellipse(sc(12, 11, 14, 14), fill=OUTLINE)
d.ellipse(sc(18, 11, 20, 14), fill=OUTLINE)
# 眼神高光
d.ellipse(sc(12, 11, 13, 12), fill=(255, 255, 255, 200))
d.ellipse(sc(18, 11, 19, 12), fill=(255, 255, 255, 200))
# 腮红
blush = Image.new("RGBA", (W, H), (0, 0, 0, 0))
bd = ImageDraw.Draw(blush)
bd.ellipse(sc(10, 13, 14, 16), fill=(246, 170, 162, 80))
bd.ellipse(sc(18, 13, 22, 16), fill=(246, 170, 162, 80))
im = Image.alpha_composite(im, blush)

im = im.resize((32, 48), Image.Resampling.LANCZOS)

# 外描边
a = im.split()[3]
edge = a.filter(ImageFilter.MaxFilter(3))
edge = Image.eval(edge, lambda v: 255 if v > 8 else 0)
outline = Image.new("RGBA", im.size, OUTLINE + (240,))
outline.putalpha(edge)
res = Image.alpha_composite(outline, im)

# 脚下阴影
canvas = Image.new("RGBA", (res.width + 10, res.height + 10), (0, 0, 0, 0))
sd = ImageDraw.Draw(canvas)
sd.ellipse([8, res.height - 3, res.width + 2, res.height + 7], fill=(34, 26, 40, 96))
canvas = canvas.filter(ImageFilter.GaussianBlur(1.8))
canvas.alpha_composite(res, (5, 0))

os.makedirs(os.path.dirname(dst), exist_ok=True)
canvas.save(dst)
print("player sprite:", dst, canvas.size, os.path.getsize(dst), "bytes")
