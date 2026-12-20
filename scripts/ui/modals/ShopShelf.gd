class_name ShopShelf
extends RefCounted
## 시설별 진열. TradeSystem.shop_list()(거점 전체 목록)를 연 시설에 맞게 나눠 보여준다.
## 파는 품목 자체는 바꾸지 않는다. 맞는 시설이 없는 품목은 장터에, 장터도 없으면 모든 가게에 놓는다.

const SELLERS := ["market", "market5", "forge", "forge_basic", "gongbang", "carpenter", "bookstore",
	"yakbang", "hyeminseo", "yakryeongsi", "restaurant", "yeokcham", "temple", "luxury", "waegwan", "jumak"]
const ALIAS := {"market5": "market", "forge_basic": "forge", "hyeminseo": "yakbang", "yakryeongsi": "yakbang"}
const METAL := ["mat_iron", "mat_steel", "mat_copper", "mat_tin", "mat_bronze", "mat_brass", "mat_charcoal",
	"mat_saltpeter", "mat_sulfur", "mat_gunpowder", "mat_dokkaebi_shard", "mat_yokai_charcoal"]
const WOOD := ["mat_wood", "mat_pine", "mat_oak", "mat_birch", "mat_ginkgo", "mat_bamboo"]
const CLOTH := ["mat_cotton", "mat_hemp", "mat_silk_thread", "mat_ghost_silk", "mat_cowhide", "mat_rabbit_hide",
	"mat_wolf_hide", "mat_boar_hide", "mat_deer_hide"]


## 가게마다의 분위기: 대표 색, 주인, 배경 그림, 인사말(가게를 열 때마다 돌아가며 한 줄)
const THEME := {
	"market": {"color": Color(0.80, 0.42, 0.08), "keeper": "장터 상인", "npc": "npc_merchant", "bg": "market",
		"lines": ["어서 오시오! 없는 것 빼곤 다 있소.", "길 떠날 거면 곡식부터 챙기시구려.", "이 고장 물건, 멀리 가져갈수록 값이 뛴다오.", "덤은 못 드려도 저울은 속이지 않소."], "city_lines": ["도성 물건은 발이 빨라, 망설이면 임자가 바뀌오."], "village_lines": ["장날이 아니라 가짓수는 적어도 다 쓸 만하오."]},
	"restaurant": {"color": Color(0.72, 0.30, 0.20), "keeper": "식당 주인", "npc": "npc_innkeeper", "bg": "inn",
		"lines": ["시장하시지요? 방금 솥뚜껑 열었수.", "배가 든든해야 고개도 넘는 법이라오.", "남으면 버리느니 넉넉히 담아 드리리다."], "city_lines": ["이 거리에서 우리 국물 모르면 도성 사람 아니오."], "village_lines": ["반찬은 뒷밭에서 갓 뜯은 것이라오."]},
	"jumak": {"color": Color(0.55, 0.33, 0.18), "keeper": "주모", "npc": "npc_innkeeper", "bg": "inn",
		"lines": ["국밥 끓이는 법이라면 이 책이 쉽소.", "한 번 읽어 두면 어디서든 솥을 걸 수 있다오.", "글을 몰라도 그림이 많아 따라 하기 좋수."], "city_lines": ["도성 손님 입맛에 맞춘 책이라오."], "village_lines": ["시골 주막 솜씨를 적은 것이우."]},
	"forge": {"color": Color(0.35, 0.33, 0.36), "keeper": "대장장이", "npc": "npc_elder", "bg": "forge",
		"lines": ["쇠는 달았을 때 두드려야지.", "그 날로는 늑대 가죽도 못 뚫겠구먼.", "좋은 쇠를 가져오면 제대로 벼려 주마.", "불 앞에서는 말 걸지 마시오, 데이오."], "city_lines": ["군기시에 대던 솜씨요, 값은 좀 나가오."], "village_lines": ["호미나 벼리던 화덕이지만 칼날도 곧잘 세우지."]},
	"yakbang": {"color": Color(0.18, 0.45, 0.28), "keeper": "의녀", "npc": "npc_uinyeo", "bg": "yakbang",
		"lines": ["낯빛이 어둡습니다. 맥을 좀 짚어 볼까요?", "산길에 오르시려면 해독제는 꼭 지니세요.", "약은 때를 놓치지 않는 것이 제일입니다."], "city_lines": ["귀한 약재도 들어왔으니 살펴보고 가세요."], "village_lines": ["산에서 캔 것을 그늘에 말려 둔 것뿐이에요."]},
	"gongbang": {"color": Color(0.40, 0.24, 0.52), "keeper": "공방 장인", "npc": "npc_elder", "bg": "forge",
		"lines": ["손이 많이 간 것들이니 찬찬히 보시오.", "급히 만든 건 하나도 없소.", "한 번 사면 손주 대까지 쓸 게요."], "city_lines": ["대갓집에서 맞춰 가던 솜씨라오."], "village_lines": ["농한기에 틈틈이 엮은 것이라 투박하오."]},
	"carpenter": {"color": Color(0.48, 0.32, 0.12), "keeper": "목수", "npc": "npc_elder", "bg": "forge",
		"lines": ["나무는 말린 세월만큼 여무는 법이야.", "수레 살 하나도 허투루 안 깎네.", "결을 거스르면 아무리 굵어도 부러지지."], "city_lines": ["큰 집 들보 올리던 손이니 믿고 맡기게."], "village_lines": ["뒷산 나무를 겨울에 베어 말린 것이라네."]},
	"bookstore": {"color": Color(0.14, 0.25, 0.48), "keeper": "책방 선비", "npc": "npc_scholar", "bg": "bookstore",
		"lines": ["찾는 책이 있으시오?", "비전서 한 권이면 손끝이 달라지지요.", "길눈도 글눈에서 나는 법이외다."], "city_lines": ["연행길에서 들여온 책도 몇 권 있소."], "village_lines": ["서가는 작아도 필사는 정성껏 했소."]},
	"yeokcham": {"color": Color(0.46, 0.20, 0.12), "keeper": "역졸", "npc": "npc_soldier", "bg": "yeokcham",
		"lines": ["다리 튼튼한 놈들로만 매어 두었소.", "먼 길엔 제 발보다 말굽이 낫지.", "해 떨어지기 전에 떠나는 게 좋을 게요."], "city_lines": ["파발이 잦은 큰 역이라 말이 넉넉하오."], "village_lines": ["외진 역이라 말이 몇 필 없소, 살살 다뤄 주시오."]},
	"temple": {"color": Color(0.44, 0.36, 0.14), "keeper": "스님", "npc": "npc_monk", "bg": "temple",
		"lines": ["나무아미타불. 먼 길에 고단하시지요.", "쓸 만큼만 가져가시면 됩니다.", "차 한 잔 들고 숨 좀 돌리시지요.", "향 내음 맡으며 잠시 쉬어 가시지요.", "경내 샘물이 달답니다."]},
}


## 고급상점은 종류마다 색·주인·인사말이 다르다
const LUXURY_THEME := {
	"yugui": {"color": Color(0.62, 0.12, 0.10), "keeper": "육의전 도행수", "npc": "npc_merchant", "bg": "market",
		"lines": ["팔도에서 으뜸가는 것만 들입니다.", "나라에 대는 물건이라 에누리는 없소.", "눈으로 보시는 건 값을 받지 않소이다.", "대를 이어 거래하는 손님이 많소."]},
	"jinsang": {"color": Color(0.55, 0.38, 0.05), "keeper": "진상방 아전", "npc": "npc_official", "bg": "gwana",
		"lines": ["진상하고 남은 것이라 흔치 않소.", "고을이 살아나면 더 귀한 게 들어오지요.", "장부에 적고 내어 드리는 것이오.", "올해 진상품은 빛깔부터 다르오."]},
	"gwimul": {"color": Color(0.08, 0.36, 0.42), "keeper": "귀물전 객상", "npc": "npc_traveler", "bg": "ferry",
		"lines": ["바다 건너, 국경 너머에서 온 것들이라오.", "이번 배가 마지막이니 눈여겨보시오.", "어디서 났는지는 묻지 않는 게 예의지요.", "흥정은 천천히, 물건은 빨리 잡으시오."]},
	"myeongpum": {"color": Color(0.36, 0.14, 0.40), "keeper": "명품전 주인", "npc": "npc_scholar", "bg": "bookstore",
		"lines": ["눈 밝은 손님이 오셨구려.", "고을 살림이 펴야 좋은 물건도 따라오지요.", "아무에게나 꺼내 보이지 않는 것이오.", "이름난 장인의 낙관을 확인해 보시지요."]},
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
			want = ["market"] if "market" in here else here
		return me in want)
