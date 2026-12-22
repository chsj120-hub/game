#!/usr/bin/env python3
"""도트 화풍(A안) 그림 생성기 — ChatGPT(Codex CLI)로 그리고 게임 규격으로 다듬는다.

  적 도트 한 장 :  python tools/art/pixel_gen.py enemy en_wolf "a snarling grey wolf, four legs"
  지역 배경 한 벌:  python tools/art/pixel_gen.py region map_02 "sunny spring countryside of southern Gyeonggi, pine trees, thatched houses"

원본은 assets/concept/pixel_src/ 에 남고, 이미 있는 원본은 다시 그리지 않는다(다시 뽑으려면 그 파일을 지운다).
도트 크기: 원본 1칸 = 화면 2px (주인공 128px 시트를 2배로 그리는 것과 같음).
"""
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

sys.path.insert(0, str(Path(__file__).resolve().parent))
import hero_flow_gen as g  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "assets/concept/pixel_src"
STYLE_REF = ROOT / "assets/concept/travel_samples/A_pixel_travel.png"
STYLE = ("IMAGE 1 is a screenshot of the game: match its crisp pixel art style, outline weight and palette exactly. "
         "No text, no letters, no UI, no shadows on the ground. ")
KEY = "Everything that is not the subject is one solid flat pure magenta #FF00FF. "


# ---------------------------------------------------------------- 다듬기
def key_magenta(path: Path) -> Image.Image:
    """자홍 배경을 지운다. 도트라 반투명 없이 0/255, 테두리에 남은 자홍 번짐도 지움."""
    a = np.asarray(Image.open(path).convert("RGB")).astype(np.int32)
    mag = np.minimum(a[..., 0], a[..., 2]) - a[..., 1]
    clear = mag > 70
    fringe = (mag > 30) & ndimage.binary_dilation(clear, iterations=3)
    alpha = np.where(clear | fringe, 0, 255)
    return Image.fromarray(np.dstack([a, alpha]).astype(np.uint8))


def pixelize(im: Image.Image, w: int, h: int, colors: int = 40) -> Image.Image:
    """w×h 도트로 줄이고 색 수를 제한, 투명도는 0/255."""
    small = im.convert("RGBa").resize((max(1, w), max(1, h)), Image.BOX).convert("RGBA")
    alpha = small.getchannel("A").point(lambda v: 255 if v >= 128 else 0)
    rgb = small.convert("RGB").quantize(colors, method=Image.MEDIANCUT, dither=Image.NONE).convert("RGB")
    out = rgb.convert("RGBA")
    out.putalpha(alpha)
    return out


def trim(im: Image.Image) -> Image.Image:
    return im.crop(im.getchannel("A").getbbox())


def x2(im: Image.Image) -> Image.Image:
    return im.resize((im.width * 2, im.height * 2), Image.NEAREST)


def mirrored(half: Image.Image) -> Image.Image:
    """좌우 뒤집어 이어 붙여 이음매 없이 반복되는 띠를 만든다."""
    out = Image.new("RGBA", (half.width * 2, half.height))
    out.paste(half, (0, 0))
    out.paste(half.transpose(Image.FLIP_LEFT_RIGHT), (half.width, 0))
    return out


# ---------------------------------------------------------------- 이동: 탈것 · 일행
## id → (설명, 도트 높이, 도트 최대 너비). 주인공 키 ≈ 122 도트
MOUNTS = {
    "mt_donkey": ("a small grey Korean donkey with a pack saddle and cloth bundles", 92, 150),
    "mt_jeju_pony": ("a short sturdy brown Jeju pony with a shaggy black mane, saddle and bundles", 90, 150),
    "mt_junma": ("a tall sleek chestnut horse with a Joseon saddle and bundles", 118, 175),
    "mt_warhorse": ("a muscular dark brown Joseon army horse with red tassels, armored saddle blanket", 120, 175),
    "mt_jeju_heonma": ("an elegant white tribute horse with a blue and gold ornamental saddle", 116, 175),
    "mt_haetae": ("a haetae, the Korean guardian lion-like beast with one small horn, teal scales and curly mane, friendly, with a saddle", 106, 165),
    "mt_white_tiger": ("a large friendly white tiger with black stripes walking calmly, with a red saddle blanket", 98, 180),
    "mt_cheonma": ("a white heavenly horse with large feathered wings and flowing sky-blue mane, soft glow", 128, 190),
    "mt_hwangpo_boat": ("a small Joseon river boat with a single ochre-yellow cloth sail, wooden hull, side view, empty, no water", 150, 200),
    "mt_joun_ship": ("a wide Joseon cargo ship with two tan sails and rice sacks on deck, wooden hull, side view, no people, no water", 175, 250),
}
CREWS = {
    "cls_merchant": "three Joseon peddlers of a merchant caravan: a man carrying a tall A-frame jige loaded with goods, a woman with a big cloth bundle on her head, a young porter with sacks and a walking staff",
    "cls_dosa": "three members of a Joseon wandering troupe: a drummer with a janggu drum, a woman entertainer holding a colorful fan, a monk-like traveler with a straw hat and staff",
    "cls_eosa": "three attendants of a Joseon secret royal inspector: a post-station runner in black with a red-tasseled hat holding a long club, a clerk carrying document bundle, a young servant with a travel pack",
}


def mount(mid: str) -> None:
    desc, th, tw = MOUNTS[mid]
    src = SRC / f"{mid}.png"
    if not g.step(mid, src, STYLE + "Draw exactly ONE thing, strict side view FACING RIGHT, walking, no rider, full body, filling most of the picture: "
                  + desc + ". " + KEY, [STYLE_REF]):
        return
    body = trim(key_magenta(src))
    k = min(th / body.height, tw / body.width)
    out = ROOT / f"assets/characters/{mid}/walk.png"
    out.parent.mkdir(parents=True, exist_ok=True)
    trim(pixelize(body, round(body.width * k), round(body.height * k))).save(out)
    print("저장", out.relative_to(ROOT))


def crew(cls: str) -> None:
    src = SRC / f"crew_{cls}.png"
    if not g.step("crew_" + cls, src, STYLE + "Draw exactly THREE separate full-body characters in one row with WIDE empty gaps between them (they must not touch), "
                  "all in strict side view WALKING TO THE RIGHT, same chibi proportions and same height as the reference hero: " + CREWS[cls] + ". " + KEY, [STYLE_REF]):
        return
    im = key_magenta(src)
    lab, n = ndimage.label(ndimage.binary_dilation(np.asarray(im.getchannel("A")) > 0, iterations=4))
    boxes = ndimage.find_objects(lab)
    big = sorted(range(n), key=lambda i: -int((lab[boxes[i]] == i + 1).sum()))[:3]
    big.sort(key=lambda i: boxes[i][1].start)
    parts = []
    for i in big:
        a = np.array(im.crop((boxes[i][1].start, boxes[i][0].start, boxes[i][1].stop, boxes[i][0].stop)))
        a[..., 3] = np.where(lab[boxes[i]] == i + 1, a[..., 3], 0)
        parts.append(trim(Image.fromarray(a)))
    k = 114 / max(q.height for q in parts)  # 같은 배율로 줄여 키 차이는 남김
    out = ROOT / f"assets/characters/crew_{cls}"
    out.mkdir(parents=True, exist_ok=True)
    for j, q in enumerate(parts):
        trim(pixelize(q, round(q.width * k), round(q.height * k))).save(out / f"{j + 1}.png")
    print("저장", out.relative_to(ROOT), len(parts), [q.size for q in parts])


# ---------------------------------------------------------------- 배 · 뱃길 배경 · 대표 에셋
BOATS = {"mt_hwangpo_boat": ("boat_hwangpo", 340), "mt_joun_ship": ("boat_joun", 450)}  # id → (원본, 도트 너비)
## 대표 에셋(고급) → 도트 높이
SHARED = {"pine": 165, "willow": 150, "thatched": 100, "tiled": 98, "wall": 46, "reeds": 58, "rock": 40, "bush": 34}


def boats() -> None:
    for mid, (name, w) in BOATS.items():
        body = trim(key_magenta(SRC / f"{name}.png"))
        trim(pixelize(body, w, round(body.height * w / body.width), 64)).save(ROOT / f"assets/characters/{mid}/walk.png")
    print("boats ok")


def shared() -> None:
    out = ROOT / "assets/parallax/shared"
    out.mkdir(parents=True, exist_ok=True)
    for name, h in SHARED.items():
        body = trim(key_magenta(SRC / f"hq_{name}.png"))
        trim(pixelize(body, round(body.width * h / body.height), h, 64)).save(out / f"{name}.png")
    print("shared ok")


def river() -> None:
    """뱃길 배경 3층: 건너편 산 · 물가 나무와 갈대 · 강물. shared() 를 먼저 돌린다."""
    out = ROOT / "assets/parallax/river"
    out.mkdir(parents=True, exist_ok=True)
    bank = 256  # 건너편 물가 높이(도트)
    src = trim(key_magenta(SRC / "river_far.png"))
    strip = pixelize(src, W // 2, round(src.height * (W // 2) / src.width), 40)
    far = Image.new("RGBA", (W, H))
    far.alpha_composite(mirrored(strip), (0, bank + 6 - strip.height))
    water = Image.open(SRC / "river_water.png").convert("RGBA")
    tile = pixelize(water, W // 2, round(water.height * (W // 2) / water.width), 32)
    ground = Image.new("RGBA", (W, H))
    body = mirrored(tile.crop((0, 0, W // 2, H - bank)))
    # 건너편 물빛에서 앞쪽 물빛으로 서서히: 경계선이 보이지 않게
    a = np.array(body).astype(np.float32)
    a[..., :3] *= (0.82, 0.90, 0.93)
    shore = np.array(far.crop((0, bank + 2, W, bank + 5)).convert("RGB")).reshape(-1, 3).mean(0)
    for y in range(40):
        k = (y / 40.0)
        a[y, :, :3] = shore * (1 - k) + a[y, :, :3] * k
    ground.alpha_composite(Image.fromarray(a.clip(0, 255).astype(np.uint8)), (0, bank))
    mid = Image.new("RGBA", (W, H))
    for name, cx, scale, drop in (("willow", 110, 0.55, 8), ("reeds", 175, 0.6, 12), ("rock", 430, 0.7, 14),
                                  ("reeds", 640, 0.5, 8), ("willow", 800, 0.42, 6), ("rock", 850, 0.55, 10)):
        o = Image.open(ROOT / f"assets/parallax/shared/{name}.png").convert("RGBA")
        o = pixelize(o, round(o.width * scale), round(o.height * scale), 40)
        mid.alpha_composite(o, (cx - o.width // 2, bank + drop - o.height))
    for n, layer in (("far", far), ("mid", mid), ("ground", ground)):
        x2(layer).save(out / f"{n}.png")
    print("river ok")


## 고급 에셋으로 가운데 층을 짜는 지역: (에셋, 가운데 x, 도트 높이, 좌우 뒤집기)
HQ_PLANS = {"map_02": [("willow", 62, 104, False), ("thatched", 178, 66, False), ("bush", 258, 22, False),
                       ("pine", 362, 112, False), ("wall", 478, 30, False), ("tiled", 580, 70, False),
                       ("rock", 690, 24, False), ("pine", 768, 90, True), ("thatched", 884, 58, True),
                       ("reeds", 940, 28, False)]}


def town(rid: str) -> None:
    """HQ_PLANS 지역의 mid 와 전투 배경을 고급 에셋(hq_*.png)으로 다시 만든다."""
    mid = meadow(rid)
    for name, cx, h, flip in HQ_PLANS[rid]:
        body = trim(key_magenta(SRC / f"hq_{name}.png"))
        o = pixelize(body, round(body.width * h / body.height), h, 48)
        if flip:
            o = o.transpose(Image.FLIP_LEFT_RIGHT)
        mid.alpha_composite(o, (max(2, min(W - o.width - 2, cx - o.width // 2)), HORIZON - o.height))
    pdir = ROOT / f"assets/parallax/{rid}"
    x2(mid).save(pdir / "mid.png")
    top, bot = np.array([97, 163, 224]), np.array([214, 232, 245])
    sky = np.zeros((H * 2, W * 2, 3), np.uint8)
    for i, k in enumerate(np.linspace(0, 1, 10)):
        sky[i * H * 2 // 10:(i + 1) * H * 2 // 10] = top + (bot - top) * k
    battle = Image.fromarray(sky).convert("RGBA")
    for n in ("far", "mid", "ground", "near"):
        battle.alpha_composite(Image.open(pdir / f"{n}.png").convert("RGBA"))
    battle.convert("RGB").save(ROOT / f"assets/battle/bg_{rid}.png")
    print("town", rid)


# ---------------------------------------------------------------- 적: 초상을 참고해 전부 도트로
def enemy_from_portrait(eid: str) -> bool:
    """assets/portraits/<id>.png 의 생김새 그대로 도트 한 장. 원본이 있으면 다듬기만 한다."""
    src = SRC / f"{eid}.png"
    prompt = (STYLE + "IMAGE 2 is the design of one enemy: keep its creature type, face, costume, weapons and colours. "
              "Redraw it as exactly ONE enemy sprite in the pixel style of IMAGE 1: full body, side view FACING LEFT, battle-ready stance, "
              "feet (or lowest point) on a flat baseline, chibi proportions like the game hero, filling most of the picture. "
              "If IMAGE 2 shows a group, draw only the leader. Do not copy the background of IMAGE 2. " + KEY)
    if not g.step(eid, src, prompt, [STYLE_REF, ROOT / f"assets/portraits/{eid}.png"]):
        return False
    body = trim(key_magenta(src))
    s = min(122 / body.width, 122 / body.height)
    if body.height > body.width:          # 두발은 주인공 키에 맞춘다
        s = min(122 / body.width, 116 / body.height)
    body = trim(pixelize(body, round(body.width * s), round(body.height * s), 48))
    frame = Image.new("RGBA", (128, 128))
    frame.alpha_composite(body, ((128 - body.width) // 2, 128 - body.height))
    out = ROOT / f"assets/characters/{eid}/idle.png"
    out.parent.mkdir(parents=True, exist_ok=True)
    frame.save(out)
    return True


def all_enemies(skip=("en_wolf",)) -> None:
    ids = sorted(p.stem for p in (ROOT / "assets/portraits").glob("en_*.png") if p.stem not in skip)
    with ThreadPoolExecutor(4) as ex:
        res = list(ex.map(enemy_from_portrait, ids))
    print("적 완료", sum(res), "/", len(ids), "실패:", [i for i, r in zip(ids, res) if not r], flush=True)


# ---------------------------------------------------------------- 아이콘 (무형유산)
HERITAGE_ICONS = {
    "her_int_jongmyo_music": "a Korean royal ritual bronze bell rack (pyeonjong) with golden bells on a red wooden frame",
    "her_int_anseong_namsadang": "a Korean tightrope walker's folding fan over a small drum and a coiled rope, namsadang troupe",
    "her_int_gangneung_danoje": "a Korean folk mask-dance mask with a pointed hat, festival ribbons, Gangneung Dano festival",
    "her_int_jeongseon_arirang": "a mountain path with a bamboo flute and floating musical notes, Korean folk song",
    "her_int_chungju_gayageum": "a Korean gayageum zither with twelve strings and movable bridges, diagonal view",
    "her_int_namwon_pansori": "a Korean pansori set: a barrel drum (buk) with a drumstick and an open paper fan",
    "her_int_jindo_ganggang": "a full moon with a ring of small Korean women in hanbok holding hands and dancing",
    "her_int_andong_hahoetal": "the wooden Hahoe yangban mask with a wide smiling face",
    "her_int_jinju_geommu": "two crossed Korean dance swords with colorful tassels",
    "her_int_pyeongyang_seodo": "a Korean janggu hourglass drum with red strings",
}


def heritage_icon_art(iid: str) -> bool:
    src = SRC / f"{iid}.png"
    prompt = ("IMAGE 1 shows item icons from the game: match their pixel art style, dark outline and bright palette. "
              "Draw exactly ONE new icon, a single centered object filling most of a square picture, no text, no letters: "
              + HERITAGE_ICONS[iid] + ". " + KEY)
    if not g.step(iid, src, prompt, [ROOT / "assets/concept/pixel_src/ref_icons.png"]):
        return False
    body = trim(key_magenta(src))
    s = 112 / max(body.width, body.height)
    body = pixelize(body, round(body.width * s), round(body.height * s), 40)
    frame = Image.new("RGBA", (128, 128))
    frame.alpha_composite(body, ((128 - body.width) // 2, (128 - body.height) // 2))
    frame.save(ROOT / f"assets/icons/heritage/{iid}.png")
    return True


def all_icons() -> None:
    ref = SRC / "ref_icons.png"
    if not ref.exists():
        sheet = Image.new("RGBA", (768, 256), (255, 0, 255, 255))
        for i, n in enumerate((7, 8, 9, 10, 11, 6)):
            sheet.alpha_composite(Image.open(ROOT / f"assets/icons/heritage/her_{n:03d}.png").convert("RGBA"), ((i % 6) * 128, 64))
        sheet.save(ref)
    with ThreadPoolExecutor(2) as ex:
        res = list(ex.map(heritage_icon_art, HERITAGE_ICONS))
    print("아이콘 완료", sum(res), "/", len(res), flush=True)


# ---------------------------------------------------------------- 야영
def camp() -> None:
    """pixel_src/camp_bg.png · sit_<직업>.png → camp/bg.png(960×360), characters/hero_<직업>/sit.png"""
    bg = Image.open(SRC / "camp_bg.png").convert("RGBA")
    bg = pixelize(bg, 960, round(960 * bg.height / bg.width), 64)
    (ROOT / "assets/camp").mkdir(parents=True, exist_ok=True)
    bg.crop((0, 160, 960, 520)).save(ROOT / "assets/camp/bg.png")
    for cls in ("cls_eosa", "cls_merchant", "cls_dosa"):
        body = trim(key_magenta(SRC / f"sit_{cls}.png"))
        s = min(112 / body.height, 126 / body.width)
        body = trim(pixelize(body, round(body.width * s), round(body.height * s)))
        frame = Image.new("RGBA", (128, 128))
        frame.alpha_composite(body, ((128 - body.width) // 2, 128 - body.height))
        frame.save(ROOT / f"assets/characters/hero_{cls}/sit.png")
    print("camp ok")


# ---------------------------------------------------------------- 적
def enemy(eid: str, desc: str) -> None:
    src = SRC / f"{eid}.png"
    ok = g.step(eid, src, STYLE + "Draw exactly ONE enemy sprite for this game, full body, strict side view FACING LEFT, "
                "battle-ready stance, standing on a flat baseline, filling most of the picture: " + desc + ". " + KEY, [STYLE_REF])
    if not ok:
        sys.exit(1)
    body = trim(key_magenta(src))
    # 128×128 한 칸, 발은 바닥 줄. 네발짐승은 폭에, 두발은 키에 먼저 걸린다(주인공 키 ≈ 122)
    s = min(102 / body.width, 118 / body.height)
    body = trim(pixelize(body, round(body.width * s), round(body.height * s)))
    frame = Image.new("RGBA", (128, 128))
    frame.alpha_composite(body, ((128 - body.width) // 2, 128 - body.height))
    out = ROOT / f"assets/characters/{eid}/idle.png"
    out.parent.mkdir(parents=True, exist_ok=True)
    frame.save(out)
    print("저장", out.relative_to(ROOT), body.size)


# ---------------------------------------------------------------- 지역 배경
W, H = 960, 360          # 도트 기준 크기(화면은 2배 = 1920×720)
HORIZON = 292            # 산·나무 아랫선 (화면 y≈584)
ROAD_TOP = 288           # 길 윗선 (화면 y=576)


def objects(path: Path) -> list:
    """한 장에 흩어 그린 물체들을 하나씩 잘라 낸다(큰 것부터)."""
    im = key_magenta(path)
    a = np.asarray(im)
    lab, n = ndimage.label(ndimage.binary_dilation(a[..., 3] > 0, iterations=6))
    out = []
    for i, sl in enumerate(ndimage.find_objects(lab)):
        part = a[sl].copy()
        part[lab[sl] != i + 1, 3] = 0
        if (part[..., 3] > 0).sum() > 4000:
            out.append(trim(Image.fromarray(part)))
    return sorted(out, key=lambda p: -p.width * p.height)


def meadow(rid: str) -> Image.Image:
    """산과 길 사이의 풀밭 — 앞 풀 그림에서 색을 뽑아 점을 흩뿌리고, 윗선에 풀포기를 두른다."""
    nsrc = trim(key_magenta(SRC / f"{rid}_near.png"))
    px = np.asarray(nsrc)
    base = np.median(px[px[..., 3] > 0][:, :3], axis=0)
    light = base * 0.45 + np.array([214, 232, 245]) * 0.18 + np.array([190, 200, 120]) * 0.37
    top = 258
    rng = np.random.default_rng(7)
    field = np.zeros((H, W, 4), np.uint8)
    half = np.zeros((H - top, W // 2, 3))
    half[:] = light
    for k in (0.93, 1.06):
        for _ in range(260):
            y, x = rng.integers(2, H - top - 1), rng.integers(0, W // 2 - 4)
            half[y, x:x + rng.integers(2, 5)] = np.clip(light * k, 0, 255)
    field[top:, :, :3] = np.concatenate([half, half[:, ::-1]], axis=1)
    field[top:, :, 3] = 255
    out = Image.fromarray(field)
    edge = pixelize(nsrc, W // 2, max(5, min(9, round(nsrc.height * (W // 2) / nsrc.width))), 8)
    tint = np.asarray(edge).copy()
    tint[..., :3] = (tint[..., :3] * 0.35 + light * 0.65).astype(np.uint8)
    edge = mirrored(Image.fromarray(tint))
    out.alpha_composite(edge, (0, top - edge.height + 2))
    return out


def region(rid: str, desc: str) -> None:
    jobs = {
        "far": STYLE + "Draw ONLY the distant mountains layer: two overlapping pale blue mountain ridges spanning the full width from edge to edge, "
               "with a flat bottom edge, occupying the lower half of the picture. Setting: " + desc + ". " + KEY,
        "objects": STYLE + "Draw a sprite sheet of SEPARATE scenery objects with wide empty gaps between them, none touching: three different trees, "
                   "two small traditional houses, two low bushes. Side view, each with a flat base. Setting: " + desc + ". " + KEY,
        "ground": STYLE + "Draw ONLY the ground, filling the entire picture edge to edge: side view of a flat dirt travelling path seen from slightly above, "
                  "with a thin line of grass along the very top edge. Uniform from left to right, no big objects. Setting: " + desc + ".",
        "near": STYLE + "Draw ONLY one horizontal row of low foreground grass tufts and tiny flowers across the full width, "
                "flat bottom edge, low height. Setting: " + desc + ". " + KEY,
    }
    with ThreadPoolExecutor(4) as ex:
        res = list(ex.map(lambda kv: g.step(f"{rid}_{kv[0]}", SRC / f"{rid}_{kv[0]}.png", kv[1], [STYLE_REF]), jobs.items()))
    if not all(res):
        sys.exit(1)

    # 먼 산: 절반 폭 + 거울상
    far_src = trim(key_magenta(SRC / f"{rid}_far.png"))
    far = Image.new("RGBA", (W, H))
    ridge = pixelize(far_src, W // 2, min(150, round(far_src.height * (W // 2) / far_src.width)), 16)
    far.alpha_composite(mirrored(ridge), (0, HORIZON - ridge.height))

    # 가운데: 나무·집을 띄엄띄엄 (양 끝은 비워 이음매가 안 보이게)
    objs = objects(SRC / f"{rid}_objects.png")
    big = [o for o in objs if o.width * o.height > 0.3 * objs[0].width * objs[0].height]
    tall = [o for o in big if o.height >= o.width * 0.65]   # 나무
    wide = [o for o in big if o not in tall]                 # 집
    small = [o for o in objs if o not in big]                # 덤불
    mid = meadow(rid)
    plan = [(tall, 0, 60, 128), (wide, 0, 175, 74), (small, 0, 300, 26), (tall, 1, 450, 100),
            (small, 1, 560, 22), (wide, 1, 690, 66), (tall, 2, 860, 116)]
    for group, k, cx, target_h in plan:
        if not group:
            continue
        o = group[k % len(group)]
        s = target_h / o.height
        p = pixelize(o, round(o.width * s), target_h, 32)
        mid.alpha_composite(p, (max(4, min(W - p.width - 4, cx - p.width // 2)), HORIZON - p.height))  # 풀밭 앞쪽에 선다

    # 땅
    gsrc = Image.open(SRC / f"{rid}_ground.png").convert("RGBA")
    band_h = H - ROAD_TOP
    s = (W // 2) / gsrc.width
    scaled = pixelize(gsrc, W // 2, round(gsrc.height * s), 24)
    ground = Image.new("RGBA", (W, H))
    ground.alpha_composite(mirrored(scaled.crop((0, 0, W // 2, band_h))), (0, ROAD_TOP))

    # 앞 풀: 캐릭터 발 아래만
    nsrc = trim(key_magenta(SRC / f"{rid}_near.png"))
    nh = min(26, round(nsrc.height * (W // 2) / nsrc.width))
    near = Image.new("RGBA", (W, H))
    near.alpha_composite(mirrored(pixelize(nsrc, W // 2, nh, 16)), (0, H - nh))

    pdir = ROOT / f"assets/parallax/{rid}"
    for name, layer in (("far", far), ("far_skyfree", far), ("mid", mid), ("ground", ground), ("near", near)):
        x2(layer).save(pdir / f"{name}.png")

    # 전투 배경: 같은 재료에 하늘을 깔아 한 장으로
    top, bot = np.array([97, 163, 224]), np.array([214, 232, 245])
    ramp = np.linspace(0, 1, 10)
    sky = np.zeros((H, W, 3), np.uint8)
    for i, k in enumerate(ramp):
        sky[i * H // 10:(i + 1) * H // 10] = top + (bot - top) * k
    battle = Image.fromarray(sky).convert("RGBA")
    for layer in (far, mid, ground, near):
        battle.alpha_composite(layer)
    x2(battle).convert("RGB").save(ROOT / f"assets/battle/bg_{rid}.png")
    print("저장", pdir.relative_to(ROOT), "+ battle bg · 물체", len(tall), len(wide), len(small))
    if rid in HQ_PLANS:
        town(rid)


if __name__ == "__main__":
    if len(sys.argv) != 4 or sys.argv[1] not in ("enemy", "region"):
        sys.exit(__doc__)
    (enemy if sys.argv[1] == "enemy" else region)(sys.argv[2], sys.argv[3])
