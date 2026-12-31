class_name NewGamePlusSystem
extends RefCounted
## 제6장 완결·거점 건물 여정 마감 + 혼합형 다회차 계승(NG+):
##  - 추억의 가보("추억의 ○○", legacy_<orig_id>) 생성 (퀘스트 충돌 0)
##  - 업적·답사·발전도·지점 설립 기반 계승 점수 계산 및 8대 특전 해금
##  - user://ngplus_meta.json 영구 저장 · 타이틀 화면에서 새 회차 시작

const META_PATH := "user://ngplus_meta.json"

const FALLBACK_PERKS := [
	{"id": "ng_carry_money", "name": "노잣돈 계승", "cost": 20, "desc": "이전 회차 보유 엽전의 30%(최대 5,000냥)를 지니고 출발합니다."},
	{"id": "ng_cross_relics", "name": "전용 유물 해방", "cost": 25, "desc": "다른 주인공 전용 장비·유물 제한을 풀어 자유롭게 장착합니다."},
	{"id": "ng_knowledge_boost", "name": "선현의 학식", "cost": 20, "desc": "모든 8대 지식 랭크를 +1 올린 채로 여정을 시작합니다."},
	{"id": "ng_start_caravan", "name": "선대 행단 인수", "cost": 25, "desc": "시작부터 짐꾼 행렬(행단 1단계 · 적재 +20)을 갖추고 출발합니다."},
	{"id": "ng_bond_charm", "name": "인연의 향낭", "cost": 15, "desc": "동료 친밀도 획득량이 +25% 증가합니다."},
	{"id": "ng_trade_license", "name": "어용 상권 허가", "cost": 20, "desc": "상점 매입 −5%, 매도 +5% 교역 우대를 받습니다."},
	{"id": "ng_veteran", "name": "백전의 몸", "cost": 20, "desc": "체력과 방어가 오른 채로 시작합니다. 어사와 도사에게 더 크게 듭니다.",
		"stats": {"default": {"hp": 5}, "cls_eosa": {"hp": 20, "atk": 1, "def": 3}, "cls_dosa": {"hp": 20, "def": 4}}},
	{"id": "ng_workshop", "name": "장인의 손때", "cost": 20, "desc": "제작 재료가 덜 들고 덤과 품질이 늘어납니다. 도사에게 더 크게 듭니다.",
		"passive": {"default": {"craft_material_discount": 0.05, "craft_double_bonus": 0.08, "craft_quality_bonus": 0.05},
			"cls_dosa": {"craft_material_discount": 0.07, "craft_double_bonus": 0.15, "craft_quality_bonus": 0.1}}},
]
## 추억의 가보(은퇴 때 지정한 장비 1점)는 특전 점수 없이 항상 지니고 시작한다. 거점 단계·발전도는 회차를 넘어 남고(HomesteadDepot),
## 은퇴 때 남긴 장비는 거점의 택배로 받아온다.


const QUICK_META_PATH := "user://ngplus_meta_test.json"


## 빠른 테스트의 여정 마감은 실제 회차 기록을 건드리지 않는다
static func meta_path() -> String:
	return QUICK_META_PATH if QuickStart.on() or DemoMode.on() else META_PATH


static func has_ng_meta() -> bool:
	return FileAccess.file_exists(meta_path())


static func load_meta() -> Dictionary:
	if not has_ng_meta():
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(meta_path()))
	return parsed if typeof(parsed) == TYPE_DICTIONARY else {}


static func save_meta(meta: Dictionary) -> bool:
	var f := FileAccess.open(meta_path(), FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(meta, "\t"))
	return true


static func perks() -> Array:
	var cfg: Array = DataDB.overview.get("ngplus", {}).get("perks", [])
	return cfg if not cfg.is_empty() else FALLBACK_PERKS


static func perk_cost(pid: String) -> int:
	for p in perks():
		if String(p.get("id", "")) == pid:
			return int(p.get("cost", 20))
	return 999


## 켜진 특전이 이 주인공에게 주는 값의 합. block = "stats"(체력·공격·방어) 또는 "passive"(직업 고유 효과에 더함)
static func perk_values(block: String) -> Dictionary:
	var out := {}
	if GameState.ng_perks.is_empty():
		return out
	for p in perks():
		if not (String(p["id"]) in GameState.ng_perks) or not p.has(block):
			continue
		var row: Dictionary = p[block].get(GameState.class_id, p[block].get("default", {}))
		for k in row:
			out[k] = float(out.get(k, 0.0)) + float(row[k])
	return out


static func can_retire_here() -> String:
	var gs := GameState
	EventSystem.check_true_ending()
	if bool(gs.flags.get("ng_retired", false)):
		return "이미 이번 회차의 계승 정산을 완료했습니다."
	if not OutpostSystem.at_home():
		return "거점 건물에서만 여정을 마감하고 다음 회차로 넘길 수 있습니다."
	if not (gs.ending_seen or bool(gs.flags.get("ch6_completed", false))):
		return "제6장 진엔딩 또는 주요 장정을 완결한 뒤 여정을 마감할 수 있습니다."
	return ""


static func calc_legacy_points() -> Dictionary:
	var gs := GameState
	var bk := []
	var total := 0
	var ch6 := 40 if bool(gs.flags.get("ch6_completed", false)) else (25 if gs.ending_seen else 0)
	if ch6 > 0:
		total += ch6
		bk.append("대장정 완결 +%d점" % ch6)
	var her_pts := gs.heritage_state.size()
	if her_pts > 0:
		total += her_pts
		bk.append("유산 답사 %d종 +%d점" % [gs.heritage_state.size(), her_pts])
	var hid_pts := gs.discovered.size() * 2
	if hid_pts > 0:
		total += hid_pts
		bk.append("은닉지 개방 %d곳 +%d점" % [gs.discovered.size(), hid_pts])
	var rnk_pts := gs.rank * 5
	total += rnk_pts
	bk.append("신분 Rank %d +%d점" % [gs.rank, rnk_pts])
	var dev_sum := 0
	for v in gs.town_dev.values():
		dev_sum += int(v)
	if dev_sum > 0:
		total += dev_sum * 2
		bk.append("도시 발전 합산 %d단계 +%d점" % [dev_sum, dev_sum * 2])
	var awk_pts := gs.awakened_companions.size() * 3
	if awk_pts > 0:
		total += awk_pts
		bk.append("동료 인연 각성 %d명 +%d점" % [gs.awakened_companions.size(), awk_pts])
	var br_pts := gs.branches.size() * 4
	if br_pts > 0:
		total += br_pts
		bk.append("객주 지점 %d곳 +%d점" % [gs.branches.size(), br_pts])
	var mon_pts := mini(20, int(gs.money / 1000) * 2)
	if mon_pts > 0:
		total += mon_pts
		bk.append("보유 재화 +%d점" % mon_pts)
	return {"total": total, "breakdown": bk}


static func sanitize_heirloom(raw: Variant) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY:
		return {}
	var h: Dictionary = raw
	var hid := DataDB.base_id(String(h.get("id", "")).strip_edges())  # 개체 번호(#N)는 회차를 넘지 않는다
	var sl := String(h.get("slot", "")).strip_edges()
	if not hid.begins_with("legacy_") or "/" in hid or "\\" in hid or ".." in hid:
		return {}
	if not (sl in ["weapon", "armor", "shoes", "accessory"]):
		return {}
	var icon := String(h.get("icon", "")).strip_edges()
	if "/" in icon or "\\" in icon or ".." in icon:
		icon = ""
	var stats := {}
	if typeof(h.get("stats", {})) == TYPE_DICTIONARY:
		for k in (h["stats"] as Dictionary).keys():
			var ks := String(k)
			if typeof(h["stats"][k]) in [TYPE_INT, TYPE_FLOAT]:
				stats[ks] = float(h["stats"][k])
	var clean := {
		"id": hid,
		"name": String(h.get("name", "추억의 가보")),
		"_sheet": "02_equipment.json:items",
		"slot": sl,
		"icon": icon,
		"tier": clampi(int(h.get("tier", 1)), 1, 5),
		"stats": stats,
		"class_restriction": [],
		"min_rank": 1,
		"is_heirloom": true,
		"weight": clampf(float(h.get("weight", 1.0)), 0.0, 50.0),
		"desc": String(h.get("desc", "이전 회차 여정에서 물려받은 가보입니다.")),
		"legacy_origin": String(h.get("legacy_origin", "")),
	}
	for opt_k in ["element", "affinity", "passive_skill"]:
		if h.has(opt_k) and typeof(h[opt_k]) == TYPE_STRING:
			clean[opt_k] = String(h[opt_k])
	if h.has("affinity_bonus") and typeof(h["affinity_bonus"]) in [TYPE_INT, TYPE_FLOAT]:
		clean["affinity_bonus"] = float(h["affinity_bonus"])
	if h.has("granted_skills") and typeof(h["granted_skills"]) == TYPE_ARRAY:
		clean["granted_skills"] = (h["granted_skills"] as Array).duplicate(true)
	if h.has("req_knowledge") and typeof(h["req_knowledge"]) == TYPE_DICTIONARY:
		clean["req_knowledge"] = (h["req_knowledge"] as Dictionary).duplicate(true)
	return clean


static func create_heirloom(orig_item_id: String) -> Dictionary:
	var orig := DataDB.get_row(orig_item_id)
	if orig.is_empty():
		return {}
	var sl := String(orig.get("slot", ""))
	if not (sl in ["weapon", "armor", "shoes", "accessory"]):
		return {}
	var already_legacy := orig_item_id.begins_with("legacy_")
	var upg := 0 if already_legacy else int(GameState.item_upgrades.get(orig_item_id, 0))
	var upg_mult := 1.0 + 0.10 * float(upg)
	var base_stats: Dictionary = orig.get("stats", {})
	var new_stats := {}
	for k in base_stats.keys():
		var ks := String(k)
		var v := float(base_stats[k])
		if ks in ["hp", "atk", "def", "res", "spd"]:
			v = round(v * upg_mult) if ks != "res" else snappedf(v * upg_mult, 0.01)
		new_stats[ks] = v
	var orig_name := DataDB.display_name(orig_item_id)
	var clean_name := orig_name if orig_name.begins_with("추억의 ") else "추억의 %s" % orig_name
	var row := {
		"id": DataDB.base_id(orig_item_id) if already_legacy else ("legacy_" + DataDB.base_id(orig_item_id)),
		"name": clean_name,
		"_sheet": "02_equipment.json:items",
		"slot": sl,
		"icon": String(orig.get("icon", "")),
		"tier": int(orig.get("tier", 1)),
		"stats": new_stats,
		"class_restriction": [],
		"min_rank": 1,
		"is_heirloom": true,
		"weight": float(orig.get("weight", 1.0)),
		"desc": "이전 회차 여정에서 물려받은 가보입니다. (%s +%d강 승계)" % [orig_name, upg],
		"legacy_origin": String(orig.get("legacy_origin", DataDB.base_id(orig_item_id))),
	}
	for opt_k in ["element", "affinity", "affinity_bonus", "passive_skill", "granted_skills", "req_knowledge"]:
		if orig.has(opt_k):
			row[opt_k] = orig[opt_k].duplicate(true) if typeof(orig[opt_k]) in [TYPE_ARRAY, TYPE_DICTIONARY] else orig[opt_k]
	return sanitize_heirloom(row)


static func eligible_heirlooms() -> Array:
	var gs := GameState
	var seen := {}
	var out := []
	for slot in ["weapon", "armor", "shoes", "acc1", "acc2", "acc3"]:
		var eid := String(gs.equipped.get(slot, ""))
		if eid != "" and not seen.has(eid):
			var r := DataDB.get_row(eid)
			if String(r.get("slot", "")) in ["weapon", "armor", "shoes", "accessory"]:
				seen[eid] = true
				out.append(eid)
	for raw_id in gs.inventory.keys():
		var sid := String(raw_id)
		if int(gs.inventory[raw_id]) <= 0 or seen.has(sid):
			continue
		var r2 := DataDB.get_row(sid)
		if DataDB.sheet_of(sid) in ["02_equipment.json:items", "16_mojak_gear.json:mojak"] and String(r2.get("slot", "")) in ["weapon", "armor", "shoes", "accessory"]:
			seen[sid] = true
			out.append(sid)
	return out


static func retire_to_ngplus(heirloom_item_id: String = "") -> Dictionary:
	var gs := GameState
	EventSystem.check_true_ending()
	var meta := load_meta()
	if bool(gs.flags.get("ng_retired", false)):
		return meta
	var prev_pts := int(meta.get("legacy_points", 0))
	var calc := calc_legacy_points()
	var gained := int(calc["total"])
	var cycles := int(meta.get("cycles_cleared", 0)) + 1
	var cleared_raw = meta.get("cleared_heroes", [])
	var cleared: Array = cleared_raw.duplicate() if typeof(cleared_raw) == TYPE_ARRAY else []
	var tag := gs.scenario_id if gs.scenario_id != "" else gs.class_id
	if tag != "" and not (tag in cleared):
		cleared.append(tag)
	var heirloom: Dictionary = create_heirloom(heirloom_item_id) if heirloom_item_id != "" else sanitize_heirloom(meta.get("heirloom", {}))
	meta["cycles_cleared"] = cycles
	meta["legacy_points"] = maxi(prev_pts, gained) if cycles == 1 else (prev_pts + gained)
	meta["last_points"] = gained
	meta["last_breakdown"] = calc["breakdown"]
	meta["saved_money"] = gs.money
	meta["cleared_heroes"] = cleared
	if not heirloom.is_empty():
		meta["heirloom"] = heirloom
	HomesteadDepot.record_home(meta)
	HomesteadDepot.store_from_run(meta, heirloom_item_id)
	gs.flags["ng_retired"] = true
	if SaveSystem.has_save():
		var saved := SaveSystem._read_valid(SaveSystem.save_path())
		if saved.is_empty():  # 본 파일이 없거나 깨졌으면 불러오기와 똑같이 백업을 본다
			saved = SaveSystem._read_valid(SaveSystem.backup_path())
		if not saved.is_empty():
			var sf: Dictionary = saved.get("flags", {}) if typeof(saved.get("flags", {})) == TYPE_DICTIONARY else {}
			sf["ng_retired"] = true
			saved["flags"] = sf
			if SaveSystem.validate(saved) == "":
				SaveSystem._write_safely(JSON.stringify(saved, "\t"))
	save_meta(meta)
	return meta


static func start_ng_plus(cls: String, scenario: String, chosen_perks: Array) -> String:
	var meta := load_meta()
	if meta.is_empty():
		return "이전 회차 완결 기록이 없습니다."
	var budget := int(meta.get("legacy_points", 0))
	var cost := 0
	for pid in chosen_perks:
		cost += perk_cost(String(pid))
	if cost > budget:
		return "계승 점수가 부족합니다 (%d / %d점)" % [cost, budget]
	var gs := GameState
	var quick := QuickStart.on()
	gs.new_game(cls, scenario)
	QuickStart.set_on(quick)
	gs.ng_cycle = int(meta.get("cycles_cleared", 1)) + 1
	gs.ng_perks = chosen_perks.duplicate()
	if "ng_carry_money" in gs.ng_perks:
		var bonus_m := mini(5000, int(round(float(meta.get("saved_money", 0)) * 0.30)))
		if bonus_m > 0:
			gs.add_money(bonus_m)
	if "ng_knowledge_boost" in gs.ng_perks:
		var mx := int(DataDB.classes_doc.get("knowledge", {}).get("max", 10))
		for k in gs.KNOWLEDGE_KEYS:
			gs.knowledge[k] = mini(mx, int(gs.knowledge.get(k, 0)) + 1)
	if "ng_start_caravan" in gs.ng_perks:
		gs.caravan_level = maxi(gs.caravan_level, 1)
	gs.hp = gs.hp_max()  # [백전의 몸] 늘어난 체력까지 채우고 떠난다
	var h: Dictionary = sanitize_heirloom(meta.get("heirloom", {}))
	if not h.is_empty():  # 은퇴 때 지정한 가보 1점은 점수 없이 가져온다
		var hid := String(h["id"])
		gs.legacy_items[hid] = h.duplicate(true)
		gs.add_item(hid, 1)
		gs.note("【가보 계승】 %s" % String(h["name"]))
	gs.note("【제%d회차 여정 시작】 특전 %d종 적용 · 보유 점수 %d점" % [gs.ng_cycle, gs.ng_perks.size(), budget])
	gs.stats_changed.emit()
	return ""
