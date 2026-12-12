#!/usr/bin/env python3
"""지도 표식 15종 — 그림(상징)은 ComfyUI(Z-Image Turbo), 핀 틀은 코드로 그려 모양을 통일한다.

  python tools/art/marker_gen.py            (ComfyUI 가 켜져 있어야 함)

원본은 assets/concept/marker_src/<종류>.png. 있으면 다시 그리지 않는다. 결과: assets/ui/markers/<종류>.png (128×128, 핀 끝 y=118).
"""
import io
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

sys.path.insert(0, str(Path(__file__).resolve().parent))
from comfy_batch import Comfy  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "assets/concept/marker_src"
OUT = ROOT / "assets/ui/markers"
STYLE = ("game map icon, one single object, centered, chunky and simple, thick dark brown outline, flat bright cel colors, "
         "readable at tiny size, traditional Korean Joseon dynasty, plain pure white background, no text, no letters, no frame, no ground shadow. Subject: ")
# 종류: (핀 색, 상징 설명)
GOLD, TEAL, RED, GREEN, PURPLE, ALARM = (214, 142, 36), (36, 132, 150), (180, 62, 48), (72, 142, 62), (122, 86, 150), (214, 40, 32)
MARKERS = {
    "city": (GOLD, "a grand Korean fortress city gate with a two-tier dark tiled roof on a stone wall with an arched door"),
    "town": (GOLD, "two small Korean thatched-roof cottages side by side, yellow straw roofs"),
    "station": (GOLD, "the head of a brown horse with a black mane and red bridle, side view"),
    "temple": (TEAL, "a Korean Buddhist temple hall with a curved tiled roof painted in colorful dancheong, red pillars"),
    "stupa": (TEAL, "a tall grey stone pagoda with five stacked tiers"),
    "shrine": (TEAL, "a big old village guardian tree with colorful cloth ribbons tied around its trunk"),
    "seowon": (TEAL, "an open old Korean thread-bound book with a writing brush lying across it"),
    "fort": (RED, "a grey stone fortress wall with battlements and a red war banner on top"),
    "beacon": (RED, "a stone beacon tower chimney with a big orange fire and smoke on top"),
    "scenic": (GREEN, "a beautiful green mountain peak with a pine tree and a white cloud"),
    "spring": (GREEN, "a round stone hot spring bath with turquoise water and white steam rising"),
    "tomb": (PURPLE, "a round grassy Korean royal burial mound with a small stone statue in front"),
    "ruin": (PURPLE, "broken ancient stone pillars and a fallen roof tile, overgrown with a little moss"),
    "wreck": (PURPLE, "a broken wooden sailing ship tilted and half sunk in blue waves"),
    "hazard": (ALARM, "a big red exclamation mark made of carved wood"),
}


def graph(prompt: str, seed: int) -> dict:
    g = {
        "1": {"class_type": "UNETLoader", "inputs": {"unet_name": "z_image_turbo_int8_convrot.safetensors", "weight_dtype": "default"}},
        "2": {"class_type": "CLIPLoader", "inputs": {"clip_name": "qwen_3_4b_fp8_mixed.safetensors", "type": "lumina2"}},
        "3": {"class_type": "VAELoader", "inputs": {"vae_name": "ae.safetensors"}},
        "4": {"class_type": "ModelSamplingAuraFlow", "inputs": {"model": ["1", 0], "shift": 3.0}},
        "5": {"class_type": "CLIPTextEncode", "inputs": {"text": prompt, "clip": ["2", 0]}},
        "6": {"class_type": "ConditioningZeroOut", "inputs": {"conditioning": ["5", 0]}},
        "7": {"class_type": "EmptySD3LatentImage", "inputs": {"width": 768, "height": 768, "batch_size": 1}},
        "8": {"class_type": "KSampler", "inputs": {"model": ["4", 0], "positive": ["5", 0], "negative": ["6", 0], "latent_image": ["7", 0],
                                                   "seed": seed, "steps": 8, "cfg": 1.0, "sampler_name": "res_multistep", "scheduler": "simple", "denoise": 1.0}},
        "9": {"class_type": "VAEDecode", "inputs": {"samples": ["8", 0], "vae": ["3", 0]}},
        "10": {"class_type": "SaveImage", "inputs": {"images": ["9", 0], "filename_prefix": "marker"}},
    }
    return g


def cut_white(im: Image.Image) -> Image.Image:
    """가장자리에서 이어진 흰 배경만 지운다(그림 안의 흰색은 남김)."""
    a = np.asarray(im.convert("RGB")).astype(np.int32)
    white = (a.min(axis=2) > 228) & (a.max(axis=2) - a.min(axis=2) < 18)
    lab, _ = ndimage.label(white)
    edge = np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))
    bg = np.isin(lab, edge[edge > 0])
    bg = ndimage.binary_dilation(bg, iterations=2)
    out = Image.fromarray(np.dstack([a, np.where(bg, 0, 255)]).astype(np.uint8))
    return out.crop(out.getchannel("A").getbbox())


def pin(color, emblem: Image.Image) -> Image.Image:
    s = 4  # 4배로 그려 줄이면 가장자리가 매끈하다
    im = Image.new("RGBA", (128 * s, 128 * s))
    d = ImageDraw.Draw(im)
    dark = (46, 30, 18, 255)

    def drop(grow: int, fill) -> None:
        cx, cy, r, tip = 64, 54, 48 + grow, 118 + grow * 1.5
        d.ellipse([(cx - r) * s, (cy - r) * s, (cx + r) * s, (cy + r) * s], fill=fill)
        d.polygon([((cx - r * 0.76) * s, (cy + r * 0.65) * s), ((cx + r * 0.76) * s, (cy + r * 0.65) * s), (cx * s, tip * s)], fill=fill)

    drop(4, dark)
    drop(0, color + (255,))
    d.ellipse([(64 - 40) * s, (54 - 40) * s, (64 + 40) * s, (54 + 40) * s], fill=(255, 244, 218, 255), outline=dark, width=2 * s)
    k = min(74 * s / emblem.width, 66 * s / emblem.height)
    e = emblem.resize((round(emblem.width * k), round(emblem.height * k)), Image.LANCZOS)
    im.alpha_composite(e, (64 * s - e.width // 2, 54 * s - e.height // 2))
    return im.resize((128, 128), Image.LANCZOS)


def main() -> None:
    SRC.mkdir(parents=True, exist_ok=True)
    comfy = None
    for kind, (color, subject) in MARKERS.items():
        src = SRC / f"{kind}.png"
        if not src.exists():
            comfy = comfy or Comfy("auto")
            Image.open(io.BytesIO(comfy.run(graph(STYLE + subject, 1861)))).save(src)
            print("OK", kind, flush=True)
        pin(color, cut_white(Image.open(src))).save(OUT / f"{kind}.png")
    print("표식 완료", len(MARKERS), flush=True)


if __name__ == "__main__":
    main()
