"""photos.txt 의 국립중앙박물관 유리건판 사진을 e뮤지엄에서 받아 검은 테두리를 잘라 도감용으로 줄인다.
    python tools/heritage/photos.py [저장 폴더]     # 기본 assets/codex/photos. 이미 있는 사진은 건너뛴다
photos.txt: 게임 id|소장품 번호|설명 글|돌릴 각도(시계 방향, 없으면 0)|시대(대한제국·일제강점기)|더 자를 폭(왼,위,오른,아래 %)
받은 뒤에는 Godot 에서 --import 를 한 번 돌리고 apply_links.py 로 35_museum.json 을 다시 만든다."""
import io, os, sys, time, urllib.request
from concurrent.futures import ThreadPoolExecutor
import numpy as np
from PIL import Image
sys.dont_write_bytecode = True
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import emuseum as E

OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "..", "..", "assets", "codex", "photos")
SIDE = 1000
IMPORT = "[remap]\n\nimporter=\"texture\"\ntype=\"CompressedTexture2D\"\n\n[params]\n\ncompress/mode=1\ncompress/lossy_quality=0.75\nmipmaps/generate=false\n"


def rows():
    for l in open(os.path.join(HERE, "photos.txt"), encoding="utf-8"):
        if l.strip() and l[0] != "#":
            yield l.rstrip("\n").split("|")


def crop(im):
    """바깥 12% 안에서 검은 테두리·종이 여백·번호표가 끝나는 줄을 찾아 자른다"""
    a = np.asarray(im.convert("L").resize((400, 400)), dtype=float)
    cut = []
    for m in (a.T, a.T[::-1], a, a[::-1]):  # 왼 · 오른 · 위 · 아래
        edge = [i for i in range(48) if np.median(m[i]) < 26]
        cut.append((edge[-1] + 3 if edge else 4) / 400)
    w, h = im.size
    return im.crop((int(w * cut[0]), int(h * cut[2]), int(w * (1 - cut[1])), int(h * (1 - cut[3]))))


def make(r):
    f = os.path.join(OUT, r[1] + ".jpg")  # 같은 사진을 쓰는 유산은 파일 하나를 나누어 쓴다
    if os.path.exists(f):
        return ""
    err = ""
    for t in range(3):
        try:
            d = E.call("detail", id="PS" + r[1])["list"][0]
            q = urllib.request.Request(d["imgUri"].replace("http://", "https://"), headers={"User-Agent": "Mozilla/5.0"})
            im = Image.open(io.BytesIO(urllib.request.urlopen(q, timeout=25).read())).convert("L")
            im = crop(im)
            if int(r[3] or 0):
                im = im.rotate(-int(r[3]), expand=True)
            if len(r) > 5:
                c, (w, h) = [float(x) / 100 for x in r[5].split(",")], im.size
                im = im.crop((int(w * c[0]), int(h * c[1]), int(w * (1 - c[2])), int(h * (1 - c[3]))))
            im.thumbnail((SIDE, SIDE), Image.LANCZOS)
            im.save(f, quality=80, optimize=True)
            if not os.path.exists(f + ".import"):
                open(f + ".import", "w", encoding="utf-8", newline="\n").write(IMPORT)
            return ""
        except Exception as e:
            err = type(e).__name__  # 주소에 인증키가 들어 있어 내용은 찍지 않는다
            time.sleep(1)
    return "%s 받지 못함 (%s)" % (r[0], err)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    R = list({r[1]: r for r in rows()}.values())
    with ThreadPoolExecutor(4) as ex:
        bad = [x for x in ex.map(make, R) if x]
    have = [f for f in (os.path.join(OUT, r[1] + ".jpg") for r in R) if os.path.exists(f)]
    print("사진 %d장 / 목록 %d줄 · %.1f MB · API %d번" % (len(have), len(R), sum(map(os.path.getsize, have)) / 1e6, E.calls), bad)
