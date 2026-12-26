#!/usr/bin/env python3
"""아이콘 재제작 4차(2026-12-26) — 사용자가 승인한 221장(번호표 기준)을 다시 만든다.

결과는 assets/_drafts/icon4/<id>.png (128x128 투명). 게임 폴더는 건드리지 않는다(사용자가 보고 고른 뒤 따로 설치).
  python tools/art/icon_redo4.py --books           책 표지(문집·비전서 등)는 생성 없이 제목만 찍는다
  python tools/art/icon_redo4.py --draw [--only id ...] [--redo] [--seed-add N] [--limit N]
  python tools/art/icon_redo4.py --copy            모작·짝 장비는 원본(새로 그린 것이 있으면 그것)을 이어받는다
"""
import argparse
import hashlib
import shutil
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "_drafts" / "icon4"
ICONS = ROOT / "assets" / "icons"

# ── 1. 책: id -> (표지 색, 제목)
BOOKS = {
    "eq_b3_gyeonggukjeon": ("blue", "조선경국전"), "her_014": ("blue", "조선경국전"),
    "eq_b3_muyedobo": ("red", "무예도보"), "eq_b5_hunminjeongeum": ("red", "훈민정음"), "her_013": ("red", "훈민정음"),
    "eq_her_113": ("blue", "강릉문집"), "eq_her_124": ("blue", "전주문집"), "eq_her_132": ("blue", "해주문집"),
    "eq_her_national_gyujanggak": ("blue", "한양문집"), "eq_her_144": ("blue", "추사문집"),
    "her_n036": ("orange", "모란시첩"), "her_n208": ("orange", "해례본"),
    "spr_her_n007": ("red", "분청재현"), "spr_her_n020": ("red", "청자재현"),
}

# ── 2. 이어받기: id -> 원본 id
COPY = {f"mj_{r}_{k}_{t}": f"eq_{r}_{k}_{t}" for r in ("bul", "seon", "yu")
        for k in ("accessory", "armor", "shoes", "weapon") for t in (4, 5)}
COPY.update({  # 유산과 짝인 장비
    "eq_her_n062": "her_n062", "eq_her_n123": "her_n123", "eq_her_n332": "her_n332", "eq_her_n375": "her_n375",
    "eq_her_n412": "her_n412", "eq_her_n415": "her_n415", "eq_her_n423": "her_n423", "eq_her_n436": "her_n436",
    "eq_her_n443": "her_n443", "eq_her_n447": "her_n447", "eq_her_n335": "her_n335",
    "eq_daedong_master_scroll": "jg_map_fold",
})
# 필사본(eq_her_nXXX)은 원본 유산(her_nXXX)의 모습 그대로 — 책으로 그리지 않는다(사용자 결정 2026-12-26)
COPY.update({f"eq_her_n{k}": f"her_n{k}" for k in (
    "001 005 012 015 027 028 036 069 070 104 148 152 191 208 209 213 234 273 288 313 327 355 368 389 394 417 420 421 425 432 437 440 441 445").split()})
JANGSEUNG_SAME = 650, 654, 659, 664, 667, 669, 673, 677, 684, 688, 691, 694   # 번호표 번호, 그림은 js_pair 한 장

# ── 3. 새로 그릴 것: 번호표 번호(또는 id) -> 영어 주제
JS = "Korean jangseung village guardian totem pole carved from a rough tree trunk"
CROWN = "ancient Korean gold crown artifact, thin flat gold sheet headband"
D = {
    # 장승(얼굴이 있어야 하므로 FACE)
    "js_pair": "a pair of Korean jangseung totem posts with carved faces standing side by side, bulging eyes, big round nose and toothy grin, both wearing carved wooden black hats with side wings, one red-brown and one blue-green painted, on a small grass mound",
    361: f"one {JS} with a long carved beard, bulging eyes and big nose, beside an old zelkova tree tied with colorful cloth strips",
    364: "a Korean jangseung totem post with a carved face, bulging eyes, big round nose and toothy grin, bare flat top, no hat, beside a cone-shaped pile of round stones",
    366: f"two {JS}s with bulging eyes and big noses beside a small wooden ferry boat on blue water",
    373: "a pair of grey granite Korean stone guardian posts standing side by side with a gap between them, two separate stone pillars, each with a carved face, bulging eyes, big round nose and fangs, on a small grass mound",
    374: "a Korean jangseung totem post painted red with a carved face, bulging eyes, big round nose and toothy grin, bare flat top, no hat, beside a green pine tree",
    384: f"one {JS} with bulging eyes, big nose and toothy grin beside a tall thin sotdae pole topped with a carved wooden duck",
    385: "a pair of Korean jangseung totem posts with carved fierce faces standing side by side with a gap between them, two separate brown wooden posts, bulging eyes, fangs, joined by a sagging straw rope, green hill behind",
    394: "a pair of Korean jangseung totem posts with carved faces standing side by side with a gap between them, two separate weathered grey wooden posts, bulging eyes, big round nose, thin snow caps on top, snowy ground",
    # 약초·약재
    817: "bundle of dried atractylodes roots, knobby lumpy brown rhizomes with pale cut slices showing cream inside",
    819: "one big rough brown tuber-like poria mushroom lump cut open showing pure white chalky inside, with a few white cubes",
    821: "knobby rounded brown cnidium rhizome lumps with two thin butterfly-shaped cream slices",
    823: "a small pile of dried wrinkled dark red jujube dates",
    824: "one dried angelica root, thick light brown body with many long tapering tail rootlets tied with straw",
    825: "cordyceps, yellow-brown dried caterpillar bodies each with one slender dark brown stalk growing from the head, three pieces in a row",
    826: "bundle of long straight brown licorice root sticks tied with string, cut ends showing yellow inside",
    827: "honeysuckle sprig with slender white and yellow tubular flowers and small green leaves",
    834: "one large pink peony flower with yellow center beside short thick brown peony roots",
    837: "one pair of velvety brown young deer antlers with rounded soft tips, on nothing else",
    840: "one lumpy horizontal ginger rhizome with short stubby knobs, pale yellow brown skin with rings, one cut slice beside it",
    841: "one small round furry brown musk pouch tied with a red cord, dark brown grains spilling beside it",
    844: "bundle of dried mugwort, grey-green feathery jagged leaves tied with straw rope hanging upside down",
    845: "a few glossy jet black wrinkled steamed rehmannia root lumps",
    846: "one egg-shaped orange-brown ox bezoar stone broken open showing layered concentric rings",
    847: "one dried bear gallbladder, dark greenish black teardrop-shaped flat pouch hanging on a string",
    848: "one lingzhi reishi mushroom, glossy reddish brown fan-shaped cap with concentric rings and a dark stem",
    850: "rolled cinnamon bark quills, three thick reddish brown curled bark sticks tied with string",
    # 먹을거리
    165: "bindaetteok, one flat round thin savory Korean mung bean pancake with crispy browned irregular edges, mung bean sprouts, green scallion strips and red chili slices visible on the surface, on a round flat bamboo tray, no syrup",
    172: "a square block of brown sticky rice cake, clearly visible glossy rice grains, topped with two chestnut halves, three red jujube slices and pine nuts, three-quarter view",
    209: "Korean yaksik, small round molded mounds of sticky brown sweet rice with visible rice grains topped with jujube and pine nuts on a brass plate",
    780: "a small pile of brown acorns with their caps and one green oak leaf",
    787: "one whole croaker fish, long silvery grey body with a pointed head, side view",
    795: "two long thick rough brown kudzu roots, one cut end showing white fibrous inside",
    808: "raw venison haunch, one big leg cut of lean deep red meat with a white bone end sticking out and a little white fat marbling, on a green leaf",
    812: "two fist-sized round rustic rice balls of white and brown barley rice, individual rice grains visible, lying on an opened dried bamboo leaf wrapper with a straw string",
    1280: "a stingray fish, flat wide brown wings spread, two small eyes, pointed snout and long thin tail, seen from above",
    1504: "a small pile of tiny cream teardrop-shaped pine nut kernels beside one brown pine cone",
    1510: "bundle of dark green brown kelp seaweed, long wavy wet ribbon leaves tied with straw rope",
    1513: "three pale cream ginseng roots with leg-like branches and thin rootlets, tied together with a red cord",
    1514: "one fresh pale cream ginseng root with human-like legs and thin rootlets, small green leaf stem on top",
    1515: "open wooden gift box lined with green moss holding one large pale cream ginseng root with thin rootlets",
    1527: "one whole dried pollack fish, long slim yellowish brown wrinkled body with head and tail, side view",
    1528: "four whole dried pollack fish with heads and tails, hanging tied together with straw rope",
    1529: "a bundle of dried pollack fish with heads and tails wrapped with a red silk ribbon on a wooden tray",
    1572: "three dried persimmons strung on a straw rope, wrinkled teardrop shape, dark orange dusted with white powder",
    1584: "one whole dried yellow croaker fish, golden scales, head and tail visible, straw rope tied around the body, side view",
    # 금관
    19: "ancient Korean gold crown artifact, thin flat gold sheet headband with three upright tree-branch shaped prongs and small round dangling gold discs",
    29: "a gilt-bronze Goguryeo crown, round headband with five tall wavy leaf-shaped uprights and hanging green jade beads",
    31: "a Baekje gilt-bronze crown, round headband with two curved horn-like uprights around a tall rounded cap, hanging gold spangles",
    33: "a gilt-bronze diadem with two tall feather-shaped uprights at both sides and one small round sun disc in the center",
    241: "a Gaya gold crown, round headband with three plant-shaped uprights with leaf buds, and hanging curved green jade beads",
    "her_n062": "a Baekje gilt-bronze diadem with three curved flower-branch uprights with many round buds and blue glass beads, and hanging gold spangles",
    "her_n123": "a pair of ancient Baekje flat gold diadem ornaments, openwork honeysuckle and curling flame-shaped gold leaf plates with small dangling discs on a pin stem, standing side by side",
    "her_n423": "ancient Goguryeo gilt bronze cap ornament shaped like a feather plate beside one green comma-shaped jade gogok",
    # 병과 잔
    "her_n332": "old Korean gold mining measuring tools, a square wooden grain measure box and a wooden beam balance scale with a round pan and a stone weight",
    "her_n375": "short Korean bow arrows in a leather quiver beside one black gunpowder horn flask with a cord",
    218: "Korean medicinal soup in a plain white porcelain bowl without handle, clear pale broth with sliced white bellflower root",
    225: "small brown Korean onggi earthenware jar with a lid, golden honey dripping from the rim",
    233: "warm yellow yuzu tea in a plain celadon bowl cup without handle, thin yuzu slices floating",
    1391: "stack of two black iron ingots, trapezoid bar shape, dark blue-black shine",
    1422: "several round shiny metallic silver liquid beads and one bigger blob, mirror reflections, in a shallow brown dish",
    1429: "small brown Korean onggi earthenware bottle with a paper stopper beside a sprig of green perilla leaf and tiny seeds",
    1439: "small brown Korean onggi earthenware bottle with a paper stopper beside a little pile of sesame seeds",
    1520: "white porcelain Korean liquor bottle with round belly and narrow neck beside dark red bokbunja berries",
    1521: "celadon green Korean liquor bottle with round belly and narrow neck, red cloth cover tied on top, dark berries beside",
    1522: "white porcelain Korean liquor bottle with blue flower painting and a red silk ribbon, set in an open wooden gift box with dark berries",
    1583: "brown glazed Korean onggi oil jar with a small spout and wooden lid, one golden oil drop, sesame seeds beside",
    # 무기
    1590: "ancient Korean ring pommel sword, long straight single-edged iron blade with a round ring at the end of the handle, twin phoenix inside the ring, full sword diagonal",
    1591: "a straight sword whose handle ends in a large open round golden ring, long single-edged iron blade, wrapped handle, lying diagonally",
    1600: "folding hand fan opened wide with iron ribs and birch bark colored paper, Korean war fan",
    1603: "one long hexagonal wooden club, straight thick reddish wood baton with a leather wrist strap, diagonal",
    1604: "Korean stone sling, a leather pouch with two long braided cords holding one round grey stone",
    1606: "two wooden rods joined end to end by a short metal chain, one long staff and one short thick rod with brass bands, threshing flail weapon",
    1609: "Korean crossbow, wooden stock with a horizontal bow across the front and a taut string, one arrow loaded, seen from above diagonal",
    1615: "small Joseon bronze hand cannon, short straight bronze tube with raised bamboo-like rings and a long wooden handle, diagonal",
    1617: "Taoist iron walking staff, long black iron pole with a gnarled curved top and a small hanging gourd, diagonal",
    1628: "Korean repeating crossbow, wooden stock with a tall rectangular arrow magazine box on top and a horizontal bow at the front, side diagonal view",
    1631: "one long Korean hwando saber, slightly curved blade, iron-black scabbard with brass fittings, handle wrapped with red cord, diagonal",
    1632: "Korean traditional recurve horn bow, strongly curved red lacquered bow with lotus flower patterns and a taut string, one arrow with a red feather",
    1636: "royal Korean straight sword, long double-edged steel blade engraved with gold dragon, dragon-head gold guard and a dark blue handle with a gold tassel, diagonal",
    1627: "a huge two-handed greatsword, very long straight broad steel blade with a pointed tip, small round brass guard, very long wooden handle wrapped in blue cloth, red tassel at the pommel, lying diagonally",
    1587: "a dull reddish-bronze vajra ritual scepter lying diagonally, short grip in the middle and a cage of five curved prongs at each end, symmetrical",
    1588: "a golden vajra ritual scepter lying diagonally, short grip in the middle and a cage of five curved prongs at each end, symmetrical",
    # 갑옷·부적
    103: "Korean dujeonggap armor coat laid flat, long orange coat made of tiger-striped fur with rows of round brass studs, empty garment, nobody wearing it",
    109: "Korean lamellar armor vest, small black iron rectangular scales laced together with red cords, sleeveless, empty garment",
    110: "Korean lamellar armor vest, small copper red rectangular scales laced together with green cords, sleeveless, empty garment",
    134: "one vertical rectangular yellow paper talisman with abstract red brush swirls, spirals and lines",
    135: "one vertical rectangular yellow paper talisman with a dense abstract red cinnabar maze pattern of loops and spirals",
    136: "one vertical rectangular yellow paper talisman with seven red dots connected by red lines like the big dipper constellation",
    1368: "Joseon bigyeokjincheolloe bomb, one round black cast iron ball with a square lid hole on top and a short burning fuse",
    # 재료
    1398: "thick straight reddish pine log with orange-red bark, cut end showing red heartwood and growth rings, lying diagonally",
    1400: "stack of two reddish copper ingots, trapezoid bar shape, metallic orange shine",
    1402: "folded thick brown cow leather hide with smooth surface and stitched edge",
    1405: "one single large dragon scale, fan-shaped shield plate with radiating ridges, jade green center fading to a shining gold rim, pointed bottom",
    1409: "ginkgo wood, one pale yellow short log with growth rings and two yellow fan-shaped ginkgo leaves",
    1410: "stack of two shiny gold ingots, trapezoid bar shape",
    1412: "one long curved fluffy fox tail, orange fur with a white tip, S-curve shape",
    1416: "a cluster of five overlapping dark green reptile scales arranged like roof tiles",
    1432: "a folded stack of soft white fur pelts tied with a brown string, fluffy fur texture edges, material item",
    1442: "stack of two shiny silver ingots, trapezoid bar shape",
    1444: "stack of two bluish steel ingots, trapezoid bar shape, sharp polished shine",
    1448: "stack of two pale grey tin ingots, trapezoid bar shape, dull matte shine",
    1577: "one flat marten fur pelt spread out, glossy dark brown fur with four legs and a bushy tail",
    1578: "rolled thick glossy golden brown marten fur pelts tied with a red silk cord",
    # 유산
    299: "large Korean wooden naval headquarters hall with open pillars and grey tiled roof on a stone base, one plain solid blue banner with no symbols",
    309: "small Korean coastal stone fort wall with a wooden watch pavilion with grey tiled roof on a rocky cape above blue sea waves",
    386: "small Korean wooden shrine with grey tiled roof in a green pine forest below green rocky mountain ridges, no snow",
    416: "Korean mountain river bend with a small wooden raft and pink azalea flowers on a cliff",
    417: "Korean samulnori instruments, one hourglass-shaped janggu drum and one small brass kkwaenggwari gong with colorful silk ribbons",
    496: "three prehistoric chipped flint stones, one large pear-shaped hand axe with flaked facets and two small pointed stone flakes, stones only, no handle",
    506: "ancient Korean square bronze seal stamp with a small loop knob on top, red ink pad mark beside it",
    "her_n415": "old Korean fishing tools, a woven bamboo fish trap and a wooden handled net with floats",
    620: "three sharp glossy black obsidian arrowheads, triangular chipped volcanic glass",
    627: "one horizontal dark wooden building signboard with a blue painted frame, blank, beside one square green jade seal",
    1335: "one square green jade seal stamp with a carved turtle knob on top and a red cord",
    1350: "ruined round watchtower base of stacked black volcanic stones on a green sea cliff, blue sea behind",
    # 장신구
    15: "a Gaya gilt-bronze crown, round headband with one tall flat arch-shaped plate in the middle and two small branch uprights, hanging blue glass beads",
    22: "Korean Buddhist reliquary set, a small gilt bronze pagoda-shaped casket with an open lid and a tiny clear crystal bottle inside",
    "her_n335": "carved old wooden folk god statue of a fisherman holding a big fish, painted wood figurine on a small pedestal",
    "her_n436": "Korean dokkaebi goblin club, thick wooden club covered with round knobs, red and blue cloth strips tied to the handle, diagonal",
    "her_n443": "a thin gilt-bronze plate ornament with openwork swirling vine pattern, tall leaf shape, beside two green comma-shaped jade beads",
    "her_n447": "old sacred village tree trunk tied with straw rope and white paper strips, a small wooden tablet at its foot",
    # 필사본의 원본 가운데 알아보기 어려운 유산(목판은 모양 통일)
    "her_n005": "an old carved wooden printing block for woodblock printing, wide flat rectangular dark brown board with rows of small raised carved marks in vertical columns, and a thick wooden handle bar on the left and right ends, black ink stains",
    "her_n012": "an old carved wooden printing block for woodblock printing, wide flat rectangular dark brown board with rows of small raised carved marks in vertical columns, and a thick wooden handle bar on the left and right ends, one corner worn",
    "her_n355": "an old carved wooden printing block for woodblock printing, wide flat rectangular dark brown board with rows of small raised carved marks in vertical columns, and a thick wooden handle bar on the left and right ends, light yellow brown wood",
    "her_n368": "an old carved wooden printing block for woodblock printing, wide flat rectangular dark brown board with rows of small raised carved marks in vertical columns, and a thick wooden handle bar on the left and right ends, dark reddish wood",
    "her_n421": "an old carved wooden printing block for woodblock printing, wide flat rectangular dark brown board with rows of small raised carved marks in vertical columns, and a thick wooden handle bar on the left and right ends, with a brass corner fitting",
    "her_n441": "an old carved wooden printing block for woodblock printing, wide flat rectangular dark brown board with rows of small raised carved marks in vertical columns, and a thick wooden handle bar on the left and right ends, grey weathered wood",
    "her_n070": "an old carved wooden printing block for woodblock printing, wide flat rectangular dark brown board with rows of small raised carved marks in vertical columns, and a thick wooden handle bar on the left and right ends, honey colored wood with a crack",
    "her_n015": "one vertical rectangular yellow paper talisman with a red brush drawing of a coiled dragon above red wave lines",
    "her_n036": "an unfolded accordion album of cream paper with a pink peony flower painting on one page and faint brush lines on the other, blue silk cover edges",
    "her_n191": "a small old wooden crucifix rosary with brown beads lying beside a closed small black prayer book, antique relics",
    "her_n288": "a square piece of ancient tomb mural on cracked beige plaster, painted black turtle entwined with a red snake, faded red and blue cloud lines",
    "her_n273": "one wide horizontal dark wooden building signboard with a carved green and red painted cloud frame, blank dark center",
    "her_n417": "one wide horizontal dark wooden building signboard with a red painted frame, blank center, beside one square pale jade seal with a turtle knob",
    # 도구·특산
    "jg_map_fold": "accordion-folded Korean paper map book partly unfolded in zigzag panels, black ink mountain ridges and blue rivers on cream hanji paper, indigo cloth cover",
    1468: "an empty wooden A-frame backpack carrier, two tall slanted poles joined by crossbars in a narrow A shape, two forked branches sticking out forward at the middle, woven straw back pad and two straw shoulder straps, front three-quarter view",
    1471: "carved wooden printing block, flat rectangular dark wood board with raised map lines of mountains and roads, black ink stained, two end handles",
    1503: "Joseon white porcelain moon jar, large round milky white jar with a short wide open mouth rim and a small foot",
    1511: "wooden trade crate with folded indigo silk, copper bars and a bag of black pepper",
    1479: "pair of Korean jipsin straw shoes lined with grey wolf fur, low closed toe rope sandals seen from above",
    1480: "pair of fine Korean straw shoes with blue silk trim around the opening, closed toe woven sides, seen from above",
}
FACE = {"js_pair", 361, 364, 366, 373, 374, 384, 385, 394, "her_n335"}


def num_ids():
    import csv
    f = ROOT.parent / "영상_검토" / "다시_그릴_아이콘_번호표.csv"
    return {int(r[0]): r[3] for r in csv.reader(f.open(encoding="utf-8-sig"))}


def subjects():
    n = num_ids()
    return {(n[k] if isinstance(k, int) else k): (v, k in FACE) for k, v in D.items()}


def books():
    from book_icons import covers, stamp
    cv = covers()
    for i, (c, t) in BOOKS.items():
        stamp(*cv[c], t).save(OUT / f"{i}.png")
    print("책", len(BOOKS))


def find(i):
    for p in (OUT / f"{i}.png", ICONS / "items" / f"{i}.png", ICONS / "heritage" / f"{i}.png"):
        if p.exists():
            return p
    raise FileNotFoundError(i)


def copy():
    n = num_ids()
    todo = dict(COPY)
    todo.update({n[k]: "js_pair" for k in JANGSEUNG_SAME})
    todo[n[1465]] = "jg_map_fold"
    for a, b in todo.items():
        shutil.copyfile(find(b), OUT / f"{a}.png")
    print("이어받기", len(todo))


def draw(only, redo, seed_add, limit):
    from comfy_batch import Comfy
    from klein_fill import KIND, STYLE, finish, g_klein
    extra = (" Korean Joseon-era traditional design, not Japanese, not Chinese. Single object centered, "
             "plain flat white background, no ground shadow, no text, no letters.")
    (w, h), _, rmbg = KIND["icon"]
    jobs = [(i, s, f) for i, (s, f) in subjects().items()
            if (not only or i in only) and (redo or not (OUT / f"{i}.png").exists())]
    jobs = jobs[:limit] if limit else jobs
    c, t0, bad = Comfy("http://127.0.0.1:8188"), time.time(), 0
    for k, (i, s, face) in enumerate(jobs, 1):
        style = STYLE["icon"].replace(", no face", "") if face else STYLE["icon"]
        seed = int(hashlib.md5(i.encode()).hexdigest()[:8], 16) + seed_add + 4
        try:
            finish(c.run(g_klein(s[0].upper() + s[1:] + ". " + style + extra, w, h, seed, rmbg)), "icon", OUT / f"{i}.png")
        except Exception as e:
            bad += 1
            print("✗", i, str(e)[:200], flush=True)
        print(f"[{k}/{len(jobs)}] {i} {time.time() - t0:.0f}s", flush=True)
    print("끝 실패", bad)


if __name__ == "__main__":
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--books", action="store_true")
    ap.add_argument("--draw", action="store_true")
    ap.add_argument("--copy", action="store_true")
    ap.add_argument("--only", nargs="*")
    ap.add_argument("--redo", action="store_true")
    ap.add_argument("--seed-add", type=int, default=0)
    ap.add_argument("--limit", type=int, default=0)
    a = ap.parse_args()
    OUT.mkdir(parents=True, exist_ok=True)
    if a.books:
        books()
    if a.draw:
        draw(set(a.only or []), a.redo, a.seed_add, a.limit)
    if a.copy:
        copy()
