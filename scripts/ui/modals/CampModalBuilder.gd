class_name CampModalBuilder
extends RefCounted
## 야영 · 밤 활동 · 동료 선물 UI 빌더 (Main.gd 에서 분리).


static func open_camp(main) -> void:
	var gs := GameState
	var e := [
		{"text": "자동 배식 후 활동 고르기", "hint": "가성비·신선도순 자동 섭취", "cb": func(): open_camp_activity(main, "__auto"), "keep": true},
		{"text": "식사 거르고 야영하기", "hint": "식량 소모 없음", "cb": func(): open_camp_activity(main, "none"), "keep": true},
		{"text": "모닥불 화로 (요리 · 탕약 달이기)", "hint": "조리서·의서 기반 야외 제작", "cb": func(): CraftModalBuilder.open_craft(main)},
	]
	if not gs.party.is_empty() or not gs.companions.is_empty():
		e.append({"text": "동료에게 선물 건네기", "hint": "선물·특산물로 친밀도 상승 (동료당 일 1회)", "cb": func(): open_gift_menu(main, true), "keep": true})
	for id in gs.inventory.keys():
		var r := DataDB.get_row(String(id))
		var sat := float(r.get("satiety", r.get("effect", {}).get("satiety", 0)))
		if sat <= 0 or String(r.get("kind", "")) == "staple":
			continue
		var fid := String(id)
		e.append({"text": "%s ×%d 먹기 (포만 +%.0f)" % [gs.item_display_name(fid), int(gs.inventory[id]), sat],
			"icon": Assets.any_icon(fid), "cb": func(): open_camp_activity(main, fid), "keep": true})
	main.open_menu("야영 — 식량 선택", e)


static func open_camp_activity(main, food_choice: String) -> void:
	var gs := GameState
	var act_done := int(gs.daily_limits.get("camp_act", -1)) == gs.day()
	var e := [
		{"text": "일반 야영 휴식", "hint": "피로 회복 · 동행 친밀도 +3", "cb": func(): exec_camp(food_choice, "rest")},
		{"text": "풍류 가무 공연 (일 1회)", "disabled": act_done,
			"hint": "오늘 활동 완료" if act_done else "예+28 · 친밀도 추가 상승 · 풍류명인 사기 보너스", "cb": func(): exec_camp(food_choice, "perform")},
		{"text": "선도 야영 명상 (일 1회)", "disabled": act_done,
			"hint": "오늘 활동 완료" if act_done else "선+25 · 피로 8 추가 회복 (상한 7랭크)", "cb": func(): exec_camp(food_choice, "meditate")},
		{"text": "행장 수선 손질 (일 1회)", "disabled": act_done,
			"hint": "오늘 활동 완료" if act_done else "공+16 · 장착 행장 내구도 +15%", "cb": func(): exec_camp(food_choice, "tinker")},
		{"text": "모닥불 화로 열기 (요리·탕약)", "hint": "제작 목록으로 이동", "cb": func(): CraftModalBuilder.open_craft(main)},
	]
	main.open_menu("야영 — 밤 활동 선택", e)


static func exec_camp(food_choice: String, activity: String) -> void:
	var fid := "" if food_choice == "__auto" else food_choice
	SurvivalSystem.camp(fid, activity)
	AudioManager.play_sfx("camp_fire")
	GameState.bump("camp")
	SideSystems.reveal_by_skill("camp")


static func open_gift_menu(main, from_camp: bool) -> void:
	var gs := GameState
	var pref_ko := {"scholar": "문인·서책 선호", "spiritual": "향·신물 선호", "artisan": "공예·풍미 선호"}
	var e := []
	var cids := gs.party.duplicate() if from_camp else gs.companions.keys()
	for raw_cid in cids:
		var cid := String(raw_cid)
		if gs.dispatch.has(cid):
			continue
		var done := int(gs.daily_limits.get("gift:" + cid, -1)) == gs.day()
		var pref := CompanionSystem.gift_pref(cid)
		e.append({"text": "%s (친밀도 %d/100 · %s)" % [DataDB.display_name(cid), CompanionSystem.bond_of(cid), String(pref_ko.get(pref, ""))],
			"hint": "오늘 선물 완료" if done else "선물 고르기", "disabled": done,
			"cb": func(): open_gift_items(main, cid, from_camp), "keep": true})
	if e.is_empty():
		e.append({"text": "선물을 줄 수 있는 동료가 없습니다."})
	main.open_menu("동료 선물 — 대상 선택", e)


static func open_gift_items(main, cid: String, from_camp: bool) -> void:
	var gs := GameState
	var e := []
	for raw_id in gs.inventory.keys():
		var iid := String(raw_id)
		if int(gs.inventory[raw_id]) <= 0 or not CompanionSystem.is_gift_item(iid):
			continue
		var pv := CompanionSystem.gift_bond_preview(cid, iid)
		var tag := " ★선호" if bool(pv["matched"]) else ""
		e.append({"text": "%s ×%d%s (친밀도 +%d)" % [gs.item_display_name(iid), int(gs.inventory[raw_id]), tag, int(pv["final"])],
			"icon": Assets.any_icon(iid),
			"cb": func():
				var g_err := CompanionSystem.give_gift(cid, iid, from_camp)
				if g_err != "":
					gs.note(g_err)})
	if e.is_empty():
		e.append({"text": "보유 중인 선물·풍미품·특산물이 없습니다(공방·객주·장터에서 마련하세요)."})
	main.open_menu("%s에게 선물 건네기" % DataDB.display_name(cid), e)
