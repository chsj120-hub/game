class_name LandmarkSystem
extends RefCounted
## Phase D 도시 내 특별 건물 · 흡수 유산(9종 아키타입) 관리.
## - 탐문/신분/지식/이벤트 조건 해금 → 최초 방문 컷씬(일러스트+대사) → 아키타입 고유 기능 & 감상.
## - 공용 조건 검사(check_req)를 제공해 DialogueSystem · EventSystem · RouteQueue 에서 일관되게 쓴다.

const ARCHETYPE_LABELS := {
	"palace": "궁궐 · 어전",
	"gyujanggak": "서고 · 감정소",
	"podocheong": "치안 · 병참",
	"merchant_hq": "상단 · 사행",
	"observatory": "천문 · 관측",
	"pavilion": "풍류 누각",
	"master_gongbang": "명장 공방",
	"waegwan": "해상 교역소",
	"monument": "유서 명소",
}

const ARCHETYPE_BG := {
	"palace": "res://assets/scenes/facility/gwana.png",
	"gyujanggak": "res://assets/scenes/facility/bookstore.png",
	"podocheong": "res://assets/scenes/facility/gwana.png",
	"merchant_hq": "res://assets/scenes/facility/market.png",
	"observatory": "res://assets/scenes/scenic.png",
	"pavilion": "res://assets/scenes/scenic.png",
	"master_gongbang": "res://assets/scenes/facility/forge.png",
	"waegwan": "res://assets/scenes/facility/ferry.png",
	"monument": "res://assets/scenes/scenic.png",
}

const ARCHETYPE_NPC := {
	"palace": "npc_official",
	"gyujanggak": "npc_scholar",
	"podocheong": "npc_soldier",
	"merchant_hq": "npc_merchant",
	"observatory": "npc_scholar",
	"pavilion": "npc_scholar",
	"master_gongbang": "npc_elder",
	"waegwan": "npc_fisher",
	"monument": "npc_traveler",
}


static func _as_list(v) -> Array:
	if typeof(v) == TYPE_ARRAY:
		return v
	if typeof(v) == TYPE_STRING and String(v) != "":
		return [v]
	return []


## 명소 해금 여부: always / rumor / rank / knowledge / flag / event_done / heritage
static func is_unlocked(lm: Dictionary) -> bool:
	var lid := String(lm.get("id", ""))
	if lid == "":
		return false
	if GameState.is_landmark_unlocked(lid):
		return true
	var un: Dictionary = lm.get("unlock", {})
	var ut := String(un.get("type", "always"))
	match ut:
		"", "always":
			return true
		"rumor":
			return false
		"rank":
			return GameState.rank >= int(un.get("min", 1))
		"knowledge":
			var k := String(un.get("key", "sa"))
			return int(GameState.party_knowledge().get(k, 0)) >= int(un.get("min", 1))
		"flag":
			return bool(GameState.flags.get(String(un.get("flag", "")), false))
		"event_done":
			var eid := String(un.get("event", ""))
			return String(GameState.events_state.get(eid, {}).get("status", "")) == "done"
		"heritage":
			return GameState.heritage_state.has(String(un.get("heritage", "")))
	return false


## 현재 거점에서 자동 해금 조건을 충족한 비-소문(non-rumor) 명소를 기록하고 새로 열린 목록 반환
static func check_auto_unlocks_here() -> Array:
	var unlocked_now := []
	for lm in DataDB.landmarks_at(GameState.current_node):
		var lid := String(lm.get("id", ""))
		if GameState.is_landmark_unlocked(lid):
			continue
		var ut := String(lm.get("unlock", {}).get("type", "always"))
		if ut == "always":
			GameState.unlocked_landmarks[lid] = true
			GameState.flags["lm_unlocked:" + lid] = true
		elif ut != "rumor" and is_unlocked(lm):
			GameState.unlock_landmark(lid, ARCHETYPE_LABELS.get(String(lm.get("archetype", "monument")), "특별 명소"))
			unlocked_now.append(lm)
	return unlocked_now


static func visible_landmarks_here() -> Array:
	var out := []
	for lm in DataDB.landmarks_at(GameState.current_node):
		if is_unlocked(lm):
			out.append(lm)
	return out


## 현재 거점에 소문(rumor)으로 잠긴 명소가 남아 있으면 첫 번째를 해금
static func unlock_rumor_here() -> Dictionary:
	for lm in DataDB.landmarks_at(GameState.current_node):
		var lid := String(lm.get("id", ""))
		if GameState.is_landmark_unlocked(lid):
			continue
		if String(lm.get("unlock", {}).get("type", "")) == "rumor":
			var clue := String(lm.get("clue", "고을 사람들의 입소문으로 위치가 드러났습니다."))
			GameState.unlock_landmark(lid, clue)
			return lm
	return {}


## 공용 트리거/조건 검사기("" = 충족)
static func check_req(req: Dictionary) -> String:
	return ConditionEval.check_landmarks(req)


static func bg_path(lm: Dictionary) -> String:
	# 명소 전용 그림이 있으면 데이터의 유형 공용 그림보다 먼저 쓴다
	var own := "res://assets/scenes/landmarks/%s.png" % String(lm.get("id", ""))
	if ResourceLoader.exists(own):
		return own
	var p := String(lm.get("illust", ""))
	if p != "" and ResourceLoader.exists(p):
		return p
	var arch := String(lm.get("archetype", "monument"))
	return String(ARCHETYPE_BG.get(arch, "res://assets/scenes/scenic.png"))


static func _cd_ready(lm_id: String, aid: String, cooldown_days: int) -> bool:
	var key := "%s:%s" % [lm_id, aid]
	var last_day := int(GameState.landmark_cooldowns.get(key, -9999))
	return GameState.day() - last_day >= cooldown_days


static func _mark_cd(lm_id: String, aid: String) -> void:
	GameState.landmark_cooldowns["%s:%s" % [lm_id, aid]] = GameState.day()


## 명소 내 선택 가능 행동 목록 [{id, text, hint, disabled}]
static func actions(lm_id: String) -> Array:
	var lm := DataDB.landmark(lm_id)
	if lm.is_empty():
		return []
	var gs := GameState
	var arch := String(lm.get("archetype", "monument"))
	var out := []
	if lm_id == "lm_hanyang_yukuijeon":  # 한양의 고급상점
		out.append({"id": "shop", "text": "육의전 물건 보기", "hint": "팔도의 상품·진상품"})
	match arch:
		"palace":
			if DataDB.landmark_node(lm_id) == "ND_02_CITY_HANYANGGYEONGJO":
				var can_aud := gs.rank >= 5
				out.append({
					"id": "palace_audience",
					"text": "어전 알현 (정궁 배알)",
					"disabled": not can_aud,
					"hint": ("최초 하사금 · 국보 기증 1.5배 안내" if can_aud else "신분 Rank 5 이상 필요")
				})
			out.append({
				"id": "palace_pray",
				"text": "왕실 참배 (7일 유·사 명성 +10% 가호)",
				"disabled": not _cd_ready(lm_id, "palace_pray", 7),
				"hint": ("7일간 유·사 명성 +10% (무료)" if _cd_ready(lm_id, "palace_pray", 7) else "7일 주기 참배 완료")
			})
			out.append({"id": "heritage_pending", "text": "유물 봉납", "hint": "가진 유물 %d점 (궁궐 1.5배)" % HeritageSystem.pending().size()})
		"gyujanggak":
			var ready_st := _cd_ready(lm_id, "gyujanggak_study", 1)
			out.append({
				"id": "gyujanggak_study",
				"text": "집중 강학 (지식 숙련 +90)",
				"disabled": not ready_st,
				"hint": ("40냥 · 2시간 · 대표 학문 XP +90" if ready_st else "오늘 이미 강학함")
			})
			if lm_id == "lm_gyeongju_relic_hall":
				var ready_ap := _cd_ready(lm_id, "gyujanggak_appraise", 7)
				out.append({
					"id": "gyujanggak_appraise",
					"text": "유물 · 탁본 정밀 감정 (7일 보상 +15%)",
					"disabled": not ready_ap,
					"hint": ("50냥 · 7일간 유산 기증/매각 +15%" if ready_ap else "감정 가호 유지 중")
				})
			out.append({"id": "open_codex", "text": "팔도 도감 열람", "hint": "%d건 등록" % gs.codex.size()})
		"podocheong":
			out.append({"id": "bounty_board", "text": "지명수배 방 확인", "hint": "%d건 수배 중" % gs.bounties.size()})
			var ready_dr := _cd_ready(lm_id, "podocheong_drill", 1)
			out.append({
				"id": "podocheong_drill",
				"text": "정예 군사 훈련 (5전투 공/방 +10%)",
				"disabled": not ready_dr,
				"hint": ("120냥 · 피로 +20" if ready_dr else "오늘 훈련 완료")
			})
			var ready_pa := _cd_ready(lm_id, "podocheong_pardon", 7)
			out.append({
				"id": "podocheong_pardon",
				"text": "자수 · 암거래 사면 (+60 명성)",
				"disabled": not ready_pa,
				"hint": ("200냥 · 7일 주기 1회" if ready_pa else "7일 주기 사면 대기")
			})
		"merchant_hq":
			out.append({"id": "merchant_rates", "text": "팔도 17권역 쌀 시세 일람", "hint": "전국 최저·최고 시세 조회"})
			var ready_dv := _cd_ready(lm_id, "merchant_dividend", 7)
			out.append({
				"id": "merchant_dividend",
				"text": "상단 투자 배당 수령",
				"disabled": not ready_dv,
				"hint": ("7일 주기 배당 (신분·상 지식 비례)" if ready_dv else "7일 주기 수령 대기")
			})
			out.append({"id": "trade", "text": "무역 의뢰 열기", "hint": ""})
		"observatory":
			var ready_ob := _cd_ready(lm_id, "observatory_watch", 3)
			out.append({
				"id": "observatory_watch",
				"text": "천문 관측 (날씨 예보 · 권역 소문 탐지)",
				"disabled": not ready_ob,
				"hint": ("3일 주기 · 선/사 XP +40" if ready_ob else "3일 주기 관측 대기")
			})
		"pavilion":
			var ready_pv := _cd_ready(lm_id, "pavilion_banquet", 3)
			out.append({
				"id": "pavilion_banquet",
				"text": "풍류 시회 (피로 완치 · 권역 소문 무료)",
				"disabled": not ready_pv,
				"hint": ("60냥 · 유/사 XP +30" if ready_pv else "3일 주기 시회 완료")
			})
		"master_gongbang":
			out.append({"id": "craft", "text": "명장 공방 제작 (재료 -15% · 대성공 +10%)", "hint": "이 고을 전용 공방 특혜"})
			out.append({"id": "takbon", "text": "판목 탁본 인출", "hint": SideSystems.takbon_can()})
		"waegwan":
			out.append({"id": "shop", "text": "해상 진귀 물산 매입", "hint": "바다 건너온 귀한 물건만"})
			out.append({"id": "trade", "text": "해상 무역 의뢰", "hint": ""})
			if not ("ferry" in DataDB.get_row(GameState.current_node).get("facilities", [])):  # 나루터가 이미 있으면 뱃길은 거기서
				out.append({"id": "ferry", "text": "포구 뱃길 출항", "hint": ""})
		"monument":
			var ready_pil := _cd_ready(lm_id, "monument_pilgrim", 1)
			out.append({
				"id": "monument_pilgrim",
				"text": "순례 · 명상 (피로 -15 · 사 지식 +15)",
				"disabled": not ready_pil,
				"hint": ("무료 · 하루 1회" if ready_pil else "오늘 순례 완료")
			})
			out.append({"id": "open_codex", "text": "도감에서 내력 확인", "hint": ""})

	# 연결된 흡수 유산 답사 버튼
	for hid in lm.get("heritage_ids", []):
		var h := DataDB.get_row(String(hid))
		if h.is_empty():
			continue
		var st := String(gs.heritage_state.get(String(hid), ""))
		var hhint := "답사 가능" if st == "" else ("유물 소장 중" if st == "pending" else "답사 완료")
		out.append({"id": "her:" + String(hid), "text": "【유산 답사】 %s (%d등급)" % [h["name"], int(h.get("tier", 1))], "hint": hhint})

	out.append({"id": "view_illust", "text": "풍경 · 일러스트 다시 감상", "hint": ARCHETYPE_LABELS.get(arch, "명소")})
	return out


## 행동 실행 → {"err": String, "open": String, "note": String}
static func execute(lm_id: String, aid: String) -> Dictionary:
	var gs := GameState
	var lm := DataDB.landmark(lm_id)
	if lm.is_empty():
		return {"err": "알 수 없는 명소입니다."}
	if aid in ["heritage_pending", "open_codex", "bounty_board", "trade", "craft", "takbon", "shop", "ferry", "view_illust"]:
		return {"err": "", "open": aid}
	var res := _exec_palace_study(lm_id, aid, gs) if aid in ["palace_audience", "palace_pray", "gyujanggak_study", "gyujanggak_appraise", "podocheong_drill", "podocheong_pardon"] else _exec_merchant_pilgrim(lm_id, aid, lm, gs)
	if String(res.get("err", "")) != "" or res.has("note"):
		return res
	gs.stats_changed.emit()
	return {"err": ""}


static func _exec_palace_study(lm_id: String, aid: String, gs) -> Dictionary:
	match aid:
		"palace_audience":
			if gs.rank < 5:
				return {"err": "신분 Rank 5 이상이어야 어전 알현이 가능합니다."}
			var first := not bool(gs.flags.get("palace_audience_rewarded", false))
			if first:
				gs.flags["palace_audience_rewarded"] = true
				gs.add_money(1000)
				var got: int = gs.add_reputation(150, gs.current_region)
				gs.note("【어전 알현】 임금의 치하를 받아 하사금 1,000냥 · 명성 +%d!" % got)
			else:
				gs.note("어전에 배알했습니다. 이곳에서 유산 봉납 시 명성이 1.5배 오릅니다.")
			return {"err": "", "note": "어전 알현"}
		"palace_pray":
			if not _cd_ready(lm_id, aid, 7):
				return {"err": "7일 뒤에 다시 참배할 수 있습니다."}
			_mark_cd(lm_id, aid)
			gs.flags["buff_palace_rep_until"] = gs.day() + 7
			var lm_cap := FacilitySystem.cap_rank("facility_max_rank", 7)
			gs.add_knowledge_xp("yu", 35, lm_cap)
			gs.add_knowledge_xp("sa", 35, lm_cap)
			gs.advance_minutes(60)
			gs.note("왕실 참배 완료 — 7일간 유/사 학문 기운과 명성 가호가 깃듭니다.")
		"gyujanggak_study":
			if not _cd_ready(lm_id, aid, 1):
				return {"err": "오늘은 이미 집중 강학을 마쳤습니다."}
			if not gs.spend_money(40):
				return {"err": "강학비 40냥이 부족합니다."}
			_mark_cd(lm_id, aid)
			var k := String(DataDB.class_row(gs.class_id).get("affinity", "yu"))
			if k == "none" or k == "":
				k = "sa"
			var g_cap := FacilitySystem.cap_rank("facility_max_rank", 7)
			gs.add_knowledge_xp(k, 60, g_cap)
			gs.add_knowledge_xp("sa", 30, g_cap)
			gs.advance_minutes(120)
			gs.note("집중 강학 완료 — 학문과 역사 식견이 깊어졌습니다.")
		"gyujanggak_appraise":
			if not _cd_ready(lm_id, aid, 7):
				return {"err": "정밀 감정 효과가 아직 유지 중입니다."}
			if not gs.spend_money(50):
				return {"err": "감정 수수료 50냥이 부족합니다."}
			_mark_cd(lm_id, aid)
			gs.flags["buff_appraisal_until"] = gs.day() + 7
			gs.add_knowledge_xp("sa", 40, FacilitySystem.cap_rank("facility_max_rank", 7))
			gs.note("정밀 감정 인증 — 7일간 유산 기증/매각 보상 +15%!")
		"podocheong_drill":
			if not _cd_ready(lm_id, aid, 1):
				return {"err": "오늘은 이미 정예 훈련을 마쳤습니다."}
			if not gs.spend_money(120):
				return {"err": "훈련비 120냥이 부족합니다."}
			_mark_cd(lm_id, aid)
			gs.apply_food_buff({"atk_pct": 0.10, "def_pct": 0.10, "duration_battles": 5})
			gs.fatigue = minf(100.0, gs.fatigue + 20.0)
			gs.advance_minutes(240)
			gs.note("정예 병참 훈련 — 다음 전투 5회 공격 +10% · 방어 +10%!")
		"podocheong_pardon":
			if not _cd_ready(lm_id, aid, 7):
				return {"err": "7일 뒤에 다시 신청할 수 있습니다."}
			if not gs.spend_money(200):
				return {"err": "공탁금 200냥이 부족합니다."}
			_mark_cd(lm_id, aid)
			var rep_got: int = gs.add_reputation(60, gs.current_region, true)
			gs.note("포도청 치안 협력 — 명성 +%d 회복!" % rep_got)
	return {"err": ""}


static func _exec_merchant_pilgrim(lm_id: String, aid: String, lm: Dictionary, gs) -> Dictionary:
	match aid:
		"merchant_rates":
			var lows := []
			for r in DataDB.regions():
				var rp := int(r.get("rice_price", 50))
				lows.append({"name": r["name"], "p": rp})
			lows.sort_custom(func(a, b): return int(a["p"]) < int(b["p"]))
			if lows.size() >= 2:
				var cheap := "%s(%d냥), %s(%d냥)" % [lows[0]["name"], lows[0]["p"], lows[1]["name"], lows[1]["p"]]
				var top_i := lows.size() - 1
				var dear := "%s(%d냥), %s(%d냥)" % [lows[top_i]["name"], lows[top_i]["p"], lows[top_i - 1]["name"], lows[top_i - 1]["p"]]
				gs.note("【팔도 시세】 쌀 최저: %s / 최고: %s" % [cheap, dear])
		"merchant_dividend":
			if not gs.branches.has(gs.current_node) and int(gs.town_dev.get(gs.current_node, 0)) < 2:
				return {"err": "이 도시에 객주 지점을 설립하거나 도시 발전 2단계 이상 달성해야 배당을 받을 수 있습니다."}
			if not _cd_ready(lm_id, aid, 7):
				return {"err": "다음 7일 주기 배당일을 기다리세요."}
			_mark_cd(lm_id, aid)
			var sang := int(gs.party_knowledge().get("sang", 0))
			var payout: int = 80 + gs.rank * 30 + sang * 15
			gs.add_money(payout)
			gs.note("상단 투자 배당 수령: 엽전 +%d냥!" % payout)
		"observatory_watch":
			if not _cd_ready(lm_id, aid, 3):
				return {"err": "3일 뒤에 다시 천문을 살필 수 있습니다."}
			_mark_cd(lm_id, aid)
			var o_cap := FacilitySystem.cap_rank("facility_max_rank", 7)
			gs.add_knowledge_xp("seon", 25, o_cap)
			gs.add_knowledge_xp("sa", 25, o_cap)
			gs.advance_minutes(90)
			var rumor_lm := unlock_rumor_here()
			if not rumor_lm.is_empty():
				gs.note("천문 관측 중 고장의 비경 [%s] 위치를 짚어냈습니다!" % rumor_lm["name"])
			else:
				HiddenSystem.hear_rumor()
			gs.note("첨성대 7일 기상 관측: 현재 절기 [%s], 날씨 [%s] 안정 기류." % [gs.solar_term(), gs.weather])
		"pavilion_banquet":
			if not _cd_ready(lm_id, aid, 3):
				return {"err": "3일 뒤에 다시 시회를 열 수 있습니다."}
			if not gs.spend_money(60):
				return {"err": "주안상 비용 60냥이 부족합니다."}
			_mark_cd(lm_id, aid)
			gs.fatigue = 0.0
			var p_cap := FacilitySystem.cap_rank("facility_max_rank", 7)
			gs.add_knowledge_xp("yu", 20, p_cap)
			gs.add_knowledge_xp("sa", 15, p_cap)
			gs.add_knowledge_xp("ye", 25, p_cap)
			for cid in gs.party:
				CompanionSystem.add_bond(String(cid), 3, "누각 풍류")
			var lm2 := unlock_rumor_here()
			if lm2.is_empty():
				HiddenSystem.hear_rumor()
			gs.advance_minutes(120)
			gs.note("누각 시회 완료 — 여독이 씻기고 고장의 풍문과 동료의 신의가 깊어졌습니다.")
		"monument_pilgrim":
			if not _cd_ready(lm_id, aid, 1):
				return {"err": "오늘은 이미 순례했습니다."}
			_mark_cd(lm_id, aid)
			gs.fatigue = maxf(0.0, gs.fatigue - 15.0)
			gs.add_knowledge_xp("sa", 15, FacilitySystem.cap_rank("facility_max_rank", 7))
			gs.advance_minutes(60)
			gs.note("%s 순례 — 피로 −15, 사(史) 지식 +15" % lm["name"])
	return {"err": ""}
