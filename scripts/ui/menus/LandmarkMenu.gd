class_name LandmarkMenu
extends RefCounted
## 명소·유산 화면 (Main 에서 분리).


## 명소 종류별 "여기서 무엇을 얻나" 한 줄
const USE_BLURB := {
	"palace": "왕실 참배로 명성 가호를 얻고, 모은 유물을 봉납해 보상을 받습니다.",
	"gyujanggak": "돈과 시간을 들여 책을 파고들면 학문 숙련(지식 경험)이 오릅니다.",
	"podocheong": "수배범 정보를 보고 군사 훈련으로 전투력을 올립니다.",
	"merchant_hq": "전국 시세를 보고 투자 배당을 받고 무역 의뢰를 엽니다.",
	"observatory": "날씨 예보를 보고 근처 권역의 소문을 알아냅니다.",
	"pavilion": "시회를 열어 피로를 풀고 소문을 얻습니다.",
	"master_gongbang": "재료를 아끼고 대성공 확률이 높은 명장 제작을 합니다.",
	"waegwan": "해상 진귀 물산을 사고 바다 무역과 뱃길을 엽니다.",
	"monument": "하루 한 번 순례하면 피로가 풀리고 지식이 조금 오릅니다. 내력은 도감에 기록됩니다.",
}


static func _open_landmark(host, lm_id: String) -> void:
	var lm := DataDB.landmark(lm_id)
	if lm.is_empty():
		return
	host.city.select_landmark(lm)
	var first := GameState.visit_landmark(lm_id)
	if first:
		EventSystem.check_triggers()
		var lines: Array = lm.get("cutscene", [])
		if not lines.is_empty():
			GameState.request_dialogue({
				"bg": LandmarkSystem.bg_path(lm),
				"lines": lines,
				"title": String(lm.get("name", lm_id)),
				"key": "landmark:" + lm_id,
			}, func(_c): host._open_landmark_menu(lm_id))
			return
	host._open_landmark_menu(lm_id)


static func _open_landmark_menu(host, lm_id: String) -> void:
	var lm := DataDB.landmark(lm_id)
	if lm.is_empty():
		return
	var entries := []
	for a in LandmarkSystem.actions(lm_id):
		entries.append({
			"text": a["text"],
			"hint": a.get("hint", ""),
			"disabled": a.get("disabled", false),
			"icon": FacilityMenu.action_icon("", String(a["id"])),
			"cb": host._landmark_action.bind(lm_id, String(a["id"])),
		})
	var arch := String(lm.get("archetype", "monument"))
	var intro := String(lm.get("desc", ""))
	if USE_BLURB.has(arch):
		intro += ("\n" if intro != "" else "") + "▶ " + String(USE_BLURB[arch])
	FacilityMenu.open_cards(host, "%s · %s" % [DataDB.display_name(GameState.current_node), String(lm.get("name", lm_id))], entries, intro)


static func _landmark_action(host, lm_id: String, aid: String) -> void:
	var gs := GameState
	var lm := DataDB.landmark(lm_id)
	if aid.begins_with("her:"):
		host._heritage_node(aid.substr(4))
		return
	if aid == "view_illust":
		var lines: Array = lm.get("cutscene", [])
		if lines.is_empty():
			lines = [{"who": "narration", "text": String(lm.get("desc", lm.get("name", "")))}]
		GameState.request_dialogue({
			"bg": LandmarkSystem.bg_path(lm),
			"lines": lines,
			"title": String(lm.get("name", lm_id)),
			"key": "landmark_view:" + lm_id,
		}, func(_c): host._open_landmark_menu(lm_id))
		return
	var res := LandmarkSystem.execute(lm_id, aid)
	var err := String(res.get("err", ""))
	if err != "":
		gs.note(err)
		return
	match String(res.get("open", "")):
		"heritage_pending": host._open_pending()
		"open_codex": host._open_codex()
		"bounty_board": host._open_bounties()
		"trade": host._open_trade()
		"craft": host._open_craft("landmark")
		"takbon": host._do_takbon()
		"shop": host._open_shop("luxury" if lm_id == "lm_hanyang_yukuijeon" else ("waegwan" if String(DataDB.landmark(lm_id).get("archetype", "")) == "waegwan" else ""))
		"ferry": host._open_ferry()


static func _heritage_node(host, her_id: String) -> void:
	var gs := GameState
	var st := String(gs.heritage_state.get(her_id, ""))
	if st == "":
		var ll := HeritageSystem.lore_lock(her_id)
		if ll != "":
			host._lore_locked(her_id, ll)
			return
		var err := HeritageSystem.can_visit(her_id)
		if err != "":
			gs.note(err)
			return
		var mg := HeritageSystem.required_minigame(DataDB.get_row(her_id))
		if mg == "":
			if HeritageSystem.visit(her_id, true) == "":
				host._heritage_found(her_id)
		else:
			gs.note("유적 조사: %s" % DataDB.minigame(mg).get("name", mg))
			host._play_field_mg(mg, host._on_investigate_done.bind(her_id), HeritageSystem.minigame_overrides(her_id))
	elif st == "pending":
		gs.note("%s — 유물은 배낭에 있습니다. 관아·향교에서 봉납하거나 골동상에 팔 수 있습니다." % DataDB.display_name(her_id))
	else:
		RouteQueue.on_node_visited(her_id)
		gs.note("%s — 이미 답사 완료(%s)" % [DataDB.display_name(her_id), st])


## 전설 퀘스트로 잠긴 국보급 유산: 사유 + 바로 수락
static func _lore_locked(host, her_id: String, reason: String) -> void:
	var qid := DataDB.lore_gate(her_id)
	var q := DataDB.get_row(qid)
	var e := [{"text": reason}]
	if not q.is_empty() and not GameState.active_quests.has(qid):
		var lock := RouteQueue.lock_reason(q)
		e.append({"text": "전설 따라가기 — %s" % RouteQueue.describe(q["route"]), "disabled": lock != "", "hint": lock, "cb": func(): GameState.request_dialogue(RouteQueue.offer_scene(q), func(choice: String):
			if choice == "accept":
				RouteQueue.start_quest(q))})
	elif GameState.active_quests.has(qid):
		e.append({"text": "다음 목적지: %s" % DataDB.display_name(RouteQueue.current_target(qid))})
	host.open_menu(DataDB.display_name(her_id), e)


static func _on_investigate_done(host, ok: bool, her_id: String) -> void:
	if HeritageSystem.visit(her_id, ok) == "" and ok:
		host._heritage_found(her_id)


## 발견하면 창을 띄우지 않는다. 유물은 visit() 이 배낭에 넣고 알림도 남긴다.
static func _heritage_found(host, her_id: String) -> void:
	GameState.note("유물은 배낭에 넣었습니다. 관아·향교에서 봉납하거나 골동상에 팔 수 있습니다.")
	var her := DataDB.get_row(her_id)
	var nid := String(her.get("node", GameState.current_node))
	var lines := ["%d등급 · %s" % [int(her.get("tier", 1)), HeritageSystem.reward_type_label(HeritageSystem.reward_type(her))]]
	if her.has("designation"):
		lines.append(String(her["designation"]))
	lines.append("유물은 배낭에 넣었습니다 — 관아·향교에 봉납하거나 골동상에 팔 수 있습니다.")
	var after := Callable()
	if IntroView.HERITAGE_CLIPS.has(her_id):
		after = func(): IntroView.cutscene([IntroView.HERITAGE_CLIPS[her_id]], her_id)
	var photo := MuseumLink.photo(her_id)
	if DemoMode.on() and her_id == DemoMode.HALL and not photo.is_empty():  # 체험: 문답을 마치면 옛 사진을 한 번 보여 준다
		after = func(): DiscoveryReveal.show_reveal(host, "옛 사진으로 보는 관덕정", String(photo["name"]), Assets.tex(photo["path"]),
			[String(photo["note"]).get_slice("\n", 1), "다른 유산의 옛 사진은 도감에서 [옛 사진 보기]로 볼 수 있습니다."])
	DiscoveryReveal.show_reveal(host, "새 유산 발견", DataDB.display_name(her_id),
		DiscoveryReveal.first_texture(["res://assets/codex/heritage/%s.png" % her_id, "res://assets/scenes/heritage/%s.png" % her_id, "res://assets/scenes/nodes/%s.png" % nid]), lines, after)


static func _resolve_her(host, her_id: String, choice: String) -> void:
	var err := HeritageSystem.resolve(her_id, choice)
	if err != "":
		GameState.note(err)


## 유물 봉납(관아·향교) · 매각(골동상·암시장). fac 가 비면 이 고을에 있는 곳으로.
static func _open_pending(host, fac: String = "") -> void:
	if fac == "":
		for v in HeritageSystem.DONATE_VENUES + HeritageSystem.SELL_VENUES:
			if DataDB.node_has(GameState.current_node, String(v)):
				fac = String(v)
				break
	if fac == "":
		GameState.note("유물은 관아·향교에서 봉납하거나 골동상·암시장에서 팔 수 있습니다.")
		return
	host._close_all_modals()
	host.grid_modal.open_relic(fac)


static func _play_field_mg(host, mg_id: String, cb: Callable, overrides: Dictionary = {}) -> void:
	var mg := MinigameBase.create_from_catalog(mg_id, overrides)
	if mg == null:
		cb.call(true)
		return
	host.menu.hide()
	host.mg_host.mouse_filter = Control.MOUSE_FILTER_STOP
	host.mg_host.add_child(mg)
	AudioManager.play_bgm("minigame")
	mg.finished.connect(host._on_field_mg_done.bind(cb))


static func _on_field_mg_done(host, ok: bool, cb: Callable) -> void:
	host.mg_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	AudioManager.play_sfx("mg_ok" if ok else "mg_fail")
	if host.city != null and host.city.visible:
		AudioManager.play_city_bgm()
	else:
		AudioManager.play_field_bgm()
	cb.call(ok)
	host._pump_dialogue.call_deferred()


static func _do_takbon(host) -> void:
	var err := SideSystems.takbon_can()
	if err != "":
		GameState.note(err)
		return
	var mg := MinigameBase.create_from_catalog("mg_takbon")
	if mg == null:
		return
	mg.params = mg.params.duplicate()
	mg.params["sheet"] = int(SideSystems.takbon_sheets_here()[0])
	host.menu.hide()
	host.mg_host.mouse_filter = Control.MOUSE_FILTER_STOP
	host.mg_host.add_child(mg)
	AudioManager.play_bgm("minigame")
	mg.finished.connect(host._on_field_mg_done.bind(func(ok): SideSystems.takbon_done(ok)))
