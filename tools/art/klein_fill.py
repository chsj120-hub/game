#!/usr/bin/env python3
"""빈 에셋 채우기 — ASSET_MANIFEST 에서 파일이 없는 항목을 FLUX.2 Klein 4B(로컬 ComfyUI)로 만든다.

프롬프트: assets/prompts/*.csv 의 prompt 칸(gen_asset_manifest 가 만든 것, 앵커 화풍 문구 포함)
순서(우선순위): illust(퀘스트·시나리오 하이라이트) → portrait(새 동료·시나리오 주인공·적) → minigame(유산 퍼즐 원본)
              → parallax(권역 배경 중경·근경) → icon(장비·특산 → 유산)
후처리: portrait·icon·parallax 는 BiRefNet 으로 배경 제거(투명), icon 은 128 Nearest 축소.

  python tools/art/klein_fill.py --status                 종류별 빈 개수
  python tools/art/klein_fill.py --test 2                 종류마다 2장씩 시험 → assets/_drafts/klein/ (본 파일 안 건드림)
  python tools/art/klein_fill.py                          전부(우선순위 순, 이미 있으면 건너뜀)
  python tools/art/klein_fill.py --kinds portrait illust  일부 종류만
  python tools/art/klein_fill.py --after-ollama           Ollama 대사 배치가 끝나길 기다렸다가 모델을 내리고 시작(GPU 8GB 공유)
"""
import argparse
import csv
import hashlib
import io
import json
import subprocess
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from comfy_batch import Comfy  # noqa: E402
from PIL import Image  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
MANIFEST = ROOT / "assets" / "ASSET_MANIFEST.json"
PROMPTS = ROOT / "assets" / "prompts"
DRAFT = ROOT / "assets" / "_drafts" / "klein"
LOG = ROOT / "assets" / "_drafts" / "klein_fill.log"

# 종류 → (생성 크기, 저장 크기, 배경 제거 모델 또는 None)
KIND = {
    "illust": ((1920, 1088), (1920, 1080), None),
    "scene": ((1536, 864), (1920, 1080), None),
    "portrait": ((832, 1040), (640, 800), "BiRefNet_toonout"),
    "minigame": ((1024, 1024), (1024, 1024), None),
    "parallax": ((1920, 720), (1920, 720), "BiRefNet-general"),
    "icon": ((1024, 1024), (128, 128), "BiRefNet_toonout"),
}
ORDER = list(KIND)
EXTRA = {   # 종류별 덧붙임(앵커와 맞추기·잘라내기 쉽게)
    "portrait": " Single character only, full upper body, plain flat white background.",
    "parallax": " Foreground layer only: the top 40 percent is empty plain white sky, scenery fills the bottom.",
    "icon": " Single object centered, plain flat white background, no ground shadow, no text, no letters.",
}


def g_klein(prompt, w, h, seed, rmbg=None):
    g = {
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
    }
    img = ["12", 0]
    if rmbg:
        g["14"] = {"class_type": "BiRefNetRMBG", "inputs": {"image": img, "model": rmbg, "background": "Alpha",
                                                           "sensitivity": 1.0, "mask_blur": 0, "mask_offset": 0,
                                                           "invert_output": False, "refine_foreground": True, "unload_model": False}}
        img = ["14", 0]
    g["13"] = {"class_type": "SaveImage", "inputs": {"images": img, "filename_prefix": "klein_fill"}}
    return g


OVERRIDE = ROOT / "assets" / "prompts" / "v2" / "klein_subject_override.json"
STYLE = {   # 덮어쓴 주제에 붙이는 화풍(앵커: 밝은 셀 채색 일러스트)
    "minigame": "Bright high-quality mobile game illustration, clean line art and vivid cel shading, saturated sky blue, green, navy and orange palette, "
                "flat frontal composition filling the whole square frame, even lighting, no people, no text, no letters.",
    "portrait": "High-quality mobile game boss illustration, clean line art and vivid cel shading, bright saturated colors, "
                "single creature, plain flat white background.",
    "icon": "Cute high-resolution pixel art game item icon, crisp clean pixels like an upscaled 64x64 sprite, bold dark outline, "
            "bright saturated colors with soft two-step shading, single object centered, plain flat white background, no text, no letters, no face.",
    "illust": "High-quality mobile game story event illustration, clean line art and vivid cel shading, bright saturated palette, "
              "cinematic wide composition, set in pre-modern Korea, people wear traditional Korean clothing as described, "
              "authentic Korean hanbok only: women in short cropped jeogori jackets with a white collar strip and a goreum ribbon bow at the chest "
              "over high-waisted voluminous floor-length chima skirts; men in jeogori, wide baji trousers tied at the ankles and narrow-sleeved overcoats; "
              "men with hair in a sangtu topknot under a manggeon headband or a hat, women with a low jjok bun and binyeo hairpin or a single long braid, no short modern haircuts; "
              "draw only the people described, no extra people, no hats on women; no kimono, no obi belt, no Chinese hanfu wide sleeves, "
              "strictly pre-modern Joseon setting: no electric poles, no glass windows, no railways, no signboards with letters, no bicycles, no modern objects, "
              "only a few figures in focus, no modern clothing, no suits, no Western armor, no modern buildings, "
              "no text, no letters, no speech bubbles, no frames, no UI.",
    "illust_still": "High-quality mobile game story event illustration, clean line art and vivid cel shading, bright saturated palette, "
                    "cinematic wide 16:9 atmospheric composition in pre-modern Joseon-era Korea, NO PEOPLE, no human figures, "
                    "focus strictly on authentic traditional Korean cultural artifacts, folk props, seasonal customs, wooden architecture and nature scenery, "
                    "no modern objects, no text, no letters, no calligraphy, no speech bubbles, no UI, borderless full-bleed.",
    "scene": "Clean wide architectural landscape illustration, crisp line art and vivid cel shading, bright saturated palette, "
             "eye-level establishing shot in pre-modern Joseon-era Korea, open ground or stone courtyard in the foreground, "
             "authentic traditional Korean hanok wood and curved grey tiled-roof architecture, peaceful nature and clear sky, "
             "borderless full-bleed scenery extending cleanly to every edge.",
}
KEEP = set(json.loads(OVERRIDE.read_text(encoding="utf-8")).get("_keep", [])) if OVERRIDE.exists() else set()   # 사람이 고른 그림 — --redo-override 에서도 안 건드림
OVERRIDDEN = set()   # 영어 주제로 덮어쓴 path — --redo-override 대상


def prompts():
    out = {}
    ov = json.loads(OVERRIDE.read_text(encoding="utf-8")) if OVERRIDE.exists() else {}
    for f in PROMPTS.glob("*.csv"):
        with f.open(encoding="utf-8-sig") as fh:
            for r in csv.DictReader(fh):
                if r.get("path") and r.get("prompt"):
                    out[r["path"]] = r["prompt"]
                    sub = (ov.get(r.get("kind", "")) or {}).get(r.get("id", ""))
                    if sub:
                        style_key = r["kind"]
                        if style_key == "illust" and str(r.get("id", "")).startswith(
                            ("ill_sesi_", "ill_exp_cluster_", "ill_heritage_obj_", "ill_craft_", "ill_yasa_")
                        ):
                            style_key = "illust_still"
                        out[r["path"]] = f"{sub}. {STYLE.get(style_key, '')}"
                        OVERRIDDEN.add(r["path"])
    return out


def icon_rank(path):
    """아이콘 안에서도 장비·특산(새 아이템) 먼저, 유산 아이콘은 뒤로"""
    return 1 if "/heritage/" in path else 0


def todo(kinds, redo=False):
    m = json.loads(MANIFEST.read_text(encoding="utf-8"))
    pr = prompts()
    rows, noprompt = [], []
    for a in m["assets"]:
        k = a["kind"]
        if k not in kinds:
            continue
        p = ROOT / a["path"].replace("res://", "")
        if p.exists() and not (redo and a["path"] in OVERRIDDEN and p.stem not in KEEP):
            continue
        if a["path"] not in pr:
            noprompt.append(a["path"])
            continue
        rows.append((ORDER.index(k), icon_rank(a["path"]) if k == "icon" else 0, a["path"], k, pr[a["path"]]))
    rows.sort()
    return [r[2:] for r in rows], noprompt


def finish(raw, kind, out):
    im = Image.open(io.BytesIO(raw))
    gen, size, rmbg = KIND[kind]
    if kind == "icon":
        im = im.convert("RGBA")
        bb = im.getchannel("A").point(lambda v: 255 if v > 24 else 0).getbbox()
        if bb:
            im = im.crop(bb)
        side = max(im.size)
        sq = Image.new("RGBA", (side + side // 8, side + side // 8), (0, 0, 0, 0))
        sq.paste(im, ((sq.width - im.width) // 2, (sq.height - im.height) // 2))
        im = sq.resize(size, Image.NEAREST)
    elif kind == "illust":
        im = im.convert("RGB").crop((0, 4, 1920, 1084))
    else:
        im = im.convert("RGBA" if rmbg else "RGB")
        if im.size != size:
            im = im.resize(size, Image.LANCZOS)
    out.parent.mkdir(parents=True, exist_ok=True)
    im.save(out)


def wait_ollama():
    def busy():
        r = subprocess.run(["powershell", "-NoProfile", "-Command",
                            "(Get-CimInstance Win32_Process -Filter \"Name='python.exe'\" | Where-Object { $_.CommandLine -like '*ollama_dialogue.py*batch*' }).Count"],
                           capture_output=True, text=True)
        return (r.stdout.strip() or "0") != "0"
    if busy():
        print("Ollama 대사 배치가 끝나길 기다리는 중…", flush=True)
        while busy():
            time.sleep(60)
    try:   # GPU 메모리 비우기
        ps = subprocess.run(["ollama", "ps"], capture_output=True, text=True).stdout.splitlines()[1:]
        for line in ps:
            if line.split():
                subprocess.run(["ollama", "stop", line.split()[0]], capture_output=True)
    except FileNotFoundError:
        pass


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--kinds", nargs="*", default=ORDER)
    ap.add_argument("--status", action="store_true")
    ap.add_argument("--test", type=int, default=0, help="종류마다 N장 시험 → assets/_drafts/klein/")
    ap.add_argument("--limit", type=int, default=0)
    ap.add_argument("--after-ollama", action="store_true")
    ap.add_argument("--redo-override", action="store_true", help="영어 주제(klein_subject_override.json)가 있는 항목은 파일이 있어도 다시 만듦")
    a = ap.parse_args()
    rows, noprompt = todo(set(a.kinds), a.redo_override)
    if a.status or not rows:
        from collections import Counter
        print("빈 에셋(프롬프트 있음):", dict(Counter(k for _, k, _ in rows)), "· 프롬프트 없음", len(noprompt))
        return
    if a.test:
        seen, pick = {}, []
        for r in rows:
            if seen.get(r[1], 0) < a.test:
                seen[r[1]] = seen.get(r[1], 0) + 1
                pick.append(r)
        rows = pick
    if a.limit:
        rows = rows[:a.limit]
    if a.after_ollama:
        wait_ollama()
    c = Comfy("http://127.0.0.1:8188")
    LOG.parent.mkdir(parents=True, exist_ok=True)
    t_all, ok, fail = time.time(), 0, 0
    for i, (path, kind, prompt) in enumerate(rows, 1):
        rel = path.replace("res://", "")
        out = (DRAFT / rel.replace("assets/", "")) if a.test else ROOT / rel
        if out.exists() and not (a.redo_override and path in OVERRIDDEN and out.stem not in KEEP):
            continue
        (w, h), _, rmbg = KIND[kind]
        seed = int(hashlib.md5(rel.encode()).hexdigest()[:8], 16)
        t = time.time()
        try:
            raw = c.run(g_klein(prompt + EXTRA.get(kind, ""), w, h, seed, rmbg))
            finish(raw, kind, out)
            ok += 1
            msg = f"✓ {kind:<9} {rel}  {time.time() - t:.0f}s"
        except Exception as e:
            fail += 1
            msg = f"✗ {kind:<9} {rel}  {e}"[:300]
        line = f"[{i}/{len(rows)}] {msg}"
        print(line, flush=True)
        with LOG.open("a", encoding="utf-8") as fh:
            fh.write(time.strftime("%H:%M:%S ") + line + "\n")
    print(f"끝: 성공 {ok} · 실패 {fail} · {(time.time() - t_all) / 60:.0f}분" + (f" → {DRAFT}" if a.test else ""))
    if noprompt:
        print(f"프롬프트 없음 {len(noprompt)}건(예: {noprompt[0]}) — gen_asset_manifest/prompt CSV 확인")


if __name__ == "__main__":
    main()
