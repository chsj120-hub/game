class_name DialogueView
extends Control
## 대화 화면 (1920×1080 전체 오버레이)
##   배경: 노드 삽화(res://assets/scenes/…) — 없으면 노드 유형 색
##   인물: 상반신 초상(res://assets/portraits/<id>.png · npc_<역할>.png) 최대 3명, 말하는 사람만 밝게. 초상이 없으면 실루엣+이름
##   하단 대화창: 이름표 + 타자기 효과 본문. 클릭·Space·Enter 로 넘김
##   선택지: 화면 가운데. 조건(req) 미충족 선택지는 비활성 + 사유 표시. 숫자키 1~9 로도 선택
##   확장 줄(docs/대사_작성_지침.md): emotion → 표정 초상 · reaction.sfx 효과음 · reaction.anim 초상 동작 ·
##   reaction.follow_up 본문 아래 작은 글씨 · illust.needed 하이라이트 일러스트(assets/illust/<id>.png, 없으면 평소 화면)
## 끝나면 finished(choice_id) — 선택지가 없던 대화는 "".

signal finished(choice_id: String)

const W := 1920.0
const H := 1080.0
const BOX_Y := 780.0
const CHOICE_W := 900.0
const QUIET := Color(0.76, 0.75, 0.78)  ## 듣고 있는 사람(살짝만 가라앉힌다)
const BOX_H := 290.0
const CPS := 48.0
const BUST := Vector2(470, 640)

var d: Dictionary = {}
var lines: Array = []
var li := 0
var shown := 0.0
var typing := false
var in_choice := false
var picked := ""
var showing_result := false
var cast: Array = []
var mood_on := false         ## 이 대화가 장면 음악을 틀었는가
var busts: Dictionary = {}   ## who -> Bust
var bg_tex: TextureRect
var bg_col: ColorRect
var scape: Control           ## 길·물 위의 풍경(d.scape = "road"·"sea"). 있으면 장소 그림 대신 보인다
var dim: ColorRect
var box: PanelContainer
var name_plate: PanelContainer
var name_lbl: Label
var title_lbl: Label
var text_lbl: Label
var next_mark: Label
var choice_box: VBoxContainer
var choice_scroll: ScrollContainer
var choice_buttons: Array = []
var cg: TextureRect          ## 하이라이트 일러스트(줄 단위)
var relic: PanelContainer    ## 유산 이야기 첫 장면에 띄우는 유산 그림(scene.relic)
var follow_lbl: Label        ## reaction.follow_up
var last_line: Dictionary = {}


class Bust extends Control:
	var info: Dictionary = {}
	var tex: Texture2D
	var home_x := 0.0  ## 제자리(동작이 끊겨도 여기로 돌아온다)
	var move: Tween    ## 지금 하는 동작

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		if tex:
			var ts := tex.get_size()
			var sc := minf(r.size.x / ts.x, r.size.y / ts.y)
			var ds := ts * sc
			var area := Rect2(Vector2((r.size.x - ds.x) / 2.0, r.size.y - ds.y), ds)
			draw_texture_rect(tex, Rect2(area.position + Vector2(6, 5), ds), false, Color(0.08, 0.05, 0.02, 0.19))
			draw_texture_rect(tex, area, false)
			return
		var col: Color = info.get("color", Color(0.4, 0.4, 0.4))
		var cx := r.size.x / 2.0
		var body := PackedVector2Array([Vector2(cx - 190, r.size.y), Vector2(cx - 150, r.size.y - 230), Vector2(cx - 70, r.size.y - 300),
			Vector2(cx + 70, r.size.y - 300), Vector2(cx + 150, r.size.y - 230), Vector2(cx + 190, r.size.y)])
		draw_colored_polygon(body, col.darkened(0.35))
		draw_circle(Vector2(cx, r.size.y - 390), 92, col.darkened(0.15))
		draw_rect(Rect2(cx - 120, r.size.y - 505, 240, 26), col.darkened(0.55))  # 갓 챙
		draw_rect(Rect2(cx - 50, r.size.y - 575, 100, 72), col.darkened(0.55))   # 갓 모자
		var f: Font = Assets.font_ui if Assets.font_ui else ThemeDB.fallback_font
		var nm := String(info.get("name", ""))
		var w := f.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
		draw_string(f, Vector2(cx - w / 2.0, r.size.y - 120), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(1, 1, 1, 0.85))


func _ready() -> void:
	position = Vector2.ZERO
	size = Vector2(W, H)
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	bg_col = ColorRect.new()
	bg_col.size = size
	bg_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg_col)
	bg_tex = TextureRect.new()
	bg_tex.size = size
	bg_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg_tex)
	scape = Control.new()
	scape.size = size
	scape.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	scape.mouse_filter = Control.MOUSE_FILTER_IGNORE
	scape.draw.connect(_draw_scape)
	scape.hide()
	bg_tex.add_child(scape)
	cg = TextureRect.new()
	cg.size = Vector2(W, H)
	cg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	cg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cg.hide()
	box = PanelContainer.new()
	box.position = Vector2(40, BOX_Y)
	box.size = Vector2(W - 80, BOX_H)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var scroll_frame: StyleBox = Assets.frame_style("scroll_box", 52, 70, 34)  # 대화창은 남색 족자 테두리
	if scroll_frame == null:
		scroll_frame = Assets.panel_style("dialogue", Assets.PAPER, Assets.BRASS)
	box.add_theme_stylebox_override("panel", scroll_frame)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(v)
	title_lbl = Label.new()
	if Assets.font_bold:
		title_lbl.add_theme_font_override("font", Assets.font_bold)
	title_lbl.add_theme_font_size_override("font_size", 23)
	title_lbl.add_theme_color_override("font_color", Color(0.5, 0.3, 0.12))
	v.add_child(title_lbl)
	text_lbl = Label.new()
	if Assets.font_text:
		text_lbl.add_theme_font_override("font", Assets.font_text)
	text_lbl.add_theme_constant_override("line_spacing", 6)
	text_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_lbl.custom_minimum_size = Vector2(W - 240, 110)
	text_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	text_lbl.add_theme_font_size_override("font_size", Settings.fs(30))
	text_lbl.add_theme_color_override("font_color", Color(0.2, 0.12, 0.05))  # v2: 한지 대화창 위 짙은 글씨
	v.add_child(text_lbl)
	follow_lbl = Label.new()
	follow_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	follow_lbl.add_theme_font_size_override("font_size", Settings.fs(24))
	follow_lbl.add_theme_color_override("font_color", Color(0.42, 0.28, 0.12, 0.9))
	follow_lbl.custom_minimum_size = Vector2(W - 240, 0)
	follow_lbl.size = Vector2(W - 240, 0)  # 폭을 모르는 채 처음 나타나면 한 글자씩 줄이 바뀐 높이로 재어 대화창이 화면을 덮는다
	follow_lbl.hide()
	v.add_child(follow_lbl)
	v.minimum_size_changed.connect(_fit_box, CONNECT_DEFERRED)
	next_mark = Label.new()
	next_mark.text = "▼ 클릭 · Space"
	next_mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	next_mark.add_theme_font_size_override("font_size", 23)
	next_mark.add_theme_color_override("font_color", Assets.INDIGO)
	v.add_child(next_mark)
	name_plate = PanelContainer.new()
	name_plate.position = Vector2(80, BOX_Y - 52)
	name_plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_lbl = Label.new()
	Assets.title(name_lbl, 32)
	name_plate.add_child(name_lbl)
	var skip := Button.new()
	skip.text = "건너뛰기 ▶▶"
	skip.position = Vector2(W - 250, 24)  # 이름표가 오른쪽에도 오므로 위 구석으로
	UiKit.skin(skip, "plate", [14, 14, 14, 14], [26, 10, 26, 10])
	UiKit.ink(skip, UiKit.CREAM, true)
	skip.pressed.connect(_skip)
	dim = ColorRect.new()
	dim.color = Color(UiKit.DEEP, 0.2)
	dim.size = Vector2(W, BOX_Y)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.hide()
	choice_box = VBoxContainer.new()
	choice_box.add_theme_constant_override("separation", 14)
	choice_box.hide()
	# 층 순서: 배경 → 인물 → 일러스트 → (dim) → 대화창 → 이름표 → 선택지
	add_child(cg)
	add_child(dim)
	add_child(box)
	add_child(name_plate)
	add_child(skip)
	# [H10] 선택지가 많아도 화면 밖으로 넘치지 않게 스크롤 상자 안에
	choice_scroll = ScrollContainer.new()
	choice_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	choice_scroll.hide()
	add_child(choice_scroll)
	choice_scroll.follow_focus = true
	choice_scroll.add_child(choice_box)
	choice_box.minimum_size_changed.connect(_layout_choices)
	grab_focus()


## 장면 시작
func start(scene: Dictionary) -> void:
	d = scene
	lines = d.get("lines", [])
	var bg := String(d.get("bg", GameState.current_node))
	bg_col.color = DialogueSystem.background_color(bg)
	bg_tex.texture = DialogueSystem.background(bg)
	scape.visible = String(d.get("scape", "")) != ""
	title_lbl.text = String(d.get("title", ""))
	cast = []
	for w in d.get("cast", []):
		var wb := String(DialogueSystem.split_who(String(w))["base"])
		if wb != "" and wb != "narration" and not (wb in cast):
			cast.append(wb)
	for ln in lines:
		var w2 := String(DialogueSystem.split_who(DialogueSystem.line_who(ln))["base"])
		if w2 != "" and w2 != "narration" and not (w2 in cast):
			cast.append(w2)
	if cast.has("hero"):
		cast.erase("hero")
		cast.push_front("hero")
	cast = cast.slice(0, 3)
	_build_busts()
	_build_relic(String(d.get("relic", "")))
	li = 0
	if lines.is_empty():
		_after_lines()
	else:
		_show_line()


## 길이나 물 위에서 벌어진 일의 배경: 걷기 화면과 같은 고장 풍경
func _draw_scape() -> void:
	var area := Vector2(W, H)
	var night := GameState.is_night()
	var walk := fmod(float(GameState.minutes) * 7.0, 4000.0)  # 만날 때마다 다른 자리
	if String(d.get("scape", "")) == "sea":
		Landscape.sea(scape, area, 560.0, walk, night)
		return
	Landscape.sky(scape, area, 700.0, walk, night)
	Landscape.land(scape, area, GameState.current_region, 700.0, walk, night)


func _bust_portrait(speaker: Dictionary) -> Texture2D:
	var original: Texture2D = speaker.get("portrait")
	if speaker.get("base") != "hero" or GameState.hero_name != "김만덕":
		return original
	if original and original.resource_path.contains("/expr/hero_mandeok_"):
		return original
	return Assets.mandeok_portrait()


func _build_busts() -> void:
	for b in busts.values():
		b.queue_free()
	busts.clear()
	var xs: Array = {1: [510.0], 2: [510.0, 1410.0], 3: [430.0, 960.0, 1490.0]}.get(cast.size(), [])
	for i in cast.size():
		var b := Bust.new()
		b.info = DialogueSystem.speaker(String(cast[i]))
		b.tex = _bust_portrait(b.info)
		b.size = BUST
		b.position = Vector2(float(xs[i]) - BUST.x / 2.0, BOX_Y + 40 - BUST.y)
		b.home_x = b.position.x
		b.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(b)
		move_child(b, 2 + i)  # 배경 바로 위
		busts[String(cast[i])] = b


## 유산 그림 액자: 두 사람이면 그 사이 가운데에 크게, 셋이면 왼쪽 위 구석에 작게(인물 뒤)
func _build_relic(hid: String) -> void:
	if relic != null:
		relic.queue_free()
		relic = null
	var tex: Texture2D = Assets.tex(Assets.ROOT + "icons/heritage/%s.png" % hid) if hid != "" else null
	if tex == null:
		return
	var big := cast.size() < 3
	var px := 288.0 if big else 144.0
	relic = PanelContainer.new()
	relic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	relic.add_theme_stylebox_override("panel", Assets.panel_style("modal", Assets.PAPER, Assets.BRASS))
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	relic.add_child(v)
	var pic := TextureRect.new()
	pic.texture = tex
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.custom_minimum_size = Vector2(px, px)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(pic)
	var cap := Label.new()
	cap.text = DataDB.display_name(hid)
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cap.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cap.custom_minimum_size = Vector2(px, 0)
	cap.add_theme_font_size_override("font_size", 24 if big else 18)
	cap.add_theme_color_override("font_color", Color(0.35, 0.2, 0.06))
	v.add_child(cap)
	add_child(relic)
	move_child(relic, 2)  # 배경 바로 위, 인물 뒤
	var sz := relic.get_combined_minimum_size()
	relic.size = sz
	relic.position = Vector2((W - sz.x) / 2.0, 120.0) if big else Vector2(24.0, 24.0)


## 고르는 동안 주인공은 왼쪽 끝, 마주한 사람은 오른쪽 끝으로 비켜서 가운데 선택지를 가리지 않는다
func _part_busts() -> void:
	var left := "hero" if busts.has("hero") else ""
	var right := ""
	for ln in lines:  # 주인공이 마지막에 말했어도, 물음을 꺼낸 사람이 서 있게 한다
		var w := String(DialogueSystem.split_who(DialogueSystem.line_who(ln))["base"])
		if w != left and busts.has(w):
			right = w
	for w in busts:
		if right == "" and w != left:
			right = w
	for w in busts:
		var b: Bust = busts[w]
		if b.move != null:
			b.move.kill()
		b.move = create_tween().set_parallel()
		b.move.tween_property(b, "modulate", Color(1, 1, 1, 1.0 if w in [left, right] else 0.0), 0.25)
		if w in [left, right]:
			b.move.tween_property(b, "position:x", (260.0 if w == left else W - 260.0) - BUST.x / 2.0, 0.3).set_trans(Tween.TRANS_SINE)


func _focus(who: String) -> void:
	for w in busts.keys():
		var on: bool = w == who
		var b: Bust = busts[w]
		if b.move != null:  # 앞 대사의 동작이 남아 있으면 끊고 제자리에서 시작한다
			b.move.kill()
			b.move = null
		b.modulate = Color(1, 1, 1) if on else QUIET
		b.position = Vector2(b.home_x, BOX_Y + 40 - BUST.y - (12.0 if on else 0.0))


func _show_line() -> void:
	var ln: Dictionary = lines[li]
	var il = ln.get("illust", {})
	var iid = il.get("illust_id") if typeof(il) == TYPE_DICTIONARY else null  # 비어 있으면 null
	if iid is String and IntroView.ILLUST_CLIPS.has(iid) and IntroView.cutscene(IntroView.ILLUST_CLIPS[iid]):
		hide()  # 영상이 끝난 뒤에 이 대사를 시작한다(글·목소리·소리가 영상 뒤에서 지나가 버리지 않게)
		await IntroView.current.finished
		if not is_inside_tree() or is_queued_for_deletion():
			return
		show()
		grab_focus()
	last_line = ln
	if String(ln.get("bgm", "")) != "":  # 이 줄부터 장면 음악(슬픔·잔치·긴장·귀신). 대화가 끝나면 되돌린다
		mood_on = true
		AudioManager.scene_bgm(String(ln["bgm"]))
	var who := DialogueSystem.line_who(ln)
	var sp := DialogueSystem.speaker(who)
	var base := String(sp.get("base", who))
	if busts.has(base):
		busts[base].tex = _bust_portrait(sp)
		busts[base].queue_redraw()
	_set_name(String(sp.get("name", "")))
	_place_name(base)
	_focus(base)
	var ill := DialogueSystem.illust_tex(ln)
	cg.texture = ill
	cg.visible = ill != null
	for b in busts.values():
		b.visible = ill == null
	if relic != null:
		relic.visible = ill == null
	var rc := DialogueSystem.reaction(ln)
	var sfx := DialogueSystem.sfx_key(String(rc.get("sfx", "")))
	if sfx != "":
		AudioManager.play_sfx(sfx)
	if ill != null and String(rc.get("illust_sfx", "")) != "":
		var isfx := DialogueSystem.sfx_key(String(rc.get("illust_sfx", "")))
		if isfx != "" and isfx != sfx:
			AudioManager.play_sfx(isfx)
	if busts.has(base) and String(rc.get("anim", "")) != "":
		_anim(busts[base], String(rc["anim"]))
	follow_lbl.hide()
	_type(DialogueSystem.line_text(ln))


## reaction.anim — 말하는 초상의 짧은 동작(nod 끄덕 · shake_head 도리도리 · gasp 움찔 · strike_pose 앞으로 · sigh 가라앉음)
func _anim(b: Bust, anim: String) -> void:
	var p0 := b.position
	var tw := create_tween()
	b.move = tw
	match anim:
		"nod":
			tw.tween_property(b, "position:y", p0.y + 14, 0.12)
			tw.tween_property(b, "position:y", p0.y, 0.12)
			tw.tween_property(b, "position:y", p0.y + 10, 0.1)
			tw.tween_property(b, "position:y", p0.y, 0.1)
		"shake_head":
			for dx in [-14.0, 14.0, -10.0, 10.0, 0.0]:
				tw.tween_property(b, "position:x", p0.x + dx, 0.06)
		"gasp":
			tw.tween_property(b, "position:y", p0.y - 26, 0.08)
			tw.tween_property(b, "position:y", p0.y, 0.2)
		"strike_pose":
			var dir := 1.0 if p0.x + BUST.x / 2.0 < W / 2.0 else -1.0
			tw.tween_property(b, "position:x", p0.x + 60.0 * dir, 0.1)
			tw.tween_interval(0.25)
			tw.tween_property(b, "position:x", p0.x, 0.2)
		"sigh":
			tw.tween_property(b, "position:y", p0.y + 18, 0.5)
			tw.parallel().tween_property(b, "modulate", Color(0.8, 0.8, 0.85), 0.5)
			tw.tween_property(b, "position:y", p0.y, 0.4)
			tw.parallel().tween_property(b, "modulate", Color(1, 1, 1), 0.4)
		_:
			tw.kill()


func _set_name(nm: String) -> void:
	name_lbl.text = nm
	name_plate.visible = nm != ""
	# 이름표 = 쪽빛 천 조각
	if not name_plate.has_theme_stylebox_override("panel"):
		name_plate.add_theme_stylebox_override("panel", UiKit.patch("plate", [14, 14, 14, 14], [40, 8, 40, 8]))
		UiKit.ink(name_lbl, UiKit.CREAM, true)


## 이름표는 말하는 사람 쪽(오른쪽에 선 사람이면 오른쪽)에 단다
func _place_name(who: String) -> void:
	name_plate.reset_size()
	var right: bool = busts.has(who) and busts[who].position.x + BUST.x / 2.0 > W / 2.0 + 1.0
	var pw := name_plate.get_combined_minimum_size().x
	name_plate.position.x = W - 110.0 - pw if right else 110.0


func _type(t: String) -> void:
	text_lbl.text = t
	text_lbl.visible_characters = 0
	shown = 0.0
	typing = true
	next_mark.modulate.a = 0.0
	var extra := String(DialogueSystem.reaction(last_line).get("follow_up", "")) if not showing_result else ""
	ReadAloud.say("%s%s\n%s" % [name_lbl.text + ". " if name_plate.visible else "", t, extra])
	_fit_box.call_deferred()


func _process(delta: float) -> void:
	if not typing:
		next_mark.modulate.a = 0.0 if in_choice else 0.85 + 0.15 * sin(Time.get_ticks_msec() / 350.0)
		return
	shown += CPS * delta
	text_lbl.visible_characters = int(shown)
	if int(shown) >= text_lbl.text.length():
		_finish_typing()


func _finish_typing() -> void:
	typing = false
	text_lbl.visible_characters = -1
	var fu := String(DialogueSystem.reaction(last_line).get("follow_up", "")) if not showing_result else ""
	var gl := DialogueSystem.glossary_note(last_line) if not showing_result else ""
	follow_lbl.text = "
".join(PackedStringArray(["↳ " + fu] if fu != "" else []) + PackedStringArray([gl] if gl != "" else []))
	follow_lbl.visible = follow_lbl.text != ""
	_fit_box.call_deferred()


## 긴 대사+덧붙임 글로 창이 커지면 화면 아래로 넘치지 않게 위로 올림(이름표도 함께)
func _fit_box() -> void:
	box.size = Vector2(W - 80, BOX_H)  # 내용이 더 크면 최소 크기로 늘어남
	box.position.y = minf(BOX_Y, H - 6.0 - box.size.y)
	name_plate.position.y = box.position.y - 52.0


func _advance() -> void:
	if in_choice:
		return
	if typing:
		_finish_typing()
		return
	if showing_result:
		_finish()
		return
	if li < lines.size() - 1:
		li += 1
		_show_line()
		return
	_after_lines()


func _after_lines() -> void:
	if Array(d.get("choices", [])).size() > 0 and picked == "":
		_show_choices()
	else:
		_finish()


func _skip() -> void:
	if in_choice:
		return
	var last := maxi(0, lines.size() - 1)
	if not showing_result and li < last and Array(d.get("choices", [])).size() > 0 and not Dictionary(lines[last]).has("illust"):
		li = last  # 고르는 장면이면 무엇을 묻는지 보이게 마지막 말까지는 띄운다
		_show_line()
	_finish_typing()
	li = last
	if showing_result:
		_finish()
	else:
		_after_lines()


# ---------------------------------------------------------------- 선택지 (가운데)
func _show_choices() -> void:
	in_choice = true
	next_mark.modulate.a = 0.0
	for b in choice_buttons:
		b.queue_free()
	choice_buttons.clear()
	var n := 0
	var enabled_cnt := 0
	var choices: Array = d.get("choices", [])
	if choices.is_empty():  # [H10] 선택지가 비어 있으면 닫기 하나
		choices = [{"id": "", "text": "닫기"}]
	for c in choices:
		var reason := DialogueSystem.choice_block(c)
		var cost := DialogueSystem.cost_text(c)
		n += 1
		var b := _choice_btn(n, "%s%s%s" % [String(c.get("text", "")), "" if cost == "" else "   〔드는 것: %s〕" % cost, "" if reason == "" else "   ✕ " + reason])
		b.disabled = reason != ""
		if not b.disabled:
			enabled_cnt += 1
		b.tooltip_text = reason
		b.pressed.connect(_pick.bind(String(c.get("id", "")), String(c.get("result", ""))))
		choice_box.add_child(b)
		choice_buttons.append(b)
	if enabled_cnt == 0:  # 모든 선택지가 조건 미달일 때 화면 영구 프리징 방지
		n += 1
		var fb := _choice_btn(n, "지금은 조건이 맞지 않는다 (물러난다)")
		fb.pressed.connect(_pick.bind("", ""))
		choice_box.add_child(fb)
		choice_buttons.append(fb)
	ReadAloud.say("고르세요.\n" + "\n".join(range(choice_buttons.size()).map(func(i): return "%d. %s" % [i + 1, choice_buttons[i].text.replace("✕", ". 지금은 고를 수 없음,")])))
	_part_busts()
	dim.show()
	choice_box.show()
	choice_box.size = Vector2(CHOICE_W, 0)
	_layout_choices()
	choice_scroll.show()
	for b in choice_buttons:
		if not b.disabled:
			b.grab_focus()
			break


## 한지 딱지 선택지: 왼쪽 쪽빛 칸에 번호
func _choice_btn(no: int, text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(CHOICE_W, 64)
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # 긴 선택지와 ✕ 조건이 화면 밖으로 안 나가게
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	UiKit.skin(b, "label", [78, 10, 10, 10], [98, 12, 24, 12])
	var ring := UiKit.box(Color(1.0, 0.8, 0.35, 0.16), Color("e3bd68"), 3, 8)  # 키보드로 고르는 중인 줄
	b.add_theme_stylebox_override("focus", ring)
	UiKit.bold(b, Settings.fs(25))
	UiKit.ink(b, UiKit.INK)
	b.add_theme_color_override("font_disabled_color", Color("5b5146"))
	var num := Label.new()
	num.text = str(no)
	num.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	num.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	num.anchor_bottom = 1.0
	num.offset_left = 8
	num.offset_right = 72
	num.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiKit.bold(num, 30)
	num.add_theme_color_override("font_color", UiKit.GOLD)
	b.add_child(num)
	return b


## 줄바꿈된 버튼의 실제 높이에 맞춰 선택지 상자를 놓는다
func _layout_choices() -> void:
	var hgt := minf(choice_box.get_combined_minimum_size().y, BOX_Y - 130.0)
	choice_scroll.size = Vector2(CHOICE_W + 20.0, hgt)
	choice_scroll.position = Vector2((W - CHOICE_W) / 2.0, maxf(60.0, BOX_Y - hgt - 90.0))  # 두 사람 사이 가운데, 많으면 스크롤


func _pick(cid: String, result: String) -> void:
	picked = cid
	in_choice = false
	dim.hide()
	choice_box.hide()
	choice_scroll.hide()
	if result == "":
		_finish()
		return
	showing_result = true
	var nm := ""
	var body := result
	var k := result.find(": ")
	if k > 0 and k < 18:
		nm = result.substr(0, k)
		body = result.substr(k + 2)
	var who := ""
	for w in busts.keys():
		if String(busts[w].info.get("name", "")) == nm:
			who = w
	_set_name(nm)
	var was := {}
	for w in busts:
		was[w] = busts[w].position.x
	_focus(who)
	_place_name(who)
	for w in busts:  # 비켜섰던 자리에서 제자리로 돌아온다
		var b: Bust = busts[w]
		b.position.x = was[w]
		b.move = create_tween()
		b.move.tween_property(b, "position:x", b.home_x, 0.3).set_trans(Tween.TRANS_SINE)
	_type(body)


func _finish() -> void:
	set_process(false)
	if ReadAloud.on():
		ReadAloud.stop()
	_end_mood()
	finished.emit(picked)
	queue_free()


## 불러오기·타이틀로 나가기처럼 대화가 중간에 치워질 때도 장면 음악을 거둔다
func _exit_tree() -> void:
	_end_mood()


func _end_mood() -> void:
	if mood_on:  # 이 대화가 튼 것만 거둔다(바로 이어지는 다음 대화의 음악은 건드리지 않는다)
		mood_on = false
		AudioManager.end_scene_bgm()


# ---------------------------------------------------------------- 입력
func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		_advance()
		accept_event()


func _input(ev: InputEvent) -> void:
	if not visible or not (ev is InputEventKey) or not ev.pressed or ev.echo:
		return
	if in_choice:
		var k: int = ev.keycode - KEY_1
		if k >= 0 and k < choice_buttons.size():
			if not choice_buttons[k].disabled:
				choice_buttons[k].emit_signal("pressed")
			get_viewport().set_input_as_handled()
		return
	if ev.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
		_advance()
		get_viewport().set_input_as_handled()
