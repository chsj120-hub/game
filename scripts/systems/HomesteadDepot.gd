class_name HomesteadDepot
extends RefCounted
## 회차를 넘는 거점 계승(12-22 확정)
##  - 거점 단계·도시 발전도는 주인공별로 남는다(meta.homes). 새 회차 1장 끝 거점이 열릴 때 되살린다(OutpostSystem.open_home).
##  - 이전 회차 보관함·가방의 '장비'와 가보는 meta.depot(택배 창고)에 남고, 내용물(재료·음식 등)은 초기화된다.
##    새 회차의 거점에서 엽전과 날짜를 내고 택배로 받아온다.
##  - 다른 주인공의 시작 마을에는 그가 키운 거점의 흔적이 남아, 내 거점이 열린 뒤 찾으면 물자를 얻을 수 있다.

const EQUIP_SHEET := "02_equipment.json:items"
const SLOTS := ["weapon", "armor", "shoes", "accessory"]
const MAX_KINDS := 40      ## 택배 창고에 남는 장비 종류 수
const MAX_QTY := 3         ## 한 종류당 남기는 수
const MAX_PENDING := 3     ## 동시에 오는 택배 수
const FEE_BASE := 100
const FEE_PER_TIER := 150  ## 택배비 = 100 + 150×등급
const DAYS_BASE := 2       ## 걸리는 날 = 2 + 등급


static func _is_gear(id: String) -> bool:
	return DataDB.sheet_of(id) == EQUIP_SHEET and String(DataDB.get_row(id).get("slot", "")) in SLOTS


static func _tier(id: String) -> int:
	return clampi(int(DataDB.get_row(id).get("tier", 1)), 1, 5)


## 은퇴할 때 보관함·가방의 장비를 택배 창고에 합친다. skip = 가보로 지정해 따로 가져가는 원본
static func store_from_run(meta: Dictionary, skip: String = "") -> void:
	var gs := GameState
	var have := {}
	for src in [gs.stash, gs.inventory]:
		for k in src.keys():
			have[String(k)] = int(have.get(String(k), 0)) + int(src[k])
	var depot: Dictionary = meta.get("depot", {}) if typeof(meta.get("depot", {})) == TYPE_DICTIONARY else {}
	for id in have.keys():
		if String(id) == skip or int(have[id]) <= 0 or not _is_gear(String(id)):
			continue
		var sid := DataDB.base_id(String(id))  # 개체 번호(#N)는 회차마다 새로 붙으므로 원본 id 로 맡긴다
		var rec: Dictionary = depot.get(sid, {})
		var e := {"qty": mini(MAX_QTY, int(rec.get("qty", 0)) + int(have[id]))}
		if sid.begins_with("legacy_"):
			e["row"] = NewGamePlusSystem.sanitize_heirloom(gs.legacy_items.get(sid, {}))
			if (e["row"] as Dictionary).is_empty():
				continue
		depot[sid] = e
	if depot.size() > MAX_KINDS:  # 등급 높은 것부터 남긴다
		var ids: Array = depot.keys()
		ids.sort_custom(func(a, b): return _tier_of_entry(depot, String(a)) > _tier_of_entry(depot, String(b)))
		for i in range(MAX_KINDS, ids.size()):
			depot.erase(ids[i])
	meta["depot"] = depot


static func _tier_of_entry(depot: Dictionary, id: String) -> int:
	var row: Dictionary = depot[id].get("row", {}) if typeof(depot[id]) == TYPE_DICTIONARY else {}
	return int(row.get("tier", 1)) if not row.is_empty() else _tier(id)


## 은퇴 때 거점 상태(단계·발전도)를 주인공별로 남긴다(더 높은 쪽 유지)
static func record_home(meta: Dictionary) -> void:
	var gs := GameState
	if not OutpostSystem.has_home():
		return
	var homes: Dictionary = meta.get("homes", {}) if typeof(meta.get("homes", {})) == TYPE_DICTIONARY else {}
	var old: Dictionary = homes.get(gs.class_id, {})
	homes[gs.class_id] = {
		"lv": maxi(int(old.get("lv", 0)), gs.outpost_lv),
		"dev": maxi(int(old.get("dev", 0)), int(gs.town_dev.get(gs.home_node, 0))),
	}
	meta["homes"] = homes


static func home_record(cls: String) -> Dictionary:
	var h = NewGamePlusSystem.load_meta().get("homes", {})
	return h.get(cls, {}) if typeof(h) == TYPE_DICTIONARY and typeof(h.get(cls, {})) == TYPE_DICTIONARY else {}


# ---------------------------------------------------------------- 택배
static func depot() -> Dictionary:
	var d = NewGamePlusSystem.load_meta().get("depot", {})
	return d if typeof(d) == TYPE_DICTIONARY else {}


static func available() -> bool:
	return GameState.ng_cycle >= 2 and (not depot().is_empty() or not parcels().is_empty())


## 창고에 있는 물건의 등급. 가보는 아직 받기 전이라 창고 기록(row)에서 읽는다
static func _depot_tier(id: String) -> int:
	var dp := depot()
	return clampi(_tier_of_entry(dp, id), 1, 5) if dp.has(id) else _tier(id)


static func name_of(id: String) -> String:
	var rec = depot().get(id, {})
	var row = rec.get("row", {}) if typeof(rec) == TYPE_DICTIONARY else {}
	return String(row["name"]) if typeof(row) == TYPE_DICTIONARY and row.has("name") else DataDB.display_name(id)


static func fee_of(id: String) -> int:
	return FEE_BASE + FEE_PER_TIER * _depot_tier(id)


static func days_of(id: String) -> int:
	return DAYS_BASE + _depot_tier(id)


static func parcels() -> Array:
	var p = GameState.flags.get("parcels", [])
	return p if typeof(p) == TYPE_ARRAY else []


static func arrived() -> Array:
	return parcels().filter(func(p): return int(p.get("due", 0)) <= GameState.day())


static func order(id: String) -> String:
	var gs := GameState
	if not OutpostSystem.at_home():
		return "거점 건물에서만 주문할 수 있습니다"
	var meta := NewGamePlusSystem.load_meta()
	var dp: Dictionary = meta.get("depot", {}) if typeof(meta.get("depot", {})) == TYPE_DICTIONARY else {}
	if not dp.has(id):
		return "택배 창고에 없는 물건입니다"
	if parcels().size() >= MAX_PENDING:
		return "한 번에 %d건까지만 받을 수 있습니다 — 도착한 택배부터 찾으세요" % MAX_PENDING
	var fee := fee_of(id)  # 창고에서 빠지기 전에 정해 둔다
	var days := days_of(id)
	if not gs.spend_money(fee):
		return "택배비가 모자랍니다 (%d냥)" % fee
	var rec: Dictionary = dp[id]
	var base := DataDB.base_id(id)
	if id.begins_with("legacy_") and typeof(rec.get("row", null)) == TYPE_DICTIONARY:
		var clean := NewGamePlusSystem.sanitize_heirloom(rec["row"])
		if not clean.is_empty() and not gs.legacy_items.has(base):  # 이미 지닌 같은 가보의 성능은 바꾸지 않는다
			gs.legacy_items[base] = clean
	if int(rec.get("qty", 1)) <= 1:
		dp.erase(id)
	else:
		rec["qty"] = int(rec["qty"]) - 1
	meta["depot"] = dp
	NewGamePlusSystem.save_meta(meta)
	var list := parcels()
	list.append({"id": base, "due": gs.day() + days})
	gs.flags["parcels"] = list
	gs.note("택배를 부쳤습니다: %s (%d일 뒤 도착 · %d냥)" % [DataDB.display_name(base), days, fee])
	return ""


## 도착한 택배를 가방으로 받는다
static func collect() -> int:
	var gs := GameState
	var keep := []
	var got := 0
	for p in parcels():
		if int(p.get("due", 0)) <= gs.day():
			gs.add_item(DataDB.base_id(String(p["id"])), 1)
			gs.note("택배가 도착했습니다: %s" % DataDB.display_name(String(p["id"])))
			got += 1
		else:
			keep.append(p)
	gs.flags["parcels"] = keep
	return got


# ---------------------------------------------------------------- 다른 주인공의 거점 흔적
## 지금 고을이 다른 주인공의 시작 마을이고 그가 거점을 키운 기록이 있으면 그 주인공 클래스, 아니면 ""
static func trace_class() -> String:
	if not OutpostSystem.has_home() or GameState.current_node == GameState.home_node:
		return ""
	for cls in OutpostSystem.START_HOMES.keys():
		if String(cls) != GameState.class_id and String(OutpostSystem.START_HOMES[cls]) == GameState.current_node and not home_record(String(cls)).is_empty():
			return String(cls)
	return ""


static func trace_text(cls: String) -> String:
	var rec := home_record(cls)
	var names: Array = OutpostSystem.STAGE_NAMES.get(cls, [])
	var st := OutpostSystem.stage_of_lv(int(rec.get("lv", 1)))
	var nm := String(names[st - 1]) if names.size() >= st else "거점"
	return "앞서 이 마을에 터를 닦은 이의 거점 '%s'(파견소 Lv.%d · 발전도 %d)가 그대로 남아 있다. 마당은 정갈하고 곳간에는 쓸 만한 물자가 얹혀 있다." % [nm, int(rec.get("lv", 1)), int(rec.get("dev", 0))]


static func trace_used_today() -> bool:
	return int(GameState.daily_limits.get("home_trace", -1)) == GameState.day()


## 하루 한 번 선대의 곳간에서 물자를 얻는다(남은 단계가 클수록 많이)
static func trace_visit() -> String:
	var gs := GameState
	var cls := trace_class()
	if cls == "":
		return "이곳에는 남은 흔적이 없습니다"
	if trace_used_today():
		return "오늘은 이미 곳간을 살펴보았습니다"
	var st := OutpostSystem.stage_of_lv(int(home_record(cls).get("lv", 1)))
	gs.add_item("food_barley", 2 * st)
	gs.add_item("herb_gamcho", st)
	gs.daily_limits["home_trace"] = gs.day()
	gs.note(trace_text(cls))
	gs.note("선대의 곳간에서 보리 %d·감초 %d을(를) 얻었습니다." % [2 * st, st])
	return ""
