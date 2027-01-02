extends SceneTree
## 대가가 있는 선택(20_events: money − · take · tire · hours)과 화면 설정(quality · max_fps)
## godot --headless --path . -s tests/choice_cost_test.gd

var main: Control
var fail := false


func _initialize() -> void:
	main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(main)
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print("[COST] ", ("✓ " if ok else "✗ FAIL ") + what)
	if not ok:
		fail = true


func _run() -> void:
	for i in 5:
		await process_frame
	var gs = root.get_node("/root/GameState")
	var db = root.get_node("/root/DataDB")
	var st = root.get_node("/root/Settings")
	var DS = load("res://scripts/systems/DialogueSystem.gd")
	var ES = load("res://scripts/systems/EventSystem.gd")
	var INV = load("res://scripts/systems/Inventory.gd")
	main._new_game("cls_merchant", "sc_jeju_mandeok")
	await process_frame
	var n := 0
	var bad := []
	for e in db.table("20_events.json", "events"):
		for si in e["stages"].size():
			for c in e["stages"][si].get("choices", []):
				var fx: Dictionary = c.get("effects", {})
				if int(fx.get("money", 0)) >= 0 and not (fx.has("take") or fx.has("tire") or fx.has("hours")):
					continue
				if c.has("req") and not c["req"].has("money"):
					continue
				n += 1
				var id := "%s/%s" % [e["id"], c["id"]]
				# 빈손·지친 몸이면 고를 수 없고, 까닭이 보인다. 하루 쉬는 것처럼 시간만 드는 것은 언제나 고를 수 있다
				gs.money = 0
				gs.fatigue = 100.0
				for it in fx.get("take", {}):
					INV.remove_matching(String(it), INV.count_matching(String(it)))
				if (DS.choice_block(c) == "") != (fx.has("hours") and not fx.has("tire") and int(fx.get("money", 0)) >= 0 and not fx.has("take")):
					bad.append(id + " 막힘")
				if DS.cost_text(c) == "" and not ("냥" in String(c["text"])):
					bad.append(id + " 표시 없음")
				# 넉넉하면 적힌 만큼만 낸다
				gs.money = 500
				gs.fatigue = 10.0
				for it in fx.get("take", {}):
					gs.add_item(String(it), int(fx["take"][it]) + 1)
				var t0: int = gs.minutes
				gs.events_state[e["id"]] = {"state": "active", "stage": si, "day": gs.day()}
				ES.resolve_stage(String(e["id"]), {"ok": true, "choice": c["id"]})
				var fat: float = gs.fatigue
				await process_frame
				if fx.has("tire") and absf(fat - 10.0 - float(fx["tire"])) > 0.01:
					bad.append(id + " 피로 %s" % fat)
				if fx.has("hours") and gs.minutes - t0 != int(fx["hours"]) * 60:
					bad.append(id + " 시간 %d" % (gs.minutes - t0))
				for it in fx.get("take", {}):
					if not fx.get("give", {}).has(it) and INV.count_matching(String(it)) != 1:
						bad.append(id + " 물건 %d" % INV.count_matching(String(it)))
				gs.dialogue_queue.clear()
				gs.reveal_queue.clear()
	check(n >= 26 and bad.is_empty(), "대가 있는 선택 %d개: 모자라면 까닭을 보이고, 넉넉하면 적힌 만큼 낸다 (어긋남: %s)" % [n, bad])
	gs.money = 500
	DS.apply_effects({"money": -60})
	check(gs.money == 440, "엽전은 적힌 만큼만 나간다")
	check(DS.cost_text({"text": "〔엽전 80냥〕 둑을 고친다", "effects": {"money": -80}}) == "", "글에 값을 적은 선택지는 두 번 적지 않는다")
	# 화면 설정
	check(st.get_value("quality") == "normal" and int(st.get_value("max_fps")) == 0, "처음에는 보통 품질 · 제한 없음")
	var field = main.field
	st.set_value("quality", "low")
	check(st.low() and not field._sun_layer.visible, "[가볍게]로 바꾸면 햇살 꾸밈이 바로 꺼진다")
	st.set_value("quality", "normal")
	check(field._sun_layer.visible, "[보통]으로 되돌리면 다시 켜진다")
	check(main._setting_label("max_fps", 0) == "제한 없음" and main._setting_label("quality", "low") == "가볍게", "설정 이름은 우리말로 보인다")
	print("[COST] 결과: ", "실패" if fail else "통과")
	quit(1 if fail else 0)
