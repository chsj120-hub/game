#!/usr/bin/env python3
"""동물형 적 네발 다시 그리기 + 변형 적 도트.

  python tools/art/enemy_variants.py animals     네발·뱀 몸 동물형 다시 그리기
  python tools/art/enemy_variants.py variants    변형 적(색·옷·무기만 바꿈) — 목록은 data_src/phase_w_enemies.json

원본은 assets/concept/pixel_src/ 의 <id>_beast.png · <id>.png. 있으면 다듬기만 한다.
"""
import json
import sys
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import pixel_gen as p  # noqa: E402

SNAKE = "a limbless-or-short-legged serpent body lying LOW on the ground in coils and S-curves, belly touching the ground, head raised and facing left"
ANIMALS = {
    "en_tiger": "a Korean mountain tiger walking on ALL FOUR PAWS, low prowling pose, long tail, orange with black stripes",
    "en_bear": "an Asiatic black bear on ALL FOUR PAWS, heavy lumbering pose, white crescent mark on the chest",
    "en_oreum_boar": "a huge black wild boar on ALL FOUR HOOVES, head lowered to charge, big white tusks, bristly mane",
    "en_gumiho": "a nine-tailed fox spirit as a real fox on ALL FOUR PAWS, orange and white fur, nine fluffy tails fanned out, faint blue foxfire",
    "en_bulgasari": "the Korean iron-eating monster bulgasari on ALL FOUR LEGS: bear-like body, elephant trunk, rhino eyes, ox tail, brown metallic hide",
    "en_ancient_bulgasari": "an ancient armored bulgasari on ALL FOUR LEGS: bear-like body with elephant trunk, covered in dark purple iron plates with glowing orange cracks",
    "en_imugi": "an imugi, a giant Korean serpent that has not yet become a dragon: " + SNAKE + ", no horns, dark blue-green scales",
    "en_lava_serpent": "a young volcanic imugi serpent: " + SNAKE + ", dark brown scales with glowing orange lava cracks",
    "en_halla_serpent": "a green snake god's servant from Mt. Halla: " + SNAKE + ", emerald scales, pale yellow belly, small horns",
    "en_heukryong": "a black dragon of Heaven Lake in the East Asian style: long serpentine body in coils, four short clawed legs on the ground, black scales, antler horns, whiskers, holding no objects",
}


# 사람 모양이 아닌 새 원종
CREATURES = {"en_mountain_wildcat", "en_bakdal_stag", "en_hwanghae_sea_wolf", "en_baekdu_white_bear", "en_dalpaeng_yokai",
             "en_hyeonmu_tortoise_spirit", "en_boss_baekdu_cheongryong", "en_gyeongsang_goma_spirit",
             "en_mudflat_crab", "en_gaema_leopard", "en_sea_imugi", "en_oreum_boar"}


def frame(eid: str, src: Path) -> None:
    body = p.trim(p.key_magenta(src))
    s = min(126 / body.width, 118 / body.height)
    body = p.trim(p.pixelize(body, round(body.width * s), round(body.height * s), 48))
    out = Image.new("RGBA", (128, 128))
    out.alpha_composite(body, ((128 - body.width) // 2, 128 - body.height))
    path = p.ROOT / f"assets/characters/{eid}/idle.png"
    path.parent.mkdir(parents=True, exist_ok=True)
    out.save(path)


def animal(eid: str) -> bool:
    src = p.SRC / f"{eid}_beast.png"
    prompt = (p.STYLE + "Draw exactly ONE wild creature as an enemy sprite in the pixel style of IMAGE 1: " + ANIMALS[eid] + ". "
              "IMAGE 2 is only a colour and face reference. This is an ANIMAL, not a humanoid: it must NOT stand upright, "
              "must NOT wear any clothes, belt or harness, has no human hands. Full body, side view FACING LEFT, aggressive, "
              "wider than tall, lowest point on a flat baseline, filling the width of the picture. " + p.KEY)
    if not p.g.step(eid, src, prompt, [p.STYLE_REF, p.ROOT / f"assets/portraits/{eid}.png"]):
        return False
    frame(eid, src)
    return True


FOUR_LEGS = ("This is an ANIMAL-like creature, not a humanoid: it must NOT stand upright, must NOT wear clothes or hold objects, "
             "has no human hands; wider than tall. ")


def newbase(n: dict) -> bool:
    eid = n["id"]
    src = p.SRC / f"{eid}.png"
    animal_like = n["id"] in CREATURES
    prompt = (p.STYLE + "Draw exactly ONE brand new enemy sprite in the pixel style of IMAGE 1 (do not copy its characters): "
              + n["look"] + ". Korean Joseon folklore. " + (FOUR_LEGS if animal_like else "Chibi proportions like the game hero. ")
              + "Full body, side view FACING LEFT, battle-ready, lowest point on a flat baseline, filling most of the picture. " + p.KEY)
    if not p.g.step(eid, src, prompt, [p.STYLE_REF]):
        return False
    frame(eid, src)
    return True


def variant(v: dict) -> bool:
    eid, base = v["id"], v["base"]
    src = p.SRC / f"{eid}.png"
    ref = p.SRC / f"ref_{base}.png"
    prompt = (p.STYLE + "IMAGE 2 is an existing enemy sprite. Draw a VARIANT of it as exactly ONE sprite: same creature type, "
              "same body shape, same posture (if it walks on four legs it stays on four legs), same size, FACING LEFT, "
              "but clearly different: " + v["look"] + ". The colour change must be obvious at a glance. "
              + (FOUR_LEGS + "Ignore any clothes or held items in the description. " if v["base"] in ANIMALS or v["base"] in CREATURES else "") + p.KEY)
    if not p.g.step(eid, src, prompt, [p.STYLE_REF, ref]):
        return False
    frame(eid, src)
    return True


def run(fn, items, name) -> None:
    with ThreadPoolExecutor(4) as ex:
        res = list(ex.map(fn, items))
    print(name, "완료", sum(res), "/", len(res), "실패:", [i if isinstance(i, str) else i["id"] for i, r in zip(items, res) if not r], flush=True)


if __name__ == "__main__":
    mode = sys.argv[1]
    if mode == "animals":
        run(animal, list(ANIMALS), "동물")
    elif mode == "new":
        run(newbase, json.loads((p.ROOT / "data_src/phase_w_enemies.json").read_text(encoding="utf-8"))["new_enemies"], "새 원종")
    elif mode == "variants":
        VARIANTS = json.loads((p.ROOT / "data_src/phase_w_enemies.json").read_text(encoding="utf-8"))["variants"]
        for base in {v["base"] for v in VARIANTS}:  # 참고 그림: 원본 적 도트를 크게
            im = Image.open(p.ROOT / f"assets/characters/{base}/idle.png").convert("RGBA")
            big = Image.new("RGBA", (768, 768), (255, 0, 255, 255))
            big.alpha_composite(im.resize((768, 768), Image.NEAREST))
            big.save(p.SRC / f"ref_{base}.png")
        run(variant, VARIANTS, "변형")
