class_name ShopShelf
extends RefCounted
## 시설별 진열. TradeSystem.shop_list()(거점 전체 목록)를 연 시설에 맞게 나눠 보여준다.
## 파는 품목 자체는 바꾸지 않는다. 맞는 시설이 없는 품목은 장터에, 장터도 없으면 모든 가게에 놓는다.

const SELLERS := ["market", "market5", "forge", "forge_basic", "gongbang", "carpenter", "bookstore",
	"yakbang", "hyeminseo", "yakryeongsi", "restaurant", "yeokcham", "temple", "luxury"]
const ALIAS := {"market5": "market", "forge_basic": "forge", "hyeminseo": "yakbang", "yakryeongsi": "yakbang"}
const METAL := ["mat_iron", "mat_steel", "mat_copper", "mat_tin", "mat_bronze", "mat_brass", "mat_charcoal",
	"mat_saltpeter", "mat_sulfur", "mat_gunpowder", "mat_dokkaebi_shard", "mat_yokai_charcoal"]
const WOOD := ["mat_wood", "mat_pine", "mat_oak", "mat_birch", "mat_ginkgo", "mat_bamboo"]
const CLOTH := ["mat_cotton", "mat_hemp", "mat_silk_thread", "mat_ghost_silk", "mat_cowhide", "mat_rabbit_hide",
	"mat_wolf_hide", "mat_boar_hide", "mat_deer_hide"]


## 가게마다의 분위기: 대표 색, 주인, 배경 그림, 인사말(임시 글 — 정식 대사는 추후 교체)
const THEME := {
	"market": {"color": Color(0.80, 0.42, 0.08), "keeper": "장터 상인", "npc": "npc_merchant", "bg": "market",
		"lines": ["어서 오시오! 없는 것 빼고 다 있소.", "먼 길 가시려면 곡식부터 챙기시구려.", "이 고장 산물은 멀리 가져갈수록 값이 뛴다오."]},
	"restaurant": {"color": Color(0.72, 0.30, 0.20), "keeper": "식당 주인", "npc": "npc_innkeeper", "bg": "inn",
		"lines": ["시장하시지요? 방금 솥을 열었수.", "든든히 먹어야 고개를 넘지요."]},
	"forge": {"color": Color(0.35, 0.33, 0.36), "keeper": "대장장이", "npc": "npc_elder", "bg": "forge",
		"lines": ["쇠는 식기 전에 두드려야 하는 법이지.", "그 날붙이로는 늑대도 못 잡겠구먼.", "좋은 쇠를 가져오면 더 잘 벼려 주지."]},
	"yakbang": {"color": Color(0.18, 0.45, 0.28), "keeper": "의녀", "npc": "npc_uinyeo", "bg": "yakbang",
		"lines": ["안색이 좋지 않으십니다. 탕약 한 첩 어떠세요?", "산길에 해독제 하나쯤은 지니셔야 합니다."]},
	"gongbang": {"color": Color(0.40, 0.24, 0.52), "keeper": "공방 장인", "npc": "npc_elder", "bg": "forge",
		"lines": ["손이 많이 간 물건이니 천천히 보시오.", "이만한 솜씨는 한양에서도 드물 게요."]},
	"carpenter": {"color": Color(0.48, 0.32, 0.12), "keeper": "목수", "npc": "npc_elder", "bg": "forge",
		"lines": ["나무는 말린 세월만큼 단단해지지.", "수레 살 하나도 허투루 깎지 않소."]},
	"bookstore": {"color": Color(0.14, 0.25, 0.48), "keeper": "책방 선비", "npc": "npc_scholar", "bg": "bookstore",
		"lines": ["찾으시는 서책이 있으신가요?", "비전서 한 권이면 솜씨가 달라지지요."]},
	"yeokcham": {"color": Color(0.46, 0.20, 0.12), "keeper": "역졸", "npc": "npc_soldier", "bg": "yeokcham",
		"lines": ["튼튼한 놈들로만 골라 두었소.", "먼 길에는 발보다 말굽이지."]},
	"temple": {"color": Color(0.44, 0.36, 0.14), "keeper": "스님", "npc": "npc_monk", "bg": "temple",
		"lines": ["나무아미타불. 쉬어 가시지요.", "필요한 것만 가져가시면 됩니다."]},
}


## 고급상점은 종류마다 색·주인·인사말이 다르다
const LUXURY_THEME := {
	"yugui": {"color": Color(0.62, 0.12, 0.10), "keeper": "육의전 도행수", "npc": "npc_merchant", "bg": "market",
		"lines": ["팔도에서 제일가는 것만 들입니다.", "나라에 대는 물건이라 값은 깎지 않소."]},
	"jinsang": {"color": Color(0.55, 0.38, 0.05), "keeper": "진상방 아전", "npc": "npc_official", "bg": "gwana",
		"lines": ["감영에서 진상하고 남은 것이오.", "고을이 번성하면 더 귀한 것이 들어오지요."]},
	"gwimul": {"color": Color(0.08, 0.36, 0.42), "keeper": "귀물전 객상", "npc": "npc_traveler", "bg": "ferry",
		"lines": ["바다 건너, 국경 너머에서 온 것이라오.", "이번 배에 실려 온 건 이게 전부요."]},
	"myeongpum": {"color": Color(0.36, 0.14, 0.40), "keeper": "명품전 주인", "npc": "npc_scholar", "bg": "bookstore",
		"lines": ["안목 있는 손님만 모십니다.", "고을 살림이 펴면 좋은 물건도 따라옵니다."]},
}


static func theme_of(fac: String) -> Dictionary:
	if fac == "luxury":
		return LUXURY_THEME.get(ShopSupply.luxury_kind(GameState.current_node), {})
	return THEME.get(String(ALIAS.get(fac, fac)), {})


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
