extends SceneTree
## Phase 4 (Part 1: plinkfx 효과음 20종 + 오디오 훅) 검증 테스트.

var main: Control
var gs
var am
var fail := false


func _initialize() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("[PHASE4] ", ("✓ " if ok else "✗ ") + what)
	if not ok:
		fail = true


func _run() -> void:
	for i in 5:
		await process_frame
	gs = root.get_node("/root/GameState")
	am = root.get_node("/root/AudioManager")
	root.get_node("/root/Settings").data["tutorial"] = false
	main._new_game("merchant", "sc_jeju_mandeok")
	await process_frame

	# 1. 28_audio.json의 20종 SFX .ogg 로드 및 길이 확인
	var sfx_map: Dictionary = am.catalog().get("sfx", {})
	var loaded := 0
	var playable := 0
	for key in sfx_map.keys():
		var path := String(sfx_map[key].get("path", ""))
		if ResourceLoader.exists(path):
			var st := load(path)
			if st is AudioStreamOggVorbis and st.get_length() > 0.0:
				loaded += 1
		am.play_sfx(String(key))
		if am.last_sfx == String(key):
			playable += 1
	check(sfx_map.size() >= 20 and loaded == sfx_map.size(), "SFX 전체 OGG 리소스 로드 (%d/%d)" % [loaded, sfx_map.size()])
	check(playable == sfx_map.size(), "SFX 전체 AudioManager 재생 기록 (%d/%d)" % [playable, sfx_map.size()])

	# 2. play_city_bgm() 사찰/일반 거점 분기
	gs.current_node = "ND_17_TEMPLE_JEJUWONDANGBONGBULTAPSA"
	am.play_city_bgm()
	check(am.last_bgm == "temple", "사찰 거점 BGM 선택 (temple)")
	gs.current_node = "ND_17_CITY_JEJUMOKJEJUEUPSEONG"
	am.play_city_bgm()
	check(am.last_bgm == "city", "일반 거점 BGM 선택 (city)")

	# 3. 승급·모달 탭 오디오 훅 확인
	gs.reputation = 999999
	am.last_sfx = ""
	var ok_prom: bool = gs.promote()
	check(ok_prom and am.last_sfx == "rank_up", "신분 승급 시 rank_up 효과음 연결")

	am.last_sfx = ""
	main.ledger_modal._set_tab(1)
	check(am.last_sfx == "page_turn", "TradeLedgerModal 탭 전환 시 page_turn 연결")

	am.last_sfx = ""
	main.codex_quest_modal._set_tab("전설")
	check(am.last_sfx == "page_turn", "CodexQuestModal 탭 전환 시 page_turn 연결")

	# 4. Suno BGM 기본 12곡 OGG 로드·루프 + 확장 18슬롯 fallback 라우팅 + 17권역 배경 + 초반 시나리오 확인
	var bgm_map: Dictionary = am.catalog().get("bgm", {})
	var core_total := 0
	var core_ok := 0
	var fb_total := 0
	var fb_ok := 0
	for bkey in bgm_map.keys():
		var entry: Dictionary = bgm_map[bkey]
		var bpath := String(entry.get("path", ""))
		var fb := String(entry.get("fallback", ""))
		if fb == "":
			core_total += 1
			if ResourceLoader.exists(bpath):
				var bst := load(bpath)
				am.play_bgm(String(bkey), 0.0)
				if bst is AudioStreamOggVorbis and bst.get_length() > 10.0 and bst.loop:
					core_ok += 1
		else:
			fb_total += 1
			if ResourceLoader.exists(bpath):
				var bst2 := load(bpath)
				if bst2 is AudioStreamOggVorbis and bst2.get_length() > 10.0 and bst2.loop:
					fb_ok += 1
			elif am.has_bgm_file(am._resolve_bgm_key(String(bkey))):
				fb_ok += 1
	check(core_total >= 12 and core_ok == core_total and fb_ok == fb_total and bgm_map.size() >= 30,
		"Suno BGM 기본 %d/%d + 대기 슬롯 fallback %d/%d (총 %d)" % [core_ok, core_total, fb_ok, fb_total, bgm_map.size()])

	var db = root.get_node("/root/DataDB")
	var mandeok_ch1: Dictionary = db.get_row("ev_main_mandeok").get("chapters", [{}])[0]
	var st0: Dictionary = mandeok_ch1.get("stages", [{}])[0]
	check(st0.get("dialogue", {}).get("lines", []).size() >= 5, "김만덕 1장 1단계 dialogue 각색 반영")
	var tut_ok := true
	for tstep in db.tutorial_steps("tut_jeju"):
		if String(tstep.get("id", "")) == "tut_jeju_11" and "대도시 주막" in String(tstep.get("text", "")):
			tut_ok = false
	check(tut_ok, "tut_jeju_11 모든 주막 저장 문구 동기화 완료")

	var bg_ok := 0
	for i in range(1, 18):
		var rid := "MAP_%02d" % i
		var bt := load("res://assets/battle/bg_map_%02d.png" % i)
		var pt := load("res://assets/parallax/map_%02d/far.png" % i)
		if bt != null and pt != null:
			bg_ok += 1
	check(bg_ok == 17, "17권역 전투·패럴랙스(far) 배경 로드 (%d/17)" % bg_ok)

	print("[PHASE4] 결과: ", ("실패" if fail else "통과"))
	quit(1 if fail else 0)
