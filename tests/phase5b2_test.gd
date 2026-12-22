extends SceneTree
## Phase 5B-2 + 누락 SFX 29종 + 빈 UI/아이콘 6종 통합 회귀 테스트:
## 1) 28_audio.json 신규 효과음 29종 키/음원 파일 로드 확인
## 2) 신규 UI 9-패치·클래스·공통 아이콘 6종 및 Assets.panel_style("dialogue") 확인
## 3) unlock_requirements (대동여지도 22첩 · 삼국 보물 보유/기증 양쪽 허용) 검증
## 4) hidden_boss 결전 대기(ready=true) · 보스전 시작 · 승리 완료 보상(eq_samhan_dragon_seal, 칭호, 30,000냥) 검증
## 5) 영웅 3인(김만덕·박문수·전우치) 제6장 진엔딩 해금 · 김만덕 조운선 자동 개시 · 진엔딩 달성 검증

var main: Control
var gs
var fail := false


func _initialize() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("[PHASE5B2] ", ("✓ " if ok else "✗ ") + what)
	if not ok:
		fail = true


func _run() -> void:
	for i in 5:
		await process_frame
	gs = root.get_node("/root/GameState")
	var audio = root.get_node("/root/AudioManager")
	var db = root.get_node("/root/DataDB")
	var assets = root.get_node("/root/Assets")
	var RQ = load("res://scripts/systems/RouteQueue.gd")
	var ES = load("res://scripts/systems/EventSystem.gd")
	root.get_node("/root/Settings").data["tutorial"] = false

	# 1. 누락 SFX 29종 전부 28_audio.json 등록 및 스트림 로드 확인
	var sfx_keys := [
		"se_abacus_click", "se_bandit_laugh", "se_bandit_taunt", "se_breath_in",
		"se_coin_jingle", "se_drum_soft", "se_fan_flutter", "se_footstep_heavy",
		"se_footstep_light", "se_heavy_breath", "se_laugh", "se_mocking_laugh",
		"se_monster_faint", "se_monster_growl", "se_monster_laugh", "se_pant",
		"se_pirate_laugh", "se_scroll_open", "se_sigh", "se_sword_break",
		"se_sword_clash", "se_sword_sheath", "se_sword_sheathe", "se_victory_fanfare",
		"se_wave_crash", "se_wave_soft", "se_wind_blow", "se_wind_chime", "se_wind_soft",
	]
	var sfx_ok := 0
	for sk in sfx_keys:
		audio.play_sfx(sk, 0.0)
		var p := String(audio.catalog().get("sfx", {}).get(sk, {}).get("path", ""))
		if p != "" and ResourceLoader.exists(p):
			sfx_ok += 1
	check(sfx_ok == 29, "누락 SFX 29종 카탈로그 등록 및 오디오 파일 존재 (%d/29)" % sfx_ok)

	# 2. 빈 UI·클래스 아이콘 6종 로드 및 dialogue 9-패치 연결 확인
	var ui_ok := true
	for cid in ["cls_eosa", "cls_merchant", "cls_dosa"]:
		if assets.class_icon(cid) == null:
			ui_ok = false
	if assets.tex("res://assets/icons/common/icon_scroll_jokja.png") == null:
		ui_ok = false
	if assets.tex("res://assets/ui/panels/dashboard_frame.png") == null:
		ui_ok = false
	var dlg_sb = assets.panel_style("dialogue", Color(0.08, 0.06, 0.04, 0.93), Color(0.85, 0.68, 0.35))
	check(ui_ok and dlg_sb is StyleBoxTexture, "빈 UI·클래스 아이콘 6종 로드 & dialogue 9-패치 스타일 연결")
	main.codex_quest_modal.open_codex("용어 사전")
	await process_frame
	var gfl = main.codex_quest_modal.body_box.get_node_or_null("GlossFlow")
	check(gfl != null and gfl.get_child_count() >= 26, "도감 [용어 사전] 탭 glossary 26어 이상 버튼 표시 (%d)" % (gfl.get_child_count() if gfl else 0))
	main.codex_quest_modal.close()

	# 3. unlock_requirements & hidden_boss (김만덕 시나리오로 시작)
	main._new_game("merchant", "sc_jeju_mandeok")
	await process_frame
	gs.ending_seen = true
	gs.rank = 5

	var q_daedong: Dictionary = db.get_row("q_nat_daedong_22")
	var q_samguk: Dictionary = db.get_row("q_nat_samguk_treasures_boss")
	check(RQ.story_available(q_daedong) and RQ.story_available(q_samguk), "엔딩 후 포스트엔딩 퀘스트 2종 목록 노출")
	var lk_before: String = RQ.lock_reason(q_daedong)
	check(lk_before != "", "대동여지도 22첩 unlock_requirements 미충족 시 잠금 (%s)" % lk_before)

	# 대동여지도 22첩 조건 전부 충족시켜 해금 확인
	for r in db.regions():
		var rid := String(r["id"])
		var nodes: Array = db.nodes_in(rid)
		if not nodes.is_empty():
			gs.town_dev[String(nodes[0]["id"])] = 3
		for n in nodes:
			var nid := String(n["id"])
			gs.visited_nodes[nid] = true
			if bool(n.get("hidden", false)):
				gs.discovered[nid] = true
	check(RQ.lock_reason(q_daedong) == "", "대동여지도 22첩 전 권역 조건 충족 시 해금")

	# 삼국 보물 조건: 1개는 기증(heritage_state), 2개는 아이템 보유(eq_her_*) 혼합 판정 확인
	check(RQ.lock_reason(q_samguk) != "", "삼국 보물 미보유 시 잠금")
	gs.heritage_state["her_136"] = "donate"
	gs.add_item("eq_her_n123")
	gs.add_item("eq_her_n084")
	check(RQ.lock_reason(q_samguk) == "", "삼국 보물 보유/기증 혼합 충족 시 해금")

	# 4. hidden_boss 진행 -> 마지막 노드 도착 시 ready=true 대기 -> 승리 완료 보상
	var started_hb: bool = RQ.start_quest(q_samguk)
	check(started_hb and gs.active_quests.has("q_nat_samguk_treasures_boss"), "삼국 보물 히든 보스 퀘스트 수락")
	for step_nid in q_samguk["route"]:
		gs.current_node = String(step_nid)
		RQ.on_node_visited(String(step_nid))
	var aq: Dictionary = gs.active_quests.get("q_nat_samguk_treasures_boss", {})
	check(bool(aq.get("ready", false)) and aq.has("hidden_boss"), "마지막 노드 도착 시 숨은 보스 결전 대기(ready=true)")

	# _start_hidden_boss 호출 → 전투 진입 및 승리 처리
	main._start_hidden_boss(aq["hidden_boss"], "q_nat_samguk_treasures_boss")
	await process_frame
	check(main.in_battle and String(main.battle.quest_id) == "q_nat_samguk_treasures_boss", "숨은 보스 결전 전투 진입")
	var money_before := int(gs.money)
	main._on_battle_finished("victory", {"money": 0, "reputation": 0, "rep_boss": 500, "drops": [], "killed": ["en_samhan_imperial_dragon"]})
	await process_frame
	check("q_nat_samguk_treasures_boss" in gs.completed_quests and gs.has_item("eq_samhan_dragon_seal") and gs.money >= money_before + 30000 and bool(gs.flags.get("title:삼한일통의 계승자", false)), "숨은 보스 승리 → 삼한 황룡 옥새·엽전·칭호 지급 & boss_win=%d" % int(gs.counters.get("boss_win", 0)))

	# 5. 영웅 3인 제6장 진엔딩 확장 검증
	# 5A. 김만덕 5장 완결 시 ch6_unlocked + 조운선 자동 개시 + 조건 충족 시 진엔딩
	main._new_game("merchant", "sc_jeju_mandeok")
	await process_frame
	gs.events_state["ev_main_mandeok"]["chapter"] = 4
	gs.events_state["ev_main_mandeok"]["stage"] = 0
	ES.complete("ev_main_mandeok")
	check(bool(gs.flags.get("ch6_unlocked", false)) and ES.is_active("ev_main_nation_joun_sea_loop"), "김만덕 5장 완결 → 6장 해금 & 삼남 조운선 시나리오 자동 개시")
	gs.add_money(20000)
	gs.town_dev["ND_17_CITY_JEJUMOKJEJUEUPSEONG"] = 3
	for nid in ["ND_02_CITY_HANYANGGYEONGJO", "ND_07_CITY_JEONJUJEONRAGAMYEONG", "ND_09_CITY_GYEONGJUBU", "ND_04_CITY_WONJUGANGWONGAMYEONG", "ND_13_CITY_PYEONGYANGBU"]:
		gs.visited_nodes[nid] = true
	gs.completed_quests.append("q_nat_jangbogo_cheonghaejin")
	gs.completed_quests.append("q_nat_silk_cotton_road")
	gs.events_state["ev_main_nation_joun_sea_loop"]["status"] = "done"
	check(ES.check_true_ending() and bool(gs.flags.get("ch6_completed", false)), "김만덕 제6장 진엔딩 조건 달성 판정")

	# 5B. 박문수(조선통신사) & 전우치(백두~한라) 6장 상태 확인
	main._new_game("eosa", "sc_nation_tongsinsa")
	await process_frame
	gs.events_state["ev_main_nation_tongsinsa"]["chapter"] = 4
	ES.complete("ev_main_nation_tongsinsa")
	var st_pm: Dictionary = ES.hero_6ch_status()
	check(bool(gs.flags.get("ch6_unlocked", false)) and String(st_pm.get("title", "")).contains("박문수"), "박문수 5장 완결 → 6장 목표 체크리스트 활성")

	main._new_game("dosa", "sc_nation_baekdu_halla")
	await process_frame
	gs.events_state["ev_main_nation_baekdu_halla"]["chapter"] = 4
	ES.complete("ev_main_nation_baekdu_halla")
	var st_jw: Dictionary = ES.hero_6ch_status()
	check(bool(gs.flags.get("ch6_unlocked", false)) and String(st_jw.get("title", "")).contains("전우치"), "전우치 5장 완결 → 6장 목표 체크리스트 활성")

	print("[PHASE5B2] ", "ALL PASS" if not fail else "FAIL")
	quit(1 if fail else 0)
