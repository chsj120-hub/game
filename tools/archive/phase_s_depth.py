#!/usr/bin/env python3
"""Phase S: 권역별 기초·심화 시설 수련(136강) · 친밀도 50 정체 & 77명 인연 전용 퀘스트/유물 각성(핵심 16명 각성 스킬) · 장착 패시브 12종.

모든 data/*.json 변경을 멱등하게 적용한다.
"""
import sys
from collections import defaultdict
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
from common import load, save  # noqa: E402


CURRICULUM_TEXTS = {
    "MAP_01": {
        "hyanggyo": ("송도 사서삼경 강독", "고려 말 성리학의 맥을 이은 개성·강화 유생들의 경전 주석.", "개성 심화 · 화담 서경덕 기학 강론", "서경덕의 화담학파 기일원론과 사물의 이치를 깊게 강론한다."),
        "temple": ("전등사 법화경 요해", "강화 마니산 자락 전등사에서 전하는 호국 불교의 대승 경전 풀이.", "마니산 심화 · 참성단 호국 발원문", "고려 팔만대장경 각판의 원력과 참회 법문을 수행한다."),
        "shrine": ("고려 숭의전 양생 조식법", "임진강가 고요한 산세 속에서 호흡을 고르는 입문 양생술.", "천마산 심화 · 화담 내단 정좌", "맑은 정기를 단전으로 모아 심신의 흔들림을 끊는 수련."),
        "drill": ("강화 진무영 수군 보법", "해안 진지에서 익히는 방패 진형과 짧은 칼 방어 보법.", "교동 통어영 심화 · 화포 조준술", "조류와 바람을 가늠해 불랑기·총통을 쏘는 실전 병법."),
    },
    "MAP_02": {
        "hyanggyo": ("한양 사자소학·소학 강해", "효제충신의 기본 예법을 명쾌한 구절로 익히는 유학 입문서.", "성균관 심화 · 경국대전 치도론", "왕조의 법전과 경세제민의 원리를 짚어 보는 고급 강독."),
        "temple": ("조계사 금강경 입문 법문", "도성 안 사찰에서 전하는 집착을 내려놓는 반야 사상 입문.", "북한산 중흥사 심화 · 팔도 승군 보감", "산성 방어와 자비 구제를 겸비한 승가의 깊은 수행록."),
        "shrine": ("인왕산 청풍 조식법", "도성 서쪽 바위 능선에서 배움을 얻는 맑은 호흡과 절제.", "관악산 심화 · 연주대 자미도법", "하늘 별자리와 산맥의 기운을 읽는 선가 비전 수련."),
        "drill": ("훈련도감 삼수기 입문", "포수·사수·살수의 기본 대열과 환도 베기 수련.", "장용영 심화 · 무예도보통지 24기", "정조 대 집대성된 조선 최정예 24반 무예 종합 실전 강습."),
    },
    "MAP_03": {
        "hyanggyo": ("철원 봉서원 예론 입문", "관동 북부 산간 유생들이 전하는 향음주례와 검소한 선비 도리.", "춘천 문암서원 심화 · 소양강 성리 문답", "북한강 물길을 굽어보며 이기(理氣)의 본질을 논하는 심화 강학."),
        "temple": ("금강산 장안사 화엄 초록", "일만이천봉 첫 관문에서 읊는 화엄경의 조화로운 세계관.", "금강산 신계사 심화 · 유점사 53불 비록", "금강산 큰 절을 두루 거치며 전승된 깊은 참선 선문답."),
        "shrine": ("금강산 청학집 도인술", "신선이 학을 타고 놀았다는 비로봉 기운을 본뜬 기공 입문.", "설악산 심화 · 봉정암 진신좌선", "산악의 찬 기운 속에서 한 점 흐트러짐 없이 머무는 내단 수련."),
        "drill": ("춘천 방어영 산악 기마술", "험준한 강원 협곡을 오르내리는 기동 행군과 활쏘기.", "철원 심화 · 북관 요충 매복 진법", "산골짜기 지형을 이용해 적의 보급로를 끊는 전술."),
    },
    "MAP_04": {
        "hyanggyo": ("강릉 오죽헌 격몽요결 입문", "율곡 이이가 입지(立志)와 독서법을 일러 준 입문 지침.", "강릉 향교 심화 · 성학집요 강독", "학문과 현실 개혁을 하나로 묶는 율곡 실학의 정수."),
        "temple": ("오대산 월정사 문수 발원", "태백산맥 심산 오대산에서 마음을 밝히는 염불과 지혜.", "상원사 심화 · 적멸보궁 무염 정진", "번뇌를 씻어 내리고 정신적 내성을 다지는 고승의 수행."),
        "shrine": ("두타산 무릉계곡 산천 조식", "영동의 맑은 계곡 바람과 어우러지는 자연 합일 호흡법.", "태백산 심화 · 천제단 성모 비법", "태백 영산의 천제 의식에서 전승된 고대 선도 기운 수련."),
        "drill": ("삼척포 해안 경비 진법", "동해안 왜선 출몰에 맞서는 연안 봉수와 기습 대응법.", "강릉 진영 심화 · 영동 산성 협공술", "대관령 고갯길과 바닷길을 동시에 통제하는 방위 전략."),
    },
    "MAP_05": {
        "hyanggyo": ("충주 중원 예학 천자문 해의", "글자의 뜻과 춘추의 대의를 차근히 새기는 중원 선비들의 강론.", "단양·청주 심화 · 기호학파 예송 변증", "예법의 세밀한 절차를 꿰뚫어 시비를 가리는 변론과 논리."),
        "temple": ("속리산 법주사 미륵 신앙 입문", "장엄한 팔상전 아래서 배우는 인연과 업보의 이치.", "구인·월악 심화 · 법주사 유식학 논소", "마음의 작용을 분석해 환혹과 공포를 떨치는 고전 불학."),
        "shrine": ("월악산 신선봉 약초·기공", "약초가 풍부한 충청 내륙 산중에서 배운 양기 보전법.", "속리산 심화 · 문장대 운기조식", "산맥의 중심에서 사방으로 뻗는 지기를 몸에 갈무리하는 수련."),
        "drill": ("조령관 성곽 수성전 입문", "문경새재 관문 수비를 바탕으로 한 좁은 길목 방어 전법.", "청주 병영 심화 · 호서 속오군 편제", "민병과 정규군을 신속히 규합해 협공을 펼치는 지휘법."),
    },
    "MAP_06": {
        "hyanggyo": ("공주 충현서원 명심보감 풀이", "선인들의 짧은 금언을 통해 마음가짐을 다잡는 서원 입문 강론.", "논산 돈암서원 심화 · 사계 예학대전", "김장생·송시열로 이어진 충청 예학의 엄정한 법도 전수."),
        "temple": ("마곡사 춘마곡 선 수행 입문", "계룡산과 태화산 숲속에서 맑은 호흡을 다스리는 참선.", "공주 갑사·동학사 심화 · 승병 진언집", "병란 속에서 사찰을 지켜낸 스님들의 정심(定心) 주문과 인내."),
        "shrine": ("계룡산 신원사 산신 정좌", "풍수의 큰 맥이 모이는 계룡산 중악단 앞의 기운 수련.", "유성 온천 심화 · 지열 회양법", "따뜻한 온천 지열로 막힌 혈을 풀고 내상을 회복하는 도인술."),
        "drill": ("해미읍성 진영 방패·창술", "충청 병마절도사가 주둔한 해미성에서의 창과 등패 실전 훈련.", "충청수영 심화 · 서해 조운선 호위진", "안흥량 거친 물길에서 해적을 물리치는 수군 병법."),
    },
    "MAP_07": {
        "hyanggyo": ("전주 향교 완판본 고전 강해", "전주의 넉넉한 인쇄 문화 속에서 펴낸 명문장과 사서 풀이.", "정읍 무성서원 심화 · 치도 경세론", "백성 가까이에서 목민관이 지켜야 할 공정과 애민의 학문."),
        "temple": ("김제 금산사 미륵 도량 입문", "호남 평야를 품은 모악산 큰 절에서 배우는 자비와 평등.", "무주 적상산 심화 · 실록 수호 법문", "조선왕조실록을 험산에 모셔 지킨 승가의 묵직한 수호 정신."),
        "shrine": ("마이산 탑사 음양 조식법", "바위 두 봉우리 사이에서 솟구치는 지기를 다스리는 호흡법.", "지리산 바래봉 심화 · 호남 선가 내공", "깊은 지리산 자락에서 수백 년 내려온 도가 정통 수련."),
        "drill": ("남원 교룡산성 기동 전법", "지리산 관문을 지키는 신속한 산성 보급과 궁술.", "전주 영장영 심화 · 호남 의병 연계진", "평야와 산간 병력이 한몸처럼 움직이는 장거리 포위술."),
    },
    "MAP_08": {
        "hyanggyo": ("광주 월봉서원 고봉 이기설", "기대승이 퇴계와 주고받은 서신의 논리와 겸손의 학풍 입문.", "강진 다산초당 심화 · 목민심서 실학", "정약용의 경세유표와 백성을 살리는 실용적 사회 개혁론."),
        "temple": ("해남 대흥사 다선일여 입문", "초의선사가 차 한 잔에 참선을 담아낸 조용한 마음 다스림.", "순천 송광사 심화 · 보조국사 수심결", "돈오점수와 정혜쌍수를 아우르는 한국 선불교의 정수."),
        "shrine": ("무등산 서석대 돌기운 정좌", "거대한 주상절리 바위 위에서 정신을 곧추세우는 수련.", "두륜산·월출산 심화 · 남해 선풍 환기법", "바다 안개와 바위 능선의 기운을 맑은 호흡으로 바꿔 내는 비법."),
        "drill": ("여수 좌수영 화전·조총 사격", "남해안 수군 거점에서 닦는 신속한 장전과 조준 감각.", "진도 벽파진 심화 · 명량 조류 전술", "울돌목 거친 물살을 적의 등에 업혀 역전시키는 이순신 장군 병법."),
    },
    "MAP_09": {
        "hyanggyo": ("경주 향교 신라 향가·화랑 입문", "원효·최치원의 사상과 세속오계의 기개를 배우는 고도 강학.", "안동 도산서원 심화 · 퇴계 성학십도", "열 폭의 그림으로 성인의 도리를 정리한 영남 유학의 최고봉."),
        "temple": ("경주 불국사 대승기신론소", "원효 대사의 화쟁 사상과 일심(一心)을 맑게 짚어 보는 법문.", "안동 봉정사 심화 · 화엄 일승법계도", "의상 대사의 법계도를 통해 만물의 연결을 깨닫는 고급 수행."),
        "shrine": ("경주 남산 석불 정좌법", "천 년의 돌부처가 지켜보는 골짜기에서 마음을 고요히 가다듬는 수련.", "청송 주왕산 심화 · 영남 선맥 운기법", "기암절벽 아래 폭포 소리를 뚫고 내면을 지키는 깊은 호흡법."),
        "drill": ("상주 진영 검술 기초", "영남 대로의 요충 상주에서 다지는 정직한 검격과 체력.", "안동·경주 심화 · 팔도 의병 결사 진법", "관군이 무너진 곳에서도 고장을 지켜낸 영남 의병의 항전 전술."),
    },
    "MAP_10": {
        "hyanggyo": ("진주 촉석서원 의기 충절론", "남강 변의 충의 정신과 선비의 절조를 일깨우는 강학.", "밀양·합천 심화 · 점필재 사림 예학", "김종직에서 시작된 영남 사림의 꼿꼿한 직언과 백성 구제론."),
        "temple": ("합천 해인사 대장경 판전 입문", "팔만대장경 경판의 숨결을 마주하며 배우는 불교의 대장정.", "양산 통도사 심화 · 금강계단 계율 요의", "부처의 사리를 모신 적멸보궁에서 내면의 어둠을 씻는 큰 법문."),
        "shrine": ("지리산 청학동 은둔 수련", "세속과 떨어진 별천지 청학동에서 전하는 장생 양생법.", "동래·가야산 심화 · 오행 조화 태극법", "지열 온천과 명산의 정기를 오행 상생으로 돌리는 고급 수련."),
        "drill": ("동래성 성곽 수비 훈련", "왜구 침입의 최전선에서 익히는 신속한 성벽 수호 훈련.", "통영 통제영 심화 · 학익진과 거북선 전법", "넓은 바다에서 적선을 학의 날개처럼 감싸 격파하는 필승 병법."),
    },
    "MAP_11": {
        "hyanggyo": ("황주 향교 해서 성리 입문", "서북 방어선의 중심에서 문무를 아우르며 선비의 품격을 다지는 강학.", "봉산·서흥 심화 · 서북 변방 경세책", "변경의 민심을 어루만지고 군량과 역참을 잇는 실용 유학."),
        "temple": ("황주 성불사 풍경 소리 참선", "정방산 기슭 옛 절의 풍경 소리를 들으며 잡념을 씻는 입문 수행.", "구월산 패엽사 심화 · 황해 승군 방어법", "서해안과 내륙 산성을 잇는 승군의 견고한 방어 마음가짐."),
        "shrine": ("정방산 암벽 기운 정좌", "험준한 바위산 능선에서 강인한 정신력을 기르는 수련.", "연탄·수안 심화 · 황해 도가 호신법", "안개 자욱한 산골짜기에서 요기를 물리치는 선도 정화법."),
        "drill": ("정방산성 장창·궁시 입문", "돌 성벽 위에서 먼 적을 겨누는 활쏘기와 창 방어술.", "황주 병영 심화 · 해서 기병 돌격 대응진", "북쪽 평야를 내닫는 기마병의 기세를 꺾는 장창·철책 진법."),
    },
    "MAP_12": {
        "hyanggyo": ("해주 소현서원 율곡 석담구곡", "이이가 강학하던 해주 고산구곡가와 서원 교육의 정수.", "연안 심화 · 의병 조헌·이정암 교범", "연안대첩을 승리로 이끈 문무 겸전 선비들의 결사 지휘록."),
        "temple": ("구월산 월정사 단군·부처 화합론", "민족의 시조 전설과 불교 자비가 어우러진 해서 사찰의 법문.", "신천 신광사 심화 · 열반경 깨달음 풀이", "생사의 두려움을 넘어 적 앞에서도 평정을 잃지 않는 참선법."),
        "shrine": ("구월산 삼성사 고조선 조식법", "환인·환웅·단군을 모신 영산에서 전하는 가장 오래된 호흡법.", "장산곶 심화 · 서해 해풍 대도술", "거친 서해 바람과 파도 소리를 내공으로 흡수하는 심화 수련."),
        "drill": ("연안성 토성 수비전", "해자와 흙성벽을 이용해 소수의 병력으로 대군을 막아내는 전술.", "해주 수영 심화 · 황해 연안 방어 진형", "장산곶 뱃길을 지키고 상선을 보호하는 실전 수군 전술."),
    },
    "MAP_13": {
        "hyanggyo": ("평양 숭인전 기자·고구려 사학", "대동강 유역의 오랜 역사와 관서 선비들의 자부심을 배우는 강독.", "안주·성천 심화 · 관서 실학 개방론", "물산 교역과 북방 개척을 함께 꾀한 평안도 상·학 합일론."),
        "temple": ("모란봉 영명사 대동강 반야문", "부벽루 곁 천년 고찰에서 세속의 영욕을 강물에 띄워 보내는 법문.", "묘향산 보현사 심화 · 서산대사 선가귀감", "선과 교를 하나로 꿰뚫어 본 서산대사의 핵심 수행 지침."),
        "shrine": ("성천 강선루 선도 운기법", "기암과 강물이 어우러진 관서 팔경에서 익히는 맑은 호흡.", "묘향산 심화 · 단군굴 개천 조식술", "묘향산 깊은 동굴에서 단군의 맑은 정기를 잇는 고급 도술 수련."),
        "drill": ("안주성 살수 도하 방어술", "청천강을 등지고 적의 도하를 요격하는 수공(水攻) 병법.", "평양 감영 심화 · 관서 포수 합동 일제사격", "평양성 성벽을 따라 편제된 화승총·활 동시 사격 전술."),
    },
    "MAP_14": {
        "hyanggyo": ("영변 향교 관서 강직론", "압록강을 마주한 변방의 선비들이 지킨 절개와 의리의 학문.", "의주·정주 심화 · 청북 역관 교섭술", "사신 행렬이 머물던 의주·정주의 외교 문답과 사리 분별법."),
        "temple": ("영변 약산 동대 참선 입문", "진달래 붉은 약산 절벽 위 천년 고찰에서 배우는 평온의 법문.", "용골산 심화 · 관북·관서 연대 보살행", "험한 북녘 전쟁터에서 백성을 살린 스님들의 용기와 구호."),
        "shrine": ("약산 세검정 선가 호흡", "맑은 영변 약수터 곁에서 오장육부를 다스리는 기초 양생법.", "강계 인풍루 심화 · 백두 서록 혹한 내공", "영하의 추위를 이겨내고 기혈을 데우는 북방 도가의 고법."),
        "drill": ("의주성 국경 파수 검문술", "압록강 국경 관문에서 수상한 자와 첩자를 가려내는 경계 훈련.", "용천·강계 심화 · 압록강 기습 요격전", "강얼음과 산성을 끼고 여진 기병을 상대하는 국경 실전 병법."),
    },
    "MAP_15": {
        "hyanggyo": ("함흥 문회서원 본관 예법", "북녘 큰 고을 함흥에서 정약전·이성계의 고사를 함께 살피는 강학.", "원산·안변 심화 · 북관 개척 경략록", "함경도의 험한 관문과 항구를 경영하는 큰 틀의 국가 경략론."),
        "temple": ("안변 석왕사 조왕 발원문", "이성계가 왕업을 꿈꾸며 기원했던 옛 절의 소원과 깨달음.", "북청·함흥 심화 · 동북 불교 정심 요람", "모진 북풍 앞에서도 흔들리지 않는 단단한 불심 수련록."),
        "shrine": ("마운령 영봉 기상 관측·조식", "동해와 높은 산맥이 만나는 고개에서 바람의 흐름을 타는 법.", "개마고원 심화 · 백두 영기 내단술", "개마고원의 찬 공기를 마시며 내력을 극한까지 벼리는 비법."),
        "drill": ("함흥 본영 편곤(도리깨) 입문", "기병과 중갑 적을 깨부수는 북방 특유의 편곤 타격술.", "북청·단천 심화 · 동북 진관 포위 격파진", "넓은 고원과 좁은 포구를 번갈아 쓰며 대군을 묶는 전략."),
    },
    "MAP_16": {
        "hyanggyo": ("길주·경성 육진 선비 입지록", "거친 북변 6진 땅에서도 붓을 놓지 않은 야인 교화와 교육의 글.", "회령·종성 심화 · 김종서 북방 경영론", "두만강 육진을 개척한 김종서의 백전불퇴 의지와 백성 이주책."),
        "temple": ("명천 칠보산 개심사 바위 참선", "북관 제일 명산 칠보산 기암 아래서 마음을 비우는 묵언 수행.", "경성 심화 · 북방 승병 호법 결의", "추위와 변란을 버텨 낸 북관 승가의 굳건한 호신 법문."),
        "shrine": ("칠보산 노적봉 산천 도인법", "기이한 바위 봉우리 사이를 도는 바람으로 몸을 가볍게 하는 입문법.", "백두산 심화 · 천지 현무 도법", "민족의 영산 백두산 천지 물을 바라보며 이르는 도가의 최고 경지."),
        "drill": ("경성·회령 육진 궁기병 기초", "두만강 여진족 기병에 맞서 말을 타며 쏘는 기사의 기초.", "온성·경흥 심화 · 여진 기병 섬멸전", "육진의 성채와 기병을 유기적으로 엮는 북방 최정예 섬멸 병법."),
    },
    "MAP_17": {
        "hyanggyo": ("제주 오현단 사서삼경 입문", "김정·송시열 등 제주 유배 학자들이 남긴 탐라 유학의 싹.", "대정 추사유배지 심화 · 세한도 추사체론", "고립된 유배지에서도 꺾이지 않는 김정희의 금석학과 학문혼."),
        "temple": ("관음사 한라산 영험 법문", "한라산 기슭 천년 도량에서 바다의 풍랑을 잠재우는 염불.", "원당봉 불탑사 심화 · 탐라 해탈 수행록", "화산섬의 거친 자연과 함께 호흡하는 제주 불교의 깊은 수행."),
        "shrine": ("산방산 굴사 해풍 정좌", "깎아지른 산방산 암굴에서 파도 소리를 명상으로 바꾼 수련.", "한라산 백록담 심화 · 영주 신선 기공", "남극 노인성이 비춘다는 한라산 꼭대기의 선가 비전 수련."),
        "drill": ("제주 화북진 방어 수성전", "섬 포구를 지키는 돌성곽 방어와 현무암 지형 매복술.", "정의·대정 심화 · 탐라 해로·육로 협공전", "섬을 에워싼 적선을 화공과 활로 막아 내는 제주 특화 병법."),
    },
}

TRACK_META = {
    "hyanggyo": {"facility": "hyanggyo", "xp_key": "yu", "sub_xp_key": "sa", "fatigue": 5.0},
    "temple": {"facility": "temple", "xp_key": "bul", "sub_xp_key": "", "fatigue": 0.0},
    "shrine": {"facility": "shrine", "xp_key": "seon", "sub_xp_key": "", "fatigue": -15.0},
    "drill": {"facility": "drill", "xp_key": "class_aff", "sub_xp_key": "sa", "fatigue": 20.0},
}

EQUIP_PASSIVES = [
    {"id": "pas_eq_steady_step", "name": "보행 안정", "source": "기본 입문", "default": True,
     "desc": "고른 보폭으로 이동해 전투 속도 +5%를 얻습니다.", "effects": {"spd_bonus": 0.05}},
    {"id": "pas_eq_sharp_eye", "name": "예리한 눈썰미", "source": "기본 입문", "default": True,
     "desc": "적의 틈을 읽어 치명타 확률 +3%를 얻습니다.", "effects": {"crit": 0.03}},
    {"id": "pas_eq_iron_guard", "name": "기초 호신강기", "source": "기본 입문", "default": True,
     "desc": "단단히 버티는 몸놀림으로 방어력 +5%를 얻습니다.", "effects": {"def_pct": 0.05}},

    {"id": "pas_eq_hyanggyo_2", "name": "사자소학 심득", "source": "향교 2강 수료",
     "desc": "언변과 품격이 갖춰져 설득 성공률 +10% · 명성 획득 +4%를 얻습니다.", "effects": {"persuade_bonus": 0.10, "reputation_gain": 0.04}},
    {"id": "pas_eq_hyanggyo_6", "name": "경세유표 통달", "source": "향교 6강 수료",
     "desc": "인간형 적 피해 +8% · 명성 획득 +6%를 얻습니다.", "effects": {"damage_vs": {"human": 0.08}, "reputation_gain": 0.06}},

    {"id": "pas_eq_temple_2", "name": "자비관상법", "source": "사찰 2강 수료",
     "desc": "마음을 다스려 전투 중 회복 효과 +8%를 얻습니다.", "effects": {"heal_bonus": 0.08}},
    {"id": "pas_eq_temple_6", "name": "금강반야 호체", "source": "사찰 6강 수료",
     "desc": "원령(귀신) 피해 +10% · 모든 원소 내성 +6%를 얻습니다.", "effects": {"damage_vs": {"ghost": 0.10}, "res_all": 0.06}},

    {"id": "pas_eq_shrine_2", "name": "청학 조식법", "source": "선도 명상 2강 수료",
     "desc": "가벼운 몸놀림으로 전투 속도 +8%를 얻습니다.", "effects": {"spd_bonus": 0.08}},
    {"id": "pas_eq_shrine_6", "name": "태청 도인술", "source": "선도 명상 6강 수료",
     "desc": "요괴 +10% · 용 +8% 피해 · 모든 원소 내성 +6%를 얻습니다.", "effects": {"damage_vs": {"yokai": 0.10, "dragon": 0.08}, "res_all": 0.06}},

    {"id": "pas_eq_drill_2", "name": "십팔기 보법", "source": "병영 2강 수료",
     "desc": "실전 보법을 익혀 공격력 +6%를 얻습니다.", "effects": {"atk_pct": 0.06}},
    {"id": "pas_eq_drill_6", "name": "무예도보통지 비전", "source": "병영 6강 수료",
     "desc": "공격력 +8% · 방어 무시 +6% · 치명타 확률 +4%를 얻습니다.", "effects": {"atk_pct": 0.08, "def_ignore": 0.06, "crit": 0.04}},

    {"id": "pas_eq_art_resonance", "name": "풍류 합주 기세", "source": "무형유산 전수",
     "desc": "우리 가락의 호흡으로 최대 체력 +8% · 공격력 +5%를 얻습니다.", "effects": {"hp_pct": 0.08, "atk_pct": 0.05}},
]

AWAKENED_16 = {
    "cp_yisunsin": {
        "skill": {"id": "sk_awk_yisunsin", "name": "명량 학익포진", "owner": "companion", "target": "enemies", "ap_cost": 3, "power": 1.25, "element": "fire", "affinity": "yu", "cooldown": 3,
                  "effects": {"debuff": {"def_pct": -0.20}, "buff_turns": 2},
                  "desc": "[각성] 이순신의 일제 포격으로 적 전체 타격(1.25) 및 2턴 방어 -20%. (3AP · 대기 3턴)"},
        "intro": "한산도와 명량에서 갈고닦은 학익진 비책을 그대에게만큼은 숨김없이 일러 주고 싶소.",
        "step0": "진영의 각도와 조류 흐름을 함께 짚어 보며 무너진 대열을 세우는 연습을 합니다.",
        "step1": "장도 끝에 담긴 결의를 확인하며 서로의 빈틈을 맡길 수 있는 전우로 거듭납니다.",
        "outro": "이제 내 장도 끝에는 그대의 이름이 함께 있소. 바다든 육지든 끝까지 함께 싸웁시다!",
    },
    "cp_jeongyakyong": {
        "skill": {"id": "sk_awk_jeongyakyong", "name": "다산 경세거중", "owner": "companion", "target": "allies", "ap_cost": 2, "power": 0.0, "element": "none", "affinity": "yu", "cooldown": 3,
                  "effects": {"party_heal_pct": 0.14, "buff": {"atk_pct": 0.18, "def_pct": 0.18}, "buff_turns": 3},
                  "desc": "[각성] 정밀한 계책으로 아군 전체 HP 14% 회복 + 3턴 공격·방어 +18%. (2AP · 대기 3턴)"},
        "intro": "유배지 초당에서 엮은 수만 자의 기록 중, 오직 믿을 만한 동행에게만 펼치는 비책이 있네.",
        "step0": "거중기 원리와 산성 축성 도면을 맞춰 보며 실용의 지혜를 나눕니다.",
        "step1": "어지러운 백성의 삶을 구제할 실학의 결론을 함께 도출했습니다.",
        "outro": "그대 덕분에 백성을 향한 내 글이 허공에 흩어지지 않게 되었군. 여유당전서를 맡기겠네!",
    },
    "cp_heojun": {
        "skill": {"id": "sk_awk_heojun", "name": "동의보감 회춘침", "owner": "companion", "target": "allies", "ap_cost": 2, "power": 0.0, "element": "water", "affinity": "yu", "cooldown": 3,
                  "effects": {"party_heal_pct": 0.24, "cleanse": True},
                  "desc": "[각성] 금침 의술로 아군 전체 상태이상 해제 + HP 24% 회복. (2AP · 대기 3턴)"},
        "intro": "평생 엮은 동의보감에도 차마 글로 다 적지 못한 구급 회춘 침법이 하나 있소.",
        "step0": "어려운 환자의 맥을 짚고 약초 배합 비율을 손끝으로 직접 익힙니다.",
        "step1": "죽음 직전의 숨을 붙잡는 응급 금침 시술을 함께 완수했습니다.",
        "outro": "의원이 동행을 믿지 못하면 침을 놓을 수 없지. 이 약침통의 비결은 이제 그대 것이오!",
    },
    "cp_hwangjini": {
        "skill": {"id": "sk_awk_hwangjini", "name": "만월 현학금곡", "owner": "companion", "target": "enemies", "ap_cost": 2, "power": 1.05, "element": "none", "affinity": "yu", "cooldown": 2,
                  "effects": {"status": {"id": "charm", "turns": 1, "chance": 0.55}, "gauge_push": 160},
                  "desc": "[각성] 청아한 거문고 음율로 적 전체 타격(1.05) + 55% 홀림 + 게이지 160 감소. (2AP · 대기 2턴)"},
        "intro": "벽계수도 돌아보던 내 거문고가 요즘은 오직 그대 발걸음 장단에만 울리더이다.",
        "step0": "송도 산천의 달빛 아래서 거문고 여섯 줄의 깊은 농현을 짚어 봅니다.",
        "step1": "거친 장꾼의 마음마저 녹이는 풍류 한 곡을 함께 완성했습니다.",
        "outro": "이 명월 거문고는 마음 맞춘 벗 앞에서만 참 소리를 내는 법. 끝까지 가락을 맞추십시다.",
    },
    "cp_kimhongdo": {
        "skill": {"id": "sk_awk_kimhongdo", "name": "신선도 일필기세", "owner": "companion", "target": "allies", "ap_cost": 2, "power": 0.0, "element": "none", "affinity": "yu", "cooldown": 3,
                  "effects": {"buff": {"atk_pct": 0.22, "speed_pct": 0.15}, "buff_turns": 3, "gauge_boost": 150},
                  "desc": "[각성] 거침없는 붓놀림으로 3턴 아군 공격 +22%·속도 +15%·게이지 +150. (2AP · 대기 3턴)"},
        "intro": "풍속화는 구경꾼의 숨소리까지 담아야 제맛이지! 자, 나와 같이 진짜 조선의 얼굴을 그리러 가세.",
        "step0": "씨름판과 대장간의 생동감 넘치는 장면을 현장에서 빠르게 화폭에 옮깁니다.",
        "step1": "선 하나에 백성들의 웃음과 기백이 살아 숨 쉬는 대작이 완성되었습니다.",
        "outro": "그대와 걷는 길이 내 평생 최고의 화첩일세! 이 단원 붓의 기운을 듬뿍 받게나.",
    },
    "cp_sinyunbok": {
        "skill": {"id": "sk_awk_sinyunbok", "name": "월하 미인 유혹", "owner": "companion", "target": "enemy", "ap_cost": 2, "power": 1.45, "element": "none", "affinity": "none", "cooldown": 2,
                  "effects": {"status": {"id": "charm", "turns": 2, "chance": 0.65}},
                  "desc": "[각성] 매혹적인 달빛 붓선으로 적 하나 타격(1.45) + 65% 확률로 2턴 홀림. (2AP · 대기 2턴)"},
        "intro": "세상의 어두운 규율 아래 숨은 진심을 그리는 법, 그대에게는 보여 드리고 싶소.",
        "step0": "초저녁 달빛이 비치는 골목과 나루터에서 색채의 은은한 번짐을 스케치합니다.",
        "step1": "붉은 치마와 푸른 저고리의 선명한 대비 속에서 진실한 감정을 길어 올립니다.",
        "outro": "내 전신첩의 마지막 빈 칸은 그대와 나눈 오늘 밤의 인연으로 채우겠소.",
    },
    "cp_c08": {
        "skill": {"id": "sk_awk_kimjeonghui", "name": "추사 세한금석파", "owner": "companion", "target": "enemy", "ap_cost": 3, "power": 1.85, "element": "earth", "affinity": "yu", "cooldown": 3,
                  "effects": {"def_ignore": 0.30},
                  "desc": "[각성] 비석을 쪼개는 추사체 기운으로 방어 30% 관통 일격(1.85). (3AP · 대기 3턴)"},
        "intro": "한겨울 소나무의 푸름을 알아주는 벗을 만났으니, 추사체의 참필의를 숨길 이유가 없지.",
        "step0": "옛 비문의 닳은 획을 함께 탁본하며 뼈대 있는 필력을 다집니다.",
        "step1": "세파에 꺾이지 않는 선비의 기개를 먹향 짙은 서첩에 함께 새겼습니다.",
        "outro": "세한연후에 송백의 뒤늦게 시듦을 안다 했소. 변치 않는 우정의 증거로 세한도 복본을 드리리다.",
    },
    "cp_c10": {
        "skill": {"id": "sk_awk_jangyeongsil", "name": "혼천의 천벌격", "owner": "companion", "target": "enemies", "ap_cost": 3, "power": 1.30, "element": "metal", "affinity": "yu", "cooldown": 3,
                  "effects": {"def_ignore": 0.20},
                  "desc": "[각성] 정밀한 천체 계산 기관 포격으로 방어 20% 무시 적 전체 타격(1.30). (3AP · 대기 3턴)"},
        "intro": "관노 출신 장인에게 손가락질 대신 믿음을 보내준 이는 그대가 처음이오. 새 병기를 시험합시다!",
        "step0": "톱니바퀴와 수력 진자의 맞물림을 맞춰 보며 새로운 기관 장치를 조립합니다.",
        "step1": "별자리의 오차까지 계산해 내는 초정밀 혼천 기관이 마침내 돌아가기 시작합니다.",
        "outro": "이 손끝의 기술은 모두 그대와 함께 백성을 편케 하기 위한 것이오. 소형 혼천의를 받으시오!",
    },
    "cp_samyeong": {
        "skill": {"id": "sk_awk_samyeong", "name": "금란가사 대자비진", "owner": "companion", "target": "allies", "ap_cost": 3, "power": 0.0, "element": "holy", "affinity": "bul", "cooldown": 4,
                  "effects": {"party_heal_pct": 0.18, "buff": {"def_pct": 0.30, "res_all": 0.25}, "buff_turns": 3},
                  "desc": "[각성] 승군의 대호법 결계로 아군 전체 HP 18% 회복 + 3턴 방어 +30%·저항 +25%. (3AP · 대기 4턴)"},
        "intro": "병란의 불길 속에서도 자비심을 잃지 않으려던 내 화두를 그대와 나누고 싶구려.",
        "step0": "전란에 스러진 넋을 기리며 승군 진영의 평온을 되찾아 줍니다.",
        "step1": "적 앞에서도 물러서지 않는 무외심(無畏心)의 결계를 함께 깨달았습니다.",
        "outro": "이 금란가사에 담긴 평화의 서원은 이제 그대의 발걸음과 함께 팔도에 퍼질 것이오.",
    },
    "cp_jeonuchi": {
        "skill": {"id": "sk_awk_jeonuchi", "name": "토정비결 화괘진", "owner": "companion", "target": "enemies", "ap_cost": 3, "power": 1.20, "element": "fire", "affinity": "seon", "cooldown": 3,
                  "effects": {"status": {"id": "burn", "turns": 2, "chance": 0.65}},
                  "desc": "[각성] 토정비결의 불괘(火卦)를 펼쳐 적 전체를 화염(1.20 · 65% 화상)으로 휩쌉니다. (3AP · 대기 3턴)"},
        "intro": "허허, 이 토정의 괴짜 노릇이 심심치는 않지? 이제 아껴 둔 괘풀이를 보여 줄 차례구만!",
        "step0": "쇠솥을 갓 삼아 쓰고 장터에 나가, 토정비결로 사람들의 한 해 운수를 재미있게 풀어 줍니다.",
        "step1": "소금을 구워 번 돈을 가난한 이들에게 모두 나눠 주고 껄껄 웃습니다.",
        "outro": "이 토정비결 한 권이면 좋은 일과 궂은일을 미리 짚으니 두려울 게 없지! 끝까지 함께 가 보세!",
    },
    "cp_honggildong": {
        "skill": {"id": "sk_awk_honggildong", "name": "율도 팔도 분신참", "owner": "companion", "target": "enemy", "ap_cost": 3, "power": 2.05, "element": "wind", "affinity": "seon", "cooldown": 3,
                  "effects": {"gauge_boost": 220},
                  "desc": "[각성] 여덟 홍길동의 합동 쾌검 일격(2.05) + 시전자 게이지 +220. (3AP · 대기 3턴)"},
        "intro": "아버지를 아버지라 부르지 못하던 설움을 알아준 의로운 벗이여, 활빈당의 비밀 병법을 펼치리다.",
        "step0": "동해 파도와 절벽을 오가며 여덟 분신의 호흡을 한 칼에 실어 맞추는 수련을 합니다.",
        "step1": "율도국의 이상을 품은 의적들의 결속이 한층 굳건해졌습니다.",
        "outro": "이제 그대는 내 율도국의 형제나 다름없소! 국왕인의 신의로 끝까지 함께 달리겠소.",
    },
    "cp_c55": {
        "skill": {"id": "sk_awk_chunhyang", "name": "일편단심 백절참", "owner": "companion", "target": "allies", "ap_cost": 2, "power": 0.0, "element": "none", "affinity": "yu", "cooldown": 3,
                  "effects": {"cleanse": True, "buff": {"atk_pct": 0.20, "def_pct": 0.15}, "buff_turns": 3},
                  "desc": "[각성] 백절불굴의 기개로 아군 전체 상태이상 해제 + 3턴 공격 +20%·방어 +15%. (2AP · 대기 3턴)"},
        "intro": "남원 옥중에서도 꺾이지 않던 신의를 이제는 그대의 여정을 지키는 힘으로 바꾸고 싶어요.",
        "step0": "광한루 봄바람 아래서 억울한 백성들의 사연을 하나하나 들어주고 정리합니다.",
        "step1": "어떤 협박 앞에서도 흔들리지 않는 절개와 용기를 서로 확인합니다.",
        "outro": "마음이 통했으니 이제 무서울 것이 없어요. 내 진심이 그대의 방패가 되어 드릴게요!",
    },
    "cp_c54": {
        "skill": {"id": "sk_awk_simcheong", "name": "인당수 연화 청수", "owner": "companion", "target": "allies", "ap_cost": 2, "power": 0.0, "element": "water", "affinity": "yu", "cooldown": 3,
                  "effects": {"party_heal_pct": 0.25, "buff": {"res_all": 0.20}, "buff_turns": 3},
                  "desc": "[각성] 연화봉의 가호로 아군 전체 HP 25% 회복 + 3턴 모든 내성 +20%. (2AP · 대기 3턴)"},
        "intro": "인당수 푸른 물결 속에서 피어났던 연꽃의 온기를 이제는 아픈 동료들에게 나누고 싶습니다.",
        "step0": "눈 먼 이들을 돕는 맑은 정성과 약수를 정갈하게 길어 올립니다.",
        "step1": "효심과 자애가 담긴 연꽃 빛깔이 일행의 상처를 포근히 감싸 안습니다.",
        "outro": "진심은 하늘과 바다도 감동시키는 법이지요. 인당수 연화좌의 축복을 함께 나눕니다!",
    },
    "cp_c37": {
        "skill": {"id": "sk_awk_cheoyong", "name": "처용가 벽사진경무", "owner": "companion", "target": "enemies", "ap_cost": 3, "power": 1.35, "element": "holy", "affinity": "seon", "cooldown": 3,
                  "effects": {"stun_turns": 1, "stun_kinds": ["ghost", "yokai"], "debuff": {"atk_pct": -0.20}, "buff_turns": 2},
                  "desc": "[각성] 역신을 물리는 처용 가무로 적 전체 타격(1.35) + 원령·요괴 기절 + 공격 -20%. (3AP · 대기 3턴)"},
        "intro": "서라벌 달밤에 역신마저 고개 숙이게 한 내 진짜 벽사 가무를 그대에게 보여 주겠노라.",
        "step0": "붉은 도포 자락을 휘날리며 동해 바다를 향해 웅장한 처용무 장단을 밟습니다.",
        "step1": "어떤 역병과 요귀도 감히 넘보지 못할 벽사의 기운이 두 사람 사이에 깃듭니다.",
        "outro": "내 처용 탈을 본 요귀는 백 리 밖으로 달아날 것이니, 안심하고 나아가시게!",
    },
    "cp_bari": {
        "skill": {"id": "sk_awk_bari", "name": "서천 생명수 대부활", "owner": "companion", "target": "allies", "ap_cost": 3, "power": 0.0, "element": "holy", "affinity": "seon", "cooldown": 4,
                  "effects": {"party_heal_pct": 0.30, "cleanse": True, "death_ward": {"turns": 2}},
                  "desc": "[각성] 서천 생명수로 아군 전체 상태이상 해제 + HP 30% 회복 + 2턴 불사 보호. (3AP · 대기 4턴)"},
        "intro": "서천 꽃밭을 지나 아홉 번의 고비를 넘긴 내 정성이 이제 그대 일행을 지키는 생명수가 되었소.",
        "step0": "이승과 저승의 경계에 선 서글픈 영혼들을 맑은 방울 소리로 달래 줍니다.",
        "step1": "오색 꽃과 약수가 한데 어우러져 시든 목숨도 되살리는 신비한 기운이 피어납니다.",
        "outro": "죽음의 그림자가 닥쳐도 내 생명수 병이 그대 숨을 끝까지 붙잡아 줄 것이오.",
    },
    "cp_jeju_simbang": {
        "skill": {"id": "sk_awk_simbang", "name": "설문대 큰굿 소용돌이", "owner": "companion", "target": "enemies", "ap_cost": 3, "power": 1.35, "element": "wind", "affinity": "seon", "cooldown": 3,
                  "effects": {"gauge_push": 200, "status": {"id": "fear", "turns": 1, "chance": 0.50}},
                  "desc": "[각성] 한라산과 백록담 바람굿으로 적 전체 타격(1.35) + 게이지 -200 + 50% 공포. (3AP · 대기 3턴)"},
        "intro": "탐라 일만이천 신명께서 그대의 진심을 어여삐 여기시니, 큰굿의 요령 비책을 열어 드리지요.",
        "step0": "바다 바람이 세찬 해신당 앞에서 오곡 주머니를 뿌리며 큰굿을 올립니다.",
        "step1": "설문대할망의 넉넉한 기운이 한라산을 넘어 일행의 발끝까지 스며듭니다.",
        "outro": "이제 바다든 뭍이든 탐라의 신명이 그대 곁을 지킬 것이니 두려움 없이 걸으소서!",
    },
}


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
    cp_doc = load("13_companions.json")
    sk_doc = load("14_skills.json")
    ck_doc = load("19_classes_knowledge.json")
    st_doc = load("24_story.json")

    nodes_by_id = {n["id"]: n for n in reg_doc["nodes"]}
    adj_nodes = defaultdict(list)
    for e in reg_doc.get("edges", []):
        adj_nodes[e["a"]].append(e["b"])
        adj_nodes[e["b"]].append(e["a"])
    nodes_by_reg = defaultdict(list)
    for n in reg_doc["nodes"]:
        if not n.get("hidden"):
            nodes_by_reg[n["region"]].append(n["id"])

    # 1. 00_overview.json
    ql = ov.setdefault("quest_limits", {})
    ex = ql.setdefault("exempt_types", ["hero_mandatory", "post_ending", "intro"])
    if "companion_bond" not in ex:
        ex.append("companion_bond")
    ov.setdefault("economy", {}).setdefault("quest_type_mult", {})["companion_bond"] = {"rep": 0.40, "money": 0.0}
    cp_cfg = ov.setdefault("companion_promotion", {})
    cp_cfg["bond_cap_before_quest"] = 50
    cp_cfg["bond_quest_bonus"] = 25
    ov.setdefault("facilities", {})["curriculum_tiers"] = {
        "1": {"label": "기초", "cost": 30, "hours": 2, "xp": 65, "sub_xp": 20},
        "2": {"label": "심화", "cost": 75, "hours": 4, "xp": 95, "sub_xp": 30},
    }

    # 2. 19_classes_knowledge.json: 136강 커리큘럼 + 장착 패시브 12종
    curriculum = {}
    lesson_cnt = 0
    for rid, tracks in CURRICULUM_TEXTS.items():
        rdict = {}
        for tkey, (t1, d1, t2, d2) in tracks.items():
            meta = TRACK_META[tkey]
            rdict[tkey] = [
                {"tier": 1, "title": t1, "summary": d1, "cost": 30, "hours": 2, "xp": 65, "sub_xp": 20 if meta["sub_xp_key"] else 0,
                 "xp_key": meta["xp_key"], "sub_xp_key": meta["sub_xp_key"], "fatigue": meta["fatigue"]},
                {"tier": 2, "title": t2, "summary": d2, "cost": 75, "hours": 4, "xp": 95, "sub_xp": 30 if meta["sub_xp_key"] else 0,
                 "xp_key": meta["xp_key"], "sub_xp_key": meta["sub_xp_key"], "fatigue": meta["fatigue"]},
            ]
            lesson_cnt += 2
        curriculum[rid] = rdict
    ck_doc["curriculum"] = curriculum
    ck_doc["equip_passives"] = EQUIP_PASSIVES

    # 3. 14_skills.json: 핵심 16명 각성 스킬
    awk_skills = [v["skill"] for v in AWAKENED_16.values()]
    upsert_rows(sk_doc["skills"], awk_skills)

    # 4. 13_companions.json + 24_story.json: 77명 signature_item/bonus & bond_quest
    extra_sigs = {
        "cp_namsago": "격암유록 비결권",
        "cp_sinyunbok": "혜원 전신첩 붓",
    }
    narratives = st_doc.setdefault("narratives", {})
    bond_q_cnt = 0

    for c in cp_doc["companions"]:
        cid = c["id"]
        cname = c["name"]
        if not str(c.get("signature_item", "")).strip():
            c["signature_item"] = extra_sigs.get(cid, f"{cname}의 애장품")
        fam = str(c.get("family", c.get("yu_bul_seon_type", "none")))
        if fam == "yu":
            c["signature_bonus"] = {"atk_pct": 0.04, "reputation_gain": 0.04}
        elif fam == "bul":
            c["signature_bonus"] = {"def_pct": 0.05, "heal_bonus": 0.06}
        elif fam == "seon":
            c["signature_bonus"] = {"res_all": 0.04, "spd_bonus": 0.05}
        else:
            c["signature_bonus"] = {"carry_bonus": 12, "sell_bonus": 0.04}

        awk = AWAKENED_16.get(cid)
        if awk:
            c["awakened_skill"] = awk["skill"]["id"]
        else:
            c.pop("awakened_skill", None)

        # 인연 전용 퀘스트 (연고 권역 2노드, 2~3등급 규칙)
        r_raw = c.get("recruit", {}).get("route", [])
        n0 = r_raw[0] if r_raw and r_raw[0] in nodes_by_id else "ND_02_CITY_HANYANGGYEONGJO"
        reg0 = nodes_by_id[n0]["region"]
        n1 = ""
        for cand in adj_nodes.get(n0, []):
            cn = nodes_by_id.get(cand)
            if cn and cn["region"] == reg0 and not cn.get("hidden") and cand != n0:
                n1 = cand
                break
        if not n1:
            for cand in nodes_by_reg.get(reg0, []):
                if cand != n0:
                    n1 = cand
                    break
        if not n1:
            n1 = "ND_02_TOWN_NORYANGJIN" if n0 != "ND_02_TOWN_NORYANGJIN" else "ND_02_CITY_SUWONHWASEONG"
        b_route = [n0, n1]
        btier = min(3, max(2, int(c.get("start_tier", c.get("tier", 2)))))
        bqid = f"q_bond_{cid}"
        bq_name = f"【인연】 {cname} — {c['signature_item']}"
        c["bond_quest"] = {
            "id": bqid,
            "name": bq_name,
            "tier": btier,
            "type": "companion_bond",
            "rules": "side_quest_rules",
            "min_rank": 1,
            "bond_req": 50,
            "trigger_node": n0,
            "route": b_route,
            "reward": {"bond_awaken": cid, "bond_gain": 25},
        }
        bond_q_cnt += 1

        nm0 = nodes_by_id[n0]["name"]
        nm1 = nodes_by_id[n1]["name"]
        sig_nm = c["signature_item"]
        narratives["quest:" + bqid] = {
            "status": "edited",
            "title": bq_name,
            "intro": {
                "bg": n0,
                "cast": ["hero", cid],
                "lines": [
                    {"who": cid, "text": awk["intro"] if awk else f"함께 여러 길을 걸어온 그대에게 내 {sig_nm}에 담긴 옛 사연을 들려주고 싶소."},
                    {"who": "hero", "text": f"기꺼이 함께 가겠습니다. {nm0}에서 {nm1}까지 그 사연을 매듭짓고 오죠."},
                ],
            },
            "steps": [
                {
                    "bg": n0,
                    "cast": ["hero", cid],
                    "lines": [
                        {"who": cid, "text": awk["step0"] if awk else f"{nm0} 땅을 다시 밟으니 {sig_nm}을 처음 품었던 시절이 떠오르는구려."},
                        {"who": "hero", "text": f"{nm0}에서 옛 단서를 확인했습니다. 이제 {nm1}로 향해 보시죠."},
                    ],
                },
                {
                    "bg": n1,
                    "cast": ["hero", cid],
                    "lines": [
                        {"who": cid, "text": awk["step1"] if awk else f"{nm1}까지 동행해 준 덕분에 오랜 마음의 짐을 비로소 내려놓았습니다."},
                        {"who": "hero", "text": "이제 서로를 온전히 믿고 더 먼 길도 함께 나아갈 수 있겠습니다."},
                    ],
                },
            ],
            "outro": {
                "bg": n1,
                "cast": ["hero", cid],
                "lines": [
                    {"who": cid, "text": awk["outro"] if awk else f"이 {sig_nm}의 참된 힘을 이제 그대 곁에서 온전히 발휘하겠소!"},
                    {"who": "hero", "text": f"{cname}의 유물이 각성하고 깊은 인연(친밀도 +25)이 맺어졌습니다!"},
                ],
            },
        }

    save("00_overview.json", ov)
    save("13_companions.json", cp_doc)
    save("14_skills.json", sk_doc)
    save("19_classes_knowledge.json", ck_doc)
    save("24_story.json", st_doc)

    print(
        f"[phase_s_depth] 팔도 강론 {lesson_cnt}강 · 장착 패시브 {len(EQUIP_PASSIVES)}종 · 각성 스킬 {len(awk_skills)}종 · 인연 퀘스트/전용 유물 {bond_q_cnt}명 완료"
    )


if __name__ == "__main__":
    main()
