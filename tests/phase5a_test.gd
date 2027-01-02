extends SceneTree
## Phase 5A-2 검증 테스트:
## 1) 제주 설화 사이드 퀘스트(ev_jeju_folklore_side) · 관아 의뢰(ev_jeju_gwana_commission) · 화북포 사공 영입(ev_jeju_boatman_recruit)
## 2) 현지 뱃사공(cp_c28) 합류 · 길잡이 배치 · 뱃삯 할인 · 폭우 할증 면제 · 항해 일수 단축 · 물길 이동 속도 상승
## 3) 튜토리얼(tut_jeju) 13단계 중 설화 사이드 퀘스트 연동 확인

var main: Control
var gs
var fail := false


func _initialize() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func _accept_offers(es) -> void:
	var gs = root.get_node("/root/GameState")
	for eid in gs.events_state.keys():
		if es.is_offered(String(eid)):
			es.accept(String(eid))


func check(ok: bool, what: String) -> void:
	print("[PHASE5A] ", ("✓ " if ok else "✗ ") + what)
	if not ok:
		fail = true


func _run() -> void:
	for i in 5:
		await process_frame
	gs = root.get_node("/root/GameState")
	var ES = load("res://scripts/systems/EventSystem.gd")
	var HS = load("res://scripts/systems/HiddenSystem.gd")
	var TS = load("res://scripts/systems/TutorialSystem.gd")
	var CS = load("res://scripts/systems/CompanionSystem.gd")
	var SS = load("res://scripts/systems/SurvivalSystem.gd")
	var TrS = load("res://scripts/systems/TravelSystem.gd")
	root.get_node("/root/Settings").data["tutorial"] = false
	main._new_game("merchant", "sc_jeju_mandeok")
	await process_frame

	# 1. 시나리오 이벤트 자동 발동 확인
	for ev_id in ["ev_jeju_folklore_side", "ev_jeju_gwana_commission", "ev_jeju_boatman_recruit"]:
		if not ES.is_offered(ev_id):
			print("[PHASE5A] ✗ 제안 대기 아님: ", ev_id)
		ES.accept(ev_id)  # 이제 이벤트는 제안을 수락해야 시작된다
	var has_folklore: bool = ES.is_active("ev_jeju_folklore_side")
	var has_gwana: bool = ES.is_active("ev_jeju_gwana_commission")
	var has_boatman_ev: bool = ES.is_active("ev_jeju_boatman_recruit")
	check(has_folklore and has_gwana and has_boatman_ev, "제주 초반 이벤트 3종 자동 발동")

	# 2. 설화 사이드 퀘스트 1단계 → 삼성혈·칠머리당 소문 부여
	ES.resolve_stage("ev_jeju_folklore_side", {"ok": true})
	var r1: int = HS.rumor_count("ND_17_SHRINE_SAMSEONGHYEOL")
	var r2: int = HS.rumor_count("ND_17_SHRINE_JEJUCHILMEORIDANG")
	check(r1 >= 1 and r2 >= 1, "설화 1단계 → 삼성혈(%d)·칠머리당(%d) 소문 획득" % [r1, r2])

	# 3. 안내는 짧게, 설화 사이드 퀘스트는 제주목 관아에 들렀을 때 귀띔
	var tsteps: Array = TS.steps("tut_jeju")
	var folk: Dictionary = root.get_node("/root/DataDB").get_row("tut_jeju_tip_folk")
	check(tsteps.size() <= 10 and String(folk.get("until", {}).get("event", "")) == "ev_jeju_folklore_side", "tut_jeju %d단계 & 설화 사이드 퀘스트 귀띔 등록" % tsteps.size())

	# 4. 관아 의뢰(삼양 고개 산적 + 유물 보고) → 항해 허가증 획득
	var m0 := int(gs.money)
	ES.resolve_stage("ev_jeju_gwana_commission", {"ok": true})
	ES.resolve_stage("ev_jeju_gwana_commission", {"ok": true})
	check(bool(gs.flags.get("jeju_sail_permit", false)) and int(gs.money) > m0,
		"관아 의뢰 완료 → 항해 허가증(jeju_sail_permit) & 포상 획득 (보유 %d냥)" % int(gs.money))

	# 5. 사공 동행 전 물길 속도
	var spd_before: float = SS.speed_now("water")
	check(not CS.has_boatman(), "영입 전 사공 미보유")

	# 6. 화북포 사공 영입 퀘스트(특산물 지급 + 배 수리 + cp_c28 합류)
	var mal_before := int(gs.count("sp_jeju_malchong"))
	ES.resolve_stage("ev_jeju_boatman_recruit", {"ok": true})
	var mal_after := int(gs.count("sp_jeju_malchong"))
	ES.resolve_stage("ev_jeju_boatman_recruit", {"ok": true})
	check(mal_after == mal_before + 3, "애월 특산물(말총 +3) 획득 (%d→%d)" % [mal_before, mal_after])
	check("cp_c28" in gs.party and bool(gs.flags.get("boat_repaired", false)),
		"화북진 사공(cp_c28) 파티 합류 & boat_repaired 플래그")

	# 7. 사공 해로 패시브 & 길잡이 보너스 확인
	check(CS.has_boatman(), "CompanionSystem.has_boatman() == true")
	check(CS.ferry_discount() >= 0.30, "기본 뱃삯 할인 %.0f%% >= 30%%" % (CS.ferry_discount() * 100.0))
	check(CS.sea_speed_bonus() >= 0.25, "기본 물길 속도 +%.0f%% >= 25%%" % (CS.sea_speed_bonus() * 100.0))
	check(CS.ferry_days_reduction() == 1, "항해 일수 1일 단축")

	check(CS.ferry_discount() <= 0.50 and CS.sea_speed_bonus() <= 0.50,
		"사공 패시브 상한 확인 · 뱃삯 할인 %.0f%% · 물길 속도 +%.0f%%" % [
			CS.ferry_discount() * 100.0,
			CS.sea_speed_bonus() * 100.0
		])

	var spd_after: float = SS.speed_now("water")
	check(spd_after > spd_before, "물길 이동 속도 상승 (%.1f → %.1f)" % [spd_before, spd_after])

	# 8. 뱃길 실행(비 오는 날 2일 100냥 항로 → 할증 면제 + 할인 + 1일 단축)
	gs.weather = "rain"
	gs.money = 500
	var min_before := int(gs.minutes)
	var ferr_err: String = TrS.ferry({"kind": "ferry", "fare": 100, "days": 2, "wind": false})
	var min_elapsed := int(gs.minutes) - min_before
	check(ferr_err == "" and int(gs.money) < 500 and int(gs.money) > 400 and min_elapsed == 1440,
		"비 오는 뱃길: 할인 후 잔액 %d냥, 소요 %d분(1일 단축)" % [int(gs.money), min_elapsed])

	# 9. 오백장군과 설문대할망의 솥단지 → 설문대 메밀죽 보상
	_accept_offers(ES)
	var pot_ok: bool = ES.is_active("ev_jeju_500_pot")
	ES.resolve_stage("ev_jeju_500_pot", {"ok": true})
	ES.resolve_stage("ev_jeju_500_pot", {"ok": true})
	check(pot_ok and int(gs.count("fr_jeju_seolmundae_juk")) >= 2 and bool(gs.flags.get("jeju_500_pot_done", false)),
		"설문대 솥단지 완료 → 설문대 메밀죽 ×%d 지급" % int(gs.count("fr_jeju_seolmundae_juk")))

	# 10. 제주 중·후반 전설 퀘스트 2종 & 3단계 서사·lore_gate 확인
	var db = root.get_node("/root/DataDB")
	var nar: Dictionary = db.docs.get("24_story.json", {}).get("narratives", {})
	var sanbang_gate: String = db.lore_gate("her_n016")
	var dragon_gate: String = db.lore_gate("her_n011")
	check(sanbang_gate == "q_lore_sanbang_vein" and dragon_gate == "q_lore_jeju_dragon"
		and nar.get("quest:q_lore_sanbang_vein", {}).get("steps", []).size() == 3
		and nar.get("quest:q_lore_jeju_dragon", {}).get("steps", []).size() == 3,
		"산방산 용맥(%s)·한라산 옥구슬(%s) 전설 잠금 및 3단계 서사 완비" % [sanbang_gate, dragon_gate])

	# 11. 제주 은닉지 단계별 해금 조건 확인
	var r_chusa: Dictionary = HS.reqs("ND_17_SEOWON_CHUSAYUBAEJI")
	var r_wreck: Dictionary = HS.reqs("ND_17_WRECK_CHAGWIDOHAEYEOKCHIMMOLSEONHAEJEOCHEONGJA")
	check(int(r_chusa.get("sa", 0)) == 2 and int(r_wreck.get("sa", 0)) == 2 and int(r_wreck.get("rumors", 0)) == 2,
		"제주 은닉지 단계별 해금(추사 유배지 sa=2 · 차귀도 침몰선 sa=2/rumors=2)")

	# 12. 어사(cls_eosa) 제주 방문: 공통 4종 + 어사 전용 탐라순력도(cp_c58 배비장 합류)
	main._new_game("cls_eosa", "")
	await process_frame
	gs.rank = 2
	TrS.arrive("ND_17_CITY_JEJUMOKJEJUEUPSEONG", true)
	await process_frame
	_accept_offers(ES)
	var eosa_shared: bool = ES.is_active("ev_jeju_folklore_side") and ES.is_active("ev_jeju_gwana_commission") and ES.is_active("ev_jeju_boatman_recruit") and ES.is_active("ev_jeju_500_pot")
	var eosa_only: bool = ES.is_active("ev_jeju_eosa_tamna_map") and not ES.is_active("ev_jeju_dosa_jacheongbi")
	ES.resolve_stage("ev_jeju_eosa_tamna_map", {"ok": true})
	ES.resolve_stage("ev_jeju_eosa_tamna_map", {"ok": true})
	check(eosa_shared and eosa_only and "cp_c58" in gs.companions and HS.rumor_count("ND_17_SEOWON_CHUSAYUBAEJI") >= 1,
		"어사 제주 방문 → 공통 4종 + 탐라순력도(cp_c58 배비장 합류 & 추사 유배지 소문)")

	# 13. 도사(cls_dosa) 제주 방문: 공통 4종 + 도사 전용 자청비(cp_jeju_simbang 탐라 심방 합류)
	main._new_game("cls_dosa", "")
	await process_frame
	gs.rank = 2
	TrS.arrive("ND_17_TOWN_JEONGUIHYEON", true)
	await process_frame
	_accept_offers(ES)
	var dosa_only: bool = ES.is_active("ev_jeju_dosa_jacheongbi") and not ES.is_active("ev_jeju_eosa_tamna_map")
	ES.resolve_stage("ev_jeju_dosa_jacheongbi", {"ok": true})
	ES.resolve_stage("ev_jeju_dosa_jacheongbi", {"ok": true, "choice": "calm_wind"})
	check(dosa_only and "cp_jeju_simbang" in gs.companions and bool(gs.flags.get("jeju_jacheongbi_blessed", false)),
		"도사 제주 방문 → 자청비 설화(cp_jeju_simbang 탐라 심방 합류)")
	check(ResourceLoader.exists("res://assets/portraits/cp_jeju_simbang.png") and ResourceLoader.exists("res://assets/icons/items/fr_jeju_seolmundae_juk.png"),
		"신규 리소스(cp_jeju_simbang.png · fr_jeju_seolmundae_juk.png) 로드 확인")

	print("RESULT: ", "FAIL" if fail else "ALL PASS")
	quit(1 if fail else 0)
