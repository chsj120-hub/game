extends SceneTree
## 개발용 바로 시작(--dev-quest=<id>) 점검. 인자 없이 돌리면 통과(건너뜀). 실행기: 퀘스트_바로시험.bat 과 같은 인자로 돌려 확인한다.

func _initialize() -> void:
	var main: Control = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func _run() -> void:
	for i in 6:
		await process_frame
	var qid := ""
	for a in OS.get_cmdline_user_args():
		if String(a).begins_with("--dev-quest="):
			qid = String(a).substr("--dev-quest=".length())
	if qid == "":
		print("[DEVQ] 인자 없음 — 건너뜀")
		quit(0)
		return
	var gs = root.get_node("/root/GameState")
	var q: Dictionary = {}
	for sq in root.get_node("/root/DataDB").story_quests():
		if String(sq["id"]) == qid:
			q = sq
	var ok: bool = gs.active_quests.has(qid) and gs.current_node == String(q["route"][0])
	print("[DEVQ] 퀘스트 %s · 수락=%s · 위치=%s(기대 %s) · 주인공=%s" % [qid, gs.active_quests.has(qid), gs.current_node, q["route"][0], gs.class_id])
	quit(0 if ok else 1)
