extends SceneTree
## Phase T 검증 테스트 (DAEDONG_GAME_MASTER_UNIFIED_V12 통합):
## 1) V12 신규 퀘스트 59편(daily_custom 33 / exploration 16 / yasa 10) 및 quest_type_mult 3종
## 2) 기존 퀘스트 37편 유산 물건 일러스트 + q_lore_jeju_dragon 기존/신규 공존
## 3) 18개 시나리오 story_narration_mode + V12 illust_sfx 8종 해석
## 4) 신규 일러스트 63종 디스크 존재 및 DialogueSystem.illust_tex() 로드 확인

var main: Control
var fail := false


func _initialize() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("[PHASE_T] ", ("✓ " if ok else "✗ ") + what)
	if not ok:
		fail = true


func _run() -> void:
	for i in 5:
		await process_frame
	var db = root.get_node("/root/DataDB")
	var DS = load("res://scripts/systems/DialogueSystem.gd")

	# 1. 신규 퀘스트 59편 · 경제 배수 · 카탈로그 메타
	var qtm: Dictionary = db.overview.get("economy", {}).get("quest_type_mult", {})
	check(qtm.has("daily_custom") and qtm.has("exploration") and qtm.has("yasa"),
		"economy.quest_type_mult 3종(daily_custom/exploration/yasa) 등록")

	var story: Dictionary = db.docs.get("24_story.json", {})
	var quests: Array = story.get("quests", [])
	var narrs: Dictionary = story.get("narratives", {})
	var cnt := {"daily_custom": 0, "exploration": 0, "yasa": 0}
	var bad_nodes := 0
	var missing_narr := 0
	for q in quests:
		var qt := String(q.get("type", ""))
		if cnt.has(qt):
			cnt[qt] += 1
			for nid in q.get("route", []):
				if not db.is_node(String(nid)):
					bad_nodes += 1
			if not narrs.has("quest:" + String(q["id"])):
				missing_narr += 1
	check(cnt["daily_custom"] == 33 and cnt["exploration"] == 16 and cnt["yasa"] == 10,
		"V12 신규 퀘스트 59편 편입 (세시일상 %d · 탐험 %d · 야사 %d)" % [cnt["daily_custom"], cnt["exploration"], cnt["yasa"]])
	check(bad_nodes == 0 and missing_narr == 0,
		"신규 59편 동선 노드 및 서사 무결 (누락 노드=%d, 서사=%d)" % [bad_nodes, missing_narr])

	var gcat: Array = story.get("daily_gathering_catalog", [])
	var rcat: Array = story.get("daily_crafting_recipes", [])
	var strat: Dictionary = story.get("illustration_strategy_v12", {})
	check(gcat.size() == 39 and rcat.size() == 33 and not strat.is_empty(),
		"V12 참조 카탈로그 저장 (채집 %d · 제작 %d)" % [gcat.size(), rcat.size()])

	# 2. q_lore_jeju_dragon 보존 + 신규 일러스트 63종 수집 및 텍스처 로드
	var jd: Dictionary = narrs.get("quest:q_lore_jeju_dragon", {})
	var has_keep_jd := false
	for ln in jd.get("intro", {}).get("lines", []):
		var il = ln.get("illust", {}) if typeof(ln) == TYPE_DICTIONARY else {}
		if typeof(il) == TYPE_DICTIONARY and str(il.get("illust_id", "")) == "ill_jeju_halla_dragon":
			has_keep_jd = true
	var has_v12_jd := false
	for ln in jd.get("outro", {}).get("lines", []):
		var il = ln.get("illust", {}) if typeof(ln) == TYPE_DICTIONARY else {}
		if typeof(il) == TYPE_DICTIONARY and str(il.get("illust_id", "")) == "ill_heritage_obj_q_lore_jeju_dragon":
			has_v12_jd = true
	check(has_keep_jd and has_v12_jd, "q_lore_jeju_dragon 기존(_keep) + V12 유산 일러스트 공존")

	var v12_ills := {}
	for nv_key in narrs.keys():
		var nv: Dictionary = narrs[nv_key]
		for part in ["intro", "outro"]:
			var pdict = nv.get(part, {})
			if typeof(pdict) != TYPE_DICTIONARY:
				continue
			for ln in pdict.get("lines", []):
				if typeof(ln) == TYPE_DICTIONARY:
					var il = ln.get("illust", {})
					if typeof(il) == TYPE_DICTIONARY and bool(il.get("needed", false)) and il.get("illust_id") != null:
						var iid := str(il.get("illust_id", ""))
						if iid.begins_with("ill_sesi_") or iid.begins_with("ill_exp_cluster_") or iid.begins_with("ill_heritage_obj_") or iid.begins_with("ill_craft_") or iid.begins_with("ill_yasa_"):
							v12_ills[iid] = ln

	var missing_files := 0
	var failed_tex := 0
	for iid in v12_ills.keys():
		var path := "res://assets/illust/%s.png" % iid
		if not FileAccess.file_exists(path):
			missing_files += 1
		elif DS.illust_tex(v12_ills[iid]) == null:
			failed_tex += 1
	# 처음 63종에 2026-12-25 풍습·탐험 그림을 더해 72종. 더 늘어나는 것은 괜찮고, 줄어들면 실패한다.
	check(v12_ills.size() >= 72 and missing_files == 0 and failed_tex == 0,
		"V12 일러스트 72종 이상 등록·파일 존재·텍스처 로드 (%d종, 파일누락=%d, 텍스처실패=%d)" % [v12_ills.size(), missing_files, failed_tex])

	# 3. 18개 시나리오 story_narration_mode · V12 illust_sfx
	var mains: Array = db.main_scenarios()
	var mode_cnt := 0
	var sfx_line_cnt := 0
	for m in mains:
		var sm: Dictionary = m.get("story_narration_mode", {})
		if bool(sm.get("enabled", false)):
			mode_cnt += 1
		for ch in m.get("chapters", []):
			for st in ch.get("stages", []):
				var dlg = st.get("dialogue", {})
				if typeof(dlg) != TYPE_DICTIONARY:
					continue
				for ln in dlg.get("lines", []):
					var rc = ln.get("reaction", {}) if typeof(ln) == TYPE_DICTIONARY else {}
					if typeof(rc) == TYPE_DICTIONARY and rc.get("illust_sfx") != null and str(rc.get("illust_sfx", "")) != "":
						sfx_line_cnt += 1
	check(mode_cnt == 18 and sfx_line_cnt >= 40,
		"18개 시나리오 낭독 연출 메타(%d편) 및 illust_sfx(%d줄) 반영" % [mode_cnt, sfx_line_cnt])

	var am = root.get_node("/root/AudioManager")
	var sfx_ok := true
	var v12_sfx_keys := [
		"se_illust_chime_soft", "se_illust_heritage_resonance", "se_illust_folktale_chime",
		"se_illust_comic_pop", "se_illust_compass_chime", "se_illust_sesi_chime",
		"se_illust_craft_reuse", "se_illust_page_turn_chime",
	]
	for sk in v12_sfx_keys:
		var resolved := String(DS.sfx_key(sk))
		if resolved == "" or not am.catalog().get("sfx", {}).has(resolved):
			sfx_ok = false
	check(sfx_ok, "DialogueSystem.sfx_key() V12 illust_sfx 8종 음원 매핑 확인")

	# 5. V12 생활 채집 39종(05_materials) · 제작 33종(CraftingSystem/SideSystems) 완전 통합
	var gs = root.get_node("/root/GameState")
	var SS = load("res://scripts/systems/SideSystems.gd")
	var CS = load("res://scripts/systems/CraftingSystem.gd")
	var gth_cnt := 0
	for m in db.table("05_materials.json", "materials"):
		if String(m.get("kind", "")) == "daily_gather" and not db.get_row(String(m.get("id", ""))).is_empty():
			gth_cnt += 1
	check(gth_cnt == 39, "05_materials에 V12 생활 채집물 39종 등록 (%d/39)" % gth_cnt)

	gs.new_game("cls_merchant")
	gs.current_region = "MAP_02"
	gs.current_node = "ND_02_CITY_HANYANGGYEONGJO"
	gs.active_quests["q_daily_01_yagwang_shoes"] = {"step": 0}
	var got_gather: Array = SS.gather()
	var has_gth_drop := false
	for gid in got_gather:
		if String(gid).begins_with("gth_"):
			has_gth_drop = true
			break
	check(has_gth_drop, "활성 세시 의뢰 보유 시 SideSystems.gather()로 gth_* 재료 채집")

	var first_rcp: Dictionary = rcat[0]
	for inp in first_rcp.get("inputs", []):
		gs.add_item(String(inp["id"]), int(inp["qty"]))
	var daily_card := {}
	for card in CS.known_recipes():
		if String(card.get("id", "")) == String(first_rcp["recipe_id"]):
			daily_card = card
			break
	var out_id := String(first_rcp["output_item_id"])
	var before_out: int = gs.count(out_id)
	var craft_err := "" if daily_card.is_empty() else String(CS.craft(daily_card))
	check(not daily_card.is_empty() and craft_err == "" and gs.count(out_id) > before_out,
		"CraftingSystem.known_recipes()/craft() 세시 제작 레시피 통합 동작 (%s)" % String(first_rcp["recipe_id"]))

	print("[PHASE_T] SUMMARY: ", "FAIL" if fail else "ALL PASS")
	quit(1 if fail else 0)
