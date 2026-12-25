#!/usr/bin/env python3
"""전투 초상에서 기운 띠 안쪽에 갇혀 남은 새하얀 바탕을 투명하게 지운다. 원본은 assets/_drafts/backup/battle_holes/ 에 둔다.

  python tools/art/battle_hole_fix.py <id> ...
늘 백업 원본에서 다시 만들므로 여러 번 돌려도 같다. 쓴 뒤에는 꼭 눈으로 본다(하얀 불꽃이나 흰 옷이 뚫릴 수 있음).
"""
import shutil
import sys

import numpy as np
from PIL import Image
from scipy import ndimage

sys.path.insert(0, __file__.rsplit("battle_hole_fix.py", 1)[0])
from battle_npc_gpt_gen import ROOT  # noqa: E402

DST = ROOT / "assets" / "portraits" / "battle"
BAK = ROOT / "assets" / "_drafts" / "backup" / "battle_holes"
NEVER = {"cp_bari", "cp_c61"}  # 흰 옷·흰 기운까지 지워진다
# 하얀 옷이나 후광이 함께 있어 이 자리(덩어리의 위, 왼쪽)만 지우는 그림
ONLY = {"cp_sejong": [(598, 72), (940, 883)], "cp_c33": [(622, 303), (679, 300), (706, 95)]}
# 바탕이 아니라 불꽃·기운의 밝은 속이라 남기는 덩어리(넓이)
KEEP = {"cp_c30": {1139, 934, 1194, 1016}}

for i in sys.argv[1:]:
    if i in NEVER:
        print("건너뜀", i)
        continue
    BAK.mkdir(parents=True, exist_ok=True)
    if not (BAK / f"{i}.png").exists():
        shutil.copy(DST / f"{i}.png", BAK / f"{i}.png")
    a = np.array(Image.open(BAK / f"{i}.png").convert("RGBA"))
    lab, n = ndimage.label((a[..., :3].min(axis=2) >= 251) & (a[..., 3] > 200))
    size = ndimage.sum(np.ones(lab.shape), lab, range(1, n + 1))
    box = ndimage.find_objects(lab)
    least = 700 * (a.shape[1] / 1024) ** 2
    if i in ONLY:
        pick = [k + 1 for k, b in enumerate(box) if (b[0].start, b[1].start) in ONLY[i] and size[k] >= least]
    else:
        pick = [k + 1 for k, s in enumerate(size) if s >= least and int(s) not in KEEP.get(i, ())]
    mask = ndimage.binary_dilation(np.isin(lab, pick), iterations=1)
    a[..., 3] = (a[..., 3] * (1 - ndimage.gaussian_filter(mask.astype(float), 0.7))).astype("uint8")
    Image.fromarray(a).save(DST / f"{i}.png")
    print("정리", i, len(pick), int(mask.sum()))
