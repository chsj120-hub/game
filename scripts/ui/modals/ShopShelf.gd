class_name ShopShelf
extends RefCounted
## 시설별 진열. TradeSystem.shop_list()(거점 전체 목록)를 연 시설에 맞게 나눠 보여준다.
## 파는 품목 자체는 바꾸지 않는다. 맞는 시설이 없는 품목은 장터에, 장터도 없으면 모든 가게에 놓는다.

const SELLERS := ["market", "market5", "forge", "forge_basic", "gongbang", "carpenter", "bookstore",
	"yakbang", "hyeminseo", "yakryeongsi", "restaurant", "yeokcham", "ferry", "temple", "luxury", "waegwan", "jumak"]
const ALIAS := {"market5": "market", "forge_basic": "forge", "hyeminseo": "yakbang", "yakryeongsi": "yakbang"}
const METAL := ["mat_iron", "mat_steel", "mat_copper", "mat_tin", "mat_bronze", "mat_brass", "mat_charcoal",
	"mat_saltpeter", "mat_sulfur", "mat_gunpowder", "mat_dokkaebi_shard", "mat_yokai_charcoal"]
const WOOD := ["mat_wood", "mat_pine", "mat_oak", "mat_birch", "mat_ginkgo", "mat_bamboo"]
const CLOTH := ["mat_cotton", "mat_hemp", "mat_silk_thread", "mat_ghost_silk", "mat_cowhide", "mat_rabbit_hide",
	"mat_wolf_hide", "mat_boar_hide", "mat_deer_hide"]


## 가게마다의 분위기: 대표 색, 주인, 배경 그림, 인사말(가게를 열 때마다 돌아가며 한 줄)
const THEME := {
	"market": {"color": Color(0.80, 0.42, 0.08), "keeper": "장터 상인", "npc": "npc_merchant", "bg": "market",
		"lines": ["어서 오시오! 길에 쓸 물건은 죄다 갖추었소.", "살 물건은 거래창에 담아 두시오. 한꺼번에 셈하리다.", "이 고장 특산물은 멀리 가져갈수록 값이 뛰는 법이오.", "길 떠나기 전에 곡식부터 넉넉히 챙겨 두시구려.", "덤은 못 드려도 내 저울은 한 치 속이지 않소."], "city_lines": ["도성 장터 물건은 발이 빠르오. 눈여겨본 건 얼른 담으시오."], "village_lines": ["장날이 아니라 가짓수는 적어도 쓸 만한 것만 골라 놓았소."]},
	"restaurant": {"color": Color(0.72, 0.30, 0.20), "keeper": "식당 주인", "npc": "npc_innkeeper", "bg": "inn",
		"lines": ["시장하시구려! 방금 김 오르는 솥뚜껑을 열었소.", "먹을거리는 거래창에 골라 담아 두시오. 한 번에 싸 드리리다.", "배가 든든해야 험한 고개도 거뜬히 넘는 법이오.", "먼 길 가실 거면 식기 전에 국밥 한 그릇 챙겨 가시오."], "city_lines": ["이 거리에서 우리 집 국물 맛 모르면 도성 사람 아니오."], "village_lines": ["반찬은 뒷밭에서 갓 뜯어 무친 것이라 풋내가 살아 있소."]},
	"jumak": {"color": Color(0.55, 0.33, 0.18), "keeper": "주모", "npc": "npc_innkeeper", "bg": "inn",
		"lines": ["국밥 끓이는 법을 찾으시오? 이 조리서가 제일 쉽소.", "마음에 드는 책은 거래창에 담아 두시오. 한 번에 셈해 드리리다.", "조리서 한 번 익혀 두면 어느 들판에서든 솥을 걸 수 있소.", "글이 길지 않고 알기 쉽게 적어 놓아 따라 하기 좋구려."], "city_lines": ["도성 손님 입맛에 맞춘 귀한 요리 책도 몇 권 들여놓았소."], "village_lines": ["시골 주막에서 대대로 내려오던 손맛을 적은 책이라오."]},
	"forge": {"color": Color(0.35, 0.33, 0.36), "keeper": "대장장이", "npc": "npc_elder", "bg": "forge",
		"lines": ["쇠는 붉게 달았을 때 두드려야 제대로 여무는 법이오.", "필요한 연장이나 쇠붙이는 거래창에 담아 두시오. 한 번에 내어 주리다.", "무딘 날로는 산짐승 가죽도 못 뚫겠구려. 잘 골라 보시오.", "좋은 쇠만 가져오면 내가 제대로 벼려 드리리다.", "화덕 앞은 뜨거우니 물건만 찬찬히 보고 골라 가시오."], "city_lines": ["군기시에 대던 솜씨로 벼린 것들이오. 값은 좀 나가도 제 몫을 하오."], "village_lines": ["호미 벼리던 화덕이지만 칼날 하나는 짱짱하게 세워 두었소."]},
	"yakbang": {"color": Color(0.18, 0.45, 0.28), "keeper": "의녀", "npc": "npc_uinyeo", "bg": "yakbang",
		"lines": ["낯빛이 다소 피곤해 보입니다. 필요한 약재부터 살펴보세요.", "챙길 약과 풀은 거래창에 모아 두세요. 한 번에 정갈히 싸 드릴게요.", "산길에 오르실 땐 해독제와 상처 약을 꼭 지니셔야 합니다.", "약은 제때 챙겨 두는 것이 제일 큰 예방입니다."], "city_lines": ["팔도에서 올라온 귀한 약재도 들어왔으니 천천히 둘러보세요."], "village_lines": ["뒷산에서 캔 약초를 그늘에 정성껏 말려 둔 것들입니다."]},
	"gongbang": {"color": Color(0.40, 0.24, 0.52), "keeper": "공방 장인", "npc": "npc_elder", "bg": "forge",
		"lines": ["하나하나 손이 많이 간 물건이니 찬찬히 살펴보시오.", "마음에 드는 물건은 거래창에 올려 두시오. 한꺼번에 포장해 드리리다.", "서둘러 대충 만든 물건은 이 선반에 하나도 없소.", "제대로 고르면 손주 대까지도 거뜬히 쓸 솜씨라오."], "city_lines": ["큰 댁에서 맞춰 가던 솜씨니 빛깔부터 다를 것이오."], "village_lines": ["농한기에 틈틈이 엮은 것이라 투박해도 튼튼하기는 으뜸이오."]},
	"carpenter": {"color": Color(0.48, 0.32, 0.12), "keeper": "목수", "npc": "npc_elder", "bg": "forge",
		"lines": ["나무는 그늘에 말린 세월만큼 단단히 여무는 법일세.", "쓸 목재가 있으면 거래창에 담아 두게. 한꺼번에 묶어 주지.", "수레 살 하나도 허투루 깎지 않았으니 믿고 골라 보게.", "나무결을 거스르면 아무리 굵은 들보라도 쉽게 부러지는 법이지."], "city_lines": ["큰 집 들보 올리던 목수 손이니 튼튼함은 걱정 말게."], "village_lines": ["뒷산 소나무를 겨울에 베어 묵혀 둔 것이라 결이 참 곱네."]},
	"bookstore": {"color": Color(0.14, 0.25, 0.48), "keeper": "책방 선비", "npc": "npc_scholar", "bg": "bookstore",
		"lines": ["찾으시는 서책이나 비전서가 있으시오?", "고르신 책은 거래창에 쌓아 두시오. 한꺼번에 셈하여 묶어 드리리다.", "비전서 한 권만 제대로 익혀도 손끝의 솜씨가 달라지지요.", "길눈도 글눈에서 트이는 법이니 천천히 살펴보시오."], "city_lines": ["멀리 사행길에서 들여온 귀한 책도 몇 권 놓아두었소."], "village_lines": ["서가는 작아도 한 자 한 자 정성껏 베껴 적은 책들이오."]},
	"yeokcham": {"color": Color(0.46, 0.20, 0.12), "keeper": "역졸", "npc": "npc_soldier", "bg": "yeokcham",
		"lines": ["다리 튼튼하고 길 잘 아는 놈들로만 매어 두었소.", "필요한 채비는 거래창에 담아 두시오. 출발 전에 한 번에 내어 드리리다.", "먼 길 갈 땐 두 발보다 말굽 빌리는 편이 훨씬 낫지 않소?", "해 떨어지기 전에 길을 잡아야 산길에서 고생을 덜 하오."], "city_lines": ["파발이 잦은 큰 역참이라 튼튼한 말이 넉넉히 준비되어 있소."], "village_lines": ["외진 역이라 말 수가 적소. 데려가시거든 살살 아껴 다뤄 주시오."]},
	"ferry": {"color": Color(0.13, 0.34, 0.47), "keeper": "배 짓는 목수", "npc": "npc_fisher", "bg": "ferry",
		"lines": ["물이 새는 배는 내 손으로 내보낸 적이 없소.", "사신 배는 이 나루에 매어 드리리다. 뱃길을 고를 때 몰고 나가시오.", "세워만 두어도 정박료가 드니, 자주 나가실 분이 사셔야 하오.", "배는 들고 다니는 물건이 아니오. 항구에서 항구로만 다닌다오."], "city_lines": ["큰 항구라 배 보러 오는 분이 많소. 천천히 둘러보시오."], "village_lines": ["작은 포구지만 배 짓는 솜씨는 큰 고을에 지지 않소."]},
	"temple": {"color": Color(0.44, 0.36, 0.14), "keeper": "스님", "npc": "npc_monk", "bg": "temple",
		"lines": ["나무아미타불. 먼 길 걸으시느라 고단하시지요.", "필요한 것만 거래창에 담아 두세요. 쓸 만큼만 정갈히 챙겨 드립니다.", "잠시 향 내음 맡으며 차 한 잔 들고 숨을 돌리시지요.", "욕심을 비우고 꼭 필요한 물건만 지니면 발걸음이 가벼워집니다.", "경내 샘물이 맑고 달답니다. 목 축이고 천천히 떠나세요."], "city_lines": ["큰 절이라 여러 고을에서 시주 들어온 귀한 물건도 놓여 있습니다."], "village_lines": ["산사라 조촐하지만 정성껏 마련한 것들이니 편히 살펴보세요."]},
}


## 고급상점은 종류마다 색·주인·인사말이 다르다
const LUXURY_THEME := {
	"yugui": {"color": Color(0.62, 0.12, 0.10), "keeper": "육의전 도행수", "npc": "npc_merchant", "bg": "market",
		"lines": ["팔도에서 으뜸가는 물건만 가려 들여놓았소.", "고르신 물목은 거래창에 올려 두시오. 장부에 맞춰 한꺼번에 셈하리다.", "나라에 대는 물건이라 에누리는 없소. 대신 품질은 보증하지요.", "눈으로 둘러보시는 건 값을 받지 않으니 찬찬히 살피시오."]},
	"jinsang": {"color": Color(0.55, 0.38, 0.05), "keeper": "진상방 아전", "npc": "npc_official", "bg": "gwana",
		"lines": ["임금께 올리고 남은 귀한 물목이라 흔치 않소.", "필요한 물건은 거래창에 담아 두시오. 장부에 적고 한꺼번에 내어 드리리다.", "고을 살림이 넉넉해질수록 더 귀한 물건이 들어오는 법이지요.", "올해 들여온 진상품은 빛깔과 결부터 남다르오."]},
	"gwimul": {"color": Color(0.08, 0.36, 0.42), "keeper": "귀물전 객상", "npc": "npc_traveler", "bg": "ferry",
		"lines": ["바다 건너, 국경 너머에서 겨우 구해 온 진귀한 것들이오.", "눈에 띄는 물건은 거래창에 얼른 담아 두시오. 셈은 한 번에 끝냅시다.", "이번 배편이 마지막이니 놓치기 전에 잘 살펴보시오.", "어디서 났는지는 묻지 않는 게 상도의 예의지요. 물건만 보시오."]},
	"myeongpum": {"color": Color(0.36, 0.14, 0.40), "keeper": "명품전 주인", "npc": "npc_scholar", "bg": "bookstore",
		"lines": ["물건 볼 줄 아는 눈 밝은 손님이 오셨구려.", "마음에 드신 품목은 거래창에 담아 두시오. 한꺼번에 정성껏 싸 드리리다.", "고을이 번성해야 이런 명품도 제 임자를 만나러 들어오지요.", "이름난 장인의 낙관이 찍혀 있으니 가까이서 확인해 보시오."]},
}


static func theme_of(fac: String) -> Dictionary:
	if fac == "luxury":
		return LUXURY_THEME.get(ShopSupply.luxury_kind(GameState.current_node), {})
	if fac == "waegwan":
		return LUXURY_THEME["gwimul"]
	return THEME.get(String(ALIAS.get(fac, fac)), {})


## 그 가게에서 돌아가며 하는 말. 대도시와 촌락·역참은 한마디씩 다르다
static func lines_of(theme: Dictionary, node_type: String) -> Array:
	var out: Array = theme.get("lines", []).duplicate()
	out.append_array(theme.get("city_lines" if node_type == "city" else "village_lines", []))
	return out


## 지금 거점에 있는 가게(별칭 정리 후)
static func shelves_here() -> Array:
	var out := []
	for f in TradeSystem._fac():
		var s := String(ALIAS.get(f, f))
		if String(f) in SELLERS and not (s in out):
			out.append(s)
	return out


## 이 품목이 놓이고 싶어 하는 가게. 한양 상설시장(시전)은 붐비지 않게 전문점이 있는 것은 넘긴다.
static func _wanted(entry: Dictionary) -> Array:
	var w := _wanted_anywhere(entry)
	var id := String(entry["id"])
	if GameState.current_node == ShopSupply.HANYANG and w.size() > 1 and "market" in w:
		if id in WOOD or id in CLOTH or id.begins_with("gift_") or id.begins_with("cap_") or TradeSystem.is_fine(id):
			w.erase("market")
	return w


static func _wanted_anywhere(entry: Dictionary) -> Array:
	var id := String(entry["id"])
	if String(entry.get("facility", "")) in ["luxury", "temple"]:  # 그 가게에만 들인 것
		return [String(entry["facility"])]
	if DataDB.sheet_of(id) == "03_specialties.json:specialties":
		var shops := _specialty_shops(id)
		if TradeSystem.is_fine(id):
			# 상품·진상품은 고급상점이 있는 도시에서는 거기서만, 마을에서는 장터에서
			if "luxury" in DataDB.get_row(GameState.current_node).get("facilities", []):
				return ["luxury"]
			shops.append("luxury")
		return shops
	if DataDB.sheet_of(id) == "04_food_staples.json:foods":
		return ["market", "restaurant"]
	if id in METAL:
		return ["forge"]
	if id.begins_with("gift_") or id.begins_with("cap_"):
		return ["market", "gongbang"]
	if id in WOOD:
		return ["market", "carpenter"]
	if id in CLOTH:
		return ["market", "gongbang"]
	var src := String(entry.get("facility", ""))
	return [String(ALIAS.get(src, src))]


## 지역 산물: 갈래에 맞는 가게 + 장터(마을은 오일장). 상등품 공예는 공방에도.
static func _specialty_shops(id: String) -> Array:
	var r := DataDB.get_row(id)
	var n := String(r.get("name", ""))
	var out := ["market"]
	if id.contains("insam") or id.contains("hongsam") or id == "sp_ganggye_sam":
		out.append("yakbang")
	elif n.contains("한지") or n.contains("먹"):
		out.append_array(["bookstore", "gongbang"])
	elif n.contains("죽물"):
		out.append_array(["carpenter", "gongbang"])
	elif n.contains("유기"):
		out.append_array(["forge", "gongbang"])
	elif ["모시", "안동포", "화문석", "칠기", "오지", "가죽", "말총", "교역품"].any(func(k): return n.contains(k)):
		out.append("gongbang")
	else:
		out.append("restaurant")
	return out


## fac 가게의 진열 목록. fac 가 비면 거점 전체.
static func list_at(fac: String) -> Array:
	if fac == "waegwan":  # 해녀·왜관 포구: 바다 건너온 진귀한 물건만(기본 물건은 장터에)
		TradeSystem.shop_list()  # 시세·물량 갱신
		return TradeSystem.waegwan_list()
	var all := TradeSystem.shop_list()
	if fac == "":
		return all
	var here := shelves_here()
	var me := String(ALIAS.get(fac, fac))
	return all.filter(func(e):
		var want: Array = _wanted(e).filter(func(x): return x in here)
		if want.is_empty():
			want = ["market"] if "market" in here else here.filter(func(x): return x != "ferry")  # 나루터는 배만 판다
		return me in want)
