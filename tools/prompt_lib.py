"""이미지 생성 프롬프트 공통 문구 · 복식 고증 사전 (gen_asset_manifest.py 가 사용).

프롬프트 = [종류별 본문] + [복식 고증(인물만)] + style(kind) + [종류별 규격 꼬리]   /   negative = neg(kind) + 종류별 추가
화풍 3트랙(도트/일러스트/지도)은 kind 로 고른다.
배경 연도: 1861년(철종 12, 대동여지도 간행). 1861년 이전 시대 인물은 그 시대 복식을 쓴다.
"""

# ── v2 화풍(2026-12-01 확정) ─────────────────────────────────
# 수묵·동양화·한지 질감은 '참고'만. 실제 그림은 아이들이 자주 하는 게임 느낌(어른도 함께 즐기는 수준).
#  · 도트 트랙: 길 이동·전투·거점 아이콘·아이템·도감 — 귀여운 고해상 픽셀 아트
#  · 일러스트 트랙: 대화·거점 진입 화면 — 대항해시대/세일링 에라식 고화질 캐릭터, 밝은 셀 채색(도트와 어울리게)
#  · 지도 트랙: 지형 마스크로 그린 밝은 게임 월드맵(산·강·바다가 한눈에)
# 기준 이미지: assets/concept/anchors/ (docs/아트_컨셉_v2.md · docs/Gemini_기준이미지_프롬프트.md)
STYLE_PIXEL = ("cute high-resolution pixel art game sprite, crisp clean pixels like an upscaled 64x64 sprite, bold dark outline, "
               "bright saturated colors with soft two-step shading, light from the upper left, friendly cozy RPG look, "
               "Korean Joseon-era subject drawn accurately")
STYLE_ILLUST = ("high-quality mobile game character illustration, clean line art and vivid cel shading, semi-realistic anime style, "
                "bright saturated palette of clear sky blue, fresh green, indigo navy and tangerine orange accents, "
                "matches a cute pixel-art game, historically accurate Joseon costume")
STYLE_MAP = ("bright cute game world map, top-down view, soft painted terrain with clear readable shapes, "
             "green plains, darker green mountains with simple ridges, blue rivers and sea with a light shoreline band, "
             "same palette as a cute pixel-art RPG")
KIND_STYLE = {"icon": STYLE_PIXEL, "sprite": STYLE_PIXEL, "marker": STYLE_PIXEL, "battle_bg": STYLE_PIXEL, "parallax": STYLE_PIXEL,
              "portrait": STYLE_ILLUST, "scene": STYLE_ILLUST, "illust": STYLE_ILLUST, "minigame": STYLE_ILLUST, "region_map": STYLE_MAP, "overworld": STYLE_MAP}
STYLE_COMMON = STYLE_PIXEL  # 옛 호출 호환

NEG_COMMON = ("ink wash painting, sumi-e, oriental brush painting, hanji paper texture, aged paper, muted desaturated colors, sepia, "
              "photorealistic, 3d render, western fantasy, neon, text, watermark, signature, "
              "modern clothing, Chinese Qing costume, Manchu queue hairstyle, Japanese kimono, samurai armor, hakama, "
              "hanfu with crossed wide sleeves of Ming court, Japanese katana, Japanese torii gate, Japanese castle")
NEG_TRACK = {STYLE_PIXEL: "blurry, painterly brush strokes, gradient noise, realistic proportions",
             STYLE_ILLUST: "pixel art, chibi, flat lifeless colors, extra fingers, deformed hands",
             STYLE_MAP: "labels, grid lines, perspective"}


def style(kind: str) -> str:
    return KIND_STYLE.get(kind, STYLE_PIXEL)


def neg(kind: str) -> str:
    return NEG_COMMON + ", " + NEG_TRACK[style(kind)]


# 종류별 규격 꼬리(구도·비율) 와 negative 추가분
KIND_TAIL = {
    "icon":       ("single object centered, no base or floor, plain flat single-color background for easy cutout, clean silhouette, game item icon, 1:1", "multiple objects, hands, cluttered background"),
    "portrait":   ("half-length bust for a dialogue screen, three-quarter view, expressive friendly face, plain white background for cutout, 4:5", "multiple people, cropped head"),
    "region_map": ("follow the provided terrain mask exactly for coastline, mountains and rivers, no labels, no roads, 16:9", "compass rose, modern roads"),
    "parallax":   ("horizontal seamless side-scrolling background panorama, left and right edges tile, clear sky, 8:3", "characters, vignette"),
    "battle_bg":  ("wide side-view battle stage background, clear flat ground band in the lower third for characters, 8:3", "characters, text"),
    "sprite":     ("full body side view, 4-frame animation in one row, 128x128 per frame, consistent proportions, plain flat background for cutout, 4:1", "background scenery, cropped feet"),
    "marker":     ("small map emblem, bold readable silhouette at 64px, thick outline, plain flat background for cutout, 1:1", "fine detail, text"),
    "overworld":  ("whole Korean peninsula, vertical composition, eight provinces subtly tinted, 7:10", "modern borders"),
    "minigame":   ("flat frontal composition filling the frame, even lighting, 1:1", "text, frame border"),
    "illust":     ("story highlight event CG, cinematic wide composition with the characters acting out the moment, dramatic but warm lighting, lower quarter kept calm for a dialogue box, 16:9", "text, UI, speech bubbles"),
    "scene":      ("game base-entry background, eye-level wide establishing shot, empty of people, space left and right for standing characters, lower quarter kept calm for a dialogue box, 16:9", "people, characters, text, UI"),
}

# ── 복식 고증 ────────────────────────────────────────────────
# 구조 해부형 기본 복식(2026-12-06): FLUX.2 Klein 은 'hanbok' 한 단어만으론 기모노·한푸로 새기 쉬워
# 부위별 이름·모양·재질을 풀어 쓴다. Klein 은 CFG 1(negative 미사용)이라 '피할 것'도 긍정문 끝에 짧게 붙인다.
HANBOK_F = ("authentic Korean hanbok: a short cropped jeogori jacket ending high above the waist, narrow curved sleeves, "
            "white dongjeong collar strip on a V-shaped overlapping neckline, long goreum ribbon tied in a bow at the chest; "
            "a high-waisted voluminous bell-shaped chima skirt from just under the arms to the floor, natural silk sheen, "
            "no kimono sleeves, no obi belt, no Chinese qipao collar")
HANBOK_M = ("authentic Joseon Korean menswear: white jeogori jacket and wide baji trousers tied at the ankles with daenim bands, "
            "long overcoat with narrow sleeves, straight V-shaped overlapping collar with a white dongjeong strip and a thin tie at the chest, "
            "crisp linen texture, no kimono, no Chinese hanfu wide sleeves, no hakama")
GAT = ("black gat hat: a wide flat round brim of fine see-through horsehair weave with a small tall cylindrical crown, "
       "tied under the chin with a long bead string")
ANCIENT = ("ancient Korean Three Kingdoms clothing as in Goguryeo tomb murals: hip-length jacket wrapped left over right and belted at the waist, "
           "colored trim on cuffs, hem and collar, wide trousers gathered at the ankle, no Chinese hanfu, no kimono")
COSTUME_BASE = {   # 인물 복식 → 기본 복식(덧붙임). 없으면 덧붙이지 않음(괴물·신화 등)
    **{k: HANBOK_F for k in ("innkeeper", "noblewoman", "commoner_woman", "maiden", "gisaeng", "jeju_merchant_woman")},
    **{k: HANBOK_M for k in ("scholar", "merchant", "laborer", "hunter", "boatman", "outlaw", "yangban_poor", "eosa", "dosa", "male_disguise")},
    **{k: ANCIENT for k in ("goguryeo", "baekje", "silla", "silla_sea")},
}
COSTUME_GAT = {"scholar", "outlaw", "yangban_poor", "eosa", "male_disguise"}
# 머리 모양(2026-12-06 사용자 지적: 단발·현대 머리 많음) — 조선 남자 상투+망건, 기혼 여자 쪽머리+비녀, 처녀 땋은 머리+댕기
HAIR_M = ("hair tied up in a sangtu topknot on the crown, held by a black horsehair manggeon headband around the forehead, "
          "no short hair, no modern haircut")
HAIR_F = ("hair parted in the middle, pulled back into a low jjok bun at the nape fixed with a long binyeo hairpin, "
          "no short hair, no modern hairstyle")
HAIR_GIRL = "hair in a single long back braid tied with a red daenggi ribbon, no short hair"
HAIR = {**{k: HAIR_M for k in ("scholar", "merchant", "laborer", "hunter", "boatman", "outlaw", "yangban_poor", "eosa", "dosa",
                              "civil_official", "military", "tiger_hunter", "royal_scholar", "king", "goryeo", "underworld")},
        **{k: HAIR_F for k in ("innkeeper", "noblewoman", "commoner_woman", "jeju_merchant_woman")},
        "maiden": HAIR_GIRL}


def costume_full(key: str) -> str:
    """COSTUME[key] + 구조 해부형 기본 복식(+갓)"""
    base = COSTUME.get(key, "")
    if key in COSTUME_GAT:
        base += ", " + GAT
    if key in COSTUME_BASE:
        base += "; " + COSTUME_BASE[key]
    if key in HAIR:
        base += "; " + HAIR[key]
    return base


COSTUME = {
    "civil_official": "Joseon civil official in black dallyeong robe with round collar and crane rank badge (hyungbae), black samo winged hat, gakdae belt",
    "scholar":        "Joseon seonbi scholar in white or pale jade dopo overcoat with tie sash, black horsehair gat hat with wide brim, beoseon socks",
    "military":       "Joseon military officer in a dark blue cheollik: a long robe with narrow sleeves, a waist seam and a densely pleated skirt below the waist, tied with a cloth belt; black jeollip felt hat with a round brim, a low rounded crown, a red tassel and a peacock feather; hwando sword at the waist, no modern uniform, no Japanese armor",
    "tiger_hunter":   "Joseon tiger-hunting elite soldier (chakho gapsa) in cheollik robe with leg wraps, jeollip hat, bow and spear",
    "monk":           "Korean Buddhist monk with shaved head, grey jangsam robe with a red-brown kasaya over the left shoulder, wooden prayer beads",
    "dosa":           "Korean Taoist hermit in white hakchangui robe with black trim, bokgeon cloth cap, crane-feather fan",
    "merchant":       "Joseon bobusang peddler in undyed cotton jeogori and baji, paeraengi bamboo hat with white cotton balls, jige A-frame carrier on the back",
    "laborer":        "Joseon commoner craftsman in undyed hemp jeogori and baji with rolled sleeves, white cloth headband, straw jipsin sandals",
    "hunter":         "Joseon mountain musketeer in padded cotton clothes, fur vest, matchlock musket, straw sandals with leg wraps",
    "boatman":        "Joseon boatman in rough cotton jeogori and knee-rolled baji, straw hat, bamboo pole",
    "innkeeper":      "Joseon tavern keeper woman in short cotton jeogori, long chima skirt with apron, hair in a low jjok bun with a wooden binyeo pin",
    "noblewoman":     "Joseon yangban woman in long-sleeved jeogori with colored collar and ottgoreum ribbon, full floor-length chima, hair in a low jjok bun with jade binyeo pin",
    "commoner_woman": "Joseon commoner woman in short white cotton jeogori and indigo chima, hair in a low jjok bun, no jewelry",
    "maiden":         "unmarried Joseon girl in yellow jeogori and red chima, single long braid tied with a red daenggi ribbon",
    "gisaeng":        "Joseon gisaeng in very short fitted jeogori and voluminous layered chima, large braided trae-meori hairstyle, as in Shin Yun-bok genre paintings",
    "male_disguise":  "Joseon woman disguised as a male scholar-general, dopo robe and gat hat, armor vest (dugeonggap) over it",
    "shaman":         "Korean mudang shaman in red cheollik and blue kwaeja vest, jeollip hat, brass bells and fan",
    "underworld":     "Korean underworld messenger (jeoseung chasa) in black cheollik robe, wide black gat hat, red cord, pale face",
    "goguryeo":       "Goguryeo warrior noble as in Goguryeo tomb murals, dotted-pattern jeogori belted at the waist, wide trousers gathered at the ankle, jeolpung cap with bird feathers",
    "baekje":         "Baekje general in lamellar iron armor over a long red robe, Baekje-style crested helmet",
    "silla":          "Silla-era Korean, Silla aristocratic robe with wide sleeves, gilt-bronze ornaments",
    "silla_monk":     "Silla-era Korean Buddhist monk, shaved head, simple ochre robe, staff",
    "goryeo":         "Goryeo official in dark green gwanbok robe and black bokdu hat with long horizontal wings",
    "cheoyong":       "Cheoyong mask figure from Silla legend: red-faced mask, samo hat decorated with peonies and peaches, bright robe of five directional colors",
    "princess_myth":  "Korean shamanic goddess Bari in white ceremonial robe with multicolored saekdong sleeves, holding a willow branch",
    "royal_scholar":  "early Joseon high official in red dallyeong robe with rank badge, black samo hat",
    "outlaw":         "Joseon hero outlaw in dark blue dopo robe, black gat hat, bamboo staff, confident pose",
    "yangban_poor":   "impoverished Joseon scholar in patched worn dopo robe, battered gat hat",
    "celestial":      "Joseon novel protagonist of celestial origin, white robe with cloud patterns, jade hairpin, faint aura",
    "jeju_merchant_woman": "late 18th-century Jeju island merchant woman in her fifties, white cotton jeogori and dark chima with a Jeju galot (persimmon-dyed) apron, hair in a low jjok bun with a plain wooden binyeo, calm resolute face, holding an abacus and a ledger",
    "king":           "early Joseon king in red gonryongpo robe with gold five-clawed dragon roundels on chest and shoulders, small black silk royal cap with no brim at all, shaped like a short two-tiered dome that covers only the topknot, two little upright rounded flaps at the back, forehead and ears uncovered, jade belt",
    "silla_sea":      "Unified Silla maritime commander of the 9th century, Silla-style robe with leather lamellar vest, topknot under a cloth headband, harbor and trade ships behind",
    "eosa":           "Joseon royal secret inspector (amhaeng eosa) in shabby dopo robe hiding a horse tablet (mapae), torn gat hat",
}

COMPANION_COSTUME = {
    "어영담": "military", "나대용": "military", "착호갑사": "tiger_hunter", "정약용": "scholar", "문익점": "goryeo", "박지원": "scholar", "심마니": "laborer", "정도전": "royal_scholar",
    "채제공": "civil_official", "김정희": "scholar", "신숙주": "royal_scholar", "장영실": "civil_official", "이천": "military", "김정호": "scholar",
    "이순신": "military", "남이": "military", "권율": "military", "황진이": "gisaeng", "안견": "scholar", "김홍도": "scholar",
    "신사임당": "noblewoman", "허준": "civil_official", "이제마": "scholar", "채규서": "civil_official", "정약종": "scholar",
    "을지문덕": "goguryeo", "연개소문": "goguryeo", "계백": "baekje", "강림도령": "underworld", "뱃사공": "boatman",
    "사명대사": "monk", "원효대사": "silla_monk", "의상대사": "silla_monk", "서산대사(휴정)": "monk", "보조국사 지눌": "monk",
    "바리공주": "princess_myth", "전우치": "dosa", "토정 이지함": "scholar", "홍길동": "outlaw", "처용(處容)": "cheoyong",
    "대장장이": "laborer", "백정": "laborer", "약초꾼": "laborer", "옹기장이": "laborer", "보부상(부상)": "merchant", "역졸(마부)": "laborer",
    "산포수": "hunter", "짚신장이": "laborer", "주모": "innkeeper", "시골 훈장": "scholar", "뗏목사공": "boatman", "채석 광부": "laborer",
    "옻칠장": "laborer", "한지장이": "laborer", "석공(석수)": "laborer",
    "박씨부인": "noblewoman", "심청": "maiden", "성춘향": "maiden", "이몽룡": "eosa", "흥부": "yangban_poor", "배비장": "civil_official",
    "허생": "yangban_poor", "조웅": "military", "유충렬": "celestial", "양소유": "scholar", "숙향": "celestial", "장화": "maiden",
    "홍계월": "male_disguise", "남사고": "dosa", "혜원 신윤복": "scholar",
    "탐라 심방": "shaman",
    # 퀘스트팩(2026-12-05)
    "견훤": "silla", "도선국사": "silla_monk", "온달 & 평강공주": "goguryeo", "중봉 조헌": "scholar", "퇴계 이황": "scholar",
    "김유신": "silla", "율곡 이이": "scholar", "세종대왕": "king", "정인지": "civil_official", "난계 박연": "scholar", "북방 개척 명장 김종서": "military",
}
HERO_COSTUME = {"cls_eosa": "eosa", "cls_merchant": "merchant", "cls_dosa": "dosa"}

ENEMY_DESC = {
    "en_bandit": "Joseon mountain bandit (hwajeok) in ragged hemp clothes and headband, wooden club",
    "en_galjae_bandit": "Joseon bandit chief of Galjae pass, scarred face, stolen cheollik robe, hwando sword",
    "en_pirate": "coastal raider crew on a small wooden boat, rough cotton clothes, hooked spears",
    "en_cultist": "cult followers in hooded hemp robes with red talisman sashes, in a cave",
    "en_yeokcheon_disciple": "heretical sorcerer disciple in black hakchangui robe with inverted trigram embroidery",
    "en_wolf": "pack of grey Korean wolves in snowy pine forest", "en_tiger": "Korean Amur tiger, sansin guardian, as in Joseon minhwa tiger paintings",
    "en_dokkaebi_small": "small mischievous Korean dokkaebi goblin with one horn and a spiked club, playful, not Japanese oni",
    "en_dokkaebi": "Korean dokkaebi goblin with a magic club (dokkaebi bangmangi), roguish grin, not Japanese oni",
    "en_yagwanggwi": "yagwanggwi, a New-Year night ghost that steals shoes, glowing faint body",
    "en_ghost": "Korean maiden ghost (cheonyeo gwisin) in white sobok mourning dress, long loose black hair",
    "en_spirit_minion": "wisps of resentful spirits in white tattered cloth", "en_arang": "Arang, wronged maiden spirit of Miryang, white dress, bleeding hairpin",
    "en_jirisan_sanshin": "corrupted mountain god of Jirisan, old man with white beard, tiger companion, darkened aura",
    "en_gumiho": "Korean nine-tailed fox (gumiho) half transformed from a woman in hanbok",
    "en_cheolgwi": "iron-eating demon made of rusted iron plates", "en_bulgasari": "Bulgasari, iron-eating chimera with bear body, elephant nose, rhinoceros eyes",
    "en_yeokcheon": "the heaven-defying demon lord, colossal dark shadow figure with an inverted taeguk emblem",
    "en_lava_serpent": "young imugi serpent of volcanic rock and lava", "en_imugi": "imugi, a great serpent that has not yet become a dragon, holding no pearl",
    "en_jeju_dochaebi": "Jeju island dochaebi goblin, small fiery sprite from Jeju folklore, black basalt stones around, playful and mischievous, not Japanese oni",
    "en_jeju_yeonggam": "Yeonggam, the Jeju dokkaebi deity of fishermen from the Yeonggam-nori shaman play, wearing a paper mask and ragged robe, torch-lit night beach",
    "en_hwangdangseon": "crew of a foreign 'hwangdangseon' strange ship raiding a Joseon coast in the 19th century, rough sailors with cutlasses, a dark sailing ship behind",
    "en_majeok": "mounted northern horse bandits (majeok) beyond the Tumen river, fur hats and padded coats, horses in snowy steppe",
    "en_boar_herd": "herd of wild boars charging through a Korean pine forest",
    "en_bear": "Asian black bear (bandal-gom) with a white crescent on its chest, standing in a Korean mountain forest",
    "en_heukryong": "black dragon of Cheonji lake on Baekdu mountain, holding a yeouiju pearl, Korean dragon with four claws",
    "en_city_pickpocket": "sneaky Joseon city pickpocket in worn grey cotton jeogori and cloth headband, reaching for a coin pouch",
    "en_reed_waterghost": "Korean reed-marsh water ghost (sugwi) dripping wet in dark tangled weeds, pale glowing eyes",
    "en_salt_smuggler": "Joseon salt smuggler wearing rough hemp coat and straw hat, carrying heavy woven salt sacks and a boat hook",
    "en_eoduksini": "Eoduksini, towering Korean night shadow spirit that grows bigger in the dark, glowing yellow eyes, swirling black mist",
    "en_ginseng_poacher": "rugged Joseon mountain ginseng poacher in fur vest and rope belt, holding a digging spade and torch",
    "en_nakdong_raider": "Joseon river raider on the Nakdong river, wearing blue cotton vest, coiled fishing net and iron hook",
    "en_tomb_guardian": "ancient Silla stone tomb guardian statue (muninseok) awakened with mossy granite armor and solemn face",
    "en_taebaek_snowspirit": "ethereal Korean snow maiden spirit of Taebaek winter peaks, flowing white frost-trimmed hanbok, swirling snowflakes",
    "en_waegu_scout": "16th-century coastal pirate scout in ragged dark tunic and bandana, crouching with short curved blade and rope",
    "en_waegu_raider": "coastal pirate boarding squad leader in iron chest plate over dark tunic, wooden deck behind",
    "en_mudflat_crab": "giant Korean tidal mudflat crab monster with blue-grey patterned shell and huge snapping claws",
    "en_oreum_boar": "fierce black volcanic wild boar of Jeju oreum hills, bristling dark fur and curved tusks",
    "en_halla_serpent": "emerald scaled mountain serpent guardian of Hallasan crater, glowing amber eyes and misty aura",
    "en_jurchen_rider": "northern steppe horseman raider in padded fur coat and conical fur cap with iron spear",
    "en_amnok_ice_spirit": "frost-bound river spirit of the frozen Amnok river, translucent ice-blue crystalline form and cold mist",
    "en_gaema_leopard": "snow leopard of the Kaema plateau with thick pale spotted fur and piercing blue-grey eyes",
    "en_baekdu_flame_spirit": "blazing volcanic spirit of Baekdusan crater, body of glowing magma rocks and golden flames",
    "en_ancient_bulgasari": "ancient iron-armored Korean Bulgasari chimera forged from dark meteoric iron scales, glowing furnace chest",
    "en_sea_imugi": "storm-calling sea imugi serpent rising from crashing turquoise waves, dragon-like whiskers and glowing fins",
}
REGION_SCENE = {
    "MAP_01": "Imjin river valleys and Songak mountain near Gaeseong", "MAP_02": "Han river plains, Suwon fortress walls, Namhan mountain",
    "MAP_03": "Geumgang mountain granite peaks and east sea coast", "MAP_04": "Odae and Taebaek ranges, rafting rivers of Jeongseon",
    "MAP_05": "Songni mountain and Namhan river terraces", "MAP_06": "Geum river, Gyeryong mountain and west sea mudflats",
    "MAP_07": "Honam wide rice plains and Naejang mountain maples", "MAP_08": "south-west archipelago, tidal straits and Jiri mountain slopes",
    "MAP_09": "Andong river bends, Sobaek ridges, Gyeongju burial mounds", "MAP_10": "Nakdong delta, Tongyeong harbour, Jiri mountain",
    "MAP_11": "Jaeryeong plain and Guwol mountain", "MAP_12": "Jangsan cape cliffs and Ongjin coast",
    "MAP_13": "Daedong river, Pyongyang walls and Myohyang mountain", "MAP_14": "Amnok river cliffs and northern forts",
    "MAP_15": "Hamheung plain and Gaema plateau", "MAP_16": "Baekdu mountain, larch forests and Duman river snowfields",
    "MAP_17": "Halla mountain, oreum cones, basalt stone walls and volcanic coast",
}
CLIMATE = {"temperate": "early autumn light", "cold": "crisp late-autumn air", "warm": "humid summer haze", "frigid": "deep winter snow"}
