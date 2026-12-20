extends SceneTree
## Phase 1 통합 회귀 검사:
## 1) 모든 주막 저장 허용 + 들판/비주막 차단
## 2) SAVE_VERSION == 3 저장/로드 + v2 세이브 마이그레이션
## 3) 서점 강독서 → 은닉지 소문(+1) 연결
## 4) @expr 표정 파싱·폴백 & DialogueView cast 중복 제거
## 5) 보스/동료 전투 컷인 로드 및 헤드리스 안전 동작
## 6) AudioManager 4버스·28_audio.json·무음원 무오류 동작
## 7) 모든 은닉지의 주 육지 도달 가능성

var main: Control
var gs
var db
var fail := false


func _initialize() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("[PHASE1] ", ("✓ " if ok else "✗ ") + what)
	if not ok:
		fail = true


func _run() -> void:
	for i in 5:
		await process_frame
	gs = root.get_node("/root/GameState")
	db = root.get_node("/root/DataDB")
	var am = root.get_node("/root/AudioManager")
	var AssetsNode = root.get_node("/root/Assets")
	var DS = load("res://scripts/systems/DialogueSystem.gd")
	var FS = load("res://scripts/systems/FacilitySystem.gd")
	var HS = load("res://scripts/systems/HiddenSystem.gd")
	var DV = load("res://scripts/ui/DialogueView.gd")
	var FP = load("res://scripts/world/FreePath.gd")
	root.get_node("/root/Settings").data["tutorial"] = false

	# 1. 모든 주막 저장 허용 + 비주막/들판 차단
	main._new_game("merchant", "sc_jeju_mandeok")
	gs.dialogue_queue.clear()
	main._close_menu()
	gs.current_region = "MAP_17"
	gs.current_node = "ND_17_TOWN_JOCHEON"
	gs.inside_node = true
	gs.field_pos = Vector2.INF
	check(gs.can_save_here() == "", "촌락 주막(조천) 저장 허용")
	gs.inside_node = false
	check(gs.can_save_here() != "", "성 밖(외곽) 저장 차단")
	gs.inside_node = true
	gs.current_node = "ND_17_FORT_HWABUKJIN"
	check(gs.can_save_here() != "", "주막 없는 거점(화북진) 저장 차단")

	# 2. SAVE_VERSION == 3 저장/로드 + v2 마이그레이션
	gs.current_node = "ND_17_TOWN_JOCHEON"
	gs.inside_node = true
	gs.companions["cp_c08"] = {"star": 1, "dupes": 0, "captured": false, "tier": 3, "bond": 15}
	gs.price_ledger = {"sp_jeju_gamgyul": {"node": "ND_17_CITY_JEJUMOK", "price": 120}}
	var snap: Dictionary = JSON.parse_string(JSON.stringify(gs.serialize_state(true)))
	check(gs.SAVE_VERSION == 3 and int(snap.get("save_version", 0)) == 3 and snap.has("price_ledger"), "SAVE_VERSION=3 직렬화 성공")
	var raw_v2: Dictionary = snap.duplicate(true)
	raw_v2["save_version"] = 2
	raw_v2.erase("price_ledger")
	raw_v2["companions"]["cp_c08"].erase("bond")
	check(gs.deserialize_state(raw_v2) and gs.companions["cp_c08"].get("bond", -1) == 0 and gs.price_ledger.is_empty(), "v2 세이브 마이그레이션(bond/v3 필드 기본화)")

	# 3. 서점 강독서 → 은닉지 소문 +1
	gs.current_region = "MAP_02"
	gs.current_node = "ND_02_CITY_HANYANGGYEONGJO"
	gs.money = 10000
	var rumors_before := 0
	for k in gs.rumors.values():
		rumors_before += int(k)
	var err_book: String = FS.read_book("sa")
	var rumors_after := 0
	for k in gs.rumors.values():
		rumors_after += int(k)
	check(err_book == "" and rumors_after == rumors_before + 1, "서점 강독서(sa) → 은닉지 소문 +1 (%d→%d)" % [rumors_before, rumors_after])

	# 4. @expr 표정 파싱·폴백 & DialogueView cast 중복 제거
	main._new_game("merchant", "sc_jeju_mandeok")
	gs.dialogue_queue.clear()
	var sp_joy: Dictionary = DS.speaker("hero@joy")
	var sp_base: Dictionary = DS.speaker("hero")
	var sp_miss: Dictionary = DS.speaker("hero@nonexistent")
	var sp_guide: Dictionary = DS.speaker("npc:guide:복순@cheer")
	check(sp_joy["portrait"] != null and sp_joy["portrait"] != sp_base["portrait"], "hero@joy 표정 초상 로드")
	check(sp_miss["portrait"] == sp_base["portrait"], "없는 표정(@nonexistent) 기본 초상 폴백")
	check(sp_guide["portrait"] != null and sp_guide["name"] == "복순", "npc:guide:복순@cheer 표정 로드")
	var dv = DV.new()
	main.add_child(dv)
	dv.start({
		"bg": "ND_17_CITY_JEJUMOK",
		"cast": ["hero@joy", "npc:guide:복순@cheer"],
		"lines": [
			{"who": "hero@joy", "text": "첫 줄"},
			{"who": "hero", "text": "둘째 줄"},
			{"who": "npc:guide:복순@think", "text": "셋째 줄"},
		],
	})
	check(dv.busts.size() == 2 and dv.busts.has("hero") and dv.busts.has("npc:guide:복순"), "DialogueView cast 동일 인물 중복 bust 방지 (%d명)" % dv.busts.size())
	dv.queue_free()

	# 5. 보스/동료 전투 컷인
	check(AssetsNode.boss_cutin("en_bulgasari") != null, "보스 컷인 텍스처 로드(en_bulgasari)")
	check(AssetsNode.battle_portrait("cp_yisunsin") != null, "동료 전투 초상 로드(cp_yisunsin)")
	gs.companions["cp_yisunsin"] = {"star": 1, "dupes": 0, "captured": false, "tier": 4, "bond": 0}
	gs.party = ["cp_yisunsin"]
	var boss_inst := {"id": "phase1_boss_test", "name": "보스 컷인 시험", "waves": [["en_bulgasari"]]}
	main._begin_battle(boss_inst, "")
	# 보스가 먼저 움직이고 적 차례마다 0.4초를 기다리므로, 프레임 수가 아니라 시간(최대 5초)으로 아군 차례를 기다린다.
	# (예전 60프레임 제한은 프레임이 빠르게 돌면 0.4초보다 먼저 끝나 간헐 실패했다)
	var t_wait := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t_wait < 5000:
		await process_frame
		if main.battle.current and main.battle.current.side == "ally" and not main.battle._busy:
			break
	var waited := Time.get_ticks_msec() - t_wait
	check(main.battle.last_boss_cutin == "en_bulgasari", "보스전 시작 시 보스 컷인 트리거")
	var used_comp := ""
	if main.battle.current and main.battle.current.side == "ally":
		for sid in main.battle.current.skills:
			if main.battle.current.comp_skills.has(sid) and int(main.battle.engine.skill_row(String(sid)).get("ap_cost", 1)) >= 3:  # 컷인은 3AP 특수 기술부터
				used_comp = String(sid)
				main.battle._do_skill(used_comp)
				break
	main.battle._play_skill_cutin("cp_yisunsin", "시험 기술")
	check(main.battle.last_skill_cutin == "cp_yisunsin", "동료 컷인 연출 동작 (아군 차례까지 %dms · 쓴 기술 %s)" % [waited, used_comp if used_comp != "" else "없음"])
	var bf = load("res://scripts/battle/BattleFx.gd")
	main.battle._cutin_seen = {}
	check(not bf._cutin_worthy(main.battle, "cp_x", "sk_heojun_heal") and bf._cutin_worthy(main.battle, "cp_x", "sk_awk_c24") and bf._cutin_worthy(main.battle, "cp_y", "sk_heojun_group") and not bf._cutin_worthy(main.battle, "cp_y", "sk_heojun_group"),
		"컷인은 각성·3AP 첫 사용에만 (일반 기술은 모션만)")
	main._on_battle_finished("fled", {"money": 0, "reputation": 0, "drops": [], "killed": [], "captured": [], "hero_turns": 0})

	# 6. AudioManager 4버스·28_audio.json·무음원 무오류
	var has_buses := AudioServer.get_bus_index("Master") >= 0 and AudioServer.get_bus_index("BGM") >= 0 and AudioServer.get_bus_index("SFX") >= 0 and AudioServer.get_bus_index("Ambient") >= 0
	check(has_buses, "오디오 버스 4종(Master/BGM/SFX/Ambient) 존재")
	check(am.catalog().get("bgm", {}).size() >= 10 and am.catalog().get("sfx", {}).size() >= 15, "28_audio.json 카탈로그 로드")
	am.play_bgm("field_jeju", 0.0)
	am.play_sfx("discover_gong")
	check(am.last_bgm == "field_jeju" and am.last_sfx == "discover_gong", "AudioManager 미존재 음원 무오류 기록")

	# 7. 모든 은닉지 주 육지 도달성
	var unreach := 0
	for r in db.table("regions.json", "regions"):
		var rid := String(r["id"])
		var g: Dictionary = FP._grid(rid)
		if g.is_empty():
			continue
		var w := int(g["w"])
		var h := int(g["h"])
		var cost: PackedFloat32Array = g["cost"]
		var comp := PackedInt32Array()
		comp.resize(w * h)
		comp.fill(-1)
		var sizes := []
		for s in w * h:
			if cost[s] <= 0.0 or comp[s] >= 0:
				continue
			var id := sizes.size()
			var q := [s]
			comp[s] = id
			var n := 0
			while not q.is_empty():
				var c: int = q.pop_back()
				n += 1
				var cx := c % w
				var cy := c / w
				for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var nx: int = cx + o.x
					var ny: int = cy + o.y
					if nx >= 0 and ny >= 0 and nx < w and ny < h:
						var nb := ny * w + nx
						if cost[nb] > 0.0 and comp[nb] < 0:
							comp[nb] = id
							q.append(nb)
			sizes.append(n)
		var big := 0
		for i in sizes.size():
			if sizes[i] > sizes[big]:
				big = i
		for nd in db.nodes_in(rid):
			if not nd.get("hidden", false):
				continue
			var p: Vector2 = db.node_pos(String(nd["id"]))
			var c: Vector2i = FP._cell(g, p)
			var ci := c.y * w + c.x
			if ci < 0 or ci >= w * h or cost[ci] <= 0.0 or comp[ci] != big:
				unreach += 1
	check(unreach == 0, "모든 은닉지 주 육지 도달 가능 (불가 %d곳)" % unreach)

	print("[PHASE1] 결과: ", "실패" if fail else "통과")
	quit(1 if fail else 0)
