#!/usr/bin/env python3
"""동료 전신 초상을 Codex(ChatGPT 이미지 도구)로 만든다 → assets/_drafts/companion_new/<id>_portrait_<n>.png (자홍 배경 원본)

  python tools/art/companion_portrait_gen.py cp_yisunsin cp_nadaeyong [--n 2]

Codex exec 는 파일을 못 쓰므로 ~/.codex/generated_images 에 새로 생긴 PNG 를 가져온다.
스타일 참고: assets/portraits/cp_c15.png (권율). 투명 처리·게임 폴더 반영은 companion_portrait_install.py.
"""
import argparse
import shutil
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
GEN = Path.home() / ".codex" / "generated_images"
OUT = ROOT / "assets" / "_drafts" / "companion_new"
REF = ROOT / "assets" / "portraits" / "cp_c15.png"

HEAD = (
    "Use your image generation tool to create exactly ONE image (do not write files, just generate it).\n"
    "The attached reference image only shows the ART STYLE and the full-body framing to match (painted semi-realistic game character, clean line art, cel shading, rich fabric detail). Do NOT copy its person, pose or clothes.\n"
    "Create a full-body standing character portrait for a Korean historical mobile game, Joseon era, tall vertical composition (about 2:5), the whole figure from hat to boots fully visible and centered with a little margin, three-quarter view.\n"
    "Authentic Joseon military costume only (cheollik robe, jeollip felt hat, sangtu topknot); no Japanese armor or kimono, no Chinese Qing or Ming costume, no modern items. "
    "Flat pure magenta #FF00FF background everywhere, no ground, no cast shadow, no text, no frame; never use magenta inside the character.\n"
)

CHARS = {
    "cp_yisunsin": (
        "Eo Yeong-dam (1532-1594), an elderly Joseon naval pilot and county magistrate of Gwangyang, in his sixties: weathered tanned face with deep wrinkles, white-gray beard and short mustache, calm sharp eyes, slightly stooped but sturdy. "
        "He wears a faded teal-green military cheollik robe with narrow sleeves and a pleated skirt, a dark leather belt, a black jeollip felt hat with a round brim, cloth leg wraps and leather-and-straw boots. "
        "In one hand he holds a rolled tide chart scroll, the other hand points out toward the sea; a small round wooden compass hangs from his belt."
    ),
    "cp_nadaeyong": (
        "Na Dae-yong (1556-1612), a Joseon naval officer and shipwright in his thirties: sturdy build, short dark mustache and small goatee, determined eyes, sleeves rolled to the elbows. "
        "He wears an ochre-brown cheollik military coat with rolled-up sleeves, a studded leather light armor vest over it, a dark green sash, a black jeollip felt hat tied with a chin cord, leather forearm guards and boots. "
        "He carries a wooden mallet in one hand and a rolled ship blueprint scroll tucked under the other arm; a small adze hangs at his belt."
    ),
}


def snapshot():
    return {p for p in GEN.glob("*/*.png")} if GEN.exists() else set()


def make(cid, n):
    prompt = HEAD + "Character: " + CHARS[cid] + "\n"
    before = snapshot()
    t0 = time.time()
    subprocess.run(["codex", "exec", "--skip-git-repo-check", "-m", "gpt-6.2-sol", "-i", str(REF), "-"], input=prompt, text=True,
                   encoding="utf-8", timeout=600, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, shell=(sys.platform == "win32"))
    new = sorted(snapshot() - before, key=lambda p: p.stat().st_mtime)
    if not new:
        print(f"{cid} #{n}: 실패(새 그림 없음) {time.time() - t0:.0f}s", flush=True)
        return False
    OUT.mkdir(parents=True, exist_ok=True)
    shutil.copy(new[-1], OUT / f"{cid}_portrait_{n}.png")
    print(f"{cid} #{n}: 완료 {time.time() - t0:.0f}s", flush=True)
    return True


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("ids", nargs="+")
    ap.add_argument("--n", type=int, default=2)
    a = ap.parse_args()
    for cid in a.ids:
        for i in range(1, a.n + 1):
            make(cid, i)
