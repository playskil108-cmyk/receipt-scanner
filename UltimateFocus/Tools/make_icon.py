#!/usr/bin/env python3
"""앱 아이콘(1024x1024)을 그립니다. 사용법: python3 Tools/make_icon.py <출력.png>"""
import sys, math
from PIL import Image, ImageDraw
S = 1024 * 2
bg, red = (247, 246, 248), (179, 74, 61)
img = Image.new("RGB", (S, S), bg)
d = ImageDraw.Draw(img)
c, R = S / 2, S * 0.36
# 남은 시간 부채꼴 (40분)
d.pieslice([c - R, c - R, c + R, c + R], start=-90, end=-90 + 240, fill=red)
# 눈금
for i in range(60):
    a = math.radians(i * 6 - 90)
    big = i % 5 == 0
    r1, r2 = S * (0.405 if big else 0.415), S * 0.445
    w = int(S * (0.014 if big else 0.007))
    col = red if big else (222, 190, 186)
    d.line([(c + r1 * math.cos(a), c + r1 * math.sin(a)), (c + r2 * math.cos(a), c + r2 * math.sin(a))], fill=col, width=w)
img = img.resize((1024, 1024), Image.LANCZOS)
img.save(sys.argv[1])
