extends MinigameBase
## 논리·문답형 공용: 자모 조합 · 연표 배치 · 산학 주판 · 암행어사 심판 · 사자성어 · 유불선 문답 · 도깨비 수수께끼 · 제향 진설
## params.bank[{q, options[], answer, hint}] 에서 무작위 출제, params.need 문항 연속 정답 시 성공(오답 1회까지 허용).
## 왼쪽 한지 = 문제와 보기, 오른쪽 족자 = 그림과 실마리(유산 문제는 현장 안내판, 일반 문제는 hint 글)

const PAPER_W := 1010.0  ## 왼쪽 한지 너비
const SCROLL_W := 724.0  ## 오른쪽 족자(나무 축까지) 너비
const HINT_ICONS := {"mg_hangul_jamo": "fac:books", "mg_history_timeline": "ui:codex", "mg_abacus": "ui:ledger", "mg_amhaeng_trial": "fac:police",
	"mg_idiom": "fac:books", "mg_three_teachings": "fac:pagoda", "mg_dokkaebi_riddle": "act:unknown", "mg_jesa_table": "act:meal"}

static var _hints: Dictionary = {}  ## 문제 글 -> [실마리, 미니게임 id] (유산 문답에 섞여 나오는 일반 문제도 여기서 찾는다)

var questions: Array = []
var order: Array = []   ## 보기 섞은 순서
var qi := 0
var correct := 0
var wrong := 0
var need := 3
var feedback := ""
var buttons: Array = []
var box: VBoxContainer   ## 왼쪽: 문제 → 보기. 긴 글은 줄을 바꾼다
var ask: Label
var note: VBoxContainer  ## 오른쪽 족자: 그림 → 제목 → 실마리
var note_pic: TextureRect
var note_title: Label
var note_body: Label
var note_tip: Label
var _silk: Texture2D = UiKit.tex("cloth")


func _setup() -> void:
	box = _column(112.0, 72.0 + PAPER_W - 40.0)
	box.add_theme_constant_override("separation", 14)
	ask = _line(box, Settings.fs(28), UiKit.INK)
	var sx := _scroll_x()
	note = _column(sx + 88.0, sx + SCROLL_W - 88.0)
	note.offset_top = 236
	note.offset_bottom = -168
	note.add_theme_constant_override("separation", 12)
	note_pic = TextureRect.new()
	note_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	note_pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	note_pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	note.add_child(note_pic)
	note_title = _line(note, Settings.fs(27), Color("7a2a14"))
	note_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note_body = _line(note, Settings.fs(24), UiKit.INK)
	note_tip = _line(note, 18, Color("6b5a40"))
	if ReadAloud.on():  # 듣고 풀 시간을 더 준다
		time_limit *= 2.0
		time_left = time_limit
	var bank: Array = params.get("bank", []).duplicate()
	bank.shuffle()
	need = mini(int(params.get("need", 3)), bank.size())
	questions = bank.slice(0, mini(bank.size(), need + 1))
	# 유산의 실제 사실을 묻는 문제("why" 가 붙은 것)가 있으면 꼭 하나는 낸다.
	# 마지막 정답 뒤에는 창이 곧 닫혀 한 줄 사실을 읽을 수 없으므로 그 앞 문항에 둔다
	var facts := bank.filter(func(q): return q.has("why"))
	var early := maxi(1, need - 1)
	if not facts.is_empty() and not questions.slice(0, early).any(func(q): return q.has("why")):
		var at := randi() % early
		var last := questions.find(facts[0])
		if last >= 0:
			questions[last] = questions[at]
		questions[at] = facts[0]
	instruction = "정답을 고르세요 — %d문항 정답 시 성공(오답 1회 허용). %s" % [need, String(params.get("note", ""))]
	_show()


func _scroll_x() -> float:
	return size.x - 72.0 - SCROLL_W


func _column(left: float, right: float) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.anchor_bottom = 1.0
	v.offset_left = left
	v.offset_right = right
	v.offset_top = 184
	v.offset_bottom = -116
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(v)
	return v


func _line(into: VBoxContainer, fs: int, col: Color) -> Label:
	var l := Label.new()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	into.add_child(l)
	return l


## 보기 글: 설명 고르기처럼 여러 문장이면 첫 문장만 보여 준다
static func option_text(raw: String) -> String:
	var dot := raw.find(". ")
	return raw.left(dot) if raw.length() > 40 and dot > 8 else raw


func _show() -> void:
	for b in buttons:
		b.queue_free()
	buttons.clear()
	if qi >= questions.size():
		_end(correct >= need)
		return
	var q: Dictionary = questions[qi]
	order = range(q["options"].size())
	order.shuffle()
	ask.text = "문항 %d — %s" % [qi + 1, q["q"]]
	for i in order.size():
		var b := Button.new()
		b.text = "%d. %s" % [i + 1, option_text(String(q["options"][order[i]]))]
		b.custom_minimum_size = Vector2(0, 66)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.add_theme_font_size_override("font_size", Settings.fs(22 if b.text.length() > 40 else 26))
		b.pressed.connect(_pick.bind(order[i]))
		box.add_child(b)
		buttons.append(b)
	_show_note(q)
	_fit(box)
	_fit(note)
	var said := "" if qi > 0 and note_title.text == _read_note else note_title.text + ". " + note_body.text
	_read_note = note_title.text
	ReadAloud.say("\n".join([said, feedback, ask.text] + buttons.map(func(b): return b.text)))


var _read_note := ""  ## 이미 읽어 준 족자 제목(같은 안내판을 문항마다 되풀이해 읽지 않는다)


static func hint_of(text: String) -> Array:
	if _hints.is_empty():
		for m in DataDB.docs.get("21_minigames.json", {}).get("minigames", []):
			for x in m.get("params", {}).get("bank", []):
				if x is Dictionary and x.has("hint"):
					_hints[String(x["q"])] = [String(x["hint"]), String(m["id"])]
	return _hints.get(text, [])


## 족자에 이번 문제의 실마리를 건다
func _show_note(q: Dictionary) -> void:
	var brief := String(params.get("_brief", ""))
	var hint := hint_of(String(q["q"]))
	var pic: Texture2D = null
	if not hint.is_empty():
		var ic := String(HINT_ICONS.get(hint[1], "act:unknown")).split(":")
		pic = Assets.fac_icon(ic[1]) if ic[0] == "fac" else (Assets.ui_icon(ic[1]) if ic[0] == "ui" else Assets.act_icon(ic[1]))
		note_title.text = "실마리"
		note_body.text = hint[0]
	elif brief != "":
		var at := brief.find("\n")
		var head := brief.left(at) if at > 0 else brief
		var dot := head.find(" · ")  # 이름 아래에 지정·고장을 따로 적는다
		var under := head.substr(dot + 3) if dot > 0 else ""
		if String(q["q"]).contains("권역"):  # 고장을 묻는 문제에 고장 이름을 걸어 두지 않는다
			under = under.left(maxi(0, under.rfind(" · ")))
		note_title.text = (head.left(dot) + "\n" + under).strip_edges() if dot > 0 else head
		note_body.text = brief.substr(at + 1) if at > 0 else ""
		pic = _heritage_picture(String(params.get("_her", "")))
	else:
		pic = Assets.act_icon("unknown")
		note_title.text = "실마리"
		note_body.text = String(params.get("note", "")) if String(params.get("note", "")) != "" else "문제를 천천히 다시 읽어 보세요."
	note_tip.text = "※ 모르면 주막 소문·서점에서 지식을 쌓은 뒤 다시 오세요."
	note_tip.visible = hint.is_empty() and brief != ""
	note_pic.texture = pic
	note_pic.visible = pic != null
	var wide: bool = pic != null and pic.get_width() > pic.get_height() * 1.3
	note_pic.set_meta("h", 250.0 if wide else 132.0)
	note_pic.custom_minimum_size = Vector2(0, note_pic.get_meta("h"))


## 유산 그림: 그곳이 곧 그 유산인 자리(절·성·고개 따위)면 그곳 그림, 큰 고을 안의 유산이나 물건이면 유산 아이콘
static func _heritage_picture(hid: String) -> Texture2D:
	if hid == "":
		return Assets.act_icon("unknown")
	var h := DataDB.get_row(hid)
	var t: Texture2D = Assets.tex("res://assets/codex/heritage/%s.png" % hid)
	var nid := String(h.get("node", ""))
	# her_n016(산방굴사 석조)이 있는 곳은 온천 그림이라 뺀다
	if t == null and hid != "her_n016" and String(h.get("category", "")) in ["architecture", "scenic"] and not (String(DataDB.get_row(nid).get("type", "")) in ["city", "town", "station"]) \
			and DataDB.heritages_at(nid).size() == 1:
		t = Assets.tex("res://assets/scenes/nodes/%s.png" % nid)
	return t if t != null else Assets.any_icon(hid)


## 글자를 키웠을 때 글이 제자리 밖으로 넘치면 들어올 때까지 조금씩 줄인다(족자는 그림부터 줄인다)
func _fit(v: VBoxContainer) -> void:
	for c in v.get_children():
		if c is TextureRect or c.is_queued_for_deletion():
			continue
		if not c.has_meta("fs"):
			c.set_meta("fs", c.get_theme_font_size("font_size"))
		c.add_theme_font_size_override("font_size", int(c.get_meta("fs")))
	var room := size.y + v.offset_bottom - v.offset_top
	for step in 9:
		await get_tree().process_frame
		if not is_inside_tree() or v.get_combined_minimum_size().y <= room:
			return
		for c in v.get_children():
			if c is TextureRect:
				c.custom_minimum_size.y = float(c.get_meta("h", 132.0)) * (0.88 - step * 0.08)
			elif c.has_meta("fs"):
				c.add_theme_font_size_override("font_size", maxi(17, int(round(int(c.get_meta("fs")) * (0.94 - step * 0.05)))))


func _exit_tree() -> void:
	if ReadAloud.on():
		ReadAloud.stop()


func _pick(opt: int) -> void:
	if done:
		return
	var q: Dictionary = questions[qi]
	if opt == int(q["answer"]):
		correct += 1
		feedback = "정답!"
	else:
		wrong += 1
		feedback = "오답 — 정답: %s" % option_text(String(q["options"][int(q["answer"])]))
		if wrong > 1:
			_end(false)
			return
	if String(q.get("why", "")) != "":  # 답 뒤에 붙는 한 줄 사실
		feedback += "  " + String(q["why"])
	qi += 1
	if correct >= need:
		_end(true)
		return
	_show()


func _input(ev: InputEvent) -> void:  # [M9] 보기 버튼에 포커스가 있어도 숫자키가 먹게
	if not is_visible_in_tree():
		return
	if ev is InputEventKey and ev.pressed and not ev.echo:
		var k: int = ev.keycode - KEY_1
		if k >= 0 and k < order.size():
			_pick(order[k])
			get_viewport().set_input_as_handled()


func _draw_game() -> void:
	_draw_paper(Rect2(72, 164, PAPER_W, size.y - 164 - 96))
	_draw_scroll()
	# 긴 정답·한 줄 사실은 줄을 바꾸고, 보기 아래 빈자리(58px)에 들 때까지 글자를 줄인다
	var line := "정답 %d/%d   %s" % [correct, need, feedback]
	var fs := Settings.fs(25)
	var w := size.x - 160.0
	while fs > 15 and font.get_multiline_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, w, fs).y > 58.0:
		fs -= 1
	var h: float = font.get_multiline_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, w, fs).y
	draw_multiline_string(font, Vector2(80, size.y - 18.0 - h + font.get_ascent(fs)), line, HORIZONTAL_ALIGNMENT_LEFT, w, fs, -1, UiKit.GOLD)


## 족자: 걸이 끈 → 비단 → 한지 → 위아래 나무 축
func _draw_scroll() -> void:
	var x := _scroll_x()
	var r := Rect2(x + 30, 178, SCROLL_W - 60, size.y - 178 - 110)
	draw_rect(Rect2(r.position + Vector2(8, 10), r.size), Color(0, 0, 0, 0.28))
	if _silk:
		draw_texture_rect(_silk, r, true, Color(1.25, 1.2, 1.15))
	else:
		draw_rect(r, Color("1d4a63"))
	draw_rect(r, Color(UiKit.LINE, 0.8), false, 2.0)
	var inner := Rect2(r.position + Vector2(28, 40), r.size - Vector2(56, 80))
	draw_rect(inner.grow(5), UiKit.LINE)
	draw_rect(inner, Color("f6ead0"))
	draw_rect(inner.grow(-9), Color(UiKit.LINE, 0.55), false, 1.5)
	for y in [r.position.y, r.end.y]:
		var rod := Rect2(x + 14, y - 13, SCROLL_W - 28, 26)
		draw_rect(Rect2(rod.position + Vector2(0, 6), rod.size), Color(0, 0, 0, 0.25))
		draw_rect(rod, Color("6e3f1f"))
		draw_rect(Rect2(rod.position + Vector2(0, 4), Vector2(rod.size.x, 5)), Color("a4683a"))
		draw_rect(Rect2(rod.position + Vector2(0, 20), Vector2(rod.size.x, 6)), Color("4a2812"))
		for ex in [rod.position.x - 12, rod.end.x - 2]:
			draw_rect(Rect2(ex, y - 17, 14, 34), UiKit.LINE)
			draw_rect(Rect2(ex, y - 17, 14, 34), Color("7d5a22"), false, 2.0)
