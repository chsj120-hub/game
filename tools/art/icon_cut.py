#!/usr/bin/env python3
"""icon_batches.py 가 만든 3열×2행 시트(마젠타 배경)를 잘라 아이콘 128×128 PNG(투명 배경)로 만든다.

  python tools/art/icon_cut.py <시트폴더> <출력폴더>     # 예: ... scratchpad/icons_out assets/icons/items
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

IDS = {
    1: ["sp_paju_jangdan_kong", "sp_icheon_salsal", "sp_jaeryeong_gam", "sp_sincheon_pyeongya_ori", "sp_pyeongyang_euneo_dry", "sp_sakju_sambe"],
    2: ["sp_deokwon_haejo", "food_wild_leek", "food_chestnut", "food_sea_lettuce", "food_river_snail", "food_sweet_fish"],
    3: ["food_geumgang_songi_prime", "food_jeju_okdom", "food_baekdu_snow_pheasant", "food_paldo_royal_rice", "mat_haeju_surok_clay", "mat_pyeongyang_munsu_stone"],
    4: ["food_cheongi_herb_meat", "mat_samhan_cheongdong_ingot", "mat_baekdu_cheongi_iron", "herb_gwangju_cheongung", "herb_hwanghae_baekha", "herb_pyeongnam_doraji"],
    5: ["herb_seorak_hwanggi", "herb_cheongi_seoncho", "eq_w4_cheolbong_janggun", "eq_w4_baekryong_chang", "eq_w4_hongryeon_gung", "eq_w5_cheonji_singeom"],
    6: ["eq_w5_daedong_hoeryong_pyeongon", "fr_t1_dalrae_bap", "fr_t1_bam_juk", "fr_t1_parae_bap", "fr_t1_daseulgi_guk", "fr_t1_eogeo_gui"],
    7: ["fr_t1_nurungji_tang"],
    8: ["mat_sesame_oil", "mat_perilla_oil", "mat_vinegar", "mat_firewood", "mat_straw_rope", "mat_oil_paper"],
    10: ["item_oil_lantern", "gift_misori", "gift_oiled_umbrella", "gift_sesame_dasik"],
    9: ["food_egg", "food_tofu", "food_garlic", "food_kimchi", "food_jeotgal"],
}
SIZE = 128
PAD = 8


def keyed(img):
    a = np.asarray(img.convert("RGB")).astype(int)
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    bg = (r > 150) & (b > 150) & ((r + b) / 2 - g > 70)
    rgba = np.dstack([a, np.where(bg, 0, 255)]).astype(np.uint8)
    return Image.fromarray(rgba, "RGBA")


def main(src, out):
    src, out = Path(src), Path(out)
    out.mkdir(parents=True, exist_ok=True)
    n_done = 0
    for n, ids in IDS.items():
        f = src / f"sheet_{n}.png"
        if not f.exists():
            continue
        sh = Image.open(f).convert("RGB")
        w, h = sh.size
        for i, iid in enumerate(ids):
            c, r = i % 3, i // 3
            cell = keyed(sh.crop((c * w // 3, r * h // 2, (c + 1) * w // 3, (r + 1) * h // 2)))
            bb = cell.getchannel("A").point(lambda v: 255 if v > 0 else 0).getbbox()
            if not bb:
                print("빈 칸", iid)
                continue
            cell = cell.crop(bb)
            s = (SIZE - 2 * PAD) / max(cell.size)
            cell = cell.resize((max(1, round(cell.width * s)), max(1, round(cell.height * s))), Image.LANCZOS)
            canvas = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
            canvas.paste(cell, ((SIZE - cell.width) // 2, (SIZE - cell.height) // 2), cell)
            canvas.save(out / f"{iid}.png")
            n_done += 1
    print("저장", n_done, "->", out)


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
