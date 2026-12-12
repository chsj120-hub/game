"""행동·전투 버튼 아이콘 20개를 한 장으로 뽑아 잘라 assets/ui/act/<이름>.png 로 저장.

python ui_action_icons.py     (이미 뽑은 시트가 있으면 자르기만)
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

sys.path.insert(0, str(Path(__file__).resolve().parent))
from hero_flow_gen import step  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
SHEET = ROOT / "assets/concept/ui_frames/act_icons_sheet.png"
OUT = ROOT / "assets/ui/act"

ICONS = [  # (파일 이름, 그림) — 5칸 × 4줄 순서
    ("camp", "a small canvas tent with a campfire in front"),
    ("search", "a Korean brass geomancer compass"),
    ("gather", "a woven straw basket full of green herbs"),
    ("hunt", "a Korean traditional bow with one arrow"),
    ("stop", "an open raised palm hand, warm skin colour"),
    ("fast", "a pair of straw sandals with speed lines"),
    ("bag", "a cloth travel bundle backpack tied with a knot"),
    ("quest", "a rolled paper scroll with a red ribbon"),
    ("party", "two small smiling Joseon travelers side by side, heads and shoulders"),
    ("menu", "a stack of three wooden name tags on a red cord"),
    ("map", "a folded hand drawn map with a red route"),
    ("attack", "a Korean straight sword, diagonal"),
    ("skill", "a yellow paper talisman with red brush marks and a small glow, no letters"),
    ("combo", "two fists bumping with a golden spark"),
    ("item", "a gourd medicine bottle with a red cord"),
    ("special", "a round archery target with an arrow in the middle"),
    ("guard", "a round wooden shield with a brass boss"),
    ("flee", "a small cloud of dust with two footprints running away"),
    ("auto", "two circular arrows forming a loop, golden"),
    ("endturn", "an hourglass with a wooden frame"),
]


ICONS2 = [  # 야영·창에서 쓰는 두 번째 시트 (5칸 × 2줄)
    ("rest", "a rolled sleeping mat with a Korean wooden pillow and small z shapes"),
    ("perform", "a Korean bamboo flute with two golden music notes"),
    ("meditate", "a person in grey robe sitting cross-legged meditating, small"),
    ("tinker", "a spool of thread with a sewing needle and a small hammer"),
    ("meal", "a bowl of steaming rice with a spoon and chopsticks"),
    ("nomeal", "an empty upside-down brass bowl"),
    ("sleep", "a yellow crescent moon with two small stars"),
    ("gift", "a gift bundle wrapped in pink and green Korean bojagi cloth"),
    ("cook", "a black iron cauldron over a small fire with steam"),
    ("unknown", "a large golden question mark on a round wooden token"),
]
SHEET2 = ROOT / "assets/concept/ui_frames/act_icons_sheet2.png"


def cut(sheet=SHEET, icons=ICONS, grid_rows=4):
    im = Image.open(sheet).convert("RGBA")
    a = np.array(im)
    if a[..., 3].min() > 250:  # 투명이 아니면 모서리 색을 배경으로 지움
        bg = a[0, 0, :3].astype(int)
        near = (np.abs(a[..., :3].astype(int) - bg).sum(axis=2) < 40)
        lab, _ = ndimage.label(near)
        edge = set(lab[0]) | set(lab[-1]) | set(lab[:, 0]) | set(lab[:, -1])
        a[np.isin(lab, list(edge - {0})), 3] = 0
        im = Image.fromarray(a)
    # 덩어리를 칸(5×4)별로 모아 자른다 — 칸 경계를 넘어 그려져도 안 잘리게
    solid = np.array(im)[..., 3] > 40
    lab, n = ndimage.label(ndimage.binary_dilation(solid, iterations=3))
    cw, ch = im.width / 5, im.height / grid_rows
    cells = {}
    for i, sl in enumerate(ndimage.find_objects(lab), 1):
        ys, xs = sl
        if (lab[sl] == i).sum() < 120:
            continue
        key = int((ys.start + ys.stop) / 2 // ch) * 5 + int((xs.start + xs.stop) / 2 // cw)
        b = cells.get(key, (xs.start, ys.start, xs.stop, ys.stop))
        cells[key] = (min(b[0], xs.start), min(b[1], ys.start), max(b[2], xs.stop), max(b[3], ys.stop))
    OUT.mkdir(parents=True, exist_ok=True)
    for k, (name, _) in enumerate(icons):
        if k not in cells:
            print("없음", name)
            continue
        part = im.crop(cells[k])
        s = max(part.size)
        sq = Image.new("RGBA", (s, s))
        sq.paste(part, ((s - part.width) // 2, (s - part.height) // 2))
        sq.resize((128, 128), Image.LANCZOS).save(OUT / f"{name}.png")
    print("잘라낸 아이콘", len(cells))


if __name__ == "__main__":
    for label, sheet, icons, nrows in [("action icons", SHEET, ICONS, 4), ("action icons 2", SHEET2, ICONS2, 2)]:
        listing = "\n".join(f"{i + 1}. {d}" for i, (_, d) in enumerate(icons))
        ok = step(label, sheet,
                  "IMAGE 1 is the icon art style: keep exactly that cute thick-outline game icon style and warm colours.\n"
                  f"Make one landscape image containing {len(icons)} separate icons in a strict grid of 5 columns and {nrows} rows, "
                  "evenly spaced with wide empty gaps so no two icons touch, fully transparent background, no text, no frames.\n"
                  "In reading order:\n" + listing,
                  [ROOT / "assets/concept/ui_frames/icons_sheet.png"])
        if ok:
            cut(sheet, icons, nrows)
