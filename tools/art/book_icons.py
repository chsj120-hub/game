#!/usr/bin/env python3
"""서책 아이콘 — ChatGPT 가 그린 빈 표지 4색(2x2 한 장)에 게임 글꼴로 제목을 찍는다.
남색=답사록, 초록=의서, 주황=조리서, 붉은색=비전서. 결과는 assets/_drafts/icon_v2/books/ (본 파일 안 건드림)

  python tools/art/book_icons.py
"""
import json
import re
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage

ROOT = Path(__file__).resolve().parents[2]
BASE = ROOT / "assets" / "_drafts" / "icon_v2"
SHEET = BASE / "ref" / "books_gpt.png"
OUT = BASE / "books"
FONT = "C:/Windows/Fonts/batang.ttc"


## 유산 자체가 서책인 것 -> (표지 색, 제목). 유산 아이콘 폴더에 책 모양으로 넣는다.
HERITAGE_BOOKS = {
    "her_013": ("red", "훈민정음"), "her_n208": ("orange", "해례본"), "her_014": ("blue", "조선경국전"),
    "her_n209": ("green", "조선실록"), "her_n027": ("red", "녹우당문서"), "her_n036": ("orange", "모란시첩"),
    "her_n394": ("blue", "유배일기"), "her_n425": ("green", "순력기"), "her_n445": ("blue", "어사순력기"),
}


def covers():
    """색 이름 -> (투명 배경 표지, 제목 칸 좌표)"""
    sheet = np.array(Image.open(SHEET).convert("RGB")).astype(int)
    h, w = sheet.shape[:2]
    out = {}
    for name, (qx, qy) in zip(["blue", "green", "orange", "red"], [(0, 0), (1, 0), (0, 1), (1, 1)]):
        q = sheet[qy * h // 2:(qy + 1) * h // 2, qx * w // 2:(qx + 1) * w // 2]
        white = (q > 236).all(axis=2)
        lab, _ = ndimage.label(white)
        edge = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) - {0}
        obj = ~np.isin(lab, list(edge))
        lab2, n = ndimage.label(obj)
        obj = lab2 == int(np.argmax(ndimage.sum(obj, lab2, range(1, n + 1)))) + 1
        ys, xs = np.where(obj)
        rgba = np.dstack([q, np.where(obj, 255, 0)]).astype(np.uint8)
        crop = Image.fromarray(rgba).crop((xs.min(), ys.min(), xs.max() + 1, ys.max() + 1))
        # 제목 칸 = 위쪽 절반에 있는 가장 큰 크림색 덩어리
        a = np.array(crop).astype(int)
        cream = (a[..., 0] > 235) & (a[..., 1] > 215) & (a[..., 2] > 160) & (a[..., 2] < 235) & (a[..., 3] > 0)
        cream[int(a.shape[0] * 0.8):] = False
        cream[:, int(a.shape[1] * 0.6):] = False
        lab3, n3 = ndimage.label(cream)
        big = lab3 == int(np.argmax(ndimage.sum(cream, lab3, range(1, n3 + 1)))) + 1
        sy, sx = np.where(big)
        out[name] = (crop, (sx.min(), sy.min(), sx.max(), sy.max()))
    return out


def short_title(name: str) -> str:
    n = re.sub(r"[《》【】「」『』\[\]()·]", " ", name)
    for tail in ["답사록", "비전서", "조리서", "의서", "제작법", "레시피북"]:
        n = n.replace(tail, " ")
    words = n.split()
    if not words:
        return name[:4]
    picked = words[-1]
    for w in reversed(words[:-1]):
        if len(w + picked) > 5:
            break
        picked = w + picked
    return picked[:5]


def stamp(cover, box, title):
    im = cover.copy()
    d = ImageDraw.Draw(im)
    x0, y0, x1, y1 = box
    n = max(1, len(title))
    size = int(min((x1 - x0) * 0.92, (y1 - y0) * 0.94 / n))
    font = ImageFont.truetype(FONT, size)
    top = (y0 + y1) / 2 - n * size / 2
    for i, ch in enumerate(title):
        d.text(((x0 + x1) / 2, top + i * size + size / 2), ch, font=font, fill=(38, 20, 8), anchor="mm",
               stroke_width=max(1, size // 22), stroke_fill=(38, 20, 8))
    s = max(im.size) * 106 // 100
    c = Image.new("RGBA", (s, s))
    c.paste(im, ((s - im.width) // 2, (s - im.height) // 2))
    return c.resize((128, 128), Image.LANCZOS)


def rows(file, key):
    return json.loads((ROOT / "data" / file).read_text(encoding="utf-8")).get(key, [])


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    cv = covers()
    jobs = [(r, "blue") for r in rows("06_life_gear.json", "life_gear") if str(r["id"]).startswith("rec_")]
    for r in rows("15_recipe_books.json", "books"):
        kind = str(r.get("type", ""))
        color = "orange" if kind == "food" else "green" if kind in ("medicine", "herbal") else "red"
        jobs.append((r, color))
    jobs += [(r, "red") for r in rows("03_specialties.json", "specialty_recipes")]
    titles = [short_title(r["name"]) for r, _ in jobs]
    for (r, color), title in zip(jobs, titles):
        if titles.count(title) > 1:  # 같은 제목이면 앞의 고장 이름을 붙여 구별
            first = re.sub(r"[《》【】「」『』\[\]()·]", " ", r["name"]).split()[0][:2]
            if not title.startswith(first):
                title = (first + title)[:6]
        cover, box = cv[color]
        stamp(cover, box, title).save(OUT / f"{r['id']}.png")
    her_out = BASE / "heritage"
    her_out.mkdir(parents=True, exist_ok=True)
    for hid, (color, title) in HERITAGE_BOOKS.items():
        cover, box = cv[color]
        stamp(cover, box, title).save(her_out / f"{hid}.png")
    print("서책 아이콘", len(jobs), "· 서책 유산", len(HERITAGE_BOOKS))


if __name__ == "__main__":
    main()
