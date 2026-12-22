#!/usr/bin/env python3
"""유산 아이콘 대량 제작 — FLUX.2 Klein(로컬 ComfyUI) + ChatGPT 기준 그림(ReferenceLatent).

설명: assets/prompts/v2/heritage_subjects.json (id -> 영어 그림 설명, ChatGPT 작성)
기준: assets/_drafts/icon_v2/ref/heritage_gpt.png
결과: assets/_drafts/icon_v2/heritage/<id>.png (128x128 투명) — 본 파일은 건드리지 않는다.

  python tools/art/heritage_icons.py            없는 것만(두루마리 그림이던 것 먼저). 다시 돌리면 이어서.
  python tools/art/heritage_icons.py her_003    그 id 만 새로(씨앗을 바꿔서)
"""
import io
import json
import sys
import time
import urllib.parse
import urllib.request
import uuid
import zlib
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import klein_fill  # noqa: E402
from PIL import Image  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
BASE = ROOT / "assets" / "_drafts" / "icon_v2"
REF = BASE / "ref" / "heritage_gpt.png"
OUT = BASE / "heritage"
SUBJECTS = ROOT / "assets" / "prompts" / "v2" / "heritage_subjects.json"
SERVER = "http://127.0.0.1:8188"

STYLE = ("Draw ONE new single icon using only the pixel art style, outline weight and palette of the reference sheet. "
         "Do not copy any shape, building or roof from the reference. Only one object, not a grid. "
         "High-resolution cute pixel art game icon with a thick dark outline, crisp pixels, bright colors, soft two-step cel shading, "
         "light from upper left, three-quarter view from slightly above, one compact object centered with white margin. "
         "Draw exactly what the subject describes and nothing more: do not add any roof, pavilion or building unless the subject mentions it. "
         "Korean, not Japanese, not Chinese. Plain flat pure white background, no ground shadow, no text, no letters. Subject: ")


def api(path, data=None):
    req = urllib.request.Request(SERVER + path, data=json.dumps(data).encode() if data else None,
                                 headers={"Content-Type": "application/json"})
    return urllib.request.urlopen(req, timeout=60).read()


def upload(img: Image.Image, name: str):
    buf = io.BytesIO()
    img.save(buf, "PNG")
    b = uuid.uuid4().hex
    body = (('--%s\r\nContent-Disposition: form-data; name="image"; filename="%s"\r\nContent-Type: image/png\r\n\r\n' % (b, name)).encode()
            + buf.getvalue()
            + ('\r\n--%s\r\nContent-Disposition: form-data; name="overwrite"\r\n\r\ntrue\r\n--%s--\r\n' % (b, b)).encode())
    urllib.request.urlopen(urllib.request.Request(SERVER + "/upload/image", data=body,
                           headers={"Content-Type": "multipart/form-data; boundary=" + b}), timeout=60).read()


def graph(prompt: str, seed: int):
    g = klein_fill.g_klein(prompt, 1024, 1024, seed, "BiRefNet_toonout")
    g["20"] = {"class_type": "LoadImage", "inputs": {"image": "her_ref_sheet.png"}}
    g["21"] = {"class_type": "VAEEncode", "inputs": {"pixels": ["20", 0], "vae": ["3", 0]}}
    g["22"] = {"class_type": "ReferenceLatent", "inputs": {"conditioning": ["4", 0], "latent": ["21", 0]}}
    g["23"] = {"class_type": "ReferenceLatent", "inputs": {"conditioning": ["5", 0], "latent": ["21", 0]}}
    g["6"]["inputs"]["positive"] = ["22", 0]
    g["6"]["inputs"]["negative"] = ["23", 0]
    return g


def run(g):
    pid = json.loads(api("/prompt", {"prompt": g}))["prompt_id"]
    for _ in range(600):
        h = json.loads(api("/history/" + pid))
        if pid in h:
            img = h[pid]["outputs"]["13"]["images"][0]
            return Image.open(io.BytesIO(api("/view?" + urllib.parse.urlencode(img)))).convert("RGBA")
        time.sleep(1)
    raise TimeoutError(pid)


def fit(im: Image.Image) -> Image.Image:
    box = im.getchannel("A").point(lambda v: 255 if v > 40 else 0).getbbox()
    im = im.crop(box)
    s = max(im.size) * 106 // 100
    c = Image.new("RGBA", (s, s))
    c.paste(im, ((s - im.width) // 2, (s - im.height) // 2))
    return c.resize((128, 128), Image.LANCZOS)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    upload(Image.open(REF).convert("RGB").resize((1024, 1024), Image.LANCZOS), "her_ref_sheet.png")
    her = json.loads((ROOT / "data" / "01_heritage.json").read_text(encoding="utf-8"))["heritage"]
    first = BASE / "first_ids.json"  # 두루마리 그림이던 것
    priority = set(json.loads(first.read_text())) if first.exists() else set()
    only = sys.argv[1:]
    ids = only or sorted((h["id"] for h in her), key=lambda i: (i not in priority, i))
    waiting = 0
    while True:
        subjects = json.loads(SUBJECTS.read_text(encoding="utf-8")) if SUBJECTS.exists() else {}
        todo = [i for i in ids if i in subjects and (only or not (OUT / f"{i}.png").exists())]
        if not todo:
            if only or all((OUT / f"{i}.png").exists() for i in ids) or waiting > 20:
                break
            waiting += 1
            time.sleep(60)  # 설명이 아직 덜 써졌으면 기다림
            continue
        waiting = 0
        i = todo[0]
        seed = zlib.crc32(i.encode()) % 100000 + (int(time.time()) % 1000 if only else 0)
        fit(run(graph(STYLE + subjects[i], seed))).save(OUT / f"{i}.png")
        print(i, len(list(OUT.glob("*.png"))), "/", len(ids), flush=True)
        if only:
            ids = [x for x in ids if x != i]
            if not ids:
                break
    print("완료", len(list(OUT.glob("*.png"))))


if __name__ == "__main__":
    main()
