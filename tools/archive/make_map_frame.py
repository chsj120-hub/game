"""지도 창의 종이 테두리 그림(assets/ui/kit/map_frame.png)을 그린다: 한지에 찍은 지도를 두루마리로 펼친 모습.
자리는 MapModal.VIEW 와 같아야 한다. 쓰기: python tools/art/make_map_frame.py [나갈 파일]"""
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

W, H = 1920, 1080
VIEW = (54, 84, 54 + 1812, 84 + 830)  # MapModal.VIEW
ROLL = 26  # 양 끝에 말린 종이 폭
rng = np.random.default_rng(1861)


def noise(w, h, sx, sy):
    small = rng.random((max(2, h // sy + 2), max(2, w // sx + 2))) * 255
    im = Image.fromarray(small.astype("uint8")).resize((w, h), Image.BICUBIC)
    return np.asarray(im, float) / 255 - 0.5


# 한지: 옅은 얼룩 + 닥나무 결
v = noise(W, H, 260, 200) * 0.09 + noise(W, H, 60, 44) * 0.05 + noise(W, H, 3, 3) * 0.035
paper = np.array([238, 222, 186], float) * (1 + v[..., None])
yy, xx = np.mgrid[0:H, 0:W]
edge = np.minimum.reduce([yy, H - 1 - yy, xx - ROLL, W - 1 - ROLL - xx])
paper *= (1 - 0.16 * np.clip(1 - edge / 34.0, 0, 1) ** 1.6)[..., None]  # 가장자리는 손때로 조금 짙다
img = Image.fromarray(np.clip(paper, 0, 255).astype("uint8"))
fib = Image.new("L", (W, H), 0)
fd = ImageDraw.Draw(fib)
for _ in range(1500):
    x, y, a, n = rng.random() * W, rng.random() * H, rng.random() * 6.28, 8 + rng.random() * 26
    fd.line((x, y, x + np.cos(a) * n, y + np.sin(a) * n * 0.5), fill=int(40 + rng.random() * 70), width=1)
img = Image.composite(Image.new("RGB", (W, H), (196, 168, 118)), img, fib.filter(ImageFilter.GaussianBlur(0.6)))
d = ImageDraw.Draw(img, "RGBA")

# 지도 둘레: 먹으로 찍은 두 줄과 10리 눈금
INK = (62, 44, 28, 235)
d.rectangle((VIEW[0] - 3, VIEW[1] - 3, VIEW[2] + 2, VIEW[3] + 2), outline=INK, width=3)
d.rectangle((VIEW[0] - 9, VIEW[1] - 9, VIEW[2] + 8, VIEW[3] + 8), outline=(62, 44, 28, 170), width=1)
nx = 76
for i in range(nx + 1):
    x = VIEW[0] + (VIEW[2] - VIEW[0]) * i / nx
    n = 6 if i % 10 else 11
    d.line((x, VIEW[1] - 9 - n, x, VIEW[1] - 9), fill=INK, width=2)
    d.line((x, VIEW[3] + 8, x, VIEW[3] + 8 + n), fill=INK, width=2)

# 양 끝: 말린 종이와 쪽빛 비단 한 줄
for right in (False, True):
    roll = np.zeros((H, ROLL, 3))
    shade = 0.70 + 0.36 * np.clip(np.sin(np.linspace(0, 1, ROLL) * np.pi), 0, 1) ** 0.8
    for i in range(ROLL):
        c = np.array([22, 74, 92] if 5 <= i < 11 else [226, 206, 164], float)
        roll[:, i] = c * shade[i] * (1 + v[:, i:i + 1] * 0.8)
    strip = Image.fromarray(np.clip(roll, 0, 255).astype("uint8"))
    if right:
        strip = strip.transpose(Image.FLIP_LEFT_RIGHT)
    img.paste(strip, (W - ROLL if right else 0, 0))
    for s in range(10):  # 말린 종이가 드리운 그늘
        x = W - ROLL - 1 - s if right else ROLL + s
        d.line((x, 0, x, H), fill=(70, 44, 18, 70 - s * 7))

# 지도 자리는 비우고, 안쪽에 옅은 종이 그늘만 남긴다
arr = np.asarray(img.convert("RGBA")).copy()
vy, vx = np.mgrid[VIEW[1]:VIEW[3], VIEW[0]:VIEW[2]]
dist = np.minimum.reduce([vx - VIEW[0], VIEW[2] - 1 - vx, vy - VIEW[1], VIEW[3] - 1 - vy])
hole = np.zeros((VIEW[3] - VIEW[1], VIEW[2] - VIEW[0], 4), "uint8")
hole[..., :3] = (120, 84, 40)
hole[..., 3] = np.clip(46 - dist * 2.6, 0, 46)
arr[VIEW[1]:VIEW[3], VIEW[0]:VIEW[2]] = hole
Image.fromarray(arr).save(sys.argv[1] if len(sys.argv) > 1 else "assets/ui/kit/map_frame.png")
