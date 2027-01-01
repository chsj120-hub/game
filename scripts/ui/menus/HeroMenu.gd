class_name HeroMenu
extends RefCounted
## 지식·기술·수련 기록·재시작(은퇴·새 회차) 화면 (Main 에서 분리).


static func _open_knowledge(host) -> void:
	var gs := GameState
	var names: Dictionary = DataDB.classes_doc.get("knowledge", {}).get("names", {})
	var pk := gs.party_knowledge()
	var cp: Dictionary = DataDB.class_row(gs.class_id).get("passive", {})
	var e := []
	if not host.in_battle:  # 싸우는 중에는 바꿔도 이번 싸움에 쓰이지 않는다
		e.append({"text": "기술 갈아 끼우기 (기술 %d/%d · 솜씨 %d/%d)" % [gs.equipped_active_skills.size(), gs.active_skill_slots(), gs.equipped_passive_skills.size(), gs.passive_skill_slots()],
			"hint": "[인물과 장비 → 기술]이 열립니다", "cb": host._open_skill_loadout})
	e.append_array([
		{"text": "팔도 강론 수료록", "icon": Assets.fac_icon("books"),
			"hint": "향교·사찰·명상·병영에서 배운 것", "cb": host._open_curriculum_log, "keep": true},
		{"text": "타고난 솜씨", "head": true},
		{"note": true, "glyph": "본", "text": "「%s」" % cp.get("name", ""), "tag": "늘 켜짐", "hint": HelpText.innate(gs.class_id), "tip": "주인공이 처음부터 지닌 솜씨입니다. 자리를 차지하지 않고 늘 힘을 냅니다."},
		{"text": "여덟 가지 지식", "head": true},
	])
	for k in GameState.KNOWLEDGE_KEYS:
		var r := int(gs.knowledge.get(k, 0))
		var got := int(gs.knowledge_xp.get(k, 0))
		var need := Balance.knowledge_xp_to_next(maxi(1, r))
		var nm := String(names.get(k, k))
		e.append({"note": true, "glyph": nm.left(1), "text": nm, "tag": "%d단계" % r, "hint": "%s\n일행과 합쳐 %d단계 · 다음까지 %d" % [HelpText.know(k), int(pk.get(k, 0)), maxi(0, need - got)], "bar": [got, need], "tip": HelpText.know_tip(k)})
	e.append({"text": "유교·불교·선도 기술은 그 지식만큼, 그 밖의 공격은 나머지 다섯 지식 가운데 가장 높은 것만큼 한 단계마다 피해가 8% 늘어납니다."})
	e.append({"text": "5단계 특기", "head": true})
	for p in DataDB.classes_doc.get("four_passives", []):
		var on: bool = gs.has_life_passive(String(p["id"]))
		var want: PackedStringArray = []
		for k in p["req"]:
			want.append("%s %d단계" % [names.get(k, k), int(p["req"][k])])
		e.append({"note": true, "glyph": String(names.get(p["req"].keys()[0], "특")).left(1), "text": "「%s」" % p["name"], "tag": "열림" if on else "",
			"hint": String(HelpText.FOUR.get(String(p["id"]), "")) + ("" if on else "\n%s가 되면 열립니다" % " · ".join(want)), "off": not on})
	host.open_menu("지식과 솜씨", e)


static func _open_skill_loadout(host) -> void:
	host._close_all_modals()
	host.grid_modal.open_skills()


static func _open_curriculum_log(host) -> void:
	var gs := GameState
	var FS := preload("res://scripts/systems/FacilitySystem.gd")
	var e := [
		{"text": "마친 강론 — 향교 %d/34 · 사찰 %d/34 · 선도 %d/34 · 병영 %d/34" % [
			FS.track_completed_count("hyanggyo"), FS.track_completed_count("temple"),
			FS.track_completed_count("shrine"), FS.track_completed_count("drill")]},
	]
	var track_names := {"hyanggyo": "향교", "temple": "사찰", "shrine": "선도", "drill": "병영"}
	var cur_reg: Dictionary = DataDB.classes_doc.get("curriculum", {}).get(gs.current_region, {})
	e.append({"head": true, "text": "%s의 강론" % String(DataDB.region_row(gs.current_region).get("name", gs.current_region))})
	for trk in ["hyanggyo", "temple", "shrine", "drill"]:
		var done_lv := FS.lesson_tier_done(gs.current_region, trk)
		for l in cur_reg.get(trk, []):
			var lv := int(l.get("tier", 1))
			var st := "마침" if done_lv >= lv else ("들을 수 있음" if done_lv + 1 == lv else "기초부터")
			e.append({"note": true, "glyph": String(track_names[trk]).left(1), "text": String(l["title"]), "tag": st, "off": done_lv + 1 < lv,
				"hint": "%s %s%s" % [track_names[trk], "기초" if lv == 1 else "심화", " · " + String(l["summary"]) if String(l.get("summary", "")) != "" else ""]})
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
	e.append({"text": "거점 %s의 단계(파견소 %d단계)와 발전도는 그대로 남습니다. 보관함·가방의 장비는 다음 회차 거점에서 택배(택배비·날짜)로 받아올 수 있고, 재료·음식 등은 사라집니다." % [OutpostSystem.home_name(), OutpostSystem.lv()]})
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
