#!/usr/bin/env python3
"""전투용 한복 초상 25장 + NPC 초상 7종 — ChatGPT(Codex) 시안 생성(설치 안 함, 사용자가 보고 고른 뒤 설치).

  python tools/art/battle_npc_gpt_gen.py --list
  python tools/art/battle_npc_gpt_gen.py --npc            없는 NPC 시안 전부
  python tools/art/battle_npc_gpt_gen.py --battle         없는 전투 초상 시안 전부(현재 그림을 참고로 옷만 한복으로)
  python tools/art/battle_npc_gpt_gen.py npc_seungji ...  골라서 다시
결과: assets/_drafts/battle_npc_gpt/{npc,battle}/<id>.png   (codex exec 는 동시에 하나만)
"""
import argparse
import shutil
import subprocess
import sys
import time
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "_drafts" / "battle_npc_gpt"
REFTMP = OUT / "_ref"
GEN = Path.home() / ".codex" / "generated_images"
MODEL = "gpt-6.2-sol"
HEAD = "Use your image generation tool to make exactly ONE image. Do not run shell commands, do not read, write, save or copy any file.\n"
STYLE = ("Style: clean line art, vivid cel shading, bright saturated palette, Korean mobile RPG character art. No text, no letters, no frame, no UI. "
         "Absolutely no kimono, obi, hakama, no Chinese hanfu with wide trailing sleeves, no Japanese or Chinese armour, no Japanese-style roofs.\n")

NPC = {
    "npc_seori": "A Joseon local government clerk (seori) of Suwon Hwaseong fortress: middle-aged man, black jeongjagwan-style tall cloth hat, plain blue-grey durumagi coat over white jeogori, "
                 "a brush pen tucked at the belt, holding a thick account ledger, careful and slightly nervous expression.",
    "npc_yongjusa_monk": "An elderly Joseon Buddhist monk of Yongjusa temple: shaved head, grey jangsam robe with a brown-red gasa sash over one shoulder, wooden prayer beads, "
                         "gentle wrinkled face, palms together in a half bow.",
    "npc_seungji": "A Joseon royal secretary (seungji) of the Seungjeongwon: dark-blue danryeong round-collar official robe with a belt, black samo winged official hat, "
                   "holding a sealed secret memorial letter with a red wax-like seal cord, solemn dignified face, grey short beard.",
    "npc_cheomseong_official": "A Joseon official in charge of the Cheomseongdae star observatory in Gyeongju: dark-blue official robe with a belt and a black official hat, "
                               "holding a rolled star chart and a small bronze armillary instrument, thoughtful face with a thin beard.",
    "npc_bulguk_monk": "A very old Joseon Buddhist monk of Bulguksa temple: shaved head, long white eyebrows, light grey robe with an ochre gasa, leaning on a wooden staff with a small bell, "
                       "serene smile, different look from a young monk.",
    "npc_hanyang_gakju": "A Hanyang innkeeper-broker (gakju) of the 19th century: middle-aged man, topknot with a manggeon headband, hemp jeogori with a dark sleeveless baeja vest, baji trousers, "
                         "holding a wooden abacus and a ledger, shrewd friendly smile.",
    "npc_jeju_elder": "An elderly man of Jeju island: weathered face, white beard, persimmon-dyed brown cotton galot clothes (jeogori and baji), a woven straw hat, "
                      "leaning on a stick, gentle kind smile, a hint of sea wind.",
    "npc_artisan": "A Joseon regional master craftsman (jangin) of a village workshop: middle-aged sturdy man, topknot with a plain manggeon headband, rolled-up sleeves of an undyed hemp jeogori "
                   "under a dark leather work apron, baji trousers tied at the ankles, holding a small hammer in one hand and a half-finished crafted piece (a bronze bowl or lacquer box) in the other, "
                   "soot-smudged cheek, proud confident smile.",
    "npc_guide": "Bokssun, a cheerful young Jeju girl guide about 13 years old, redrawn as the SAME character as the younger girl in the attached illustration "
                 "(same face, long dark braid over one shoulder with a red ribbon tied at the end, beige-tan jeogori with brown dongjeong collar and brown goreum bow, olive-green chima skirt). "
                 "Keep her style, line weight and colours matching the attached illustration. Pose: smiling brightly, one arm raised pointing ahead as a guide, other hand holding a small basket of tangerines.",
    "npc_manbok": "Manbok, the loyal young manservant (jongbok) of the royal secret inspector Bak Mun-su, about 20 years old: sturdy friendly young man, sangtu topknot with a plain manggeon headband, "
                  "undyed hemp jeogori with a dark sleeveless baeja vest, baji trousers tied at the ankles, a travel bundle and a small wooden abacus-and-ledger case on his back, "
                  "earnest eager smile, one hand raised in a respectful greeting. Same art style and line weight as the attached image of Bok-sun.",
    "npc_soli": "Soli, a lively young mountain girl attendant and apprentice of the Taoist trickster Jeon U-chi, about 14 years old: short bobbed-then-pinned hair in two small buns tied with green cloth, "
                "mint-green jeogori with a cream goreum bow and a plain indigo chima, a small gourd bottle and a bundle of yellow talisman papers at her belt, mischievous grin, one hand holding up a paper talisman. "
                "Clearly a DIFFERENT girl from Bok-sun (no braid). Same art style and line weight as the attached image of Bok-sun.",
}
# 참고 그림이 필요한 NPC (id -> 참고 파일)
NPC_REF = {"npc_guide": ROOT / "assets" / "illust" / "ill_opening_jocheon_mandeok.png",
           "npc_manbok": ROOT / "assets" / "portraits" / "npc_guide.png",
           "npc_soli": ROOT / "assets" / "portraits" / "npc_guide.png"}
NPC_FMT =" Output format: single character half-length bust, 4:5 portrait, plain flat white background for cutout, no shadow. "

FIX = (
    "The attached image is the CURRENT artwork of a battle pose. Redraw it as a new image keeping the same character (face, age, role), the same dynamic pose, camera angle, props and colour mood, "
    "but correct ALL clothing, armour and hair to historically authentic Joseon-era Korean hanbok. "
    "Women: short jeogori jacket with a white dongjeong collar strip and a goreum ribbon bow, high-waisted full chima skirt, hair in a low jjok bun with binyeo pin or a braid. "
    "Men: jeogori, baji trousers tied at the ankles, narrow-sleeved durumagi/dopo overcoat, sangtu topknot with manggeon headband, or a gat hat for scholars; "
    "soldiers wear Joseon military dress (jeonnip hat, gapot / dongdal-i jacket, jeonbok vest), not Chinese or Japanese armour. "
    "If the clothing is already correct Joseon hanbok, keep it and only clean up anything un-Korean. "
    "Output format: single full-body character, tall 2:3 vertical, plain flat white background for cutout, no ground shadow. "
)


def snapshot():
    return set(GEN.glob("*/*.png")) if GEN.exists() else set()


def ref_png(path: Path, rid: str):
    REFTMP.mkdir(parents=True, exist_ok=True)
    out = REFTMP / f"{rid}.png"
    im = Image.open(path).convert("RGBA")
    bg = Image.new("RGB", im.size, (255, 255, 255))
    bg.paste(im, mask=im.getchannel("A"))
    bg.thumbnail((1024, 1024))
    bg.save(out)
    return out


def run(kind: str, rid: str) -> bool:
    out = OUT / kind / f"{rid}.png"
    cmd = ["codex", "exec", "--skip-git-repo-check", "-m", MODEL]
    if kind == "npc":
        if rid in NPC_REF:
            cmd += ["-i", str(ref_png(NPC_REF[rid], rid))]
        fmt = NPC_FMT
        if rid in ("npc_guide", "npc_manbok", "npc_soli"):  # 복순과 같은 전신 초상
            fmt = " Output format: single full-body character, tall 2:3 vertical, plain flat white background for cutout, no ground shadow. "
        prompt = HEAD + "Draw: " + NPC[rid] + fmt + STYLE
    else:
        src = ROOT / "assets" / "portraits" / "battle" / f"{rid}.png"
        cmd += ["-i", str(ref_png(src, rid))]
        prompt = HEAD + FIX + STYLE
    cmd += ["-"]
    for attempt in (1, 2):
        before = snapshot()
        t0 = time.time()
        subprocess.run(cmd, input=prompt, text=True, encoding="utf-8", timeout=600,
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, shell=(sys.platform == "win32"))
        new = sorted(snapshot() - before, key=lambda p: p.stat().st_mtime)
        if new:
            out.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy(new[-1], out)
            print(f"ok {kind}/{rid} {time.time() - t0:.0f}s", flush=True)
            return True
        print(f"x {kind}/{rid} 시도{attempt} 실패 {time.time() - t0:.0f}s", flush=True)
    return False


def battle_ids():
    return sorted(p.stem for p in (ROOT / "assets" / "portraits" / "battle").glob("*.png"))


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("ids", nargs="*")
    ap.add_argument("--npc", action="store_true")
    ap.add_argument("--battle", action="store_true")
    ap.add_argument("--list", action="store_true")
    a = ap.parse_args()
    todo = []
    if a.ids:
        todo = [("npc" if i in NPC else "battle", i) for i in a.ids]
    else:
        if a.npc:
            todo += [("npc", i) for i in NPC if not (OUT / "npc" / f"{i}.png").exists()]
        if a.battle:
            todo += [("battle", i) for i in battle_ids() if not (OUT / "battle" / f"{i}.png").exists()]
    if a.list or not todo:
        print("npc", len(NPC), "완료", sum((OUT / "npc" / f"{i}.png").exists() for i in NPC))
        print("battle", len(battle_ids()), "완료", sum((OUT / "battle" / f"{i}.png").exists() for i in battle_ids()))
        return
    fails = 0
    for kind, rid in todo:
        if run(kind, rid):
            fails = 0
        else:
            fails += 1
            if fails >= 2:
                print("연속 실패 2회 — 한도 소진으로 보고 중단", flush=True)
                break
    print("끝", flush=True)


if __name__ == "__main__":
    main()
