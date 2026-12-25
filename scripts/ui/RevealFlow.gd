class_name RevealFlow
extends RefCounted
## 발견·유람록 창을 차례로 띄운다. Main._process 가 매 프레임 tick 을 부르고, 다른 창·대화·전투가 있으면 기다린다.
## 걷는 중이면 멈췄다가 창을 닫은 뒤 가던 길을 잇는다.

static var _open := false


## 창이 떠 있는가(그동안 대화를 새로 열지 않는다)
static func active() -> bool:
	return _open


static func tick(host) -> void:
	if _open or host._is_modal_blocked():
		return
	var gs := GameState
	if gs.reveal_queue.is_empty():
		if not host.traveler.moving and gs.dialogue_queue.is_empty() and not host.menu.visible and gs.inside_node:
			var p := TravelogueSystem.pending()
			if not p.is_empty():
				TravelogueSystem.play(p)
		return
	var walking: bool = host.traveler.moving
	if walking:
		host.traveler.stop("reveal")
	_open = true
	var e: Dictionary = gs.reveal_queue.pop_front()
	var after := func():
		_open = false
		if walking and gs.reveal_queue.is_empty() and gs.dialogue_queue.is_empty() and host.dlg == null and not host.in_battle:
			host.traveler.resume()
		host._pump_dialogue.call_deferred()
	match String(e["kind"]):
		"place":
			var nid := String(e["node"])
			AudioManager.play_sfx("discover_gong")
			DiscoveryReveal.show_reveal(host, "숨은 곳 발견", DataDB.display_name(nid), DialogueSystem.background(nid), TravelogueSystem.discovery_lines(e), after)
		"page":
			var pid := String(e["id"])
			var p := TravelogueSystem.page(pid)
			var lines := ["“%s”" % TravelogueSystem.recorded_line(pid), TravelogueSystem.memo(pid), String(e["got"])]
			if String(e.get("title", "")) != "":
				lines.append("유람록 %d쪽 — 사람들이 그대를 「%s」라 부른다." % [TravelogueSystem.written().size(), String(e["title"])])
			DiscoveryReveal.show_reveal(host, "유람록 %d쪽" % TravelogueSystem.written().size(), String(p["title"]),
				DialogueSystem.background(String(p.get("bg", p["node"]))), lines, after)
		"voyage":
			SeaVoyage.open(host, e, after)
		"ride":
			StationRide.open(host, e, after)
		"clip":  # 말 장면 뒤로 미뤄 둔 새 권역 영상
			gs.cutscene_requested.emit([e["clip"]], e["clip"])
			after.call()
		"plain":  # 그 밖의 한 번짜리 장면(지도 완성 등): {kicker, title, tex, lines}
			var tx = e.get("tex", "")  # 그림 파일 경로 또는 이미 읽은 그림
			DiscoveryReveal.show_reveal(host, String(e["kicker"]), String(e["title"]), tx if tx is Texture2D else Assets.tex(String(tx) if tx != null else ""), e.get("lines", []), after)


## 새 게임·불러오기로 화면이 갈릴 때
static func reset() -> void:
	_open = false
