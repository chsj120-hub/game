extends MinigameBase
## 논리·문답형 공용: 자모 조합 · 연표 배치 · 산학 주판 · 암행어사 심판 · 사자성어 · 유불선 문답 · 도깨비 수수께끼 · 제향 진설
## params.bank[{q, options[], answer}] 에서 무작위 출제, params.need 문항 연속 정답 시 성공(오답 1회까지 허용).

var questions: Array = []
var order: Array = []   ## 보기 섞은 순서
var qi := 0
var correct := 0
var wrong := 0
var need := 3
var feedback := ""
var buttons: Array = []
var box: VBoxContainer   ## 안내판 → 문제 → 보기 → 풀이. 긴 글은 줄을 바꾼다
var ask: Label


func _setup() -> void:
	box = VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.offset_left = 80
	box.offset_right = -80
	box.offset_top = 140
	box.offset_bottom = -70
	box.add_theme_constant_override("separation", 12)
	add_child(box)
	var brief := String(params.get("_brief", ""))
	if brief != "":
		_line(Settings.fs(20), Color(0.8, 0.9, 1.0)).text = brief
		_line(18, Color(0.7, 0.7, 0.6)).text = "※ 안내판을 잘 읽으면 풀 수 있습니다. 모르면 주막 소문·서점에서 지식을 쌓은 뒤 다시 오세요."
	ask = _line(Settings.fs(26), Color(1, 0.95, 0.8))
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


func _line(fs: int, col: Color) -> Label:
	var l := Label.new()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	box.add_child(l)
	return l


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
		b.text = "%d. %s" % [i + 1, q["options"][order[i]]]
		b.custom_minimum_size = Vector2(760, 52)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if b.text.length() > 40:  # 설명 고르기처럼 긴 보기
			b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			b.add_theme_font_size_override("font_size", Settings.fs(21))
		else:
			b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			b.add_theme_font_size_override("font_size", Settings.fs(25))
		b.pressed.connect(_pick.bind(order[i]))
		box.add_child(b)
		buttons.append(b)
	_fit_text()
	var brief := String(params.get("_brief", "")) if qi == 0 else ""
	ReadAloud.say("\n".join([brief, feedback, ask.text] + buttons.map(func(b): return b.text)))


## 글자를 키웠을 때 안내판과 보기가 화면 아래로 넘치면 들어올 때까지 조금씩 줄인다
func _fit_text() -> void:
	var labels: Array = box.get_children().filter(func(c): return not c.is_queued_for_deletion() and not c.has_meta("fs"))
	for c in labels:
		c.set_meta("fs", c.get_theme_font_size("font_size"))
	for step in 8:
		await get_tree().process_frame
		if not is_inside_tree() or box.get_combined_minimum_size().y <= size.y - 210.0:
			return
		for c in box.get_children():
			if c.has_meta("fs"):
				c.add_theme_font_size_override("font_size", maxi(17, int(round(int(c.get_meta("fs")) * (0.94 - step * 0.06)))))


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
		feedback = "오답 — 정답: %s" % q["options"][int(q["answer"])]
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
	# 긴 정답·한 줄 사실은 줄을 바꾸고, 보기 아래 빈자리(66px)에 들 때까지 글자를 줄인다
	var line := "정답 %d/%d   %s" % [correct, need, feedback]
	var fs := Settings.fs(25)
	var w := size.x - 160.0
	while fs > 15 and font.get_multiline_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, w, fs).y > 66.0:
		fs -= 1
	var h: float = font.get_multiline_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, w, fs).y
	draw_multiline_string(font, Vector2(80, size.y - 4.0 - h + font.get_ascent(fs)), line, HORIZONTAL_ALIGNMENT_LEFT, w, fs, -1, Color(0.9, 0.9, 0.6))
