#!/usr/bin/env python3
"""거점 건물 그림 9장(주인공 3 × 성장 3단계) — ChatGPT(Codex). 설치 안 함, 사용자가 보고 고른 뒤 설치.
근거: docs/기획서_v3.md §4-A (시작 마을에 세우는 거점 구역, 커질수록 부속 건물이 늘어남)

  python tools/art/homestead_gen.py --list
  python tools/art/homestead_gen.py --all            없는 시안 전부(하나씩)
  python tools/art/homestead_gen.py hs_merchant_1    골라서 다시
결과: assets/_drafts/homestead_gpt/<id>.png (16:9) · 대조표 _sheet.png
설치 대상(고른 뒤): assets/scenes/facility/homestead_<merchant|eosa|dosa>_<1|2|3>.png
"""
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import opening_illust_gen as g  # noqa: E402

g.OUT = g.ROOT / "assets" / "_drafts" / "homestead_gpt"
g.REFTMP = g.OUT / "_ref"
g.STYLE = ("Style: clean line art, vivid cel shading, bright saturated palette, warm storybook-like Korean mobile RPG location illustration, wide 16:9 landscape, full-bleed, "
           "a three-quarter elevated front view of the whole compound so the buildings are clearly readable, no characters in the foreground (tiny background villagers allowed). "
           "All architecture must be historically authentic Joseon-era Korean (thatched or tiled hanok roofs with curved eaves, stone and earthen walls, wooden gates). "
           "Absolutely no Japanese or Chinese architecture, no torii, no pagoda-roof castles. No text, no letters, no signboard writing, no frame, no UI.\n")

COMMON = ("This is stage {n} of 3 of the same player base in the same village from the same camera angle; keep the terrain, road and background identical across stages and only grow the compound. ")

SITE = {
    "merchant": "Jocheon harbour village on Jeju island: black basalt stone walls, a calm bay with moored wooden boats at a stone quay on the left, Mt. Halla faint in the far distance, tangerine trees. ",
    "eosa": "Jinwi county village in Gyeonggi: a low hill behind, a dirt road in front, rice paddies and a stream on the sides, the county office quarter of a small town. ",
    "dosa": "Yeongcheon mountain village in Gyeongsang: pine-covered mountain slope behind, mist in the valley, a stone stairway, a small stream, a shrine spirit tree with a rope (geumjul) near the compound. ",
}
STAGE = {
    "merchant": {
        1: "Stage 1: a single modest thatched merchant house (the Man-deok inn-warehouse) with a small stone-walled yard, a few straw-rope tied goods bundles, a wooden signboard pole with a plain cloth banner (no writing), a lone ox cart.",
        2: "Stage 2: the merchant house is now a tiled-roof main hall with a larger yard, plus a separate storehouse (gotgan) on stilts and a horse stable (mabang) built beside it, a stone wall with a wooden gate, goods stacks, a pair of banners.",
        3: "Stage 3: a large but humble Joseon merchant compound made ONLY of single-storey buildings: a long low tiled hanok main hall with gently curved eaves, a separate thatched-roof storehouse row with plank walls on stilts, a horse stable, low guest-room wings around an open earthen courtyard, a basalt stone wall with a plain wooden gate, goods stacks, boats at a small stone quay in the distance, plain cloth banners. Wide and low, NO towers, NO multi-storey halls, NO stone castle base, NO castle-like or Japanese look, no white plaster walls, no layered roofs.",
    },
    "eosa": {
        1: "Stage 1: a small thatched annex (byeolchae) behind the county office, with a wooden study veranda, a low desk visible, a modest plank gate, a single dusty yard.",
        2: "Stage 2: the annex is now a tiled-roof inspector's lodging with a study hall, a separate grain storehouse and a stable, a proper tiled gate and earthen wall, a hanging flag of a royal secret inspector (plain red cloth, no writing).",
        3: "Stage 3: a grand official compound: a large tiled main hall with a raised pavilion (nujeong), a guest hall (sarangchae), archive library building, stable with horses, a broad stone-paved courtyard, a three-bay tiled gate, a tall flagpole with a red banner, trimmed pine trees.",
    },
    "dosa": {
        1: "Stage 1: a small thatched hermitage hut beside a mountain spirit shrine, yellow talisman papers hanging on a rope, a stone altar, a herb-drying rack, a tiny yard with a stone lantern.",
        2: "Stage 2: the hermitage now has a tiled-roof shrine hall (sadang) with painted eaves, a separate herb garden and drying sheds, an earthen wall with a gate, a row of onggi jars, talisman banners fluttering.",
        3: "Stage 3: a larger Korean mountain Taoist shrine compound made ONLY of single-storey Joseon hanok buildings: a tiled shrine hall (sadang) with simple Korean dancheong under the eaves, a smaller side hall, a thatched herb-drying shed, low guest-room wings, a row of many onggi jars, rough stone steps and an earthen wall with a plain wooden gate, hanging yellow talisman strips and a rope-wrapped spirit tree, mountain mist. Natural wood and earthen walls only. NO castle, NO towers, NO multi-storey halls, NO Japanese shrine look, no torii, no white plaster walls, no stone-base fortress, no layered pagoda roofs.",
    },
}
NAME = {"merchant": "merchant", "eosa": "eosa", "dosa": "dosa"}

g.SHEETS = {}
for c in ("merchant", "eosa", "dosa"):
    for n in (1, 2, 3):
        g.SHEETS[f"hs_{c}_{n}"] = ([], SITE[c] + COMMON.format(n=n) + STAGE[c][n])

if __name__ == "__main__":
    g.main()
