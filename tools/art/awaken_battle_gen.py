#!/usr/bin/env python3
"""각성기는 있는데 전투 그림이 없던 3등급 동료 8명의 전투 초상 — ChatGPT(Codex).

  python tools/art/awaken_battle_gen.py              없는 것만 그린다
  python tools/art/awaken_battle_gen.py cp_c03 ...   골라서 다시 그린다
  python tools/art/awaken_battle_gen.py --install    흰 바탕을 지워 assets/portraits/battle/ 에 넣는다(이미 있으면 백업)
결과: assets/_drafts/awaken_battle/<id>.png   (codex exec 는 동시에 하나만)
참고 그림 두 장: 지금 초상(얼굴·옷) + 이미 쓰는 전투 그림(화풍·구도).
"""
import shutil
import subprocess
import sys
import time

import numpy as np
from PIL import Image
from scipy import ndimage

sys.path.insert(0, __file__.rsplit("awaken_battle_gen.py", 1)[0])
from battle_install import cut  # noqa: E402
from battle_npc_gpt_gen import HEAD, MODEL, ROOT, STYLE, ref_png, snapshot  # noqa: E402

OUT = ROOT / "assets" / "_drafts" / "awaken_battle"
DST = ROOT / "assets" / "portraits" / "battle"
BAK = ROOT / "assets" / "_drafts" / "backup" / "awaken_battle"

# id: (화풍 참고로 붙일 전투 그림, 자세와 기운)
JOBS = {
    "cp_c31": ("cp_samyeong", "The Silla monk Uisang. He raises his ringed staff high in one hand while the long scroll unrolls and circles around him; behind him one huge flat boulder floats in the air, "
               "lifted by calm golden light. Golden and pale-white energy ribbons, a few small floating stones."),
    "cp_c33": ("cp_seosan", "The Goryeo monk Jinul. He stands firm with one palm held forward in a calm gesture and the wooden staff planted, eyes gentle and clear; a large round halo of soft moon-white and gold light "
               "opens behind him and pushes thin dark smoke away. Lotus petals drift around."),
    "cp_doseon": ("cp_seosan", "The late-Silla monk Doseon, master of mountain and water geomancy. He strikes the ground with his long plain wooden staff; from that point green-gold lines of earth energy rise and form "
                  "small misty mountain ridges and a winding stream circling his feet. Leaves drift upward."),
    "cp_sejong": ("cp_yulgok", "The early-Joseon scholar-official Jeong In-ji. He sweeps his brush through the air in a wide arc and an open book is held in the other hand; blank sheets of paper fly in a spiral with "
                  "blue-green ink light. The sheets and the book pages must be completely blank, no letters."),
    "cp_pakyeon": ("cp_toegye", "The early-Joseon court musician Bak Yeon. He swings a small horn mallet to strike a floating row of L-shaped pale jade chime stones (Korean pyeongyeong) hanging in the air beside him; "
                   "visible rings of jade-green and silver sound waves spread out from the stones."),
    "cp_c03": ("cp_yulgok", "The late-Goryeo scholar Mun Ik-jeom. He throws open the small cloth pouch and cotton seeds burst into many fluffy white cotton bolls that swirl around him in warm golden light, "
               "with long threads of white cotton yarn curling like ribbons. Kind, determined smile."),
    "cp_c06": ("cp_c15", "The founding statesman of Joseon, Jeong Do-jeon. He points forward commandingly with one hand and holds up the unrolled city plan in the other; glowing silver-blue lines of a fortress wall and "
               "square street grid rise from the ground around him like a formation. Stern, confident face."),
    "cp_joheon": ("cp_kimyushin", "The righteous-army leader Jo Heon of the Imjin War, a scholar who took up arms. He charges forward with a straight Joseon hwando sword raised in one hand and a folded paper manifesto "
                  "clenched in the other; a plain red war banner without any letters streams behind him, orange fire ribbons swirl around."),
}
ASK = ("Two images are attached. Image 1 is the character: keep exactly the same face, age, beard or shaved head, hat, robe design and robe colours. "
       "Image 2 shows the art style, line weight, energy effects, full-body framing and dynamic pose level to match; do NOT copy its character or clothes.\n"
       "Draw the character of image 1 as a new full-body battle pose illustration: ")
FMT = (" The whole body from hat to feet is visible, feet in Korean shoes or straw sandals, two hands with five fingers each. "
       "Output format: one single character, tall 2:3 vertical, plain flat pure white background for cutout, no ground shadow, no scenery. ")


PLAIN = ("cp_c33", "cp_sejong")  # 새하얀 후광·바지가 함께 지워지는 그림은 바깥 바탕만 지운다


def cut2(path, hole=700):
    """cut() 뒤에도 기운 띠 안쪽에 갇혀 남은 새하얀 바탕을 지운다(옷·솜·종이는 색이 있어 남는다)."""
    im = cut(path).convert("RGBA")
    a = np.array(im)
    lab, n = ndimage.label((a[..., :3].min(axis=2) >= 251) & (a[..., 3] > 0))
    size = ndimage.sum(np.ones(lab.shape), lab, range(1, n + 1))
    mask = np.isin(lab, [i + 1 for i, s in enumerate(size) if s >= hole])
    mask = ndimage.binary_dilation(mask, iterations=1)
    a[..., 3] = (a[..., 3] * (1 - ndimage.gaussian_filter(mask.astype(float), 0.7))).astype("uint8")
    return Image.fromarray(a)


def gen(rid: str) -> bool:
    style, pose = JOBS[rid]
    face = ref_png(ROOT / "assets" / "portraits" / f"{rid}.png", rid + "_face")
    sref = ref_png(DST / f"{style}.png", style + "_style")
    cmd = ["codex", "exec", "--skip-git-repo-check", "-m", MODEL, "-i", str(face), "-i", str(sref), "-"]
    for attempt in (1, 2):
        before, t0 = snapshot(), time.time()
        try:
            subprocess.run(cmd, input=HEAD + ASK + pose + FMT + STYLE, text=True, encoding="utf-8", timeout=600,
                           stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, shell=(sys.platform == "win32"))
        except subprocess.TimeoutExpired:
            pass
        new = sorted(snapshot() - before, key=lambda p: p.stat().st_mtime)
        if new:
            OUT.mkdir(parents=True, exist_ok=True)
            shutil.copy(new[-1], OUT / f"{rid}.png")
            print(f"ok {rid} {time.time() - t0:.0f}s", flush=True)
            return True
        print(f"x {rid} 시도{attempt} 실패 {time.time() - t0:.0f}s", flush=True)
    return False


def main():
    ids = [a for a in sys.argv[1:] if not a.startswith("--")]
    if "--install" in sys.argv:
        for i in ids or [i for i in JOBS if (OUT / f"{i}.png").exists()]:
            if (DST / f"{i}.png").exists() and not (BAK / f"{i}.png").exists():
                BAK.mkdir(parents=True, exist_ok=True)
                shutil.copy(DST / f"{i}.png", BAK / f"{i}.png")
            (cut if i in PLAIN else cut2)(OUT / f"{i}.png").save(DST / f"{i}.png")
            print("설치", i, flush=True)
        return
    fails = 0
    for i in ids or [i for i in JOBS if not (OUT / f"{i}.png").exists()]:
        fails = 0 if gen(i) else fails + 1
        if fails >= 2:
            print("연속 실패 2회 — 한도 소진으로 보고 중단", flush=True)
            break
    print("끝", flush=True)


if __name__ == "__main__":
    main()
