#!/usr/bin/env python3
"""보스전 전용 전투 배경(도트 화풍, 1920x720)을 Codex(ChatGPT 이미지 도구)로 만든다. 참고 그림: assets/battle/bg_map_16.png
  python tools/art/boss_bg.py <출력폴더> [id ...]       # 만들기
  python tools/art/boss_bg.py <출력폴더> --cut          # 출력폴더의 원본 → assets/battle/boss/<id>.png (8:3 가운데 자르고 1920x720)
BattleView._pick_background 가 결전 id(WAVE_xxx) → 보스 enemy id 순으로 찾는다."""
import shutil, subprocess, sys, time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
GEN = Path.home() / ".codex" / "generated_images"
REF = ROOT / "assets" / "battle" / "bg_map_16.png"
BG = {
    "WAVE_001": "Joryeong mountain-pass fortress gate (Mungyeong Saejae) in autumn: a stone-and-wood gate tower across a narrow forest pass, red and gold maples, bandit banners",
    "WAVE_002": "East Sea beach near Samcheok at dawn: a large wrecked old wooden Joseon ship half buried in the sand, broken mast, foaming waves, pink sunrise sky",
    "WAVE_003": "Mount Myohyangsan Dangun cave: a dark rocky cave mouth with a cult shrine, red paper lanterns and torches, crooked pines, cold mist, evening",
    "WAVE_004": "Jirisan Cheonwangbong summit at dusk: twisted ancient pines, a mossy mountain-spirit shrine with stone altar, thick purple mist and a faint sinister violet glow",
    "WAVE_005": "Ruins of the old Goryeo capital Gaeseong (Manwoldae): broken palace stone steps and pillars, rusted iron scraps scattered, overcast grey-gold sky, dry grass",
    "WAVE_006": "Yeongnamnu pavilion in Miryang at night: the large wooden pavilion above a river cliff, ghostly pale-blue hanging lanterns and floating blue wisps, full moon",
    "WAVE_007": "Baekdu mountain Heaven Lake (Cheonji) crater: a deep blue crater lake ringed by snowy dark volcanic cliffs, steam vents, heavy black storm clouds with lightning",
    "WAVE_008": "Gyeryongsan Sindoan heaven-peak ruins: an unfinished abandoned capital site, a crumbling ritual altar and broken stone pillars, dark crimson sky, cult red banners",
    "WAVE_009": "Ganghwa strait coast: a stone fortress wall on the shore, two dark-sailed pirate warships offshore, mudflat, drifting sea fog, grey-blue dawn",
    "WAVE_010": "Ulleungdo rocky coast: steep black sea cliffs, huge storm waves crashing, dark teal sea and churning sky, a tall sea stack",
    "WAVE_011": "Gaema plateau highland: wide cold grassland with scattered pines, strong wind, huge rolling clouds, pale blue sky and a distant white ridge",
    "WAVE_012": "Halla mountain Baengnokdam: a crater lake summit with green oreum hills below, black basalt Jeju stone walls, the ocean on the horizon, yellow rapeseed flowers",
    "en_samhan_imperial_dragon": "A sacred golden altar platform above a sea of clouds at sunrise: divine rays of light, distant Korean mountain ridges below, floating cloud-pattern ornaments, gold and white tones",
}
NOTE = ("Pixel-art game battle background, same pixel style, palette feel and thick outlines as the attached reference image. Ultra-wide panoramic 8:3 composition. "
        "The bottom 20% is a flat sandy dirt path strip, completely empty (characters will stand on it); keep the middle of the picture uncluttered. "
        "No characters, no creatures, no text, no UI, no border.")


def snap():
    return set(GEN.glob("*/*.png")) if GEN.exists() else set()


def make(key, out):
    prompt = f"Use your image generation tool to create exactly ONE image (do not write files, just generate it).\nScene: {BG[key]}.\n{NOTE}\n"
    before = snap()
    t0 = time.time()
    subprocess.run(["codex", "exec", "--skip-git-repo-check", "-i", str(REF), "-"], input=prompt, text=True, encoding="utf-8", timeout=480,
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, shell=(sys.platform == "win32"))
    new = sorted(snap() - before, key=lambda p: p.stat().st_mtime)
    if new:
        shutil.copy(new[-1], out / f"{key}.png")
    print(key, "ok" if new else "FAIL", f"{time.time() - t0:.0f}s", flush=True)


def cut(src):
    from PIL import Image
    dst = ROOT / "assets" / "battle" / "boss"
    dst.mkdir(parents=True, exist_ok=True)
    for key in BG:
        p = src / f"{key}.png"
        if not p.exists():
            continue
        im = Image.open(p).convert("RGB")
        w, h = im.size
        th = round(w * 3 / 8)
        if th <= h:
            top = max(0, min(h - th, int((h - th) * 0.55)))
            im = im.crop((0, top, w, top + th))
        else:
            tw = round(h * 8 / 3)
            im = im.crop(((w - tw) // 2, 0, (w - tw) // 2 + tw, h))
        im.resize((1920, 720), Image.LANCZOS).save(dst / f"{key}.png")
        print("cut", key, (w, h))


if __name__ == "__main__":
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=True)
    if "--cut" in sys.argv:
        cut(out)
    else:
        for k in (sys.argv[2:] or list(BG)):
            make(k, out)
