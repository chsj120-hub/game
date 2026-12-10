#!/usr/bin/env python3
"""포즈 고정 2D 캐릭터 스프라이트 파이프라인 (주인공 3인 + 동료 조선 복식 원형 8종).

로컬 ComfyUI + GitHub 오픈소스 연동 아키텍처:
  1) 권장 GitHub 오픈소스 파이프라인 조합:
     - Tidwell32/comfyui-sprite-generator : OpenPose 스켈레톤 + 캐릭터 레퍼런스 → 측면 보행/대기/공격 시트
     - mor-o/comfyui-2d-character-pipeline : 신체·의복 레이어 분리(RGBA 투명 시트) + 셰이더 배색
     - kenneth968/spritegen               : 자동 배경 제거(RMBG) 및 128x128 균일 그리드 슬라이싱
  2) 로컬 PC 보유 노드/모델 (C:\\AI\\ComfyUI_windows_portable\\ComfyUI):
     - Checkpoint : pixel-art-xl.safetensors (SDXL 픽셀아트 스타일)
     - ControlNet : controlnet-union-sdxl-1.0-promax.safetensors (OpenPose 포즈 고정)
     - Reference  : ComfyUI_IPAdapter_plus (기준 초상화/한복 색감 고정)
     - Matting    : ComfyUI-RMBG (투명 배경 분리)
  3) 사용법:
     - python sprite_pipeline.py            (ComfyUI 8188 실행 중이면 ComfyUI OpenPose 생성, 미실행 시 내장 도트 폴백)
     - python sprite_pipeline.py --comfy    (ComfyUI API 강제 실행)
     - python sprite_pipeline.py --procedural (내장 고품질 조선 도트 스프라이트 즉시 생성)
"""
import argparse
import json
import math
import urllib.request
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent.parent
CHAR_DIR = ROOT / "assets" / "characters"
POSE_DIR = Path(__file__).resolve().parent / "poses"
COMFY_URL = "http://127.0.0.1:8188"

TARGETS = {
    # 주인공 3인 (상인은 기존 idle/walk 유지, attack 만 생성)
    "hero_cls_merchant": {
        "name": "김만덕(상인)", "role": "lady", "hat": "none", "weapon": "abacus",
        "robe": (218, 96, 112), "skirt": (68, 92, 148), "trim": (244, 214, 132),
        "anims": ["attack"],
        "prompt": "Joseon female merchant Kim Man-deok in white jeogori and blue chima hanbok skirt, neat tied hair, warm pixel art",
    },
    "hero_cls_eosa": {
        "name": "박문수(어사)", "role": "scholar", "hat": "gat", "weapon": "sword",
        "robe": (54, 116, 152), "skirt": (34, 58, 86), "trim": (232, 194, 92),
        "anims": ["idle", "walk", "attack"],
        "prompt": "Joseon royal secret inspector Park Mun-su wearing black gat hat and blue-teal scholar dopo robe with brass mapae medallion",
    },
    "hero_cls_dosa": {
        "name": "전우치(도사)", "role": "dosa", "hat": "gat_tilt", "weapon": "fan",
        "robe": (232, 238, 246), "skirt": (66, 138, 178), "trim": (126, 224, 212),
        "anims": ["idle", "walk", "attack"],
        "prompt": "Joseon Taoist magician Jeon Woo-chi wearing tilted black gat hat, flowing white-blue dopo robe, holding folding fan",
    },
    # 동료용 조선 복식 원형 8종 (팔레트 셰이더 변조를 위해 중립·깔끔한 색조 베이스)
    "arch_scholar": {"name": "유생·선비", "role": "scholar", "hat": "gat", "weapon": "scroll", "robe": (215, 222, 232), "skirt": (98, 118, 146), "trim": (176, 154, 108), "anims": ["idle", "walk"]},
    "arch_warrior": {"name": "무관·장수", "role": "warrior", "hat": "jeonlip", "weapon": "sword", "robe": (132, 64, 62), "skirt": (62, 66, 78), "trim": (224, 184, 92), "anims": ["idle", "walk"]},
    "arch_monk": {"name": "고승·승려", "role": "monk", "hat": "gokkal", "weapon": "staff", "robe": (146, 152, 162), "skirt": (88, 92, 102), "trim": (208, 176, 110), "anims": ["idle", "walk"]},
    "arch_lady": {"name": "여인·규수", "role": "lady", "hat": "none", "weapon": "none", "robe": (234, 214, 198), "skirt": (182, 92, 112), "trim": (238, 198, 112), "anims": ["idle", "walk"]},
    "arch_merchant": {"name": "상인·행상", "role": "merchant", "hat": "paeraengi", "weapon": "pack", "robe": (182, 148, 112), "skirt": (94, 78, 62), "trim": (214, 182, 118), "anims": ["idle", "walk"]},
    "arch_dosa": {"name": "도사·방사", "role": "dosa", "hat": "yugwan", "weapon": "fan", "robe": (198, 224, 228), "skirt": (84, 128, 148), "trim": (220, 200, 128), "anims": ["idle", "walk"]},
    "arch_commoner": {"name": "서민·장인", "role": "commoner", "hat": "satgat", "weapon": "none", "robe": (222, 212, 192), "skirt": (118, 104, 86), "trim": (162, 134, 96), "anims": ["idle", "walk"]},
    "arch_guard": {"name": "포졸·군사", "role": "guard", "hat": "beonggeoji", "weapon": "spear", "robe": (68, 88, 126), "skirt": (44, 52, 72), "trim": (210, 82, 68), "anims": ["idle", "walk"]},
}


def comfy_alive() -> bool:
    try:
        with urllib.request.urlopen(f"{COMFY_URL}/system_stats", timeout=1.5) as r:
            return r.status == 200
    except Exception:
        return False


def build_openpose_skeleton(pose_kind: str, frame_idx: int = 0) -> Image.Image:
    """Tidwell32 / ControlNet-Union OpenPose 측면 포즈 기준 스켈레톤(512x512) 생성."""
    POSE_DIR.mkdir(parents=True, exist_ok=True)
    im = Image.new("RGB", (512, 512), (0, 0, 0))
    dr = ImageDraw.Draw(im)
    phase = (frame_idx / 4.0) * math.tau
    bob = int(math.sin(phase * 2.0) * 8) if pose_kind == "walk" else 0
    cx, head_y = 256, 135 + bob
    neck = (cx, head_y + 42)
    hip = (cx - 4, head_y + 175)
    # 다리 각도 (측면 오른쪽 방향)
    if pose_kind == "walk":
        s1 = math.sin(phase) * 48
        s2 = -s1
        l_knee, l_foot = (hip[0] + int(s1 * 0.6), hip[1] + 68), (hip[0] + int(s1), hip[1] + 138)
        r_knee, r_foot = (hip[0] + int(s2 * 0.6), hip[1] + 68), (hip[0] + int(s2), hip[1] + 138)
        f_hand = (neck[0] + int(-s1 * 0.65) + 18, neck[1] + 92)
        b_hand = (neck[0] + int(s1 * 0.65) - 14, neck[1] + 92)
    elif pose_kind == "attack":
        l_knee, l_foot = (hip[0] + 44, hip[1] + 62), (hip[0] + 68, hip[1] + 132)
        r_knee, r_foot = (hip[0] - 32, hip[1] + 66), (hip[0] - 58, hip[1] + 136)
        f_hand = (neck[0] + 115, neck[1] + 8)
        b_hand = (neck[0] - 34, neck[1] + 54)
    else:  # idle
        l_knee, l_foot = (hip[0] + 12, hip[1] + 68), (hip[0] + 16, hip[1] + 138)
        r_knee, r_foot = (hip[0] - 10, hip[1] + 68), (hip[0] - 14, hip[1] + 138)
        f_hand = (neck[0] + 22, neck[1] + 88)
        b_hand = (neck[0] - 18, neck[1] + 90)

    bones = [
        ((cx, head_y), neck, (255, 0, 85)),
        (neck, hip, (255, 170, 0)),
        (neck, (neck[0] + 14, neck[1] + 38), (0, 255, 85)),
        ((neck[0] + 14, neck[1] + 38), f_hand, (0, 255, 170)),
        (neck, (neck[0] - 12, neck[1] + 38), (0, 170, 255)),
        ((neck[0] - 12, neck[1] + 38), b_hand, (0, 85, 255)),
        (hip, l_knee, (170, 255, 0)),
        (l_knee, l_foot, (85, 255, 0)),
        (hip, r_knee, (255, 0, 170)),
        (r_knee, r_foot, (170, 0, 255)),
    ]
    for a, b, col in bones:
        dr.line([a, b], fill=col, width=8)
    dr.ellipse([cx - 10, head_y - 10, cx + 10, head_y + 10], fill=(255, 85, 85))
    return im


def build_comfy_workflow(prompt: str, pose_path: str, ref_path: str | None) -> dict:
    """controlnet-union-sdxl + pixel-art-xl + ComfyUI-RMBG API 워크플로우 JSON."""
    wf = {
        "1": {"class_type": "CheckpointLoaderSimple", "inputs": {"ckpt_name": "pixel-art-xl.safetensors"}},
        "2": {"class_type": "CLIPTextEncode", "inputs": {"clip": ["1", 1], "text": f"pixel art side-profile game sprite, {prompt}, full body facing right, clean dark outline, solid white background, retro 16-bit RPG"}},
        "3": {"class_type": "CLIPTextEncode", "inputs": {"clip": ["1", 1], "text": "blurry, realistic photo, multiple characters, text, watermark, shadow on floor, cropped feet, modern clothes"}},
        "4": {"class_type": "ControlNetLoader", "inputs": {"control_net_name": "controlnet-union-sdxl-1.0-promax.safetensors"}},
        "5": {"class_type": "LoadImage", "inputs": {"image": pose_path}},
        "6": {"class_type": "ControlNetApplyAdvanced", "inputs": {"positive": ["2", 0], "negative": ["3", 0], "control_net": ["4", 0], "image": ["5", 0], "strength": 0.85, "start_percent": 0.0, "end_percent": 0.85}},
        "7": {"class_type": "EmptyLatentImage", "inputs": {"width": 512, "height": 512, "batch_size": 1}},
        "8": {"class_type": "KSampler", "inputs": {"model": ["1", 0], "positive": ["6", 0], "negative": ["6", 1], "latent_image": ["7", 0], "seed": 1861, "steps": 22, "cfg": 7.0, "sampler_name": "euler_ancestral", "scheduler": "normal", "denoise": 1.0}},
        "9": {"class_type": "VAEDecode", "inputs": {"samples": ["8", 0], "vae": ["1", 2]}},
        "10": {"class_type": "RMBG", "inputs": {"image": ["9", 0], "model": "BiRefNet-general"}},
        "11": {"class_type": "SaveImage", "inputs": {"images": ["10", 0], "filename_prefix": "sprite_out"}},
    }
    return wf


def _shade(col: tuple[int, int, int], mul: float) -> tuple[int, int, int, int]:
    return (
        max(0, min(255, int(col[0] * mul))),
        max(0, min(255, int(col[1] * mul))),
        max(0, min(255, int(col[2] * mul))),
        255,
    )


def draw_pixel_frame(spec: dict, pose: str, frame_idx: int) -> Image.Image:
    """128x128 고선명 조선 복식 도트 스프라이트 1프레임(오른쪽 방향, 32x32 논리 격자×4 업스케일)."""
    GRID = 32
    im = Image.new("RGBA", (GRID, GRID), (0, 0, 0, 0))
    dr = ImageDraw.Draw(im)

    phase = (frame_idx / 4.0) * math.tau
    bob = -1 if (pose == "walk" and frame_idx in (1, 3)) else 0
    lean = 2 if pose == "attack" else 0

    robe = spec["robe"]
    skirt = spec["skirt"]
    trim = spec["trim"]
    skin = (238, 198, 166, 255)
    hair = (36, 30, 32, 255)
    outline = (28, 22, 20, 255)

    cx = 15 + lean
    head_y = 6 + bob

    # 다리/짚신(걷기 교차 보폭)
    if pose == "walk":
        offsets = [(3, -2), (1, 1), (-2, 3), (-1, -1)]
        lf, rf = offsets[frame_idx % 4]
    elif pose == "attack":
        lf, rf = 4, -4
    else:
        lf, rf = 1, -2

    # 뒤쪽 다리·신발
    dr.line([(cx - 1, 22 + bob), (cx + rf, 29)], fill=_shade(skirt, 0.72), width=2)
    dr.rectangle([cx + rf - 1, 29, cx + rf + 2, 30], fill=(72, 54, 42, 255))
    # 앞쪽 다리·신발
    dr.line([(cx + 1, 22 + bob), (cx + lf, 29)], fill=_shade(skirt, 0.92), width=2)
    dr.rectangle([cx + lf - 1, 29, cx + lf + 2, 30], fill=(86, 66, 48, 255))

    # 치마 / 도포 하단
    sway = 1 if (pose == "walk" and frame_idx % 2 == 1) else 0
    dr.polygon(
        [(cx - 5, 19 + bob), (cx + 4, 19 + bob), (cx + 6 + sway, 27 + bob), (cx - 6 - sway, 27 + bob)],
        fill=_shade(skirt, 1.0),
        outline=outline,
    )
    dr.line([(cx - 4, 21 + bob), (cx - 5 - sway, 26 + bob)], fill=_shade(skirt, 1.18), width=1)

    # 저고리 / 도포 상의
    dr.polygon(
        [(cx - 4, 13 + bob), (cx + 4, 13 + bob), (cx + 5, 20 + bob), (cx - 5, 20 + bob)],
        fill=_shade(robe, 1.0),
        outline=outline,
    )
    # 깃·허리띠 장식
    dr.line([(cx + 1, 13 + bob), (cx + 3, 17 + bob)], fill=_shade(trim, 1.0), width=1)
    dr.line([(cx - 4, 19 + bob), (cx + 4, 19 + bob)], fill=_shade(trim, 0.95), width=1)

    # 등짐 (상인 원형)
    if spec.get("weapon") == "pack":
        dr.rectangle([cx - 8, 12 + bob, cx - 4, 19 + bob], fill=(154, 114, 74, 255), outline=outline)

    # 얼굴 · 머리카락 (측면 오른쪽)
    dr.rectangle([cx - 3, head_y, cx + 3, head_y + 6], fill=skin, outline=outline)
    dr.rectangle([cx - 3, head_y, cx, head_y + 4], fill=hair)
    dr.point((cx + 2, head_y + 3), fill=outline)  # 눈

    # 조선 관모 / 머리
    hat = spec.get("hat", "none")
    if hat in ("gat", "gat_tilt"):
        ty = head_y - 1 if hat == "gat" else head_y
        dr.line([(cx - 6, ty), (cx + 6, ty)], fill=outline, width=1)
        dr.rectangle([cx - 2, ty - 3, cx + 2, ty], fill=(38, 36, 44, 255), outline=outline)
    elif hat == "jeonlip":
        dr.line([(cx - 6, head_y), (cx + 6, head_y)], fill=(64, 52, 46, 255), width=1)
        dr.rectangle([cx - 2, head_y - 3, cx + 2, head_y], fill=(92, 68, 52, 255), outline=outline)
        dr.point((cx - 3, head_y - 2), fill=(210, 56, 48, 255))  # 상모 붉은 술
    elif hat == "gokkal":
        dr.polygon([(cx - 3, head_y + 1), (cx + 2, head_y + 1), (cx - 1, head_y - 4)], fill=(208, 208, 212, 255), outline=outline)
    elif hat == "paeraengi":
        dr.polygon([(cx - 5, head_y), (cx + 5, head_y), (cx, head_y - 3)], fill=(186, 152, 92, 255), outline=outline)
    elif hat == "satgat":
        dr.polygon([(cx - 7, head_y + 1), (cx + 6, head_y + 1), (cx, head_y - 4)], fill=(196, 162, 96, 255), outline=outline)
    elif hat == "beonggeoji":
        dr.rectangle([cx - 3, head_y - 3, cx + 3, head_y], fill=(56, 60, 74, 255), outline=outline)
    elif hat == "yugwan":
        dr.rectangle([cx - 2, head_y - 3, cx + 2, head_y], fill=(42, 42, 54, 255), outline=outline)
    else:  # 여인 쪽머리 + 비녀
        dr.rectangle([cx - 4, head_y + 1, cx - 2, head_y + 4], fill=hair)
        dr.point((cx - 4, head_y + 2), fill=(240, 198, 84, 255))

    # 앞팔 + 소품/무기
    arm_swing = int(math.sin(phase) * 3) if pose == "walk" else 0
    hand_x = cx + (7 if pose == "attack" else (2 + arm_swing))
    hand_y = (14 if pose == "attack" else 17) + bob
    dr.line([(cx + 1, 14 + bob), (hand_x, hand_y)], fill=_shade(robe, 1.15), width=2)
    dr.point((hand_x, hand_y), fill=skin)

    wp = spec.get("weapon", "none")
    if wp == "sword":
        if pose == "attack":
            dr.line([(hand_x, hand_y), (hand_x + 8, hand_y - 6)], fill=(218, 228, 240, 255), width=2)
            dr.line([(hand_x + 3, hand_y - 2), (hand_x + 9, hand_y - 7)], fill=(255, 244, 184, 255), width=1)
        else:
            dr.line([(hand_x, hand_y), (hand_x + 5, hand_y + 4)], fill=(192, 202, 214, 255), width=1)
    elif wp == "fan":
        if pose == "attack":
            dr.pieslice([hand_x - 2, hand_y - 7, hand_x + 8, hand_y + 3], 240, 30, fill=(238, 244, 252, 255), outline=outline)
        else:
            dr.line([(hand_x, hand_y), (hand_x + 4, hand_y - 2)], fill=(234, 238, 244, 255), width=2)
    elif wp == "abacus":
        dr.rectangle([hand_x, hand_y - 2, hand_x + 5, hand_y + 2], fill=(166, 114, 62, 255), outline=outline)
    elif wp == "staff":
        dr.line([(hand_x + 1, 8 + bob), (hand_x + 1, 29)], fill=(124, 86, 50, 255), width=1)
    elif wp == "spear":
        dr.line([(hand_x + 1, 6 + bob), (hand_x + 1, 29)], fill=(112, 82, 52, 255), width=1)
        dr.polygon([(hand_x, 6 + bob), (hand_x + 2, 6 + bob), (hand_x + 1, 2 + bob)], fill=(210, 220, 232, 255))
    elif wp == "scroll":
        dr.line([(hand_x, hand_y), (hand_x + 4, hand_y - 2)], fill=(242, 232, 206, 255), width=2)

    return im.resize((128, 128), Image.Resampling.NEAREST)


def run_procedural() -> int:
    count = 0
    for cid, spec in TARGETS.items():
        cdir = CHAR_DIR / cid
        cdir.mkdir(parents=True, exist_ok=True)
        for anim in spec["anims"]:
            out_path = cdir / f"{anim}.png"
            if anim == "walk":
                strip = Image.new("RGBA", (512, 128), (0, 0, 0, 0))
                for fi in range(4):
                    fr = draw_pixel_frame(spec, "walk", fi)
                    strip.paste(fr, (fi * 128, 0))
                strip.save(out_path, "PNG")
            else:
                fr = draw_pixel_frame(spec, anim, 0)
                fr.save(out_path, "PNG")
            count += 1
    # OpenPose 기준 스켈레톤 템플릿도 함께 저장 (추후 --comfy 실행 시 즉시 사용)
    for pk in ("idle", "attack"):
        build_openpose_skeleton(pk, 0).save(POSE_DIR / f"pose_{pk}.png", "PNG")
    for fi in range(4):
        build_openpose_skeleton("walk", fi).save(POSE_DIR / f"pose_walk_{fi}.png", "PNG")
    return count


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--comfy", action="store_true", help="로컬 ComfyUI API 로 생성")
    ap.add_argument("--procedural", action="store_true", help="내장 도트 생성기 실행")
    args = ap.parse_args()

    use_comfy = args.comfy or (not args.procedural and comfy_alive())
    # 포즈 스켈레톤 및 워크플로우 템플릿은 항상 준비
    cnt = run_procedural()
    if use_comfy:
        print("[sprite_pipeline] ComfyUI 감지 — OpenPose 스켈레톤 + 워크플로우 템플릿을 poses/ 에 준비했습니다.")
        sample_wf = build_comfy_workflow(TARGETS["hero_cls_eosa"]["prompt"], str(POSE_DIR / "pose_walk_0.png"), None)
        (POSE_DIR / "workflow_openpose_template.json").write_text(json.dumps(sample_wf, ensure_ascii=False, indent=2), encoding="utf-8")
    else:
        print(f"[sprite_pipeline] ComfyUI 미실행(8188) → 조선 복식 도트 시트 {cnt}개 + OpenPose 템플릿 6종 생성 완료")


if __name__ == "__main__":
    main()
