#!/usr/bin/env python3
"""주인공 셀 채색 3장 · 2D 도트(sprite-gen) 3명 · 구글 플로우 2개월 차 기준 그림 13장.

  python tools/art/hero_flow_gen.py [heroes] [sprites] [flow]     (없으면 셋 다, 있는 파일은 건너뜀)

생성은 Codex(ChatGPT 구독) 로그인으로만 한다. 결과는 assets/_drafts/ · assets/concept/ 에만 두고
게임 파일은 덮어쓰지 않는다. map_gen.py 가 도는 동안은 결과가 섞이지 않게 기다린다.
"""
import json
import re
import shutil
import subprocess
import sys
import time
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
GEN = Path.home() / ".codex" / "generated_images"
HEROES_OUT = ROOT / "assets/_drafts/hero_v2"
SPR_OUT = ROOT / "assets/_drafts/sprites_v2"
FLOW_OUT = ROOT / "assets/concept/flow_m2"
P1 = ROOT / "assets/concept/p1_candidates"
SPRITE_GEN = Path(r"C:\AI\sprite-gen\.venv\Scripts\sprite-gen.exe")

HEAD = ("Use your image generation tool to make exactly one image. Do not run shell commands. "
        "Do not read, save or copy any file.\n\n")
HANBOK = ("Authentic Joseon-era Korean hanbok: crossed jeogori collar closing toward the wearer's right, "
          "tied goreum ribbon. No Japanese kimono or Chinese hanfu features.")

HEROES = {  # id: (p1 그림, 설명)
    "merchant": ("p1_hero_mandeok.png", "female merchant Kim Man-deok: black hair parted in the middle and tied in a low bun at the nape with a green hairpin (no braid), mint-green jeogori with white collar, dark red goreum ribbon, long navy chima (no apron), holding a wooden abacus and a rolled ledger"),
    "eosa": ("p1_hero_eosa.png", "royal secret inspector: black gat, pale blue scholar robe, navy belt cord, round bronze horse badge, holding a rolled document"),
    "dosa": ("p1_hero_dosa.png", "young playful Taoist: topknot with black headband, beige jeogori, dark vest, red-orange sash, straw hat on the back, gourd bottle, folding fan"),
}

SPRITE_STATES = {
    "idle": {"frames": 4, "fps": 4, "loop": True, "action": "standing still, facing right, subtle breathing"},
    "walk": {"frames": 4, "fps": 10, "loop": True, "action": "side-view walk cycle facing right: right foot forward, feet passing, left foot forward, feet passing"},
    "attack": {"frames": 4, "fps": 8, "loop": False, "action": "facing right: wind up, swing, strike forward with the held item, recover. No detached effects"},
}

FLOW_NAMES = ["end_mandeok_a", "end_mandeok_b", "end_eosa_a", "end_eosa_b", "end_dosa_a", "end_dosa_b",
              "epi_letter", "epi_seeds", "leg_seokguram", "leg_incense", "leg_mireuksa", "leg_hwaseong", "leg_baekdu"]
FLOW_HERO = {"end_mandeok_a": "p1_hero_mandeok.png", "end_mandeok_b": "p1_hero_mandeok.png",
             "end_eosa_b": "p1_hero_eosa.png", "end_dosa_b": "p1_hero_dosa.png"}


def codex_image(prompt: str, refs: list, out: Path) -> bool:
    codex = shutil.which("codex")
    cmd = [codex, "exec", "--skip-git-repo-check"]
    for r in refs:
        cmd += ["-i", str(r)]
    cmd += ["-o", str(out.with_suffix(".txt")), "-"]
    start = time.time()
    r = subprocess.run(cmd, input=HEAD + prompt, cwd=out.parent, text=True, encoding="utf-8",
                       errors="replace", capture_output=True, timeout=900)
    m = re.search(r"session id:\s*([0-9a-f-]{36})", (r.stderr or "") + (r.stdout or ""))
    pool = (GEN / m.group(1)).glob("*.png") if m else GEN.rglob("*.png")
    new = [p for p in pool if p.stat().st_mtime > start]
    if not new:
        out.with_suffix(".error.txt").write_text((r.stdout or "") + "\n" + (r.stderr or "")[-4000:], encoding="utf-8")
        return False
    shutil.copy(max(new, key=lambda p: p.stat().st_mtime), out)
    return True


def step(label: str, out: Path, prompt: str, refs: list) -> bool:
    if out.exists():
        print(f"SKIP {label}", flush=True)
        return True
    out.parent.mkdir(parents=True, exist_ok=True)
    t = time.time()
    try:
        ok = codex_image(prompt, refs, out)
    except Exception as e:
        print(e, flush=True)
        ok = False
    print(f"{'OK  ' if ok else 'FAIL'} {label} {time.time() - t:.0f}s", flush=True)
    return ok


def heroes():
    style = ROOT / "assets/portraits/hero_cls_eosa.png"
    for hid, (p1, desc) in HEROES.items():
        step(f"hero {hid}", HEROES_OUT / f"hero_cls_{hid}.png",
             f"IMAGE 1 is a character design: keep this person's face, hair, headwear, clothes, colours and held items ({desc}).\n"
             "IMAGE 2 is only the ART STYLE to follow: clean cel-shaded mobile game character art, crisp dark outlines, saturated flat colours with simple shading. "
             "Do not use watercolour. Do not copy the person or clothes of image 2.\n"
             f"Draw the person of image 1 full body, head to feet, standing, front three-quarter view, tall portrait frame, fully transparent background. {HANBOK}",
             [P1 / p1, style])


def sprite_base(hid: str) -> Path:
    base = SPR_OUT / hid / "base.png"
    idle = ROOT / "assets/characters/hero_cls_merchant/idle.png"
    ref = SPR_OUT / "style_ref.png"
    ref.parent.mkdir(parents=True, exist_ok=True)
    Image.open(idle).resize((1024, 1024), Image.NEAREST).save(ref)
    p1, desc = HEROES[hid]
    step(f"sprite base {hid}", base,
         "IMAGE 1 is the sprite STYLE: cute chibi pixel art game sprite, big head, dark outline, side view facing right.\n"
         f"IMAGE 2 is the CHARACTER: {desc}. Take hair and clothes only from image 2, never from image 1.\n"
         "Draw one sprite of the character of image 2 in exactly the pixel style, proportions and pose of image 1, "
         "full body, centred, fully transparent background, nothing else.",
         [ref, HEROES_OUT / f"hero_cls_{hid}.png"])
    return base


def sprites():
    for hid, (_, desc) in HEROES.items():
        final = SPR_OUT / hid / "walk.png"
        if final.exists():
            print(f"SKIP sprite {hid}", flush=True)
            continue
        base = sprite_base(hid)
        if not base.exists():
            continue
        run = SPR_OUT / hid / "run"
        req = SPR_OUT / hid / "request.json"
        req.write_text(json.dumps({"states": SPRITE_STATES}, indent=1), encoding="utf-8")
        cmds = [
            ["prepare", "--out-dir", run, "--character-id", f"hero_{hid}", "--base-image", base, "--request-json", req.read_text(encoding="utf-8"),
             "--description", f"cute chibi pixel art, {desc}", "--cell-size", "128", "--fit-resample", "kcentroid", "--fit-align-y", "bottom", "--force"],
            ["gen-set", "--run-dir", run, "--provider", "codex", "--concurrency", "1"],
            ["extract", "--run-dir", run],
            ["compose-atlas", "--run-dir", run],
        ]
        for c in cmds:
            t = time.time()
            r = subprocess.run([str(SPRITE_GEN)] + [str(x) for x in c], text=True, encoding="utf-8", errors="replace", capture_output=True, timeout=1800)
            print(f"{'OK  ' if r.returncode == 0 else 'FAIL'} sprite {hid} {c[0]} {time.time() - t:.0f}s", flush=True)
            if r.returncode != 0:
                (SPR_OUT / hid / f"{c[0]}.error.txt").write_text((r.stdout or "") + "\n" + (r.stderr or ""), encoding="utf-8")
                print(((r.stderr or r.stdout) or "")[-800:], flush=True)
                break
        else:
            to_game_format(hid, run)


def to_game_format(hid: str, run: Path):
    """게임 규격: idle·attack = 128×128 한 장, walk = 128×128 프레임 가로 4칸"""
    def frames(state):
        fs = [p for p in (run / "frames" / state).glob("frame-*.png") if ".plain" not in p.name]
        return [Image.open(p).convert("RGBA") for p in sorted(fs, key=lambda p: int(re.findall(r"\d+", p.stem)[-1]))]
    idle, walk, atk = frames("idle"), frames("walk"), frames("attack")
    if not (idle and walk and atk):
        print(f"FAIL sprite {hid}: 프레임 없음", flush=True)
        return
    strip = Image.new("RGBA", (128 * len(walk), 128))
    for i, f in enumerate(walk):
        strip.paste(f.resize((128, 128), Image.NEAREST), (i * 128, 0))
    idle[0].resize((128, 128), Image.NEAREST).save(SPR_OUT / hid / "idle.png")
    atk[min(2, len(atk) - 1)].resize((128, 128), Image.NEAREST).save(SPR_OUT / hid / "attack.png")
    strip.save(SPR_OUT / hid / "walk.png")
    print(f"OK   sprite {hid} -> idle/walk/attack", flush=True)


def flow():
    guide = (ROOT / "docs/google_flow_제작_가이드.md").read_text(encoding="utf-8")
    sec = guide[guide.index("## 4. "):guide.index("## 5. ")]
    prompts = [p for p in re.findall(r"`([^`]+)`", sec) if len(p) > 80]
    if len(prompts) != len(FLOW_NAMES):
        sys.exit(f"가이드 4장 프롬프트 {len(prompts)}개 — {len(FLOW_NAMES)}개여야 합니다")
    style = P1 / "p1_ref_intro_baekdu_landscape.png"
    for name, text in zip(FLOW_NAMES, prompts):
        if name == "end_dosa_b":  # 가이드 문구의 '갓'은 기준 그림(상투+머리띠)과 달라 바꿈
            text = text.replace("adjusting his tilted gat hat", "touching the black headband under his topknot (no gat hat, straw hat hanging on his back)")
        hero = FLOW_HERO.get(name)
        refs = [P1 / hero, style] if hero else [style]
        lead = ("IMAGE 1 is the main character: keep the same face, hair and clothes. IMAGE 2 is the art style.\n" if hero
                else "The attached image is only the art style to follow.\n")
        raw = FLOW_OUT / "raw" / f"{name}.png"
        if step(f"flow {name}", raw, lead + "Paint one still keyframe for a video, wide landscape frame, keep important content away from the top and bottom edges, "
                f"full-bleed with no border and no text.\nScene: {text}. {HANBOK}", refs):
            im = Image.open(raw).convert("RGB")
            h = int(im.width * 9 / 16)
            top = max(0, (im.height - h) // 2)
            im.crop((0, top, im.width, top + h)).save(FLOW_OUT / f"{name}.png")


def expressions():
    """만덕 표정 5장: 지금 표정 그림의 자세·표정은 두고 옷·머리만 새 일러스트에 맞춤"""
    design = HEROES_OUT / "hero_cls_merchant.png"
    for expr in ["angry", "joy", "resolve", "sad", "surprise"]:
        old = ROOT / f"assets/portraits/expr/hero_mandeok_{expr}.png"
        step(f"expr {expr}", HEROES_OUT / "expr" / f"hero_mandeok_{expr}.png",
             "IMAGE 1 is the character design. IMAGE 2 is the picture to redraw.\n"
             "Redraw image 2 with exactly the same pose, hand gestures, facial expression, framing (cut off at the same height) and cel-shaded art style, "
             f"but give the character the face, hairstyle and outfit of image 1: {HEROES['merchant'][1]}. "
             "No braid, no grey apron. Fully transparent background. " + HANBOK,
             [design, old])


def extra():
    """화면 왼쪽 아래 도트 반신(hud)과 전투 컷인(battle)"""
    design = HEROES_OUT / "hero_cls_merchant.png"
    for key, old, how in [
        ("hud", ROOT / "assets/portraits/hud/hero_mandeok.png", "the same detailed pixel-art bust style, same pose, framing and cut-off height"),
        ("battle", ROOT / "assets/portraits/battle/hero_cls_merchant.png", "the same dynamic battle pose, flying brass coins, golden swirl effects, framing and cel-shaded art style, but the character is a woman wearing a long chima, with no backpack and no brimmed hat"),
    ]:
        step(f"extra {key}", HEROES_OUT / "extra" / f"{key}.png",
             "IMAGE 1 is the character design. IMAGE 2 is the picture to redraw. "
             f"Redraw image 2 keeping {how}. Give the character the face, hairstyle and outfit of image 1: {HEROES['merchant'][1]}. "
             "No braid. Fully transparent background. " + HANBOK,
             [design, old])


def battle():
    """어사·도사 전투 컷인: 지금 자세·효과는 두고 사람은 새 일러스트로"""
    for hid, how in [("eosa", "the same pose with the raised bronze horse badge, golden swirl effects and framing; instead of the sword in the lower hand he holds the rolled document"),
                     ("dosa", "the same pose with the raised folding fan, flying yellow talisman papers, golden light ring and framing")]:
        step(f"battle {hid}", HEROES_OUT / "battle" / f"{hid}.png",
             "IMAGE 1 is the character design. IMAGE 2 is a battle cut-in picture to redraw. "
             f"Redraw image 2 keeping {how}, in crisp cel-shaded game art. The person, face, hair, headwear and clothes must be exactly those of image 1: {HEROES[hid][1]}. "
             "Clothes are whole, not torn. Fully transparent background. " + HANBOK,
             [HEROES_OUT / f"hero_cls_{hid}.png", ROOT / f"assets/portraits/battle/hero_cls_{hid}.png"])


def keyframes():
    """플로우 영상 시작 그림: 주인공 선택 3 + 인트로 3컷(세 사람) — 게임 화풍"""
    out = ROOT / "assets/concept/flow_m1"
    base = ("Create a 16:9 landscape (1536x864) cel-shaded game illustration with clean outlines, the same art style as the character in image 1. "
            "No text, no UI, no frame. " + HANBOK + " ")
    for hid, place in [("merchant", "a sunny Jeju harbor pier with black stone walls and wooden Joseon ships softly blurred behind"),
                       ("eosa", "a Joseon palace gate courtyard with tiled roofs softly blurred behind, morning light"),
                       ("dosa", "a high mountain path with pine trees and sea of clouds softly blurred behind, a few leaves in the wind")]:
        ref = HEROES_OUT / f"hero_cls_{hid}.png"
        step(f"key select {hid}", out / f"select_{hid}.png",
             base + f"Medium shot from the thighs up of exactly the person in image 1 ({HEROES[hid][1]}), same face, hair and clothes, "
             f"standing slightly right of center, looking at the viewer with a warm confident expression, at {place}.", [ref])
    step("key intro3", out / "intro3_three_heroes.png",
         base + "Wide shot from behind: the three people of images 1, 2 and 3 stand side by side on a grassy hill at sunrise, seen from the back, "
         "overlooking the vast Korean land with sea on the left, a walled capital in the middle valley and high peaks on the right. "
         f"Left: {HEROES['merchant'][1]}. Middle: {HEROES['eosa'][1]}. Right: {HEROES['dosa'][1]} (no gat). "
         "Image 4 shows the composition to follow.",
         [HEROES_OUT / "hero_cls_merchant.png", HEROES_OUT / "hero_cls_eosa.png", HEROES_OUT / "hero_cls_dosa.png",
          ROOT / "assets/concept/p1_candidates/p1_ref_intro_three_heroes.png"])


def wait_for_maps():
    q = "(Get-CimInstance Win32_Process | Where-Object { $_.Name -eq 'python.exe' -and $_.CommandLine -like '*map_gen.py*' } | Measure-Object).Count"
    while subprocess.run(["powershell", "-NoProfile", "-Command", q], capture_output=True, text=True).stdout.strip() not in ("0", ""):
        print("지도 생성이 끝나기를 기다리는 중…", flush=True)
        time.sleep(60)


def main():
    todo = sys.argv[1:] or ["heroes", "sprites", "flow"]
    wait_for_maps()
    for t in todo:
        {"heroes": heroes, "sprites": sprites, "flow": flow, "expressions": expressions, "extra": extra, "battle": battle, "keyframes": keyframes}[t]()
    print("HEROFLOW_DONE", flush=True)


if __name__ == "__main__":
    main()
