class_name HeroMenu
extends RefCounted
## 지식·기술·수련 기록·재시작(은퇴·새 회차) 화면 (Main 에서 분리).


static func _open_knowledge(host) -> void:
	var gs := GameState
	var names: Dictionary = DataDB.classes_doc.get("knowledge", {}).get("names", {})
	var pk := gs.party_knowledge()
	var e := [
		{"text": "⚔ 전투 기술·패시브 편성 (액티브 %d/%d · 패시브 %d/%d)" % [gs.equipped_active_skills.size(), gs.active_skill_slots(), gs.equipped_passive_skills.size(), gs.passive_skill_slots()],
			"hint": "주인공 기술·패시브 교체 장착", "cb": host._open_skill_loadout, "keep": true},
		{"text": "📜 팔도 강론 수료록 (향교·사찰·명상·병영)",
			"hint": "권역별 기초·심화 수료 현황 및 해설 열람", "cb": host._open_curriculum_log, "keep": true},
		{"text": "8대 지식 랭크(본인 / 일행 합산) — 학식(유·불·선)은 상성 +8%/랭크, 생활(사·농·공·상·예)은 무상성·필드 효과"},
	]
	for k in GameState.KNOWLEDGE_KEYS:
		var r := int(gs.knowledge.get(k, 0))
		e.append({"text": "%s: %d / %d  (XP %d/%d)" % [names.get(k, k), r, int(pk.get(k, 0)), int(gs.knowledge_xp.get(k, 0)), Balance.knowledge_xp_to_next(maxi(1, r))]})
	for p in DataDB.classes_doc.get("four_passives", []):
		e.append({"text": "5랭크 특기 「%s」 %s" % [p["name"], "✔ 활성" if gs.has_life_passive(String(p["id"])) else "(조건 %s)" % JSON.stringify(p["req"])]})
	var cp: Dictionary = DataDB.class_row(gs.class_id).get("passive", {})
	e.append({"text": "클래스 패시브 「%s」 (상시 활성)" % cp.get("name", "")})
	host.open_menu("지식 · 기예 편성", e)


static func _open_skill_loadout(host) -> void:
	var gs := GameState
	var mx_a := gs.active_skill_slots()
	var mx_p := gs.passive_skill_slots()
	var e := [
		{"text": "⚔ 기본 공격(고정): %s" % String(DataDB.skill(gs.hero_basic_skill()).get("name", gs.hero_basic_skill()))},
		{"text": "▣ 장착 액티브 (%d/%d슬롯 · Rank 4에 4슬롯)" % [gs.equipped_active_skills.size(), mx_a]},
	]
	for raw_sid in gs.available_active_skills():
		var sid := String(raw_sid)
		var sk := DataDB.skill(sid)
		var is_eq := sid in gs.equipped_active_skills
		e.append({
			"text": "%s %s · 행동력 %d" % ["✔ [장착중]" if is_eq else "○ [미장착]", String(sk.get("name", sid)), int(sk.get("ap_cost", 1))],
			"hint": String(sk.get("desc", "")),
			"cb": func():
				if is_eq:
					gs.unequip_active_skill(sid)
				else:
					var err := gs.equip_active_skill(sid)
					if err != "":
						gs.note(err)
				host._open_skill_loadout(),
			"keep": true,
		})
	e.append({"text": "▣ 장착 패시브 (%d/%d슬롯 · 지식 5랭크/직업 패시브는 상시)" % [gs.equipped_passive_skills.size(), mx_p]})
	for raw_pid in gs.learned_passives:
		var pid := String(raw_pid)
		var ep := gs._equip_passive_row(pid)
		var is_peq := pid in gs.equipped_passive_skills
		e.append({
			"text": "%s %s (%s)" % ["✔ [장착중]" if is_peq else "○ [미장착]", String(ep.get("name", pid)), String(ep.get("source", ""))],
			"hint": String(ep.get("desc", "")),
			"cb": func():
				if is_peq:
					gs.unequip_passive_skill(pid)
				else:
					var err := gs.equip_passive_skill(pid)
					if err != "":
						gs.note(err)
				host._open_skill_loadout(),
			"keep": true,
		})
	host.open_menu("전투 기술 · 패시브 편성", e)


static func _open_curriculum_log(host) -> void:
	var gs := GameState
	var FS := preload("res://scripts/systems/FacilitySystem.gd")
	var e := [
		{"text": "팔도 강론 수료 현황 — 향교 %d/34 · 사찰 %d/34 · 선도 %d/34 · 병영 %d/34" % [
			FS.track_completed_count("hyanggyo"), FS.track_completed_count("temple"),
			FS.track_completed_count("shrine"), FS.track_completed_count("drill")]},
	]
	var track_names := {"hyanggyo": "향교", "temple": "사찰", "shrine": "선도", "drill": "병영"}
	var cur_reg: Dictionary = DataDB.classes_doc.get("curriculum", {}).get(gs.current_region, {})
	e.append({"text": "▣ 현재 권역(%s) 강론 목록" % String(DataDB.region_row(gs.current_region).get("name", gs.current_region))})
	for trk in ["hyanggyo", "temple", "shrine", "drill"]:
		var done_lv := FS.lesson_tier_done(gs.current_region, trk)
		for l in cur_reg.get(trk, []):
			var lv := int(l.get("tier", 1))
			var st := "✔ 수료" if done_lv >= lv else ("○ 수강 가능" if done_lv + 1 == lv else "🔒 기초 선행 필요")
			e.append({"text": "[%s · %s] %s — %s" % [track_names[trk], "기초" if lv == 1 else "심화", String(l["title"]), st],
				"hint": String(l.get("summary", ""))})
	host.open_menu("팔도 강론 수료록", e)


static func _open_retire_cycle(host) -> void:
	var err := NewGamePlusSystem.can_retire_here()
	if err != "":
		GameState.note(err)
		return
	var calc := NewGamePlusSystem.calc_legacy_points()
	var e := [{"text": "현재까지의 위업으로 다음 회차 계승 점수 %d점을 얻습니다." % int(calc["total"])}]
	for line in calc["breakdown"]:
		e.append({"text": "   · " + String(line)})
	e.append({"text": "거점 %s의 단계(파견소 Lv.%d)와 발전도는 그대로 남습니다. 보관함·가방의 장비는 다음 회차 거점에서 택배(택배비·날짜)로 받아올 수 있고, 재료·음식 등은 사라집니다." % [OutpostSystem.home_name(), OutpostSystem.lv()]})
	e.append({"text": "── 가보('추억의 ○○') 1점 지정 — 점수 없이 다음 회차를 지니고 시작합니다(강화 수치 승계)"})
	e.append({"text": "가보 없이 여정 마감", "cb": func(): _retire(host, "")})
	for hid in NewGamePlusSystem.eligible_heirlooms():
		var sid := String(hid)
		e.append({"text": "추억의 %s 계승" % DataDB.display_name(sid), "icon": Assets.any_icon(sid), "cb": func(): _retire(host, sid)})
	host.open_menu("여정 마감 · 다음 회차 계승", e)


## 여정 마감 → 엔딩 크레딧 → 시작 화면. 기록은 상태가 지워지기 전에 떠 둔다
static func _retire(host, heirloom: String) -> void:
	var snap := CreditsRoll.snapshot()
	NewGamePlusSystem.retire_to_ngplus(heirloom)
	CreditsRoll.roll(host, "retire", snap, host._title_screen)


static func _open_ngplus_setup(host, selected_perks: Array = []) -> void:
	var meta := NewGamePlusSystem.load_meta()
	if meta.is_empty():
		QuickStart.set_on(false)  # 시험 회차를 열지 못했으면 시작 화면은 다시 실제 여정의 것
		GameState.note("이전 회차 완결 기록이 없습니다.")
		return
	var budget := int(meta.get("legacy_points", 0))
	var spent := 0
	for p in selected_perks:
		spent += NewGamePlusSystem.perk_cost(String(p))
	var e := [{"text": "제%d회차 준비 — 사용 가능 계승 점수: %d / %d점 (선택 %d종)" % [int(meta.get("cycles_cleared", 1)) + 1, budget - spent, budget, selected_perks.size()]}]
	for perk in NewGamePlusSystem.perks():
		var pid := String(perk["id"])
		var pcost := int(perk["cost"])
		var on := pid in selected_perks
		var can_add := on or (spent + pcost <= budget)
		e.append({
			"text": "[%s] %s (%d점)" % ["✔ 선택" if on else "□", String(perk["name"]), pcost],
			"hint": String(perk.get("desc", "")),
			"disabled": not can_add,
			"cb": func():
				var nxt := selected_perks.duplicate()
				if on:
					nxt.erase(pid)
				else:
					nxt.append(pid)
				host._open_ngplus_setup(nxt),
			"keep": true,
		})
	e.append({"text": "▶ 주인공 선택 후 다음 회차 출발", "cb": func(): host._open_ngplus_hero(selected_perks), "keep": true})
	e.append({"text": "← 시작 화면", "cb": host._title_screen, "keep": true})
	host.open_menu("다회차(NG+) 계승 특전 선택", e)


static func _open_ngplus_hero(host, chosen_perks: Array) -> void:
	var e := [{"text": "선택한 특전 %d종을 가지고 출발할 주인공을 고르세요." % chosen_perks.size()}]
	for sc in DataDB.table("23_tutorial.json", "scenarios"):
		var cls := String(sc["class"])
		var sid := String(sc["id"])
		e.append({"text": "★ %s · 난이도 %s" % [sc["name"], DataDB.class_row(cls).get("difficulty", "보통")], "hint": String(sc.get("desc", "")), "icon": Assets.class_icon(cls), "cb": func():
			var err := NewGamePlusSystem.start_ng_plus(cls, sid, chosen_perks)
			if err != "":
				GameState.note(err)
			else:
				SideSystems.refresh_bounties()
				host._after_start()
		})
	for c in DataDB.table("19_classes_knowledge.json", "classes"):
		var cid := String(c["id"])
		e.append({"text": "[%s] 한양 출발 · 난이도 %s" % [String(c["name"]), c.get("difficulty", "보통")], "hint": String(c.get("desc", "")), "icon": Assets.class_icon(cid), "cb": func():
			var err := NewGamePlusSystem.start_ng_plus(cid, "", chosen_perks)
			if err != "":
				GameState.note(err)
			else:
				SideSystems.refresh_bounties()
				host._after_start()
		})
	e.append({"text": "← 특전 다시 고르기", "cb": func(): host._open_ngplus_setup(chosen_perks), "keep": true})
	host.open_menu("다회차(NG+) 주인공 선택", e)
