#!/usr/bin/env python3
"""Phase R: 친밀도 승급 조건 · 선물 아이템 10종 · 예술(ye) 친밀도 보너스 · 국가무형유산 10종(유산/답사록/퀘스트/춤·노래 스킬) · 도시 공연 메뉴 데이터 반영.

모든 data/*.json 변경을 멱등하게 적용한다.
"""
import sys
from collections import defaultdict
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from common import load, save  # noqa: E402


GIFTS = [
    # 제작 가능 선물 6종
    {
        "id": "gift_silk_knot",
        "name": "오색 비단 매듭 노리개",
        "tier": 1,
        "kind": "gift",
        "price": 45,
        "weight": 0.2,
        "icon_item": "mat_silk_thread",
        "gift_bond": 12,
        "gift_tags": ["artisan", "scholar"],
        "desc": "명주실과 삼베를 정성껏 엮은 전통 매듭. 동행에게 건네면 친밀도가 크게 오른다.",
        "craft": {
            "book": "bk_tool_gongbang",
            "facility": "gongbang",
            "materials": [{"id": "mat_silk_thread", "qty": 1}, {"id": "mat_hemp", "qty": 1}],
        },
    },
    {
        "id": "gift_bamboo_fan",
        "name": "청죽 합죽선",
        "tier": 1,
        "kind": "gift",
        "price": 50,
        "weight": 0.3,
        "icon_item": "mat_bamboo",
        "gift_bond": 12,
        "gift_tags": ["scholar"],
        "desc": "대나무 살과 한지를 붙여 만든 시원한 부채. 선비와 문인 동료가 특히 반긴다.",
        "craft": {
            "book": "bk_tool_carpenter",
            "facility": "carpenter",
            "materials": [{"id": "mat_bamboo", "qty": 2}, {"id": "mat_mulberry", "qty": 1}],
        },
    },
    {
        "id": "gift_honey_yakgwa",
        "name": "꿀 약과 꾸러미",
        "tier": 1,
        "kind": "gift",
        "price": 40,
        "weight": 0.4,
        "icon_item": "food_honey",
        "gift_bond": 10,
        "gift_tags": ["artisan", "spiritual", "scholar"],
        "desc": "참꿀에 잰 고소한 약과 꾸러미. 누구와 나누어 먹어도 웃음이 피어난다.",
        "craft": {
            "book": "bk_food_gaekju",
            "facility": "jumak",
            "materials": [{"id": "food_honey", "qty": 1}, {"id": "food_rice_mal", "qty": 1}],
        },
    },
    {
        "id": "gift_incense_pouch",
        "name": "백단 향낭 주머니",
        "tier": 2,
        "kind": "gift",
        "price": 85,
        "weight": 0.2,
        "icon_item": "item_scent_pouch",
        "gift_bond": 15,
        "gift_tags": ["spiritual"],
        "desc": "향긋한 약재를 곱게 빻아 비단 주머니에 담은 향낭. 스님·도사·심방 동료가 아낀다.",
        "craft": {
            "book": "bk_med_temple",
            "facility": "yakbang",
            "materials": [{"id": "herb_danggwi", "qty": 2}, {"id": "mat_silk_thread", "qty": 1}],
        },
    },
    {
        "id": "gift_inkstone",
        "name": "송연 벼루와 묵 세트",
        "tier": 2,
        "kind": "gift",
        "price": 110,
        "weight": 0.6,
        "icon_item": "mat_songyeon",
        "gift_bond": 16,
        "gift_tags": ["scholar"],
        "desc": "소나무 그을음 먹과 단단한 벼루 한 벌. 글을 사랑하는 동행의 마음을 사로잡는다.",
        "craft": {
            "book": "bk_tool_gongbang",
            "facility": "gongbang",
            "materials": [{"id": "mat_songyeon", "qty": 1}, {"id": "mat_wood", "qty": 1}, {"id": "mat_lacquer", "qty": 1}],
        },
    },
    {
        "id": "gift_najeon_box",
        "name": "나전칠기 패물함",
        "tier": 3,
        "kind": "gift",
        "price": 220,
        "weight": 0.5,
        "icon_item": "mat_mother_of_pearl",
        "gift_bond": 20,
        "gift_tags": ["artisan", "scholar"],
        "desc": "옻칠 위에 영롱한 자개를 박아 만든 고급 패물함. 귀한 예물로 손색이 없다.",
        "craft": {
            "book": "bk_tool_gongbang",
            "facility": "gongbang",
            "materials": [{"id": "mat_lacquer", "qty": 2}, {"id": "mat_mother_of_pearl", "qty": 2}, {"id": "mat_jade", "qty": 1}],
        },
    },
    # 무형유산 퀘스트 특수 선물 4종
    {
        "id": "gift_pansori_fan",
        "name": "명창의 홍칠 합죽선",
        "tier": 2,
        "kind": "gift",
        "price": 160,
        "weight": 0.3,
        "icon_item": "eq_c2_fan",
        "gift_bond": 18,
        "gift_tags": ["scholar", "artisan"],
        "desc": "남원 판소리 명창이 장단을 맞추며 쓰던 홍칠 부채. 풍류를 아는 이에게 값진 선물이다.",
    },
    {
        "id": "gift_talchum_charm",
        "name": "하회 목각 탈 부적",
        "tier": 2,
        "kind": "gift",
        "price": 160,
        "weight": 0.2,
        "icon_item": "item_exorcism_talisman",
        "gift_bond": 18,
        "gift_tags": ["spiritual", "artisan"],
        "desc": "액운을 쫓고 복을 부르는 웃는 하회탈 작은 목각 노리개.",
    },
    {
        "id": "gift_jongmyo_jade",
        "name": "종묘 청옥 노리개",
        "tier": 3,
        "kind": "gift",
        "price": 260,
        "weight": 0.3,
        "icon_item": "mat_jade",
        "gift_bond": 22,
        "gift_tags": ["scholar", "spiritual"],
        "desc": "예악의 정갈한 기품을 담은 청옥 패물. 깊은 신뢰를 전하는 귀한 선물이다.",
    },
    {
        "id": "gift_arirang_flute",
        "name": "정선 오죽 피리",
        "tier": 3,
        "kind": "gift",
        "price": 250,
        "weight": 0.3,
        "icon_item": "item_caravan_pack",
        "gift_bond": 22,
        "gift_tags": ["artisan", "spiritual"],
        "desc": "정선의 맑은 대나무를 깎아 만든 피리. 밤길 야영에 맑은 가락을 더한다.",
    },
]

ART_SKILLS = [
    {
        "id": "sk_art_arirang_lament",
        "name": "아리랑 애원가",
        "owner": "hero",
        "art_kind": "song",
        "target": "allies",
        "ap_cost": 2,
        "power": 0.0,
        "element": "none",
        "affinity": "none",
        "cooldown": 3,
        "effects": {"party_heal_pct": 0.15, "gauge_boost": 120},
        "desc": "[예·노래] 아리랑 가락을 읊어 아군 전체 HP를 15% 회복하고 행동 게이지를 120 끌어올립니다. (2AP · 대기 3턴)",
    },
    {
        "id": "sk_art_pansori_cry",
        "name": "판소리 득음 일갈",
        "owner": "hero",
        "art_kind": "song",
        "target": "enemies",
        "ap_cost": 2,
        "power": 0.95,
        "element": "none",
        "affinity": "none",
        "cooldown": 2,
        "effects": {"debuff": {"def_pct": -0.15}, "buff_turns": 2},
        "desc": "[예·노래] 폭포를 가르는 득음의 사자후로 적 전체를 타격(0.95)하고 2턴간 방어력을 15% 낮춥니다. (2AP · 대기 2턴)",
    },
    {
        "id": "sk_art_seodo_chant",
        "name": "서도소리 수심가",
        "owner": "hero",
        "art_kind": "song",
        "target": "enemy",
        "ap_cost": 2,
        "power": 1.15,
        "element": "none",
        "affinity": "none",
        "cooldown": 2,
        "effects": {"status": {"id": "charm", "turns": 1, "chance": 0.45}},
        "desc": "[예·노래] 애절한 서도 가락으로 적 하나를 흔들어 타격(1.15)하고 45% 확률로 1턴 홀립니다. (2AP · 대기 2턴)",
    },
    {
        "id": "sk_art_gayageum_wave",
        "name": "가야금 산조 파동",
        "owner": "hero",
        "art_kind": "song",
        "target": "enemies",
        "ap_cost": 2,
        "power": 0.85,
        "element": "none",
        "affinity": "none",
        "cooldown": 2,
        "effects": {"gauge_push": 180},
        "desc": "[예·노래] 우륵의 가야금 파동으로 적 전체를 타격(0.85)하고 행동 게이지를 180 밀어냅니다. (2AP · 대기 2턴)",
    },
    {
        "id": "sk_art_jongmyo_ode",
        "name": "종묘 아악 합주",
        "owner": "hero",
        "art_kind": "song",
        "target": "allies",
        "ap_cost": 3,
        "power": 0.0,
        "element": "none",
        "affinity": "none",
        "cooldown": 4,
        "effects": {"party_heal_pct": 0.20, "buff": {"atk_pct": 0.20, "def_pct": 0.20}, "buff_turns": 3},
        "desc": "[예·노래] 웅장한 종묘제례악 장단으로 아군 전체 HP 20% 회복 및 3턴간 공격·방어를 20% 높입니다. (3AP · 대기 4턴)",
    },
    {
        "id": "sk_art_tightrope_step",
        "name": "어름산이 줄타기 춤",
        "owner": "hero",
        "art_kind": "dance",
        "target": "self",
        "ap_cost": 2,
        "power": 0.0,
        "element": "none",
        "affinity": "none",
        "cooldown": 3,
        "effects": {"buff": {"speed_pct": 0.20}, "buff_turns": 3, "gauge_boost": 220},
        "desc": "[예·춤] 외줄 위를 내닫는 재주 몸놀림으로 3턴간 속도 +20%, 행동 게이지를 220 즉시 얻습니다. (2AP · 대기 3턴)",
    },
    {
        "id": "sk_art_mask_satire",
        "name": "관노 탈춤 풍자",
        "owner": "hero",
        "art_kind": "dance",
        "target": "enemies",
        "ap_cost": 2,
        "power": 0.70,
        "element": "none",
        "affinity": "none",
        "cooldown": 2,
        "effects": {"debuff": {"atk_pct": -0.20}, "buff_turns": 2},
        "desc": "[예·춤] 강릉 관노탈의 익살 춤사위로 적 전체를 조롱하며 타격(0.70)해 2턴간 공격력을 20% 낮춥니다. (2AP · 대기 2턴)",
    },
    {
        "id": "sk_art_ganggang_circle",
        "name": "강강술래 원무",
        "owner": "hero",
        "art_kind": "dance",
        "target": "allies",
        "ap_cost": 3,
        "power": 0.0,
        "element": "none",
        "affinity": "none",
        "cooldown": 4,
        "effects": {"cleanse": True, "buff": {"atk_pct": 0.15, "speed_pct": 0.15}, "buff_turns": 3},
        "desc": "[예·춤] 둥근 달빛 원무로 아군 전체의 상태이상을 해제하고 3턴간 공격·속도를 15% 높입니다. (3AP · 대기 4턴)",
    },
    {
        "id": "sk_art_talchum_step",
        "name": "탈춤 쾌지나 칭칭",
        "owner": "hero",
        "art_kind": "dance",
        "target": "enemy",
        "ap_cost": 2,
        "power": 1.50,
        "element": "none",
        "affinity": "none",
        "cooldown": 1,
        "effects": {"gauge_boost": 150},
        "desc": "[예·춤] 하회탈의 신명 나는 어깨춤으로 적 하나를 힘차게 타격(1.50)하고 행동 게이지를 150 얻습니다. (2AP · 대기 1턴)",
    },
    {
        "id": "sk_art_sword_dance",
        "name": "진주 검무 연참",
        "owner": "hero",
        "art_kind": "dance",
        "target": "enemy",
        "ap_cost": 3,
        "power": 1.95,
        "element": "weapon",
        "affinity": "weapon",
        "cooldown": 2,
        "effects": {"def_ignore": 0.20},
        "desc": "[예·춤] 화려한 쌍검 춤사위로 방어를 20% 꿰뚫어 적 하나에게 치명적인 연격을 가합니다. (위력 1.95 · 3AP · 대기 2턴)",
    },
]

INTANGIBLE_10 = [
    {
        "hid": "her_int_jongmyo_music",
        "name": "종묘제례악(보태평·정대업)",
        "node": "ND_02_CITY_HANYANGGYEONGJO",
        "region": "MAP_02",
        "tier": 3,
        "minigame": "mg_jeonggan",
        "desc": "세종과 세조 대에 정비된 조선 왕실의 제례 음악과 일무. 편종·편경의 엄숙한 아악 장단이 하늘과 조상을 잇는다.",
        "qid": "q_art_01_jongmyo_music",
        "qname": "【무형유산】 종묘 장악원의 보태평 일무",
        "skill": "sk_art_jongmyo_ode",
        "gift": "gift_jongmyo_jade",
        "ye_req": 1,
        "npc": "npc:scholar:장악원 전악",
        "intro": "종묘 춘향대제 연습을 앞두고 편종과 정간보 가락을 맞출 풍류객을 찾고 있습니다.",
        "step_text": "궁중 아악의 장단을 고르고 일무의 팔 동작을 익혀 장악원의 어른들께 선보입니다.",
        "outro": "장중한 보태평 장단이 하늘에 닿았군요. 아악 합주의 비결과 청옥 노리개를 전합니다.",
    },
    {
        "hid": "her_int_anseong_namsadang",
        "name": "안성 남사당놀이(줄타기·풍물)",
        "node": "ND_02_TOWN_ANSEONG",
        "region": "MAP_02",
        "tier": 1,
        "minigame": "mg_tightrope",
        "desc": "안성 바우덕이 패로 이름 높던 떠돌이 유랑 예인 집단의 종합 연희. 외줄 타기와 상모 돌리기가 장터를 들썩인다.",
        "qid": "q_art_02_anseong_tightrope",
        "qname": "【무형유산】 안성 장터 어름산이의 외줄",
        "skill": "sk_art_tightrope_step",
        "gift": None,
        "ye_req": 0,
        "npc": "npc:traveler:꼭두쇠",
        "intro": "안성 닷새장을 앞두고 줄광대가 발목을 다쳤으니, 균형 감각이 뛰어난 분이 도와주셔야겠소!",
        "step_text": "장터 마당에 높게 맨 삼줄 위에서 부채를 들고 리듬에 맞춰 몸놀림을 익힙니다.",
        "outro": "구경꾼들이 구름처럼 몰려와 엽전을 던지누나! 어름산이의 민첩한 발놀림을 전수받았다.",
    },
    {
        "hid": "her_int_gangneung_danoje",
        "name": "강릉 단오제(관노가면극)",
        "node": "ND_04_CITY_GANGREUNGDAEDOHOBU",
        "region": "MAP_04",
        "tier": 2,
        "minigame": "mg_jeonggan",
        "desc": "대관령 국사성황신을 모시며 단오 무렵 펼쳐지는 강릉의 큰 굿과 말 없는 탈춤 관노가면극. 풍요와 화해를 기원한다.",
        "qid": "q_art_03_gangneung_dano",
        "qname": "【무형유산】 강릉 남대천 단오 굿과 관노탈",
        "skill": "sk_art_mask_satire",
        "gift": None,
        "ye_req": 0,
        "npc": "npc:elder:단오 도가 어른",
        "intro": "대관령 성황님을 모시는 단오 굿판에 관노가면극의 해학 장단을 살려 볼 이가 필요하네.",
        "step_text": "양반광대와 소매각시 탈의 동작을 맞춰 보며 남대천 장터의 흥을 북돋습니다.",
        "outro": "말 한마디 없이도 백성들이 배를 잡고 웃는구나! 해학의 탈춤 몸짓을 익혔습니다.",
    },
    {
        "hid": "her_int_jeongseon_arirang",
        "name": "정선 아리랑",
        "node": "ND_04_TOWN_JEONGSEON",
        "region": "MAP_04",
        "tier": 3,
        "minigame": "mg_jeonggan",
        "desc": "고려 말 충신들의 절개와 강원 산골 백성들의 애환이 구전 민요로 굳어진 정선의 대표 소리. 구슬픈 메나리조가 계곡을 울린다.",
        "qid": "q_art_04_jeongseon_arirang",
        "qname": "【무형유산】 아우라지 뱃사공의 정선 아리랑",
        "skill": "sk_art_arirang_lament",
        "gift": "gift_arirang_flute",
        "ye_req": 1,
        "npc": "npc:traveler:정선 소리꾼",
        "intro": "아우라지 뗏목꾼들이 긴 강물을 내려가며 부르던 본토 아리랑 가사를 채록해 주시겠소?",
        "step_text": "강바람 소리에 장단을 얹어 정선 산촌 어르신들의 구전 사설을 받아 적고 따라 부릅니다.",
        "outro": "아라리가 났네! 고단한 일행의 마음을 다독이는 애원가와 오죽 피리를 선물 받았습니다.",
    },
    {
        "hid": "her_int_chungju_gayageum",
        "name": "우륵 가야금 산조 · 탄금대 가락",
        "node": "ND_05_CITY_CHUNGJUMOK",
        "region": "MAP_05",
        "tier": 2,
        "minigame": "mg_jeonggan",
        "desc": "악성 우륵이 가야금을 탔다는 충주 탄금대의 전승 가락. 열두 줄의 농현과 진양조·자진모리가 강물처럼 흐른다.",
        "qid": "q_art_05_chungju_gayageum",
        "qname": "【무형유산】 탄금대 열두 줄 가야금 산조",
        "skill": "sk_art_gayageum_wave",
        "gift": None,
        "ye_req": 0,
        "npc": "npc:scholar:탄금대 악사",
        "intro": "우륵 선생의 옛 터에서 열두 줄 가야금의 맑은 튕김과 파동 가락을 이어 갈 제자를 찾소.",
        "step_text": "달천 강가 바위에 앉아 진양조에서 휘모리로 몰아치는 손끝 기예를 연마합니다.",
        "outro": "거친 여울도 선율 앞에 잦아드는구려. 가야금 산조 파동 술법을 익혔습니다.",
    },
    {
        "hid": "her_int_namwon_pansori",
        "name": "남원 판소리(춘향가 동편제)",
        "node": "ND_07_CITY_NAMWONDOHOBU",
        "region": "MAP_07",
        "tier": 2,
        "minigame": "mg_jeonggan",
        "desc": "북 하나와 부채 한 자루에 기대어 사설과 창, 발림을 혼자 이끌어 가는 전라도 판소리 동편제의 본고장.",
        "qid": "q_art_06_namwon_pansori",
        "qname": "【무형유산】 광한루 명창의 동편제 득음",
        "skill": "sk_art_pansori_cry",
        "gift": "gift_pansori_fan",
        "ye_req": 0,
        "npc": "npc:scholar:남원 명창",
        "intro": "광한루 봄놀이 마당에서 북 장단에 맞춰 속 시원한 동편제 한 대목을 펼쳐 보고 싶지 않소?",
        "step_text": "지리산 계곡 물소리를 넘어서는 통성과 북채 추임새를 맞추며 목을 틔웁니다.",
        "outro": "얼씨구, 그 목청이면 삼산이 울리겠네! 득음 일갈의 기개와 명창의 합죽선을 받았습니다.",
    },
    {
        "hid": "her_int_jindo_ganggang",
        "name": "진도 강강술래 · 남도 풍물",
        "node": "ND_08_TOWN_JINDO",
        "region": "MAP_08",
        "tier": 2,
        "minigame": "mg_jeonggan",
        "desc": "임진왜란 때 왜군을 속이기 위해 밤마다 모닥불을 돌며 노래했다는 남해안의 원무. 둥근 손잡기와 합창이 공동체를 잇는다.",
        "qid": "q_art_07_jindo_ganggang",
        "qname": "【무형유산】 한가위 달밤 진도 강강술래",
        "skill": "sk_art_ganggang_circle",
        "gift": None,
        "ye_req": 0,
        "npc": "npc:elder:진도 큰어머니",
        "intro": "남해 파도 소리에 맞춰 마을 사람들이 손을 잡고 도는 강강술래 원무에 어울려 보겠나?",
        "step_text": "늦은 강강술래부터 잦은 강강술래, 덕석몰이 가락까지 일행과 발을 맞춥니다.",
        "outro": "둥글게 손을 맞잡으니 온몸의 피로가 씻겨 나가네! 강강술래 원무 비결을 배웠습니다.",
    },
    {
        "hid": "her_int_andong_hahoetal",
        "name": "안동 하회별신굿탈놀이",
        "node": "ND_09_CITY_ANDONGDAEDOHOBU",
        "region": "MAP_09",
        "tier": 2,
        "minigame": "mg_tightrope",
        "desc": "오리나무로 깎은 하회탈을 쓰고 무동마당·백정마당·양반선비마당을 펼치며 양반의 허례를 웃음으로 승화시킨 탈놀이.",
        "qid": "q_art_08_andong_hahoetal",
        "qname": "【무형유산】 하회마을 별신굿 탈놀이 한판",
        "skill": "sk_art_talchum_step",
        "gift": "gift_talchum_charm",
        "ye_req": 0,
        "npc": "npc:merchant:탈방 장인",
        "intro": "각시탈과 이매탈을 닦아 두고 별신굿 마당의 쾌지나 칭칭 장단을 맞출 일손을 기다렸소!",
        "step_text": "부네·할미·양반 탈의 성격을 몸짓에 담아 풍물패와 흥겨운 어깨춤을 추어 봅니다.",
        "outro": "좋다! 어화둥둥 마당이 살아나누나! 탈춤 쾌지나 칭칭과 목각 탈 부적을 얻었습니다.",
    },
    {
        "hid": "her_int_jinju_geommu",
        "name": "진주 검무 · 통영 오광대",
        "node": "ND_10_CITY_JINJUMOK",
        "region": "MAP_10",
        "tier": 3,
        "minigame": "mg_tightrope",
        "desc": "신라 황창랑 설화에서 비롯되어 진주 교방에서 예술로 승화된 장검 춤. 우아한 전립과 칼끝의 예리한 기개가 어우러진다.",
        "qid": "q_art_09_jinju_sword_dance",
        "qname": "【무형유산】 촉석루 남강 바람 속 진주 검무",
        "skill": "sk_art_sword_dance",
        "gift": None,
        "ye_req": 1,
        "npc": "npc:soldier:진주 교방 사범",
        "intro": "촉석루 앞뜰에서 호국 영령을 기리며 추던 진주 검무의 매서운 칼끝 궤적을 익혀 보겠소?",
        "step_text": "부드러운 몸짓 끝에 찰나의 칼빛을 실어 허공을 가르는 한삼과 검술 호흡을 맞춥니다.",
        "outro": "춤이 곧 검이고 검이 곧 춤이로다! 진주 검무 연참을 완전히 터득했습니다.",
    },
    {
        "hid": "her_int_pyeongyang_seodo",
        "name": "평양 서도소리(수심가·배뱅이굿)",
        "node": "ND_13_CITY_PYEONGYANGBU",
        "region": "MAP_13",
        "tier": 2,
        "minigame": "mg_jeonggan",
        "desc": "대동강 유역에서 불리던 콧소리와 잦은 떠는 목이 특징인 서도민요와 익살극 배뱅이굿. 듣는 이의 넋을 쏙 빼놓는다.",
        "qid": "q_art_10_pyeongyang_seodo",
        "qname": "【무형유산】 부벽루의 서도소리 수심가",
        "skill": "sk_art_seodo_chant",
        "gift": None,
        "ye_req": 0,
        "npc": "npc:scholar:서도 명창",
        "intro": "대동강 연광정과 부벽루에 울려 퍼지는 서도소리만의 깊은 요성을 직접 들어 보시오.",
        "step_text": "콧소리로 꺾어 넘기는 수심가 시김새와 재담이 어우러진 배뱅이굿 대목을 따라 부릅니다.",
        "outro": "관서 팔경이 소리 한 자락에 다 담겼구먼! 서도소리 수심가 비법을 전수받았습니다.",
    },
]


def upsert_rows(rows, additions):
    by_id = {r["id"]: i for i, r in enumerate(rows)}
    added = 0
    for item in additions:
        rid = item["id"]
        if rid in by_id:
            rows[by_id[rid]] = dict(item)
        else:
            rows.append(dict(item))
            by_id[rid] = len(rows) - 1
            added += 1
    return added


def main():
    ov = load("00_overview.json")
    reg_doc = load("regions.json")
    her_doc = load("01_heritage.json")
    mt_doc = load("05_materials.json")
    lg_doc = load("06_life_gear.json")
    sk_doc = load("14_skills.json")
    bk_doc = load("15_recipe_books.json")
    ck_doc = load("19_classes_knowledge.json")
    st_doc = load("24_story.json")

    # 1. 00_overview.json: 무형유산 퀘스트 배율 · 승급 친밀도 요구량 · 도시 공연
    ov.setdefault("economy", {}).setdefault("quest_type_mult", {})["intangible_art"] = {"rep": 0.55, "money": 0.35}
    ov.setdefault("companion_promotion", {})["bond_req"] = {"2": 20, "3": 40, "4": 60, "5": 85}
    ov.setdefault("facilities", {})["city_perform"] = {"hours": 2, "fatigue": 12, "ye_xp": 32}

    # 2. 19_classes_knowledge.json: 예술(ye) 전역 친밀도 보너스(+8%/랭크)
    ck_doc.setdefault("life_effects", {})["ye"] = {
        "bond_gain_pct": 0.08,
        "camp_fatigue": 2,
        "heritage_rep_pct": 0.01,
    }

    # 3. 05_materials.json + 15_recipe_books.json: 선물 10종
    upsert_rows(mt_doc["materials"], GIFTS)
    books_by_id = {b["id"]: b for b in bk_doc["books"]}
    for g in GIFTS:
        cr = g.get("craft")
        if cr and cr["book"] in books_by_id:
            ul = books_by_id[cr["book"]].setdefault("unlocks", [])
            if g["id"] not in ul:
                ul.append(g["id"])

    # 4. 14_skills.json: 춤/노래(예술) 스킬 10종
    upsert_rows(sk_doc["skills"], ART_SKILLS)

    # 5. 01_heritage.json + 06_life_gear.json + regions.json: 국가무형유산 10건 & 답사록 10권
    nodes_by_id = {n["id"]: n for n in reg_doc["nodes"]}
    adj_nodes = defaultdict(list)
    for e in reg_doc.get("edges", []):
        adj_nodes[e["a"]].append(e["b"])
        adj_nodes[e["b"]].append(e["a"])
    nodes_by_reg = defaultdict(list)
    for n in reg_doc["nodes"]:
        if not n.get("hidden"):
            nodes_by_reg[n["region"]].append(n["id"])

    her_add = []
    rec_add = []
    quest_add = []
    narratives = st_doc.setdefault("narratives", {})

    for item in INTANGIBLE_10:
        hid = item["hid"]
        nid = item["node"]
        reg = item["region"]
        tier = int(item["tier"])
        rec_id = "rec_" + hid

        her_add.append({
            "id": hid,
            "name": item["name"],
            "node": nid,
            "region": reg,
            "category": "scenic",
            "tier": tier,
            "reward": rec_id,
            "lore": "역사",
            "hidden": False,
            "node_type": nodes_by_id[nid].get("type", "city"),
            "minigame": item["minigame"],
            "designation": "국가무형유산",
            "desc": item["desc"],
            "public_data": {
                "provider": "국가유산청",
                "license": "공공누리 제1유형(출처표시)",
                "ccbaKdcd": "",
                "ccbaAsno": "",
                "ccbaCtcd": "",
                "source_url": "",
                "description": "",
            },
        })
        rec_add.append({
            "id": rec_id,
            "name": f"《{item['name']} 답사록》",
            "slot": "record",
            "tier": tier,
            "icon": "icon_scroll_jokja.png",
            "buffs": {
                "reputation_gain": 0.03 if tier == 1 else (0.04 if tier == 2 else 0.06),
            },
        })

        # 동선: 시작 노드 + 동일 권역 내 비은닉 인접(또는 같은 권역) 1노드 (2노드 사이드 퀘스트 규칙 준수)
        partner = ""
        for cand in adj_nodes.get(nid, []):
            cn = nodes_by_id.get(cand)
            if cn and cn["region"] == reg and not cn.get("hidden") and cand != nid:
                partner = cand
                break
        if not partner:
            for cand in nodes_by_reg.get(reg, []):
                if cand != nid:
                    partner = cand
                    break
        route = [nid, partner]

        rw = {
            "money": 250 * tier,
            "knowledge_xp": {"ye": 45 + tier * 10, "sa": 15},
            "learn_skill": item["skill"],
        }
        if item.get("gift"):
            rw["item"] = item["gift"]
        av = {"region": reg}
        if item.get("ye_req", 0) > 0:
            av["min_knowledge"] = {"ye": int(item["ye_req"])}

        qid = item["qid"]
        quest_add.append({
            "id": qid,
            "name": item["qname"],
            "tier": tier,
            "type": "intangible_art",
            "rules": "side_quest_rules",
            "min_rank": 1 if tier <= 2 else 2,
            "route": route,
            "reward": rw,
            "avail": av,
        })

        nm0 = nodes_by_id[route[0]]["name"]
        nm1 = nodes_by_id[route[1]]["name"]
        narratives["quest:" + qid] = {
            "status": "edited",
            "title": item["qname"],
            "intro": {
                "bg": route[0],
                "cast": ["hero", item["npc"]],
                "lines": [
                    {"who": item["npc"], "text": item["intro"]},
                    {"who": "hero", "text": f"좋습니다! {nm0}에서 {nm1}까지 다니며 이 가락과 춤을 배워 보겠습니다."},
                ],
            },
            "steps": [
                {
                    "bg": route[0],
                    "cast": ["hero", item["npc"]],
                    "lines": [
                        {"who": item["npc"], "text": item["step_text"]},
                        {"who": "hero", "text": f"{nm0} 마당의 장단과 몸짓이 손에 익기 시작했습니다."},
                    ],
                },
                {
                    "bg": route[1],
                    "cast": ["hero", item["npc"]],
                    "lines": [
                        {"who": item["npc"], "text": f"{nm1} 사람들도 모두 장단을 맞추며 박수를 치는군요!"},
                        {"who": "hero", "text": f"{nm1}에서도 흥이 끊이지 않는군요. 이제 온전히 몸에 새겼습니다."},
                    ],
                },
            ],
            "outro": {
                "bg": route[-1],
                "cast": ["hero", item["npc"]],
                "lines": [
                    {"who": item["npc"], "text": item["outro"]},
                    {"who": "hero", "text": "값진 우리 가락과 춤을 끝까지 이어 가겠습니다!"},
                ],
            },
        }

    upsert_rows(her_doc["heritage"], her_add)
    upsert_rows(lg_doc["life_gear"], rec_add)
    upsert_rows(st_doc["quests"], quest_add)

    # regions.json heritage_ids 동기화 (validate_data: node heritage_ids == her_by_node)
    her_by_node = defaultdict(list)
    for h in her_doc["heritage"]:
        her_by_node[h["node"]].append(h["id"])
    for n in reg_doc["nodes"]:
        hids = sorted(her_by_node.get(n["id"], []))
        if len(hids) > 1 or ("heritage_ids" in n and hids):
            n["heritage_ids"] = hids
            if "heritage" in n and n["heritage"] not in hids:
                n.pop("heritage", None)
        elif len(hids) == 1:
            if "heritage_ids" in n:
                n["heritage_ids"] = hids
            else:
                n["heritage"] = hids[0]

    save("00_overview.json", ov)
    save("regions.json", reg_doc)
    save("01_heritage.json", her_doc)
    save("05_materials.json", mt_doc)
    save("06_life_gear.json", lg_doc)
    save("14_skills.json", sk_doc)
    save("15_recipe_books.json", bk_doc)
    save("19_classes_knowledge.json", ck_doc)
    save("24_story.json", st_doc)

    print(
        f"[phase_r_art_bond] 선물 {len(GIFTS)}종 · 춤/노래 스킬 {len(ART_SKILLS)}종 · 무형유산 {len(her_add)}건 · 예술 퀘스트 {len(quest_add)}편 반영 완료"
    )


if __name__ == "__main__":
    main()
