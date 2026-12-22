class_name CampModalBuilder
extends RefCounted
## 야영 실행 · 동료 선물 UI (Main.gd 에서 분리). 야영 고르기 화면은 CampView.gd.


static func open_camp(main) -> void:
	main._close_all_modals()
	main.camp_view.open()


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
			"hint": "오늘 선물 완료" if done else "선물 고르기", "disabled": done, "icon": Assets.portrait(cid),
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
