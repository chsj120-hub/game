extends SceneTree
## 인물 도감 검증: 데이터(주인공 3 · 흔적 6) · 해금 규칙(직업·화자·흔적) · 도감 탭 항목 · 만덕 이야기의 흔적 플래그

var main: Control
var gs
var fail := false


func _initialize() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("[PEOPLE] ", ("✓ " if ok else "✗ ") + what)
	if not ok:
		fail = true


func _count(groups: Array, dim: int) -> int:
	var n := 0
	for g in groups:
		for e in g["items"]:
			if int(e["dim"]) == dim:
				n += 1
	return n


func _run() -> void:
	for i in 5:
		await process_frame
	gs = root.get_node("/root/GameState")
	root.get_node("/root/Settings").data["tutorial"] = false
	var PS = load("res://scripts/systems/PeopleSystem.gd")
	var CE = load("res://scripts/ui/modals/CodexEntries.gd")
	var DS = load("res://scripts/systems/DialogueSystem.gd")
	var NG = load("res://scripts/systems/NewGameSetup.gd")

	check(PS.entries().size() >= 6 and PS.traces().size() >= 6, "인물 %d · 흔적 %d건 등록" % [PS.entries().size(), PS.traces().size()])
	var ids := {}
	for e in PS.entries():
		ids[String(e["id"])] = true
	var bad := 0
	for t in PS.traces():
		if not ids.has(String(t.get("person", ""))):
			bad += 1
	check(bad == 0, "모든 흔적이 실제 인물 항목에 연결됨")

	NG.new_game("cls_merchant")
	var g0: Array = CE.people(false)
	check(_count(g0, 0) >= 1, "김만덕으로 시작하면 본인 항목은 열려 있다")
	var munsu: Dictionary = {}
	for e in PS.entries():
		if String(e["id"]) == "pp_munsu":
			munsu = e
	check(not PS.known(munsu), "다른 주인공(박문수)은 처음엔 잠겨 있다")
	DS.apply_effects({"flag": ["trace_mapae"]})
	check(PS.trace_found("mapae") and PS.known(munsu), "흔적(마패 상자)을 발견하면 박문수 항목이 열린다")
	var txt := ""
	for g in CE.people(false):
		for it in g["items"]:
			if String(it["name"]) == "박문수":
				txt = String(it["detail"])
	check(txt.find("마패 상자") >= 0, "박문수 항목에 '흔적' 줄이 붙는다")

	DS.speaker("npc:king_jeongjo:정조")
	var jeongjo: Dictionary = {}
	for e in PS.entries():
		if String(e["id"]) == "pp_jeongjo":
			jeongjo = e
	check(PS.known(jeongjo), "대화에서 정조를 만나면 인물 도감에 등록된다")
	DS.speaker("cp_hwangjini")
	check(bool(gs.flags.get("ppl_seen_cp_hwangjini", false)), "대화에서 만난 동료(황진이)가 도감에 기록된다")
	check(_count(CE.people(true), 1) > 0 and _count(CE.people(false), 2) > 0, "미만남은 전체 보기=이름 힌트 · 기본=실루엣")

	# 만덕 이야기 단계에 흔적 플래그가 실제로 연결되어 있는가
	var db = root.get_node("/root/DataDB")
	var raw := JSON.stringify(db.docs.get("20_events.json", {}))
	var wired := 0
	for t in PS.traces():
		if raw.find("trace_" + String(t["id"])) >= 0:
			wired += 1
	check(wired >= 4, "이야기 데이터에 흔적 플래그 %d건 연결(만덕 루트 4건 이상)" % wired)

	print("[PEOPLE] SUMMARY: ", "FAIL" if fail else "ALL PASS")
	quit(1 if fail else 0)
