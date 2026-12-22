#!/usr/bin/env python3
"""도감(유산·유물) 일러스트 생성기 — 금관(her_n084)·해례본(her_013) 화풍 통일.

안전한 저작권(Public Domain · CC0 · 공공누리 제1유형) 참고 사진만을 입력으로 사용하여
1) 3D 유물·석탑·금동관(mode=3d): FLUX.2 Klein 4B ReferenceLatent 편집 모드로 한지 크림(#FAF4E6) 배경 위 깔끔한 먹선·셀 셰이딩 일러스트화
2) 족자·어진·고서화(mode=scroll): 원판 고증의 왜곡 없이 족자 표구 틀 안에 조화 합성
3) 고서 선장본(mode=book): her_013(해례본) 화풍의 열린 전통 오침안정법 선장본 일러스트 위에 원판 서책 면 합성
4) 실록 책첩(mode=volumes): 현대 도서관 스티커를 한지 질감으로 정제하고 배경을 #FAF4E6 크림 한지로 조화시켜 실물 한자 서명 100% 보존

사용 예:
  python tools/art/codex_heritage_gen.py --list
  python tools/art/codex_heritage_gen.py
"""
import argparse
import io
import json
import sys
import tempfile
from pathlib import Path

for _s in (sys.stdout, sys.stderr):
    try:
        _s.reconfigure(encoding="utf-8")
    except Exception:
        pass

from PIL import Image, ImageDraw, ImageEnhance, ImageFilter

sys.path.insert(0, str(Path(__file__).resolve().parent))
from comfy_batch import Comfy  # noqa: E402

ROOT = Path(__file__).resolve().parents[2]
HERITAGE_DIR = ROOT / "assets" / "codex" / "heritage"
DEFAULT_REVIEW_DIR = ROOT.parent / "영상_검토" / "유물샘플"
DEFAULT_MANIFEST = ROOT.parent / "참고사진" / "유물" / "manifest.json"

PARCHMENT_RGB = (250, 244, 230)  # #FAF4E6 (her_n084·her_013 공통 배경 톤)

ITEMS = {
    "her_n062": {
        "mode": "3d_img2img",
        "denoise": 0.58,
        "steps": 6,
        "crop": (0.08, 0.18, 0.92, 0.94),
        "strip_light": True,
        "prompt": (
            "Detailed clean 2D Korean historical encyclopedia illustration matching cel-shaded ink lineart style, "
            "the exact Baekje Naju Sinchon-ri gilt-bronze crown with conical inner cap, floral tree-shaped upright ornaments, "
            "turquoise glass beads and dangling leaf spangles, rich aged bronze and gold patina, "
            "resting neatly on a small dark walnut wooden display base, "
            "isolated centered object on clean uniform warm cream parchment #FAF4E6 background, "
            "crisp dark brown ink outlines, soft warm studio drop shadow beneath base, no text, no frame"
        ),
    },
    "her_n123": {
        "mode": "3d",
        "steps": 6,
        "crop": (0.06, 0.04, 0.96, 0.96),
        "strip_dark": True,
        "prompt": (
            "Redraw the pair of Baekje King Muryeong golden diadem crown ornaments from the reference image as a clean 2D Korean "
            "historical encyclopedia illustration with crisp dark ink outlines and vivid cel-shaded burnished gold, keeping the exact "
            "openwork flame motifs, lotus blossoms and fine engraved golden filigree symmetrical pair, completely isolated and "
            "centered on a flat seamless solid warm cream parchment #FAF4E6 background with gentle soft shadow behind them, "
            "no dark background, no rectangle, no cloth, no frame, no text"
        ),
    },
    "her_012": {
        "mode": "3d",
        "steps": 6,
        "crop": (0.12, 0.14, 0.90, 0.90),
        "strip_dark": False,
        "prompt": (
            "Redraw the Gaya Confederacy gilt-bronze crown from Goryeong Jisandong shown in the reference image as a clean 2D Korean "
            "historical encyclopedia illustration with crisp dark brown ink outlines and warm cel shading, keeping its graceful "
            "curved feather-shaped uprights, studded headband and dangling leaf spangles resting on a dark circular walnut wood stand, "
            "completely isolated and centered on a flat seamless solid warm cream parchment #FAF4E6 background with a soft ground "
            "shadow under the wooden stand, no museum wall, no acrylic disc, no rectangle frame, no text"
        ),
    },
    "her_119": {
        "mode": "3d",
        "steps": 6,
        "crop": (0.34, 0.09, 0.65, 0.81),
        "strip_dark": False,
        "prompt": (
            "Redraw only the Baekje Jeongnimsa Five-Story Stone Pagoda monument from the reference image in balanced three-quarter "
            "view as a clean 2D Korean historical encyclopedia illustration with crisp dark ink outlines and warm cel-shaded weathered "
            "pale granite stone and subtle moss on its square plinth base, completely isolated and centered on a flat seamless solid "
            "warm cream parchment #FAF4E6 background with a soft ground shadow under the stone plinth, remove all sky, fences, trees, "
            "and surrounding buildings, no rectangle box, no frame, no text"
        ),
    },
    "her_n104": {
        "mode": "scroll",
        "mount_color": (58, 72, 92),
        "border_gold": (188, 156, 92),
        "trim_px": 0,
    },
    "her_n213": {
        "mode": "scroll",
        "mount_color": (122, 114, 92),
        "border_gold": (182, 152, 98),
        "trim_px": 14,  # 박물관 원본 바깥 흰 띠 제거
    },
    "her_n148": {
        "mode": "book",
        "cover_color": (146, 108, 62),  # 짙은 황토·송진 한지 표지
    },
    "her_n209": {
        "mode": "volumes",
    },
}


def build_klein_ref_graph(uploaded_name: str, prompt: str, seed: int, steps: int = 6) -> dict:
    """FLUX.2 Klein 4B ReferenceLatent 편집 워크플로우 생성."""
    return {
        "1": {"class_type": "UNETLoader", "inputs": {"unet_name": "flux-2-klein-4b-fp8.safetensors", "weight_dtype": "default"}},
        "2": {"class_type": "CLIPLoader", "inputs": {"clip_name": "qwen_3_4b_fp8_mixed.safetensors", "type": "flux2", "device": "default"}},
        "3": {"class_type": "VAELoader", "inputs": {"vae_name": "flux2-vae.safetensors"}},
        "4": {"class_type": "CLIPTextEncode", "inputs": {"clip": ["2", 0], "text": prompt}},
        "5": {"class_type": "ConditioningZeroOut", "inputs": {"conditioning": ["4", 0]}},
        "6": {"class_type": "LoadImage", "inputs": {"image": uploaded_name}},
        "7": {"class_type": "VAEEncode", "inputs": {"pixels": ["6", 0], "vae": ["3", 0]}},
        "8": {"class_type": "ReferenceLatent", "inputs": {"conditioning": ["4", 0], "latent": ["7", 0]}},
        "9": {"class_type": "CFGGuider", "inputs": {"model": ["1", 0], "positive": ["8", 0], "negative": ["5", 0], "cfg": 1.0}},
        "10": {"class_type": "RandomNoise", "inputs": {"noise_seed": int(seed)}},
        "11": {"class_type": "KSamplerSelect", "inputs": {"sampler_name": "euler"}},
        "12": {"class_type": "Flux2Scheduler", "inputs": {"steps": int(steps), "width": 1024, "height": 1024}},
        "13": {"class_type": "EmptyFlux2LatentImage", "inputs": {"width": 1024, "height": 1024, "batch_size": 1}},
        "14": {"class_type": "SamplerCustomAdvanced", "inputs": {
            "noise": ["10", 0],
            "guider": ["9", 0],
            "sampler": ["11", 0],
            "sigmas": ["12", 0],
            "latent_image": ["13", 0],
        }},
        "15": {"class_type": "VAEDecode", "inputs": {"samples": ["14", 0], "vae": ["3", 0]}},
        "16": {"class_type": "SaveImage", "inputs": {"images": ["15", 0], "filename_prefix": "codex_heritage_ref"}},
    }


def build_klein_img2img_graph(uploaded_name: str, prompt: str, seed: int, steps: int = 6, denoise: float = 0.58) -> dict:
    """FLUX.2 Klein 4B img2img 워크플로우 생성."""
    return {
        "1": {"class_type": "UNETLoader", "inputs": {"unet_name": "flux-2-klein-4b-fp8.safetensors", "weight_dtype": "default"}},
        "2": {"class_type": "CLIPLoader", "inputs": {"clip_name": "qwen_3_4b_fp8_mixed.safetensors", "type": "flux2", "device": "default"}},
        "3": {"class_type": "VAELoader", "inputs": {"vae_name": "flux2-vae.safetensors"}},
        "4": {"class_type": "CLIPTextEncode", "inputs": {"clip": ["2", 0], "text": prompt}},
        "5": {"class_type": "ConditioningZeroOut", "inputs": {"conditioning": ["4", 0]}},
        "6": {"class_type": "LoadImage", "inputs": {"image": uploaded_name}},
        "7": {"class_type": "VAEEncode", "inputs": {"pixels": ["6", 0], "vae": ["3", 0]}},
        "8": {"class_type": "CFGGuider", "inputs": {"model": ["1", 0], "positive": ["4", 0], "negative": ["5", 0], "cfg": 1.0}},
        "9": {"class_type": "RandomNoise", "inputs": {"noise_seed": int(seed)}},
        "10": {"class_type": "KSamplerSelect", "inputs": {"sampler_name": "euler"}},
        "11": {"class_type": "Flux2Scheduler", "inputs": {"steps": int(steps), "width": 1024, "height": 1024}},
        "12": {"class_type": "SplitSigmasDenoise", "inputs": {"sigmas": ["11", 0], "denoise": float(denoise)}},
        "13": {"class_type": "SamplerCustomAdvanced", "inputs": {
            "noise": ["9", 0],
            "guider": ["8", 0],
            "sampler": ["10", 0],
            "sigmas": ["12", 1],
            "latent_image": ["7", 0],
        }},
        "14": {"class_type": "VAEDecode", "inputs": {"samples": ["13", 0], "vae": ["3", 0]}},
        "15": {"class_type": "SaveImage", "inputs": {"images": ["14", 0], "filename_prefix": "codex_heritage_i2i"}},
    }


def prepare_reference_image(src_path: Path, crop_box: tuple[float, float, float, float], strip_dark: bool = False, strip_light: bool = False) -> Path:
    """참고 이미지를 적정 여백의 1024x1024 참조 이미지로 정리."""
    im = Image.open(src_path).convert("RGB")
    w, h = im.size
    x0, y0, x1, y1 = int(w * crop_box[0]), int(h * crop_box[1]), int(w * crop_box[2]), int(h * crop_box[3])
    cropped = im.crop((x0, y0, max(x0 + 16, x1), max(y0 + 16, y1)))
    if strip_dark or strip_light:
        px_data = list(cropped.get_flattened_data())
        cleaned = []
        for r, g, b in px_data:
            mx = max(r, g, b)
            mn = min(r, g, b)
            if strip_dark and mx < 68 and (mx - mn) < 26:
                cleaned.append(PARCHMENT_RGB)
            elif strip_light and mn > 234 and (mx - mn) < 16:
                cleaned.append(PARCHMENT_RGB)
            else:
                cleaned.append((r, g, b))
        cropped.putdata(cleaned)
    canvas = Image.new("RGB", (1024, 1024), PARCHMENT_RGB)
    target = 800
    cw, ch = cropped.size
    scale = min(target / cw, target / ch)
    nw, nh = max(1, int(cw * scale)), max(1, int(ch * scale))
    resized = cropped.resize((nw, nh), Image.Resampling.LANCZOS)
    canvas.paste(resized, ((1024 - nw) // 2, (1024 - nh) // 2))
    tmp = Path(tempfile.gettempdir()) / f"codex_ref_{src_path.stem}.png"
    canvas.save(tmp, format="PNG")
    return tmp


def postprocess_parchment_edge(img_bytes: bytes, out_path: Path) -> None:
    """가장자리 배경 톤을 #FAF4E6으로 균일화."""
    im = Image.open(io.BytesIO(img_bytes)).convert("RGB").resize((1024, 1024), Image.Resampling.LANCZOS)
    # 4모서리 평균 배경색이 #FAF4E6 근처면 그대로 저장하되, 바깥 12px만 부드럽게 #FAF4E6로 블렌딩
    mask = Image.new("L", (1024, 1024), 255)
    d = ImageDraw.Draw(mask)
    for i in range(28):
        val = int(255 * i / 28)
        d.rectangle([i, i, 1023 - i, 1023 - i], outline=val)
    bg = Image.new("RGB", (1024, 1024), PARCHMENT_RGB)
    bg.paste(im, (0, 0), mask)
    bg.save(out_path, format="PNG")


def render_scroll_illustration(src_path: Path, spec: dict, out_path: Path) -> None:
    """고증 회화·어진을 깔끔한 족자 일러스트(1024x1024)로 합성."""
    canvas = Image.new("RGBA", (1024, 1024), (*PARCHMENT_RGB, 255))
    ink = (52, 38, 28, 255)
    wood_dark = (88, 58, 38, 255)
    wood_light = (132, 92, 60, 255)
    mount = (*spec["mount_color"], 255)
    gold = (*spec["border_gold"], 255)

    art = Image.open(src_path).convert("RGB")
    trim = int(spec.get("trim_px", 0))
    if trim > 0 and art.width > trim * 4 and art.height > trim * 4:
        art = art.crop((trim, trim, art.width - trim, art.height - trim))

    aw, ah = art.size
    sc = min(620 / aw, 700 / ah)
    nw, nh = int(aw * sc), int(ah * sc)
    art_resized = ImageEnhance.Color(ImageEnhance.Contrast(art.resize((nw, nh), Image.Resampling.LANCZOS)).enhance(1.04)).enhance(1.05)

    pad_x, pad_top, pad_bot = 46, 56, 68
    scroll_w, scroll_h = nw + pad_x * 2, nh + pad_top + pad_bot
    sx0, sy0 = (1024 - scroll_w) // 2, (1024 - scroll_h) // 2 + 6
    sx1, sy1 = sx0 + scroll_w, sy0 + scroll_h

    shadow = Image.new("RGBA", (1024, 1024), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle([sx0 + 10, sy0 + 14, sx1 + 10, sy1 + 14], radius=6, fill=(45, 32, 20, 48))
    canvas = Image.alpha_composite(canvas, shadow.filter(ImageFilter.GaussianBlur(10)))
    draw = ImageDraw.Draw(canvas)

    mid_x, nail_y = 512, max(24, sy0 - 52)
    draw.line([(mid_x, nail_y), (sx0 + 90, sy0 - 8)], fill=ink, width=4)
    draw.line([(mid_x, nail_y), (sx1 - 90, sy0 - 8)], fill=ink, width=4)
    draw.ellipse([mid_x - 8, nail_y - 8, mid_x + 8, nail_y + 8], fill=(95, 76, 54, 255), outline=ink, width=3)

    draw.rectangle([sx0, sy0, sx1, sy1], fill=mount, outline=ink, width=4)
    ax0, ay0 = sx0 + pad_x, sy0 + pad_top
    ax1, ay1 = ax0 + nw, ay0 + nh
    draw.rectangle([ax0 - 6, ay0 - 6, ax1 + 6, ay1 + 6], fill=gold, outline=ink, width=3)
    canvas.paste(art_resized, (ax0, ay0))
    draw = ImageDraw.Draw(canvas)
    draw.rectangle([ax0, ay0, ax1, ay1], outline=ink, width=2)

    draw.rounded_rectangle([sx0 - 16, sy0 - 14, sx1 + 16, sy0 + 4], radius=6, fill=wood_light, outline=ink, width=3)
    draw.rounded_rectangle([sx0 - 38, sy1 - 6, sx1 + 38, sy1 + 22], radius=12, fill=wood_dark, outline=ink, width=4)
    draw.rounded_rectangle([sx0 - 44, sy1 - 7, sx0 - 18, sy1 + 23], radius=6, fill=(236, 224, 198, 255), outline=ink, width=3)
    draw.rounded_rectangle([sx1 + 18, sy1 - 7, sx1 + 44, sy1 + 23], radius=6, fill=(236, 224, 198, 255), outline=ink, width=3)
    canvas.convert("RGB").save(out_path, format="PNG")


def render_open_book_illustration(src_path: Path, spec: dict, out_path: Path) -> None:
    """직지 등 고서 펼침 장면을 her_013 스타일의 열린 전통 서책 일러스트(1024x1024)로 합성."""
    canvas = Image.new("RGBA", (1024, 1024), (*PARCHMENT_RGB, 255))
    ink = (52, 38, 28, 255)
    cover = (*spec.get("cover_color", (146, 108, 62)), 255)
    page_edge = (224, 206, 174, 255)

    # 책 전체 영역 (단정한 정면+약간 위에서 내려다본 펼친 선장본)
    bx0, by0, bx1, by1 = 92, 212, 932, 812

    shadow = Image.new("RGBA", (1024, 1024), (0, 0, 0, 0))
    ImageDraw.Draw(shadow).rounded_rectangle([bx0 + 10, by0 + 18, bx1 + 14, by1 + 22], radius=10, fill=(45, 32, 20, 56))
    canvas = Image.alpha_composite(canvas, shadow.filter(ImageFilter.GaussianBlur(12)))
    draw = ImageDraw.Draw(canvas)

    # 표지 & 하단 책배 두께
    draw.rounded_rectangle([bx0 - 14, by0 - 10, bx1 + 14, by1 + 22], radius=8, fill=cover, outline=ink, width=4)
    draw.rectangle([bx0 + 4, by1 + 2, bx1 - 4, by1 + 14], fill=page_edge, outline=ink, width=2)

    # 원판 직지 펼침면 크롭 (검정 여백 최소화)
    raw = Image.open(src_path).convert("RGB")
    rw, rh = raw.size
    book_img = raw.crop((int(rw * 0.02), int(rh * 0.02), int(rw * 0.98), int(rh * 0.98)))
    iw, ih = bx1 - bx0, by1 - by0
    book_img = book_img.resize((iw, ih), Image.Resampling.LANCZOS)
    book_img = ImageEnhance.Contrast(book_img).enhance(1.06)
    canvas.paste(book_img, (bx0, by0))

    # 중앙 접힘 음영 + 먹선 외곽 + 좌우 바깥 선장(오침안정법 매듭)
    gutter = Image.new("RGBA", (1024, 1024), (0, 0, 0, 0))
    gdraw = ImageDraw.Draw(gutter)
    mid_x = (bx0 + bx1) // 2
    for dx in range(-18, 19):
        alpha = int(52 * (1.0 - abs(dx) / 19.0))
        gdraw.line([(mid_x + dx, by0), (mid_x + dx, by1)], fill=(38, 26, 18, alpha), width=1)
    canvas = Image.alpha_composite(canvas, gutter)
    draw = ImageDraw.Draw(canvas)
    draw.rectangle([bx0, by0, bx1, by1], outline=ink, width=3)
    draw.line([(mid_x, by0), (mid_x, by1)], fill=ink, width=3)

    canvas.convert("RGB").save(out_path, format="PNG")


def render_volumes_illustration(src_path: Path, out_path: Path) -> None:
    """조선왕조실록(태백산사고본) 원판의 한자 서명·표지 질감을 100% 보존하며 현대 라벨 제거 & #FAF4E6 배경 조화."""
    raw = Image.open(src_path).convert("RGB")
    rw, rh = raw.size
    # 실측된 현대 규장각 도서 라벨 bbox(x: 0.665..0.773, y: 0.755..0.897)를 충분히 덮는 깨끗한 한지 패치 적용
    label_x0, label_y0 = int(rw * 0.655), int(rh * 0.745)
    label_x1, label_y1 = int(rw * 0.782), int(rh * 0.904)
    pw, ph = label_x1 - label_x0, label_y1 - label_y0
    # 바로 위쪽 무늬·서명 없는 빈 한지 표지 영역에서 패치 복제
    sx0 = int(rw * 0.695)
    sy0 = int(rh * 0.560)
    patch = raw.crop((sx0, sy0, sx0 + pw, sy0 + ph))
    patch_mask = Image.new("L", (pw, ph), 255)
    pm_draw = ImageDraw.Draw(patch_mask)
    for i in range(14):
        val = int(255 * (i + 1) / 14)
        pm_draw.rectangle([i, i, pw - 1 - i, ph - 1 - i], outline=val)
    raw.paste(patch, (label_x0, label_y0), patch_mask)

    # 순백(#FFFFFF) 배경을 투명으로 분리하고 #FAF4E6 크림 한지 + 부드러운 그림자 위 배치
    rgba = raw.convert("RGBA")
    px = list(rgba.get_flattened_data())
    new_px = []
    for r, g, b, a in px:
        if r > 243 and g > 243 and b > 243:
            new_px.append((250, 244, 230, 0))
        elif r > 234 and g > 234 and b > 234:
            # 경계부 안티앨리어싱
            lum = (r + g + b) / 3.0
            alpha = max(0, min(255, int(255 * (245.0 - lum) / 12.0)))
            new_px.append((r, g, b, alpha))
        else:
            new_px.append((r, g, b, 255))
    rgba.putdata(new_px)

    canvas = Image.new("RGBA", (1024, 1024), (*PARCHMENT_RGB, 255))
    sc = min(840 / rw, 840 / rh)
    nw, nh = int(rw * sc), int(rh * sc)
    vols = rgba.resize((nw, nh), Image.Resampling.LANCZOS)

    # 그림자 레이어 (alpha mask 기반)
    alpha_ch = vols.split()[3]
    sh_layer = Image.new("RGBA", (1024, 1024), (0, 0, 0, 0))
    dark = Image.new("RGBA", (nw, nh), (45, 32, 20, 62))
    px_x, px_y = (1024 - nw) // 2, (1024 - nh) // 2
    sh_layer.paste(dark, (px_x + 12, px_y + 14), alpha_ch)
    sh_layer = sh_layer.filter(ImageFilter.GaussianBlur(10))

    canvas = Image.alpha_composite(canvas, sh_layer)
    canvas.paste(vols, (px_x, px_y), vols)
    canvas.convert("RGB").save(out_path, format="PNG")


def make_contact_sheet(paths: list[Path], sheet_path: Path) -> None:
    """검수용 모음표 JPG 생성."""
    if not paths:
        return
    cols = min(4, len(paths))
    rows = (len(paths) + cols - 1) // cols
    cell, pad = 420, 22
    sheet = Image.new("RGB", (cols * (cell + pad) + pad, rows * (cell + pad + 34) + pad), (240, 234, 220))
    draw = ImageDraw.Draw(sheet)
    for i, p in enumerate(paths):
        r, c = divmod(i, cols)
        x, y = pad + c * (cell + pad), pad + r * (cell + pad + 34)
        sheet.paste(Image.open(p).convert("RGB").resize((cell, cell), Image.Resampling.LANCZOS), (x, y))
        draw.text((x + 6, y + cell + 8), p.stem, fill=(40, 30, 24))
    sheet.save(sheet_path, quality=92)


def main() -> int:
    ap = argparse.ArgumentParser(description="유산·유물 도감 일러스트 생성기")
    ap.add_argument("--manifest", type=Path, default=DEFAULT_MANIFEST)
    ap.add_argument("--out", type=Path, default=DEFAULT_REVIEW_DIR)
    ap.add_argument("--ids", nargs="*", help="생성할 유물 ID 목록 (생략 시 ITEMS 전체)")
    ap.add_argument("--seed", type=int, default=202614)
    ap.add_argument("--steps", type=int, default=None)
    ap.add_argument("--server", default="auto")
    ap.add_argument("--list", action="store_true")
    args = ap.parse_args()

    if args.list:
        for hid, spec in ITEMS.items():
            print(f"{hid}: mode={spec['mode']} installed={(HERITAGE_DIR / f'{hid}.png').exists()}")
        return 0

    manifest = {e["hid"]: e for e in json.loads(args.manifest.read_text(encoding="utf-8"))}
    targets = args.ids if args.ids else list(ITEMS.keys())
    args.out.mkdir(parents=True, exist_ok=True)

    need_comfy = any(ITEMS[h]["mode"] in ("3d", "3d_img2img") for h in targets if h in ITEMS and h in manifest)
    comfy = Comfy(args.server) if need_comfy else None

    generated: list[Path] = []
    for idx, hid in enumerate(targets):
        spec = ITEMS.get(hid)
        entry = manifest.get(hid)
        if not spec or not entry:
            print(f"[SKIP] {hid}: spec={bool(spec)} manifest={bool(entry)}")
            continue
        src = Path(entry["file"])
        if not src.exists():
            print(f"[SKIP] {hid}: missing photo {src}")
            continue
        out_path = args.out / f"{hid}.png"
        mode = spec["mode"]
        if mode == "scroll":
            print(f"[SCROLL] {hid} ({entry['name']}) -> {out_path.name}")
            render_scroll_illustration(src, spec, out_path)
        elif mode == "book":
            print(f"[BOOK] {hid} ({entry['name']}) -> {out_path.name}")
            render_open_book_illustration(src, spec, out_path)
        elif mode == "volumes":
            print(f"[VOLUMES] {hid} ({entry['name']}) -> {out_path.name}")
            render_volumes_illustration(src, out_path)
        elif mode == "3d_img2img":
            prep = prepare_reference_image(
                src, spec["crop"],
                strip_dark=bool(spec.get("strip_dark", False)),
                strip_light=bool(spec.get("strip_light", False)),
            )
            up_name = comfy.upload(prep, f"{hid}_i2i.png")
            st = args.steps if args.steps is not None else spec["steps"]
            dn = float(spec.get("denoise", 0.58))
            seed = args.seed + idx * 19
            print(f"[3D/I2I] {hid} ({entry['name']}) denoise={dn} steps={st} seed={seed}")
            graph = build_klein_img2img_graph(up_name, spec["prompt"], seed=seed, steps=st, denoise=dn)
            raw = comfy.run(graph, timeout=600)
            postprocess_parchment_edge(raw, out_path)
        else:
            prep = prepare_reference_image(src, spec["crop"], strip_dark=bool(spec.get("strip_dark", False)))
            up_name = comfy.upload(prep, f"{hid}_ref.png")
            st = args.steps if args.steps is not None else spec["steps"]
            seed = args.seed + idx * 19
            print(f"[3D/REFL] {hid} ({entry['name']}) steps={st} seed={seed}")
            graph = build_klein_ref_graph(up_name, spec["prompt"], seed=seed, steps=st)
            raw = comfy.run(graph, timeout=600)
            postprocess_parchment_edge(raw, out_path)
        generated.append(out_path)

    all_paths = [args.out / f"{h}.png" for h in ITEMS if (args.out / f"{h}.png").exists()]
    sheet = args.out / "_모음표_v2.jpg"
    make_contact_sheet(all_paths if all_paths else generated, sheet)
    print(f"완료: {len(generated)}종 생성, 모음표 -> {sheet}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
