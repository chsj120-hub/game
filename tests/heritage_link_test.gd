extends SceneTree
## 유산과 국가유산청 기록 잇기: 자료 앞뒤가 맞는가 · 도감 [실제로 보러 가기] · 유산 사실 문제
## 표는 tools/heritage/links.txt, 옮기는 도구는 tools/heritage/apply_links.py

var passed := 0
var failed := 0


func _initialize() -> void:
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	if ok:
		passed += 1
		print("  ✓ ", what)
	else:
		failed += 1
		print("  ✗ FAIL ", what)


func _run() -> void:
	var db = root.get_node("/root/DataDB")
	var gs = root.get_node("/root/GameState")
	var HS = load("res://scripts/systems/HeritageSystem.gd")
	var CE = load("res://scripts/ui/modals/CodexEntries.gd")
	var ML = load("res://scripts/systems/MuseumLink.gd")
	var rows: Array = db.docs["01_heritage.json"]["heritage"]
	var bad := []
	var n := {"same": 0, "related": 0, "place": 0, "": 0}
	for h in rows:
		var pd: Dictionary = h["public_data"]
		var rel := String(pd.get("relation", ""))
		n[rel] += 1
		if rel == "":
			if String(pd["provider"]) != "" or String(pd["source_url"]) != "" or String(h["designation"]) in ["국보", "보물", "사적", "명승", "천연기념물"]:
				bad.append(h["id"])
		elif not String(pd["source_url"]).begins_with("https://www.heritage.go.kr/") or String(pd["ccbaKdcd"]) == "" or String(pd["official_name"]) == "":
			bad.append(h["id"])
		elif (rel == "same") != (String(h["designation"]) == String(pd["official_kind"])):
			bad.append(h["id"])
	check(rows.size() == 521 and n["same"] >= 150 and n["related"] >= 60, "유산 521건 가운데 공식 기록과 이어진 수 %s" % n)
	check(bad.is_empty(), "이어진 유산만 출처·지정을 내건다 (어긋남 %s)" % [bad.slice(0, 5)])

	# 지정 구분 문제의 답 = 공식 종목
	var wrong := []
	for hid in db.docs["24_story.json"]["mg_variants"]:
		for q in db.mg_variant(hid).get("params", {}).get("bank", []):
			if String(q["q"]).contains("지정 구분"):
				var pd: Dictionary = db.get_row(hid)["public_data"]
				if String(pd.get("relation", "")) != "same" or String(q["options"][int(q["answer"])]) != String(pd["official_kind"]):
					wrong.append(hid)
	check(wrong.is_empty(), "지정 구분 문제의 답이 공식 종목과 같다 %s" % [wrong])

	# 사실 문제: 보기 4개가 서로 다르고 답이 맞으며, 이어지지 않은 유산에서는 나오지 않는다
	var facts := 0
	var broken := []
	for h in rows:
		for q in HS.fact_questions(h):
			facts += 1
			var ans := String(q["options"][0])
			var uniq := {}
			for o in q["options"]:
				uniq[o] = true
			if uniq.size() != 4 or not String(q["why"]).contains(ans) or String(h["public_data"].get("relation", "")) != "same":
				broken.append(h["id"])
	check(facts >= 80 and broken.is_empty(), "유산 사실 문제 %d개 (어긋남 %s)" % [facts, broken])

	# 문답 창: 사실 문제가 꼭 하나 들어가고, 답하면 한 줄 설명이 붙는다
	var MB = load("res://scripts/minigames/MinigameBase.gd")
	var o: Dictionary = HS.minigame_overrides("her_003")
	var always := true
	for i in 30:
		var mg = MB.create_from_catalog(HS.required_minigame(db.get_row("her_003")), o)
		root.add_child(mg)
		var ids := {}
		for q in mg.questions:
			ids[q["q"]] = true
		if ids.size() != mg.need + 1 or not mg.questions.slice(0, mg.need - 1).any(func(q): return q.has("why")):
			always = false
		if i == 0:
			var plates := []
			for q in mg.questions:  # 유산 문제는 안내판, 섞여 나오는 일반 문제는 그 문제의 실마리를 족자에 건다
				mg._show_note(q)
				plates.append(mg.note_body.text.contains("한양 도성의 정남문") != not mg.hint_of(String(q["q"])).is_empty() and mg.note_pic.texture != null)
			check(not plates.has(false), "오른쪽 족자에 안내판이나 실마리가 걸린다 %s" % [plates])
			var kept: String = mg.params["_brief"]
			var leaks := []
			for head in ["【안내판】 서울 숭례문 · 국보 · 경기 남부", "【안내판】 서울 숭례문 · 경기 남부"]:
				mg.params["_brief"] = head + "\n설명"
				mg._show_note({"q": "숭례문이 자리한 권역은?"})
				leaks.append(mg.note_title.text.contains("경기") or not mg.note_title.text.contains("숭례문"))
			mg.params["_brief"] = kept
			check(not leaks.has(true), "고장을 묻는 문제의 족자에는 고장 이름이 없다 %s" % [leaks])
			while not mg.questions[mg.qi].has("why"):
				mg._pick(int(mg.questions[mg.qi]["answer"]))
			mg._pick(int(mg.questions[mg.qi]["answer"]))
			check(mg.feedback.begins_with("정답!") and mg.feedback.contains("입니다."), "답 뒤 한 줄: %s" % mg.feedback)
		mg.free()
	check(always, "숭례문 문답 30번 모두 문항이 겹치지 않고 사실 문제가 나온다")

	# 도감
	for x in [["her_003", "공식 이름: 서울 숭례문 (국보)"], ["her_070", "관련 지정유산: 영주 부석사 무량수전 (국보)"], ["her_n028", "관련 장소: 완도 청해진 유적 (사적)"], ["her_n066", "용산구"], ["her_int_jindo_ganggang", "지금도 이어지는 유산"]]:
		gs.heritage_state[x[0]] = "used"
		var ex: Dictionary = CE.heritage(x[0])["exhibit"]
		check(String(ex["body"]).contains(x[1]) and String(ex["url"]) != "" and String(ex["source"]).contains("국가유산청"), "도감 %s — %s" % [x[0], x[1]])
	gs.heritage_state["her_068"] = "used"
	gs.heritage_state["her_080"] = "used"
	for hid in ["her_068", "her_080"]:
		var ex: Dictionary = CE.heritage(hid)["exhibit"]
		check(String(ex["url"]) == "" and not String(ex["source"]).contains("국가유산청") and not String(ex["body"]).contains("보러 가기"), "이어진 기록이 없는 유산은 출처를 내걸지 않는다 %s" % hid)
	check(ML.text("her_n230").contains("같은 종류의 유물: 주먹도끼") and ML.text("ev_daedong_1861").contains("소장 유물: 대동여지도 목판") and ML.text("her_n123").contains("국립공주박물관 소장") and ML.text("her_001") == "" and ML.short("lg_jige").contains("상주박물관") and ML.text("sp_jeju_miyeok").contains("이어지는 생활 도구: 물소중이") and ML.text("her_004").contains("이곳을 담은 유물: 화성성역의궤") and ML.voice("her_n014").ends_with(".mp3"), "박물관 소장품: 같은 물건과 같은 종류를 나누어 적는다")

	# 옛 사진: 관덕정에서 [옛 사진 보기]를 누르면 사진과 출처가 나오고, 다시 누르면 그림으로 돌아온다
	var photos: Dictionary = db.docs["35_museum.json"]["photos"]
	var missing := photos.keys().filter(func(k): return ML.photo(k).is_empty())
	check(photos.size() >= 140 and missing.is_empty(), "옛 사진 %d건의 그림 파일이 모두 있다 (없음 %s)" % [photos.size(), missing.slice(0, 5)])
	gs.heritage_state["her_n003"] = "used"
	var ph: Dictionary = CE.heritage("her_n003")["exhibit"]["photo"]
	check(not ph.is_empty() and String(ph["note"]).contains("일제강점기에 찍은 조사 사진 — 국립중앙박물관 소장"), "관덕정 옛 사진과 출처")
	var cm = load("res://scripts/ui/modals/CodexQuestModal.gd").new()
	root.add_child(cm)
	cm._open_detail(CE.heritage("her_n003"))
	var art: Texture2D = cm.detail_pics.get_child(0).texture
	check(cm.photo_btn.visible and not cm.photo_note.visible, "[옛 사진 보기] 단추가 있다")
	cm.photo_btn.pressed.emit()
	check(cm.detail_pics.get_child(0).texture.resource_path == ph["path"] and cm.photo_note.visible, "누르면 옛 사진과 출처가 나온다")
	cm.photo_btn.pressed.emit()
	check(cm.detail_pics.get_child(0).texture == art and not cm.photo_note.visible, "다시 누르면 그림으로 돌아온다")
	cm._open_detail(CE.heritage("her_068"))
	check(not cm.photo_btn.visible, "옛 사진이 없는 유산에는 단추가 없다")
	cm.free()
	print("PASS %d / FAIL %d" % [passed, failed])
	quit(1 if failed else 0)