#!/usr/bin/env python3
"""새 아이템 아이콘 묶음(3열×2행 시트)을 Codex(ChatGPT 이미지 도구)로 만든다.

  python tools/art/icon_batches.py <출력폴더> [묶음번호 ...]     # 예: 1 2 3

Codex exec 는 파일을 못 쓰므로 ~/.codex/generated_images 에 새로 생긴 PNG 를 <출력폴더>/sheet_<번호>.png 로 가져온다.
잘라서 게임 폴더에 넣는 건 tools/art/icon_cut.py. 프롬프트 원본: docs/챗지피티_새아이템_아이콘_요청.md
"""
import shutil
import subprocess
import sys
import time
from pathlib import Path

GEN = Path.home() / ".codex" / "generated_images"
HEAD = ("Use your image generation tool to create exactly ONE image (do not write files, just generate it).\n"
        "A game item-icon sheet, 3 columns x 2 rows, six separate small Joseon-era Korean traditional items, one centered per cell with generous empty margin between cells.\n"
        "Style: cute chunky pixel-art-like icons, thick dark-brown outline, warm saturated colors, slightly top-down view, no text, no numbers, no border, no drop shadow. "
        "Background must be flat pure magenta #FF00FF everywhere (never use magenta inside the items).\nItems, left-to-right then top-to-bottom:\n")
B = {
    1: ["a small hemp sack overflowing with yellow soybeans plus a few loose beans", "a small wooden grain measure full of white rice", "two orange persimmons with a leaf",
        "a bundle of golden rice-plant ears tied with a straw string", "two dried silver sweetfish skewered on a stick", "a rolled bolt of light-brown hemp cloth"],
    2: ["a bundle of dried dark-green seaweed", "white bulb wild leeks with thin green stalks", "three brown chestnuts with a piece of chestnut burr",
        "a clump of thin light-green sea lettuce seaweed", "a few spiral dark-brown freshwater snails", "one slender silver freshwater fish (sweetfish)"],
    3: ["a plump pine mushroom (songi) with a faint golden sparkle", "one pinkish-red Jeju tilefish (okdom)", "a lump of snow-white pheasant meat with one white feather",
        "a small royal rice sack tied with a red cord and gold dots", "a lump of dark grey-brown sticky clay", "a bluish stone chip with fine wave patterns"],
    4: ["a lump of venison meat topped with blue medicinal herbs", "an old bronze lump with blue-green patina", "a faintly blue-glowing iron ore raw stone",
        "lavender small flowers and leaves on a fragrant herb stem", "a bunch of cool light-green mint leaves", "a thick white balloon-flower root with one purple flower"],
    5: ["a long thick pale-yellow astragalus root", "a mystical herb plant with a faint sky-blue glow", "a heavy hwando (curved sword) with a black iron scabbard",
        "a silver-white trident with three prongs", "a bow with red lacquered limbs and taut string", "a straight clear bluish-glowing great sword"],
    6: ["a flail (pyeongon): iron chain with a heavy iron club on the end", "a brass bowl of bibimbap topped with wild greens and leeks", "a porcelain bowl of pale-yellow chestnut porridge",
        "yellow millet rice topped with green sea lettuce", "an earthenware pot of doenjang soup with freshwater snails", "a plate with one golden-grilled sweetfish"],
    7: ["an earthenware pot of milky nurungji (scorched rice) soup"],
    8: ["a small brown glass/ceramic bottle of sesame oil with a few sesame seeds", "a small earthenware bottle of pale olive perilla oil", "a small jar with a white lid of makgeolli vinegar, pale yellow",
        "a rope-tied bundle of firewood logs", "a coil of rice-straw rope", "a rolled translucent yellow-brown oiled paper"],
    10: ["a small bamboo-framed oil-paper lantern (deungrong) glowing warm yellow", "a pair of finely woven hemp straw sandals (mitori)", "a closed Korean oil-paper umbrella (jiusan) with bamboo ribs, golden-brown",
         "a few round sesame-and-honey dasik tea confections with flower patterns on a small plate", "a bundle of dark charcoal sticks tied with straw rope", "a small campfire of stacked firewood with a gentle flame"],
    9: ["three eggs in a straw nest", "a white square block of tofu on a cutting board", "two white garlic bulbs with stems",
        "a small onggi (earthenware) crock showing red kimchi", "a small open crock of red-brown salted fermented seafood (jeotgal)"],
}


def snapshot():
    return {p for p in GEN.glob("*/*.png")} if GEN.exists() else set()


def make(n, out):
    items = B[n]
    prompt = HEAD + "\n".join(f"{i + 1}. {t}" for i, t in enumerate(items)) + "\n"
    before = snapshot()
    t0 = time.time()
    subprocess.run(["codex", "exec", "--skip-git-repo-check", "-"], input=prompt, text=True, encoding="utf-8", timeout=420,
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, shell=(sys.platform == "win32"))
    new = sorted(snapshot() - before, key=lambda p: p.stat().st_mtime)
    if not new:
        print(f"묶음 {n}: 실패(새 그림 없음) {time.time() - t0:.0f}s")
        return False
    shutil.copy(new[-1], out / f"sheet_{n}.png")
    print(f"묶음 {n}: 완료 {time.time() - t0:.0f}s -> sheet_{n}.png")
    return True


if __name__ == "__main__":
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    for n in [int(a) for a in sys.argv[2:]] or sorted(B):
        make(n, out)
