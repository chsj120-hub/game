#!/usr/bin/env python3
"""17개 권역 패럴랙스 far.png 상단 하늘을 비파괴 분리해 far_skyfree.png(RGBA) 생성.

- 원본 far.png 는 그대로 보존.
- 상단(y=0) 가장자리 색 분포를 샘플링한 뒤 4방향 BFS flood-fill 로 하늘 연결 영역만 추출.
- 경계에 5px 수직 소프트 페더링 적용, 알파 비율(12%~75%) 검증.
"""
from collections import deque
from pathlib import Path
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent.parent
PAR_DIR = ROOT / "assets" / "parallax"


def extract_sky_free(src: Path, dst: Path) -> float:
    im = Image.open(src).convert("RGBA")
    arr = np.array(im, dtype=np.uint8)
    h, w, _ = arr.shape
    rgb = arr[:, :, :3].astype(np.int16)

    # 상단 6줄 중앙값·표준편차 및 좌우 상단 샘플로 하늘 기준색 추정
    top_strip = rgb[:6, :, :]
    top_med = np.median(top_strip, axis=(0, 1))
    # 픽셀별 상단 하늘 색과의 색차 (맨 위 40%에서는 조금 더 관대하게, 아래로 갈수록 엄격)
    diff_top = np.linalg.norm(rgb.astype(np.float32) - top_med.astype(np.float32), axis=2)

    # 밝고 채도 낮은 하늘·구름 계열 판정: 명도 높거나 top_med 와 색차 작음
    max_c = rgb.max(axis=2)
    min_c = rgb.min(axis=2)
    sat = (max_c - min_c).astype(np.float32)
    lum = (0.299 * rgb[:, :, 0] + 0.587 * rgb[:, :, 1] + 0.114 * rgb[:, :, 2]).astype(np.float32)

    # 최대 하늘 하한선: 화면 하단 땅(y > 68% 이후)은 산맥/지평선 아래이므로 하늘 확장 금지
    max_sky_y = int(h * 0.68)

    # BFS flood-fill 시작점: y=0 전체 (top_med 와 지나치게 동떨어진 어두운 나무/바위 기둥 제외)
    sky = np.zeros((h, w), dtype=bool)
    q = deque()
    for x in range(w):
        if diff_top[0, x] <= 68.0 or lum[0, x] >= 165.0:
            sky[0, x] = True
            q.append((0, x))

    # 위에서 아래로 색상 변화가 급격히 커지는 에지(산 능선) 차단
    grad_y = np.zeros((h, w), dtype=np.float32)
    grad_y[1:, :] = np.linalg.norm((rgb[1:, :] - rgb[:-1, :]).astype(np.float32), axis=2)

    while q:
        y, x = q.popleft()
        cur = rgb[y, x]
        for ny, nx in ((y + 1, x), (y - 1, x), (y, x + 1), (y, x - 1)):
            if ny < 0 or ny >= max_sky_y or nx < 0 or nx >= w or sky[ny, nx]:
                continue
            # 인접 픽셀과 급격한 어두워짐/채색 경계면 정지 (산맥/지붕 실루엣 보호)
            step_d = float(np.linalg.norm((rgb[ny, nx] - cur).astype(np.float32)))
            # 하늘은 보통 위쪽 평균색과 가깝거나, 구름처럼 밝고 저채도임
            is_cloud_like = (lum[ny, nx] >= 150.0 and sat[ny, nx] <= 65.0)
            y_frac = float(ny) / float(max_sky_y)
            max_top_d = 82.0 - 24.0 * y_frac
            if step_d <= 28.0 and (diff_top[ny, nx] <= max_top_d or is_cloud_like) and lum[ny, nx] >= 95.0:
                sky[ny, nx] = True
                q.append((ny, nx))

    # 1차 알파 마스크 생성 (하늘=0, 지형=255)
    alpha = np.where(sky, 0.0, 255.0).astype(np.float32)

    # 수직 5px 소프트 페더링 (산맥 상단 능선이 자연스럽게 비치도록)
    feather = alpha.copy()
    for dy in range(1, 6):
        shifted = np.vstack([np.zeros((dy, w), dtype=np.float32), alpha[:-dy, :]])
        weight = 1.0 - (dy / 6.0)
        feather = np.minimum(feather, alpha * (1.0 - weight * 0.45) + shifted * (weight * 0.45))

    # y=0..4 최상단은 확실히 투명화
    feather[:3, :] = 0.0
    arr[:, :, 3] = np.clip(feather, 0, 255).astype(np.uint8)

    out_im = Image.fromarray(arr, mode="RGBA")
    out_im.save(dst, "PNG")
    transparent_ratio = float(np.mean(arr[:, :, 3] < 32))
    return transparent_ratio


def main():
    dirs = sorted(p for p in PAR_DIR.glob("map_*") if p.is_dir())
    ok = 0
    for d in dirs:
        src = d / "far.png"
        if not src.exists():
            continue
        dst = d / "far_skyfree.png"
        ratio = extract_sky_free(src, dst)
        status = "OK" if 0.12 <= ratio <= 0.78 else "WARN"
        if status == "OK":
            ok += 1
        print(f"  {d.name}: far_skyfree.png sky_alpha={ratio*100:.1f}% [{status}]")
    print(f"[split_parallax_sky] {ok}/{len(dirs)} 완료")


if __name__ == "__main__":
    main()
