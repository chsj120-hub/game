class_name ShopSupply
extends RefCounted
## 어느 고을이 무엇을 파는가 (산지 기록이 없는 식재료·재료·약초) + 도시의 고급상점.
## - 생필품: 8도 모두에 있지만 한 도 안에서 마을끼리·도시끼리 나눠 판다.
## - 1·2등급: 8도 중 세 곳에 나눠 두고, 그 도의 마을·도시가 다시 나눠 판다.
## - 3등급: 위 세 도의 도시에서만.
## - 4·5등급: 일반 가게에는 없다. 도시를 키우면 고급상점에 몇 가지만 들어온다.
## - 한양은 1~3등급을 모두 판다. 결과는 늘 같다(난수 없음).

const HANYANG := "ND_02_CITY_HANYANGGYEONGJO"
const PROVINCES := ["P_GYEONGGI", "P_GANGWON", "P_CHUNGCHEONG", "P_JEOLLA", "P_GYEONGSANG", "P_HWANGHAE", "P_PYEONGAN", "P_HAMGYEONG"]
## 어디서나 파는 것(배고픔·길잡이에 바로 필요한 것). item_ 으로 시작하는 소모품도 포함.
const CORE := ["food_rice", "food_rice_mal", "food_barley", "food_barley_mal", "food_geonryang", "food_kongnamul", "mat_jang", "herb_gamcho"]
## 생필품: 여덟 도 모두에 있고, 고을끼리 나눠 판다
const BASIC_KINDS := ["staple", "ration", "grain", "ingredient"]
## 1등급 식재라도 모든 가게에 놓지 않고 도별로 나눠 놓는 것(가게마다 물건이 너무 많아지지 않게)
const NOT_BASIC := ["food_egg", "food_tofu", "food_garlic", "food_kimchi"]
## 새 일상 재료는 3개 도 대신 2개 도에만 놓는다(가게당 물건 수 유지)
const SPARSE := ["food_egg", "food_tofu", "food_garlic", "food_kimchi", "mat_sesame_oil", "mat_perilla_oil", "mat_vinegar", "mat_firewood", "mat_straw_rope"]
const BASIC := ["mat_wood", "mat_pine", "mat_hemp", "mat_cotton", "mat_iron", "mat_charcoal", "mat_salt", "mat_bamboo", "herb_saenggang", "herb_danggwi"]

## 고급상점 이름: 감영은 진상방, 국경·포구는 귀물전, 나머지는 명품전
const BORDER_PORTS := ["ND_14_CITY_UIJUMOK", "ND_10_CITY_DONGRAEHYEON", "ND_15_CITY_DEOKWONDOHOBUWONSANPO",
	"ND_16_CITY_BURYEONGDOHOBUCHEONGJINPO", "ND_01_CITY_GANGHWAYUSUBU", "ND_12_CITY_YEONANDOHOBU"]
const SHORT_NAMES := {"ND_15_CITY_DEOKWONDOHOBUWONSANPO": "원산포", "ND_16_CITY_BURYEONGDOHOBUCHEONGJINPO": "청진포",
	"ND_02_CITY_SUWONHWASEONG": "화성", "ND_02_CITY_GWANGJUYUSUBU": "남한산성",
	"ND_14_CITY_UIJUMOK": "의주 만상", "ND_17_CITY_JEJUMOKJEJUEUPSEONG": "탐라", "ND_07_CITY_JEONJUJEONRAGAMYEONG": "완산"}

## 이 물건이 어울리는 도(Gemini 점검 2026-12-12). 적힌 물건만 그 도들에 놓고, 나머지는 번호 순환.
const AFFINITY := {
	"herb_ssuk": ["P_GYEONGGI", "P_HWANGHAE"],
	"mat_wolf_hide": ["P_GANGWON", "P_PYEONGAN", "P_HAMGYEONG"],
	"mat_mulberry": ["P_JEOLLA", "P_GYEONGGI", "P_CHUNGCHEONG"],
	"mat_dokkaebi_shard": ["P_GANGWON", "P_GYEONGSANG", "P_HAMGYEONG", "P_JEJU"],
	"flv_cauldron_lid_iron": ["P_JEOLLA", "P_GYEONGSANG", "P_CHUNGCHEONG"],
	"gift_bamboo_fan": ["P_JEOLLA", "P_GYEONGSANG", "P_GYEONGGI"],
	"food_shiitake": ["P_CHUNGCHEONG", "P_GANGWON", "P_JEOLLA"],
	"mat_brass": ["P_GYEONGGI", "P_PYEONGAN", "P_GYEONGSANG"],
	"mat_ghost_silk": ["P_JEOLLA", "P_GYEONGSANG", "P_HWANGHAE", "P_GYEONGGI"],
	"gift_arirang_flute": ["P_GANGWON", "P_GYEONGGI"],
	"gift_jongmyo_jade": ["P_GYEONGGI", "P_CHUNGCHEONG"],
	"mat_celadon_clay": ["P_JEOLLA", "P_CHUNGCHEONG", "P_GYEONGGI"],
	"mat_tiger_hide": ["P_GANGWON", "P_HAMGYEONG", "P_PYEONGAN"],
	"food_jeotgal": ["P_GYEONGGI", "P_JEOLLA", "P_GYEONGSANG", "P_HWANGHAE", "P_HAMGYEONG"],
	"mat_oil_paper": ["P_GYEONGGI", "P_JEOLLA", "P_CHUNGCHEONG", "P_GYEONGSANG"],
}

## 도시마다 고급상점에 들어오는 4·5등급 [[물건, 필요한 도시 발전 단계]] — 도시 성격에 맞춰 Gemini 가 짝지음
const RARE_FIXED := {
	"ND_02_CITY_HANYANGGYEONGJO": [["mat_cinnabar", 1], ["mat_dragon_scale", 2], ["mat_gold", 2], ["mat_imugi_scale", 3], ["mat_meteor_iron", 4], ["mat_sarira_crystal", 5]],
	"ND_01_CITY_GANGHWAYUSUBU": [["mat_imugi_scale", 2], ["mat_dragon_scale", 3], ["eq_w4_bullanggi", 4]],
	"ND_02_CITY_SUWONHWASEONG": [["eq_a4_dragon_steel", 2], ["eq_c4_jade_talisman", 3], ["mat_black_iron", 4]],
	"ND_02_CITY_GWANGJUYUSUBU": [["herb_yongnoehyang", 2], ["item_bigyeok", 3], ["eq_c4_jade_talisman", 4]],
	"ND_01_CITY_GAESEONGBU": [["mat_gold", 2], ["mat_cinnabar", 3], ["eq_s4_scale_boots", 4]],
	"ND_04_CITY_WONJUGANGWONGAMYEONG": [["herb_yongnoehyang", 2], ["herb_ungdam", 3], ["mat_sarira_crystal", 4]],
	"ND_04_CITY_GANGREUNGDAEDOHOBU": [["mat_imugi_scale", 2], ["mat_dragon_scale", 3], ["food_bear", 4]],
	"ND_03_CITY_CHUNCHEONBU": [["herb_ungdam", 2], ["herb_yongnoehyang", 3], ["eq_c4_jade_talisman", 4]],
	"ND_03_CITY_CHEOLWONDOHOBU": [["mat_black_iron", 2], ["item_bigyeok", 3], ["eq_a4_dragon_steel", 4]],
	"ND_06_CITY_GONGJUCHUNGCHEONGGAMYEONG": [["herb_yongnoehyang", 2], ["herb_ungdam", 3], ["mat_sarira_crystal", 4]],
	"ND_05_CITY_CHUNGJUMOK": [["mat_black_iron", 2], ["mat_cinnabar", 3], ["eq_a4_dragon_steel", 4]],
	"ND_05_CITY_CHEONGJUMOK": [["herb_ungdam", 2], ["item_bigyeok", 3], ["eq_c4_jade_talisman", 4]],
	"ND_06_CITY_HONGJUMOK": [["mat_imugi_scale", 2], ["food_bear", 3], ["eq_s4_scale_boots", 4]],
	"ND_07_CITY_JEONJUJEONRAGAMYEONG": [["herb_yongnoehyang", 2], ["herb_ungdam", 3], ["mat_sarira_crystal", 4]],
	"ND_08_CITY_NAJUMOK": [["mat_imugi_scale", 2], ["mat_gold", 3], ["food_bear", 4]],
	"ND_08_CITY_SUNCHEONDOHOBU": [["mat_imugi_scale", 2], ["mat_dragon_scale", 3], ["eq_s4_scale_boots", 4]],
	"ND_07_CITY_NAMWONDOHOBU": [["herb_ungdam", 2], ["mat_cinnabar", 3], ["eq_c4_jade_talisman", 4]],
	"ND_08_CITY_GWANGJUMOK": [["herb_yongnoehyang", 2], ["mat_gold", 3], ["eq_a4_dragon_steel", 4]],
	"ND_10_CITY_DAEGUGYEONGSANGGAMYEONG": [["herb_yongnoehyang", 2], ["herb_ungdam", 3], ["mat_sarira_crystal", 4]],
	"ND_09_CITY_GYEONGJUBU": [["mat_sarira_crystal", 2], ["mat_gold", 3], ["eq_c4_jade_talisman", 4]],
	"ND_09_CITY_ANDONGDAEDOHOBU": [["mat_cinnabar", 2], ["herb_yongnoehyang", 3], ["food_bear", 4]],
	"ND_09_CITY_SANGJUMOK": [["mat_black_iron", 2], ["herb_ungdam", 3], ["eq_a4_dragon_steel", 4]],
	"ND_10_CITY_JINJUMOK": [["item_bigyeok", 2], ["mat_black_iron", 3], ["eq_a4_dragon_steel", 4]],
	"ND_10_CITY_DONGRAEHYEON": [["mat_imugi_scale", 2], ["mat_dragon_scale", 3], ["eq_w4_bullanggi", 4]],
	"ND_12_CITY_HAEJUMOK": [["herb_ungdam", 2], ["mat_cinnabar", 3], ["eq_s4_scale_boots", 4]],
	"ND_12_CITY_YEONANDOHOBU": [["mat_imugi_scale", 2], ["food_bear", 3], ["eq_c4_jade_talisman", 4]],
	"ND_11_CITY_HWANGJUMOK": [["mat_black_iron", 2], ["item_bigyeok", 3], ["eq_a4_dragon_steel", 4]],
	"ND_11_CITY_BONGSANGUN": [["herb_ungdam", 2], ["herb_yongnoehyang", 3], ["eq_s4_scale_boots", 4]],
	"ND_13_CITY_PYEONGYANGBU": [["herb_yongnoehyang", 2], ["herb_ungdam", 3], ["mat_sarira_crystal", 4]],
	"ND_14_CITY_UIJUMOK": [["mat_gold", 2], ["mat_meteor_iron", 3], ["eq_w4_bullanggi", 4]],
	"ND_13_CITY_ANJUMOK": [["mat_black_iron", 2], ["item_bigyeok", 3], ["eq_a4_dragon_steel", 4]],
	"ND_14_CITY_YEONGBYEONDAEDOHOBU": [["herb_ungdam", 2], ["herb_yongnoehyang", 3], ["eq_c4_jade_talisman", 4]],
	"ND_15_CITY_HAMHEUNGBU": [["mat_meteor_iron", 2], ["mat_black_iron", 3], ["eq_a4_dragon_steel", 4]],
	"ND_15_CITY_DEOKWONDOHOBUWONSANPO": [["mat_imugi_scale", 2], ["mat_dragon_scale", 3], ["mat_gold", 4]],
	"ND_16_CITY_BURYEONGDOHOBUCHEONGJINPO": [["mat_meteor_iron", 2], ["mat_imugi_scale", 3], ["item_bigyeok", 4]],
	"ND_15_CITY_BUKCHEONGDOHOBU": [["food_bear", 2], ["mat_black_iron", 3], ["eq_s4_scale_boots", 4]],
	"ND_16_CITY_GYEONGSEONGDOHOBU": [["mat_black_iron", 2], ["mat_meteor_iron", 3], ["eq_c4_jade_talisman", 4]],
	"ND_16_CITY_GILJUMOK": [["herb_ungdam", 2], ["food_bear", 3], ["eq_a4_dragon_steel", 4]],
	"ND_17_CITY_JEJUMOKJEJUEUPSEONG": [["mat_imugi_scale", 2], ["mat_dragon_scale", 3], ["mat_sarira_crystal", 4]]
}
## 한양 육의전에는 대장간 제작 4·5등급 장비도 올라온다(제작 말고 사는 길)
const HANYANG_GEAR := [["eq_w4_cheolbong_janggun", 4], ["eq_w4_baekryong_chang", 4], ["eq_w4_hongryeon_gung", 4], ["eq_w5_cheonji_singeom", 5], ["eq_w5_daedong_hoeryong_pyeongon", 5],
	["mat_samhan_cheongdong_ingot", 4], ["mat_baekdu_cheongi_iron", 5]]

static var _cache: Dictionary = {}


static func luxury_kind(node_id: String) -> String:
	if node_id == HANYANG:
		return "yugui"
	if node_id in BORDER_PORTS:
		return "gwimul"
	if String(Balance.province_of_node(node_id).get("capital", "")) == node_id:
		return "jinsang"
	return "myeongpum"


static func luxury_name(node_id: String) -> String:
	var kind := luxury_kind(node_id)
	if kind == "yugui":
		return "운종가 육의전"
	var n := String(SHORT_NAMES.get(node_id, ""))
	if n == "":
		n = DataDB.display_name(node_id).split(" ")[0]
		for tail in ["대도호부", "도호부", "유수부", "목", "부", "군", "현"]:
			if n.length() > tail.length() + 1 and n.ends_with(tail):
				n = n.left(n.length() - tail.length())
				break
	return "%s %s" % [n, {"gwimul": "귀물전", "jinsang": "진상방", "myeongpum": "명품전"}[kind]]


static func _pool() -> Array:
	if not _cache.has("pool"):
		var out := []
		for src in [["04_food_staples.json", "foods"], ["05_materials.json", "materials"], ["10_herbs.json", "herbs"]]:
			for r in DataDB.table(src[0], src[1]):
				if (r.get("regions", []) as Array).is_empty():
					out.append(r)
		out.sort_custom(func(a, b): return String(a["id"]) < String(b["id"]))
		_cache["pool"] = out
	return _cache["pool"]


static func _is_basic(r: Dictionary) -> bool:
	var id := String(r["id"])
	return id in BASIC or (id.begins_with("food_") and int(r.get("tier", 1)) == 1 and String(r.get("kind", "")) in BASIC_KINDS and not (id in NOT_BASIC))


## 그 도에 놓인 물건 id 목록(순서 고정)
static func _province_items(p: int) -> Array:
	var key := "prov%d" % p
	if not _cache.has(key):
		var out := []
		var i := 0
		for r in _pool():
			var t := int(r.get("tier", 1))
			if t >= 4:
				continue
			if _is_basic(r):
				out.append([String(r["id"]), t])
				continue
			if AFFINITY.has(String(r["id"])):
				if PROVINCES[p] in AFFINITY[String(r["id"])]:
					out.append([String(r["id"]), t])
				i += 1
				continue
			if p in ([i % 8, (i + 4) % 8] if String(r["id"]) in SPARSE else [i % 8, (i + 3) % 8, (i + 5) % 8]):
				out.append([String(r["id"]), t])
			i += 1
		_cache[key] = out
	return _cache[key]


static func _peers(province_id: String, city: bool) -> Array:
	var key := "peers%s%s" % [province_id, city]
	if not _cache.has(key):
		var out := []
		for n in DataDB.nodes():
			var nid := String(n["id"])
			var facs: Array = n.get("facilities", [])
			if nid == HANYANG or not ("market" in facs or "market5" in facs):
				continue
			if (String(n.get("type", "")) == "city") == city and String(Balance.province_of_node(nid).get("id", "")) == province_id:
				out.append(nid)
		out.sort()
		_cache[key] = out
	return _cache[key]


## 이 고을 장터·약방이 파는 '산지 없는 물건' {id: true}
static func stock_of(node_id: String) -> Dictionary:
	var key := "node" + node_id
	if _cache.has(key):
		return _cache[key]
	var out := {}
	var big := node_id == HANYANG or String(DataDB.get_row(node_id).get("type", "")) == "city"
	for id in CORE:
		out[id] = true
	for r in _pool():
		if String(r["id"]).begins_with("item_") and int(r.get("tier", 1)) <= 2:
			# 마을 5일장은 1등급 소모품을 절반만(나머지는 도시 장터·객주에서)
			var par := absi(hash(node_id + String(r["id"]))) % 2 == 0
			if node_id == HANYANG or (int(r.get("tier", 1)) == 1 and (big or par)) or (big and par):
				out[String(r["id"])] = true
	if node_id == HANYANG:
		for r in _pool():
			if int(r.get("tier", 1)) <= 3:
				out[String(r["id"])] = true
	else:
		var raw_pid := String(Balance.province_of_node(node_id).get("id", ""))
		var pid := "P_JEOLLA" if raw_pid == "P_JEJU" else raw_pid  # 제주는 전라도 물길을 따른다
		var p := PROVINCES.find(pid)
		if raw_pid == "P_JEJU":
			for aid in AFFINITY:
				if "P_JEJU" in AFFINITY[aid] and (big or int(DataDB.get_row(aid).get("tier", 1)) <= 2):
					out[aid] = true
		var city := String(DataDB.get_row(node_id).get("type", "")) == "city"
		var peers := _peers(String(Balance.province_of_node(node_id).get("id", "")), city)
		var k := maxi(0, peers.find(node_id))
		var low := 0
		var high := 0
		for pair in _province_items(maxi(0, p)):
			if int(pair[1]) <= 2:
				var groups := clampi(peers.size(), 1, 2 if city else 3)
				if low % groups == k % groups:
					out[pair[0]] = true
				low += 1
			elif city:
				var groups3 := clampi(peers.size(), 1, 3)
				if high % groups3 == k % groups3:
					out[pair[0]] = true
				high += 1
	_cache[key] = out
	return out


## 같은 지역(권역)의 마을(5일장) 몇 곳이 지역 산물을 나눠 판다. 도시 장터는 전부 판다.
## 마을 둘마다 한 그룹(최대 3그룹), 물건은 id 해시로 한 그룹에 배정 — 어느 물건이든 지역 안 어딘가에는 늘 있다.
static func town_carries(node_id: String, region: String, item_id: String) -> bool:
	if node_id == "ND_17_TOWN_SEOGWIPO":  # 김만덕의 출발지 5일장은 제주 산물을 두루 판다
		return true
	var key := "towns" + region
	if not _cache.has(key):
		var out := []
		for n in DataDB.nodes():
			var facs: Array = n.get("facilities", [])
			if "market5" in facs and not ("market" in facs) and String(n.get("region", DataDB.region_of_node(String(n["id"])))) == region:
				out.append(String(n["id"]))
		out.sort()
		_cache[key] = out
	var towns: Array = _cache[key]
	var groups := clampi(towns.size() / 2, 1, 3)
	if groups <= 1:
		return true
	var k := maxi(0, towns.find(node_id))
	return absi(hash(item_id)) % groups == k % groups


static func sells(id: String) -> bool:
	return stock_of(GameState.current_node).has(id)


## 고급상점에만 가끔 들어오는 4·5등급: 퀘스트·유산 유물은 빼고, 재료·약초·고기·단조 장비.
static func rare_pool() -> Array:
	if not _cache.has("rare"):
		var out := []
		for r in _pool():
			if int(r.get("tier", 1)) >= 4:
				out.append(String(r["id"]))
		for pair in HANYANG_GEAR:  # 산지 있는 희귀 재료도 육의전에서는 한정으로
			if not out.has(String(pair[0])):
				out.append(String(pair[0]))
		var relics := {}
		for h in DataDB.heritage_list():
			relics[String(h.get("reward", ""))] = true
		for e in DataDB.table("02_equipment.json", "items"):
			if int(e.get("tier", 1)) >= 4 and String(e.get("acquire", {}).get("type", "")) == "forge" and not relics.has(String(e["id"])) and not out.has(String(e["id"])):
				out.append(String(e["id"]))
		out.sort()
		_cache["rare"] = out
	return _cache["rare"]


## 이 도시 고급상점의 귀한 물건 [[id, 필요한 도시 발전 단계]]
static func rare_stock(node_id: String) -> Array:
	if RARE_FIXED.has(node_id):
		var fixed: Array = RARE_FIXED[node_id].duplicate(true)
		if node_id == HANYANG:
			fixed.append_array(HANYANG_GEAR.duplicate(true))
		return fixed
	var pool := rare_pool()
	if pool.is_empty():
		return []
	var cities := []
	for n in DataDB.nodes():
		if String(n.get("type", "")) == "city":
			cities.append(String(n["id"]))
	cities.sort()
	var k := maxi(0, cities.find(node_id))
	var need := [2, 3, 4]
	if node_id == HANYANG:
		need = [1, 2, 2, 3, 4, 5]
	var out := []
	for s in need.size():
		out.append([pool[(k * 3 + s) % pool.size()], need[s]])
	return out
