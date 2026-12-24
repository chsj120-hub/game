class_name Dashboard
extends Control
## 하단 1/3 상시 제어 HUD (1920×360, CanvasLayer) — 완전판 1.1 4개 영역
##  ① 아바타·신분(수묵 초상, 직업 아이콘, 칭호, 소속 인장)  ② 상태창(HP/피로도/이동속도/행동력)
##  (v4 배치는 아래 ACTIONS · QUICK · MENU 참고)

signal command(cmd: String)

## v4(12-11, 시안 이동 A안): ① 상태(초상·게이지) ② 길에서 하는 일 6개 + 기록 ③ 자주 쓰는 것 + [≡ 메뉴]
## 지도 버튼은 Main 이 이 창 오른쪽 끝(x 1612~)에 겹쳐 둔다.
const ACTIONS := [["camp", "야영", "camp"], ["search", "탐색", "search"], ["gather", "채집", "gather"], ["hunt", "사냥", "hunt"], ["stop", "정지", "stop"], ["ff", "빨리", "fast"]]
const QUICK := [["bag", "배낭", "bag"], ["quest", "퀘스트", "quest"], ["party", "동료", "party"]]
const MENU := [["here", "거점"], ["event", "이벤트"], ["ledger", "무역장부"], ["equip", "장착"], ["recipes", "제작법"], ["codex", "도감"], ["knowledge", "지식"], ["help", "도움말"], ["settings", "설정"], ["quit", "종료"]]

var status_box: RichTextLabel
var title_label: RichTextLabel
var log_box: RichTextLabel
var portrait: Control
var bars: Dictionary = {}
var buttons: Array = []
var menu_pop: Panel
var menu_btn: Button


func _ready() -> void:
	var bg := ColorRect.new()  # 짙은 나무 바탕 + 위쪽 금색 선
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.color = Color(0.29, 0.18, 0.09)
	add_child(bg)
	var line := ColorRect.new()
	line.size = Vector2(1920, 6)
	line.color = Color(0.85, 0.65, 0.23)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(line)
	_build_status()
	_build_actions()
	_build_quick()
	_build_menu_pop()
	GameState.stats_changed.connect(_queue_refresh)
	GameState.log_message.connect(_on_log)
	refresh()


func _framed(rect: Rect2, frame: String, corner: int) -> Panel:
	var p := Panel.new()
	p.position = rect.position
	p.size = rect.size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st: StyleBox = Assets.frame_style(frame, corner, 0, 0)
	if st == null:
		st = Assets.panel_style("hud", Color(0.97, 0.93, 0.83), Color(0.55, 0.36, 0.18))
	p.add_theme_stylebox_override("panel", st)
	add_child(p)
	return p


## ① 초상 · 칭호 | 상태 게이지 4 · 상태 글
func _build_status() -> void:
	var p := _framed(Rect2(14, 14, 562, 334), "lattice_panel", 34)
	portrait = Control.new()
	portrait.position = Vector2(30, 32)
	portrait.size = Vector2(138, 232)
	portrait.mouse_filter = Control.MOUSE_FILTER_STOP
	portrait.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	portrait.tooltip_text = "주인공 초상을 누르면 장착·능력치 창이 열립니다"
	portrait.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			command.emit("equip"))
	portrait.draw.connect(_draw_portrait)
	p.add_child(portrait)
	title_label = RichTextLabel.new()
	title_label.bbcode_enabled = true
	title_label.position = Vector2(70, 208)  # 왼쪽은 등급 인장 자리
	title_label.size = Vector2(114, 100)
	title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font(title_label, 18)
	p.add_child(title_label)
	var y := 30.0
	for k in [["hp", "체력", Color(0.84, 0.24, 0.17), "heart"], ["satiety", "포만", Color(0.85, 0.6, 0.1), "rice"], ["fatigue", "피로", Color(0.18, 0.5, 0.82), "drop"], ["weight", "짐", Color(0.3, 0.55, 0.22), "bundle"]]:
		var ic := TextureRect.new()
		ic.texture = Assets.tex("res://assets/ui/stat/%s.png" % k[3])
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.position = Vector2(186, y - 3)
		ic.size = Vector2(32, 32)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_child(ic)
		var l := Label.new()
		l.position = Vector2(224, y - 2)
		l.add_theme_font_size_override("font_size", 21)
		l.add_theme_color_override("font_color", Color(0.17, 0.11, 0.05))
		l.text = k[1]
		p.add_child(l)
		var pb := ProgressBar.new()
		pb.position = Vector2(274, y + 1)
		pb.size = Vector2(258, 24)
		pb.show_percentage = false
		var looks: Array = Assets.bar_styles(k[2])
		pb.add_theme_stylebox_override("background", looks[0])
		pb.add_theme_stylebox_override("fill", looks[1])
		p.add_child(pb)
		var v := Label.new()
		v.position = Vector2(274, y)
		v.size = Vector2(258, 26)
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_theme_color_override("font_color", Color.WHITE)
		v.add_theme_color_override("font_outline_color", Color(0.15, 0.08, 0.03))
		if Assets.font_title:
			v.add_theme_font_override("font", Assets.font_title)
		v.add_theme_constant_override("outline_size", 6)
		v.add_theme_font_size_override("font_size", 20)
		v.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		p.add_child(v)
		bars[k[0]] = [pb, v]
		y += 36
	status_box = RichTextLabel.new()
	status_box.bbcode_enabled = true
	status_box.position = Vector2(188, 176)
	status_box.size = Vector2(348, 136)
	_font(status_box, 19)
	p.add_child(status_box)


## ② 길에서 하는 일(큰 버튼 6) + 기록창
func _build_actions() -> void:
	for i in ACTIONS.size():
		var c: Array = ACTIONS[i]
		_place(_icon_btn(c, 27, true), Rect2(590 + i * 134, 16, 128, 168))
	var p := _framed(Rect2(590, 192, 798, 156), "scroll_box", 52)
	log_box = RichTextLabel.new()
	log_box.position = Vector2(60, 34)
	log_box.size = Vector2(678, 90)
	log_box.scroll_following = true
	_font(log_box, 21)
	p.add_child(log_box)


## ③ 배낭 · 퀘스트 · 동료 + 나머지는 [≡ 메뉴]
func _build_quick() -> void:
	for i in QUICK.size():
		_place(_icon_btn(QUICK[i], 22, false), Rect2(1404, 16 + i * 84, 194, 78))
	menu_btn = _plain_btn("메뉴", 24)
	Assets.make_tile(menu_btn, "menu", 46, false)
	menu_btn.pressed.connect(func(): menu_pop.visible = not menu_pop.visible)
	buttons.append(menu_btn)
	_place(menu_btn, Rect2(1404, 268, 194, 78))


## [≡ 메뉴]: 가운데 칸(행동·기록) 위에 3×3 — 거점 화면 아래에서도 보이도록 창 안에서 연다
func _build_menu_pop() -> void:
	menu_pop = _framed(Rect2(582, 8, 814, 346), "lattice_panel", 34)
	menu_pop.mouse_filter = Control.MOUSE_FILTER_STOP
	for i in MENU.size():
		var b := _plain_btn(MENU[i][1], 26)
		b.theme_type_variation = "TileButton"
		var cmd := String(MENU[i][0])
		b.pressed.connect(func():
			menu_pop.hide()
			command.emit(cmd))
		buttons.append(b)
		b.position = Vector2(32 + (i % 4) * 193, 28 + (i / 4) * 99)
		b.size = Vector2(185, 92)
		menu_pop.add_child(b)
	menu_pop.hide()


func _place(b: Button, rect: Rect2) -> void:
	b.position = rect.position
	b.size = rect.size
	add_child(b)


func _plain_btn(text: String, fs: int) -> Button:
	var b := Button.new()
	b.text = text
	b.clip_text = true
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", fs)
	return b


## [cmd, 이름, 아이콘]
func _icon_btn(c: Array, fs: int, stacked: bool) -> Button:
	var b := _plain_btn(String(c[1]), fs)
	Assets.make_tile(b, String(c[2]), 96 if stacked else 50, stacked)
	var cmd := String(c[0])
	b.pressed.connect(func(): command.emit(cmd))
	buttons.append(b)
	cmd_btns[cmd] = b
	return b


## 기록창: 설정의 보관 줄 수를 넘으면 오래된 줄부터 지운다
func _on_log(t: String) -> void:
	log_box.append_text("· " + t + "\n")
	var cap := int(Settings.get_value("log_lines"))
	while log_box.get_paragraph_count() > cap + 1:
		log_box.remove_paragraph(0)
	log_box.scroll_to_line.call_deferred(maxi(0, log_box.get_line_count() - 1))  # 늘 가장 새 줄이 보이게


func _font(r: RichTextLabel, s: int) -> void:
	if Assets.font_ui:
		r.add_theme_font_override("normal_font", Assets.font_ui)
	if Assets.font_title:
		r.add_theme_font_override("bold_font", Assets.font_title)
	r.add_theme_color_override("default_color", Color(0.15, 0.08, 0.03))
	r.add_theme_font_size_override("normal_font_size", s)
	r.add_theme_font_size_override("bold_font_size", s + 2)


## 거점 안에서는 탐색만 켜 둔다(야영·채집·사냥·빨리는 성 밖, 정지는 이동 중에만)
const CITY_OFF := ["camp", "gather", "hunt", "ff"]
var cmd_btns := {}
var _on := true
var _in_city := true   ## 첫 set_context 호출이 반드시 한 번 적용되도록 일부러 어긋난 초깃값
var _moving := true


func set_enabled(on: bool) -> void:
	_on = on
	_apply_enabled()
	if not on and menu_pop:
		menu_pop.hide()


func set_context(in_city: bool, moving: bool) -> void:
	if in_city == _in_city and moving == _moving:
		return
	_in_city = in_city
	_moving = moving
	_apply_enabled()


func _apply_enabled() -> void:
	for b in buttons:
		b.disabled = not _on
	for cmd in cmd_btns.keys():
		var b: Button = cmd_btns[cmd]
		if cmd in CITY_OFF and _in_city:
			b.disabled = true
			b.tooltip_text = "거점 안에서는 쓸 수 없습니다 — 성 밖에서 하세요" if cmd != "camp" else "거점 안에서는 주막에서 쉽니다"
		elif cmd == "stop" and not _moving:
			b.disabled = true
			b.tooltip_text = "이동 중에만 쓸 수 있습니다"
		else:
			b.tooltip_text = ""


func _bar(k: String, v: float, mx: float, text: String) -> void:
	var pb: ProgressBar = bars[k][0]
	pb.max_value = maxf(mx, 1.0)
	pb.value = v
	bars[k][1].text = text


var _refresh_queued := false


## stats_changed 가 한 프레임에 수십 번 와도(구매·섭취·행동 카운터 등) 프레임 끝에 한 번만 다시 그림
func _queue_refresh() -> void:
	if _refresh_queued:
		return
	_refresh_queued = true
	call_deferred("_do_refresh")


func _do_refresh() -> void:
	_refresh_queued = false
	refresh()


## 숫자 대신 호칭으로 — 정확한 수치는 [도감·퀘스트 장부 → 도별 현황] 같은 상세 창에서 본다
func _fame_word(prog: Vector2i) -> String:
	if prog.y <= 0 or prog.x >= prog.y:
		return "이름 높음"
	var r := float(prog.x) / float(prog.y)
	if r < 0.15:
		return "아직 무명"
	if r < 0.4:
		return "이름이 나기 시작"
	if r < 0.7:
		return "꽤 알려짐"
	return "널리 알려짐"


func _province_word(pv: Dictionary) -> String:
	var rep := int(GameState.province_rep.get(String(pv.get("id", "")), 0))
	var lv := 0
	for i in range(1, 6):
		if rep >= Balance.standing_required(pv, i):
			lv = i
	return ["낯선 나그네", "안면 익힌 손님", "믿을 만한 손님", "이름난 손님", "고을의 은인", "도의 명사"][clampi(lv, 0, 5)]


func _pace_word(speed: float, ap_bonus: int) -> String:
	var w := "느긋함" if speed < 45.0 else ("보통" if speed < 75.0 else "빠름")
	return w + ("·기민함" if ap_bonus > 0 else "")


var _weight_stage := -1  ## 0 가벼움·보통 / 1 무거움(70%~) / 2 과적(100%~) — 단계가 오를 때 한 번만 알린다


## 짐 줄: 70% 를 넘으면 걸음이 느려지고 100% 를 넘으면 크게 느려진다 → 글자를 붉게 하고 느려지는 정도를 보여 준다
func _refresh_weight(gs) -> void:
	var w: float = gs.carry_weight()
	var cap: float = gs.carry_capacity()
	var ratio: float = w / maxf(1.0, cap)
	var stage := 2 if ratio > 1.0 else (1 if ratio > 0.7 else 0)
	var mult: float = Balance.weight_mult(ratio)
	var txt := "%.1f / %.0f" % [w, cap]
	var lbl: Label = bars["weight"][1]
	if stage == 0:
		lbl.add_theme_color_override("font_color", Color.WHITE)
	elif stage == 1:
		txt += " 무거움 ×%.2f" % mult
		lbl.add_theme_color_override("font_color", Color(1.0, 0.82, 0.35))
	else:
		txt += " 과적! ×%.2f" % mult
		lbl.add_theme_color_override("font_color", Color(1.0, 0.3, 0.25))
	_bar("weight", w, cap, txt)
	if _weight_stage >= 0 and stage > _weight_stage:
		if stage == 2:
			gs.note("짐이 한도를 넘었습니다 — 걸음이 크게 느려집니다(×%.2f). 거점 보관함에 맡기거나 팔아서 줄이세요." % mult)
		else:
			gs.note("짐이 한도의 70%%를 넘어 걸음이 느려지기 시작합니다(×%.2f)." % mult)
	_weight_stage = stage


func refresh() -> void:
	var gs := GameState
	var hs := gs.hero_combat_stats()
	_bar("hp", gs.hp, gs.hp_max(), "%d / %d" % [int(gs.hp), int(gs.hp_max())])
	var fs := gs.fatigue_stage()
	_bar("fatigue", gs.fatigue, 100, "%d / 100 %s" % [int(gs.fatigue), ("(" + String(fs["name"]) + ")") if not fs.is_empty() else ""])
	_bar("satiety", gs.satiety, 100, "%d / 100" % int(gs.satiety))
	_refresh_weight(gs)
	var ap := Balance.start_ap(float(hs["move_speed"]), int(hs["ap_penalty"]))
	var base_ap := int(DataDB.overview.get("battle", {}).get("ap", {}).get("start", 3))
	var prog := gs.next_rank_progress()
	var pv := Balance.province_of_region(gs.current_region)
	var ill := PackedStringArray()
	for sid in gs.field_statuses.keys():
		ill.append(String(DataDB.field_buffs.get(sid, DataDB.status_field.get(sid, {})).get("name", sid)))
	var lines := PackedStringArray()
	lines.append("엽전 [b]%d냥[/b]" % gs.money)
	lines.append("이동 [b]%s[/b] · 걸음 [b]%s[/b]" % [DataDB.display_name(String(gs.equipped.get("mount", ""))) if gs.mounted() else "도보", _pace_word(SurvivalSystem.speed_now("road"), ap - base_ap)])
	lines.append("명성 [b]%s[/b]%s · %s [b]%s[/b]" % [_fame_word(prog), " [color=#a01010]▲승급 가능[/color]" if gs.promotion_available() else "", pv.get("name", ""), _province_word(pv)])
	if CallingSystem.got() >= 1.0:
		lines.append(CallingSystem.progress_text())
	if _weight_stage >= 1:
		lines.append("[color=#a01010]%s 걸음 ×%.2f[/color]" % ["짐이 한도를 넘어 크게 느려짐!" if _weight_stage == 2 else "짐이 무거워 느려짐", Balance.weight_mult(gs.weight_ratio())])
	if ill.size() > 0:
		lines.append("[color=#a01010]상태: %s[/color]" % ", ".join(ill))
	if not gs.food_buff.is_empty():
		lines.append("도핑: 전투 %d회" % int(gs.food_buff.get("battles", 0)))
	status_box.text = "\n".join(lines)
	var c := DataDB.class_row(gs.class_id)
	var who := (gs.hero_name + " · ") if gs.hero_name != "" else ""
	title_label.text = "[b]%s[/b]\n%s%s" % [Balance.rank_title(gs.rank, gs.class_id), who, c.get("name", "")]  # 품계 숫자는 초상 위 인장
	portrait.queue_redraw()


func _draw_portrait() -> void:
	var p := portrait
	var gs := GameState
	p.draw_rect(Rect2(Vector2(0, 0), Vector2(p.size.x, p.size.y - 62)), Color(0.45, 0.3, 0.16))
	p.draw_rect(Rect2(Vector2(4, 4), Vector2(p.size.x - 8, p.size.y - 70)), Assets.PORTRAIT_BG)
	var tex := Assets.hero_face()
	if tex:
		var box := Rect2(Vector2(4, 4), Vector2(p.size.x - 8, p.size.y - 70))
		var ts := tex.get_size()
		var sc2 := maxf(box.size.x / ts.x, box.size.y / ts.y)  # 칸을 꽉 채우고 위쪽(얼굴) 기준으로 자름
		var src := Rect2(Vector2((ts.x - box.size.x / sc2) / 2.0, 0), box.size / sc2)
		p.draw_texture_rect_region(tex, box, src)
	else:
		var cx := p.size.x / 2.0
		p.draw_colored_polygon(PackedVector2Array([Vector2(cx - 70, 250), Vector2(cx - 50, 150), Vector2(cx + 50, 150), Vector2(cx + 70, 250)]), Color(0.93, 0.92, 0.88))
		p.draw_circle(Vector2(cx, 112), 36, Color(0.93, 0.78, 0.62))
		p.draw_rect(Rect2(cx - 72, 68, 144, 8), Color(0.1, 0.1, 0.1))
		p.draw_rect(Rect2(cx - 26, 36, 52, 34), Color(0.1, 0.1, 0.1))
	var seal := Assets.tex("res://assets/ui/seals/rank_%d.png" % gs.rank)  # 등급 인장은 초상 아래, 칭호 옆
	if seal:
		p.draw_texture_rect(seal, Rect2(Vector2(0, 178), Vector2(36, 36)), false)
	else:
		p.draw_rect(Rect2(Vector2(2, 180), Vector2(32, 32)), Color(0.72, 0.1, 0.08))
		p.draw_string((Assets.font_ui if Assets.font_ui else ThemeDB.fallback_font), Vector2(10, 204), str(gs.rank), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Color(1, 0.9, 0.8))
