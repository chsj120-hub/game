#!/usr/bin/env python3
"""hanbok_gpt_gen.py 로 만든 한복 고증 그림(assets/_drafts/hanbok_gpt/)을 게임 파일로 설치한다.
- illust: RGB 1920x1080 으로 맞춰 본 파일 교체
- portrait: ComfyUI(BiRefNet_toonout)로 흰 배경을 지워 640x800 RGBA 로 교체  (ComfyUI 가 켜져 있어야 함)
이전 파일은 assets/_drafts/hanbok_gpt/_prev_install/<종류>/ 에 복사해 둔다(이미 있으면 덮지 않음).

  python tools/art/hanbok_gpt_install.py --list
  python tools/art/hanbok_gpt_install.py --kind illust --all
  python tools/art/hanbok_gpt_install.py --kind portrait --all
  python tools/art/hanbok_gpt_install.py cp_c05 ill_x      골라서
"""
import argparse
import io
import shutil
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import hanbok_candidates as H  # noqa: E402
import klein_fill as K  # noqa: E402
from comfy_batch import Comfy  # noqa: E402
from PIL import Image  # noqa: E402

ROOT = K.ROOT
SRC = ROOT / "assets" / "_drafts" / "hanbok_gpt"
PREV = SRC / "_prev_install"


def cutout_graph(name):
    return {
        "1": {"class_type": "LoadImage", "inputs": {"image": name}},
        "2": {"class_type": "BiRefNetRMBG", "inputs": {"image": ["1", 0], "model": "BiRefNet_toonout", "background": "Alpha",
                                                       "sensitivity": 1.0, "mask_blur": 0, "mask_offset": 0,
                                                       "invert_output": False, "refine_foreground": True, "unload_model": False}},
        "3": {"class_type": "SaveImage", "inputs": {"images": ["2", 0], "filename_prefix": "hanbok_gpt_cut"}},
    }


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("ids", nargs="*")
    ap.add_argument("--kind", choices=["illust", "portrait"])
    ap.add_argument("--all", action="store_true")
    ap.add_argument("--list", action="store_true")
    a = ap.parse_args()
    rows = [r for r in H.targets(("illust", "portrait")) if r[1] not in K.KEEP and (SRC / r[0] / f"{r[1]}.png").exists()]
    if a.kind:
        rows = [r for r in rows if r[0] == a.kind]
    if a.ids:
        rows = [r for r in rows if r[1] in a.ids]
    elif not a.all:
        a.list = True
    if a.list:
        for k in ("illust", "portrait"):
            print(k, sum(1 for r in rows if r[0] == k))
        return
    c = Comfy("http://127.0.0.1:8188") if any(r[0] == "portrait" for r in rows) else None
    ok = fail = 0
    for kind, rid, path, _ in rows:
        src = SRC / kind / f"{rid}.png"
        dst = ROOT / path.replace("res://", "")
        try:
            if kind == "illust":
                im = Image.open(src).convert("RGB").resize((1920, 1080), Image.LANCZOS)
            else:
                name = c.upload(src, f"hbgpt_{rid}.png")
                raw = c.run(cutout_graph(name))
                im = Image.open(io.BytesIO(raw)).convert("RGBA").resize((640, 800), Image.LANCZOS)
            if dst.exists():
                bak = PREV / kind / dst.name
                bak.parent.mkdir(parents=True, exist_ok=True)
                if not bak.exists():
                    shutil.copy2(dst, bak)
            dst.parent.mkdir(parents=True, exist_ok=True)
            im.save(dst)
            ok += 1
            print(f"ok {rid}", flush=True)
        except Exception as e:  # noqa: BLE001
            fail += 1
            print(f"x {rid} {e}"[:300], flush=True)
    print(f"끝: 설치 {ok} · 실패 {fail}")


if __name__ == "__main__":
    main()
