class_name HeritageSystem
extends RefCounted
## 국가유산 답사 → 5대 보상 형태 → 3가지 선택(실사용 / 관아·향교 기증 / 골동상·암시장 매각)
## 보상치는 Balance.heritage_reward (economy 자동 공식). 은닉 노드는 조사 미니게임 성공 시 획득(실패 시 반나절 뒤 재도전).

const DONATE_VENUES := ["gwana", "hyanggyo"]
const SELL_VENUES := ["antique", "black_market"]


static func reward_type(her: Dictionary) -> String:
	return String(DataDB.category_reward_map.get(her.get("category", ""), "record"))


static func reward_type_label(t: String) -> String:
	match t:
		"record": return "《답사록》 생활행장"
		"specialty_recipe": return "【특산물 레시피북】"
		"accessory": return "【장신구】"
		"equipment": return "【장착 장비】"
		"book": return "【서책】"
	return t


## 답사에 필요한 미니게임: 유산 지정값 → 24 시트 유산별 변형(mg_variants) → 은닉 유형 기본값. 없으면 ""
static func required_minigame(her: Dictionary) -> String:
	if her.has("minigame"):
		return String(her["minigame"])
	var v := DataDB.mg_variant(String(her.get("id", "")))
	if not v.is_empty():
		return String(v.get("minigame", ""))
	if not her.get("hidden", false) and String(her.get("node_type", "")) in ["city", "temple", "fort", "scenic"]:
		return ""
	var d: Dictionary = DataDB.docs.get("21_minigames.json", {}).get("node_type_default", {})
	return String(d.get(String(her.get("node_type", "")), ""))


## 유산별 미니게임 내용 덮어쓰기(문항·단계·난이도). 같은 미니게임을 유산마다 다르게 — MinigameBase.create_from_catalog(id, overrides)
static func minigame_overrides(her_id: String) -> Dictionary:
	var her := DataDB.get_row(her_id)
	var v := DataDB.mg_variant(her_id)
	if v.is_empty() or String(v.get("minigame", "")) != required_minigame(her):
		return {}
	var o: Dictionary = v.get("params", {}).duplicate()
	o["_title"] = String(her.get("name", ""))
	o["_her"] = her_id  # 문답 족자에 걸 그림
	# 문제를 풀 단서: 현장 안내판(이름·지정·소재·설명) — 문항은 이 안내판과 고을 지식에서 나온다
	# category 는 보상 종류를 정하는 게임 안의 분류라 내걸지 않는다(왕릉·고인돌도 'metal' 이다)
	var known: bool = String(her.get("public_data", {}).get("relation", "")) == "same"  # 공식 기록과 같은 유산만 지정을 내건다
	o["_brief"] = "【안내판】 %s%s · %s\n%s" % [String(her.get("name", "")), (" · " + String(her["designation"])) if known else "", DataDB.display_name(String(her.get("region", ""))), String(her.get("desc", ""))]
	if o.has("bank"):
		o["bank"] = o["bank"] + fact_questions(her)
	return o


const ERAS := ["선사 시대", "삼국 시대", "통일신라 시대", "고려 시대", "조선 시대"]


## 국가유산청 기록에서 나오는 문제: 어느 시대 것인가 · 지금 어디에 있나. 답한 뒤 "why" 한 줄이 붙는다(QuizMinigame).
## 공식 기록과 같은 유산에서만 내고, 이름만 보고 답이 보이면(경주 첨성대 → 경주시) 내지 않는다.
static func fact_questions(her: Dictionary) -> Array:
	var pd: Dictionary = her.get("public_data", {})
	var out: Array = []
	if String(pd.get("relation", "")) != "same":
		return out
	var name := String(her.get("name", ""))
	var era := String(pd.get("era", ""))
	var place := String(pd.get("place", ""))
	var where := " 지금은 %s에 있습니다." % place if place != "" else ""
	if era != "":
		var ops := ERAS.filter(func(x): return x != era)
		ops.shuffle()
		ops = [era] + ops.slice(0, 3)
		out.append({"q": "%s — 어느 시대에 만든 것일까?" % name, "options": ops, "answer": 0, "why": "%s의 %s입니다.%s" % [era, pd["official_kind"], where]})
	var town := place.get_slice(" ", 1)
	if place != "" and not name.contains(town.left(-1)) and not String(her.get("desc", "")).contains(town.left(-1)):
		var others: Array = []
		for h in DataDB.docs.get("01_heritage.json", {}).get("heritage", []):
			var p := String(h.get("public_data", {}).get("place", ""))
			if p != "" and p != place and not p in others:
				others.append(p)
		others.shuffle()
		out.append({"q": "%s — 지금 직접 보려면 어디로 가야 할까?" % name, "options": [place] + others.slice(0, 3), "answer": 0, "why": "지금은 %s에서 볼 수 있습니다." % place})
	return out


## 전설 퀘스트·대체 경로 잠금 사유("" = 없음)
static func lore_lock(her_id: String) -> String:
	if DemoMode.on() and her_id in [DemoMode.PAVILION, DemoMode.HALL]:  # 체험에서는 이야기보다 답사가 먼저 온다
		return ""
	var qid := DataDB.lore_gate(her_id)
	if qid == "" or _gate_done(qid):
		return ""
	var alt := DataDB.lore_gate_alt(her_id)
	if not alt.is_empty() and _alt_gate_met(alt):
		return ""
	var st := "진행 중" if (GameState.active_quests.has(qid) or EventSystem.is_active(qid)) else ("이야기를 들어 볼 수 있음" if EventSystem.definition(qid).is_empty() == false else "[퀘스트]에서 수락")
	var alt_hint := _alt_gate_hint(alt) if not alt.is_empty() else ""
	if alt_hint != "":
		return "「%s」 전설 완료(%s) 또는 %s" % [DataDB.display_name(qid), st, alt_hint]
	return "「%s」 전설을 먼저 따라가야 모습을 드러냅니다 — %s" % [DataDB.display_name(qid), st]


## 잠금을 푸는 이야기가 끝났는가: 전설 퀘스트(완료 목록) 또는 탐험 이벤트(완료 — 기한을 넘겨 간소하게 마친 것도 포함)
static func _gate_done(qid: String) -> bool:
	if qid in GameState.completed_quests:
		return true
	return String(GameState.events_state.get(qid, {}).get("status", "")) == "done"


static func _alt_gate_met(alt: Dictionary) -> bool:
	match String(alt.get("type", "")):
		"knowledge":
			return int(GameState.party_knowledge().get(String(alt.get("key", "")), 0)) >= int(alt.get("level", 5))
		"landmark":
			return GameState.is_landmark_visited(String(alt.get("id", "")))
		"heritage":
			return GameState.heritage_state.has(String(alt.get("id", "")))
	return false


static func _alt_gate_hint(alt: Dictionary) -> String:
	match String(alt.get("type", "")):
		"knowledge":
			var k := String(alt.get("key", ""))
			var kn := String(DataDB.classes_doc.get("knowledge", {}).get("names", {}).get(k, k))
			return "%s 지식 %d 이상" % [kn, int(alt.get("level", 5))]
		"landmark":
			var lm := DataDB.landmark(String(alt.get("id", "")))
			return "명소 「%s」 방문" % String(lm.get("name", alt.get("id", "")))
		"heritage":
			return "「%s」 먼저 답사" % DataDB.display_name(String(alt.get("id", "")))
	return ""


## 유물·유산은 가기만 하면 찾아지지 않는다. 1등급 기초 유산은 처음부터 알려져 있고,
## 그 위 등급은 ①주막 소문·사람들의 귀띔 ②관련 학문(유·불·선·사) 지식 ③진행 중인 퀘스트 길목 중 하나로 알게 된 뒤에야 나타난다.
static func aff_key(her: Dictionary) -> String:
	if String(her.get("faction", "")) in ["yu", "bul", "seon"]:
		return String(her["faction"])
	return {"temple": "bul", "stupa": "bul", "seowon": "yu", "shrine": "seon", "tomb": "yu"}.get(String(her.get("node_type", "")), "sa")


static func revealed(her: Dictionary) -> bool:
	var gs := GameState
	var id := String(her["id"])
	if gs.heritage_state.has(id) or gs.flags.has("her_rev:" + id):
		return true
	if TutorialSystem.active() and (int(her.get("tier", 1)) <= 1 or TutorialSystem.points_at(id)):  # 길잡이 중에는 첫 답사 거리를 바로 알려 준다
		return true
	var gate := DataDB.lore_gate(id)  # 잠금을 푸는 탐험 이벤트가 시작됐거나 끝났다면 유산도 알려진 것
	if gate != "" and gs.events_state.has(gate) and String(gs.events_state[gate].get("status", "")) in ["active", "done"]:
		return true
	for qid in gs.active_quests.keys():  # 맡은 퀘스트의 길목이면 알려진 것
		if id in Array(gs.active_quests[qid].get("route", [])):
			return true
	return int(gs.party_knowledge().get(aff_key(her), 0)) >= int(her.get("tier", 1)) * 2


## 거점의 유산을 상태별로: open(알려졌고 미답사) · done(답사함) · hidden(아직 모름, 개수)
static func status_at(node_id: String) -> Dictionary:
	var open := []
	var done := []
	var hidden := 0
	for h in DataDB.heritages_at(node_id):
		if GameState.heritage_state.has(String(h["id"])):
			done.append(h)
		elif revealed(h):
			open.append(h)
		else:
			hidden += 1
	open.sort_custom(func(a, b): return int(a.get("tier", 1)) < int(b.get("tier", 1)))
	return {"open": open, "done": done, "hidden": hidden}


## 주막 소문: 이 고을에서 아직 모르는 유산 중 가장 낮은 등급 하나를 알게 된다. 없으면 {}
static func reveal_by_rumor() -> Dictionary:
	var gs := GameState
	var best := {}
	for h in DataDB.heritages_at(gs.current_node):
		if gs.heritage_state.has(String(h["id"])) or revealed(h):
			continue
		if best.is_empty() or int(h.get("tier", 1)) < int(best.get("tier", 1)):
			best = h
	if not best.is_empty():
		gs.flags["her_rev:" + String(best["id"])] = true
	return best


static func can_visit(her_id: String) -> String:
	var gs := GameState
	var her := DataDB.get_row(her_id)
	if her.is_empty():
		return "알 수 없는 유산"
	if String(her.get("node", "")) != gs.current_node:
		return "%s 에 가야 답사할 수 있습니다." % DataDB.display_name(String(her.get("node", "")))
	if gs.heritage_state.has(her_id):
		return "이미 답사한 유산입니다."
	var ll := lore_lock(her_id)
	if ll != "":
		return ll
	if int(gs.investigate_retry.get(her_id, 0)) > gs.minutes:  # [M8] 같은 거점의 다른 유산은 막지 않음
		return "조사 흔적이 흐트러졌습니다 — 반나절 뒤 다시 시도하세요."
	var mg := required_minigame(her)
	if mg != "" and bool(DataDB.minigame(mg).get("params", {}).get("requires_water_mount", false)) and not gs.has_water_mount():
		return "가라앉은 배는 앞바다 물 밑에 있어 내 배가 있어야 건져 올립니다. 황포돛배는 바닷가 항구의 나루터에서 팝니다."
	return ""


## 조사 결과 반영 (미니게임 없으면 ok=true 로 바로 호출)
static func visit(her_id: String, ok: bool) -> String:
	var gs := GameState
	var err := can_visit(her_id)
	if err != "":
		return err
	var her := DataDB.get_row(her_id)
	var xs: Dictionary = DataDB.classes_doc.get("knowledge", {}).get("xp_sources", {})
	if not ok and (DemoMode.on() or TutorialSystem.points_at(her_id)):  # 체험과 첫 답사 안내에서는 기다리지 않고 바로 다시 한다
		gs.note("아쉽습니다. 바로 다시 도전할 수 있습니다.")
		return ""
	if not ok:
		gs.investigate_retry[her_id] = gs.minutes + 720
		gs.note("조사 실패… 반나절 뒤 다시 도전할 수 있습니다(영구 손실 없음).")
		return ""
	gs.heritage_state[her_id] = "pending"
	gs.add_item(String(her["reward"]))
	var disc := Balance.heritage_reward(her, "discover", "", gs.rank, gs.party_knowledge(), gs.rng)
	disc = int(round(float(disc) * (1.0 + float(gs.buff_totals().get("heritage_rep", 0.0))) * float(gs.class_passive().get("heritage_discover_rep_mult", 1.0))))
	gs.flags["her_disc:" + her_id] = disc  # 답사만으로는 명성이 오르지 않는다 — 관아·향교에 봉납(보고)할 때 함께 받는다
	for cid in gs.party:
		CompanionSystem.add_bond(String(cid), 4, "유산 답사")
	gs.note("답사 기록을 남겼습니다. 관아나 향교에 보고(봉납)하면 이름이 알려집니다.")
	var aff: String = {"temple": "bul", "stupa": "bul", "seowon": "yu", "shrine": "seon", "tomb": "yu"}.get(String(her.get("node_type", "")), "sa")
	if String(her.get("faction", "")) in ["yu", "bul", "seon"]:  # 국가유산 448: 유·불·선 계열
		aff = String(her["faction"])
	gs.add_knowledge_xp(aff, int(xs.get("heritage_visit_affinity", 40)))
	if her.get("hidden", false):
		gs.add_knowledge_xp("sa", int(xs.get("investigate_success", 60)))
	var perm := int(DataDB.get_row(String(her["reward"])).get("permanent_hp", 0))
	if perm > 0 and gs.hp_max() < float(DataDB.classes_doc.get("hp_cap", 250)):
		gs.permanent_hp += perm
		gs.note("%s — 최대 체력 영구 +%d" % ["옛사람의 자취" if TravelogueSystem.is_historic(String(her.get("node", ""))) else "팔도 절경의 기운", perm])
	gs.codex_add(her_id, String(her.get("lore", "역사")))
	AudioManager.play_sfx("discover_gong")
	gs.note("답사 완료: %s → %s %s 획득" % [her["name"], reward_type_label(reward_type(her)), DataDB.display_name(String(her["reward"]))])
	RouteQueue.on_node_visited(her_id)
	_check_region_collection(String(her["region"]))
	gs.bump("heritage")
	gs.stats_changed.emit()
	return ""


## 권역 유산 전수 답사 보너스 = 권역 유산 기증가 합 × 10% (선택과 무관하게 탐험 완주 보상)
static func _check_region_collection(region: String) -> void:
	var gs := GameState
	var key := "_collect_" + region
	if gs.heritage_state.has(key):
		return
	var total := 0
	for h in DataDB.heritage_list():
		if String(h["region"]) != region:
			continue
		if not gs.heritage_state.has(h["id"]):
			return
		total += Balance.heritage_reward_expect(h, "donate", "gwana", int(h["tier"]), {})
	gs.heritage_state[key] = "done"
	var bonus := int(total * float(DataDB.overview.get("economy", {}).get("region_collection_bonus", 0.1)))
	var got := gs.add_reputation(bonus, region)
	gs.note("【%s 유산 전수 답사】 수집 보너스 명성 +%d" % [DataDB.display_name(region), got])


static func pending() -> Array:
	return GameState.heritage_state.keys().filter(func(k): return GameState.heritage_state[k] == "pending")


static func _venue_here(venues: Array) -> String:
	for v in venues:
		if DataDB.node_has(GameState.current_node, String(v)):
			return String(v)
	return ""


## 봉납 명성에 붙는 직업·지식·궁궐·감정 보정. 미리보기와 실제 지급이 함께 쓴다
static func _donate_bonus(v: int, venue: String) -> int:
	var gs := GameState
	if venue == "gwana":
		v = int(v * float(gs.class_passive().get("gwana_rep_mult", 1.0)) * float(gs.buff_totals().get("gwana_rep_mult", 1.0)))  # _mult 는 모두 곱(1.0 = 그대로)
	if DataDB.node_has_archetype(gs.current_node, "palace"):
		v = int(round(v * 1.5))
	return _appraised(v)


## 매각 값에 붙는 직업·감정 보정. 미리보기와 실제 지급이 함께 쓴다
static func _sell_bonus(m: int) -> int:
	return _appraised(int(m * float(GameState.class_passive().get("sell_mult", 1.0))))


static func _appraised(v: int) -> int:
	return int(round(v * 1.15)) if int(GameState.flags.get("buff_appraisal_until", 0)) >= GameState.day() else v


## 선택지 미리보기: {use, donate, sell 사유("" = 가능), 기대 명성/엽전, venue}
static func preview(her_id: String) -> Dictionary:
	var gs := GameState
	var her := DataDB.get_row(her_id)
	var dv := _venue_here(DONATE_VENUES)
	var sv := _venue_here(SELL_VENUES)
	var need := Balance.donate_min_rank(int(her.get("tier", 1)))
	var donate_err := ""
	if dv == "":
		donate_err = "이 고을에 관아/향교가 없습니다"
	elif gs.rank < need:
		donate_err = "관아가 감정을 거부 — 신분 %d단계 필요(보관 또는 매각)" % need
	var pk := gs.party_knowledge()
	var rep_venue := dv if dv != "" else "gwana"
	var rep_exp := _donate_bonus(Balance.heritage_reward_expect(her, "donate", rep_venue, gs.rank, pk), rep_venue)
	var money_exp := _sell_bonus(Balance.heritage_reward_expect(her, "sell", sv if sv != "" else "antique", gs.rank, pk))
	return {
		"use": "",
		"donate": donate_err, "donate_venue": dv,
		"sell": "" if sv != "" else "이 고을에 골동상/암시장이 없습니다", "sell_venue": sv,
		"reputation": rep_exp,
		"discovery": Balance.heritage_reward_expect(her, "discover", "", gs.rank, pk),
		"rank_gap": Balance.rank_gap_mult(int(her.get("tier", 1)), gs.rank),
		"money": money_exp,
		"black_market": DataDB.node_has(gs.current_node, "black_market"),
	}


## choice: use | donate | sell | sell_black
static func resolve(her_id: String, choice: String) -> String:
	var gs := GameState
	if gs.heritage_state.get(her_id, "") != "pending":
		return "선택 대기 중인 유산이 아닙니다."
	var her := DataDB.get_row(her_id)
	var item_id := String(her["reward"])
	var pv := preview(her_id)
	var pk := gs.party_knowledge()
	match choice:
		"use":
			var rt := reward_type(her)
			if rt in ["record", "accessory", "equipment", "book"]:
				gs.equip(item_id)
			else:
				gs.note("%s 를 비전서함에 등록 — 공방에서 영구 제작 가능." % DataDB.display_name(item_id))
		"donate":
			if String(pv["donate"]) != "":
				return String(pv["donate"])
			Inventory.remove_matching(item_id)  # 강화해 번호가 붙은 유산도 함께 내놓는다
			var v := _donate_bonus(Balance.heritage_reward(her, "donate", String(pv["donate_venue"]), gs.rank, pk, gs.rng), String(pv["donate_venue"]))
			v += int(gs.flags.get("her_disc:" + her_id, 0))  # 답사 보고분
			var got := gs.add_reputation(v, String(her["region"]))
			gs.bump("donate")
			gs.note("%s에 보고·봉납했습니다. 명성이 올랐습니다. (+%d)" % ["관아" if pv["donate_venue"] == "gwana" else "향교", got])
			CallingSystem.on_gwana_work(int(her.get("tier", 1)))
		"sell", "sell_black":
			var venue := "black_market" if choice == "sell_black" else "antique"
			if not DataDB.node_has(gs.current_node, venue):
				return "이 고을에 %s 이(가) 없습니다" % ("암시장" if venue == "black_market" else "골동상")
			Inventory.remove_matching(item_id)
			var m := _sell_bonus(Balance.heritage_reward(her, "sell", venue, gs.rank, pk, gs.rng))
			gs.add_money(m)
			gs.note("%s 매각: 엽전 +%d냥" % ["암시장" if venue == "black_market" else "골동상", m])
			var bm: Dictionary = DataDB.overview.get("economy", {}).get("venue", {}).get("black_market", {})
			if venue == "black_market" and gs.rng.randf() < float(bm.get("bust_chance", 0.1)):
				var loss := int(Balance.heritage_reward_expect(her, "donate", "gwana", gs.rank, pk) * float(bm.get("bust_rep_loss", 0.3)))
				gs.reputation = maxi(0, gs.reputation - loss)
				gs.note("포도청에 암거래가 적발되었습니다! 명성 −%d" % loss)
			var mj := String(DataDB.get_row(item_id).get("mojak_recipe", ""))
			if mj != "" and not (mj in gs.mojak_unlocked):
				gs.mojak_unlocked.append(mj)
				gs.note("%s 단조법 해금" % DataDB.display_name(mj))
		_:
			return "잘못된 선택"
	gs.heritage_state[her_id] = choice
	gs.stats_changed.emit()
	return ""
