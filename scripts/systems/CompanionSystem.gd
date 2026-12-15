class_name CompanionSystem
extends RefCounted
## 완전판 8장: 파티 3인 · 객주 막사 보관함(10→30슬롯) · 사농공상 파견 · 중복 포획 스택 승급(1~5성) · 동행 일급


static func _bc() -> Dictionary:
	return DataDB.overview.get("barracks", {})


static func barracks_slots() -> int:
	var b := _bc()
	var slots := int(b.get("base_slots", 10)) + 10  # 기본 20슬롯(78동료 체계 대응, 월 유지비로 인원 조절)
	slots += int(b.get("rank_bonus", {}).get(str(GameState.rank), 0)) * 2
	var best_dev := 0  # 감영 발전 단계 중 최고치만 막사 확장에 반영(주 지출처 = 감영)
	for p in DataDB.overview.get("provinces", []):
		best_dev = maxi(best_dev, int(GameState.town_dev.get(String(p["capital"]), 0)))
	slots += best_dev * 4
	return mini(slots, maxi(80, int(b.get("max_slots", 80))))


static func party_spirit_count() -> int:
	var n := 0
	for cid in GameState.party:
		if is_spirit(String(cid)):
			n += 1
	return n


static func daily_wage_of(cid: String) -> int:
	if is_spirit(cid):
		return 0
	var info: Dictionary = GameState.companions.get(cid, {})
	if info.get("captured", false):
		var up: Dictionary = DataDB.get_row(cid).get("capture_profile", {}).get("companion_bonuses", {}).get("upkeep", {})
		return int(up.get("cost", 0))
	return Balance.wage_per_day(tier_of(cid))


## 막사 대기 동료 월(30일) 유지비: 영령·신령은 0냥, 필멸자·포획 동료는 일급의 4일치/월
static func monthly_barracks_upkeep(cid: String) -> int:
	if is_spirit(cid):
		return 0
	return daily_wage_of(cid) * 4


static func total_monthly_barracks_upkeep() -> int:
	var tot := 0
	for cid in GameState.barracks:
		tot += monthly_barracks_upkeep(String(cid))
	return tot


# ================================================================ 등급 승급(1~3등급 시작 → 승급 퀘스트로 최대 5등급)
## 현재 등급(저장값 우선, 구 세이브는 데이터 tier)
static func tier_of(cid: String) -> int:
	var row := DataDB.get_row(cid)
	return int(GameState.companions.get(cid, {}).get("tier", row.get("start_tier", row.get("tier", 1))))


## 동료 분류: mortal(필멸자) / spirit_hero(고대 영령) / spirit_myth(수호 신령)
static func companion_kind(cid: String) -> String:
	return String(DataDB.get_row(cid).get("companion_kind", "mortal"))


static func is_spirit(cid: String) -> bool:
	return companion_kind(cid) != "mortal"


static func kind_badge(cid: String) -> String:
	match companion_kind(cid):
		"spirit_hero":
			return "[고대 영령]"
		"spirit_myth":
			return "[수호 신령]"
		_:
			return ""


## 화면 표시용: "유교 1 · 사(관찰) 2"
static func knowledge_text(cid: String) -> String:
	var names: Dictionary = DataDB.classes_doc.get("knowledge", {}).get("names", {})
	var parts: Array[String] = []
	var know := knowledge_of(cid)
	for k in know.keys():
		if int(know[k]) > 0:
			parts.append("%s %d" % [names.get(k, k), int(know[k])])
	return " · ".join(parts) if not parts.is_empty() else "없음"


## 지식 가산 = 시작 knowledge_add + knowledge_per_promotion × (현재 등급 − 시작 등급)  → 지식 합 = 현재 등급
static func knowledge_of(cid: String) -> Dictionary:
	var row := DataDB.get_row(cid)
	var out: Dictionary = row.get("knowledge_add", row.get("capture_profile", {}).get("companion_bonuses", {}).get("knowledge_add", {})).duplicate()
	var ups := tier_of(cid) - int(row.get("start_tier", row.get("tier", 1)))
	var per: Dictionary = row.get("knowledge_per_promotion", {})
	for k in per.keys():
		out[k] = int(out.get(k, 0)) + int(per[k]) * maxi(0, ups)
	return out


## 다음 승급 퀘스트(없으면 {})
static func next_promotion(cid: String) -> Dictionary:
	var t := tier_of(cid) + 1
	for q in DataDB.get_row(cid).get("promotion", []):
		if int(q["tier"]) == t:
			return q
	return {}


## 승급 등급별 필요 친밀도 (00_overview.companion_promotion.bond_req)
static func required_bond_for_tier(tier: int) -> int:
	var br: Dictionary = _bc().get("bond_req", DataDB.overview.get("companion_promotion", {}).get("bond_req", {}))
	var fallback := {2: 20, 3: 40, 4: 60, 5: 85}
	return int(br.get(str(tier), fallback.get(tier, 20)))


## 승급 퀘스트 수락 조건(빈 문자열 = 가능): 신분 Rank ≥ t · 동행 · 친밀도 ≥ 요구치 · 대표 지식 ≥ t · 시작 장소(트리거 노드)에 있음
static func promotion_lock(cid: String, q: Dictionary) -> String:
	var gs := GameState
	if gs.rank < int(q.get("min_rank", q["tier"])):
		return "Rank %d 필요" % int(q.get("min_rank", q["tier"]))
	var req: Dictionary = q.get("requires", {})
	if req.get("in_party", false) and not (cid in gs.party):
		return "%s 동행 필요" % DataDB.display_name(cid)
	var need_bond := required_bond_for_tier(int(q["tier"]))
	if bond_of(cid) < need_bond:
		return "친밀도 %d 필요 (현재 %d)" % [need_bond, bond_of(cid)]
	var pk := gs.party_knowledge()
	for k in req.get("knowledge", {}).keys():
		if int(pk.get(k, 0)) < int(req["knowledge"][k]):
			return "%s 지식 %d 필요" % [String(DataDB.classes_doc.get("knowledge", {}).get("names", {}).get(k, k)), int(req["knowledge"][k])]
	if gs.current_node != String(q.get("trigger_node", "")):
		return "시작 장소: %s" % DataDB.display_name(String(q.get("trigger_node", "")))
	return ""


static func promote(cid: String, tier: int) -> void:
	var gs := GameState
	if not gs.companions.has(cid):
		return
	var info: Dictionary = gs.companions[cid]
	info["tier"] = clampi(tier, tier_of(cid), int(DataDB.get_row(cid).get("max_tier", 5)))
	var m := Balance.companion_skill_mult(int(info["tier"]), int(info.get("star", 1)))
	gs.note("%s %d등급 승급! 스킬 숙련 ×%.2f · 지식 %s" % [DataDB.display_name(cid), int(info["tier"]), m, knowledge_text(cid)])
	gs.stats_changed.emit()


static func add_companion(cid: String, captured: bool) -> void:
	var gs := GameState
	var row := DataDB.get_row(cid)
	if gs.companions.has(cid):
		# 중복 포획 → 카드 스택 흡수, dupes_to_upgrade 마다 1성 승급
		var info: Dictionary = gs.companions[cid]
		info["dupes"] = int(info.get("dupes", 0)) + 1
		var need := int(row.get("capture_profile", {}).get("dupes_to_upgrade", 2))
		if int(info["dupes"]) >= need and int(info.get("star", 1)) < int(_bc().get("max_star", 5)):
			info["dupes"] = 0
			info["star"] = int(info.get("star", 1)) + 1
			gs.note("%s ★%d 승급!" % [row.get("name", cid), info["star"]])
		else:
			gs.note("%s 중복 — 스택 %d/%d" % [row.get("name", cid), info["dupes"], need])
		gs.stats_changed.emit()
		return
	gs.companions[cid] = {"star": 1, "dupes": 0, "captured": captured, "tier": int(row.get("start_tier", row.get("tier", 1))), "bond": 0}
	var spirit_blocked := is_spirit(cid) and party_spirit_count() >= 1
	if gs.party.size() < GameState.MAX_PARTY and not spirit_blocked:
		gs.party.append(cid)
		gs.note("동료 합류: %s" % row.get("name", cid))
	elif gs.barracks.size() < barracks_slots():
		gs.barracks.append(cid)
		if spirit_blocked:
			gs.note("%s — 일행에는 영령·신령을 1명까지만 동행할 수 있어 막사로 모셨습니다." % row.get("name", cid))
		else:
			gs.note("%s — 파티가 가득 차 객주 막사로 보냈습니다." % row.get("name", cid))
	else:
		gs.note("막사가 가득 찼습니다(%d슬롯). %s 은(는) 합류하지 못했습니다." % [barracks_slots(), row.get("name", cid)])
		gs.companions.erase(cid)
	gs.codex_add(cid, String(row.get("lore_tag", "창작")))
	gs.stats_changed.emit()


static func can_use_barracks() -> bool:
	var n := GameState.current_node
	return DataDB.node_has(n, "gaekju") or DataDB.node_has(n, "jumak") or DataDB.node_has(n, "drill")


## 파티 ↔ 막사 이동 (객주·주막에서만)
static func to_barracks(cid: String) -> String:
	var gs := GameState
	if not can_use_barracks():
		return "객주·주막·병영에서만 가능"
	if gs.barracks.size() >= barracks_slots():
		return "막사 슬롯 부족"
	gs.party.erase(cid)
	gs.barracks.append(cid)
	gs.stats_changed.emit()
	return ""


static func to_party(cid: String) -> String:
	var gs := GameState
	if not can_use_barracks():
		return "객주·주막·병영에서만 가능"
	if gs.party.size() >= GameState.MAX_PARTY:
		return "파티 3인 가득 참"
	if is_spirit(cid) and party_spirit_count() >= 1:
		return "일행에는 영령·신령을 최대 1명까지만 동행할 수 있습니다."
	OutpostSystem.settle_due()
	if gs.dispatch.has(cid):
		return "파견 중입니다 (%s)" % OutpostSystem.status_text(cid)
	gs.barracks.erase(cid)
	gs.party.append(cid)
	gs.stats_changed.emit()
	return ""


## 동료 해고(등급·친밀도·각성 초기화, 재영입 시 처음 영입 퀘스트부터 다시 시작)
static func dismiss_companion(cid: String) -> String:
	var gs := GameState
	if not gs.companions.has(cid):
		return "보유하지 않은 동료입니다."
	OutpostSystem.settle_due()
	if gs.dispatch.has(cid):
		return "파견 중인 동료는 복귀 후 해고할 수 있습니다."
	var nm := DataDB.display_name(cid)
	var row := DataDB.get_row(cid)
	gs.party.erase(cid)
	gs.barracks.erase(cid)
	gs.companions.erase(cid)
	gs.awakened_companions.erase(cid)
	gs.companion_active_skill.erase(cid)
	for post in gs.expedition_posts.keys():
		if String(gs.expedition_posts[post]) == cid:
			gs.expedition_posts.erase(post)
	# 영입·인연·승급 퀘스트 이력 초기화 → 재영입 시 1단계부터 다시 진행
	var reset_qids := ["q_" + cid]
	var bq_id := String(row.get("bond_quest", {}).get("id", ""))
	if bq_id != "":
		reset_qids.append(bq_id)
	for pq in row.get("promotion", []):
		var pid := String(pq.get("id", ""))
		if pid != "":
			reset_qids.append(pid)
	for qid in reset_qids:
		gs.completed_quests.erase(qid)
		gs.active_quests.erase(qid)
		gs.unlocked_quests.erase(qid)
		if gs.tracked_quest_id == qid:
			gs.tracked_quest_id = ""
	gs.note("【동료 해고】 %s 동료를 해고했습니다. (등급·친밀도 초기화 — 영입 퀘스트로 재영입 가능)" % nm)
	gs.stats_changed.emit()
	return ""


## 거점 파견소로 파견 (days: 7 또는 30). 상세는 OutpostSystem
static func send_dispatch(cid: String, dtype: String, days: int = 7) -> String:
	return OutpostSystem.send(cid, dtype, days)


## 일일 처리: 동행 일급 / 막사 월 유지비(30일마다, 영령 0냥) / 파견 정산
static func daily(d: int) -> void:
	var gs := GameState
	var wage := 0
	for cid in gs.party:
		wage += daily_wage_of(String(cid))
	if wage > 0:
		if gs.money >= wage:
			gs.money -= wage
		else:
			gs.note("일급 %d냥을 치르지 못해 동료들의 사기가 떨어집니다." % wage)
	if d > 1 and (d % 30) == 0 and int(gs.flags.get("last_barracks_pay_day", 0)) != d:
		gs.flags["last_barracks_pay_day"] = d
		var m_upkeep := total_monthly_barracks_upkeep()
		if m_upkeep > 0:
			var mortal_cnt := 0
			for bcid in gs.barracks:
				if not is_spirit(String(bcid)):
					mortal_cnt += 1
			if gs.money >= m_upkeep:
				gs.money -= m_upkeep
				gs.note("【막사 월 유지비】 대기 동료 %d명 정산 −%d냥 (영령·신령 면제)" % [mortal_cnt, m_upkeep])
			else:
				for bcid in gs.barracks:
					if not is_spirit(String(bcid)) and gs.companions.has(bcid):
						gs.companions[bcid]["bond"] = maxi(0, int(gs.companions[bcid].get("bond", 0)) - 3)
				gs.note("【막사 유지비 미납】 월 유지비 %d냥 부족 — 막사 동료 친밀도가 떨어졌습니다. 불필요한 인원은 해고해 조절하세요." % m_upkeep)
	OutpostSystem.settle_due()
	gs.stats_changed.emit()


## 포획 성공 → 계통별 후처리(고용비) 후 동료화
static func on_captured(enemy_id: String, tool_row: Dictionary) -> void:
	var m: Dictionary = DataDB.overview.get("capture", {}).get("methods", {}).get(String(tool_row.get("family", "")), {})
	if m.has("hire_fee_per_tier"):
		var fee := int(m["hire_fee_per_tier"]) * int(DataDB.get_row(enemy_id).get("tier", 1))
		GameState.money = maxi(0, GameState.money - fee)
		GameState.note("고용 계약금 %d냥" % fee)
	add_companion(enemy_id, true)


## 포획 보너스: 지식(해당 계통 학식) + 클래스 + 미끼 + 답사록
static func capture_bonus(tool_row: Dictionary) -> float:
	var gs := GameState
	var c: Dictionary = DataDB.overview.get("capture", {})
	var fam := String(tool_row.get("family", ""))
	var k: String = {"yu": "yu", "bul": "bul", "seon": "seon", "mu": "sa"}.get(fam, "sa")
	var b := float(c.get("knowledge_bonus_per_rank", 0.03)) * int(gs.party_knowledge().get(k, 0))
	b += float(gs.buff_totals().get("capture_rate", 0.0))
	if fam == "seon":
		b += float(gs.class_passive().get("seal_capture_bonus", 0.0))
	if fam == "mu" and gs.has_item("item_bait"):
		b += float(c.get("methods", {}).get("mu", {}).get("bait_bonus", 0.2))
	return b


# ================================================================ 행단 5직책 & 친밀도(bond)
const POSTS := {
	"guide": {"name": "길잡이", "desc": "이동 속도·은닉지 탐색", "stats": {"speed_mult": 0.08}},
	"steward": {"name": "행수", "desc": "매매 흥정·짐 무게", "stats": {"buy_discount": 0.04, "sell_bonus": 0.05, "carry_bonus": 8.0}},
	"medic": {"name": "의원", "desc": "피로 경감·야영 회복", "stats": {"fatigue_reduce": 0.10, "camp_recover": 8.0}},
	"guard": {"name": "호위", "desc": "노상 조우 감소", "stats": {"encounter_reduce": 0.15}},
	"chronicler": {"name": "기록관", "desc": "답사 명성·지식 경험치", "stats": {"heritage_rep": 0.08, "knowledge_xp": 0.10}},
}


const BOATMAN_IDS := ["cp_c28", "cp_c48"]


static func post_match(cid: String, post: String) -> bool:
	var row := DataDB.get_row(cid)
	var ka := knowledge_of(cid)
	var fam := String(row.get("family", row.get("yu_bul_seon_type", "")))
	match post:
		"guide": return int(ka.get("sa", 0)) > 0 or int(ka.get("seon", 0)) > 0 or fam == "seon" or cid in BOATMAN_IDS
		"steward": return int(ka.get("sang", 0)) > 0
		"medic": return int(ka.get("nong", 0)) > 0 or int(ka.get("bul", 0)) > 0
		"guard": return int(row.get("carry_bonus", 0)) >= 6 or fam == "bul" or int(ka.get("bul", 0)) > 0
		"chronicler": return int(ka.get("yu", 0)) > 0 or int(ka.get("sa", 0)) > 0 or fam == "yu"
	return false


static func assign_post(post: String, cid: String) -> String:
	if not POSTS.has(post):
		return "알 수 없는 직책"
	var gs := GameState
	if not gs.companions.has(cid):
		return "보유하지 않은 동료"
	if gs.dispatch.has(cid):
		return "파견 중인 동료는 직책을 맡을 수 없습니다"
	for p in gs.expedition_posts.keys():
		if String(gs.expedition_posts[p]) == cid:
			gs.expedition_posts.erase(p)
	gs.expedition_posts[post] = cid
	var match_tag := " (적합 ×1.5)" if post_match(cid, post) else ""
	gs.note("행단 배치: %s → %s%s" % [DataDB.display_name(cid), String(POSTS[post]["name"]), match_tag])
	gs.stats_changed.emit()
	return ""


static func clear_post(post: String) -> void:
	if GameState.expedition_posts.erase(post):
		GameState.stats_changed.emit()


static func bond_of(cid: String) -> int:
	return int(GameState.companions.get(cid, {}).get("bond", 0))


static func add_bond(cid: String, delta: int, reason: String = "") -> int:
	var gs := GameState
	if not gs.companions.has(cid) or delta == 0:
		return 0
	var gain := delta
	if gain > 0:
		var perk_b := 0.25 if ("ng_bond_charm" in gs.ng_perks) else 0.0
		gain = maxi(1, int(round(float(gain) * (1.0 + gs.life_effect("ye", "bond_gain_pct") + perk_b))))
	var info: Dictionary = gs.companions[cid]
	var prev := int(info.get("bond", 0))
	var cap := bond_cap(cid)
	var nxt := clampi(prev + gain, 0, cap)
	info["bond"] = nxt
	if prev < 50 and nxt == 50 and not is_awakened(cid):
		gs.note("【인연 각성 해금】 %s 친밀도 50 도달! 퀘스트 장부에서 전용 인연 퀘스트를 수락할 수 있습니다." % DataDB.display_name(cid))
	for th in [30, 60, 90]:
		if prev < th and nxt >= th:
			gs.note("【동료 인연】 %s 친밀도 %d 달성 (%s)" % [DataDB.display_name(cid), th, reason if reason != "" else "동행"])
	return nxt


static func is_awakened(cid: String) -> bool:
	return GameState.awakened_companions.has(cid)


static func bond_cap(cid: String) -> int:
	if is_awakened(cid):
		return 100
	return int(DataDB.overview.get("companion_promotion", {}).get("bond_cap_before_quest", 50))


static func awaken_companion(cid: String, bonus_bond: int = 25) -> void:
	var gs := GameState
	if not gs.companions.has(cid):
		return
	gs.awakened_companions[cid] = true
	var row := DataDB.get_row(cid)
	var sig_name := String(row.get("signature_item", "전용 유물"))
	var awk_sk := String(row.get("awakened_skill", ""))
	if bonus_bond > 0:
		add_bond(cid, bonus_bond, "전용 인연 각성")
	if awk_sk != "":
		gs.note("【전용 유물 각성】 %s의 「%s」 해방 · 각성 기예 「%s」 개방!" % [DataDB.display_name(cid), sig_name, String(DataDB.skill(awk_sk).get("name", awk_sk))])
	else:
		gs.note("【전용 유물 각성】 %s의 「%s」 진정한 힘이 깨어났습니다!" % [DataDB.display_name(cid), sig_name])
	gs.stats_changed.emit()


static func skills_of(cid: String) -> Array:
	var row := DataDB.get_row(cid)
	var excl: Array = Balance.party_merge().get("exclude_companion_skills", ["sk_basic_strike"])
	var out := []
	for sid in row.get("skills", []):
		var s := String(sid)
		if s != "" and not (s in excl) and not (s in out):
			out.append(s)
	var awk := String(row.get("awakened_skill", ""))
	if awk != "" and is_awakened(cid) and not (awk in out):
		out.append(awk)
	return out


static func selected_skill(cid: String) -> String:
	var avail := skills_of(cid)
	if avail.is_empty():
		return ""
	var cur := String(GameState.companion_active_skill.get(cid, ""))
	return cur if (cur in avail) else String(avail[0])


static func set_selected_skill(cid: String, sid: String) -> String:
	var avail := skills_of(cid)
	if not (sid in avail):
		return "사용할 수 없는 동료 기술입니다."
	GameState.companion_active_skill[cid] = sid
	GameState.note("%s 전투 협공 기술 변경: 「%s」" % [DataDB.display_name(cid), String(DataDB.skill(sid).get("name", sid))])
	GameState.stats_changed.emit()
	return ""


static func bond_quest_of(cid: String) -> Dictionary:
	return DataDB.get_row(cid).get("bond_quest", {})


static func bond_quest_lock(cid: String, q: Dictionary) -> String:
	var gs := GameState
	if is_awakened(cid):
		return "이미 각성을 완료했습니다."
	if not (cid in gs.party):
		return "%s 동행 필요" % DataDB.display_name(cid)
	var need := int(q.get("bond_req", 50))
	if bond_of(cid) < need:
		return "친밀도 %d 필요 (현재 %d)" % [need, bond_of(cid)]
	if gs.current_node != String(q.get("trigger_node", "")):
		return "시작 장소: %s" % DataDB.display_name(String(q.get("trigger_node", "")))
	return ""


static func gift_pref(cid: String) -> String:
	var row := DataDB.get_row(cid)
	var fam := String(row.get("family", row.get("yu_bul_seon_type", "")))
	if fam == "yu":
		return "scholar"
	if fam in ["bul", "seon"]:
		return "spiritual"
	return "artisan"


static func is_gift_item(item_id: String) -> bool:
	var row := DataDB.get_row(item_id)
	if row.is_empty():
		return false
	return String(row.get("kind", "")) == "gift" or item_id.begins_with("flv_") or String(row.get("_sheet", "")) == "03_specialties.json:specialties"


static func gift_bond_preview(cid: String, item_id: String) -> Dictionary:
	var row := DataDB.get_row(item_id)
	var is_ded := String(row.get("kind", "")) == "gift"
	var base := int(row.get("gift_bond", 0))
	if base <= 0:
		base = 10 if item_id.begins_with("flv_") else 6 + int(row.get("tier", 1)) * 3
	if is_ded:
		base = int(round(float(base) * 1.6))  # 전용 선물 품목 보너스 (저가 특산물 남용 역전 해소)
	var tags: Array = row.get("gift_tags", [])
	var pref := gift_pref(cid)
	var matched := (not tags.is_empty()) and (pref in tags)  # 빈 gift_tags 는 중립(×1.0)
	var raw := int(round(float(base) * (1.5 if matched else 1.0)))
	var perk_b := 0.25 if ("ng_bond_charm" in GameState.ng_perks) else 0.0
	var final_gain := maxi(1, int(round(float(raw) * (1.0 + GameState.life_effect("ye", "bond_gain_pct") + perk_b))))
	return {"base": base, "matched": matched, "raw": raw, "final": final_gain}


static func can_gift_here() -> bool:
	return DataDB.node_has(GameState.current_node, "jumak") or DataDB.node_has(GameState.current_node, "gaekju") or DataDB.node_has_archetype(GameState.current_node, "pavilion")


static func give_gift(cid: String, item_id: String, from_camp: bool = false) -> String:
	var gs := GameState
	if not gs.companions.has(cid):
		return "보유하지 않은 동료입니다."
	if gs.dispatch.has(cid):
		return "파견 중인 동료에게는 선물을 줄 수 없습니다."
	if not from_camp and not can_gift_here():
		return "선물은 야영지·주막·객주·누각에서만 건넬 수 있습니다."
	if not is_gift_item(item_id):
		return "선물할 수 있는 물품이 아닙니다."
	var dkey := "gift:" + cid
	if int(gs.daily_limits.get(dkey, -1)) == gs.day():
		return "오늘은 이미 %s에게 선물을 건넸습니다." % DataDB.display_name(cid)
	if not gs.has_item(item_id, 1):
		return "보유한 선물이 부족합니다."
	var pv := gift_bond_preview(cid, item_id)
	gs.remove_item(item_id, 1)
	gs.daily_limits[dkey] = gs.day()
	var prev_b := bond_of(cid)
	var nxt_b := add_bond(cid, int(pv["raw"]), "선물")
	var real_gain := nxt_b - prev_b
	var tag := " ★선호!" if bool(pv["matched"]) else ""
	gs.note("【선물】 %s에게 %s 전달%s — 친밀도 +%d (현재 %d/100)" % [DataDB.display_name(cid), DataDB.display_name(item_id), tag, real_gain, nxt_b])
	gs.stats_changed.emit()
	return ""


static func bond_mult(cid: String) -> float:
	var b := bond_of(cid)
	if b >= 90:
		return 1.15
	if b >= 60:
		return 1.10
	if b >= 30:
		return 1.05
	return 1.0


static func post_bonus(stat: String) -> float:
	var gs := GameState
	var total := 0.0
	for p in gs.expedition_posts.keys():
		var cid := String(gs.expedition_posts[p])
		if cid == "" or not gs.companions.has(cid) or gs.dispatch.has(cid):
			continue
		var stats: Dictionary = POSTS.get(p, {}).get("stats", {})
		if not stats.has(stat):
			continue
		var v := float(stats[stat])
		if post_match(cid, String(p)):
			v *= 1.5
		v *= bond_mult(cid)
		total += v
	return total


# ================================================================ 사공 해로 보너스
## 파티 내 동행 중인 사공 ID (없으면 "")
static func active_boatman() -> String:
	for cid in GameState.party:
		var s := String(cid)
		if s in BOATMAN_IDS:
			return s
	return ""


static func has_boatman() -> bool:
	return active_boatman() != ""


## 나루·뱃길 요금 할인율 (기본 30%, 길잡이 배치 시 +10%, 친밀도 배율, 상한 50%)
static func ferry_discount() -> float:
	var cid := active_boatman()
	if cid == "":
		return 0.0
	var d := 0.30
	if String(GameState.expedition_posts.get("guide", "")) == cid:
		d += 0.10
	return minf(0.50, d * bond_mult(cid))


## 물길(water)·해안(coast) 이동 속도 가산율 (기본 +25%, 길잡이 배치 시 +10%, 친밀도 배율, 상한 +50%)
static func sea_speed_bonus() -> float:
	var cid := active_boatman()
	if cid == "":
		return 0.0
	var b := 0.25
	if String(GameState.expedition_posts.get("guide", "")) == cid:
		b += 0.10
	return minf(0.50, b * bond_mult(cid))


## 원거리 뱃길 항해 일수 단축 (최소 1일 보장)
static func ferry_days_reduction() -> int:
	return 1 if has_boatman() else 0
