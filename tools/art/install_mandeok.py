#!/usr/bin/env python3
"""새 만덕 그림(초상 2 · 표정 5 · 도트 3)을 게임 경로에 넣는다. 원본은 git 에 있음."""
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
D = ROOT / "assets/_drafts"
SPR = D / "sprites_v2/merchant"
DEST = ROOT / "assets/characters/hero_cls_merchant"


def bbox_of(im):
    return im.getchannel("A").point(lambda v: 255 if v > 8 else 0).getbbox()


def portrait(src: Path, dst: Path):
    im = Image.open(src).convert("RGBA")
    im = im.crop(im.getchannel("A").point(lambda v: 255 if v > 8 else 0).getbbox())
    im.resize((round(im.width * 1400 / im.height), 1400), Image.LANCZOS).save(dst)


def bbox(im):
    return im.getchannel("A").point(lambda v: 255 if v > 8 else 0).getbbox()


def sprites():
    old = bbox(Image.open(DEST / "idle.png").convert("RGBA"))
    new = bbox(Image.open(SPR / "idle.png").convert("RGBA"))
    f = (old[3] - old[1]) / (new[3] - new[1])
    size = round(128 * f)
    ox = 64 - round((new[0] + new[2]) / 2 * f)
    oy = old[3] - round(new[3] * f)
    for name in ["idle", "walk", "attack"]:
        sheet = Image.open(SPR / f"{name}.png").convert("RGBA")
        n = sheet.width // 128
        out = Image.new("RGBA", sheet.size)
        for i in range(n):
            frame = sheet.crop((i * 128, 0, (i + 1) * 128, 128)).resize((size, size), Image.NEAREST)
            cell = Image.new("RGBA", (128, 128))
            box = bbox(frame)
            dx = ox
            if box and box[2] + dx > 128:   # 팔을 뻗은 자세가 칸을 넘으면 안으로
                dx = 128 - box[2]
            if box and box[0] + dx < 0:
                dx = -box[0]
            cell.paste(frame, (dx, oy), frame)
            out.paste(cell, (i * 128, 0))
        out.save(DEST / f"{name}.png")
    print(f"도트 배율 {f:.2f}")


portrait(D / "hero_v2/hero_cls_merchant.png", ROOT / "assets/portraits/hero_mandeok.png")
portrait(D / "hero_v2/hero_cls_merchant.png", ROOT / "assets/portraits/hero_cls_merchant.png")
for e in ["angry", "joy", "resolve", "sad", "surprise"]:
    portrait(D / f"hero_v2/expr/hero_mandeok_{e}.png", ROOT / f"assets/portraits/expr/hero_mandeok_{e}.png")
portrait(D / "hero_v2/extra/battle.png", ROOT / "assets/portraits/battle/hero_cls_merchant.png")
hud = Image.open(D / "hero_v2/extra/hud.png").convert("RGBA")
hud = hud.crop(bbox_of(hud))
k = min(390 / hud.width, 480 / hud.height)
hud = hud.resize((round(hud.width * k), round(hud.height * k)), Image.NEAREST)
card = Image.new("RGBA", (390, 480))
card.paste(hud, ((390 - hud.width) // 2, 480 - hud.height), hud)
card.save(ROOT / "assets/portraits/hud/hero_mandeok.png")
sprites()


def fix_ribbon(name: str, box: tuple):
    """생성 결과에서 옷고름이 갈색으로 나온 칸만 자주색으로(상자 안의 갈색 픽셀)"""
    im = Image.open(DEST / f"{name}.png").convert("RGBA")
    px = im.load()
    for x in range(box[0], box[2]):
        for y in range(box[1], box[3]):
            r, g, b, a = px[x, y]
            if a and 35 < r < 165 and 0.45 * r < g < 0.85 * r and b < 0.7 * r:
                px[x, y] = (min(255, int(r * 1.15)), int(g * 0.45), int(r * 0.42), a)
    im.save(DEST / f"{name}.png")


fix_ribbon("walk", (314, 58, 330, 96))
fix_ribbon("attack", (56, 60, 78, 80))
