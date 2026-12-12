# -*- coding: utf-8 -*-
"""map_galstyle.py 升级版：先裁掉原图的坐标标注区，再柔光量化。

用法: python tools/map_galstyle.py [输入] [输出] [宽] [高] [量化倍率] [裁左上x,y] [裁右下x,y]
"""
import os, sys
from PIL import Image, ImageFilter

base = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
src = sys.argv[1] if len(sys.argv) > 1 else os.path.join(base, "Xingyuan", "assets", "images", "YYDS.png")
dst = sys.argv[2] if len(sys.argv) > 2 else os.path.join(base, "Xingyuan", "assets", "images", "campus_gal.png")
tw  = int(sys.argv[3]) if len(sys.argv) > 3 else 2400
th  = int(sys.argv[4]) if len(sys.argv) > 4 else 1600
factor = int(sys.argv[5]) if len(sys.argv) > 5 else 2
CROP = (134, 116, 1350, 900)   # 去掉四周的 492.75 / 494.8 之类坐标标注与空白街景

NEUTRAL = [(86,79,84),(126,118,122),(168,161,163),(208,202,199),(238,234,227),(250,247,241)]
GREEN   = [(126,154,114),(152,180,138),(178,202,166)]
BLUE    = [(122,160,188),(152,186,210),(186,211,226)]
CLAY    = [(194,134,114),(220,162,140)]

def classify(r, g, b):
    mx = max(r,g,b); mn = min(r,g,b)
    sat = (mx-mn)/float(mx) if mx else 0.0
    lum = 0.299*r + 0.587*g + 0.114*b
    if b >= r and b >= g and sat > 0.10 and b > 90:
        return BLUE[0] if lum < 150 else (BLUE[1] if lum < 200 else BLUE[2])
    if g > r*1.03 and g > b*1.03 and sat > 0.08:
        return GREEN[0] if lum < 120 else (GREEN[1] if lum < 165 else GREEN[2])
    if r > g*1.10 and r > b*1.16 and sat > 0.15:
        return CLAY[0] if lum < 150 else CLAY[1]
    if lum < 62:  return NEUTRAL[0]
    if lum < 100: return NEUTRAL[1]
    if lum < 148: return NEUTRAL[2]
    if lum < 198: return NEUTRAL[3]
    if lum < 236: return NEUTRAL[4]
    return NEUTRAL[5]

im = Image.open(src).convert("RGB")
if len(sys.argv) <= 6:
    im = im.crop(CROP)
im = im.resize((tw, th), Image.Resampling.LANCZOS)
w, h = im.size

sw = max(1, w // max(1, factor)); sh = max(1, h // max(1, factor))
small = im.resize((sw, sh), Image.Resampling.BILINEAR)
px = small.load()
for y in range(sh):
    for x in range(sw):
        px[x, y] = classify(*px[x, y])

up = small.resize((w, h), Image.Resampling.BICUBIC)
# 源图最底部 36px 是「493.91 / 494.5 / 492.3」这类测绘坐标标注带，
# 裁切框(CROP)为了保住校园主体没能把整条带子切掉，直接拉伸又会整体变形。
# 折中：把对应高度的最后一段用上方 8px 的「地面」纵向拉伸补齐，
# 既抹掉数字，也不改变任何一处建筑/碰撞的相对位置。
BAND = 84
if BAND < th:
    strip = up.crop((0, th - BAND - 8, w, th - BAND)).resize((w, BAND), Image.Resampling.BILINEAR)
    # 纵向拉伸会把水池/树的边缘拉成竖条，模糊掉才像远处的草坪与远景
    strip = strip.filter(ImageFilter.GaussianBlur(radius=9))
    up.paste(strip, (0, th - BAND))
    # 接缝处再柔化一次，避免出现一条硬边
    seam = up.crop((0, th - BAND - 14, w, th - BAND + 14)).filter(ImageFilter.GaussianBlur(radius=6))
    up.paste(seam, (0, th - BAND - 14))

up = up.filter(ImageFilter.GaussianBlur(radius=min(2.0, max(0.45, factor*0.42))))
up = Image.blend(up, Image.new("RGB", (w, h), (255,244,230)), 0.13)

vig = Image.new("L", (w, h), 0); vp = vig.load()
cx, cy = w*0.5, h*0.5; maxd = (cx*cx + cy*cy) ** 0.5
for y in range(h):
    dy = y - cy
    for x in range(w):
        dx = x - cx
        d = (dx*dx + dy*dy) ** 0.5 / maxd
        if d > 0.68:
            vp[x, y] = int(min(44.0, (d-0.68)/0.32*44.0))
up = Image.composite(Image.new("RGB", (w, h), (58,48,62)), up, vig)

os.makedirs(os.path.dirname(dst), exist_ok=True)
up.save(dst, optimize=True)
print("gal:", dst, up.size, "factor", factor, os.path.getsize(dst), "bytes")
