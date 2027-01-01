class_name CityScenes
extends RefCounted
## 고을 그림 위 단추 자리표(1920×1080 그림 기준, 단추 왼쪽 위 모서리). 보이는 높이는 위에서 848 까지다.
##  · 큰 고을은 구역을 여러 개 둔다. 구역을 옮겨도 시간은 흐르지 않는다.
##  · at: 시설 id · 명소 id(lm_…) · 유산 id(her_…) · "gate"(성 밖으로)
##  · spare: 자리가 정해지지 않은 것(명소·유산·이따금 있는 시설)이 차례로 앉는 자리. 다 차면 오른쪽 줄에 놓인다.
##  · npc: 사람이 설 자리(왼쪽 위 모서리, 지름 78) · hid: 아직 모르는 곳 "?" 자리
## 찾는 차례: SCENES(고을마다 따로) → PICS(그림 파일 이름마다: 같은 그림을 쓰는 고을은 자리도 같다) → PICS["*"]
## 서로 겹치는 단추는 CityView 가 가까운 빈자리로 비켜 놓는다.

const SCENES := {
	"ND_17_TOWN_JOCHEON": [
		{"at": {"jumak": [190, 376], "forge_basic": [170, 262], "market5": [640, 262], "ferry": [1160, 372], "her_224": [1420, 420], "her_n014": [1190, 236],
			"homestead": [60, 520], "gate": [850, 700]},
			"npc": [[470, 560], [1400, 640], [680, 640]], "hid": [[1000, 352]]}],
	"ND_02_CITY_HANYANGGYEONGJO": [
		{"name": "숭례문 앞", "bg": "res://assets/scenes/district/hanyang_gate.png",
			"at": {"jumak": [150, 390], "gaekju": [740, 440], "forge": [1240, 520], "black_market": [420, 610], "lm_hanyang_sungryemun": [1440, 385], "gate": [1530, 650]},
			"npc": [[560, 700], [960, 740], [1290, 770]], "hid": [[1090, 660]]},
		{"name": "운종가", "bg": "res://assets/scenes/district/hanyang_market.png",
			"at": {"lm_hanyang_yukuijeon": [130, 452], "antique": [500, 556], "market": [745, 640], "restaurant": [1000, 470], "gongbang": [1268, 478],
				"lm_hanyang_podocheong": [1570, 410], "lm_hanyang_wongaksa": [900, 372]},
			"npc": [[1120, 735], [1600, 745], [420, 740]], "hid": [[284, 250]]},
		{"name": "궁궐 앞",
			"at": {"lm_hanyang_palace": [200, 190], "lm_hanyang_gyujanggak": [700, 560], "gwana": [1600, 430], "hyanggyo": [1210, 520], "bookstore": [1130, 640]},
			"npc": [[1040, 740], [1500, 740], [560, 740]], "hid": [[960, 420]]},
		{"name": "종묘·동대문", "bg": "res://assets/scenes/district/hanyang_jongmyo.png",
			"at": {"lm_hanyang_jongmyo": [170, 440], "yakbang": [860, 455], "hyeminseo": [1290, 450], "lm_hanyang_heunginjimun": [1440, 320], "carpenter": [1620, 610]},
			"npc": [[1330, 760], [690, 760], [330, 760]], "hid": [[1040, 760]]}],
}

## 큰 고을이 함께 쓰는 장터 구역. 제 장터 그림이 있는 고을은 QUARTERS 를 쓴다
const MARKET := {"name": "장터", "bg": "res://assets/scenes/district/common_market.png",
	"at": {"gaekju": [80, 340], "restaurant": [520, 400], "antique": [120, 690], "market": [720, 620], "black_market": [460, 540],
		"luxury": [1640, 420], "yakbang": [1230, 430], "hyeminseo": [1210, 560], "yakryeongsi": [1180, 690],
		"forge": [930, 400], "gongbang": [1430, 380], "carpenter": [1500, 560]},
	"npc": [[520, 730], [1040, 740], [1440, 740]], "hid": [[780, 480]]}

## 제 구역 그림이 있는 큰 고을: [관아 앞](고을 그림) 다음에 붙는 구역들(장터, 이름난 곳)
const QUARTERS := {
	"ND_13_CITY_PYEONGYANGBU": [
		{"name": "대동강 장터", "bg": "res://assets/scenes/district/pyeongyang_market.png",
			"at": {"gaekju": [60, 380], "restaurant": [350, 480], "black_market": [560, 620], "market": [1040, 480], "antique": [1000, 610], "forge": [1360, 420],
				"gongbang": [1280, 690], "yakbang": [1660, 340], "hyeminseo": [1640, 480], "luxury": [1060, 370]},
			"npc": [[460, 740], [860, 740], [1160, 740]], "hid": [[800, 420]]},
		{"name": "모란봉", "bg": "res://assets/scenes/district/pyeongyang_moranbong.png",
			"at": {"lm_pyeongyang_garrison": [80, 400], "bounty": [60, 620], "drill": [420, 640], "lm_pyeongyang_wall": [520, 320], "lm_pyeongyang_eulmildae": [960, 280],
				"lm_pyeongyang_bubyeokru": [1390, 440]},
			"npc": [[760, 720], [1080, 740], [1400, 740]], "hid": [[820, 420]]}],
	"ND_15_CITY_HAMHEUNGBU": [
		{"name": "만세교 장터", "bg": "res://assets/scenes/district/hamheung_market.png",
			"at": {"gaekju": [60, 400], "market": [400, 560], "antique": [180, 690], "lm_hamheung_mansegyo": [800, 480], "carpenter": [1160, 450], "gongbang": [1180, 600],
				"forge": [1440, 440], "yakbang": [1660, 380], "hyeminseo": [1660, 520], "black_market": [1500, 690], "luxury": [140, 480]},
			"npc": [[700, 720], [1000, 740], [1300, 740]], "hid": [[960, 380]]},
		{"name": "함흥본궁", "bg": "res://assets/scenes/district/hamheung_bongung.png",
			"at": {"lm_hamheung_bongung": [500, 410], "lm_hamheung_yukjin": [1420, 490], "drill": [1420, 690], "bounty": [1680, 610]},
			"npc": [[560, 720], [900, 740], [1160, 740]], "hid": [[1020, 420]]}],
	"ND_07_CITY_JEONJUJEONRAGAMYEONG": [
		{"name": "풍남문 장터", "bg": "res://assets/scenes/district/jeonju_market.png",
			"at": {"lm_jeonju_wanpanbon": [40, 400], "gongbang": [240, 520], "restaurant": [520, 500], "lm_jeonju_pungnammun": [830, 320], "yakryeongsi": [1090, 500],
				"gaekju": [1310, 440], "forge": [1650, 440], "carpenter": [1660, 580], "market": [880, 660], "antique": [500, 640], "black_market": [1360, 660], "luxury": [1340, 550]},
			"npc": [[420, 740], [780, 750], [1180, 740]], "hid": [[700, 400]]},
		{"name": "경기전", "bg": "res://assets/scenes/district/jeonju_gyeonggijeon.png",
			"at": {"lm_jeonju_gyeonggijeon": [420, 420], "hyeminseo": [1300, 480], "yakbang": [1630, 440]},
			"npc": [[560, 720], [900, 740], [1240, 740]], "hid": [[1060, 420]]}],
	"ND_01_CITY_GAESEONGBU": [
		{"name": "송상 거리", "bg": "res://assets/scenes/district/gaeseong_market.png",
			"at": {"market": [60, 450], "lm_gaeseong_songsang": [320, 390], "gaekju": [600, 540], "antique": [300, 680], "black_market": [760, 660], "yakbang": [1120, 420],
				"gongbang": [1430, 440], "carpenter": [1160, 580], "forge": [1440, 590], "restaurant": [1660, 420], "luxury": [40, 340]},
			"npc": [[640, 740], [1040, 740], [1340, 740]], "hid": [[940, 440]]},
		{"name": "선죽교", "bg": "res://assets/scenes/district/gaeseong_seonjukgyo.png",
			"at": {"lm_gaeseong_seonggyungwan": [240, 300], "lm_gaeseong_manwoldae": [1240, 330]},
			"npc": [[500, 730], [860, 750], [1260, 740]], "hid": [[1000, 360]]}],
	"ND_14_CITY_UIJUMOK": [
		{"name": "만상 장터", "bg": "res://assets/scenes/district/uiju_market.png",
			"at": {"gaekju": [60, 400], "market": [460, 550], "antique": [200, 690], "black_market": [760, 650], "forge": [1030, 480], "carpenter": [1160, 610],
				"lm_uiju_sahaenggwan": [1380, 420], "yakbang": [1660, 540], "luxury": [280, 470]},
			"npc": [[620, 740], [980, 740], [1400, 740]], "hid": [[820, 480]]},
		{"name": "통군정", "bg": "res://assets/scenes/district/uiju_tonggunjeong.png",
			"at": {"lm_uiju_uisungwan": [120, 440], "drill": [780, 620], "bounty": [860, 500], "lm_14_scenic_uijubaekmasanseongseongbyeokmitmugigo": [560, 350],
				"lm_uiju_tonggunjeong": [1440, 300]},
			"npc": [[600, 740], [960, 740], [1260, 740]], "hid": [[1120, 440]]}],
}

const PICS := {
	# ---------- 여러 고을이 함께 쓰는 그림
	"town_1": {"at": {"jumak": [210, 470], "forge_basic": [480, 370], "market5": [1400, 560], "gwana": [90, 320], "homestead": [420, 640], "gate": [900, 450]},
		"spare": [[1060, 640], [640, 560], [1440, 400], [900, 340]], "npc": [[700, 720], [1260, 730], [1680, 730]], "hid": [[1180, 340]]},
	"town_2": {"at": {"jumak": [270, 470], "forge_basic": [40, 640], "market5": [560, 660], "gwana": [1470, 460], "homestead": [1480, 640], "gate": [840, 500]},
		"spare": [[1130, 620], [690, 350], [1120, 400], [1180, 510], [860, 620]], "npc": [[400, 750], [960, 740], [1400, 740]], "hid": [[1020, 340]]},
	"town_3": {"at": {"jumak": [160, 440], "forge_basic": [420, 330], "market5": [470, 590], "gwana": [690, 390], "ferry": [1260, 470], "homestead": [60, 660], "gate": [820, 690]},
		"spare": [[1040, 330], [1440, 660], [1380, 340], [960, 580]], "npc": [[620, 740], [1160, 740], [320, 740]], "hid": [[1180, 620]]},
	"town": {"at": {"jumak": [190, 440], "forge_basic": [170, 320], "market5": [620, 320], "ferry": [1160, 400], "homestead": [60, 560], "gate": [850, 700]},
		"spare": [[1380, 480], [1080, 260]], "npc": [[470, 600], [1300, 720], [640, 640]], "hid": [[1000, 352]]},
	"station_1": {"at": {"jumak": [390, 450], "yeokcham": [1480, 430], "gate": [980, 500]},
		"spare": [[760, 660], [1140, 650], [140, 640]], "npc": [[560, 720], [980, 730], [1300, 740]], "hid": [[900, 390]]},
	"station_2": {"at": {"jumak": [300, 440], "yeokcham": [1480, 480], "gate": [930, 480]},
		"spare": [[760, 650], [1160, 650], [480, 640]], "npc": [[640, 730], [1000, 740], [1400, 740]], "hid": [[1040, 360]]},
	"station_3": {"at": {"jumak": [600, 450], "yeokcham": [60, 480], "ferry": [1480, 570], "gate": [1020, 690]},
		"spare": [[1060, 400], [700, 650], [1440, 420]], "npc": [[520, 730], [860, 740], [1400, 740]], "hid": [[1240, 380]]},
	"temple_1": {"at": {"temple": [440, 430], "gate": [700, 720]},
		"spare": [[1110, 540], [1480, 560], [1060, 380]], "npc": [[460, 740], [1100, 740], [1440, 740]], "hid": [[1420, 400]]},
	"temple_2": {"at": {"temple": [920, 480], "gate": [760, 720]},
		"spare": [[260, 400], [1420, 560], [1260, 380]], "npc": [[560, 740], [1080, 740], [300, 740]], "hid": [[1300, 480]]},
	"temple_3": {"at": {"temple": [460, 450], "gate": [860, 720]},
		"spare": [[1140, 620], [1060, 440], [1440, 400]], "npc": [[420, 740], [1160, 740], [680, 740]], "hid": [[1260, 360]]},
	"temple": {"at": {"temple": [320, 440], "gate": [780, 720]},
		"spare": [[1040, 470], [1420, 540]], "npc": [[620, 740], [1160, 740], [1420, 740]], "hid": [[1420, 420]]},
	"spring_1": {"at": {"bath": [520, 620], "jumak": [1380, 440], "gate": [820, 770]},
		"spare": [[1040, 440], [200, 480]], "npc": [[300, 750], [1240, 740], [1480, 740]], "hid": [[960, 360]]},
	"spring_2": {"at": {"bath": [600, 570], "jumak": [1440, 480], "gate": [880, 770]},
		"spare": [[1080, 440], [240, 460]], "npc": [[420, 750], [1220, 750], [1480, 750]], "hid": [[1060, 340]]},
	"spring_3": {"at": {"bath": [600, 560], "jumak": [1400, 440], "gate": [820, 770]},
		"spare": [[1020, 420], [240, 420]], "npc": [[420, 750], [1220, 750], [1480, 720]], "hid": [[960, 340]]},
	"beacon_1": {"at": {"beacon": [580, 560], "gate": [900, 720]},
		"spare": [[1520, 480], [1080, 400]], "npc": [[600, 720], [1280, 730], [360, 730]], "hid": [[1200, 420]]},
	"fort_1": {"at": {"checkpoint": [420, 400], "gate": [480, 620], "drill": [1010, 620], "bounty": [90, 620], "gwana": [480, 270], "ferry": [1420, 690]},
		"spare": [[1380, 470], [780, 690], [1000, 480], [1400, 580]], "npc": [[300, 750], [1100, 740], [1280, 740]], "hid": [[1260, 400]]},
	"seowon_1": {"at": {"hyanggyo": [560, 470], "gate": [1330, 560]},
		"spare": [[1060, 440], [60, 560], [1640, 560]], "npc": [[700, 740], [1160, 740], [420, 740]], "hid": [[1240, 340]]},
	"stupa_1": {"at": {"investigate": [840, 470], "gate": [560, 740]},
		"spare": [[1200, 620], [520, 600]], "npc": [[420, 740], [1240, 740], [1460, 740]], "hid": [[1260, 440]]},
	"ruin_1": {"at": {"investigate": [800, 480], "gate": [780, 740]},
		"spare": [[420, 600], [1340, 560]], "npc": [[600, 740], [1200, 740], [1400, 740]], "hid": [[1120, 420]]},
	"shrine_1": {"at": {"investigate": [420, 480], "gate": [860, 740]},
		"spare": [[1420, 480], [840, 560]], "npc": [[620, 740], [1240, 740], [1460, 740]], "hid": [[1120, 420]]},
	# ---------- 저마다 그림이 있는 마을·역참·진(대부분 제주)
	"ND_17_TOWN_DAEJEONGHYEON": {"at": {"jumak": [360, 500], "market5": [580, 360], "forge_basic": [40, 440], "gate": [940, 640]}, "spare": [[1300, 480], [560, 200]]},
	"ND_17_TOWN_SEOGWIPO": {"at": {"jumak": [140, 560], "market5": [660, 560], "forge_basic": [420, 430], "ferry": [1400, 560], "gate": [520, 720]}, "spare": [[980, 380], [1300, 330]]},
	"ND_17_STATION_SAMYANGCHAM": {"at": {"jumak": [380, 440], "yeokcham": [1420, 480], "gate": [900, 690]}, "spare": [[680, 640], [1060, 560]]},
	"ND_17_STATION_MYEONGWOLJINYEOKCHAM": {"at": {"jumak": [380, 440], "yeokcham": [1420, 480], "market5": [680, 640], "gate": [940, 700]}, "spare": [[1060, 560]]},
	"ND_17_FORT_HWABUKJIN": {"at": {"checkpoint": [420, 290], "gate": [500, 560], "drill": [140, 440], "bounty": [820, 640], "ferry": [1240, 450]}, "spare": [[1040, 560], [1400, 640]]},
	"ND_17_FORT_CHAGWIJIN": {"at": {"checkpoint": [420, 330], "drill": [90, 470], "bounty": [420, 590], "gate": [860, 740], "ferry": [1300, 620]}, "spare": [[1240, 360]]},
	"ND_17_FORT_BYEOLBANGJINSEONGJI": {"at": {"checkpoint": [470, 420], "gwana": [840, 500], "drill": [260, 600], "bounty": [1060, 650], "ferry": [1360, 500], "gate": [760, 740]}, "spare": [[1380, 620]]},
	"ND_17_SPRING_SANBANGSANTANSANONCHEON": {"at": {"bath": [860, 690], "jumak": [1400, 620], "gate": [1280, 770]}, "spare": [[480, 480]]},
	"ND_17_BEACON_JEJUSARABONGBONGSU": {"at": {"beacon": [560, 470], "gate": [860, 720]}, "spare": [[1440, 470]]},
	"ND_17_SEOWON_CHUSAYUBAEJI": {"at": {"hyanggyo": [1240, 420], "gate": [500, 720]}, "spare": [[720, 380]]},
	"ND_17_TEMPLE_JEJUWONDANGBONGBULTAPSA": {"at": {"temple": [320, 440], "gate": [780, 720]}, "spare": [[1040, 470], [1420, 540]]},
	"ND_16_TOMB_BAEKDUSANCHEONJIJECHEONDAN": {"at": {"investigate": [800, 400], "gate": [820, 740]}, "spare": [[380, 480], [1280, 480]]},
	# ---------- 큰 고을: 관아 앞(제 그림) + 장터
	"ND_01_CITY_GAESEONGBU": {"at": {"gwana": [260, 430], "jumak": [1560, 460], "bookstore": [540, 560], "hyanggyo": [620, 660], "gate": [960, 700], "lm_gaeseong_gyeongcheonsa": [1180, 330]},
		"spare": [[1120, 440], [1060, 560], [880, 330], [1320, 620]]},
	"ND_01_CITY_GANGHWAYUSUBU": {"at": {"gwana": [1420, 430], "jumak": [90, 560], "ferry": [620, 500], "hyanggyo": [1130, 560], "bookstore": [1200, 660], "gate": [700, 690]}, "spare": [[620, 380], [1120, 320]]},
	"ND_02_CITY_GWANGJUYUSUBU": {"at": {"gwana": [1460, 480], "jumak": [40, 560], "hyanggyo": [1120, 590], "bookstore": [1180, 690], "gate": [640, 690]}, "spare": [[1380, 330], [480, 480]]},
	"ND_02_CITY_SUWONHWASEONG": {"at": {"gate": [340, 640], "gwana": [1310, 540], "jumak": [1500, 650], "hyanggyo": [1590, 440], "bookstore": [1180, 660]},
		"spare": [[240, 380], [780, 360], [60, 520], [860, 560]]},
	"ND_03_CITY_CHEOLWONDOHOBU": {"at": {"gwana": [1400, 400], "gate": [1410, 590], "jumak": [1020, 640], "hyanggyo": [960, 420], "bookstore": [1080, 520]}, "spare": [[360, 560], [560, 400]]},
	"ND_03_CITY_CHUNCHEONBU": {"at": {"gwana": [400, 530], "jumak": [30, 440], "hyanggyo": [660, 500], "bookstore": [640, 640], "gate": [900, 710]},
		"spare": [[1140, 480], [1380, 660], [340, 330], [1100, 590]]},
	"ND_04_CITY_WONJUGANGWONGAMYEONG": {"at": {"gate": [340, 590], "gwana": [1300, 550], "jumak": [50, 660], "hyanggyo": [680, 560], "bookstore": [1120, 680]},
		"spare": [[700, 430], [1380, 400], [660, 670], [980, 400]]},
	"ND_04_CITY_GANGREUNGDAEDOHOBU": {"at": {"gwana": [380, 530], "gate": [420, 690], "jumak": [1560, 660], "ferry": [1260, 560], "hyanggyo": [340, 400], "bookstore": [820, 650]}, "spare": [[860, 480], [1120, 440]]},
	"ND_05_CITY_CHUNGJUMOK": {"at": {"gwana": [1560, 440], "jumak": [1240, 500], "hyanggyo": [1160, 620], "bookstore": [1500, 330], "gate": [800, 710]}, "spare": [[280, 600], [680, 480]]},
	"ND_05_CITY_CHEONGJUMOK": {"at": {"gwana": [300, 430], "gate": [700, 580], "jumak": [1500, 470], "hyanggyo": [980, 560], "bookstore": [1120, 670]}, "spare": [[880, 430]]},
	"ND_06_CITY_GONGJUCHUNGCHEONGGAMYEONG": {"at": {"gwana": [960, 560], "gate": [1480, 590], "jumak": [760, 680], "hyanggyo": [1500, 410], "bookstore": [1060, 680]}, "spare": [[820, 400], [280, 560]]},
	"ND_06_CITY_HONGJUMOK": {"at": {"gwana": [320, 430], "gate": [320, 620], "jumak": [700, 620], "hyanggyo": [760, 480], "bookstore": [1000, 660]}, "spare": [[1240, 540], [1380, 660], [1060, 440]]},
	"ND_07_CITY_JEONJUJEONRAGAMYEONG": {"at": {"gate": [1380, 600], "gwana": [260, 420], "jumak": [300, 580], "hyanggyo": [30, 560], "bookstore": [560, 660]},
		"spare": [[1380, 350], [720, 520], [860, 640]]},
	"ND_07_CITY_NAMWONDOHOBU": {"at": {"gwana": [1400, 450], "jumak": [1120, 620], "hyanggyo": [300, 540], "bookstore": [620, 560], "gate": [800, 710]}, "spare": [[860, 440]]},
	"ND_08_CITY_NAJUMOK": {"at": {"gwana": [360, 480], "jumak": [880, 520], "hyanggyo": [80, 600], "bookstore": [620, 610], "gate": [960, 680]}, "spare": [[1400, 520], [1160, 400]]},
	"ND_08_CITY_SUNCHEONDOHOBU": {"at": {"gwana": [1440, 400], "gate": [1460, 620], "jumak": [220, 480], "hyanggyo": [320, 620], "bookstore": [700, 600]}, "spare": [[860, 440], [1120, 560]]},
	"ND_08_CITY_GWANGJUMOK": {"at": {"gwana": [360, 450], "jumak": [1540, 530], "hyanggyo": [1260, 480], "bookstore": [1320, 620], "gate": [900, 680]}, "spare": [[1120, 340], [740, 560]]},
	"ND_09_CITY_SANGJUMOK": {"at": {"gwana": [1480, 480], "jumak": [60, 520], "hyanggyo": [1180, 620], "bookstore": [860, 560], "gate": [760, 700]}, "spare": [[460, 540], [780, 440]]},
	"ND_09_CITY_ANDONGDAEDOHOBU": {"at": {"gwana": [300, 440], "jumak": [640, 540], "hyanggyo": [60, 580], "bookstore": [620, 660], "gate": [860, 710]},
		"spare": [[1520, 420], [1100, 560], [1000, 440], [1380, 650], [760, 400]]},
	"ND_09_CITY_GYEONGJUBU": {"at": {"gwana": [1380, 460], "jumak": [1240, 640], "hyanggyo": [960, 620], "bookstore": [1530, 660], "gate": [700, 700]},
		"spare": [[180, 440], [480, 480], [680, 590], [300, 620]]},
	"ND_10_CITY_DAEGUGYEONGSANGGAMYEONG": {"at": {"gwana": [280, 440], "gate": [700, 590], "jumak": [1220, 540], "hyanggyo": [60, 560], "bookstore": [1020, 640]}, "spare": [[960, 440]]},
	"ND_10_CITY_JINJUMOK": {"at": {"gwana": [1420, 340], "jumak": [1120, 540], "hyanggyo": [1440, 500], "bookstore": [300, 560], "gate": [700, 740]}, "spare": [[820, 640], [560, 440]]},
	"ND_10_CITY_DONGRAEHYEON": {"at": {"gate": [240, 560], "gwana": [620, 440], "jumak": [1540, 560], "ferry": [1220, 560], "hyanggyo": [200, 400], "bookstore": [620, 660]}, "spare": [[1000, 440]]},
	"ND_11_CITY_HWANGJUMOK": {"at": {"gwana": [1440, 430], "jumak": [200, 560], "hyanggyo": [1220, 540], "bookstore": [1280, 650], "gate": [800, 710]}, "spare": [[700, 500]]},
	"ND_11_CITY_BONGSANGUN": {"at": {"gwana": [340, 500], "jumak": [1480, 480], "hyanggyo": [760, 560], "bookstore": [1240, 640], "gate": [840, 700]}, "spare": [[980, 440]]},
	"ND_12_CITY_HAEJUMOK": {"at": {"gwana": [1420, 410], "gate": [1380, 630], "jumak": [60, 480], "hyanggyo": [700, 580], "bookstore": [960, 660]}, "spare": [[520, 460]]},
	"ND_12_CITY_YEONANDOHOBU": {"at": {"gate": [320, 620], "gwana": [300, 430], "jumak": [1120, 480], "ferry": [1340, 570], "hyanggyo": [740, 540], "bookstore": [900, 660]}, "spare": [[780, 420], [1180, 680]]},
	"ND_13_CITY_PYEONGYANGBU": {"at": {"gate": [290, 620], "gwana": [280, 330], "jumak": [30, 600], "hyanggyo": [620, 560], "bookstore": [620, 680], "lm_pyeongyang_botongmun": [620, 460]},
		"spare": [[1420, 400], [860, 430], [1040, 640], [1380, 540], [240, 450], [1300, 700], [960, 540]]},
	"ND_13_CITY_ANJUMOK": {"at": {"gwana": [1420, 430], "jumak": [1180, 560], "hyanggyo": [1440, 650], "bookstore": [1140, 680], "gate": [620, 740]}, "spare": [[240, 540], [680, 560]]},
	"ND_14_CITY_UIJUMOK": {"at": {"gate": [1400, 660], "gwana": [340, 400], "jumak": [1560, 460], "hyanggyo": [560, 560], "bookstore": [600, 680]},
		"spare": [[960, 540], [180, 640], [1060, 430], [1120, 650], [760, 430], [240, 520]]},
	"ND_14_CITY_YEONGBYEONDAEDOHOBU": {"at": {"gate": [1480, 600], "gwana": [1480, 420], "jumak": [1160, 560], "hyanggyo": [1160, 450], "bookstore": [1120, 680]}, "spare": [[1240, 300], [200, 540], [680, 560]]},
	"ND_15_CITY_HAMHEUNGBU": {"at": {"gwana": [320, 500], "jumak": [640, 620], "hyanggyo": [50, 580], "bookstore": [560, 400], "gate": [860, 720]},
		"spare": [[1120, 560], [1340, 440], [1000, 430], [1160, 670], [1400, 660], [820, 510]]},
	"ND_15_CITY_BUKCHEONGDOHOBU": {"at": {"gwana": [1500, 500], "jumak": [30, 480], "hyanggyo": [320, 500], "bookstore": [1160, 580], "gate": [820, 700]}, "spare": [[600, 560], [840, 440], [1260, 690]]},
	"ND_16_CITY_GYEONGSEONGDOHOBU": {"at": {"gate": [310, 640], "gwana": [280, 380], "jumak": [1480, 540], "hyanggyo": [700, 560], "bookstore": [880, 670]}, "spare": [[1020, 480], [1220, 620]]},
	"ND_16_CITY_GILJUMOK": {"at": {"gate": [1440, 600], "gwana": [1420, 430], "jumak": [1060, 560], "hyanggyo": [780, 480], "bookstore": [820, 650]}, "spare": [[80, 500], [420, 620]]},
	"ND_17_CITY_JEJUMOKJEJUEUPSEONG": {"at": {"gwana": [420, 520], "jumak": [1060, 560], "hyanggyo": [840, 440], "bookstore": [700, 660], "ferry": [1380, 560], "gate": [980, 690]}, "spare": [[1180, 430], [200, 400], [260, 640]]},
	"ND_15_CITY_DEOKWONDOHOBUWONSANPO": {"at": {"gwana": [1480, 420], "ferry": [260, 620], "jumak": [40, 480], "hyanggyo": [1160, 440], "bookstore": [1120, 560], "gate": [760, 740]}, "spare": [[640, 440]]},
	"ND_16_CITY_BURYEONGDOHOBUCHEONGJINPO": {"at": {"gate": [280, 620], "gwana": [280, 400], "jumak": [1540, 510], "ferry": [1220, 620], "hyanggyo": [620, 500], "bookstore": [760, 660]}, "spare": [[1400, 400], [940, 420]]},
	# ---------- 명승지와 그 밖: 누를 곳이 한둘뿐이다
	"*": {"at": {"scenic": [800, 470], "investigate": [800, 470], "hazard": [760, 540], "ferry": [1320, 560], "jumak": [360, 560], "market5": [620, 640],
		"forge_basic": [180, 460], "gwana": [420, 400], "temple": [500, 460], "hyanggyo": [600, 460], "beacon": [600, 480], "bath": [600, 600], "yeokcham": [1380, 480], "gate": [800, 720]},
		"spare": [[1180, 600], [440, 600], [1220, 380], [480, 360]]},
}
const NPC_SPOTS := [[600, 740], [1240, 740], [1460, 740], [360, 740]]
const HID_SPOT := [[1120, 340]]

static var _memo := {}  ## 고을|철 → 구역들


static func districts(nid: String) -> Array:
	if SCENES.has(nid):
		return SCENES[nid]
	var key := "%s|%d" % [nid, GameState.season()]
	if not _memo.has(key):
		var t := DialogueSystem.background(nid)
		var pic := t.resource_path.get_file().get_basename() if t != null else ""
		var d: Dictionary = PICS.get(pic, PICS["*"]).duplicate()
		if not d.has("npc"):
			d["npc"] = NPC_SPOTS
		if not d.has("hid"):
			d["hid"] = HID_SPOT
		if String(DataDB.get_row(nid).get("type", "")) == "city":
			d["name"] = "관아 앞"
			_memo[key] = [d] + QUARTERS.get(nid, [MARKET])
		else:
			_memo[key] = [d]
	return _memo[key]


## key(시설·명소·유산 id)가 있는 구역. 자리표에 없으면 첫 구역
static func district_of(nid: String, key: String) -> int:
	var ds := districts(nid)
	for i in ds.size():
		if ds[i]["at"].has(key):
			return i
	return 0


## 구역 그림. 따로 없으면 null(고을 그림을 쓴다)
static func picture(d: Dictionary) -> Texture2D:
	return Assets.tex(String(d.get("bg", "")))
