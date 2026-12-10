extends SceneTree
## Phase V-Visual 검증 테스트:
## 1) 17권역 far_skyfree.png 로드 및 Assets.parallax 연동
## 2) FieldView 5레이어 패럴럭스 + 이중 GPUParticles2D 날씨 전환
## 3) CTBEngine.action_performed 시그널 & BattleView 모션/VFX 엔진
## 4) 동료 77명 전체 아키타입/색조 스프라이트 매핑
## 5) Main.GameMode FSM 상태 전환

var main: Control
var fail := false


func _initialize() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("[PHASE_V_VIS] ", ("✓ " if ok else "✗ ") + what)
	if not ok:
		fail = true


func _run() -> void:
	for i in 5:
		await process_frame
	var gs = root.get_node("/root/GameState")
	var db = root.get_node("/root/DataDB")
	var assets = root.get_node("/root/Assets")
	root.get_node("/root/Settings").data["tutorial"] = false

	# 1. 17권역 far_skyfree.png 로드
	var ok_sky := 0
	for r in db.regions():
		var rid := String(r["id"])
		var num := rid.to_lower()
		var p := "res://assets/parallax/%s/far_skyfree.png" % num
		if ResourceLoader.exists(p) and assets.parallax(rid, "far") != null:
			ok_sky += 1
	check(ok_sky == 17, "17권역 far_skyfree.png 로드 및 Assets.parallax 반환 (%d/17)" % ok_sky)

	# 2. FieldView 5레이어 + 이중 날씨 파티클
	check(main.field != null, "FieldView 인스턴스 존재")
	if main.field != null:
		var wf: GPUParticles2D = main.field.get("_weather_far")
		var wn: GPUParticles2D = main.field.get("_weather_near")
		check(wf != null and wn != null, "FieldView 이중 GPUParticles2D(_weather_far/_weather_near) 존재")
		gs.weather = "rain"
		main.field._update_weather_particles()
		check(wf != null and wf.process_material is ParticleProcessMaterial and String(main.field.get("_last_weather_key")).begins_with("rain|"), "날씨 'rain' 시 파티클·상태 갱신")
		gs.weather = "clear"
		main.field._update_weather_particles()
		check(wf != null and not wf.emitting, "날씨 'clear' 시 파티클 정지")

	# 3. CTBEngine action_performed & BattleView 모션/VFX 상태
	var CTB = load("res://scripts/battle/CTBEngine.gd")
	var eng = CTB.new()
	check(eng.has_signal("action_performed"), "CTBEngine.action_performed 시그널 존재")
	check(main.battle != null and typeof(main.battle.get("_fx_state")) == TYPE_DICTIONARY, "BattleView _fx_state 모션 상태 사전 존재")

	# 4. 동료 77명 전체 아키타입·색조·시트 매핑
	var comps: Array = db.table("13_companions.json", "companions")
	var sheet_ok := 0
	for c in comps:
		var cid := String(c["id"])
		var arch: String = assets.companion_archetype(cid)
		var tint: Color = assets.companion_palette_tint(cid)
		var sh = assets.companion_sheet(cid, "idle")
		if arch != "" and tint.a > 0.0 and sh != null:
			sheet_ok += 1
	check(comps.size() == 77 and sheet_ok == 77, "동료 77명 전원 아키타입·팔레트·idle 시트 매핑 (%d/77)" % sheet_ok)

	# 5. Main GameMode FSM 전환
	check(int(main.game_mode) == int(main.GameMode.TITLE), "초기 타이틀 GameMode.TITLE 확인")
	main._new_game("cls_eosa")
	await process_frame
	check(int(main.game_mode) in [int(main.GameMode.CITY), int(main.GameMode.FIELD)], "새 게임 시작 후 GameMode 전환 (%d)" % int(main.game_mode))

	print("[PHASE_V_VIS] SUMMARY: ", "FAIL" if fail else "ALL PASS")
	quit(1 if fail else 0)
