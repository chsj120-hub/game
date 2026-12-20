#!/usr/bin/env python3
"""한복 고증 다시 그리기 — ChatGPT(Codex)판. 지금 그림을 참고로 붙여, 구도·인물은 그대로 두고 옷만 조선 한복으로 고쳐 그린다.
대상 목록은 hanbok_candidates.targets() 와 같다(일러스트 + 복식 키 있는 인물 초상, _keep 제외).
결과: assets/_drafts/hanbok_gpt/<illust|portrait>/<id>.png  (본 파일은 건드리지 않음 — 사용자가 고른 뒤 설치)

  python tools/art/hanbok_gpt_gen.py --list                  대상 수·진행 상황
  python tools/art/hanbok_gpt_gen.py ill_x npc_y              골라서(있어도 다시)
  python tools/art/hanbok_gpt_gen.py --kind illust --limit 10  없는 것부터 N장
  python tools/art/hanbok_gpt_gen.py --kind portrait --all     없는 것 전부
codex exec 는 동시에 하나만 돌린다(새 PNG 스냅샷 비교 방식).
"""
import argparse
import shutil
import subprocess
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import hanbok_candidates as H  # noqa: E402
import klein_fill as K  # noqa: E402
from PIL import Image  # noqa: E402

ROOT = K.ROOT
OUT = ROOT / "assets" / "_drafts" / "hanbok_gpt"
REFTMP = OUT / "_ref"
GEN = Path.home() / ".codex" / "generated_images"
MODEL = "gpt-6.2-sol"
HEAD = "Use your image generation tool to make exactly ONE image. Do not run shell commands, do not read, write, save or copy any file.\n"

FIX = (
    "The attached image is the CURRENT artwork. Redraw it as a new image keeping the same characters (face, age, role, pose), the same composition, "
    "setting and colour mood, but correct ALL clothing and hair to historically authentic Joseon-era Korean hanbok. "
    "Women: short jeogori jacket with a white dongjeong collar strip and a goreum ribbon bow, high-waisted full chima skirt, hair in a low jjok bun with binyeo pin or a single braid, no hat. "
    "Men: jeogori, baji trousers tied at the ankles, narrow-sleeved durumagi or dopo overcoat, sangtu topknot with manggeon headband, or a gat hat for scholars; "
    "soldiers wear Joseon military dress (jeollip hat, gap-ot style) not Chinese or Japanese armour. "
    "Absolutely no kimono, obi, hakama, no Chinese hanfu with wide trailing sleeves, no Japanese-style roofs or lanterns. "
    "Style: clean line art, vivid cel shading, bright saturated palette, same as the attached. No text, no letters, no frame, no UI.\n"
)


STYLE = ("Style: clean line art, vivid cel shading, bright saturated palette, game character half-length bust, "
         "friendly smile, same look as a Korean mobile RPG portrait. No text, no letters, no frame, no UI. "
         "Absolutely no kimono, obi, hakama, no Chinese hanfu, no Japanese or Chinese armour, no pleated hakama-like skirt, no polka dots.\n")
# 2차 재작업: 중국풍·일본풍으로 나온 시나리오 주인공 초상 — 참고 그림 없이 복식을 구체적으로 지정
SPEC = {
    "sc_chungcheong_gyebaek": "A Baekje general of the 7th century (Gyebaek): Korean Three Kingdoms style - round-collared knee-length tunic with narrow sleeves and a leather belt, baggy baji trousers, "
        "plain iron lamellar cuirass and a plain iron helmet with a chin strap and a small plume (Baekje/Gaya style, NOT Chinese), short pointed beard, resolute expression.",
    "sc_chungcheong_ondal_star": "A young Goguryeo man (Ondal): Goguryeo mural style - hip-length narrow-sleeved jeogori tunic tied with a sash, baji trousers tucked in boots, "
        "black jeolpung folded cap with two bird feathers, earthy brown and ochre colours, honest cheerful face.",
    "sc_gyeonggi_sejong_hunmin": "Young King Sejong in a Joseon king's red gonryongpo robe with round collar, a gold dragon roundel on the chest and shoulders, wearing the black ikseongwan winged crown hat, "
        "kind scholarly face, holding a small book (Hunminjeongeum).",
    "sc_gyeongsang_jinju_nongae": "A Joseon officer at the Jinju fortress, 1592: black jeonnip felt hat with a red plume, navy jeonbok long sleeveless vest over a red narrow-sleeved dongdal-i jacket, "
        "baji trousers, a hwando sword at the hip, brave expression.",
    "sc_jeolla_myeongryang_12ships": "A Joseon naval commander, 1597: black jeonnip hat with a red plume, dark-blue gunbok military coat with narrow sleeves (dongdal-i) and a red lining, a wide sash, a hwando sword, determined calm face.",
    "sc_hamgyeong_kimjongseo_6jin": "A Joseon northern frontier general: fur-trimmed warm jeonnip hat, navy jeonbok vest over a thick padded jeogori, leather boots, a bow case on the back, stern but kind face.",
    "sc_gyeongsang_manpasik": "A young Silla Hwarang (aristocratic youth) holding a bamboo flute (Manpasikjeok): simple pale green round-collar tunic with narrow sleeves and a belt, baji trousers, "
        "topknot with a decorated headband, gentle bright face.",
    "sc_jeolla_gyeonhwon": "Gyeonhwon, founder of Later Baekje (9th century): dark brown round-collar knee-length tunic with a leather belt and a plain iron lamellar vest, baji trousers, topknot, strong ambitious face, "
        "plain Korean Three Kingdoms look without any Chinese embroidery.",
    "sc_nation_baekdu_halla": "A Joseon mountain traveler: white durumagi overcoat over a white jeogori and baji, black cho-rip straw hat, a bamboo walking staff and a small gourd at the waist, cheerful face.",
    "sc_nation_jangbogo_empire": "Jang Bogo, Unified Silla maritime merchant-general (9th century): round-collar dark blue knee-length tunic, a brown leather vest armour, belt, baji trousers, headband, sea-going confident face.",
    "sc_nation_tongsinsa": "A Joseon Tongsinsa envoy official: dark-blue danryeong round-collar official robe with a belt and the black sat winged official hat (samo), holding a rolled letter, polite proud face.",
    "sc_gangwon_daedong_dongui": "A Joseon scholar-physician: black gat hat with a beaded string, light mint-green dopo overcoat tied with a dark goreum ribbon over a white jeogori, holding a medicine book and a ginseng root, kind clever face.",
    "sc_gangwon_saimdang_yulgok": "A young Joseon scholar (Yulgok): black gat hat with a beaded string, pale green dopo overcoat with dark ribbon ties over white jeogori, holding a brush and a small book, calm bright face.",
    "sc_hwanghae_simcheong_filial": "A Joseon girl (Sim Cheong): yellow jeogori with a red goreum ribbon bow and white dongjeong collar, red high-waisted full chima skirt, a long black braid with a red daenggi ribbon, gentle dutiful smile.",
    "sc_jeju_mandeok": "Kim Mandeok, a Joseon-era woman merchant of Jeju: white jeogori with a dark red goreum ribbon, navy chima skirt with an orange apron, hair in a low jjok bun with a wooden binyeo pin, holding a wooden abacus and a ledger, humble warm smile.",
    "sc_nation_joun_sea_loop": "A Joseon sea-trade woman merchant: white jeogori with a navy goreum ribbon, navy chima with an orange work apron, low jjok bun hair with a binyeo pin, holding an abacus and a small ledger, calm smile.",
    "sc_uiju_imsangok": "Im Sang-ok, a Joseon ginseng merchant of Uiju: beige hemp jeogori and baji with a durumagi, a wide bamboo paeraengi straw hat, a wooden A-frame jige carrier on the back, holding a ginseng root, shrewd friendly face.",
    "sc_nation_dokdo_anyongbok": "Ahn Yong-bok, a Joseon fisherman: green sleeveless jeonbok vest over a plain jeogori with baji rolled up, a woven bamboo satgat hat, holding a long bamboo pole, cheerful brave smile.",
    "sc_pyeongan_eulji_salsu": "Goguryeo general Eulji Mundeok at the Salsu river: Goguryeo mural style - narrow-sleeved knee-length tunic in dark red and brown, leather belt, baji, "
        "Goguryeo iron helmet with a feather, a spear, clever resolute face.",
}


def snapshot():
    return set(GEN.glob("*/*.png")) if GEN.exists() else set()


def ref_png(kind, rid, path):
    cur = ROOT / path.replace("res://", "")
    if not cur.exists():
        return None
    REFTMP.mkdir(parents=True, exist_ok=True)
    out = REFTMP / f"{rid}.png"
    im = Image.open(cur).convert("RGBA")
    bg = Image.new("RGB", im.size, (255, 255, 255))
    bg.paste(im, mask=im.getchannel("A"))
    bg.thumbnail((1024, 1024))
    bg.save(out)
    return out


def prompt_for(kind, base):
    extra = (" Output format: 16:9 landscape, full-bleed." if kind == "illust"
             else " Output format: single character half-length bust, 4:5 portrait, plain flat white background for cutout, no shadow.")
    # 기존 프롬프트(내용 설명)는 그대로 살리되 한복 안내가 덧붙은 꼬리는 FIX 가 대신한다
    scene = base.split(". High-quality mobile game")[0].split(", high-quality mobile game")[0]
    return HEAD + FIX + "What the picture shows (for reference): " + scene + "." + extra


def make(kind, rid, path, base):
    out = OUT / kind / f"{rid}.png"
    ref = None if rid in SPEC else ref_png(kind, rid, path)
    prompt = (HEAD + "Draw: " + SPEC[rid] + " Output format: single character half-length bust, 4:5 portrait, plain flat white background for cutout, no shadow. " + STYLE
              if rid in SPEC else prompt_for(kind, base))
    cmd = ["codex", "exec", "--skip-git-repo-check", "-m", MODEL]
    if ref:
        cmd += ["-i", str(ref)]
    cmd += ["-"]
    for attempt in (1, 2):
        before = snapshot()
        t0 = time.time()
        subprocess.run(cmd, input=prompt, text=True, encoding="utf-8", timeout=600,
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, shell=(sys.platform == "win32"))
        new = sorted(snapshot() - before, key=lambda p: p.stat().st_mtime)
        if new:
            out.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy(new[-1], out)
            print(f"ok {rid} {time.time() - t0:.0f}s", flush=True)
            return True
        print(f"x {rid} 시도{attempt} 실패 {time.time() - t0:.0f}s", flush=True)
    return False


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("ids", nargs="*")
    ap.add_argument("--kind", choices=["illust", "portrait"])
    ap.add_argument("--limit", type=int, default=0)
    ap.add_argument("--all", action="store_true")
    ap.add_argument("--list", action="store_true")
    a = ap.parse_args()
    rows = [r for r in H.targets(("illust", "portrait")) if r[1] not in K.KEEP]
    if a.kind:
        rows = [r for r in rows if r[0] == a.kind]
    done = lambda r: (OUT / r[0] / f"{r[1]}.png").exists()
    if a.list:
        for k in ("illust", "portrait"):
            sub = [r for r in rows if r[0] == k]
            print(k, len(sub), "완료", sum(done(r) for r in sub))
        return
    if a.ids:
        rows = [r for r in rows if r[1] in a.ids]
    else:
        rows = [r for r in rows if not done(r)]
        if a.limit:
            rows = rows[:a.limit]
        elif not a.all:
            print("--limit N 또는 --all 또는 id 를 주세요")
            return
    ok = fail = 0
    for kind, rid, path, base in rows:
        if make(kind, rid, path, base):
            ok += 1
        else:
            fail += 1
    print(f"끝: 성공 {ok} · 실패 {fail}", flush=True)


if __name__ == "__main__":
    main()
