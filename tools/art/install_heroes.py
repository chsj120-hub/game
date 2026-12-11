#!/usr/bin/env python3
"""어사·도사 새 그림(초상 · 전투 컷인 · 도트 3)을 게임 경로에 넣는다. 도트 키·발 위치는 만덕에 맞춤. 원본은 git 에 있음."""
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
D = ROOT / "assets/_drafts"


def bbox(im):
    return im.getchannel("A").point(lambda v: 255 if v > 8 else 0).getbbox()


def portrait(src: Path, dst: Path):
    im = Image.open(src).convert("RGBA")
    im = im.crop(bbox(im))
    im.resize((round(im.width * 1400 / im.height), 1400), Image.LANCZOS).save(dst)


ref = bbox(Image.open(ROOT / "assets/characters/hero_cls_merchant/idle.png").convert("RGBA"))

for hid in ["eosa", "dosa"]:
    portrait(D / f"hero_v2/hero_cls_{hid}.png", ROOT / f"assets/portraits/hero_cls_{hid}.png")
    portrait(D / f"hero_v2/battle/{hid}.png", ROOT / f"assets/portraits/battle/hero_cls_{hid}.png")
    spr = D / f"sprites_v2/{hid}"
    new = bbox(Image.open(spr / "idle.png").convert("RGBA"))
    f = (ref[3] - ref[1]) / (new[3] - new[1])
    size = round(128 * f)
    ox = 64 - round((new[0] + new[2]) / 2 * f)
    oy = ref[3] - round(new[3] * f)
    for name in ["idle", "walk", "attack"]:
        sheet = Image.open(spr / f"{name}.png").convert("RGBA")
        out = Image.new("RGBA", sheet.size)
        for i in range(sheet.width // 128):
            frame = sheet.crop((i * 128, 0, (i + 1) * 128, 128)).resize((size, size), Image.NEAREST)
            box = bbox(frame)
            dx = ox
            if box and box[2] + dx > 128:   # 팔을 뻗은 자세가 칸을 넘으면 안으로
                dx = 128 - box[2]
            if box and box[0] + dx < 0:
                dx = -box[0]
            cell = Image.new("RGBA", (128, 128))
            cell.paste(frame, (dx, oy), frame)
            out.paste(cell, (i * 128, 0))
        out.save(ROOT / f"assets/characters/hero_cls_{hid}/{name}.png")
    print(hid, f"도트 배율 {f:.2f}")
