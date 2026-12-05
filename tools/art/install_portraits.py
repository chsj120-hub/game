"""타임리 일러스트(assets/concept/timely/<이름>_vN.png) → 게임 초상(투명 배경·여백 정리·높이 1400).
  cp_*, npc_*  → assets/portraits/<이름>.png
  boss_en_*    → assets/portraits/boss/en_*.png
사용:
  python tools/art/install_portraits.py                 # 아직 게임 초상이 없는 이름만 v1 으로 설치
  python tools/art/install_portraits.py cp_c03:v2 ...   # 지정한 버전으로 설치(있어도 덮어씀)
"""
import sys
from pathlib import Path

from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "assets" / "concept" / "timely"
OUT = ROOT / "assets" / "portraits"
H = 1400


def cutout(im: Image.Image, tol: int = 42) -> Image.Image:
    """가장자리에서 이어진 흰 배경만 투명하게(인물 안의 흰 옷은 남김). 경계 1px 부드럽게"""
    im = im.convert("RGBA")
    w, h = im.size
    px = im.load()
    corners = [px[3, 3], px[w - 4, 3], px[3, h - 4], px[w - 4, h - 4]]
    bg = tuple(sum(c[i] for c in corners) // 4 for i in range(3))
    mask = Image.new("L", (w, h), 255)
    mp = mask.load()
    seen = bytearray(w * h)
    stack = [(x, y) for x in range(w) for y in (0, h - 1)] + [(x, y) for y in range(h) for x in (0, w - 1)]
    while stack:
        x, y = stack.pop()
        i = y * w + x
        if seen[i]:
            continue
        seen[i] = 1
        c = px[x, y]
        if abs(c[0] - bg[0]) + abs(c[1] - bg[1]) + abs(c[2] - bg[2]) > tol:
            continue
        mp[x, y] = 0
        if x > 0: stack.append((x - 1, y))
        if x < w - 1: stack.append((x + 1, y))
        if y > 0: stack.append((x, y - 1))
        if y < h - 1: stack.append((x, y + 1))
    mask = mask.filter(ImageFilter.MinFilter(3)).filter(ImageFilter.GaussianBlur(0.8))
    im.putalpha(mask)
    return im


def target(name: str) -> Path | None:
    if name.startswith("cutin_"):
        return None  # 보스 컷인은 배경 포함 → scenes/boss/ (따로 처리)
    if name.startswith("cpx_"):
        return OUT / "battle" / ("cp_" + name[len("cpx_"):] + ".png")
    if name.startswith("herox_"):
        return OUT / "battle" / ("hero_" + name[len("herox_"):] + ".png")
    if name.startswith("hero_mandeok_") or name.startswith("npc_guide_"):
        return OUT / "expr" / (name + ".png")
    if name.startswith("boss_"):
        return OUT / "boss" / (name[len("boss_"):] + ".png")
    return OUT / (name + ".png")


def install(name: str, ver: str = "v1", force: bool = False) -> str:
    src = SRC / f"{name}_{ver}.png"
    dst = target(name)
    if dst is None:
        return f"건너뜀(컷인) {name}"
    if not src.exists():
        return f"없음 {src.name}"
    if dst.exists() and not force:
        return f"건너뜀(이미 있음) {dst.relative_to(ROOT)}"
    im = cutout(Image.open(src))
    bbox = im.getchannel("A").getbbox() or (0, 0, *im.size)
    im = im.crop(bbox)
    im = im.resize((max(1, round(im.size[0] * H / im.size[1])), H), Image.LANCZOS)
    dst.parent.mkdir(parents=True, exist_ok=True)
    im.save(dst)
    return f"설치 {dst.relative_to(ROOT)} ← {src.name} {im.size}"


def main():
    args = sys.argv[1:]
    if args:
        for a in args:
            n, _, v = a.partition(":")
            print(install(n, v or "v1", force=True))
        return
    names = sorted({p.stem.rsplit("_v", 1)[0] for p in SRC.glob("*_v*.png")})
    for n in names:
        print(install(n))


if __name__ == "__main__":
    main()
