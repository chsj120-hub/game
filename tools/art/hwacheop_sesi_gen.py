#!/usr/bin/env python3
"""풍속 화첩 14장 + 24절기 중 그림 없는 18절기를 Codex(ChatGPT 이미지)로 만든다.

결과는 초안 폴더에만 저장(게임 폴더는 건드리지 않음):
  assets/_drafts/hwacheop_chatgpt/<hc_id>.png        (3:2 가로, 화첩)
  assets/_drafts/sesi_chatgpt/<ill_sesi_...>.png     (16:9, 절기 삽화)
  python tools/art/hwacheop_sesi_gen.py                  없는 것 전부
  python tools/art/hwacheop_sesi_gen.py hc_ssireum ill_sesi_ipchun_chop   고른 것만(있어도 다시)
Codex exec 는 파일을 못 쓰므로 ~/.codex/generated_images 에 새로 생긴 PNG 를 가져온다.
"""
import shutil
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
GEN = Path.home() / ".codex" / "generated_images"
OUT_HC = ROOT / "assets" / "_drafts" / "hwacheop_chatgpt"
OUT_SESI = ROOT / "assets" / "_drafts" / "sesi_chatgpt"
MODEL = "gpt-6.2-sol"

HEAD = "Use your image generation tool to make exactly ONE image. Do not run shell commands, do not read, write, save or copy any file.\n"

HC_STYLE = ("Style: a Joseon-dynasty genre painting album leaf, ink brush outlines with soft muted mineral pigments on warm aged cream hanji paper, "
            "sparse empty background as in real Korean genre paintings, authentic Joseon clothing and architecture only (not Japanese, not Chinese), "
            "all figures fully clothed in traditional hanbok, men with topknots and horsehair hats or headbands, women with braided or low-bun hair. "
            "Landscape 3:2 composition filling the whole frame, no border, no frame, no text, no letters, no calligraphy, no seal stamps, no signature.")
HC = {
    "hc_ssireum": "Kim Hongdo style 'Ssireum' (Korean wrestling): two wrestlers grappling in the center of a ring of seated spectators in the countryside, a young candy seller and a few shoes lying on the ground, relaxed everyday atmosphere.",
    "hc_seodang": "Kim Hongdo style 'Seodang' (village school): a young boy sobbing while covering his face after being scolded, the teacher in a black gat seated with a calm smile, classmates giggling on a wooden floor, a thatched school building.",
    "hc_mudong": "Kim Hongdo style 'Mudong' (dancing boy): a boy in a colorful robe dancing on a drummer's shoulders with long sleeves swaying, a seated band around him playing a large drum, piri flute, daegeum and haegeum, with a rolled bamboo mat behind.",
    "hc_daejang": "Kim Hongdo style 'Daejanggan' (blacksmith workshop): three smiths hammering a glowing iron on an anvil, a man working a bellows, a boy sitting by, a rustic thatched forge.",
    "hc_jumak": "Kim Hongdo style 'Jumak' (roadside tavern): a woman ladling soup, men eating at a low table, travelers resting, a kettle on a stove and straw sandals hanging by a thatched tavern.",
    "hc_ppallae": "Kim Hongdo style 'Ppallaeteo' (washing place by a stream): village women beating laundry on flat rocks by a stream, one carrying a basin on her head, a man peeking shyly from behind a rock on the hill.",
    "hc_nongeori": "Kim Hongdo style 'Nonggalyi' (ploughing): a farmer guiding an ox pulling a plough through a spring paddy, a young man resting under a tree, a woman bringing a meal on her head.",
    "hc_tajak": "Kim Hongdo style 'Tajak' (threshing): farmers beating rice sheaves on a log, a landowner lounging with a long pipe on a straw mat nearby, a thatched barn behind.",
    "hc_narutbae": "Kim Hongdo style 'Narutbae' (ferry boat): a ferry crossing a river with passengers, a boatman poling at the stern, a horse and merchants aboard, steep bank and pines behind.",
    "hc_danohpungjeong": "Shin Yunbok style 'Danoh Pungjeong' (Dano festival): young women in colorful short-jeogori hanbok washing their hair and relaxing by a mountain stream, one on a swing hung from a tree, two young monks peeking out from behind rocks on the hill. Modest and fully clothed.",
    "hc_wolhajeongin": "Shin Yunbok style 'Wolha Jeongin' (lovers under the moon): a night scene with a large crescent moon, a young gentleman holding a lantern and a young woman in a cheongsa-like head covering meeting by a tiled wall, delicate colors, deep blue night. Modest and fully clothed.",
    "hc_juyucheonggang": "Shin Yunbok style 'Juyu Cheonggang' (boating on the clear river): gentlemen in gats and a gisaeng in a boat on a calm river, one playing the geomungo, a boatman poling, willow and rock bank, blue water.",
    "hc_ssanggeomdaemu": "Shin Yunbok style 'Ssanggeom Daemu' (twin-sword dance): a gisaeng performing a sword dance with two swords in a government hall courtyard, musicians with a drum and flutes seated at the side, officials watching from the wooden floor.",
    "hc_scenic": "Jeong Seon style true-view landscape of the Geumgang Mountains: tall sharp granite peaks with cloud sea, pines on cliffs, a temple roof among the peaks, bold ink strokes with pale blue and green wash, no people.",
}

SESI_STYLE = ("Style: high-quality mobile game illustration, clean line art and vivid cel shading, bright saturated palette, 16:9 wide cinematic atmospheric composition, "
              "pre-modern Joseon-era Korea, NO PEOPLE, no human figures, authentic traditional Korean cultural objects, folk props, wooden hanok architecture and nature, "
              "no modern objects, no text, no letters, no calligraphy characters, no speech bubbles, no UI, borderless full-bleed.")
SESI = {
    "ill_sesi_ipchun_chop": "Ipchun (start of spring): auspicious red and white paper couplets pasted on a hanok gate pillar and wooden door with abstract brush strokes only, a plum blossom branch in bloom beside it, melting snow at the foot of the wall, early spring light.",
    "ill_sesi_gyeongchip_frog": "Gyeongchip (frogs awake): clear water of a spring rice paddy edge with jelly-like frog egg clusters and a couple of plump green frogs on mud, bare earthen dike, faint green sprouts, a farmer's wooden bucket nearby.",
    "ill_sesi_chunbun_meoseum_songpyeon": "Chunbun, the servants' day: very large pine-needle-steamed songpyeon rice cakes piled on a wooden tray and a straw mat in a farm yard, a straw-bound sack of rice, hoes and an A-frame carrier leaning on a thatched barn, spring sun.",
    "ill_sesi_cheongmyeong_seongmyo": "Cheongmyeong and Hansik grave visit: a round grassy grave mound on a sunny hillside with cherry and azalea blossoms, an offering table with fruit, rice cakes and cold food, a white ceramic wine jar, new green grass.",
    "ill_sesi_gogu_water": "Gogu spring sap: milky sap collected from a tree trunk by a funnel into an earthenware jar tied to the trunk, a gourd dipper beside it, fresh green mountain forest and a stream, misty morning.",
    "ill_sesi_ipha_lantern": "Ipha, Buddha's birthday: rows of colorful lotus-flower lanterns hanging over a temple courtyard in front of a Korean Buddhist hall with multicolored dancheong eaves, a stone pagoda, golden evening light.",
    "ill_sesi_soman_barley": "Soman barley harvest: golden barley field being cut, sickles and tied barley bundles, wide straw hats and a water jug left on the field edge, blue sky and green mountain, early summer.",
    "ill_sesi_haji_rain": "Haji rain-prayer rite: a dry cracked field in drought, a small mountain-top altar with a plain offering table with a boiled pig head and bowls, dark heavy rain clouds beginning to gather over the mountains, first drops.",
    "ill_sesi_soseo_yudu": "Soseo Yudu water festival: a cool waterfall into a clear mountain pool, a tray of yudu noodles and cold rice-cake dumplings and fresh melon on a flat rock, a gourd dipper, lush summer green.",
    "ill_sesi_daeseo_bok": "Daeseo dog-day: a steaming earthenware bowl of samgyetang whole young chicken soup with ginseng and jujube, plus side dishes on a low wooden table on a hanok wooden porch, a folding fan and a summer garden with cicada-tree.",
    "ill_sesi_ipchu_chilseok": "Ipchu Chilseok: night sky with the Milky Way and a magpie-bridge of birds, a small offering table with fruit, a bowl of clear water, needle and colored thread in a hanok yard, moonlit, stars.",
    "ill_sesi_cheoseo_homissi": "Cheoseo Baekjung hoe-washing feast: muddy hoes and farm tools washed and leaned against a stream bank, a feast table of makgeolli jar, bowls and rice cakes under a big tree beside a golden paddy, a hanging farmers' flag, late summer.",
    "ill_sesi_baengno_beolcho": "Baengno grave mowing: a scythe leaning on a neatly cut grave mound, bundles of cut grass, a straw hat and water jug, golden reeds and bright autumn sky.",
    "ill_sesi_hanro_gukhwajeon": "Hanro Jungyangjeol: pan-fried chrysanthemum flower pancakes on a white plate with fresh yellow chrysanthemums and a bowl of chrysanthemum wine on a low table by a garden fence, crisp autumn light.",
    "ill_sesi_sanggang_foliage": "Sanggang maple outing: a valley full of red and gold maple trees and a clear stream, a straw mat with a bottle gourd, a food box and wine cups set out under a maple, no people.",
    "ill_sesi_soseol_sihyang": "Soseol clan ancestral rite: a ceremonial table set with fruit, rice, dried fish and wine cups in front of an ancestral shrine hall, the first light snow starting to fall, grey sky and dark pine trees.",
    "ill_sesi_daeseol_snow": "Daeseol snowscape album: a deep-snow hanok village with thatched and tiled roofs, pines bent with snow, a frozen stream and distant white mountains, quiet blue winter twilight, smoke from chimneys.",
    "ill_sesi_sohan_ice": "Sohan ice harvest: thick ice blocks cut and stacked on a frozen river beside a saw, ice tongs, straw sacks and an A-frame carrier, a straw-roofed ice house on the bank, cold bright winter sun.",
}


def snapshot():
    return {p for p in GEN.glob("*/*.png")} if GEN.exists() else set()


def make(prompt, out):
    before = snapshot()
    t0 = time.time()
    subprocess.run(["codex", "exec", "--skip-git-repo-check", "-m", MODEL, "-"], input=prompt, text=True, encoding="utf-8", timeout=600,
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, shell=(sys.platform == "win32"))
    new = sorted(snapshot() - before, key=lambda p: p.stat().st_mtime)
    if not new:
        print(f"✗ {out.stem} 실패(새 그림 없음) {time.time() - t0:.0f}s", flush=True)
        return False
    out.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy(new[-1], out)
    print(f"✓ {out.stem} {time.time() - t0:.0f}s", flush=True)
    return True


def main():
    pick = set(sys.argv[1:])
    jobs = [(i, HEAD + t + "\n" + HC_STYLE, OUT_HC / f"{i}.png") for i, t in HC.items()]
    jobs += [(i, HEAD + t + "\n" + SESI_STYLE, OUT_SESI / f"{i}.png") for i, t in SESI.items()]
    ok = fail = 0
    for i, prompt, out in jobs:
        if pick and i not in pick:
            continue
        if not pick and out.exists():
            continue
        if make(prompt, out) or make(prompt, out):
            ok += 1
        else:
            fail += 1
    print(f"끝: 성공 {ok} · 실패 {fail}")


if __name__ == "__main__":
    main()
