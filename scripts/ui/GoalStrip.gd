class_name GoalStrip
extends Button
## [지금 할 일] 한 줄: 설명을 넘겼어도 어디로 가서 무엇을 할지 늘 보인다. 누르면 퀘스트 창에서 그 일을 펼친다.
## 본편 이야기가 먼저이고, 없으면 따라가기로 정한 의뢰. 대화·싸움·다른 창이 떠 있을 때만 숨고, 안내 쪽지와는 나란히 보인다.
## 글은 안쪽 이름표에 둔다(단추 글로 두면 안내 화살표가 같은 낱말의 단추로 잘못 안다).

const W := CityView.GOAL_W

var body: Label
var icon_box: TextureRect  ## 본편 두루마리 / 의뢰 족자
var goal := {}   ## {key, text}
var _sig := ""
var _wait := 0.0


func _init() -> void:
	focus_mode = Control.FOCUS_NONE
	size = Vector2(W, 54)
	for st in ["normal", "hover", "pressed"]:
		add_theme_stylebox_override(st, UiKit.plate(0.9 if st == "normal" else 1.0))
	var head := Label.new()
	head.text = "할 일"
	head.position = Vector2(60, 11)
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiKit.bold(head, 22)
	UiKit.ink(head, Color("ffe08a"))
	add_child(head)
	body = Label.new()
	icon_box = TextureRect.new()
	icon_box.position = Vector2(12, 6)
	icon_box.size = Vector2(42, 42)
	icon_box.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon_box.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(icon_box)
	body.position = Vector2(124, 12)
	body.size = Vector2(W - 140, 30)
	body.clip_text = true
	body.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_theme_font_size_override("font_size", 21)
	body.add_theme_color_override("font_color", UiKit.CREAM)
	add_child(body)
	hide()


## 지금 할 일: {key: 퀘스트 창에서 고를 것, text: 한 줄}. 없으면 {}
static func current() -> Dictionary:
	var gs := GameState
	for eid in gs.events_state.keys():
		var id := String(eid)
		if not EventSystem.is_active(id) or not StoryFlow.is_story(id):
			continue
		var s := EventSystem.current_stage(id)
		if s.is_empty():
			continue
		var place := HiddenSystem.place_text(String(s.get("node", "")))
		var block := EventSystem.rank_block(id)
		var here := String(s.get("node", "")) == gs.current_node and not gs.in_field()
		var why := StoryFlow.blocked_why({"stage": s, "block": block})
		if why != "":
			return {"key": "e:" + id, "text": why if block != "" else "%s · %s" % [place, why], "full": "%s\n%s" % [EventSystem.stage_text(id), why]}
		return {"key": "e:" + id, "text": "이곳에서 이야기를 이어 가기" if here else "%s(으)로 가기" % place, "full": EventSystem.stage_text(id)}
	var q := String(gs.tracked_quest_id)
	if gs.active_quests.has(q):
		var t := RouteQueue.current_target(q)
		return {"key": "q:" + q, "text": "%s · %s" % [DataDB.display_name(DataDB.node_of(t)), gs.active_quests[q].get("name", "")], "full": String(gs.active_quests[q].get("name", ""))}
	return {}


static func open(host) -> void:
	var g := current()
	if g.is_empty():
		return
	host._close_all_modals()
	host.journal_modal.open_journal(String(g["key"]))


## 매 프레임: 자리와 보임만 맞추고, 글은 가끔 새로 읽는다
func sync(host, delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_wait = 0.4
		goal = {} if host.title_active else current()
		var sig := str(goal)
		if sig != _sig:
			_sig = sig
			icon_box.texture = Assets.ui_icon("quest" if String(goal.get("key", "")).begins_with("e:") else "quest_side")
			body.text = _josa(String(goal.get("text", "")))
			tooltip_text = InventorySkill._wrap("%s\n누르면 자세히 봅니다" % goal.get("full", ""))
	var in_city: bool = host.city != null and host.city.visible
	visible = not goal.is_empty() and not TutorialPanel._busy(host) \
		and not MainMenuModal.any_open(host) and not host.map_modal.visible and not host.dash.menu_pop.visible \
		and (host.city.scenery_toggle.visible and not host.city._view_only if in_city else true)
	position = Vector2(20, 160) if in_city else Vector2(28, 166)


## "(으)로"를 앞 글자에 맞게 고친다. 괄호로 끝나면 괄호 앞 이름을 본다
static func _josa(t: String) -> String:
	var i := t.find("(으)로")
	if i <= 0:
		return t
	var nm := t.left(i)
	if nm.ends_with(")"):
		nm = nm.left(nm.rfind("(")).strip_edges()
	var c := nm.unicode_at(nm.length() - 1)
	var jong := (c - 0xAC00) % 28 if c >= 0xAC00 and c <= 0xD7A3 else 0
	return t.replace("(으)로", "로" if jong == 0 or jong == 8 else "으로")
