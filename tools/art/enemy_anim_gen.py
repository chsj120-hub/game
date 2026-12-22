"""적 전투 동작 예시: sprite-gen(Codex)으로 idle·attack·hit 프레임을 만든다.

python enemy_anim_gen.py            # 예시 3종
결과: assets/_drafts/enemy_anim/<id>/  (run 폴더 · 미리보기 gif)
게임: assets/characters/<id>/attack.png, hit.png (idle.png 는 건드리지 않음)
"""
import json, re, subprocess, sys, time
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets/_drafts/enemy_anim"
SPRITE_GEN = Path(r"C:\AI\sprite-gen\.venv\Scripts\sprite-gen.exe")

SAME = "keep exactly the same facing direction as the base image. No detached effects, no text"
ENEMIES = {  # id: (몸 구조, 설명, 공격 동작)
    "en_bandit": ("biped", "Joseon mountain bandit", "wind up, swing the held weapon, strike forward, recover"),
    "en_tiger": ("quadruped", "Korean tiger walking on four legs", "crouch low, spring forward on four legs, slash with a front paw, land"),
    "en_imugi": ("legless", "imugi, a giant Korean serpent with no legs", "coil back, raise the head, lunge forward with open jaws, return to coil"),
}


def states(attack: str) -> dict:
    return {
        "idle": {"frames": 4, "fps": 4, "loop": True, "action": f"waiting in battle, subtle breathing; {SAME}"},
        "attack": {"frames": 4, "fps": 8, "loop": False, "action": f"{attack}; {SAME}"},
        "hit": {"frames": 4, "fps": 8, "loop": False, "action": f"struck from the front: recoil backward, wince, recover; {SAME}"},
    }


def frames(run: Path, state: str) -> list:
    fs = [p for p in (run / "frames" / state).glob("frame-*.png") if ".plain" not in p.name]
    return [Image.open(p).convert("RGBA") for p in sorted(fs, key=lambda p: int(re.findall(r"\d+", p.stem)[-1]))]


def make(eid: str) -> bool:
    body, desc, attack = ENEMIES[eid]
    home = OUT / eid
    home.mkdir(parents=True, exist_ok=True)
    base = home / "base.png"
    Image.open(ROOT / f"assets/characters/{eid}/idle.png").convert("RGBA").resize((1024, 1024), Image.NEAREST).save(base)
    run = home / "run"
    if not frames(run, "attack"):
        cmds = [
            ["prepare", "--out-dir", run, "--character-id", eid, "--base-image", base,
             "--request-json", json.dumps({"states": states(attack)}), "--body-plan", body,
             "--description", f"cute chibi pixel art game enemy, {desc}", "--cell-size", "128",
             "--fit-resample", "kcentroid", "--fit-align-y", "bottom", "--force"],
            ["gen-set", "--run-dir", run, "--provider", "codex", "--concurrency", "1"],
            ["extract", "--run-dir", run],
            ["compose-atlas", "--run-dir", run],
        ]
        for c in cmds:
            t = time.time()
            r = subprocess.run([str(SPRITE_GEN)] + [str(x) for x in c], text=True, encoding="utf-8",
                               errors="replace", capture_output=True, timeout=1800)
            print(f"{'OK  ' if r.returncode == 0 else 'FAIL'} {eid} {c[0]} {time.time() - t:.0f}s", flush=True)
            if r.returncode != 0:
                (home / f"{c[0]}.error.txt").write_text((r.stdout or "") + "\n" + (r.stderr or ""), encoding="utf-8")
                print(((r.stderr or r.stdout) or "")[-800:], flush=True)
                return False
    ok = True
    for state in ["idle", "attack", "hit"]:
        fs = frames(run, state)
        if not fs:
            print(f"FAIL {eid} {state}: 프레임 없음", flush=True)
            ok = False
            continue
        big = []
        for f in fs:
            bg = Image.new("RGBA", f.size, (96, 116, 94, 255))
            bg.alpha_composite(f)
            big.append(bg.resize((384, 384), Image.NEAREST).convert("P", palette=Image.ADAPTIVE))
        big[0].save(home / f"{state}.gif", save_all=True, append_images=big[1:], duration=220, loop=0)
    return ok


def area(im: Image.Image) -> int:
    return sum(im.getchannel("A").point(lambda a: 255 if a > 127 else 0).histogram()[255:])


def to_game(eid: str):
    """게임용 가로 스트립(128×128 칸). 줄마다 첫 프레임의 덩치·발 위치를 원래 idle.png 에 맞춘다."""
    home = ROOT / f"assets/characters/{eid}"
    ref = Image.open(home / "idle.png").convert("RGBA")
    rb = ref.getbbox()
    for state in ["attack", "hit"]:
        fs = frames(OUT / eid / "run", state)
        if not fs:
            continue
        first = fs[0].getbbox()
        union = (min(f.getbbox()[0] for f in fs), min(f.getbbox()[1] for f in fs),
                 max(f.getbbox()[2] for f in fs), max(f.getbbox()[3] for f in fs))
        s = min((area(ref) / area(fs[0])) ** 0.5, 128 / (union[2] - union[0]), 128 / (union[3] - union[1]))
        dx = (rb[0] + rb[2]) / 2 - (first[0] + first[2]) / 2 * s
        dx = min(max(dx, -union[0] * s), 128 - union[2] * s)  # 칸 밖으로 안 나가게
        dy = rb[3] - first[3] * s
        strip = Image.new("RGBA", (128 * len(fs), 128))
        for i, f in enumerate(fs):
            cell = Image.new("RGBA", (128, 128))
            big = f.resize((round(f.width * s), round(f.height * s)), Image.NEAREST)
            cell.paste(big, (round(dx), round(dy)), big)
            strip.paste(cell, (i * 128, 0))
        strip.save(home / f"{state}_strip.png")
        print(f"OK   {eid} {state}_strip.png (x{s:.2f})")


if __name__ == "__main__":
    for eid in (sys.argv[1:] or ENEMIES):
        make(eid)
        to_game(eid)
