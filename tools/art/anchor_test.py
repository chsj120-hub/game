#!/usr/bin/env python3
"""기준 이미지(앵커) 모델 비교 시험 — Z-Image-Turbo vs FLUX.2 Klein 4B (둘 다 이 PC에 설치됨).

  python tools/art/anchor_test.py                 # 3장 × 2모델 → assets/_drafts/anchors/
  python tools/art/anchor_test.py --seeds 2       # 시드 2개씩
결과 파일명: <대상>_<모델>_<시드>.png
"""
import argparse
import random
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from comfy_batch import Comfy  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "_drafts" / "anchors"

STYLE = ("Cute pixel art for a cozy children's mobile game, chunky clean pixels, bright cheerful saturated colors, "
         "soft cel shading, thick dark outline")
TARGETS = {
    "icon_gukbap": ((1024, 1024),
        "A game item icon of Korean bean sprout rice soup in a round earthenware bowl, with a soft-boiled egg, "
        "green onions and rising steam. Single object centered, no ground, no shadow platform, plain white background. " + STYLE + "."),
    "portrait_mandeok": ((1024, 1024),
        "A waist-up character portrait for an RPG dialogue box of a young Korean Joseon-era woman merchant from Jeju island, about 20 years old. "
        "Black hair in a single long braid tied with a navy ribbon, navy blue hanbok jeogori jacket with white collar and a ribbon tie, "
        "navy skirt with a grey-brown patterned apron, a red and green knotted norigae ornament at her waist, holding a small wooden abacus. "
        "Friendly confident smile, big clear eyes. Plain flat white background. " + STYLE + "."),
    "field_jeju": ((1536, 512),
        "A wide side-scrolling game background of Jeju island countryside in the Joseon era. Foreground: two rows of rounded black basalt "
        "stone walls with green moss along a sandy dirt road. Middle: green grassy fields, small round volcanic hills, pine trees and a "
        "village of thatched-roof houses. Far background: the large gentle Hallasan volcano with a band of white cloud, bright blue sky "
        "with swirling white clouds. Detailed pixel art. " + STYLE + "."),
}


def g_zimage(prompt, w, h, seed):
    return {
        "1": {"class_type": "UNETLoader", "inputs": {"unet_name": "z_image_turbo_int8_convrot.safetensors", "weight_dtype": "default"}},
        "2": {"class_type": "CLIPLoader", "inputs": {"clip_name": "qwen_3_4b_fp8_mixed.safetensors", "type": "lumina2", "device": "default"}},
        "3": {"class_type": "VAELoader", "inputs": {"vae_name": "ae.safetensors"}},
        "4": {"class_type": "ModelSamplingAuraFlow", "inputs": {"model": ["1", 0], "shift": 3}},
        "5": {"class_type": "CLIPTextEncode", "inputs": {"clip": ["2", 0], "text": prompt}},
        "6": {"class_type": "ConditioningZeroOut", "inputs": {"conditioning": ["5", 0]}},
        "7": {"class_type": "EmptySD3LatentImage", "inputs": {"width": w, "height": h, "batch_size": 1}},
        "8": {"class_type": "KSampler", "inputs": {"model": ["4", 0], "positive": ["5", 0], "negative": ["6", 0], "latent_image": ["7", 0],
                                                   "seed": seed, "steps": 8, "cfg": 1.0, "sampler_name": "res_multistep", "scheduler": "simple", "denoise": 1.0}},
        "9": {"class_type": "VAEDecode", "inputs": {"samples": ["8", 0], "vae": ["3", 0]}},
        "10": {"class_type": "SaveImage", "inputs": {"images": ["9", 0], "filename_prefix": "anchor_zimage"}},
    }


def g_klein(prompt, w, h, seed):
    return {
        "1": {"class_type": "UNETLoader", "inputs": {"unet_name": "flux-2-klein-4b-fp8.safetensors", "weight_dtype": "default"}},
        "2": {"class_type": "CLIPLoader", "inputs": {"clip_name": "qwen_3_4b_fp8_mixed.safetensors", "type": "flux2", "device": "default"}},
        "3": {"class_type": "VAELoader", "inputs": {"vae_name": "flux2-vae.safetensors"}},
        "4": {"class_type": "CLIPTextEncode", "inputs": {"clip": ["2", 0], "text": prompt}},
        "5": {"class_type": "ConditioningZeroOut", "inputs": {"conditioning": ["4", 0]}},
        "6": {"class_type": "CFGGuider", "inputs": {"model": ["1", 0], "positive": ["4", 0], "negative": ["5", 0], "cfg": 1.0}},
        "7": {"class_type": "KSamplerSelect", "inputs": {"sampler_name": "euler"}},
        "8": {"class_type": "Flux2Scheduler", "inputs": {"steps": 4, "width": w, "height": h}},
        "9": {"class_type": "RandomNoise", "inputs": {"noise_seed": seed}},
        "10": {"class_type": "EmptyFlux2LatentImage", "inputs": {"width": w, "height": h, "batch_size": 1}},
        "11": {"class_type": "SamplerCustomAdvanced", "inputs": {"noise": ["9", 0], "guider": ["6", 0], "sampler": ["7", 0],
                                                                 "sigmas": ["8", 0], "latent_image": ["10", 0]}},
        "12": {"class_type": "VAEDecode", "inputs": {"samples": ["11", 0], "vae": ["3", 0]}},
        "13": {"class_type": "SaveImage", "inputs": {"images": ["12", 0], "filename_prefix": "anchor_klein"}},
    }


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--seeds", type=int, default=1)
    ap.add_argument("--only", nargs="*")
    a = ap.parse_args()
    OUT.mkdir(parents=True, exist_ok=True)
    c = Comfy("http://127.0.0.1:8188")
    seeds = [1861] + [random.randint(1, 2**31) for _ in range(a.seeds - 1)]
    for model, fn in (("zimage", g_zimage), ("klein", g_klein)):
        for name, ((w, h), prompt) in TARGETS.items():
            if a.only and name not in a.only:
                continue
            for s in seeds:
                t = time.time()
                img = c.run(fn(prompt, w, h, s))
                p = OUT / f"{name}_{model}_{s}.png"
                p.write_bytes(img)
                print(f"{p.name}  {time.time() - t:.0f}초")


if __name__ == "__main__":
    main()
