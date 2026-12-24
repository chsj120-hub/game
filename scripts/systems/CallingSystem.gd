class_name CallingSystem
extends RefCounted
## 본업: 주인공마다 제 일로 얻는 덤 명성. 신분이 오르는 빠르기는 서로 비슷하되 무엇을 해서 빨라지는지가 다르다.
##  상인 = 산지를 떠나 판 특산물 / 어사 = 유산 봉납·관아 일 / 도사 = 산길·밤 싸움과 제작
## 장날(5일)마다 신분별 상한(cap)까지만 쌓인다. 자료: 00_overview.json rank.calling


static func cfg() -> Dictionary:
	return DataDB.overview.get("rank", {}).get("calling", {})


static func cap() -> int:
	var c: Array = cfg().get("cap", [0])
	return int(c[clampi(GameState.rank - 1, 0, c.size() - 1)])


## 이번 장날에 본업으로 얻은 명성
static func got() -> float:
	if int(GameState.flags.get("calling_cycle", -1)) != TradeSystem.market_cycle_id():
		return 0.0
	return float(GameState.flags.get("calling_got", 0.0))


static func _gain(cls: String, raw: float) -> int:
	var gs := GameState
	if gs.class_id != cls or raw <= 0.0:
		return 0
	var before := got()
	var after := minf(float(cap()), before + raw)
	gs.flags["calling_cycle"] = TradeSystem.market_cycle_id()
	gs.flags["calling_got"] = after
	var add := int(after) - int(before)  # 1 에 못 미친 몫은 다음 일에 이어진다
	if add <= 0:
		return 0
	var rep := gs.add_reputation(add, "", true)
	gs.note("본업 명성 +%d (%s · 이번 장 %d/%d)" % [rep, String(cfg().get(cls, {}).get("name", "")), int(after), cap()])
	return rep


## 특산물을 팔았을 때(산지 권역 안에서 판 것은 치지 않는다). 본값의 몇 배를 받았는지로 치므로 멀리 가서 잘 팔수록 크다
static func on_sell(id: String, money: int) -> void:
	var r := DataDB.get_row(id)
	if DataDB.sheet_of(id) != "03_specialties.json:specialties" or String(r.get("region", "")) == GameState.current_region:
		return
	var sold := float(money) / maxf(1.0, float(r.get("base_price", 1)))
	_gain("cls_merchant", sold * _work_rep(int(r.get("tier", 1))) * float(cfg().get("cls_merchant", {}).get("sell_ratio", 0.0)))


static func _work_rep(t: int) -> float:
	return float(Balance.quest_reward(clampi(t, 1, 5), "exploration", "rep"))


## 유산을 봉납하거나 관아 일(공문·관아 의뢰·현상수배·관아 청부)을 마쳤을 때
static func on_gwana_work(tier: int) -> void:
	_gain("cls_eosa", _work_rep(tier) * float(cfg().get("cls_eosa", {}).get("work_ratio", 0.0)))


## 산길이나 밤에 싸워 이겼을 때. rep = 그 싸움의 처치 명성
static func on_battle(rep: int) -> void:
	_gain("cls_dosa", float(rep) * float(cfg().get("cls_dosa", {}).get("battle_ratio", 0.0)))


## 단조·약·부적과 포획구·재료를 만들었을 때(음식은 치지 않는다)
static func on_craft(kind: String, tier: int) -> void:
	if kind in ["forge", "mojak", "medicine", "capture", "material"]:
		_gain("cls_dosa", _work_rep(tier) * float(cfg().get("cls_dosa", {}).get("craft_ratio", 0.0)))


## 시작 화면에서 보일 한 줄
static func desc(cls: String) -> String:
	var c: Dictionary = cfg().get(cls, {})
	return "" if c.is_empty() else "본업 %s — %s" % [c.get("name", ""), c.get("desc", "")]


## 대시보드 신분 막대에 붙일 한 줄
static func progress_text() -> String:
	return "본업(%s) 이번 장 %d/%d" % [String(cfg().get(GameState.class_id, {}).get("name", "")), int(got()), cap()] if cfg().has(GameState.class_id) else ""
