class_name OutpostSystem
extends RefCounted
## 거점 도시 파견소 — 막사에 쉬는 동료를 일정 기간 맡겨 수당(경험치·물자·엽전)을 받는 보충 시설.
## 거점(한 번 정하면 바꿀 수 없는 고을 1곳)에 파견소를 짓고 키울수록 정원·효과·파견 종류가 늘고, 한 번 보내면 7일/30일 묶인다.
## 거점 밖에서는 편지(전령)로 시킬 수 있지만 요금이 더 든다. 
## 수치(2026-12-25 조정): 1단계 기준 하루 순이득이 둔전 약 5 · 대장간 7.5 · 거점 전용 물자 7 · 보부상 8냥(1등급 동료)~36냥(5등급).

const MAX_LV := 5
const LEVEL_COST := [0, 150, 400, 1000, 2500, 5000]  ## 목표 레벨별 건설·확장비 (Phase 2 반감 조정)
const SLOTS := [0, 1, 1, 2, 2, 3]                        ## 레벨별 동시 파견 정원
const XP_MULT := [0.0, 1.0, 1.15, 1.3, 1.5, 1.75]        ## 레벨별 경험치·보상 배율
const LEVEL_DEV := [0, 0, 1, 2, 3, 4]                    ## 목표 레벨에 필요한 거점 도시 발전도 (마을이 커야 파견소도 커진다)
const CITY_JOB_VALUE := 1.7                              ## 전용 의뢰 물자: 낸 수당의 1.7배 값어치 (어디서나 되는 둔전보다 나아야 한다)
const MONEY_BASE := 5                                    ## 엽전 파견의 하루 수입 = MONEY_BASE + money_per_tier × 동료 등급
const PERIODS := {7: {"name": "일주일", "mult": 1.0, "fee_mult": 1.0, "bond": 2}, 30: {"name": "한 달", "mult": 1.25, "fee_mult": 0.9, "bond": 6}}

## 클래스별 거점 마을 (1장 뒤 open_home 으로 연다). 상인=조천 · 도사=영천 · 어사=진위현
const START_HOMES := {"cls_merchant": "ND_17_TOWN_JOCHEON", "cls_dosa": "ND_09_TOWN_YEONGCHEON", "cls_eosa": "ND_02_TOWN_JINWIHYEONCHISOPYEONGTAEK"}
const AID_PER_DAY := 0.01    ## 발전 지원: 하루당 다음 단계 요건(엽전·도 명성)의 1%를 채움 (7일 7% · 30일 37.5%)
const AID_FEE_RATE := 0.004   ## 발전 지원 수당: 하루당 다음 단계 엽전 비용의 0.4% (30일 약 11%) — 큰 도시일수록 수당도 커서 후반에 공짜가 되지 않게
const AID_CAP := 0.5         ## 한 단계에 지원으로 채울 수 있는 상한(절반) — 나머지는 직접 내야 함

## 파견 종류. min_lv 이상 파견소에서 열림. fee = 하루 수당(주인공이 낸다), 보상은 복귀 때 한꺼번에.
const TYPES := {
	"seodang": {"name": "서당 훈도", "min_lv": 1, "fee": 8, "xp": {"yu": 4}},
	"dunjeon": {"name": "둔전 경작", "min_lv": 1, "fee": 6, "items": [["herb_gamcho", 0.5], ["food_barley", 0.3]]},
	"forge": {"name": "대장간 보조", "min_lv": 2, "fee": 10, "items": [["mat_iron", 0.7]]},
	"bobusang": {"name": "5일장 보부상", "min_lv": 2, "fee": 4, "money_per_tier": 7},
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
		return "1장을 마치면 거점이 열립니다(주인공 본편 전용)"
	if lv() <= 0:
		return "거점 %s · 파견소 미건설" % home_name()
	var here := city_job(GameState.current_node)
	return "거점 %s · Lv.%d · 파견 %d/%d%s" % [home_name(), lv(), active_count(), slots(), " · ★이 고을 의뢰" if not here.is_empty() and type_open(String(here["id"])) else ""]


## 도시별 전용 의뢰 (data/29_outpost_jobs.json)
static func city_job(node: String) -> Dictionary:
	for j in DataDB.docs.get("29_outpost_jobs.json", {}).get("jobs", []):
		if String(j["node"]) == node:
			return j
	return {}


## 파견 이름은 주인공마다 다르게 보인다(보상은 같다). 전용 의뢰는 29_outpost_jobs.json 이름을 그대로 쓴다.
const TYPE_NAMES := {
	"seodang": {"cls_merchant": "상단 셈법 강습", "cls_eosa": "향교 경서 강독", "cls_dosa": "문하 글공부"},
	"dunjeon": {"cls_merchant": "약초·곡식 수매", "cls_eosa": "둔전 경작 감독", "cls_dosa": "산골 약초 가꾸기"},
	"forge": {"cls_merchant": "객주 기물 수선", "cls_eosa": "관아 병기 손질", "cls_dosa": "법구·쇠붙이 다듬기"},
	"bobusang": {"cls_merchant": "5일장 보부상 파견", "cls_eosa": "장터 민심 탐문", "cls_dosa": "팔도 풍문 행상"},
	"guard": {"cls_merchant": "상단 호위 훈련", "cls_eosa": "포졸 훈련", "cls_dosa": "제자 수련"},
	"home_aid": {"cls_merchant": "조천 포구 번창 돕기", "cls_eosa": "진위현 고을 부흥", "cls_dosa": "영천 마을 복 돋우기"},
	"city_aid": {"cls_merchant": "이 고을 상권 지원", "cls_eosa": "이 고을 치적 지원", "cls_dosa": "이 고을 민생 돕기"},
}


static func type_def(dtype: String) -> Dictionary:
	if TYPES.has(dtype):
		var d: Dictionary = TYPES[dtype].duplicate()
		var nm := String(TYPE_NAMES.get(dtype, {}).get(GameState.class_id, ""))
		if nm != "":
			d["name"] = nm
		return d
	for j in DataDB.docs.get("29_outpost_jobs.json", {}).get("jobs", []):
		if String(j["id"]) == dtype:
			return j
	return {}


## 고을 의뢰는 거점의 것과, 지금 들른 고을의 것만 맡을 수 있다
static func type_open(dtype: String) -> bool:
	var t := type_def(dtype)
	if t.is_empty() or (t.has("node") and not (String(t["node"]) in [GameState.home_node, GameState.current_node])):
		return false
	return lv() >= int(t["min_lv"])


## 지금 고를 수 있는 파견 (공통 + 거점 의뢰 + 지금 있는 고을 의뢰)
static func open_ids() -> Array:
	var ids: Array = TYPES.keys()
	for n in [GameState.home_node, GameState.current_node]:
		var j := city_job(String(n))
		if not j.is_empty() and not (String(j["id"]) in ids):
			ids.append(String(j["id"]))
	return ids.filter(func(i): return type_open(String(i)))


## 고을 의뢰의 이번 장(5일) 사정. 난수 없이 고을·장날로 정해져 화면을 다시 열어도 같다. 보낼 때의 사정은 dispatch 에 적어 둔다
static func situation(job: Dictionary) -> Dictionary:
	if not job.has("node"):
		return {}
	var kind := "xp" if job.has("xp") else ("money" if job.has("money_per_tier") else "items")
	var season := GameState.season()
	var pool: Array = DataDB.docs.get("29_outpost_jobs.json", {}).get("situations", []).filter(func(s):
		return (not s.has("seasons") or s["seasons"].any(func(x): return int(x) == season)) and (not s.has("kinds") or kind in s["kinds"]))
	return {} if pool.is_empty() else pool[absi(hash("%s:%d" % [String(job["node"]), TradeSystem.market_cycle_id()])) % pool.size()]


## 의뢰 사정 한 줄: "【가을걷이 철】 … (보상 +30%)"
static func situation_text(job: Dictionary) -> String:
	var s := situation(job)
	if s.is_empty():
		return ""
	var up := int(round((float(s.get("mult", 1.0)) - 1.0) * 100.0))
	return "【%s】 %s%s" % [String(s["name"]), String(s["line"]), (" (보상 +%d%%)" % up) if up > 0 else ""]


## 다음 단계 확장을 막는 발전도 조건 ("" = 충족)
static func upgrade_block() -> String:
	if lv() >= MAX_LV:
		return "파견소가 최고 단계입니다"
	var need: int = LEVEL_DEV[lv() + 1]
	if home_dev() < need:
		return "거점 발전도 %d 필요 (현재 %d) — 발전기금을 먼저 투자하세요" % [need, home_dev()]
	return ""


# ---------------------------------------------------------------- 거점 건물(돌아올 집)
## 1장을 마치면 메인 퀘스트가 open_home() 으로 연다. 시작 고을(START_HOMES)에 고정, 보관함·진열실·귀환·파견소를 한곳에 모은다.
const BUILDING_NAMES := {"cls_merchant": "만덕 객주", "cls_eosa": "암행어사 처소", "cls_dosa": "도사 암자"}
const STASH_BASE := 30        ## 보관함 칸(종류 수) — 무게 제한은 없고 파견소 레벨마다 늘어난다
const STASH_PER_LV := 20
const SHOWCASE_BASE := 3      ## 진열실 칸 = 3 + 3×건물 단계(1~3)
const SHOWCASE_MILESTONE_REP := 5  ## 진열 3·6·9·12점째마다 명성 (점수×5)


static func building_name() -> String:
	return String(BUILDING_NAMES.get(GameState.class_id, "거점 건물"))


## 건물 그림 단계: 초가(파견소 Lv.0~2) · 기와(3~4) · 큰 건물(5)
static func building_stage() -> int:
	return stage_of_lv(lv())


static func stage_of_lv(l: int) -> int:
	return 1 if l <= 2 else (2 if l <= 4 else 3)


## 건물 단계별 이름(주인공마다 다름)과 자랐을 때의 설명
const STAGE_NAMES := {
	"cls_merchant": ["객주 초가", "기와 객주", "상단 본부"],
	"cls_eosa": ["현청 별채", "어사 처소", "암행 본영"],
	"cls_dosa": ["산신각 초막", "도사 암자", "수련 도량"]}


static func stage_name(stage: int) -> String:
	var names: Array = STAGE_NAMES.get(GameState.class_id, STAGE_NAMES["cls_merchant"])
	return String(names[clampi(stage, 1, 3) - 1])


const UNLOCK_LINES := {
	"cls_merchant": {2: "기와 곳간이 들어서 팔기·화로 강화·합동 수련이 열렸어요.", 3: "상단 본부가 세워져 사기·병법 수련·+3강 화로가 열렸어요."},
	"cls_eosa": {2: "사랑채와 화로가 갖춰져 팔기·장비 강화·합동 수련이 열렸소.", 3: "암행 본영이 열려 물건 사기·병법 수련·+3강 화로가 열렸소."},
	"cls_dosa": {2: "기와 암자에 팔기·화로 강화·길벗 합동 수련이 열렸구나!", 3: "너른 도량이 완성되어 사기·병법 수련·+3강 화로가 열렸네!"},
}


static func stage_unlocks(stage: int) -> String:
	var by_cls: Dictionary = UNLOCK_LINES.get(GameState.class_id, UNLOCK_LINES["cls_merchant"])
	return String(by_cls.get(stage, ""))


static func building_image(stage: int) -> String:
	var hs := String({"cls_merchant": "merchant", "cls_eosa": "eosa", "cls_dosa": "dosa"}.get(GameState.class_id, "merchant"))
	return "res://assets/scenes/facility/homestead_%s_%d.png" % [hs, clampi(stage, 1, 3)]


## 방금 건물이 한 단계 자랐다면 [이전, 이후] 단계를 돌려주고 표시를 지운다(연출용). 아니면 빈 배열
static func take_growth() -> Array:
	var f = GameState.flags.get("homestead_grow", null)
	GameState.flags.erase("homestead_grow")
	return [int(f["from"]), int(f["to"])] if typeof(f) == TYPE_DICTIONARY else []


static func building_desc() -> String:
	match GameState.class_id:
		"cls_eosa": return "진위현 현청 뒤채에 마련한 어사의 처소. 암행 장부를 챙기는 문서고와 서안이 있고, 커질수록 곡간·마구간·사랑채가 딸려 팔도 보고를 받는다."
		"cls_dosa": return "영천 산신각 옆 초막에서 시작한 도사의 암자. 부적과 약초 향이 배어 있고, 커질수록 약초원·객방·도량이 곁에 들어선다."
	return "조천 포구 곁에 세운 만덕 객주. 말총과 특산물을 쌓는 창고와 장부가 있고, 커질수록 곳간·마방·객방이 늘어선 상단 본부로 자란다."


## 메인 퀘스트(1장 끝)로만 거점을 세운다 — 주인공 본편 시나리오에서만(새 주인공이 생기면 그 메인 시나리오에 같은 단계를 넣는다).
## 이미 있으면 아무 일도 없다. 파견소 Lv.1 은 선물로 지어 주고, 새 회차(NG+)에서는 이 주인공이 전에 키운 거점 단계·발전도를 되살린다.
static func open_home() -> String:
	var gs := GameState
	if has_home():
		return ""
	if not (gs.scenario_id in NewGameSetup.HERO_SCENARIOS.values()):
		return "주인공 본편에서만 거점을 세울 수 있습니다"
	var h := start_home(gs.class_id)
	if h == "":
		return "시작 거점을 정할 수 없습니다"
	gs.home_node = h
	gs.outpost_lv = maxi(gs.outpost_lv, 1)
	if gs.ng_cycle >= 2:  # 거점은 회차를 넘어 남는다: 전에 키운 단계·발전도 그대로
		var rec := HomesteadDepot.home_record(gs.class_id)
		gs.outpost_lv = clampi(maxi(gs.outpost_lv, int(rec.get("lv", 0))), 1, MAX_LV)
		gs.town_dev[h] = maxi(int(gs.town_dev.get(h, 0)), int(rec.get("dev", 0)))
	gs.flags["homestead_open"] = true
	gs.note("【%s】 %s에 거점을 세웠습니다. 쉬고·맡기고·파견을 보내는 돌아올 집입니다." % [building_name(), DataDB.display_name(h)])
	gs.stats_changed.emit()
	return ""


## ---- 보관함 (id -> qty, 장비 포함·무게 없음·종류 수 제한)
static func stash_capacity() -> int:
	return STASH_BASE + STASH_PER_LV * lv() + HomesteadLife.stash_bonus()


static func stashable(id: String) -> int:
	var gs := GameState
	var worn: int = gs.equipped.values().count(id) + gs.life_gear.values().count(id)
	return maxi(0, int(gs.inventory.get(id, 0)) - worn)


## 맡긴 동안에도 상하는 물건은 날짜로 상한다: 맡긴 날부터 하루에 신선도가 (노드 이동 1회 감소량)만큼 줄고, 0 이 되면 폐기
static func _stash_loss_per_day() -> float:
	var loss := float(DataDB.overview.get("survival", {}).get("freshness_loss_per_node", 5.0))
	loss *= 1.0 + GameState.life_effect("nong", "freshness_decay") + float(GameState.buff_totals().get("food_decay", 0.0))
	return maxf(0.5, loss)


## 보관함 안 상하는 물건의 지금 신선도를 날짜만큼 깎아 반영한다(열 때·맡길 때·꺼낼 때 호출)
static func stash_age() -> void:
	var gs := GameState
	var today: int = gs.day()
	for id in gs.stash_fresh.keys():
		if not gs.stash.has(id):
			gs.stash_fresh.erase(id)
			continue
		var rec: Dictionary = gs.stash_fresh[id]
		var days: int = today - int(rec.get("day", today))
		if days <= 0:
			continue
		rec["fresh"] = float(rec.get("fresh", 100.0)) - days * _stash_loss_per_day()
		rec["day"] = today
		if float(rec["fresh"]) <= 0.0:
			gs.note("보관함의 %s 이(가) 상해 버렸습니다(신선도 0%%)." % DataDB.display_name(String(id)))
			gs.stash.erase(id)
			gs.stash_fresh.erase(id)
			gs.stash_meta.erase(id)


static func stash_freshness(id: String) -> float:
	stash_age()
	return float(GameState.stash_fresh.get(id, {}).get("fresh", 100.0))


static func stash_put(id: String, qty: int) -> String:
	var gs := GameState
	if not at_home():
		return "거점 건물에서만 맡길 수 있습니다"
	stash_age()
	var n := mini(qty, stashable(id))
	if n <= 0:
		return "맡길 수 있는 것이 없습니다(착용 중인 것은 제외)"
	if not gs.stash.has(id) and gs.stash.size() >= stash_capacity():
		return "보관함이 가득 찼습니다 (%d/%d종) — 파견소를 키우면 칸이 늘어납니다" % [gs.stash.size(), stash_capacity()]
	# 강화·접두·품질 기록(개체 장비 포함)은 지우지 않고 그대로 둔 채 수량만 옮긴다
	var had_stash := int(gs.stash.get(id, 0))
	if gs._perishable(id):
		var f_in := float(gs.freshness.get(id, 100.0))
		var f_old := float(gs.stash_fresh.get(id, {}).get("fresh", 100.0))
		gs.stash_fresh[id] = {"fresh": (f_old * had_stash + f_in * n) / float(had_stash + n), "day": gs.day()}
	if not ("#" in id):  # 품질·귀한 재료 효과는 id 에 묶여 있어 보관함 몫을 따로 적어 둔다(가방의 같은 id 와 섞이지 않게)
		var in_q := float(gs.item_quality.get(id, 0.0))
		var in_fx: Dictionary = gs.item_mods.get(id, {}).get("food_buff", {})
		var old_meta: Dictionary = gs.stash_meta.get(id, {})
		var m_q := (float(old_meta.get("quality", 0.0)) * had_stash + in_q * n) / float(had_stash + n)
		var m_fx: Dictionary = old_meta.get("food_buff", {}) if not old_meta.get("food_buff", {}).is_empty() else in_fx.duplicate()
		if m_q > 0.0 or not m_fx.is_empty():
			gs.stash_meta[id] = {"quality": m_q, "food_buff": m_fx}
	gs.inventory[id] = int(gs.inventory[id]) - n
	if int(gs.inventory[id]) <= 0:
		gs.inventory.erase(id)
		gs.freshness.erase(id)
		if not ("#" in id):  # 가방에서 다 빠졌으니 남은 기록이 다음 제작품에 얹히지 않게 지운다
			gs.item_quality.erase(id)
			if gs.item_mods.get(id, {}).has("food_buff"):
				gs.item_mods.erase(id)
	gs.stash[id] = had_stash + n
	gs.stats_changed.emit()
	return ""


static func stash_take(id: String, qty: int) -> String:
	var gs := GameState
	if not at_home():
		return "거점 건물에서만 꺼낼 수 있습니다"
	stash_age()
	var n := mini(qty, int(gs.stash.get(id, 0)))
	if n <= 0:
		return "보관함에 없습니다"
	var f_out := float(gs.stash_fresh.get(id, {}).get("fresh", 100.0))
	var had := gs.count(id)
	var meta: Dictionary = gs.stash_meta.get(id, {})
	gs.stash[id] = int(gs.stash[id]) - n
	if int(gs.stash[id]) <= 0:
		gs.stash.erase(id)
		gs.stash_fresh.erase(id)
		gs.stash_meta.erase(id)
	gs.inventory[id] = had + n
	# 맡겼던 품질·효과를 돌려놓는다(가방에 이미 있으면 품질은 수량 가중 평균 — 평범한 것을 꺼내도 섞인다, 효과는 가방 것 우선)
	var q_mix := (float(gs.item_quality.get(id, 0.0)) * had + float(meta.get("quality", 0.0)) * n) / float(had + n)
	if q_mix > 0.0:
		gs.item_quality[id] = q_mix
	if not meta.is_empty():
		var mfx: Dictionary = meta.get("food_buff", {})
		if not mfx.is_empty() and not gs.item_mods.get(id, {}).has("food_buff"):
			gs.item_mods[id] = {"prefix": String(gs.item_mods.get(id, {}).get("prefix", "")), "stats": {}, "food_buff": mfx.duplicate()}
	if gs._perishable(id):  # 가진 것과 꺼낸 것의 신선도를 수량 가중 평균
		gs.freshness[id] = (float(gs.freshness.get(id, 100.0)) * had + f_out * n) / float(had + n)
	gs.stats_changed.emit()
	return ""


## ---- 진열실 (답사로 얻은 《답사록》만 — 진열하면 가방에서 빠지지만 도감·업적·진엔딩 조건에는 영향이 없다)
static func showcase_slots() -> int:
	return SHOWCASE_BASE + 3 * building_stage()


static func _relic_ids() -> Dictionary:
	var out := {}
	for h in DataDB.heritage_list():
		var r := String(h.get("reward", ""))
		if r.begins_with("rec_") and DataDB.get_row(r).size() > 0:  # 《답사록》만: 도감은 답사 기록(heritage_state)으로 세므로 영향 없음
			out[r] = true
	return out


## 지금 진열할 수 있는 유물(가진 것 + 보관함, 이미 진열한 것 제외)
static func showcase_candidates() -> Array:
	var gs := GameState
	var rel := _relic_ids()
	var out := []
	for id in rel.keys():
		if gs.showcase.has(id):
			continue
		if int(gs.inventory.get(id, 0)) > 0 or int(gs.stash.get(id, 0)) > 0:
			out.append(String(id))
	return out


static func showcase_put(id: String) -> String:
	var gs := GameState
	if not at_home():
		return "거점 건물에서만 진열할 수 있습니다"
	if gs.showcase.has(id):
		return "이미 진열했습니다"
	if gs.showcase.size() >= showcase_slots():
		return "진열실이 가득 찼습니다 (%d/%d) — 건물이 커지면 칸이 늘어납니다" % [gs.showcase.size(), showcase_slots()]
	if int(gs.inventory.get(id, 0)) > 0 and stashable(id) > 0:
		gs.remove_item(id, 1)
	elif int(gs.stash.get(id, 0)) > 0:
		stash_take(id, 1)
		gs.remove_item(id, 1)
	else:
		return "진열할 유물이 없습니다"
	gs.showcase.append(id)
	var n := gs.showcase.size()
	gs.note("【진열】 %s을(를) 진열실에 놓았습니다 (%d/%d)" % [DataDB.display_name(id), n, showcase_slots()])
	if n % 3 == 0 and not gs.flags.has("showcase_bonus_%d" % n):
		gs.flags["showcase_bonus_%d" % n] = true
		gs.note("진열품이 %d점이 되자 소문이 퍼집니다. 명성 +%d" % [n, gs.add_reputation(SHOWCASE_MILESTONE_REP * n, gs.current_region)])
	gs.stats_changed.emit()
	return ""


static func showcase_take(id: String) -> String:
	var gs := GameState
	if not at_home():
		return "거점 건물에서만 거둘 수 있습니다"
	if not gs.showcase.has(id):
		return "진열하지 않은 유물입니다"
	gs.showcase.erase(id)
	gs.add_item(id, 1)
	gs.stats_changed.emit()
	return ""


## ---- 귀환 (역참·나루터의 이동 목록에서만. 역참 쾌속 이동과 같은 공식: 거리(리)에 비례해 엽전·시간을 쓰고 도착, 경유 이벤트 생략, 뱃길은 불가)
static func return_quote() -> Dictionary:
	var gs := GameState
	if not has_home():
		return {"err": "아직 거점이 없습니다"}
	if gs.current_node == gs.home_node and not gs.in_field():
		return {"err": "이미 거점입니다"}
	if gs.in_field() or not (DataDB.node_has(gs.current_node, "yeokcham") or DataDB.node_has(gs.current_node, "ferry")):
		return {"err": "거점 귀환은 역참·나루터에서만 쓸 수 있습니다"}
	var legs := TravelSystem.find_path(gs.current_node, gs.home_node)
	if legs.is_empty():
		return {"err": "거점으로 가는 길을 찾지 못했습니다"}
	var fare := 0  # 뱃길은 뱃삯을 더 낸다(섬에 거점이 있는 만덕도 돌아올 수 있게). 풍랑 땐 불가
	for l in legs:
		if String(l["kind"]) == "ferry":
			if gs.weather == "storm":
				return {"err": "풍랑으로 뱃길이 끊겨 귀환할 수 없습니다"}
			fare += int(SeaSystem.fare_quote(l)["fare"])
	var cfg: Dictionary = DataDB.overview.get("movement", {}).get("station_fast_travel", {})
	var li := TravelSystem.path_li(legs)
	var cost := int(ceil(li * float(cfg.get("money_per_li", 0.4)) * maxf(0.2, 1.0 - Balance.dev_benefit("fast_travel_discount", gs.current_node))))
	cost += fare
	var minutes := int(TravelSystem.eta_minutes(legs) * float(cfg.get("time_ratio", 0.3)))
	return {"err": "", "li": li, "cost": cost, "minutes": minutes}


static func return_hint() -> String:
	var q := return_quote()
	if String(q["err"]) != "":
		return String(q["err"])
	return "%.0f리 · %d냥 · 약 %d시간" % [float(q["li"]), int(q["cost"]), int(ceil(float(q["minutes"]) / 60.0))]


static func return_home() -> String:
	var gs := GameState
	var q := return_quote()
	if String(q["err"]) != "":
		return String(q["err"])
	if not gs.spend_money(int(q["cost"])):
		return "귀환 노잣돈 부족 (%d냥)" % int(q["cost"])
	var sea := TravelSystem.find_path(gs.current_node, gs.home_node).filter(func(l): return String(l["kind"]) == "ferry")
	if sea.is_empty():
		gs.reveal_queue.append({"kind": "ride", "from": gs.current_node, "to": gs.home_node, "li": q["li"], "minutes": q["minutes"], "mount": StationRide.pick_mount(false)})
	else:  # 섬 거점: 배를 타는 장면
		gs.reveal_queue.append({"kind": "voyage", "from": sea[0]["from"], "to": sea[-1]["to"], "days": sea.reduce(func(t, l): return t + int(l.get("days", 1)), 0)})
	gs.advance_minutes(int(q["minutes"]))
	gs.fatigue = minf(100.0, gs.fatigue + float(q["li"]) * 0.05)
	TravelSystem.arrive(gs.home_node, true)
	gs.note("거점 %s(으)로 귀환했습니다 (%.0f리 · −%d냥)" % [home_name(), float(q["li"]), int(q["cost"])])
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
	var stage_before := building_stage()
	gs.outpost_lv = lv() + 1
	if building_stage() > stage_before:
		gs.flags["homestead_grow"] = {"from": stage_before, "to": building_stage()}
		gs.note("【%s】 거점이 자랐습니다 — %s" % [stage_name(building_stage()), stage_unlocks(building_stage())])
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
	var is_here := String(t.get("aid", "")) == "here" or (t.has("node") and String(t["node"]) == GameState.current_node)
	var letter := 0 if is_here else letter_fee(fee)  # 지금 있는 고을 일은 편지가 필요 없음
	return {"fee": fee, "letter": letter, "total": fee + letter}


static func send(cid: String, dtype: String, days: int) -> String:
	var gs := GameState
	if not has_home() or lv() <= 0:
		return "거점 도시에 파견소가 있어야 합니다 (객주 → 거점 파견소)"
	if CompanionSystem.is_spirit(cid):
		return "영령·신령 동료는 파견소에 보낼 수 없습니다"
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
	var def := type_def(dtype)
	var target := String(def.get("node", gs.home_node))
	var sit := situation(def)
	if String(def.get("aid", "")) != "":
		if String(def["aid"]) == "here":
			target = gs.current_node
		if not dev_target_ok(target):
			return "대도시(또는 거점)에서만 발전 지원을 보낼 수 있습니다"
		if int(gs.town_dev.get(target, 0)) >= int(DataDB.overview.get("town_dev", {}).get("max", 5)):
			return "이미 최대 발전도입니다"
	if not gs.spend_money(int(q["total"])):
		return "비용(%d냥) 부족" % int(q["total"])
	gs.dispatch[cid] = {"type": dtype, "node": target, "since": gs.day(), "until": gs.day() + days, "days": days}
	if not sit.is_empty():  # 돌아올 때 장날이 바뀌어도 맡을 때의 사정대로 셈한다
		gs.dispatch[cid]["sit"] = String(sit["name"])
		gs.dispatch[cid]["mult"] = float(sit.get("mult", 1.0))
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
	var m: float = float(XP_MULT[maxi(1, lv())]) * float(p["mult"]) * (1.0 + 0.04 * home_dev()) * float(dp.get("mult", 1.0))  # 거점이 클수록 보상 +4%/단계, 고을 사정에 따라 덤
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
		var mon := int(round((MONEY_BASE + float(t["money_per_tier"]) * CompanionSystem.tier_of(cid)) * days * m))
		gs.money += mon
		parts.append("엽전 +%d냥" % mon)
	CompanionSystem.add_bond(cid, int(p["bond"]), "파견 복귀")
	gs.note("【파견 복귀】 %s — %s 완료: %s" % [DataDB.display_name(cid), String(t.get("name", "파견")) + (" (%s)" % String(dp["sit"]) if dp.has("sit") else ""), ", ".join(parts) if not parts.is_empty() else "무사 귀환"])
	if String(t.get("done", "")) != "":
		gs.note(String(t["done"]))
