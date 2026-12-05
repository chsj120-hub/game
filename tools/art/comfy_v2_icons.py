#!/usr/bin/env python3
"""아트 컨셉 v2 도트 아이콘 생성기 (docs/아트_컨셉_v2.md §1-2, §7).

입력: assets/prompts/v2/icons_*.csv  (id, path, name_kr, grade, subject_en, seed)
  - subject_en 칸이 그림 내용입니다(영어). SDXL 은 한글을 못 읽으므로 이 칸을 고쳐서 그림을 바꿉니다.
  - seed 칸을 채우면 그 시드로 고정, 비우면 기본 시드.
출력: CSV path 위치에 128x128 투명 PNG (원본 1024 생성 → 배경 제거 → 128 Nearest 축소)
스타일: pixel-art-xl LoRA + Lightning 8스텝 + IP-Adapter(레퍼런스 refs/game/avator_concept (1).png 아이콘 영역)

  python tools/art/comfy_v2_icons.py                       # 전부(이미 있으면 건너뜀)
  python tools/art/comfy_v2_icons.py --ids sp_jeju_gamgyul --overwrite
  python tools/art/comfy_v2_icons.py --test 3 --ids mat_jang   # 시드 3개 → assets/_drafts/v2/icons/
"""
import argparse
import csv
import io
import random
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from comfy_batch import Comfy  # noqa: E402  (UTF-8 콘솔 설정도 함께 적용됨)

from PIL import Image  # ComfyUI 내장 파이썬에는 Pillow 가 있음

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "assets" / "prompts" / "v2"
REF = ROOT / "assets" / "concept" / "refs" / "game" / "icon_cute_ref.webp"
REF_BOX = (100, 195, 1940, 500)   # 귀여운 아이콘 4종 줄(말총·미역·조랑말·제단 목기), 글자 제외
DRAFT = ROOT / "assets" / "_drafts" / "v2" / "icons"
OUT_SIZE = 128   # 128칸(64로 평균 축소하면 색이 탁해져서 128 유지). 게임에서 Nearest 로 표시
BG = "plain flat white background"

GRADE_FX = {1: "", 2: "", 3: "faint soft glow", 4: "glowing aura", 5: "bright glowing aura with sparkles"}
POS = "cute kawaii pixel art game item icon for a children's game, {subject}, {fx}, vibrant saturated colors, simple rounded chunky shapes, thick clean dark outline, isolated single object, no ground, centered, " + BG
NEG = "blurry, photo, 3d render, text, letters, watermark, signature, ink wash painting, frame, border, multiple objects, cropped, hands, ground, base, platform, diorama, grass patch, island, soil, european, castle, brick, church, horse, animal, dark, gritty, grim, realistic, highly detailed, noisy texture"

CFG = dict(ckpt="sd_xl_base_1.0.safetensors", lora="pixel-art-xl.safetensors", lora_w=0.8,
           fast="sdxl_lightning_8step_lora.safetensors", steps=8, cfg=1.5,
           sampler="euler", scheduler="sgm_uniform", ipa_w=0.0, seed=23, gen=1024)


ENGINE = "klein"   # klein = FLUX.2 Klein 4B(2026-11-30 확정) · sdxl = 이전 방식(SDXL+도트 LoRA)
POS_KLEIN = ("A game item icon of {subject}. {fx} Single object centered, no ground, no shadow platform, plain white background. "
             "Cute pixel art for a cozy children's mobile game, chunky clean pixels, bright cheerful saturated colors, "
             "soft cel shading, thick dark outline.")


def graph(pos, neg, seed, ref_name):
    if ENGINE == "klein":
        from anchor_test import g_klein
        return g_klein(pos, CFG["gen"], CFG["gen"], int(seed))
    g, n = {}, [0]

    def node(cls, **inp):
        n[0] += 1
        g[str(n[0])] = {"class_type": cls, "inputs": inp}
        return [str(n[0]), 0]

    ck = node("CheckpointLoaderSimple", ckpt_name=CFG["ckpt"])
    l1 = node("LoraLoader", model=ck, clip=[ck[0], 1], lora_name=CFG["lora"], strength_model=CFG["lora_w"], strength_clip=CFG["lora_w"])
    l2 = node("LoraLoader", model=l1, clip=[l1[0], 1], lora_name=CFG["fast"], strength_model=1.0, strength_clip=1.0)
    ipa = l2
    if CFG["ipa_w"] > 0:   # 0 이면 레퍼런스 미사용(레퍼런스의 귤·청록 보석이 다른 물건에 섞이는 문제 때문에 기본 끔)
        ipl = node("IPAdapterUnifiedLoader", model=l2, preset="PLUS (high strength)")
        ipa = node("IPAdapterAdvanced", model=ipl, ipadapter=[ipl[0], 1], image=node("LoadImage", image=ref_name),
                   weight=CFG["ipa_w"], weight_type="style transfer", combine_embeds="concat",
                   start_at=0.0, end_at=1.0, embeds_scaling="V only")
    p = node("CLIPTextEncode", text=pos, clip=[l2[0], 1])
    ng = node("CLIPTextEncode", text=neg, clip=[l2[0], 1])
    lat = node("EmptyLatentImage", width=CFG["gen"], height=CFG["gen"], batch_size=1)
    s = node("KSampler", model=ipa, seed=int(seed), steps=CFG["steps"], cfg=CFG["cfg"], sampler_name=CFG["sampler"],
             scheduler=CFG["scheduler"], positive=p, negative=ng, latent_image=lat, denoise=1.0)
    node("SaveImage", images=node("VAEDecode", samples=s, vae=[ck[0], 2]), filename_prefix="v2_icon")
    return g


def cut_background(im, tol=48):
    """모서리에서 이어진 배경색(청록)을 투명하게. 가장자리 4곳 평균색 기준 범람 채우기."""
    im = im.convert("RGBA")
    w, h = im.size
    px = im.load()
    corners = [px[2, 2], px[w - 3, 2], px[2, h - 3], px[w - 3, h - 3]]
    bg = tuple(sum(c[i] for c in corners) // 4 for i in range(3))

    def near(c):
        return abs(c[0] - bg[0]) + abs(c[1] - bg[1]) + abs(c[2] - bg[2]) <= tol

    seen = bytearray(w * h)
    stack = [(x, y) for x in range(w) for y in (0, h - 1)] + [(x, y) for y in range(h) for x in (0, w - 1)]
    while stack:
        x, y = stack.pop()
        i = y * w + x
        if seen[i]:
            continue
        seen[i] = 1
        if not near(px[x, y]):
            continue
        px[x, y] = (0, 0, 0, 0)
        if x > 0: stack.append((x - 1, y))
        if x < w - 1: stack.append((x + 1, y))
        if y > 0: stack.append((x, y - 1))
        if y < h - 1: stack.append((x, y + 1))
    return im


def finish(png_bytes):
    im = Image.open(io.BytesIO(png_bytes)).convert("RGB")
    im = cut_background(im)
    bbox = im.getbbox() or (0, 0, *im.size)       # 물체 주변 여백 정리 후 정사각 캔버스 가운데
    obj = im.crop(bbox)
    side = int(max(obj.size) * 1.12)
    canvas = Image.new("RGBA", (side, side), (0, 0, 0, 0))
    canvas.paste(obj, ((side - obj.size[0]) // 2, (side - obj.size[1]) // 2))
    return canvas.resize((OUT_SIZE, OUT_SIZE), Image.NEAREST)


def res_path(p):
    return ROOT / p.replace("res://", "")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--ids", nargs="*")
    ap.add_argument("--overwrite", action="store_true")
    ap.add_argument("--test", type=int, default=0)
    ap.add_argument("--csv", default="icons_*.csv")
    a = ap.parse_args()

    rows = []
    for f in sorted(SRC.glob(a.csv)):
        with open(f, encoding="utf-8-sig") as fh:
            rows += list(csv.DictReader(fh))
    if a.ids:
        rows = [r for r in rows if r["id"] in a.ids]
    else:   # tool=gemini 행은 Gemini 로 따로 만듦(docs/Gemini_기준이미지_프롬프트.md B6) → 일괄 생성에서 제외
        rows = [r for r in rows if (r.get("tool") or "comfy") != "gemini"]
    c = Comfy("http://127.0.0.1:8188")
    ref_tmp = DRAFT.parent / "_ref_icon.png"
    ref_tmp.parent.mkdir(parents=True, exist_ok=True)
    Image.open(REF).convert("RGB").crop(REF_BOX).save(ref_tmp)
    ref_name = c.upload(ref_tmp, "v2_ref_icon.png")

    jobs = []
    for r in rows:
        dest = res_path(r["path"])
        if a.test:
            seeds = [random.randint(1, 2**31) for _ in range(a.test)]
            jobs += [(r, s, DRAFT / f"{r['id']}_seed{s}.png") for s in seeds]
        elif a.overwrite or not dest.exists() or _is_v1(dest):
            jobs.append((r, int(r.get("seed") or CFG["seed"]), dest))
    print(f"생성 {len(jobs)}건")
    t0 = time.time()
    for k, (r, seed, dest) in enumerate(jobs, 1):
        g = int(r.get("grade") or 1)
        fx = GRADE_FX.get(g, "")
        pos = (POS_KLEIN.format(subject=r["subject_en"].strip(), fx=(fx.capitalize() + ".") if fx else "") if ENGINE == "klein"
               else POS.format(subject=r["subject_en"].strip(), fx=fx).replace(", ,", ","))
        img = finish(c.run(graph(pos, NEG.replace(", horse, animal", "") if ("horse" in pos or "pony" in pos) else NEG, seed, ref_name)))
        dest.parent.mkdir(parents=True, exist_ok=True)
        img.save(dest)
        left = (time.time() - t0) / k * (len(jobs) - k)
        print(f"[{k}/{len(jobs)}] {r['id']} {r['name_kr']} (등급 {g}) → {dest.relative_to(ROOT)}  남은 약 {left/60:.0f}분")


def _is_v1(p):
    """v1(수묵, 256x256 불투명) 아이콘이면 True → v2로 덮어씀."""
    try:
        im = Image.open(p)
        return im.size != (OUT_SIZE, OUT_SIZE) or im.mode != "RGBA"
    except Exception:
        return True


if __name__ == "__main__":
    main()
