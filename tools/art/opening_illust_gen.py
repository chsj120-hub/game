#!/usr/bin/env python3
"""1장 개편(소도시 오프닝)용 일러스트 5장 — ChatGPT(Codex). 설치 안 함, 사용자가 보고 고른 뒤 설치.
근거: docs/archive/2026-12-정리/인수인계_1장개편_안티그래비티_2026-12-20.md §4-A

  python tools/art/opening_illust_gen.py --list
  python tools/art/opening_illust_gen.py --all                  없는 시안 전부(하나씩)
  python tools/art/opening_illust_gen.py ill_opening_jinwi_eosa  골라서 다시
결과: assets/_drafts/opening_gpt/<id>.png (16:9) · 한눈에 보는 대조표 _sheet.png
참고 그림: 주인공 초상(assets/portraits/hero_cls_*.png) + 한복 기준 그림. codex exec 는 동시에 하나만.
설치 대상 경로: assets/illust/<id>.png  (data/20_events.json 의 opening_dialogue·ch1 illust 가 가리키는 id 로 교체)
"""
import argparse
import shutil
import subprocess
import sys
import time
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "_drafts" / "opening_gpt"
REFTMP = OUT / "_ref"
GEN = Path.home() / ".codex" / "generated_images"
MODEL = "gpt-6.2-sol"
HEAD = "Use your image generation tool to make exactly ONE image. Do not run shell commands, do not read, write, save or copy any file.\n"
STYLE = ("Style: clean line art, vivid cel shading, bright saturated palette, warm storybook-like Korean mobile RPG event illustration, wide 16:9 landscape, full-bleed, "
         "characters recognisable from the attached portraits (same faces, hair, outfits). "
         "All clothing must be historically authentic Joseon-era Korean hanbok (jeogori, chima, baji, durumagi, gat or manggeon). "
         "Absolutely no kimono, obi, hakama, no Chinese hanfu, no Japanese lanterns or roofs. No text, no letters, no frame, no UI.\n")

# id -> (참고 초상들, 장면 설명)
SHEETS = {
    # 2026-12-20 김만덕 시작지를 서귀포→조천으로 옮김: 아래 두 장이 새 판(조천 포구). 옛 서귀포 판은 아래 항목
    "ill_opening_jocheon_mandeok": (["hero_cls_merchant", "ill_opening_seogwipo_mandeok"],
        "Same characters and the same art style as the attached second image (Kim Man-deok and the braided helper girl Bok-sun with the tangerine basket), but a NEW location: early morning at Jocheon harbour on the north-east coast of Jeju island. "
        "Instead of a waterfall, show a calm stone-walled harbour with a small old Joseon beacon/watch pavilion on a black volcanic rock headland (Yeondae), wooden fishing and cargo boats with simple sails moored along a basalt quay, "
        "stacks of horsehair bundles, dried seaweed and fish baskets, thatched houses with stone-wall lanes, far Mt. Halla on the horizon. "
        "Kim Man-deok tightens her bundle strap and looks along the coastal road toward the west (Jeju-mok) with quiet resolve while Bok-sun points ahead with the basket."),
    "ill_opening_jocheon_hardship": (["hero_cls_merchant"],
        "Jocheon harbour quay on Jeju in the afternoon: mainland merchants (men in durumagi and gat or manggeon) haggle hard over bundles of Jeju horsehair and dried seaweed beside moored wooden boats, paying far too little, "
        "while worn Jeju islanders (women in plain jeogori and chima, men in rough work clothes) stand dejected. In the foreground Kim Man-deok watches quietly with a clenched fist on her ledger, a small determined look in her eyes."),
    "ill_opening_seogwipo_mandeok": (["hero_cls_merchant"],
        "Early morning light at the small Seogwipo fishing harbour on Jeju island: a modest harbour market with fish baskets and haenyeo divers' gear, calm blue sea, black volcanic stone walls. "
        "Kim Man-deok, the young woman merchant (white jeogori, navy chima, orange apron, low bun with binyeo), tightens her bundle strap and looks toward the road north with quiet resolve, "
        "while her cheerful young helper Bok-sun (simple jeogori and chima, hair in a braid) holds up a small abacus beside her."),
    "ill_opening_jinwi_eosa": (["hero_cls_eosa"],
        "Courtyard of a small county office (Jinwi-hyeon) in Joseon Gyeonggi: low tiled-roof government buildings, a stone-paved yard, rice sacks. "
        "The young secret royal inspector Bak Mun-su (young scholar-official in a pale-blue dopo, black gat hat), poring over an open grain ledger on a low desk, finds a wrong figure and raises his eyebrow, "
        "while a nervous clerk (ajeon in a plain gray jeogori and a small black hat) fidgets beside him. Morning sun, subtle tension."),
    "ill_opening_yeongcheon_dosa": (["hero_cls_dosa"],
        "A misty village entrance at Yeongcheon in Gyeongsang before dawn: thatched houses, a well, drifting fog, mountains behind. "
        "The young Taoist trickster Jeon U-chi (brown vest over a cream jeogori, a red sash, a folding fan, a gourd at the hip, topknot with a headband) stands with a village elder (old villager in a white durumagi with a long staff) "
        "who points toward the sky over Gyeongju where a faint strange glow appears; U-chi grins with curiosity."),
    "ill_opening_mandeok_hardship": (["hero_cls_merchant"],
        "Seogwipo harbour in the afternoon: mainland merchants (men in durumagi and gat or manggeon) haggle hard over bundles of Jeju horsehair and dried seaweed, paying far too little, "
        "while worn Jeju islanders (women in plain jeogori and chima, men in rough work clothes) stand dejected. In the foreground Kim Man-deok watches quietly with a clenched fist on her ledger, a small determined look in her eyes."),
    "ill_opening_mandeok_resolve": (["hero_cls_merchant"],
        "A modest Jeju thatched-roof room at night: warm oil lamp light, Kim Man-deok (white jeogori, low bun with binyeo) writes the first line in a new ledger with a brush while an abacus and a bundle of goods sit beside her; "
        "her helper Bok-sun (braid, simple jeogori and chima) sleeps sitting against the wall with a blanket. Through the paper window a faint blue dawn. Hopeful, intimate mood."),
    "ill_opening_eosa_road": (["hero_cls_eosa"],
        "A dusty dirt road at dusk in Gyeonggi heading north toward Suwon Hwaseong fortress seen far away: a line of ox carts and A-frame jige carriers with grain sacks that look thin and half empty, "
        "a few rice grains spilled on the road, worried farmers in white clothes. In the foreground Bak Mun-su (pale-blue dopo, black gat) kneels and picks up a few grains, frowning."),
    "ill_opening_eosa_resolve": (["hero_cls_eosa"],
        "Evening on the hill road north of Jinwi-hyeon: Bak Mun-su (pale-blue dopo, black gat hat) tucks the folded grain ledger into the chest of his coat and looks north along the road toward distant glowing fortress walls, "
        "sunset sky orange and violet, his coat hem blowing in the wind, a small bundle on his back. Resolute, cinematic mood."),
    "ill_opening_dosa_omen": (["hero_cls_dosa"],
        "A night scene over the Yeongcheon village: villagers in white clothes stand in the yard with torches looking at the south-eastern sky where a strange pale-green glow flickers over Gyeongju; "
        "steam rises from a village well; Jeon U-chi (brown vest, red sash, topknot with headband) squats at the well and touches the lukewarm water with a puzzled grin. Mysterious mood."),
    "ill_opening_dosa_master": (["hero_cls_dosa"],
        "A dim mountain hermitage room by candlelight: Jeon U-chi (brown vest, red sash, topknot with a headband, gourd at hip) holds up his late master's old yellow talisman scroll whose red-ink writing has turned pale and cracked, "
        "a folding fan and a brush beside him, incense smoke curling. His expression is serious for once; faint golden light leaks from the talisman."),
    "ill_ch1_eosa_yongjusa": (["hero_cls_eosa"],
        "Inside the main hall (daeungjeon) of Yongjusa Buddhist temple: polished wooden floor, painted wooden beams, a golden Buddha statue in the back, incense smoke. "
        "Bak Mun-su (young inspector in a pale-blue dopo) kneels at the centre and unrolls a corvee labour register whose names are smudged out with black ink; "
        "an old monk (gray robe, shaved head, prayer beads) and a young post-station runner (yeokjol in a short navy jacket and straw hat) look on gravely."),
    "ill_ch1_dosa_seokguram": (["hero_cls_dosa"],
        "The entrance of Seokguram grotto on Mt. Tohamsan after the mist lifts: a stone-built corridor leading to a granite cave shrine, pine trees, soft golden dawn light. "
        "Jeon U-chi (brown vest, red sash, topknot with headband) crouches and redraws a faded yellow talisman with a brush on a rock, "
        "while a wary mountain hunter (sanposu in a fur-trimmed vest, a flintlock musket on his back) keeps watch beside him."),
}


def snapshot():
    return set(GEN.glob("*/*.png")) if GEN.exists() else set()


def ref_png(rid: str, heroes):
    REFTMP.mkdir(parents=True, exist_ok=True)
    out = []
    for h in heroes:
        src = ROOT / "assets" / "portraits" / f"{h}.png"
        if not src.exists():
            src = ROOT / "assets" / "illust" / f"{h}.png"
        if not src.exists():
            continue
        im = Image.open(src).convert("RGBA")
        bg = Image.new("RGB", im.size, (255, 255, 255))
        bg.paste(im, mask=im.getchannel("A"))
        bg.thumbnail((768, 768))
        p = REFTMP / f"{h}.png"
        bg.save(p)
        out.append(p)
    return out


def make(rid: str) -> bool:
    heroes, scene = SHEETS[rid]
    refs = ref_png(rid, heroes)
    prompt = HEAD + "Draw: " + scene + "\n" + STYLE
    cmd = ["codex", "exec", "--skip-git-repo-check", "-m", MODEL]
    for r in refs:
        cmd += ["-i", str(r)]
    cmd += ["-"]
    dest = OUT / f"{rid}.png"
    for attempt in (1, 2):
        before = snapshot()
        t0 = time.time()
        subprocess.run(cmd, input=prompt, text=True, encoding="utf-8", timeout=600,
                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, shell=(sys.platform == "win32"))
        new = sorted(snapshot() - before, key=lambda p: p.stat().st_mtime)
        if new:
            OUT.mkdir(parents=True, exist_ok=True)
            Image.open(new[-1]).convert("RGB").resize((1920, 1080), Image.LANCZOS).save(dest)
            print(f"ok {rid} {time.time() - t0:.0f}s", flush=True)
            return True
        print(f"x {rid} 시도{attempt} 실패 {time.time() - t0:.0f}s", flush=True)
    return False


def sheet():
    ims = [(k, Image.open(OUT / f"{k}.png")) for k in SHEETS if (OUT / f"{k}.png").exists()]
    if not ims:
        return
    tw, th = 640, 360
    cols = 2
    rows = (len(ims) + cols - 1) // cols
    sh = Image.new("RGB", (tw * cols, th * rows), (200, 190, 170))
    for i, (_, im) in enumerate(ims):
        sh.paste(im.resize((tw, th)), ((i % cols) * tw, (i // cols) * th))
    sh.save(OUT / "_sheet.png")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("ids", nargs="*")
    ap.add_argument("--all", action="store_true")
    ap.add_argument("--list", action="store_true")
    a = ap.parse_args()
    if a.list:
        for k in SHEETS:
            print(k, "완료" if (OUT / f"{k}.png").exists() else "없음")
        return
    ids = a.ids or ([k for k in SHEETS if not (OUT / f"{k}.png").exists()] if a.all else [])
    if not ids:
        print("--all 또는 id 를 주세요")
        return
    ok = sum(make(i) for i in ids)
    sheet()
    print(f"끝: 성공 {ok} · 실패 {len(ids) - ok}", flush=True)


if __name__ == "__main__":
    main()
