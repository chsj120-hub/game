#!/usr/bin/env python3
"""콘텐츠 확충(2차) — 이벤트·권역 적·무예 단조 장비·탈것 퀘스트·작설차, 제주 김만덕 시나리오와 튜토리얼·도움말.
여러 번 실행해도 결과가 같다(generated="content2" 행만 교체). 파이프라인에서 craft_trade_update 다음에 실행.

  20_events.json      역사·설화 이벤트 +10, 시나리오 메인(data_src/scenarios/*.json — 김만덕 편 등)
  12_enemies.json     권역 적 +6 (제주 도채비·영감, 황당선, 북방 마적, 멧돼지 떼, 반달곰)
  02_equipment.json   무예 단조서 3권(당파창·등패·편곤) 장비
  07_mounts.json      4등급 탈것 퀘스트 +2 (제주 헌마, 경강 조운선) + 14 탈것 스킬
  09_herbal_recipes   작설차
  23_tutorial.json    시나리오(시작 설정) · 튜토리얼 단계 · 도움말 항목  (신규 시트)
"""
from common import load, save
import scenario_lib

TAG = "content2"


def keep(rows):
    return [r for r in rows if r.get("generated") != TAG]


def tag(rows):
    return [{**r, "generated": TAG} for r in rows]


# ================================================================ 역사·설화 이벤트 (동선 규칙: T1·2 같은 권역 2곳, T3·4 인접 2~3권역 3곳, T5 3~5권역 4~5곳)
EVENTS = [
    {"id": "ev_jeju_seolmundae", "name": "설문대할망의 치마폭", "lore": "설화", "type": "event", "tier": 1,
     "trigger": {"region": "MAP_17", "rank_min": 1},
     "stages": [
         {"node": "ND_17_SCENIC_SEONGSANILCHULBONG", "action": "talk", "who": "npc:haenyeo:해녀 할망",
          "text": "해녀 할망이 들려준다. '옛날 설문대할망이 치마폭에 흙을 담아 날라 한라산을 쌓았지. 치마 터진 구멍으로 흘린 흙이 오름이 되었고.'"},
         {"node": "ND_17_TOWN_SEOGWIPO", "action": "choice", "who": "npc:seodang_kid:포구 아이",
          "text": "포구 아이들이 할망이 명주 속옷 한 벌만 지어 주면 육지까지 다리를 놓아 주겠다 했다는 대목을 묻는다. 어떻게 답할까?",
          "choices": [{"id": "island", "text": "'명주가 모자라 다리가 끊겼으니, 섬사람은 배와 바람을 믿어야지.'", "effects": {"knowledge_xp": {"sang": 30}}},
                      {"id": "legend", "text": "'오름 하나하나가 할망의 발자국이란다.' 전설을 끝까지 들려준다", "effects": {"knowledge_xp": {"seon": 30}}}]}],
     "deadline_days": 30, "fail_safe": {"mode": "time_decay", "text": "마을 심방이 굿판에서 설문대할망 본풀이를 불러 이야기가 이어졌다."},
     "codex": "제주 창조 여신 설문대할망 설화. 한라산과 360여 오름의 기원을 말한다."},
    {"id": "ev_jeju_yeongdeung", "name": "영등할망 맞이", "lore": "설화", "type": "event", "tier": 2,
     "trigger": {"region": "MAP_17", "rank_min": 1, "solar_terms": ["경칩", "춘분", "청명"]},
     "stages": [
         {"node": "ND_17_CITY_JEJUMOKJEJUEUPSEONG", "action": "talk",
          "text": "음력 2월, 바람의 신 영등할망이 섬에 드는 달이다. 건입포 칠머리당에서 해녀와 선주들이 굿 채비를 한다."},
         {"node": "ND_17_FORT_HWABUKJIN", "action": "minigame",
          "text": "영등 송별제 — 짚배를 띄워 보내며 장단을 맞춘다(정간보 박자).", "minigame": "mg_jeonggan"}],
     "deadline_days": 30, "fail_safe": {"mode": "time_decay", "text": "심방들이 영등굿을 무사히 마치고 영등할망을 떠나보냈다."},
     "codex": "제주 칠머리당 영등굿(국가무형유산). 바람의 신에게 해녀·어부의 무사와 풍어를 빈다."},
    {"id": "ev_jeju_hwangdang", "name": "차귀 앞바다의 황당선", "lore": "역사", "type": "event", "tier": 2,
     "trigger": {"region": "MAP_17", "rank_min": 2},
     "stages": [
         {"node": "ND_17_FORT_CHAGWIJIN", "action": "battle", "who": "npc:juksun_soldier:차귀진 수군",
          "text": "정체 모를 이양선(황당선)이 차귀도에 닻을 내리고 포구 물자를 약탈한다. 진졸과 함께 막아선다.",
          "waves": [["en_hwangdangseon", "en_hwangdangseon"], ["en_hwangdangseon", "en_pirate"]]},
         {"node": "ND_17_TOWN_DAEJEONGHYEON", "action": "choice", "who": "npc:hyeongam:대정현감",
          "text": "붙잡은 선원들은 말이 통하지 않는다. 대정현감이 처리를 묻는다.",
          "choices": [{"id": "report", "text": "문정(問情)하여 장계를 올린다", "effects": {"knowledge_xp": {"yu": 40}}},
                      {"id": "trade", "text": "싣고 온 물건을 몰래 사들인다", "effects": {"money_mult": 1.3}}]}],
     "deadline_days": 30, "fail_safe": {"mode": "time_decay", "text": "제주목 군관이 출동해 황당선을 쫓아냈다."},
     "codex": "19세기 조선 연해에 출몰한 이양선(異樣船)·황당선(荒唐船). 해안 방어의 골칫거리였다."},
    {"id": "ev_jeju_folklore_side", "name": "탐라의 숨결 — 용두암과 용연 기우제", "lore": "설화", "type": "event", "tier": 1,
     "trigger": {"region": "MAP_17", "rank_min": 1},
     "stages": [
         {"node": "ND_17_CITY_JEJUMOKJEJUEUPSEONG", "action": "talk", "who": "npc:shaman:제주 심방",
          "text": "한라산 산신령의 옥구슬을 훔쳐 달아나다 화살을 맞고 바닷가에 굳어 버린 용두암의 용, 그리고 칠년 가뭄에 심방 고대정이 짚용으로 기우제를 올려 비를 부른 용연 전설이 구전으로 이어진다(삼성혈·칠머리당 소문 획득).",
          "effects": {"rumor": ["ND_17_SHRINE_SAMSEONGHYEOL", "ND_17_SHRINE_JEJUCHILMEORIDANG"]},
          "dialogue": {
              "bg": "res://assets/scenes/facility/inn.png",
              "cast": ["hero", "npc:shaman:제주 심방", "npc:granny:성안 할망"],
              "lines": [
                  {"who": "npc:granny:성안 할망", "text": "가뭄 기운이 감도는 포구엔 늘 옛 용의 이야기가 떠돌지. 바닷길 나서기 전에 심방의 말 한 자락 듣고 가구려."},
                  {"who": "npc:shaman:제주 심방", "text": "옛날 한라산 산신령의 옥구슬을 훔쳐 승천하려던 용이 산신령의 화살을 맞고 바닷가에 떨어져 몸은 잠기고 머리만 굳었다네. 그것이 바로 용두암이지."},
                  {"who": "hero@surprise", "text": "그럼 그 옆 깊은 연못 용연에도 얽힌 내력이 있겠군요?"},
                  {"who": "npc:shaman:제주 심방", "text": "칠년 대가뭄이 들었을 적에 심방 고대정이 짚으로 용을 엮어 용연에서 기우제를 올리니 비로소 단비가 쏟아졌다오. 지금도 삼성혈과 칠머리당 쪽에 그때 기운이 남아 있지."},
                  {"who": "hero@resolve", "text": "소문으로 전해진 삼성혈과 칠머리당, 그리고 한라산 너머 옥구슬 자취까지 꼭 내 발로 짚어 보겠소!"}
              ]
          }},
         {"node": "ND_17_TOWN_JOCHEON", "action": "choice", "who": "npc:haenyeo:조천 잠녀",
          "text": "조천 포구 바위 곁에서 잠녀가 용두암 옥구슬의 신비와 칠년 기우제 기록을 함께 들려준다. 어떤 눈으로 풀이할까?",
          "choices": [
              {"id": "seon_way", "text": "용두암 옥구슬의 신령한 기운을 선도(仙)의 눈으로 풀이한다",
               "effects": {"knowledge_xp": {"seon": 40}, "reputation": 10}},
              {"id": "sa_way", "text": "칠년 가뭄 기우제와 탐라 옛 기록을 사관(史)의 붓으로 적는다",
               "effects": {"knowledge_xp": {"sa": 40}, "reputation": 10}}
          ],
          "dialogue": {
              "bg": "res://assets/scenes/nodes/ND_17_TOWN_JOCHEON.png",
              "cast": ["hero", "npc:haenyeo:조천 잠녀"],
              "lines": [
                  {"who": "npc:haenyeo:조천 잠녀", "text": "성안 심방이 보냈수과? 우리 잠녀들한텐 용왕님 옥구슬 이야기도, 가뭄에 비 부른 기우제 이야기도 다 바다를 살리는 숨결이라우."},
                  {"who": "hero@resolve", "text": "이 전설의 본뜻을 어떤 시각으로 수첩에 정리해 둘까?"}
              ]
          }}],
     "deadline_days": 30,
     "fail_safe": {"mode": "time_decay", "text": "용두암과 용연 기우제 설화는 제주 포구 백성들의 입을 통해 오래 전해졌다."},
     "codex": "한라산 산신령의 옥구슬을 훔친 용두암 전설과 칠년 가뭄을 푼 용연 짚용 기우제 설화. 삼성혈·칠머리당 소문으로 이어진다."},
    {"id": "ev_jeju_gwana_commission", "name": "관아 의뢰 — 삼양 고개 산적과 탐라 유물", "lore": "역사", "type": "event", "tier": 1,
     "trigger": {"region": "MAP_17", "rank_min": 1},
     "stages": [
         {"node": "ND_17_STATION_SAMYANGCHAM", "action": "battle", "who": "npc:pojol:제주 포교",
          "text": "마을과 마을을 잇는 삼양 고개 길목에 화적패가 진을 치고 오가는 행인을 노린다. 화적패를 쫓아내고 도둑맞은 탐라 옛 유물을 되찾자!",
          "waves": [["en_bandit", "en_bandit"]],
          "effects": {"money": 120, "flag": ["jeju_bandit_cleared", "jeju_relic_found"]},
          "dialogue": {
              "bg": "res://assets/scenes/nodes/ND_17_STATION_SAMYANGCHAM.png",
              "cast": ["hero", "npc:pojol:제주 포교"],
              "lines": [
                  {"who": "npc:pojol:제주 포교", "text": "마침 잘 오셨소! 삼양참 고갯길에서 화적패가 마을 간 짐바리를 가로채고 관아 창고의 탐라 청동방울 유물까지 빼돌렸소!"},
                  {"who": "hero@angry", "text": "섬 교역로를 막고 귀한 유물까지 훔치다니, 관아 의뢰를 맡은 이상 여기서 물리치겠소!"}
              ]
          }},
         {"node": "ND_17_CITY_JEJUMOKJEJUEUPSEONG", "action": "talk", "who": "npc:official:제주 목사",
          "text": "삼양 고개 산적을 소탕하고 되찾은 탐라 옛 유물을 제주목 관아에 바친다. 목사는 포상 250냥과 함께 바다 건널 항해 허가증을 내려 준다.",
          "effects": {"money": 250, "reputation": 15, "flag": ["jeju_sail_permit"]},
          "dialogue": {
              "bg": "res://assets/scenes/facility/gwana.png",
              "cast": ["hero", "npc:official:제주 목사"],
              "lines": [
                  {"who": "hero@resolve", "text": "사또, 삼양참 길목의 화적패를 쫓아내고 궤짝에 숨겨져 있던 탐라 옛 방울 유물을 온전히 거두어 바칩니다."},
                  {"who": "npc:official:제주 목사", "text": "훌륭하구나! 고갯길이 열리고 유물도 제자리를 찾았다. 약조대로 포상 이백오십 냥과 뭍으로 오갈 항해 허가증을 내리노라!"}
              ]
          }}],
     "deadline_days": 30,
     "fail_safe": {"mode": "time_decay", "text": "제주목 관군이 삼양 고개 산적을 토벌하고 유물을 거두었다."},
     "codex": "제주목 관아의 의뢰로 마을 간 길목의 산적을 소탕하고 탐라 옛 유물을 되찾아 포상과 항해 허가증을 얻은 일화."},
    {"id": "ev_jeju_boatman_recruit", "name": "화북포의 사공 — 배 수리와 뱃사공 합류", "lore": "창작", "type": "event", "tier": 1,
     "trigger": {"region": "MAP_17", "rank_min": 1},
     "stages": [
         {"node": "ND_17_TOWN_AEWOL", "action": "talk", "who": "npc:teuri:애월 테우리",
          "text": "흉년 조짐이 도는 가운데 뭍에 내다 팔 제주 특산물(말총·미역)을 마을에서 챙겨 두고, 배 고칠 뱃사공을 찾아 화북진으로 향한다.",
          "effects": {"give": {"sp_jeju_malchong": 3, "sp_jeju_miyeok": 2}},
          "dialogue": {
              "bg": "res://assets/scenes/facility/market.png",
              "cast": ["hero", "npc:teuri:애월 테우리"],
              "lines": [
                  {"who": "npc:teuri:애월 테우리", "text": "올해 가뭄 들어 뭍과 오갈 배편이 귀한데 이렇게 마을 말총이랑 미역을 제값 쳐서 거두어 주니 살 것 같수다."},
                  {"who": "hero@resolve", "text": "부족한 곡식을 해남에서 바꿔 와야 합니다. 화북포에 물길 밝은 사공이 있다던데 맞나요?"},
                  {"who": "npc:teuri:애월 테우리", "text": "맞소! 배가 낡아 쉬고 있는 베테랑 뱃사공이 있수다. 이 말총과 미역부터 배에 싣고 가시게."}
              ]
          }},
         {"node": "ND_17_FORT_HWABUKJIN", "action": "talk", "who": "cp_c28",
          "text": "화북진 포구. 간절한 설득에 현지 뱃사공이 마음을 열고 낡은 배를 고쳐 함께 해남으로 건너가기로 한다(뱃사공 동료 합류 · 뱃삯 할인 · 물길 속도 상승).",
          "effects": {"recruit": "cp_c28", "flag": ["boat_repaired"]},
          "dialogue": {
              "bg": "res://assets/scenes/nodes/ND_17_FORT_HWABUKJIN.png",
              "cast": ["hero", "cp_c28"],
              "lines": [
                  {"who": "cp_c28", "text": "이 거친 제주 앞바다를 건너 해남까지 가겠다고요? 뱃판도 성치 않고 뭍 관문도 까다롭소."},
                  {"who": "hero@resolve", "text": "사공 어르신, 섬에 식량이 모자라기 전에 바다를 건너 곡식을 구해 와야 합니다. 배 수리비도 대고 특산물도 준비했으니 힘을 보태 주시오!"},
                  {"who": "cp_c28", "text": "허허… 그 뜻이 참으로 귀하구려! 오늘부터 내 배와 뱃길을 내어 드리리다. 뱃삯 걱정도 덜고 물살도 빠르게 가르리다!"}
              ]
          }}],
     "deadline_days": 30,
     "fail_safe": {"mode": "time_decay", "text": "화북포 뱃사공이 배 수리를 마치고 출항 채비를 갖추었다."},
     "codex": "화북포 현지 사공을 설득하고 배를 고쳐 동료로 맞은 일화. 사공이 동행하면 뱃삯이 할인되고 물길 이동이 빨라진다."},
    {"id": "ev_jeju_500_pot", "name": "오백장군과 설문대할망의 솥단지", "lore": "설화", "type": "event", "tier": 1,
     "trigger": {"region": "MAP_17", "rank_min": 1},
     "stages": [
         {"node": "ND_17_TEMPLE_GWANEUMSA", "action": "talk", "who": "npc:elder:한라산 약초 노인",
          "text": "한라산 기슭 관음사 곶자왈 길목에서 약초 노인이 설문대할망과 오백 아들(영실기암 오백장군)의 애절한 솥단지 설화를 들려준다.",
          "dialogue": {
              "bg": "res://assets/scenes/temple.png",
              "cast": ["hero", "npc:elder:한라산 약초 노인"],
              "lines": [
                  {"who": "npc:elder:한라산 약초 노인", "text": "저 위 영실기암 바위들이 어째서 다섯 백 장군이 울부짖는 모습인 줄 아시오?"},
                  {"who": "hero@sad", "text": "어머니 설문대할망의 솥단지 전설 말씀이시지요?"},
                  {"who": "npc:elder:한라산 약초 노인", "text": "그렇소. 흉년에 오백 아들을 먹이려 커다란 솥에 죽을 젓다 발을 헛디딘 어미와, 그 죽을 먹고 바위로 굳어 버린 아들들의 한이지. 저 너머 존자암 쪽 기슭에 아직 그 비전 구황식 손맛이 남아 있다더군."}
              ]
          }},
         {"node": "ND_17_TEMPLE_JONJAAM", "action": "talk", "who": "npc:seolmundae:설문대할망 환영",
          "text": "영실기암이 바라보이는 존자암 산길. 안개 사이로 스친 설문대할망의 자애로운 환영이 제주 구황 죽 비법(설문대 메밀죽 ×2)과 농(農) 지식을 남긴다.",
          "effects": {"give": {"fr_jeju_seolmundae_juk": 2}, "knowledge_xp": {"nong": 35}, "flag": ["jeju_500_pot_done"]},
          "dialogue": {
              "bg": "res://assets/scenes/nodes/ND_17_STUPA_HANRASANBAEKROKDAMMAAEMYEONGMUN.png",
              "cast": ["hero", "npc:seolmundae:설문대할망 환영"],
              "lines": [
                  {"who": "npc:seolmundae:설문대할망 환영", "text": "길손아… 험한 산길을 걸으며 굶주린 백성을 살피려는 그 마음, 옛 어미의 큰 솥과 닮았구나."},
                  {"who": "hero@resolve", "text": "할망… 섬사람들이 흉년에도 쓰러지지 않도록 따스한 구황식 조리법을 전수해 주십시오."},
                  {"who": "npc:seolmundae:설문대할망 환영", "text": "메밀과 바다 미역을 함께 끓여 배를 채우고 기운을 살리거라. 솥의 온기가 너의 길을 지킬 것이다."}
              ]
          }}],
     "deadline_days": 30,
     "fail_safe": {"mode": "time_decay", "text": "한라산 기슭 절집 스님들이 설문대 메밀죽 조리법을 적어 전하였다."},
     "codex": "아들 오백 명을 위해 죽을 끓이다 솥에 빠진 설문대할망과 영실기암 오백장군 신화. 제주 향토 구황식 '설문대 메밀죽'의 비전을 얻는다."},
    {"id": "ev_jeju_eosa_tamna_map", "name": "탐라순력도의 비밀을 쫓는 기록관", "lore": "역사", "type": "event", "tier": 2,
     "trigger": {"region": "MAP_17", "class": "cls_eosa", "rank_min": 2},
     "stages": [
         {"node": "ND_17_CITY_JEJUMOKJEJUEUPSEONG", "action": "talk", "who": "cp_c58",
          "text": "[어사 전용] 제주목 관아와 관덕정 서고에서 '이익태 지영록'과 '동여비고'의 누락된 방어 지도를 살피던 중, 제주 사정을 꿰고 있는 배비장을 만난다(추사 유배지 소문 획득).",
          "effects": {"rumor": ["ND_17_SEOWON_CHUSAYUBAEJI"], "knowledge_xp": {"yu": 35, "sa": 35}},
          "dialogue": {
              "bg": "res://assets/scenes/facility/gwana.png",
              "cast": ["hero", "cp_c58"],
              "lines": [
                  {"who": "cp_c58", "text": "어이쿠, 암행어사 나리! 체면 차리느라 겉으론 점잖은 척했지만 사실 관아 서고의 《지영록》과 《동여비고》 지도 몇 장이 몰래 찢겨 나갔소이다."},
                  {"who": "hero@resolve", "text": "변방 방어 지도가 유출되었다면 큰일이오. 비장이 알고 있는 행방을 모두 대시오."},
                  {"who": "cp_c58", "text": "수상한 자들이 화북 불탑사 오층석탑 쪽으로 숨어드는 걸 보았소! 이 참에 추사 유배지 서고 소문도 귀띔해 드릴 테니 함께 쫓아갑시다."}
              ]
          }},
         {"node": "ND_17_TEMPLE_JEJUWONDANGBONGBULTAPSA", "action": "battle", "who": "cp_c58",
          "text": "화북 불탑사 현무암 오층석탑 뒤편에서 고지도를 빼돌리려던 밀수꾼 무리를 제압하고, 기지를 발휘해 도운 배비장(cp_c58)을 동료로 맞는다.",
          "waves": [["en_bandit", "en_pirate"]],
          "effects": {"recruit": "cp_c58", "flag": ["jeju_tamna_map_solved"]},
          "dialogue": {
              "bg": "res://assets/scenes/nodes/ND_17_TEMPLE_JEJUWONDANGBONGBULTAPSA.png",
              "cast": ["hero", "cp_c58"],
              "lines": [
                  {"who": "cp_c58", "text": "저 현무암 석탑 뒤에 숨은 자들이오! 헛기침으로 시선을 끌 테니 어사 나리께서 앞을 끊어 주시오!"}
              ]
          }}],
     "deadline_days": 30,
     "fail_safe": {"mode": "time_decay", "text": "제주목 관아가 유출되었던 동여비고 사본을 회수해 규장각으로 보냈다."},
     "codex": "[어사 전용] 제주 관덕정과 불탑사 오층석탑에 얽힌 탐라순력도·동여비고 누락 기록을 되찾고 배비장과 동행한 기록."},
    {"id": "ev_jeju_dosa_jacheongbi", "name": "세경본풀이 — 오곡 여신 자청비의 자취", "lore": "설화", "type": "event", "tier": 2,
     "trigger": {"region": "MAP_17", "class": "cls_dosa", "rank_min": 2},
     "stages": [
         {"node": "ND_17_TOWN_JEONGUIHYEON", "action": "talk", "who": "cp_jeju_simbang",
          "text": "[도사 전용] 정의현 성읍과 혼인지 곁에서 자청비의 세경본풀이를 잇는 탐라 심방을 만난다. 천상에서 내려온 오곡 종자의 맥이 흔들리고 있다.",
          "effects": {"knowledge_xp": {"seon": 35, "nong": 35}},
          "dialogue": {
              "bg": "res://assets/scenes/nodes/ND_17_SCENIC_SEONGSANILCHULBONG.png",
              "cast": ["hero", "cp_jeju_simbang"],
              "lines": [
                  {"who": "cp_jeju_simbang", "text": "뭍에서 오신 도사님, 혹시 하늘의 문도령을 찾아 시련을 넘고 세상에 오곡 씨앗을 내려 준 농경신 자청비의 본풀이를 아시나요?"},
                  {"who": "hero@resolve", "text": "세경신의 전승이군요. 지금 이 동쪽 포구 일대에 오곡의 기운이 흐트러진 까닭이 무엇입니까?"},
                  {"who": "cp_jeju_simbang", "text": "음력 이월 영등바람이 성산일출봉 해안에서 거칠어져 종자 단지가 식어 가고 있습니다. 함께 성산으로 가 제의를 올려 주세요."}
              ]
          }},
         {"node": "ND_17_SCENIC_SEONGSANILCHULBONG", "action": "choice", "who": "npc:yeongdeung:영등할망",
          "text": "성산일출봉 벼랑 끝, 거센 바닷바람 속에 나타난 영등할망 앞에서 자청비의 오곡 제의를 마친다(탐라 심방 cp_jeju_simbang 합류).",
          "choices": [
              {"id": "pray_harvest", "text": "오곡 씨앗을 올리고 제주 백성의 풍년을 빈다(농 +40)",
               "effects": {"knowledge_xp": {"nong": 40}, "recruit": "cp_jeju_simbang", "give": {"sp_jeju_gamgyul": 2}, "flag": ["jeju_jacheongbi_blessed"]}},
              {"id": "calm_wind", "text": "선도 부적으로 거친 영등 해풍을 잠재운다(선 +40)",
               "effects": {"knowledge_xp": {"seon": 40}, "recruit": "cp_jeju_simbang", "give": {"sp_jeju_gamgyul": 2}, "flag": ["jeju_jacheongbi_blessed"]}}
          ],
          "dialogue": {
              "bg": "res://assets/scenes/nodes/ND_17_SCENIC_SEONGSANILCHULBONG.png",
              "cast": ["hero", "cp_jeju_simbang", "npc:yeongdeung:영등할망"],
              "lines": [
                  {"who": "npc:yeongdeung:영등할망", "text": "바람 길을 건너는 도사여, 자청비의 오곡 씨앗을 품고 무엇으로 이 거친 봄바람을 맞이하겠느냐?"},
                  {"who": "cp_jeju_simbang", "text": "도사님! 제가 평생 닦아 온 세경의 힘도 함께 보탤 테니 뜻을 정해 주세요!"}
              ]
          }}],
     "deadline_days": 30,
     "fail_safe": {"mode": "time_decay", "text": "성산일출봉의 영등바람이 잦아들고 정의현 농사밭에 단비가 내렸다."},
     "codex": "[도사 전용] 세경본풀이의 오곡 여신 자청비를 모시는 탐라 심방과 함께 성산일출봉 영등바람을 다스리고 동료로 맞은 이야기."},
    {"id": "ev_geumgang_seonnyeo", "name": "상팔담의 선녀", "lore": "설화", "type": "event", "tier": 2,
     "trigger": {"region": "MAP_03", "rank_min": 1},
     "stages": [
         {"node": "ND_03_TOWN_HOEYANG", "action": "talk", "who": "npc:gangwon_hwajeon:회양 나무꾼",
          "text": "회양 나무꾼이 속삭인다. '금강산 상팔담에 보름마다 선녀가 멱을 감으러 내려온다오. 날개옷을 숨긴 사내 이야기, 들어 보셨소?'"},
         {"node": "ND_03_SCENIC_GEUMGANGSANGURYONGPOK", "action": "minigame",
          "text": "구룡폭 위 여덟 못에 비친 달빛을 따라 선녀의 길을 잇는다.", "minigame": "mg_chilseong"}],
     "deadline_days": 30, "fail_safe": {"mode": "time_decay", "text": "유람객들 사이에 상팔담 전설이 널리 퍼졌다."},
     "codex": "금강산 상팔담에 얽힌 '나무꾼과 선녀' 설화."},
    {"id": "ev_donghak_1860", "name": "용담정의 새 가르침", "lore": "역사", "type": "event", "tier": 3,
     "trigger": {"region": "MAP_09", "rank_min": 2},
     "stages": [
         {"node": "ND_09_CITY_GYEONGJUBU", "action": "talk",
          "text": "경주 구미산 용담정에서 몰락 양반 최제우가 '사람이 곧 하늘'이라는 가르침을 편다(1860, 동학 창도)."},
         {"node": "ND_09_TOWN_YEONGCHEON", "action": "choice",
          "text": "영천 장터에 주문을 외는 사람들이 모인다. 관아는 '서학 무리'라며 잡아들일 채비를 한다.",
          "choices": [{"id": "listen", "text": "가르침을 끝까지 들어 본다", "effects": {"knowledge_xp": {"seon": 50}}},
                      {"id": "report", "text": "관아에 알린다", "effects": {"money_mult": 1.3}}]},
         {"node": "ND_10_CITY_DAEGUGYEONGSANGGAMYEONG", "action": "minigame",
          "text": "경상감영에서 유·불·선과 새 가르침의 차이를 묻는다.", "minigame": "mg_three_teachings"}],
     "deadline_days": 30, "fail_safe": {"mode": "time_decay", "text": "감영이 용담 일대를 단속하며 소문이 잦아들었다."},
     "codex": "1860년 최제우가 경주에서 창도한 동학. 1864년 대구에서 처형되었다."},
    {"id": "ev_daedong_1861", "name": "대동여지도 판각", "lore": "역사", "type": "event", "tier": 3,
     "trigger": {"region": "MAP_02", "rank_min": 2},
     "stages": [
         {"node": "ND_02_CITY_HANYANGGYEONGJO", "action": "talk",
          "text": "만리재 아래 초가에서 김정호가 스물두 첩 판목을 새기고 있다. '산줄기는 끊기지 않고, 물길은 서로 만나오. 그것만은 틀릴 수 없소.'"},
         {"node": "ND_02_STATION_YANGJAEYEOK", "action": "deliver", "who": "npc:porter:역 짐꾼",
          "text": "판목에 쓸 단단한 나무를 역참 수레로 받아 온다(느티나무 판재 4).", "item": "mat_wood", "qty": 4},
         {"node": "ND_01_CITY_GAESEONGBU", "action": "minigame",
          "text": "개성의 지물포에서 첫 인출본을 찍어 본다(목판 탁본).", "minigame": "mg_takbon"}],
     "deadline_days": 30, "fail_safe": {"mode": "time_decay", "text": "김정호가 끝내 판각을 마쳐 신유년(1861)에 대동여지도를 간행했다."},
     "codex": "1861년 김정호가 간행한 22첩 목판 전국 지도 「대동여지도」."},
    {"id": "ev_baekdu_jangsu", "name": "백두산 아기장수", "lore": "설화", "type": "event", "tier": 3,
     "trigger": {"region": "MAP_16", "rank_min": 3},
     "stages": [
         {"node": "ND_16_STATION_MUSANCHAM", "action": "talk", "who": "npc:hamgyeong_hunter:무산 포수",
          "text": "무산 노인이 말한다. '겨드랑이에 날개 돋은 아기장수가 태어나면, 용마가 백두산에서 내려온다 했지.'"},
         {"node": "ND_16_SCENIC_BAEKDUSANCHEONJI", "action": "battle",
          "text": "천지 기슭에서 용마를 지키던 반달곰이 길을 막는다.", "waves": [["en_bear"], ["en_bear", "en_bear"]]},
         {"node": "ND_15_CITY_HAMHEUNGBU", "action": "choice",
          "text": "함흥 장터에 '용마 발자국'을 보았다는 소문이 돈다. 어떻게 전할까?",
          "choices": [{"id": "hope", "text": "아기장수는 언젠가 온다고 전한다", "effects": {"knowledge_xp": {"seon": 50}}},
                      {"id": "record", "text": "본 대로만 적어 답사록에 남긴다", "effects": {"knowledge_xp": {"sa": 50}}}]}],
     "deadline_days": 30, "fail_safe": {"mode": "time_decay", "text": "장터 이야기꾼이 아기장수 설화를 북관 곳곳에 퍼뜨렸다."},
     "codex": "전국에 전하는 아기장수 설화 가운데 백두산 용마 이야기."},
    {"id": "ev_sherman_1866", "name": "대동강의 제너럴셔먼호", "lore": "역사", "type": "event", "tier": 4,
     "trigger": {"region": "MAP_13", "rank_min": 3},
     "stages": [
         {"node": "ND_13_TOWN_JINNAMPO", "action": "talk", "who": "npc:juksun_soldier:진남포 수군",
          "text": "검은 연기를 뿜는 이양선이 대동강을 거슬러 오른다. 통상을 요구하며 물러가지 않는다(1866)."},
         {"node": "ND_13_CITY_PYEONGYANGBU", "action": "battle",
          "text": "배가 양각도에 걸리자 선원들이 총을 쏘며 뭍에 오른다. 평양 군민과 함께 막아선다.",
          "waves": [["en_hwangdangseon", "en_hwangdangseon"], ["en_hwangdangseon", "en_hwangdangseon", "en_pirate"]]},
         {"node": "ND_11_CITY_HWANGJUMOK", "action": "choice",
          "text": "황해감영으로 가는 길, 장계에 무엇을 적을까?",
          "choices": [{"id": "defense", "text": "해안 방비를 서둘러야 한다고 적는다", "effects": {"knowledge_xp": {"yu": 60}}},
                      {"id": "trade", "text": "저들이 가져온 물건과 시세를 자세히 적는다", "effects": {"knowledge_xp": {"sang": 60}}}]}],
     "deadline_days": 30, "fail_safe": {"mode": "time_decay", "text": "평안감사 박규수가 화공으로 이양선을 불태웠다."},
     "codex": "1866년 미국 상선 제너럴셔먼호 사건. 신미양요(1871)의 빌미가 되었다."},
    {"id": "ev_oppert_1868", "name": "가야산 남연군묘 도굴", "lore": "역사", "type": "event", "tier": 4,
     "trigger": {"region": "MAP_06", "rank_min": 3},
     "stages": [
         {"node": "ND_06_TOWN_HAEMI", "action": "talk", "who": "npc:farmer:해미 농부",
          "text": "덕산 가야산 기슭에 밤마다 낯선 무리가 곡괭이를 들고 오간다. 흥선대원군 부친 남연군의 묘다(1868)."},
         {"node": "ND_06_CITY_HONGJUMOK", "action": "battle",
          "text": "도굴꾼 무리가 관군을 피해 포구로 달아난다.",
          "waves": [["en_hwangdangseon", "en_bandit", "en_bandit"], ["en_hwangdangseon", "en_hwangdangseon"]]},
         {"node": "ND_02_CITY_HANYANGGYEONGJO", "action": "minigame",
          "text": "한양 포도청에서 도굴 경위를 심문한다.", "minigame": "mg_amhaeng_trial"}],
     "deadline_days": 30, "fail_safe": {"mode": "time_decay", "text": "도굴은 실패로 끝났고, 조정은 쇄국의 뜻을 더 굳혔다."},
     "codex": "1868년 독일 상인 오페르트의 남연군묘 도굴 미수 사건."},
    {"id": "ev_sinmi_1871", "name": "광성보의 신미양요", "lore": "역사", "type": "event", "tier": 5,
     "trigger": {"region": "MAP_01", "rank_min": 4},
     "stages": [
         {"node": "ND_12_CITY_YEONANDOHOBU", "action": "talk", "who": "npc:pojol:연안 포졸",
          "text": "연안 앞바다에 미국 함대가 나타났다는 봉수가 오른다(1871)."},
         {"node": "ND_01_FORT_DEOKJINJIN", "action": "battle",
          "text": "덕진진 포대가 함포에 무너진다. 어재연 장군의 수자기(帥字旗) 아래로 모인다.",
          "waves": [["en_hwangdangseon", "en_hwangdangseon", "en_hwangdangseon"], ["en_majeok", "en_hwangdangseon", "en_hwangdangseon"]]},
         {"node": "ND_01_CITY_GANGHWAYUSUBU", "action": "choice",
          "text": "광성보 싸움이 끝났다. 강화유수부에 무엇을 남길까?",
          "choices": [{"id": "memorial", "text": "전사한 군사들의 이름을 적어 남긴다", "effects": {"knowledge_xp": {"yu": 80}}},
                      {"id": "map", "text": "해안 포대의 지형을 그려 남긴다", "effects": {"knowledge_xp": {"sa": 80}}}]},
         {"node": "ND_02_CITY_HANYANGGYEONGJO", "action": "minigame",
          "text": "척화비의 글귀를 새긴다.", "minigame": "mg_talisman_stroke"}],
     "deadline_days": 30, "fail_safe": {"mode": "time_decay", "text": "미 함대가 물러가고, 조정은 전국에 척화비를 세웠다."},
     "codex": "1871년 미국 함대의 강화도 침공(신미양요)과 광성보 전투."},
]

# ================================================================ 시나리오: data_src/scenarios/*.json (파일 1개 = 1편, tools/scenario_lib.py)
#   김만덕 편 등 시나리오·튜토리얼은 이제 JSON 파일로 관리한다. 새 시나리오 = 파일 추가(tools/scenario_tool.py new).

HELP = [
    {"id": "help_move", "title": "이동·지도", "text": "지도에서 목적지를 누르면 최단 경로로 걷습니다. 산길 ×0.65, 뱃길 ×0.85 속도이고, 비·눈·밤에는 느려집니다. 한 번 걸은 간선은 빨라집니다. 역참에서는 엽전을 내고 빠른 이동을 할 수 있고, 나루에서는 뱃길을 탑니다(폭풍이면 결항)."},
    {"id": "help_survival", "title": "피로·포만·신선도", "text": "걷거나 싸우면 피로가 쌓이고, 70을 넘기면 휴식(야영·주막)이 필요합니다. 포만감은 시간에 따라 줄고, 30 아래로 떨어지면 자동 섭취가 켜져 있을 때 배낭 음식을 먹습니다. 신선 식품은 노드를 지날 때마다 신선도가 5%씩 떨어지고, 0%가 되면 버려집니다."},
    {"id": "help_trade", "title": "장터·무역", "text": "특산물은 원산지에서 기준가 ×0.72에 사서 권역 거리에 따라 0.60/0.95/1.15/1.35배에 팝니다. 5일장마다 원산지 권역 전체가 물량(기본 20·상품 8·진상품 3)을 나눠 씁니다. 같은 장터에 연달아 팔면 개당 2%씩(최저 60%) 값이 떨어지니 여러 장터에 나눠 파세요. 무역 퀘스트는 대금 1.8배와 명성을, 보부상 위탁은 밑천 없이 운임 30%를 줍니다."},
    {"id": "help_craft", "title": "제작·요리·재료 대체", "text": "비전서가 있어야 레시피가 열립니다. 곡물은 '한 말' 단위로 쓰고, 섬은 [제작 → 섬 풀기]로 10말로 나눕니다. '곡물'·'수렵육'처럼 군으로 적힌 재료는 그 군의 아무 품목이나 씁니다. 상위 등급 재료는 하위 재료를 1:1로 대신합니다(설정: 확인/자동/끔). 2등급 이상 높은 재료가 쓰일 때는 확인창이 뜹니다."},
    {"id": "help_heritage", "title": "유산 답사·보상 3택", "text": "유산에 가서 답사(필요하면 미니게임)하면 답사 명성과 보상을 얻습니다. 보상은 [쓰기] 장착·소지, [기증] 관아·향교에 바쳐 명성, [매각] 골동상·암시장에 팔아 엽전 중 하나를 고릅니다. 권역 유산을 모두 답사하면 수집 보너스를 받습니다. 숨은 유산은 지도에 '?' 로 먼저 보이고, 소문·지식·선행 이야기 조건을 채운 뒤 가서 살피면 찾습니다."},
    {"id": "help_battle", "title": "전투(CTB)", "text": "속도가 빠를수록 행동 차례가 자주 돌아옵니다. 행동마다 AP를 쓰고, 유>불>선>유 상성과 지식 랭크가 대미지에 더해집니다. 동료는 스킬·지식·운반량만 보태고 능력치를 더하지는 않습니다. 짐승·요괴는 포획 도구로 잡아 동료로 삼을 수 있습니다."},
    {"id": "help_rank", "title": "신분·도 명성·엔딩", "text": "명성이 쌓이면 관아 승급 심사로 신분 Rank가 오릅니다(1~5). 콘텐츠의 약 1/3을 찾으면 Rank 5에 닿아 엔딩(메인 시나리오 5장)이 가능합니다. 도(道) 명성은 그 도 감영의 발전 단계 조건이고, 2/3 정도 둘러보면 5단계까지 올릴 수 있습니다."},
    {"id": "help_companion", "title": "동료·승급", "text": "동료는 1~3등급으로 합류하고, 서사 승급 퀘스트로 5등급까지 오릅니다. 파티는 3명이고 나머지는 막사에서 기다립니다. 동행 중에는 일급이 나갑니다."},
    {"id": "help_knowledge", "title": "지식(유·불·선·사농공상)", "text": "학식(유·불·선)은 상성 대미지를, 생활 지식(사·농·공·상)은 필드 효과를 줍니다. 상(商)은 매매가와 뱃삯 할인(랭크당 5%), 농(農)은 채집·신선도, 공(工)은 재료 절감, 사(士)는 탐색 반경을 높입니다."},
    {"id": "help_save", "title": "저장·체크포인트", "text": "여정 기록은 대도시 주막에서만 됩니다. 쓰러지면 가까운 주막으로 옮겨지고, 잃는 것은 시간뿐입니다."},
]

# ================================================================ 권역 적 (기존 동일 등급 평균치 기준)
def enemy(id_, name, kind, tier, et, hp, atk, df, spd, elem, skills, lore, drops, regions, terrains, time="ANY", carry=10, extra=None):
    e = {"id": id_, "name": name, "kind": kind, "yu_bul_seon_type": "none", "tier": tier, "enemy_tier": et, "hp": hp, "atk": atk, "def": df,
         "speed": spd, "combat_scale": {"NORMAL": 1.2, "ELITE": 1.35}[et] + (0.05 if tier >= 3 else 0), "base_ap": 3, "element": elem, "res": {},
         "flee_rate": 0.9, "capturable": True, "skills": skills, "lore_tag": lore, "drops": drops,
         "spawn_conditions": {"regions": regions, "terrains": terrains, "allowed_time": time},
         "capture_profile": {"dupes_to_upgrade": 2, "companion_bonuses": {"knowledge_add": {}, "upkeep": {"type": "wage", "cost": 0}, "carry": carry}}}
    e.update(extra or {})
    return e


ENEMIES = [
    enemy("en_jeju_dochaebi", "제주 도채비", "yokai", 1, "NORMAL", 55, 13, 7, 92, "fire", ["sk_en_bite"], "[설화] 제주 도깨비 '도채비'",
          [{"id": "food_songgi", "rate": 0.3}], ["MAP_17"], ["road", "mountain", "trail"], "NIGHT_ONLY", 8),
    enemy("en_jeju_yeonggam", "영감(도깨비신)", "yokai", 2, "ELITE", 190, 26, 18, 96, "fire", ["sk_en_bite", "sk_en_fox_charm"],
          "[설화] 제주 영감놀이의 도깨비신", [{"id": "sp_jeju_malchong", "rate": 0.4}], ["MAP_17"], ["road", "mountain"], "NIGHT_ONLY", 10,
          {"flee_rate": 0.9}),
    enemy("en_hwangdangseon", "황당선 선원", "human", 2, "NORMAL", 140, 24, 12, 92, "water", ["sk_en_bandit_rush", "sk_en_bleed_slash"],
          "[역사] 19세기 연해의 이양선·황당선", [{"id": "mat_copper", "rate": 0.3}], ["MAP_06", "MAP_12", "MAP_13", "MAP_17"], ["water", "road"], "ANY", 10),
    enemy("en_majeok", "북방 마적", "human", 3, "NORMAL", 280, 38, 24, 104, "metal", ["sk_en_bandit_rush", "sk_en_bleed_slash"],
          "[역사] 두만강·압록강 너머의 마적 떼", [{"id": "mat_cowhide", "rate": 0.5}, {"id": "mat_iron", "rate": 0.3}],
          ["MAP_14", "MAP_15", "MAP_16"], ["road", "mountain"], "ANY", 12),
    enemy("en_boar_herd", "멧돼지 떼", "beast", 2, "NORMAL", 160, 25, 14, 90, "none", ["sk_en_bite"], "역사",
          [{"id": "food_boar", "rate": 0.5}, {"id": "mat_cowhide", "rate": 0.3}], ["*"], ["mountain"], "ANY", 14,
          {"gimmicks": [{"type": "lure", "item": "item_bait", "qty": 1, "result": "weaken", "atk_mult": 0.8}]}),
    enemy("en_bear", "반달곰", "beast", 3, "NORMAL", 320, 40, 26, 96, "none", ["sk_en_bite", "sk_en_bleed_slash"], "역사",
          [{"id": "food_bear", "rate": 0.4}, {"id": "mat_cowhide", "rate": 0.5}], ["MAP_03", "MAP_04", "MAP_14", "MAP_15", "MAP_16"], ["mountain"], "ANY", 18),
]

# ================================================================ 무예 단조서 장비 (3등급 대장간 단조, 별운검·경번갑 급)
MARTIAL = [
    {"id": "eq_w3_dangpa", "name": "당파창(鏜鈀槍)", "slot": "weapon", "tier": 3, "family": "none", "element": "metal", "affinity": "none",
     "stats": {"atk": 19, "def": 3}, "weight": 3.5,
     "acquire": {"type": "forge", "book": "bk_mar_spear", "min_rank": 3,
                 "materials": [{"id": "mat_iron", "qty": 6}, {"id": "mat_charcoal", "qty": 4}, {"id": "mat_wood", "qty": 2}]},
     "desc": "끝이 세 갈래인 창. 『무예도보통지』 24기의 하나로, 적의 창칼을 걸어 막고 찌른다."},
    {"id": "eq_c3_deungpae", "name": "등패(藤牌)", "slot": "accessory", "tier": 3, "family": "none", "element": "none", "affinity": "none",
     "stats": {"def": 8, "res": 0.05}, "weight": 2.0,
     "acquire": {"type": "forge", "book": "bk_mar_shield", "min_rank": 3,
                 "materials": [{"id": "mat_bamboo", "qty": 6}, {"id": "mat_cowhide", "qty": 2}, {"id": "mat_lacquer", "qty": 1}]},
     "desc": "등나무를 엮어 옻칠한 방패. 등패수는 요도와 표창을 함께 썼다."},
    {"id": "eq_w3_pyeongon", "name": "편곤(鞭棍)", "slot": "weapon", "tier": 3, "family": "none", "element": "metal", "affinity": "none",
     "stats": {"atk": 21, "crit": 0.05}, "weight": 3.0,
     "acquire": {"type": "forge", "book": "bk_mar_flail", "min_rank": 3,
                 "materials": [{"id": "mat_iron", "qty": 5}, {"id": "mat_charcoal", "qty": 3}, {"id": "mat_cowhide", "qty": 2}]},
     "desc": "긴 자루 끝에 짧은 도리깨를 쇠사슬로 단 무기. 기병의 마상편곤으로 이름났다."},
]

# ================================================================ 4등급 탈것 퀘스트
MOUNTS = [
    {"id": "mt_jeju_heonma", "name": "제주 헌마(獻馬)", "terrain": "ground", "tier": 4, "v_mount": 72, "carry_capacity": 32, "stamina": 110,
     "spd_bonus": 0.07, "min_rank": 4, "skill": "sk_mt_heonma",
     "acquire": {"type": "quest", "quest_name": "산마장 진상마 호송",
                 "route": ["ND_17_TOWN_JEONGUIHYEON", "ND_17_CITY_JEJUMOKJEJUEUPSEONG", "ND_08_TOWN_HAENAM"]},
     "desc": "제주 산마장에서 골라 조정에 바치던 진상마. 작지만 지구력이 뛰어나다."},
    {"id": "mt_joun_ship", "name": "경강 조운선", "terrain": "water", "tier": 4, "v_mount": 55, "carry_capacity": 90, "stamina": 100,
     "spd_bonus": 0.05, "min_rank": 4, "skill": "sk_mt_joun",
     "acquire": {"type": "quest", "quest_name": "영산창 세곡 조운",
                 "route": ["ND_08_CITY_NAJUMOK", "ND_07_CITY_JEONJUJEONRAGAMYEONG", "ND_06_CITY_GONGJUCHUNGCHEONGGAMYEONG"]},
     "desc": "삼남의 세곡을 경강(한강)까지 나르던 조운선. 짐을 많이 싣는다."},
]
MOUNT_SKILLS = [
    {"id": "sk_mt_heonma", "name": "산마장 질주", "owner": "mount", "target": "self", "ap_cost": 2, "power": 0.0, "element": "none", "affinity": "none",
     "cooldown": 4, "effects": {"gauge_boost": 300}},
    {"id": "sk_mt_joun", "name": "세곡 방진", "owner": "mount", "target": "allies", "ap_cost": 3, "power": 0.0, "element": "none", "affinity": "none",
     "cooldown": 4, "effects": {"buff": {"def_pct": 0.1, "turns": 2}}},
]

JAKSEOL = {"id": "hr_jakseol", "name": "작설차", "form": "탕약", "tier": 2, "book": "bk_med_daegu",
           "ingredients": [{"id": "sp_hadong_jakseol", "qty": 1}, {"id": "herb_gamcho", "qty": 1}],
           "effect": {"heal_pct": 0.05, "cure": ["stun", "fear"]}, "battle_usable": True}

JEJU_FOOD = {
    "id": "fr_jeju_seolmundae_juk",
    "name": "설문대 메밀죽",
    "class": "seomin",
    "tier": 2,
    "book": "bk_food_jumak",
    "cook_at": ["jumak_gamasot", "campfire"],
    "ingredients": [{"group": "grain", "qty": 1}, {"id": "sp_jeju_miyeok", "qty": 1}],
    "effect": {"satiety": 65, "heal_pct": 0.18},
    "weight": 0.5,
    "perishable": True,
}

SIMBANG_SKILL = {
    "id": "sk_cp_jeju_simbang",
    "name": "세경 오곡축원",
    "owner": "companion",
    "target": "allies",
    "ap_cost": 2,
    "power": 0.0,
    "element": "holy",
    "affinity": "seon",
    "cooldown": 3,
    "effects": {"heal_pct": 0.18, "buff": {"def_pct": 0.12, "turns": 2}},
}

SIMBANG_COMPANION = {
    "id": "cp_jeju_simbang",
    "name": "탐라 심방",
    "family": "seon",
    "role": "healer",
    "tier": 2,
    "start_tier": 2,
    "max_tier": 5,
    "yu_bul_seon_type": "seon",
    "element": "holy",
    "hp": 108,
    "atk": 15,
    "def": 10,
    "speed": 88,
    "res": 0.08,
    "skills": ["sk_cp_jeju_simbang"],
    "knowledge": {"seon": 1, "nong": 1},
    "knowledge_add": {"seon": 1, "nong": 1},
    "knowledge_per_promotion": {"seon": 1},
    "primary_knowledge": "seon",
    "recruit": {
        "min_rank": 2,
        "route": ["ND_17_TOWN_JEONGUIHYEON", "ND_17_SCENIC_SEONGSANILCHULBONG"],
        "condition": "성산일출봉 영등바람을 가라앉히고 자청비 오곡 제의 완수",
    },
    "lore_tag": "설화",
    "carry_bonus": 10,
    "signature_item": "자청비의 오곡 주머니와 요령",
    "category": "신화/설화",
    "era": "시대 무관",
    "desc": "오곡의 여신 자청비(세경신)의 본풀이를 잇는 제주의 젊은 심방. 바다와 뭍의 바람을 읽고 오곡 축원으로 동료들을 지킨다.",
    "promotion": [
        {
            "id": "promo_cp_jeju_simbang_3",
            "tier": 3,
            "name": "[탐라 심방] 3등급 승급 — 해남으로 건넌 오곡의 씨앗",
            "lore": "탐라 심방이 제주 바닷길을 건너 해남과 진도 바닷가 백성들에게 자청비의 오곡 재배법과 축원을 전한다.",
            "min_rank": 3,
            "trigger_node": "ND_17_SCENIC_SEONGSANILCHULBONG",
            "requires": {"in_party": True, "knowledge": {"seon": 3}},
            "route": ["ND_17_SCENIC_SEONGSANILCHULBONG", "ND_08_TOWN_HAENAM", "ND_08_TOWN_JINDO"],
            "steps": [
                "1) 성산일출봉: 오곡 씨앗 주머니에 바닷바람을 담는다",
                "2) 해남: 포구 백성에게 제주 보리·메밀 파종법을 나눈다",
                "3) 진도: 바닷가 굿판에서 세경본풀이 장단을 올린다",
            ],
        },
        {
            "id": "promo_cp_jeju_simbang_4",
            "tier": 4,
            "name": "[탐라 심방] 4등급 승급 — 영산창 풍년 축원",
            "lore": "남도의 곡창 나주 영산창에 이르러 가뭄과 수해를 막는 오곡 본풀이를 온전히 펼쳐 보인다.",
            "min_rank": 4,
            "trigger_node": "ND_17_SCENIC_SEONGSANILCHULBONG",
            "requires": {"in_party": True, "knowledge": {"seon": 4}},
            "route": ["ND_17_SCENIC_SEONGSANILCHULBONG", "ND_08_TOWN_HAENAM", "ND_08_CITY_NAJUMOK"],
            "steps": [
                "1) 성산일출봉: 요령을 정비하고 길을 나선다",
                "2) 해남: 남해 바닷바람의 맥을 짚는다",
                "3) 나주목: 영산강 백성들과 풍년 기원제를 올린다",
            ],
        },
        {
            "id": "promo_cp_jeju_simbang_5",
            "tier": 5,
            "name": "[탐라 심방] 5등급 승급 — 지상의 세경신 좌정",
            "lore": "제주와 남도를 거쳐 전라감영까지 농사의 도리를 편 탐라 심방이 비로소 대심방의 경지에 오른다.",
            "min_rank": 5,
            "trigger_node": "ND_17_SCENIC_SEONGSANILCHULBONG",
            "requires": {"in_party": True, "knowledge": {"seon": 5}},
            "route": ["ND_17_SCENIC_SEONGSANILCHULBONG", "ND_08_CITY_NAJUMOK", "ND_07_TEMPLE_GEUMSANSA", "ND_07_CITY_JEONJUJEONRAGAMYEONG"],
            "steps": [
                "1) 성산일출봉: 마지막 순례 채비를 마친다",
                "2) 나주목: 남도 곡식 장터에 축복을 남긴다",
                "3) 금산사: 산사의 선도 기운과 어우러져 심신을 가다듬는다",
                "4) 전주 전라감영: 만백성의 풍년과 무사를 비는 대굿을 마친다",
            ],
        },
    ],
}

JEJU_LORE_QUESTS = [
    {
        "id": "q_lore_sanbang_vein",
        "name": "【전설】 산방산의 끊어진 용맥과 호종단의 비기",
        "tier": 4,
        "type": "lore",
        "min_rank": 2,
        "route": ["ND_17_TOWN_DAEJEONGHYEON", "ND_17_FORT_CHAGWIJIN", "her_n016"],
        "rules": "lore_quest_rules",
        "reward": {"heritage_unlock": "her_n016"},
        "avail": {"region": "MAP_17", "heritage_unvisited": "her_n016"},
        "legend": {"key": "산방산 호종단", "figure": "호종단·산방산신", "source": "제주 구전 설화 각색"},
    },
    {
        "id": "q_lore_jeju_dragon",
        "name": "【전설】 용두암과 한라산 산신령의 옥구슬",
        "tier": 4,
        "type": "lore",
        "min_rank": 3,
        "route": ["ND_17_CITY_JEJUMOKJEJUEUPSEONG", "ND_17_TEMPLE_GWANEUMSA", "her_n011"],
        "rules": "lore_quest_rules",
        "reward": {"heritage_unlock": "her_n011"},
        "avail": {"region": "MAP_17", "heritage_unvisited": "her_n011"},
        "legend": {"key": "용두암 옥구슬", "figure": "한라산 산신령·심방 고대정", "source": "용두암·용연 전설 각색"},
    },
]

JEJU_LORE_GATES = {
    "her_n016": "q_lore_sanbang_vein",
    "her_n011": "q_lore_jeju_dragon",
}

JEJU_LORE_NARRATIVES = {
    "quest:q_lore_sanbang_vein": {
        "status": "final",
        "title": "【전설】 산방산의 끊어진 용맥과 호종단의 비기",
        "intro": {
            "bg": "ND_17_TOWN_DAEJEONGHYEON",
            "lines": [
                {"who": "npc:elder:대정 어르신", "text": "예전 진시황의 명을 받은 풍수 호종단이 산방산 용맥을 베었다 하나, 굴 안쪽 석간수에는 아직 진짜 기운이 남아 있소."}
            ],
        },
        "steps": [
            {
                "bg": "ND_17_TOWN_DAEJEONGHYEON",
                "cast": ["hero", "npc:elder:대정 어르신"],
                "lines": [
                    {"who": "npc:elder:대정 어르신", "text": "제주에서 큰 인물이 날 것을 두려워한 호종단이 산방산에서 바다로 뻗은 용의 등을 칼로 베자 산 일대가 붉게 물들고, 산방굴의 여인이 산방산신이 되었다오."},
                    {"who": "hero@resolve", "text": "산방굴의 진짜 맥이 끊기지 않았다는 뜻이군요. 서쪽 차귀 해안 지맥부터 살펴보겠습니다."},
                ],
            },
            {
                "bg": "ND_17_FORT_CHAGWIJIN",
                "cast": ["hero", "npc:fisher:차귀포 사공"],
                "lines": [
                    {"who": "npc:fisher:차귀포 사공", "text": "호종단이 비기를 품고 돌아가다 차귀도 앞에서 한라산 산신령이 보낸 매에게 당해 가라앉았다는 말이 있지요. 지금 산방산 굴 쪽 물줄기가 세게 울고 있소."}
                ],
            },
            {
                "bg": "her_n016",
                "cast": ["hero", "npc:monk:산방굴사 스님"],
                "lines": [
                    {"who": "npc:monk:산방굴사 스님", "text": "천연 암굴 천장에서 떨어지는 석간수는 산방덕의 눈물이라 불리오. 어떤 마음으로 이 산방굴의 맥을 기리겠소?"}
                ],
                "choices": [
                    {
                        "id": "seon_vein",
                        "text": "선도(仙)의 눈으로 끊어진 용맥과 호종단의 비기를 짚어 낸다",
                        "effects": {"knowledge_xp": {"seon": 40}},
                        "result": "산방굴 석벽 사이로 은은한 영기가 솟아올랐다.",
                    },
                    {
                        "id": "sa_vein",
                        "text": "사관(史)의 붓으로 백성들이 지켜 온 구전 설화를 기록한다",
                        "effects": {"knowledge_xp": {"sa": 40}},
                        "result": "스님: 살아 숨 쉬는 전설을 바르게 적으셨구려.",
                    },
                    {
                        "id": "plain_vein",
                        "text": "합장하고 석간수 한 모금으로 길의 안녕을 빈다",
                        "effects": {},
                        "result": "맑은 물방울이 석조를 채우며 길이 열렸다.",
                    },
                ],
            },
        ],
        "outro": {
            "bg": "her_n016",
            "cast": ["hero"],
            "lines": [
                {"who": "hero", "text": "산방산의 끊어진 줄 알았던 맥은 섬사람의 마음속에 여전히 흐르고 있었다. 이제 산방산 산방굴사 석간수 석조를 답사할 수 있다."}
            ],
        },
        "legend": "호종단이 칼로 베었다는 산방산 용맥과 산방덕의 눈물이 스민 산방굴사 석간수 전설.",
    },
    "quest:q_lore_jeju_dragon": {
        "status": "final",
        "title": "【전설】 용두암과 한라산 산신령의 옥구슬",
        "intro": {
            "bg": "ND_17_CITY_JEJUMOKJEJUEUPSEONG",
            "lines": [
                {"who": "npc:shaman:제주 심방", "text": "지난번 들은 용두암 옥구슬의 끝자락이 한라산 백록담 마애명문에 닿아 있소. 이제 산정으로 오를 때가 되었구려."}
            ],
        },
        "steps": [
            {
                "bg": "ND_17_CITY_JEJUMOKJEJUEUPSEONG",
                "cast": ["hero", "npc:shaman:제주 심방"],
                "lines": [
                    {"who": "npc:shaman:제주 심방", "text": "용두암 바위가 품었던 산신령의 옥구슬 파편이 용연의 비구름을 타고 한라산 계곡으로 스며들었다고 전해지오."},
                    {"who": "hero@resolve", "text": "초반에 들었던 기우제 설화의 뒷이야기군요. 관음사 길목을 거쳐 산정까지 따라가 보겠습니다."},
                ],
            },
            {
                "bg": "ND_17_TEMPLE_GWANEUMSA",
                "cast": ["hero", "npc:monk:관음사 노승"],
                "lines": [
                    {"who": "npc:monk:관음사 노승", "text": "백록담으로 오르는 선비와 도인들이 예부터 저 바위에 글을 남겼지. 용의 한이 서린 옥구슬 기운을 거둘 준비가 되었는가?"}
                ],
            },
            {
                "bg": "her_n011",
                "cast": ["hero", "npc:elder:한라산 산지기"],
                "lines": [
                    {"who": "npc:elder:한라산 산지기", "text": "백록담 구름 너머로 옥구슬 파편의 마지막 빛이 감돌고 있소. 무엇으로 그 기운을 갈무리하겠소?"}
                ],
                "choices": [
                    {
                        "id": "seon_jade",
                        "text": "선(仙)의 호흡으로 옥구슬의 남은 영기를 다스린다",
                        "effects": {"knowledge_xp": {"seon": 40}},
                        "result": "구름이 걷히며 백록담 바위 글귀가 또렷이 드러났다.",
                    },
                    {
                        "id": "sa_jade",
                        "text": "사(史)의 기록으로 용연 기우제와 백록담 명문을 아울러 적는다",
                        "effects": {"knowledge_xp": {"sa": 40}},
                        "result": "산지기: 옛 전설과 명문이 한 줄기로 이어졌구려.",
                    },
                    {
                        "id": "plain_jade",
                        "text": "산 바람 앞에 조용히 머리를 숙이고 명문을 살핀다",
                        "effects": {},
                        "result": "안개가 물러나며 한라산 정상의 비경이 열렸다.",
                    },
                ],
            },
        ],
        "outro": {
            "bg": "her_n011",
            "cast": ["hero"],
            "lines": [
                {"who": "hero", "text": "용두암에서 시작된 전설이 한라산 백록담 마애명문에서 하나로 이어졌다."}
            ],
        },
        "legend": "한라산 산신령의 옥구슬을 훔친 용두암 용과 칠년 가뭄을 푼 용연 짚용 기우제 전설.",
    },
}


def main():
    SC = scenario_lib.load_all()
    if SC["errors"]:
        raise SystemExit("✗ 시나리오 파일 오류 — python3 tools/scenario_tool.py check\n  " + "\n  ".join(SC["errors"]))
    if SC.get("autofix"):   # route_autofix 로 끼워 넣은 '지나가는 길' 단계 — 대사 다듬기 목록
        (scenario_lib.SC_DIR.parent.parent / "docs" / "시나리오_동선보정.txt").write_text("\n".join(SC["autofix"]) + "\n", encoding="utf-8")
    doc = load("20_events.json")
    doc["events"] = keep(doc["events"]) + tag(EVENTS) + tag(SC["events"])
    doc["main_scenarios"] = keep(doc["main_scenarios"]) + tag(SC["mains"])
    doc["_schema"] = doc["_schema"].split(" | 시나리오")[0] + (" | 시나리오: main_scenarios[].scenario 가 있으면 그 시작 설정(23_tutorial.scenarios)으로 "
                                                         "새 게임을 시작했을 때만 진행(클래스 기본 메인 대신).")
    save("20_events.json", doc)

    doc = load("12_enemies.json")
    doc["enemies"] = keep(doc["enemies"]) + tag(ENEMIES)
    save("12_enemies.json", doc)

    doc = load("02_equipment.json")
    doc["items"] = keep(doc["items"]) + tag(MARTIAL)
    save("02_equipment.json", doc)

    doc = load("11_food_recipes.json")
    doc["recipes"] = keep(doc["recipes"]) + tag([JEJU_FOOD])
    save("11_food_recipes.json", doc)

    doc = load("15_recipe_books.json")
    for b in doc["books"]:
        for m in MARTIAL:
            if b["id"] == m["acquire"]["book"] and m["id"] not in b["unlocks"]:
                b["unlocks"].append(m["id"])
        if b["id"] == "bk_med_daegu" and JAKSEOL["id"] not in b["unlocks"]:
            b["unlocks"].append(JAKSEOL["id"])
        if b["id"] == "bk_food_jumak" and JEJU_FOOD["id"] not in b["unlocks"]:
            b["unlocks"].append(JEJU_FOOD["id"])
    save("15_recipe_books.json", doc)

    doc = load("07_mounts.json")
    doc["mounts"] = keep(doc["mounts"]) + tag(MOUNTS)
    save("07_mounts.json", doc)
    doc = load("14_skills.json")
    doc["skills"] = keep(doc["skills"]) + tag(MOUNT_SKILLS + [SIMBANG_SKILL])
    save("14_skills.json", doc)

    doc = load("13_companions.json")
    doc["companions"] = keep(doc["companions"]) + tag([SIMBANG_COMPANION])
    save("13_companions.json", doc)

    doc = load("09_herbal_recipes.json")
    doc["recipes"] = keep(doc["recipes"]) + tag([JAKSEOL])
    save("09_herbal_recipes.json", doc)

    doc = load("24_story.json")
    doc["quests"] = keep(doc.get("quests", [])) + tag(JEJU_LORE_QUESTS)
    doc.setdefault("lore_gate", {}).update(JEJU_LORE_GATES)
    doc.setdefault("narratives", {}).update(JEJU_LORE_NARRATIVES)
    save("24_story.json", doc)

    save("23_tutorial.json", {
        "_schema": "23_튜토리얼·시나리오·도움말. scenarios=새 게임 시작 설정(클래스·시작 노드·엽전·아이템·튜토리얼·메인 시나리오). "
                   "steps=튜토리얼 단계(tutorial 묶음 순서대로, cond 충족 시 다음 단계). cond.type: ack|counter{key,n}|visited{n}|at_node{node}|"
                   "has_item{item,n}|event_progress{event,n}. counter 키: open_facilities·open_map·buy·sell·craft·unpack·heritage·battle_win·"
                   "trade_accept·trade_done·save·event_stage·gather·camp. help=도움말 항목(대시보드 [도움말]).",
        "scenarios": SC["scenarios"], "steps": SC["steps"], "help": HELP})
    print(f"이벤트 +{len(EVENTS) + len(SC['events'])} · 시나리오 {len(SC['scenarios'])}편({', '.join(s['hero_name'] for s in SC['scenarios'])}) · "
          f"동선 보정 {len(SC.get('autofix', []))} · 적 +{len(ENEMIES)} · 무예 장비 +{len(MARTIAL)} · 탈것 +{len(MOUNTS)} · 작설차 · 튜토리얼 {len(SC['steps'])}단계 · 도움말 {len(HELP)}")


if __name__ == "__main__":
    main()
