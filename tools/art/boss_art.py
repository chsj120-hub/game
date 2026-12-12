#!/usr/bin/env python3
"""새 결전 보스 4명의 컷인(16:9)·큰 초상(마젠타 배경)을 Codex 이미지 도구로 만든다.
  python tools/art/boss_art.py <출력폴더> [보스id ...]
가공(마젠타 투명화·크기)은 tools/art/boss_cut.py."""
import shutil, subprocess, sys, time
from pathlib import Path

GEN = Path.home() / ".codex" / "generated_images"
STYLE = ("Polished high-detail fantasy anime illustration, dramatic lighting, rich saturated colors, clean ink-like outlines, Korean Joseon-era mythology feel, "
         "same style as a premium mobile RPG boss art. No text, no letters, no watermark, no border.")
B = {
    "en_samhan_imperial_dragon": "a colossal majestic golden Korean imperial dragon (Hwangryong) with radiant gold scales, white-gold mane, wise glowing eyes, holding a luminous pearl, divine sacred light, clouds, heaven-earth-people energy swirling",
    "en_boss_ganghwa_haerin": "Haerin, a fierce Joseon-era sea-pirate admiral woman captain in dark navy naval armor and a wide coat, holding a heavy naval cannon-spear, stern commanding look, rough West Sea waves, fog, wooden warship behind her",
    "en_boss_baekdu_cheongryong": "a sleek azure-green Korean Cheongryong dragon (blue dragon) coiling through wind and clouds above Mount Baekdu, jade-blue scales, silver whiskers, gale winds and swirling mist, pale blue glowing pearl",
    "en_boss_jeju_seolmundae": "Seolmundae, the giant mythic goddess-colossus of Jeju Island, towering stone-and-earth giant woman with flowing dark hair and a hanbok of sea-mist, standing among oreum volcanic hills and ocean waves, gentle yet overwhelming, wind and sea spray",
}


def snapshot():
    return set(GEN.glob("*/*.png")) if GEN.exists() else set()


def gen(prompt, dst):
    before = snapshot()
    subprocess.run(["codex", "exec", "--skip-git-repo-check", "-"], input="Use your image generation tool to create exactly ONE image (do not write files, just generate it).\n" + prompt,
                   text=True, encoding="utf-8", timeout=420, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, shell=(sys.platform == "win32"))
    new = sorted(snapshot() - before, key=lambda p: p.stat().st_mtime)
    if not new:
        return False
    shutil.copy(new[-1], dst)
    return True


if __name__ == "__main__":
    out = Path(sys.argv[1]); out.mkdir(parents=True, exist_ok=True)
    ids = sys.argv[2:] or list(B)
    for i in ids:
        for kind, p in (("cutin", f"Wide 16:9 landscape boss cut-in scene: {B[i]}. The boss fills the right two-thirds, facing the viewer, atmospheric full background. {STYLE}"),
                        ("art", f"Single full-body character/creature illustration of: {B[i]}. Vertical composition, whole body visible, centered, on a flat pure magenta #FF00FF background (never use magenta in the subject), no ground shadow. {STYLE}")):
            t0 = time.time(); ok = gen(p, out / f"{i}_{kind}.png")
            print(i, kind, "ok" if ok else "FAIL", f"{time.time() - t0:.0f}s", flush=True)
