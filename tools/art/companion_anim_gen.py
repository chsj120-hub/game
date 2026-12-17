#!/usr/bin/env python3
"""동료 SD 전투 공격 모션 생성기: assets/characters/<cid>/idle.png → attack_strip.png.

C:\\AI\\sprite-gen\\.venv\\Scripts\\sprite-gen.exe 를 사용해 4프레임 공격 스트립(128×128 셀)을 생성한다.

사용법:
  python tools/art/companion_anim_gen.py --check
  python tools/art/companion_anim_gen.py --ids cp_yisunsin cp_heojun --dry-run
  python tools/art/companion_anim_gen.py --ids cp_yisunsin cp_heojun
"""
import argparse
import json
import re
import subprocess
import sys
import time
from pathlib import Path
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
COMP_PATH = ROOT / "data" / "13_companions.json"
OUT = ROOT / "assets" / "_drafts" / "companion_anim"
SPRITE_GEN = Path(r"C:\AI\sprite-gen\.venv\Scripts\sprite-gen.exe")
SAME = "keep exactly the same facing direction and Joseon outfit as the base image. No detached effects, no text"


def companion_action(c: dict) -> str:
    fam = c.get("family", "")
    kind = c.get("companion_kind", "mortal")
    if fam == "mu" or kind == "spirit_hero" and "장군" in c.get("name", ""):
        return f"step forward decisively, swing or thrust martial weapon cleanly, recover stance; {SAME}"
    if fam in ("seon", "bul") or kind == "spirit_myth":
        return f"raise arm or ritual object with mystical focus, channel energy forward, settle back; {SAME}"
    if fam == "yu":
        return f"step forward with scholarly fan or brush motion, cast decisive strike, compose stance; {SAME}"
    return f"step forward briskly, perform nimble martial or tool strike, return to guard; {SAME}"


def frames(run: Path, state: str) -> list:
    fs = [p for p in (run / "frames" / state).glob("frame-*.png") if ".plain" not in p.name]
    return [Image.open(p).convert("RGBA") for p in sorted(fs, key=lambda p: int(re.findall(r"\d+", p.stem)[-1]))]


def generate_one(c: dict, dry_run: bool = False, install: bool = False) -> bool:
    cid = c["id"]
    idle_path = ROOT / "assets" / "characters" / cid / "idle.png"
    if not idle_path.exists():
        print(f"SKIP {cid}: missing idle.png")
        return False
    action = companion_action(c)
    if dry_run:
        print(f"[DRY] {cid} ({c['name']}) -> {action}")
        return True
    if not SPRITE_GEN.exists():
        print(f"ERR  {cid}: sprite-gen not found at {SPRITE_GEN}")
        return False
    home = OUT / cid
    home.mkdir(parents=True, exist_ok=True)
    base = home / "base.png"
    Image.open(idle_path).convert("RGBA").resize((1024, 1024), Image.NEAREST).save(base)
    run = home / "run"
    states = {"attack": {"frames": 4, "fps": 8, "loop": False, "action": action}}
    cmds = [
        ["prepare", "--out-dir", run, "--character-id", cid, "--base-image", base,
         "--request-json", json.dumps({"states": states}), "--body-plan", "biped",
         "--description", f"cute chibi pixel art Joseon companion {c['name']}", "--cell-size", "128",
         "--fit-resample", "kcentroid", "--fit-align-y", "bottom", "--force"],
        ["gen-set", "--run-dir", run, "--provider", "codex", "--concurrency", "1"],
        ["extract", "--run-dir", run],
        ["compose-atlas", "--run-dir", run],
    ]
    for cmd in cmds:
        t = time.time()
        r = subprocess.run([str(SPRITE_GEN)] + [str(x) for x in cmd], text=True, encoding="utf-8",
                           errors="replace", capture_output=True, timeout=1800)
        if r.returncode != 0:
            (home / f"{cmd[0]}.error.txt").write_text((r.stdout or "") + "\n" + (r.stderr or ""), encoding="utf-8")
            print(f"FAIL {cid} {cmd[0]} ({time.time()-t:.0f}s)")
            return False
    fs = frames(run, "attack")
    if not fs:
        print(f"FAIL {cid}: no attack frames")
        return False
    strip = Image.new("RGBA", (128 * len(fs), 128), (0, 0, 0, 0))
    for i, f in enumerate(fs):
        strip.paste(f.resize((128, 128), Image.NEAREST), (i * 128, 0))
    dest = (ROOT / "assets" / "characters" / cid if install else home) / "attack_strip.png"  # 게임 반영은 확인 뒤 --install
    strip.save(dest)
    print(f"OK   {cid}: wrote attack_strip.png ({len(fs)} frames)")
    return True


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--check", action="store_true", help="Report idle/attack_strip coverage")
    ap.add_argument("--dry-run", action="store_true")
    ap.add_argument("--install", action="store_true", help="Write into assets/characters (only after user approval)")
    ap.add_argument("--ids", nargs="*", help="Specific companion IDs")
    args = ap.parse_args()

    comps = json.loads(COMP_PATH.read_text(encoding="utf-8"))["companions"]
    if args.check:
        idle_ok = sum(1 for c in comps if (ROOT / "assets" / "characters" / c["id"] / "idle.png").exists())
        atk_ok = sum(1 for c in comps if (ROOT / "assets" / "characters" / c["id"] / "attack_strip.png").exists())
        print(f"Companions: {len(comps)} | idle.png: {idle_ok} | attack_strip.png: {atk_ok} | sprite-gen: {SPRITE_GEN.exists()}")
        return 0

    targets = [c for c in comps if not args.ids or c["id"] in set(args.ids)]
    for c in targets:
        generate_one(c, dry_run=args.dry_run, install=args.install)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
