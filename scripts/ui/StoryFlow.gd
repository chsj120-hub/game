class_name StoryFlow
extends RefCounted
## 본편 이야기 진행: 이야기가 이어지는 곳에 들어가면 목록을 뒤지지 않아도 저절로 다음 장면이 시작된다.
##  · 대화·선택·놀이는 바로 시작하고, 싸움과 물건 건네기는 먼저 묻는다(체험은 져도 잃는 것이 없어 바로 잇는다).
##  · 미루거나 실패한 장면은 그 방문 동안 다시 저절로 열지 않고, 거점 화면 오른쪽 맨 위 단추로 남는다.
##  · 곁가지 이야기는 저절로 열지 않는다. 시설 사람의 이야기는 그 시설의 [대화하기]에, 시설이 없는 곳의 이야기는 같은 단추로 나온다.
## 상태는 Main 의 story_* 변수에 둔다(저장하지 않음).

const SETTLE := 0.35  ## 다른 창이 모두 닫힌 뒤 이만큼 조용해야 시작한다(도착 직후의 안내 장면이 먼저 오게)


## 저절로 이어지는 이야기인가: 메인 시나리오, 체험의 선비 이야기
static func is_story(eid: String) -> bool:
	return String(DataDB.get_row(eid).get("type", "")) == "main" or (DemoMode.on() and eid == DemoMode.EVENT)


static func reset(host) -> void:
	host.story_visit = ""
	host.story_tried = {}
	host.story_chapter = {}
	host.story_wait = SETTLE


## 화면이 비어 있는가(거점 전경만 보이고 다른 창·대화·연출이 없음)
static func _idle(host) -> bool:
	return host.city != null and host.city.visible and not host._is_modal_blocked() and not MainMenuModal.any_open(host) \
		and not host.map_modal.visible and not host.dash.menu_pop.visible and not host.traveler.moving \
		and not (host.opening_seq != null and host.opening_seq.visible) and not RevealFlow.active() and not DiscoveryReveal.open_in(host) \
		and GameState.dialogue_queue.is_empty() and GameState.reveal_queue.is_empty() and GameState.credits_due == ""


## Main._process 가 매 프레임 부른다
static func tick(host, delta: float) -> void:
	var gs := GameState
	var visit: String = gs.current_node if gs.inside_node and not gs.in_field() else ""
	if visit != host.story_visit:  # 실제로 나가거나 다른 곳에 닿았을 때만 새 방문으로 친다(싸움이 끝나 화면이 돌아온 것은 아니다)
		reset(host)
		host.story_visit = visit
	if visit == "" or not _idle(host):
		host.story_wait = SETTLE
		return
	host.story_wait -= delta
	if host.story_wait > 0.0:
		return
	host.story_wait = 0.2
	if host.city.story_sig != signature():
		host.city.refresh()
	if TutorialPanel.scene_due(host):  # 안내 인물의 말이 먼저
		host._queue_tutorial()
		return
	for a in EventSystem.actionable_here():
		if not a.get("offer", false) and is_story(String(a["eid"])) and _auto(host, a):
			return


static func _key(eid: String) -> String:
	var st := EventSystem.state(eid)
	return "%s:%d:%d" % [eid, int(st.get("chapter", 0)), int(st.get("stage", 0))]


## 저절로 시작한다. 시작했으면 true
static func _auto(host, a: Dictionary) -> bool:
	var eid := String(a["eid"])
	var key := _key(eid)
	if host.story_tried.has(key):
		return false
	var why := blocked_why(a)
	if why != "":  # 신분이 오르거나 물건을 갖추면 그때 이어지도록, 시도한 것으로 치지 않고 한 번만 알린다
		if not host.story_tried.has(key + ":why"):
			host.story_tried[key + ":why"] = true
			GameState.note("【%s】 이어 가려면: %s" % [EventSystem.definition(eid).get("name", eid), why])
		return false
	host.story_tried[key] = true
	var chapter := int(EventSystem.state(eid).get("chapter", 0))
	if int(host.story_chapter.get(eid, chapter)) != chapter:
		return false  # 한 장이 끝나면 숨을 돌린다. 다음 장은 단추로 잇거나 다음에 들렀을 때 이어진다
	host.story_chapter[eid] = chapter
	var act := String(a["stage"].get("action", "talk"))
	if not DemoMode.on() and act in ["battle", "instance", "deliver"]:
		GameState.request_dialogue(_ask_scene(eid, a["stage"], act), func(choice: String):
			if choice == "go":
				host._event_stage(eid)
			else:
				GameState.note("【%s】 잠시 미뤘습니다 — 마을 화면의 [%s] 단추에서 이어 갑니다." % [EventSystem.definition(eid).get("name", eid), label(a)]))
	else:
		host._event_stage(eid)
	return true


static func _ask_scene(eid: String, s: Dictionary, act: String) -> Dictionary:
	var gs := GameState
	var line := "이제 싸움이 기다립니다. 지금 체력은 %d / %d입니다." % [int(gs.hp), int(gs.hp_max())]
	var go := "맞서러 간다"
	var later := "채비를 마치고 온다"
	if act == "deliver":
		line = "%s %d개를 건넬 차례입니다. (가진 것 %d개)" % [DataDB.display_name(String(s.get("item", ""))), int(s.get("qty", 1)), Inventory.count_matching(String(s.get("item", "")))]
		go = "건넨다"
		later = "나중에 건넨다"
	return {"bg": String(s.get("node", gs.current_node)), "cast": ["hero"], "title": String(EventSystem.definition(eid).get("name", "")), "key": "ask:" + _key(eid),
		"lines": [{"who": "narration", "text": line}], "choices": [{"id": "go", "text": go}, {"id": "later", "text": later}]}


## 지금 이어 갈 수 없는 까닭("" = 이어 갈 수 있음): 신분, 건넬 물건
static func blocked_why(a: Dictionary) -> String:
	if String(a["block"]) != "":
		return String(a["block"])
	var s: Dictionary = a["stage"]
	if not a.get("offer", false) and String(s.get("action", "")) == "deliver":
		var item := String(s.get("item", ""))
		var need := int(s.get("qty", 1))
		var have := Inventory.count_matching(item)
		if have < need:
			return "%s %d/%d개 필요" % [DataDB.display_name(item), have, need]
	return ""


## 이 장면에서 말을 거는 상대(npc:역할:이름 · cp_동료). 없으면 ""
static func _partner(s: Dictionary) -> String:
	var whos := [String(s.get("who", ""))]
	for ln in Dictionary(s.get("dialogue", {})).get("lines", []):
		if typeof(ln) == TYPE_DICTIONARY:
			whos.append(String(ln.get("who", "")))
	for w in whos:
		var base := String(DialogueSystem.split_who(w)["base"])
		if base.begins_with("cp_") or (base.begins_with("npc:") and base.split(":").size() >= 3):
			return base
	return ""


static func _partner_name(who: String) -> String:
	return who.split(":")[-1] if who.begins_with("npc:") else DataDB.display_name(who)


static func label(a: Dictionary) -> String:
	var s: Dictionary = a["stage"]
	var act := "" if a.get("offer", false) else String(s.get("action", "talk"))
	if act in ["battle", "instance"]:
		return "맞서러 나서기"
	if act == "deliver":
		return "%s 건네기" % DataDB.display_name(String(s.get("item", "")))
	var who := _partner(s)
	return "이야기 이어 가기" if who == "" else "%s에게 말 걸기" % _partner_name(who)


static func icon(a: Dictionary) -> Texture2D:
	var who := _partner(a["stage"])
	var t: Texture2D = null
	if String(a["stage"].get("action", "")) in ["battle", "instance"]:
		t = Assets.act_icon("attack")
	elif who.begins_with("npc:"):
		t = Assets.portrait(DialogueSystem.npc_portrait_id(who.split(":")[1], who.split(":")[2]))
	elif who != "":
		t = Assets.portrait(who)
	return t if t != null else mark(String(a["eid"]))


## 이야기 표시: 본편은 펼친 두루마리, 곁가지 이야기와 의뢰는 족자
static func mark(eid: String) -> Texture2D:
	return Assets.ui_icon("quest" if is_story(eid) else "quest_side")


## 거점 화면 오른쪽 맨 위에 놓을 이야기들(시설 사람이 들려주는 곁가지 이야기는 그 시설에 있다)
static func here() -> Array:
	return EventSystem.actionable_here().filter(func(a): return FacilityMenu.story_fac(a) == "")


static func signature() -> String:
	return "%d|" % Array(HeritageSystem.status_at(GameState.current_node)["open"]).size() + "|".join(here().map(func(a): return "%s/%s/%s" % [a["eid"], label(a), blocked_why(a)]))
