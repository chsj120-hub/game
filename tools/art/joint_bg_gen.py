#!/usr/bin/env python3
"""협동 기술 14개의 연출 배경 — ChatGPT(Codex). 사람은 그리지 않는다(누가 나올지 편성마다 달라 전투 그림을 위에 얹는다).

  python tools/art/joint_bg_gen.py                  없는 것만 그린다
  python tools/art/joint_bg_gen.py jt_table ...     골라서 다시 그린다
  python tools/art/joint_bg_gen.py --install        1536x576 으로 잘라 assets/battle/joint/<id>.png 에 넣는다
결과: assets/_drafts/joint_bg/<id>.png   (codex exec 는 동시에 하나만)
"""
import shutil
import subprocess
import sys
import time

from PIL import Image

sys.path.insert(0, __file__.rsplit("joint_bg_gen.py", 1)[0])
from battle_npc_gpt_gen import HEAD, MODEL, ROOT, snapshot  # noqa: E402

OUT = ROOT / "assets" / "_drafts" / "joint_bg"
DST = ROOT / "assets" / "battle" / "joint"

JOBS = {
    "jt_table": "a warm Joseon country kitchen: a low wooden soban table with steaming rice, soup and small brass dishes beside an earthenware medicine pot, bundles of dried herbs hanging, an iron cauldron on a clay stove, golden steam curling",
    "jt_drive": "a deep Korean pine forest valley at dawn: ropes with cloth strips and a large rope net stretched between trees for a village game drive, wooden signal clappers and a buk drum on a stand, dust and fallen leaves flying, animal tracks on the trail",
    "jt_market": "a lively Joseon market street in bright daylight: thatched stalls with cloth rolls, dried fish, brassware and pottery, a hand scale, strings of round brass coins with square holes bursting into the air with golden sparkles",
    "jt_waterway": "a Korean river gorge seen from low above the water: a flat wooden ferry boat with one plain hemp sail racing on white rapids, and a narrow mountain pass road climbing the cliff beside it, wind streaks and spray",
    "jt_geomancy": "a wide view from a high ridge over folded Korean mountains and a winding river at sunrise: glowing jade-green lines of earth energy running along the ridges and the river and meeting at one bright point",
    "jt_rumor": "a thatched Korean village alley at dusk with stone walls and persimmon trees: a swirling wind carries dozens of small blank paper sheets and autumn leaves over the roofs toward a distant fortress gate",
    "jt_debate": "a quiet Joseon scholar's room at night: a low desk with a candle lamp, stacks of thread-bound books, brush stand and inkstone, a paper lattice door open to a full moon and a plum tree, blank pages floating in warm candlelight",
    "jt_imjin": "a Korean mountain fortress wall at dawn in the late 16th century: plain red and blue war banners without any letters, beacon fires burning on far peaks, and in the bay beyond a fleet of Korean panokseon warships with one turtle ship",
    "jt_sejong": "the stone courtyard of an early-Joseon palace hall in clear morning light: a cauldron-shaped sundial, a stone rain gauge, a wooden rack of L-shaped jade chime stones, an armillary sphere, and thread-bound books with blank pages opening in the breeze",
    "jt_silhak": "a building site of a Joseon fortress of light brick and stone in the late 18th century: a wooden pulley crane lifting a cut stone, a wooden cart, a water wheel beside green rice paddies, and unrolled blueprints with only line drawings and no letters",
    "jt_painting": "a huge unrolled Korean ink-wash landscape scroll whose painted misty peaks, pines and waterfall flow out of the paper and turn into a real coloured landscape, sweeping black brush strokes and splashes of ink in the air",
    "jt_story": "a Joseon street corner at night lit by red and blue paper lanterns: a large open old book with blank pages on a wooden stand, and out of it rise glowing storybook images of a giant lotus flower on waves, a swallow with a gourd vine, and a full moon over a pavilion",
    "jt_gut": "a Korean shamanic ritual site at night by the sea, solemn and beautiful: an altar table with white and coloured paper flowers, candles and fruit, long white cloth strips stretched into the dark like a bridge, small brass bells, soft blue spirit lights drifting upward",
    "jt_threeways": "three mountain paths meeting at one bright hilltop at sunrise: on the left path a Confucian academy pavilion with tiled roof, on the middle path a Korean stone pagoda temple, on the right path a misty peak with old pines and cranes, three ribbons of blue, gold and jade light joining in the sky",
}
FMT = ("Draw a wide background illustration for a skill cut-in of a Korean mobile RPG: {}.\n"
       "Absolutely no people, no faces, no silhouettes of people. Keep every important object inside the central horizontal band (the middle 45% of the height), because the top and bottom will be cropped. "
       "The far left and far right thirds are simple and calm, because characters will be placed there; the subject is in the centre. "
       "Style: richly painted full-colour Korean animation background, crisp ink outlines, vivid cel shading, dramatic light, landscape 3:2, full-bleed, no border. "
       "Historically Joseon-era Korean objects and roofs only, nothing Chinese or Japanese. No text, no letters, no characters of any script, no UI.")


def gen(rid: str) -> bool:
    cmd = ["codex", "exec", "--skip-git-repo-check", "-m", MODEL, "-"]
    for attempt in (1, 2):
        before, t0 = snapshot(), time.time()
        try:
            subprocess.run(cmd, input=HEAD + FMT.format(JOBS[rid]), text=True, encoding="utf-8", timeout=600,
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


def install(rid: str):
    im = Image.open(OUT / f"{rid}.png").convert("RGB")
    h = round(im.width * 720 / 1920)
    top = (im.height - h) // 2
    DST.mkdir(parents=True, exist_ok=True)
    im.crop((0, top, im.width, top + h)).resize((1536, 576), Image.LANCZOS).save(DST / f"{rid}.png", optimize=True)
    print("설치", rid, flush=True)


def main():
    ids = [a for a in sys.argv[1:] if not a.startswith("--")]
    if "--install" in sys.argv:
        for i in ids or [i for i in JOBS if (OUT / f"{i}.png").exists()]:
            install(i)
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
