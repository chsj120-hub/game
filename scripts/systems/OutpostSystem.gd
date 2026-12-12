class_name OutpostSystem
extends RefCounted
## 거점 도시 파견소 — 막사에 쉬는 동료를 일정 기간 맡겨 수당(경험치·물자·엽전)을 받는 보충 시설.
## 거점(객주가 있는 도시 1곳)에 파견소를 짓고 키울수록 정원·효과·파견 종류가 늘고, 한 번 보내면 7일/30일 묶인다.
## 거점 밖에서는 편지(전령)로 시킬 수 있지만 요금이 더 든다. 수치는 임시값(밸런스 일괄 조정 대기).

const MAX_LV := 5
const LEVEL_COST := [0, 300, 800, 2000, 5000, 12000]  ## 목표 레벨별 건설·확장비
const SLOTS := [0, 1, 1, 2, 2, 3]                        ## 레벨별 동시 파견 정원
const XP_MULT := [0.0, 1.0, 1.15, 1.3, 1.5, 1.75]        ## 레벨별 경험치·보상 배율
const LEVEL_DEV := [0, 0, 1, 2, 3, 4]                    ## 목표 레벨에 필요한 거점 도시 발전도 (마을이 커야 파견소도 커진다)
const CITY_JOB_VALUE := 1.3                              ## 전용 의뢰 물자: 낸 수당의 1.3배 값어치
const HOME_COST := 200                                   ## 거점 삼기
const HOME_MOVE_COST := 400                              ## 거점 이전(파견소는 1단계 낮아짐)
const PERIODS := {7: {"name": "일주일", "mult": 1.0, "fee_mult": 1.0, "bond": 2}, 30: {"name": "한 달", "mult": 1.25, "fee_mult": 0.9, "bond": 6}}

## 클래스별 시작 거점 (파견소는 짓기 전). 상인=서귀포 · 도사=경주 · 어사=수원화성
const START_HOMES := {"cls_merchant": "ND_17_TOWN_SEOGWIPO", "cls_dosa": "ND_09_CITY_GYEONGJUBU", "cls_eosa": "ND_02_CITY_SUWONHWASEONG"}
const AID_PER_DAY := 0.01    ## 발전 지원: 하루당 다음 단계 요건(엽전·도 명성)의 1%를 채움 (7일 7% · 30일 37.5%)
const AID_FEE_RATE := 0.004   ## 발전 지원 수당: 하루당 다음 단계 엽전 비용의 0.4% (30일 약 11%) — 큰 도시일수록 수당도 커서 후반에 공짜가 되지 않게
const AID_CAP := 0.5         ## 한 단계에 지원으로 채울 수 있는 상한(절반) — 나머지는 직접 내야 함

## 파견 종류. min_lv 이상 파견소에서 열림. fee = 하루 수당(주인공이 낸다), 보상은 복귀 때 한꺼번에.
const TYPES := {
	"seodang": {"name": "서당 훈도", "min_lv": 1, "fee": 8, "xp": {"yu": 4}},
	"dunjeon": {"name": "둔전 경작", "min_lv": 1, "fee": 6, "items": [["herb_gamcho", 0.5], ["food_barley", 0.5]]},
	"forge": {"name": "대장간 보조", "min_lv": 2, "fee": 10, "items": [["mat_iron", 0.5]]},
	"bobusang": {"name": "5일장 보부상", "min_lv": 2, "fee": 10, "money_per_tier": 6},
	"guard": {"name": "병영 교관", "min_lv": 3, "fee": 14, "xp": {"sa": 5}},
	"home_aid": {"name": "거점 발전 지원", "min_lv": 1, "fee": 12, "aid": "home"},
	"city_aid": {"name": "이 도시 발전 지원", "min_lv": 2, "fee": 12, "aid": "here"},
}


static func start_home(cls: String) -> String:
	return String(START_HOMES.get(cls, ""))


static func home_dev() -> int:
	return int(GameState.town_dev.get(GameState.home_node, 0)) if has_home() else 0


## 발전 지원을 받을 수 있는 도시: 대도시이거나 거점
static func dev_target_ok(node: String) -> bool:
	return String(DataDB.get_row(node).get("type", "")) == "city" or node == GameState.home_node


static func lv() -> int:
	return clampi(GameState.outpost_lv, 0, MAX_LV)


static func has_home() -> bool:
	return GameState.home_node != ""


static func at_home() -> bool:
	return has_home() and GameState.current_node == GameState.home_node


static func home_name() -> String:
	return DataDB.display_name(GameState.home_node) if has_home() else "(없음)"


static func slots() -> int:
	return SLOTS[lv()]


static func active_count() -> int:
	return GameState.dispatch.size()


static func menu_hint() -> String:
	if not has_home():
		return "거점을 삼으면 동료를 파견할 수 있습니다"
	if lv() <= 0:
		return "거점 %s · 파견소 미건설" % home_name()
	return "거점 %s · Lv.%d · 파견 %d/%d" % [home_name(), lv(), active_count(), slots()]


## 도시별 전용 의뢰 (data/29_outpost_jobs.json)
static func city_job(node: String) -> Dictionary:
	for j in DataDB.docs.get("29_outpost_jobs.json", {}).get("jobs", []):
		if String(j["node"]) == node:
			return j
	return {}


static func type_def(dtype: String) -> Dictionary:
	if TYPES.has(dtype):
		return TYPES[dtype]
	for j in DataDB.docs.get("29_outpost_jobs.json", {}).get("jobs", []):
		if String(j["id"]) == dtype:
			return j
	return {}


static func type_open(dtype: String) -> bool:
	var t := type_def(dtype)
	if t.is_empty() or (t.has("node") and String(t["node"]) != GameState.home_node):
		return false
	return lv() >= int(t["min_lv"])


## 지금 고를 수 있는 파견 (공통 + 거점 전용)
static func open_ids() -> Array:
	var ids: Array = TYPES.keys()
	var j := city_job(GameState.home_node)
	if not j.is_empty():
		ids.append(String(j["id"]))
	return ids.filter(func(i): return type_open(String(i)))


## 다음 단계 확장을 막는 발전도 조건 ("" = 충족)
static func upgrade_block() -> String:
	if lv() >= MAX_LV:
		return "파견소가 최고 단계입니다"
	var need: int = LEVEL_DEV[lv() + 1]
	if home_dev() < need:
		return "거점 발전도 %d 필요 (현재 %d) — 발전기금을 먼저 투자하세요" % [need, home_dev()]
	return ""


# ---------------------------------------------------------------- 거점·건물
static func set_home() -> String:
	var gs := GameState
	if not (DataDB.node_has(gs.current_node, "gaekju") or DataDB.node_has(gs.current_node, "jumak")):
		return "객주나 주막이 있는 고을에서만 거점을 삼을 수 있습니다"
	if gs.home_node == gs.current_node:
		return "이미 거점입니다"
	var move := has_home()
	if move and not gs.dispatch.is_empty():
		return "파견 중인 동료가 모두 돌아온 뒤에 옮길 수 있습니다"
	var cost := HOME_MOVE_COST if move else HOME_COST
	if not gs.spend_money(cost):
		return "비용(%d냥) 부족" % cost
	gs.home_node = gs.current_node
	if move and gs.outpost_lv > 1:
		gs.outpost_lv -= 1
	gs.note("【거점 %s】 거점을 %s(으)로 삼았습니다 (-%d냥)" % ["이전" if move else "설정", home_name(), cost])
	gs.stats_changed.emit()
	return ""


static func upgrade_cost() -> int:
	return LEVEL_COST[mini(lv() + 1, MAX_LV)] if lv() < MAX_LV else 0


static func upgrade() -> String:
	var gs := GameState
	if not at_home():
		return "거점 도시에서만 파견소를 지을 수 있습니다"
	var block := upgrade_block()
	if block != "":
		return block
	var cost := upgrade_cost()
	if not gs.spend_money(cost):
		return "비용(%d냥) 부족" % cost
	gs.outpost_lv = lv() + 1
	gs.note("【파견소 %s】 %d단계 — 정원 %d명 · 보상 ×%.2f" % ["건설" if lv() == 1 else "확장", lv(), slots(), XP_MULT[lv()]])
	gs.stats_changed.emit()
	return ""


# ---------------------------------------------------------------- 파견
## 편지 요금: 거점이 아닌 곳에서 시킬 때 더 든다
static func letter_fee(fee: int) -> int:
	if at_home():
		return 0
	return 40 + 15 * GameState.rank + int(round(float(fee) * 0.25))


static func quote(dtype: String, days: int) -> Dictionary:
	var t := type_def(dtype)
	var p: Dictionary = PERIODS.get(days, {})
	if t.is_empty() or p.is_empty():
		return {}
	var per_day := float(int(t["fee"]))
	if String(t.get("aid", "")) != "":  # 발전 지원은 대상 도시의 다음 단계 비용에 비례
		var tgt := GameState.home_node if String(t["aid"]) == "home" else GameState.current_node
		per_day = maxf(per_day, AID_FEE_RATE * float(Balance.town_dev_cost(int(GameState.town_dev.get(tgt, 0)))))
	var fee := int(round(per_day * days * float(p["fee_mult"])))
	var letter := 0 if String(t.get("aid", "")) == "here" else letter_fee(fee)  # 지금 있는 도시 일은 편지가 필요 없음
	return {"fee": fee, "letter": letter, "total": fee + letter}


static func send(cid: String, dtype: String, days: int) -> String:
	var gs := GameState
	if not has_home() or lv() <= 0:
		return "거점 도시에 파견소가 있어야 합니다 (객주 → 거점 파견소)"
	if not type_open(dtype):
		return "파견소 단계가 부족합니다"
	if not (cid in gs.barracks):
		return "막사에 쉬는 동료만 보낼 수 있습니다"
	if gs.dispatch.has(cid):
		return "이미 파견 중입니다"
	if active_count() >= slots():
		return "파견소 정원이 가득 찼습니다 (%d/%d)" % [active_count(), slots()]
	var q := quote(dtype, days)
	if q.is_empty():
		return "알 수 없는 파견"
	var target := gs.home_node
	var def := type_def(dtype)
	if String(def.get("aid", "")) != "":
		if String(def["aid"]) == "here":
			target = gs.current_node
		if not dev_target_ok(target):
			return "대도시(또는 거점)에서만 발전 지원을 보낼 수 있습니다"
		if int(gs.town_dev.get(target, 0)) >= int(DataDB.overview.get("town_dev", {}).get("max", 5)):
			return "이미 최대 발전도입니다"
	if not gs.spend_money(int(q["total"])):
		return "비용(%d냥) 부족" % int(q["total"])
	for post in gs.expedition_posts.keys():  # 파견 가는 동료는 행단 직책에서 내려옴
		if String(gs.expedition_posts[post]) == cid:
			gs.expedition_posts.erase(post)
	gs.dispatch[cid] = {"type": dtype, "node": target, "since": gs.day(), "until": gs.day() + days, "days": days}
	var how := "" if int(q["letter"]) == 0 else " (편지 요금 %d냥 포함)" % int(q["letter"])
	gs.note("%s → %s %s 파견 (-%d냥%s) · %d일 뒤 복귀" % [DataDB.display_name(cid), String(def["name"]), String(PERIODS[days]["name"]), int(q["total"]), how, days])
	gs.stats_changed.emit()
	return ""


static func days_left(cid: String) -> int:
	var dp: Dictionary = GameState.dispatch.get(cid, {})
	if dp.is_empty():
		return 0
	return maxi(0, int(dp.get("until", 0)) - GameState.day())


static func status_text(cid: String) -> String:
	var dp: Dictionary = GameState.dispatch.get(cid, {})
	if dp.is_empty():
		return ""
	return "%s · %d일 남음" % [String(type_def(String(dp.get("type", ""))).get("name", "파견")), days_left(cid)]


## 복귀한 동료의 보수를 정산 (하루가 바뀔 때·막사를 열 때)
static func settle_due() -> void:
	var gs := GameState
	for cid in gs.dispatch.keys():
		var dp: Dictionary = gs.dispatch[cid]
		if not dp.has("until"):  # 옛 세이브의 일일 파견 — 보수 없이 돌려보냄
			gs.dispatch.erase(cid)
			continue
		if gs.day() < int(dp["until"]):
			continue
		_settle(String(cid), dp)
		gs.dispatch.erase(cid)
	gs.stats_changed.emit()


static func _settle(cid: String, dp: Dictionary) -> void:
	var gs := GameState
	var t := type_def(String(dp.get("type", "")))
	var days := int(dp.get("days", 7))
	var p: Dictionary = PERIODS.get(days, PERIODS[7])
	var m: float = float(XP_MULT[maxi(1, lv())]) * float(p["mult"]) * (1.0 + 0.04 * home_dev())  # 거점이 클수록 보상 +4%/단계
	var parts: Array = []
	for k in t.get("xp", {}).keys():
		var xp := int(round(float(t["xp"][k]) * days * m))
		gs.add_knowledge_xp(String(k), xp, FacilitySystem.cap_rank("facility_max_rank", 7))
		parts.append("%s 경험 +%d" % [String(k), xp])
	if t.has("aid"):
		var tgt := String(dp.get("node", gs.home_node))
		var pct := AID_PER_DAY * days * float(p["mult"])  # 단계 배율은 곱하지 않음(정원·수당으로 조절)
		var got := TradeSystem.add_dev_aid(tgt, pct, AID_CAP)
		parts.append("%s 발전 요건 −%d%%(누적 %d%%/상한 %d%%)" % [DataDB.display_name(tgt), int(round(pct * 100.0)), int(round(got * 100.0)), int(AID_CAP * 100.0)])
	for it in t.get("items", []):
		var q := maxi(1, int(round(float(it[1]) * days * m)))
		gs.add_item(String(it[0]), q)
		parts.append("%s ×%d" % [DataDB.display_name(String(it[0])), q])
	var wares: Array = t.get("reward_items", [])
	if not wares.is_empty():
		var value := float(t["fee"]) * days * CITY_JOB_VALUE * m
		for id in wares:
			var row := DataDB.get_row(String(id))
			var price := maxf(1.0, float(row.get("price", row.get("base_price", 10))))
			var n := maxi(1, int(round(value / wares.size() / price)))
			gs.add_item(String(id), n)
			parts.append("%s ×%d" % [DataDB.display_name(String(id)), n])
	if t.has("money_per_tier"):
		var mon := int(round(float(t["money_per_tier"]) * CompanionSystem.tier_of(cid) * days * m))
		gs.money += mon
		parts.append("엽전 +%d냥" % mon)
	CompanionSystem.add_bond(cid, int(p["bond"]), "파견 복귀")
	gs.note("【파견 복귀】 %s — %s 완료: %s" % [DataDB.display_name(cid), String(t.get("name", "파견")), ", ".join(parts) if not parts.is_empty() else "무사 귀환"])
	if String(t.get("done", "")) != "":
		gs.note(String(t["done"]))
