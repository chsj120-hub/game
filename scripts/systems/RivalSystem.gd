class_name RivalSystem
extends RefCounted
## 경쟁자: 청부·시세·사건에 이름을 붙이고, 내 터가 약한 고장에서는 장날마다 아직 맡지 않은 청부 하나를 가져간다.
## 본편·유산·인연 이야기와 이미 맡은 일은 건드리지 않는다. 자료는 data/32_rivals.json

const TURF_NAMES := {"cls_merchant": "상권", "cls_eosa": "관아의 신임", "cls_dosa": "민심"}


static func doc() -> Dictionary:
	return DataDB.docs.get("32_rivals.json", {})


## 신분 2 이상이고 거점이 열린 뒤부터
static func active() -> bool:
	return GameState.rank >= 2 and bool(GameState.flags.get("homestead_open", false))


## 이 일을 두고 겨루는 이들의 이름. kind = 청부 종류("" = 장사)
static func name_for(kind: String, region: String) -> String:
	var d := doc()
	var group := String(d.get("kinds", {}).get(kind, "trade"))
	if group == "trade":
		var guild := String(d.get("guilds", {}).get(region, ""))
		return guild if guild != "" else "%s 객주들" % DataDB.display_name(region)
	return String(d.get("groups", {}).get(group, "이웃 고을 사람들"))


static func turf_name() -> String:
	return String(TURF_NAMES.get(GameState.class_id, "내 터"))


## 내 터 0~100: 도시 발전도 40 + 객주 지점 20 + 도 명성 25 + 마친 청부 15
static func turf(region: String) -> int:
	var gs := GameState
	var w: Dictionary = doc().get("turf", {})
	var dev := 0
	for nid in gs.town_dev.keys():
		if DataDB.region_of_node(String(nid)) == region:
			dev += int(gs.town_dev[nid])
	var branch: bool = gs.branches.keys().any(func(n): return DataDB.region_of_node(String(n)) == region)
	var pv := Balance.province_of_region(region)
	var need := maxi(1, Balance.standing_required(pv, 5))
	var rep := float(gs.province_rep.get(pv.get("id", ""), 0)) / need
	var jobs := float(gs.flags.get("jobs_done", {}).get(region, 0)) / float(w.get("jobs_full", 10))
	return int(round(40.0 * minf(1.0, dev / float(w.get("dev_full", 8))) + (20.0 if branch else 0.0) + 25.0 * minf(1.0, rep) + 15.0 * minf(1.0, jobs)))


## 터가 단단한가(60 이상이거나 고장 도장 네 개)
static func secure(region: String) -> bool:
	return turf(region) >= 60 or RegionStamps.earned(region) >= 4


static func on_job_done(region: String) -> void:
	var done: Dictionary = GameState.flags.get("jobs_done", {})
	done[region] = int(done.get(region, 0)) + 1
	GameState.flags["jobs_done"] = done


## 기한을 넘긴 청부: 누가 대신했는지 알린다. 더 잃는 것은 없다
static func expired_line(job: Dictionary) -> String:
	var who := name_for(String(job.get("kind", "")), String(job.get("region", GameState.current_region)))
	var lines: Dictionary = doc().get("expired", {})
	var t := String(lines.get(String(job.get("kind", "")), lines.get("", "%s 먼저 일을 마쳤습니다.")))
	return t % iga(who)


static func daily(_d: int) -> void:
	if not active():
		return
	var gs := GameState
	var cyc := TradeSystem.market_cycle_id()
	if int(gs.flags.get("rival_cycle", -1)) == cyc:
		return
	var first: bool = not gs.flags.has("rival_cycle")
	gs.flags["rival_cycle"] = cyc
	if first:
		return
	# 소문으로 알려 둔 일부터: 아직 맡지 않았으면 가져간다
	var marked := String(gs.flags.get("rival_eye", ""))
	gs.flags.erase("rival_eye")
	for c in gs.board_commissions:
		if marked != "" and String(c.get("id", "")) == marked and _open(c):
			_take(c)
			return
	var open: Array = gs.board_commissions.filter(func(c): return _open(c) and not secure(String(c.get("region", ""))))
	if open.is_empty():
		return
	var pick: Dictionary = open[gs.rng.randi_range(0, open.size() - 1)]
	if turf(String(pick["region"])) < 30:
		_take(pick)
	elif gs.rng.randf() < float(doc().get("mid_chance", 0.5)):
		gs.flags["rival_eye"] = String(pick["id"])
		gs.note("【소문】 %s 「%s」 일을 눈여겨본다고 합니다. 다음 장날 전에 맡으면 내 일이 됩니다." % [iga(name_for(String(pick["kind"]), String(pick["region"]))), String(pick["title"])])


static func _open(c: Dictionary) -> bool:
	return not bool(c.get("accepted", false)) and not bool(c.get("done", false)) and int(c.get("expire", 0)) > GameState.day()


static func _take(c: Dictionary) -> void:
	var gs := GameState
	gs.board_commissions.erase(c)
	var reg := String(c["region"])
	gs.note("【겨루는 이들】 %s 게시판의 「%s」 일을 %s 먼저 맡아 갔습니다. (%s의 %s %d/100)" % [DataDB.display_name(reg), String(c["title"]), iga(name_for(String(c["kind"]), reg)), DataDB.display_name(reg), turf_name(), turf(reg)])


## 이번 장 시세가 움직인 까닭
static func boom_reason(boom: Dictionary) -> String:
	var reg := String(boom.get("region", "*"))
	var who := name_for("", reg) if reg != "*" else "팔도 객주들"
	var up := float(boom.get("sell_mult", 1.0)) >= 1.0
	return "%s 물건을 %s." % [iga(who), "거두어들여 값이 올랐다" if up else "많이 풀어 값이 내렸다"]


## 버려 둔 사건을 대신 푼 이들(본편은 "")
static func court_line(eid: String) -> String:
	if eid.begins_with("ev_main") or not active():
		return ""
	var pool: Array = doc().get("court", [])
	return "" if pool.is_empty() else String(pool[absi(hash(eid)) % pool.size()])


## 받침에 맞춘 이/가
static func iga(w: String) -> String:
	var c := w.unicode_at(w.length() - 1) if w != "" else 0
	return w + ("이" if c >= 0xAC00 and c <= 0xD7A3 and (c - 0xAC00) % 28 > 0 else "가")