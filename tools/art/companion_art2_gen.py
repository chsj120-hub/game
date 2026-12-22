#!/usr/bin/env python3
"""동료 도트 서 있는 그림(idle)·전투 컷인 그림을 Codex(ChatGPT)로 만든다. 승인된 전신 초상을 기준으로 삼는다.

  python tools/art/companion_art2_gen.py cp_yisunsin cp_nadaeyong [--kinds idle battle]
결과: assets/_drafts/companion_new/<id>_<kind>.png (자홍 배경 원본)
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
BASE = ("Use your image generation tool to create exactly ONE image (do not write files, just generate it).\n"
        "Flat pure magenta #FF00FF background everywhere, no ground, no text, no frame; never use magenta inside the character. "
        "Authentic Joseon costume as in the reference, no Japanese or modern elements.\n")

PROMPT = {
    "idle": BASE + "Reference image 1 is the character (keep face, beard, hat, clothes, colors and props). Reference image 2 shows the exact sprite STYLE to match "
                   "(cute chibi chunky pixel art, thick dark outline, about 2-heads-tall, standing idle, three-quarter view). "
                   "Draw the character from reference 1 as that kind of small standing idle game sprite, centered, full body, with his signature prop.",
    "battle": BASE + "Reference image 1 is the character (keep face, beard, hat, clothes, colors and props). Reference image 2 shows the LAYOUT and STYLE of a battle cut-in illustration: "
                     "a dynamic full-body action pose with a pale translucent blue-white wave and warship silhouette behind. "
                     "Draw the character from reference 1 in a dynamic battle cut-in pose, tall vertical composition about 5:7, cel-shaded semi-realistic game art, "
                     "with a pale icy-blue-white stylized wave and ship silhouette behind him (solid pale colors, no magenta).\n",
}
EXTRA = {
    ("cp_yisunsin", "battle"): "Pose: leaning forward and pointing out toward the sea with one arm extended, the tide chart scroll in the other hand; a pale panokseon warship silhouette behind.",
    ("cp_nadaeyong", "battle"): "Pose: swinging the wooden mallet in a powerful downward strike, the blueprint scroll tucked at his belt, sparks flying; a pale geobukseon (turtle ship with a spiked roof and dragon head) silhouette behind.",
}
REF_STYLE = {"idle": ROOT / "assets" / "characters" / "cp_c15" / "idle.png", "battle": ROOT / "assets" / "_drafts" / "backup" / "battle_cp_yisunsin.png"}


def snap():
    return {p for p in GEN.glob("*/*.png")} if GEN.exists() else set()


def make(cid, kind):
    portrait = ROOT / "assets" / "_drafts" / "companion_new" / f"{cid}_portrait_1.png"
    refs = [portrait, REF_STYLE[kind]]
    prompt = PROMPT[kind] + EXTRA.get((cid, kind), "") + "\n"
    before = snap()
    t0 = time.time()
    cmd = ["codex", "exec", "--skip-git-repo-check", "-m", "gpt-6.2-sol"]
    for r in refs:
        cmd += ["-i", str(r)]
    cmd += ["-"]
    subprocess.run(cmd, input=prompt, text=True, encoding="utf-8", timeout=600, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, shell=(sys.platform == "win32"))
    new = sorted(snap() - before, key=lambda p: p.stat().st_mtime)
    if not new:
        print(f"{cid} {kind}: fail {time.time() - t0:.0f}s", flush=True)
        return
    shutil.copy(new[-1], OUT / f"{cid}_{kind}.png")
    print(f"{cid} {kind}: ok {time.time() - t0:.0f}s", flush=True)


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("ids", nargs="+")
    ap.add_argument("--kinds", nargs="+", default=["idle", "battle"])
    a = ap.parse_args()
    for cid in a.ids:
        for k in a.kinds:
            make(cid, k)
