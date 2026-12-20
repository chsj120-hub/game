#!/usr/bin/env python3
"""지형별 길 그림(docs/길_그림_지침.md)을 원래 길 그림(assets/parallax/map_02/ground.png)을 참조로 FLUX.2 Klein 이 다시 그린다.

결과: assets/_drafts/road_klein/<종류>_<번호>.png (1920x720, 윗부분 투명, 좌우 이음매 처리). 게임 폴더는 건드리지 않음.
  python tools/art/road_redo.py --kinds river basalt            # 종류마다 1장
  python tools/art/road_redo.py --all --count 3                 # 10종 x 3장
  python tools/art/road_redo.py --kinds river --seed-add 5      # 같은 종류 다시(시드 변경)
"""
import argparse
import hashlib
import io
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from comfy_batch import Comfy  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
GROUND = ROOT / "assets" / "parallax" / "map_02" / "ground.png"
OUT = ROOT / "assets" / "_drafts" / "road_klein"
W, H = 1920, 720
CROP_Y = 464          # 참조·생성 띠: 아래 256줄(윗 111줄은 투명, 길 윗선은 y=575 근처)
LINE_Y = 575
BASE = ("Pixel art side-scrolling game ground strip in the same style as the reference image: a flat ground band with a grassy-edged top line, "
        "crisp chunky pixels, bright saturated colors, the area above the top line stays plain white, no sky, no characters, no text. "
        "Both left and right ends (10 percent) are plain smooth earth with no decoration. Korean Joseon countryside, not Japanese, not Chinese. ")
KINDS = {
    "highway": "A wide well-packed light tan dirt highway with faint cart wheel ruts and a small gray stone milestone, short dry grass on the top line.",
    "dirt": "A plain brown dirt road with dry yellow grass tufts and small pebbles on the top line.",
    "grass": "A dirt road with a lush green grass top line and small yellow and white wildflowers.",
    "forest": "A dark brown forest path with fallen orange leaves, green moss patches and small ferns along the top line.",
    "pass": "A rocky mountain pass road with gray stone steps and a few large rocks along the top line, tan gravel ground.",
    "sea": "A sandy seaside road of pale beige sand with scattered pebbles and small dried seaweed pieces, a few beach grass tufts on the top line.",
    "river": "A riverside road of wet dark brown soil with blue puddles and gray pebbles; many tall green reeds and brown cattail spikes grow up from the top line, about 50 pixels tall, with sandy mud at the bottom edge.",
    "basalt": "A Jeju road of dark gray porous basalt stones with a low black stone wall on the top line and a few yellow rapeseed flowers.",
    "wall": "A village road: along the top line stands a low Korean stacked-stone and earthen wall about 45 pixels tall, its top capped with golden straw thatch, drawn in clear chunky pixels; packed brown dirt ground below.",
    "paddy": "A narrow raised earthen paddy ridge road: along the top line rows of bright green rice seedlings about 40 pixels tall grow from flooded blue water strips, packed brown earth ridge below.",
}
RISE = {"river": 60, "wall": 60, "paddy": 50}   # 길 윗선보다 위로 올라올 수 있는 높이(px). 나머지는 8


def graph(img_name, prompt, seed, steps=6):
    w, h = W, H - CROP_Y
    return {
        "1": {"class_type": "UNETLoader", "inputs": {"unet_name": "flux-2-klein-4b-fp8.safetensors", "weight_dtype": "default"}},
        "2": {"class_type": "CLIPLoader", "inputs": {"clip_name": "qwen_3_4b_fp8_mixed.safetensors", "type": "flux2", "device": "default"}},
        "3": {"class_type": "VAELoader", "inputs": {"vae_name": "flux2-vae.safetensors"}},
        "4": {"class_type": "CLIPTextEncode", "inputs": {"clip": ["2", 0], "text": prompt}},
        "5": {"class_type": "ConditioningZeroOut", "inputs": {"conditioning": ["4", 0]}},
        "6": {"class_type": "LoadImage", "inputs": {"image": img_name}},
        "7": {"class_type": "VAEEncode", "inputs": {"pixels": ["6", 0], "vae": ["3", 0]}},
        "8": {"class_type": "ReferenceLatent", "inputs": {"conditioning": ["4", 0], "latent": ["7", 0]}},
        "9": {"class_type": "CFGGuider", "inputs": {"model": ["1", 0], "positive": ["8", 0], "negative": ["5", 0], "cfg": 1.0}},
        "10": {"class_type": "RandomNoise", "inputs": {"noise_seed": int(seed)}},
        "11": {"class_type": "KSamplerSelect", "inputs": {"sampler_name": "euler"}},
        "12": {"class_type": "Flux2Scheduler", "inputs": {"steps": steps, "width": w, "height": h}},
        "13": {"class_type": "EmptyFlux2LatentImage", "inputs": {"width": w, "height": h, "batch_size": 1}},
        "14": {"class_type": "SamplerCustomAdvanced", "inputs": {"noise": ["10", 0], "guider": ["9", 0], "sampler": ["11", 0],
                                                                 "sigmas": ["12", 0], "latent_image": ["13", 0]}},
        "15": {"class_type": "VAEDecode", "inputs": {"samples": ["14", 0], "vae": ["3", 0]}},
        "16": {"class_type": "SaveImage", "inputs": {"images": ["15", 0], "filename_prefix": "road_redo"}},
    }


def make_ref(tmp):
    g = Image.open(GROUND).convert("RGBA")
    bg = Image.new("RGBA", g.size, (255, 255, 255, 255))
    bg.alpha_composite(g)
    bg.convert("RGB").crop((0, CROP_Y, W, H)).save(tmp)


def finish(raw, pixel, rise=8):
    im = Image.open(io.BytesIO(raw)).convert("RGB")
    if im.size != (W, H - CROP_Y):
        im = im.resize((W, H - CROP_Y), Image.LANCZOS)
    if pixel > 1:   # 도트 느낌 맞추기: 줄였다가 최근접으로 키움
        im = im.resize((W // pixel, (H - CROP_Y) // pixel), Image.BOX).resize((W, ((H - CROP_Y) // pixel) * pixel), Image.NEAREST)
        canvas = Image.new("RGB", (W, H - CROP_Y), (255, 255, 255))
        canvas.paste(im, (0, 0))
        im = canvas
    a = np.asarray(im).astype(np.float32)
    # 이음매: 양 끝 10% 를 서로 거울 평균에 섞어 왼쪽 끝과 오른쪽 끝이 이어지게 함
    s = W // 10
    for k in range(s):
        w = 1 - k / s
        sym = (a[:, k] + a[:, W - 1 - k]) / 2
        a[:, k] = a[:, k] * (1 - w) + sym * w
        a[:, W - 1 - k] = a[:, W - 1 - k] * (1 - w) + sym * w
    rgb = np.clip(a, 0, 255).astype(np.uint8)
    white = (rgb.min(axis=2) > 245)
    alpha = np.where(white, 0, 255).astype(np.uint8)
    alpha[: LINE_Y - CROP_Y - rise, :] = 0   # 윗선보다 한참 위는 투명 고정
    out = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    strip = Image.fromarray(np.dstack([rgb, alpha]), "RGBA")
    out.paste(strip, (0, CROP_Y))
    return out


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--kinds", nargs="*", default=[])
    ap.add_argument("--all", action="store_true")
    ap.add_argument("--count", type=int, default=1)
    ap.add_argument("--seed-add", type=int, default=0)
    ap.add_argument("--pixel", type=int, default=3)
    a = ap.parse_args()
    kinds = list(KINDS) if a.all else a.kinds
    if not kinds:
        sys.exit("--kinds 또는 --all 필요")
    OUT.mkdir(parents=True, exist_ok=True)
    tmp = OUT / "_ref.png"
    make_ref(tmp)
    c = Comfy("http://127.0.0.1:8188")
    name = c.upload(tmp, "road_ref.png")
    for k in kinds:
        for n in range(1, a.count + 1):
            seed = int(hashlib.md5(f"{k}{n}".encode()).hexdigest()[:8], 16) + a.seed_add
            raw = c.run(graph(name, BASE + KINDS[k], seed))
            finish(raw, a.pixel, RISE.get(k, 8)).save(OUT / f"{k}_{n}.png")
            print("✓", k, n, flush=True)


if __name__ == "__main__":
    main()
