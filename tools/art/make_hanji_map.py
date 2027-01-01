"""지도 창을 '구겨진 한지에 그린 옛 지도'로 만드는 그림들을 만든다(2026-12-31 시안 A).
  maps    : assets/maps/regions·overworld 원본 → assets/maps/hanji/ (종이에 곱할 먹선과 담채. 종이는 빠져 있다)
  paper   : 구겨진 한지 원본 → assets/ui/kit/map_paper.png(종이 전체) · map_frame.png(가장자리만, 안쪽은 비움)
  markers : assets/ui/markers → assets/ui/markers/round/ (먹 테를 두른 둥근 표시)
쓰기: python tools/art/make_hanji_map.py [maps|paper|markers ...]   (인자 없으면 전부)
화면에서 합치는 일은 scripts/ui/MapSheet.gd 가 한다. VIEW 는 MapModal.VIEW 와 같아야 한다."""
import math
import random
import sys
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import cv2
import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
W, H = 1920, 1080
VIEW = (64, 112, 64 + 1792, 112 + 818)
SRC_PAPER = ROOT / "assets/_backup/2026-12-31_ui/map_sian/A.png"  # 초록 바탕에 놓인 한지 원본
RED_RING, TEAL_RING, INK_RING = (150, 44, 28, 255), (34, 76, 82, 255), (74, 44, 20, 255)
RINGS = {"city": RED_RING, "fort": RED_RING, "beacon": RED_RING, "hazard": RED_RING, "temple": TEAL_RING, "stupa": TEAL_RING, "spring": TEAL_RING, "wreck": TEAL_RING}


def load(p):
    return cv2.cvtColor(cv2.imdecode(np.fromfile(str(p), np.uint8), cv2.IMREAD_COLOR), cv2.COLOR_BGR2RGB).astype(np.float32) / 255


def fbm(w, h, seed):
    out = np.zeros((h, w), np.float32)
    for i, (s, k) in enumerate([(160, 0.5), (60, 0.3), (18, 0.2)]):
        r = np.random.default_rng(seed + i).random((h // s + 3, w // s + 3)).astype(np.float32)
        out += cv2.resize(r, (w, h), interpolation=cv2.INTER_CUBIC) * k
    return out


def one_map(job):
    cv2.setNumThreads(1)
    src, dst, size = job
    a = cv2.resize(load(src), size, interpolation=cv2.INTER_AREA)
    w, h = size
    lum = a.mean(2)
    hsv = cv2.cvtColor(a, cv2.COLOR_RGB2HSV)
    sea = np.clip(1 - np.abs(hsv[..., 0] - 193) / 25, 0, 1) * np.clip(hsv[..., 1] / 0.25, 0, 1)
    sea = cv2.GaussianBlur((sea > 0.45).astype(np.float32), (0, 0), 1.6)
    # 맨땅 빛깔(그림마다 조금 다르다): 땅에서 가장 흔한 밝은 색
    px = a[(sea < 0.1) & (lum > 0.72)]
    q = (px * 63).astype(np.int32)
    key = q[:, 0] * 4096 + q[:, 1] * 64 + q[:, 2]
    top = np.bincount(key).argmax()
    land = px[key == top].mean(0)
    low = cv2.GaussianBlur(lum, (0, 0), 14)
    line = np.clip((low - lum) * 2.6 - 0.03, 0, 1)
    line = np.maximum(line, np.clip((0.33 - lum) * 4, 0, 1) * 0.85)[..., None]
    ratio = np.clip(a / land, 0.2, 1.08)
    ratio = np.clip(ratio.mean(2, keepdims=True) * 0.38 + ratio * 0.62, 0, 1) ** 0.85
    shore = cv2.GaussianBlur(1 - sea, (0, 0), 26)
    depth = np.clip(0.55 + shore * 1.3, 0, 1.15) * np.clip(0.72 + (fbm(w, h, 40) - 0.5) * 1.5, 0.25, 1.1) * 0.72
    wash = 1 - (1 - np.array([0.42, 0.66, 0.70], np.float32)) * depth[..., None]
    r = ratio * (1 - sea[..., None]) + wash * sea[..., None]
    r = r * (1 - line) + np.array([0.22, 0.15, 0.09], np.float32) * line
    Image.fromarray((np.clip(r, 0, 1) * 255).astype(np.uint8)).save(dst, quality=93, method=4)
    return f"{Path(dst).name} 맨땅 {np.round(land, 3)}"


def maps():
    out = ROOT / "assets/maps/hanji"
    out.mkdir(parents=True, exist_ok=True)
    jobs = [(p, out / (p.stem + ".webp"), (2880, 1620)) for p in sorted((ROOT / "assets/maps/regions").glob("map_*.png"))]
    jobs.append((ROOT / "assets/maps/overworld.png", out / "overworld.webp", (1400, 2000)))
    with ProcessPoolExecutor(6) as ex:
        for line in ex.map(one_map, jobs):
            print(line)


def paper():
    im = load(SRC_PAPER)
    g = im[..., 1] - np.maximum(im[..., 0], im[..., 2])
    al = 1 - np.clip((g - 0.06) / 0.25, 0, 1)
    im[..., 1] = np.minimum(im[..., 1], np.maximum(im[..., 0], im[..., 2]))
    ys, xs = np.where(al > 0.5)
    im, al = im[ys.min():ys.max(), xs.min():xs.max()], al[ys.min():ys.max(), xs.min():xs.max()]
    x0, y0, x1, y1 = 6, 4, 1916, 1078
    pap = np.zeros((H, W, 3), np.float32)
    mask = np.zeros((H, W), np.float32)
    pap[y0:y1, x0:x1] = np.clip(cv2.resize(im, (x1 - x0, y1 - y0), interpolation=cv2.INTER_CUBIC), 0, 1)
    mask[y0:y1, x0:x1] = np.clip(cv2.resize(al, (x1 - x0, y1 - y0), interpolation=cv2.INTER_CUBIC), 0, 1)
    # 구김의 빛과 그늘을 또렷하게, 가장자리는 손때로 그을린다
    lum = pap.mean(2)
    pap = np.clip(pap * (1 + (lum - cv2.GaussianBlur(lum, (0, 0), 22))[..., None] * 0.9), 0, 1)
    pap = np.clip(pap * np.array([1.0, 0.965, 0.90], np.float32), 0, 1)
    dist = cv2.distanceTransform((mask > 0.5).astype(np.uint8), cv2.DIST_L2, 5)
    burn = np.exp(-dist / 26) * 0.34 * (0.6 + fbm(W, H, 3))
    pap = pap * (1 - burn[..., None] * np.array([0.35, 0.55, 0.8], np.float32))
    # 등성이에서 물감이 벗겨진 자리: 종이 그림의 투명도에 담아 둔다(0.2~1)
    lum = pap.mean(2)
    worn = 1 - np.clip((lum - cv2.GaussianBlur(lum, (0, 0), 6)) * 3.5, 0, 1) * 0.8
    cloth = cv2.resize(load(ROOT / "assets/ui/kit/back.png"), (W, H)) * 0.9
    shade = cv2.GaussianBlur(np.roll(mask, (8, 5), (0, 1)), (0, 0), 9)
    cloth = cloth * (1 - 0.55 * shade[..., None])
    full = np.clip(pap * mask[..., None] + cloth * (1 - mask[..., None]), 0, 1)
    kit = ROOT / "assets/ui/kit"
    Image.fromarray((np.dstack([full, worn]) * 255).astype(np.uint8), "RGBA").save(kit / "map_paper.png")
    yy, xx = np.mgrid[0:H, 0:W].astype(np.float32)
    inside = np.minimum.reduce([xx - VIEW[0], VIEW[2] - xx, yy - VIEW[1], VIEW[3] - yy])
    fade = np.clip((inside + (fbm(W, H, 21) - 0.5) * 60 - 4) / 44, 0, 1) * (inside > 0)
    a = 1 - fade * fade * (3 - 2 * fade)
    Image.fromarray((np.dstack([full, a]) * 255).astype(np.uint8), "RGBA").save(kit / "map_frame.png")
    print("map_paper.png · map_frame.png")


def markers():
    out = ROOT / "assets/ui/markers/round"
    out.mkdir(parents=True, exist_ok=True)
    s, r, cut = 8, 27, 37  # 그릴 때 배율, 반지름, 핀 그림에서 잘라낼 반지름(가운데 64,54)
    for p in sorted((ROOT / "assets/ui/markers").glob("*.png")):
        random.seed(p.stem)
        c = 32 * s
        im = Image.new("RGBA", (64 * s, 64 * s), (0, 0, 0, 0))
        d = ImageDraw.Draw(im)
        ph = random.random() * 6
        pts = []
        for i in range(181):
            t = i / 180 * math.tau
            rr = r * s + (math.sin(t * 5 + ph) * 0.45 + math.sin(t * 9 + ph * 2) * 0.35) * s
            pts.append((c + math.cos(t) * rr, c + math.sin(t) * rr))
        d.polygon(pts, fill=(255, 246, 222, 255))
        ic = Image.open(p).convert("RGBA").crop((64 - cut, 54 - cut, 64 + cut, 54 + cut))
        bg = Image.new("RGBA", ic.size, (255, 243, 219, 255))
        bg.alpha_composite(ic)
        n = 44 * s
        bg = bg.resize((n, n), Image.LANCZOS)
        m = Image.new("L", (n, n), 0)
        ImageDraw.Draw(m).ellipse([10, 10, n - 10, n - 10], fill=255)
        im.paste(bg, (c - n // 2, c - n // 2), m)
        ring = RINGS.get(p.stem, INK_RING)
        for x, y in pts:
            d.ellipse([x - 1.5 * s, y - 1.5 * s, x + 1.5 * s, y + 1.5 * s], fill=ring)
        im.resize((128, 128), Image.LANCZOS).save(out / p.name)
        print("round/" + p.name)


if __name__ == "__main__":
    for name in (sys.argv[1:] or ["maps", "paper", "markers"]):
        {"maps": maps, "paper": paper, "markers": markers}[name]()
