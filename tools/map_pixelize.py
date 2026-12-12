from PIL import Image
import os, sys
"""
map_pixelize.py - 把地图俯视图转换为像素风 + 橙红/蓝/黑白配色。
用法: python map_pixelize.py [输入图] [输出图] [像素块大小]
默认: assets/images/YYDS.png -> assets/images/campus_pixel.png, block=5
"""
base = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
src = sys.argv[1] if len(sys.argv) > 1 else os.path.join(base, "Xingyuan", "assets", "images", "YYDS.png")
dst = sys.argv[2] if len(sys.argv) > 2 else os.path.join(base, "Xingyuan", "assets", "images", "campus_pixel.png")
block = int(sys.argv[3]) if len(sys.argv) > 3 else 5

PALETTE = [
    (14, 14, 18),     # #0E0E12 黑
    (43, 43, 51),     # #2B2B33 深灰
    (92, 92, 100),    # 中灰
    (160, 160, 168),  # 浅灰
    (242, 242, 245),  # #F2F2F5 白
    (232, 84, 42),    # #E8542A 橙红
    (255, 138, 61),   # #FF8A3D 亮橙
    (42, 111, 232),   # #2A6FE8 蓝
    (111, 180, 255),  # #6FB4FF 浅蓝
]

def nearest(r, g, b):
    # 色相分类: 绿 -> 橙红系, 蓝 -> 蓝系, 中性 -> 灰阶
    mx, mn = max(r, g, b), min(r, g, b)
    lum = 0.299*r + 0.587*g + 0.114*b
    if b > r * 1.15 and b > g * 1.05 and b > 90:
        idx = 7 if lum < 150 else 8
        return PALETTE[idx]
    if g > r * 1.10 and g > b * 1.05:
        idx = 5 if lum < 150 else 6
        return PALETTE[idx]
    if r > g * 1.25 and r > b * 1.25:
        return PALETTE[5] if lum < 160 else PALETTE[6]
    if lum < 35: return PALETTE[0]
    if lum < 75: return PALETTE[1]
    if lum < 125: return PALETTE[2]
    if lum < 200: return PALETTE[3]
    return PALETTE[4]

im = Image.open(src).convert("RGB")
w, h = im.size
sw, sh = max(1, w // block), max(1, h // block)
small = im.resize((sw, sh), Image.Resampling.BILINEAR)
px = small.load()
for y in range(sh):
    for x in range(sw):
        px[x, y] = nearest(*px[x, y])
out = small.resize((w, h), Image.Resampling.NEAREST)
os.makedirs(os.path.dirname(dst), exist_ok=True)
out.save(dst)
print("pixelized:", src, "->", dst, im.size, "block", block, os.path.getsize(dst), "bytes")