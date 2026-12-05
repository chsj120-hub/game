class_name Dashboard
extends Control
## 하단 1/3 상시 제어 HUD (1920×360, CanvasLayer) — 완전판 1.1 4개 영역
##  ① 아바타·신분(수묵 초상, 직업 아이콘, 칭호, 소속 인장)  ② 상태창(HP/피로도/이동속도/행동력)
##  ③ 생활 스킬 [야영][탐색][채집][사냥]                    ④ 서브 메뉴 독 [지도][배낭][장착][도감] + 시스템 줄

signal command(cmd: String)

## v2 3구역: ① 인물 정보 ② 생활·이동(맵 상호작용) ③ 시스템 메뉴 — 각 구역은 한지 창(나무 틀)으로 묶음
const LIFE := [["camp", "야영"], ["search", "탐색"], ["gather", "채집"], ["hunt", "사냥"]]
const MOVE := [["map", "지도"], ["here", "거점"], ["ledger", "무역장부"], ["event", "이벤트"], ["stop", "정지"], ["ff", "빨리"]]
const SYSM := [["bag", "배낭"], ["equip", "장착"], ["codex", "도감"], ["quest", "퀘스트"], ["craft", "제작"], ["party", "동료·막사"], ["knowledge", "지식"], ["help", "도움말"], ["settings", "설정"]]
const SEC_W := 628.0
const SEC_H := 348.0

var status_box: RichTextLabel
var title_label: RichTextLabel
var log_box: RichTextLabel
var portrait: Control
var bars: Dictionary = {}
var buttons: Array = []


func _ready() -> void:
	var bg := ColorRect.new()  # 구역 사이 짙은 나무 바탕
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.color = Color(0.33, 0.21, 0.12)
	add_child(bg)
	var s1 := _section(0, "인물")
	var s2 := _section(1, "생활 · 이동")
	var s3 := _section(2, "시스템")
	# ① 인물 정보: 초상 · 칭호 · 상태 막대 · 상태 글
	portrait = Control.new()
	portrait.position = Vector2(26, 26)
	portrait.size = Vector2(176, 296)
	portrait.draw.connect(_draw_portrait)
	s1.add_child(portrait)
	title_label = RichTextLabel.new()
	title_label.bbcode_enabled = true
	title_label.position = Vector2(30, 262)
	title_label.size = Vector2(172, 60)
	title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font(title_label, 14)
	s1.add_child(title_label)
	var y := 40.0
	for k in [["hp", "체력", Color(0.75, 0.15, 0.1)], ["fatigue", "피로", Color(0.55, 0.35, 0.1)], ["satiety", "포만", Color(0.35, 0.55, 0.2)], ["weight", "짐 무게", Color(0.35, 0.35, 0.5)]]:
		var l := Label.new()
		l.position = Vector2(216, y)
		l.add_theme_font_size_override("font_size", 16)
		l.text = k[1]
		s1.add_child(l)
		var pb := ProgressBar.new()
		pb.position = Vector2(288, y + 2)
		pb.size = Vector2(300, 22)
		pb.show_percentage = false
		var sb := StyleBoxFlat.new()
		sb.bg_color = k[2]
		sb.set_corner_radius_all(6)
		pb.add_theme_stylebox_override("fill", sb)
		var sbg := StyleBoxFlat.new()
		sbg.bg_color = Color(0.4, 0.32, 0.24, 0.35)
		sbg.set_corner_radius_all(6)
		pb.add_theme_stylebox_override("background", sbg)
		s1.add_child(pb)
		var v := Label.new()
		v.position = Vector2(288, y)
		v.size = Vector2(300, 24)
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		v.add_theme_color_override("font_color", Color.WHITE)
		v.add_theme_font_size_override("font_size", 14)
		s1.add_child(v)
		bars[k[0]] = [pb, v]
		y += 30
	status_box = RichTextLabel.new()
	status_box.bbcode_enabled = true
	status_box.position = Vector2(216, y + 4)
	status_box.size = Vector2(380, SEC_H - y - 30)
	status_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_font(status_box, 15)
	s1.add_child(status_box)
	# ② 생활·이동: 생활 스킬 4(크게) + 이동 5 + 기록창
	var life := HBoxContainer.new()
	life.position = Vector2(28, 40)
	life.add_theme_constant_override("separation", 8)
	s2.add_child(life)
	for c in LIFE:
		life.add_child(_btn(c[1], c[0], Vector2(136, 64), 22))
	var mv := HBoxContainer.new()
	mv.position = Vector2(28, 112)
	mv.add_theme_constant_override("separation", 6)
	s2.add_child(mv)
	for c in MOVE:
		mv.add_child(_btn(c[1], c[0], Vector2(90, 44), 15))
	log_box = RichTextLabel.new()
	log_box.position = Vector2(30, 166)
	log_box.size = Vector2(SEC_W - 60, SEC_H - 192)
	log_box.scroll_following = true
	_font(log_box, 14)
	s2.add_child(log_box)
	# ③ 시스템 메뉴: 3×3
	var grid := GridContainer.new()
	grid.columns = 3
	grid.position = Vector2(34, 44)
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 10)
	s3.add_child(grid)
	for c in SYSM:
		grid.add_child(_btn(c[1], c[0], Vector2(178, 78), 20))
	GameState.stats_changed.connect(_queue_refresh)
	GameState.log_message.connect(_on_log)
	refresh()


## 구역 하나: 한지 창(나무 틀) + 위쪽 가운데 작은 제목
func _section(i: int, title: String) -> Panel:
	var p := Panel.new()
	p.position = Vector2(6 + i * (SEC_W + 8), 6)
	p.size = Vector2(SEC_W, SEC_H)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", Assets.panel_style("hud", Color(0.97, 0.93, 0.83), Color(0.55, 0.36, 0.18)))
	add_child(p)
	var t := Label.new()
	t.text = title
	t.position = Vector2(0, 2)
	t.size = Vector2(SEC_W, 24)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_size_override("font_size", 15)
	t.add_theme_color_override("font_color", Color(1, 0.88, 0.55))  # 나무 틀 위 금빛 제목
	p.add_child(t)
	return p


## 기록창: 설정의 보관 줄 수를 넘으면 오래된 줄부터 지운다
func _on_log(t: String) -> void:
	log_box.append_text("· " + t + "\n")
	var cap := int(Settings.get_value("log_lines"))
	while log_box.get_paragraph_count() > cap + 1:
		log_box.remove_paragraph(0)


func _font(r: RichTextLabel, s: int) -> void:
	r.add_theme_color_override("default_color", Color(0.15, 0.08, 0.03))
	r.add_theme_font_size_override("normal_font_size", s)
	r.add_theme_font_size_override("bold_font_size", s + 2)


func _btn(text: String, cmd: String, sz: Vector2, fs: int) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = sz
	b.clip_text = true  # v2: 나무판 여백 때문에 칸을 넘지 않게
	b.add_theme_font_size_override("font_size", fs)
	b.pressed.connect(func(): command.emit(cmd))
	buttons.append(b)
	return b


func set_enabled(on: bool) -> void:
	for b in buttons:
		b.disabled = not on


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


func refresh() -> void:
	var gs := GameState
	var hs := gs.hero_combat_stats()
	_bar("hp", gs.hp, gs.hp_max(), "%d / %d" % [int(gs.hp), int(gs.hp_max())])
	var fs := gs.fatigue_stage()
	_bar("fatigue", gs.fatigue, 100, "%d / 100 %s" % [int(gs.fatigue), ("(" + String(fs["name"]) + ")") if not fs.is_empty() else ""])
	_bar("satiety", gs.satiety, 100, "%d / 100" % int(gs.satiety))
	_bar("weight", gs.carry_weight(), gs.carry_capacity(), "%.1f / %.0f" % [gs.carry_weight(), gs.carry_capacity()])
	var ap := Balance.start_ap(float(hs["move_speed"]), int(hs["ap_penalty"]))
	var base_ap := int(DataDB.overview.get("battle", {}).get("ap", {}).get("start", 3))
	var prog := gs.next_rank_progress()
	var ill := PackedStringArray()
	for sid in gs.field_statuses.keys():
		ill.append(String(DataDB.field_buffs.get(sid, DataDB.status_field.get(sid, {})).get("name", sid)))
	status_box.text = "이  속 : [b]%.1f px/s[/b] (%s)\n행동력 : [b]%d + %d AP[/b]\n엽전 %d냥 · 명성 %d / %d%s\n%s\n%s" % [
		SurvivalSystem.speed_now("road"), DataDB.display_name(String(gs.equipped.get("mount", ""))) if gs.mounted() else "도보",
		base_ap, maxi(0, ap - base_ap), gs.money, prog.x, prog.y, "  [color=#a01010]▲승급 심사 가능[/color]" if gs.promotion_available() else "",
		"상태: " + ", ".join(ill) if ill.size() > 0 else "", "도핑: 전투 %d회" % int(gs.food_buff.get("battles", 0)) if not gs.food_buff.is_empty() else ""]
	var c := DataDB.class_row(gs.class_id)
	var pv := Balance.province_of_region(gs.current_region)
	var who := (gs.hero_name + " · ") if gs.hero_name != "" else ""
	title_label.text = "[b]%s[/b] · Rank %d\n%s%s · %s 명성 %d" % [Balance.rank_title(gs.rank, gs.class_id), gs.rank, who, c.get("name", ""), pv.get("name", ""), int(gs.province_rep.get(pv.get("id", ""), 0))]
	portrait.queue_redraw()


func _draw_portrait() -> void:
	var p := portrait
	var gs := GameState
	p.draw_rect(Rect2(Vector2(0, 0), Vector2(p.size.x, p.size.y - 62)), Color(0.45, 0.3, 0.16))
	p.draw_rect(Rect2(Vector2(4, 4), Vector2(p.size.x - 8, p.size.y - 70)), Color(0.36, 0.66, 0.66))
	var sc: Dictionary = DataDB.get_row(gs.scenario_id) if gs.scenario_id != "" else {}
	var path := String(sc.get("portrait", "res://assets/portraits/hero_%s.png" % gs.class_id))
	# HUD 는 도트 반신(portraits/hud/), 없으면 대화용 일러스트
	var tex: Texture2D = Assets.tex(path.replace("/portraits/", "/portraits/hud/"))
	if tex == null:
		tex = Assets.tex(path)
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
	var ci := Assets.class_icon(gs.class_id)
	if ci:
		p.draw_texture_rect(ci, Rect2(Vector2(12, 12), Vector2(48, 48)), false)
	var seal := Assets.tex("res://assets/ui/seals/rank_%d.png" % gs.rank)
	if seal:
		p.draw_texture_rect(seal, Rect2(Vector2(p.size.x - 62, 12), Vector2(50, 50)), false)
	else:  # 소속 인장(붉은 낙관)
		p.draw_rect(Rect2(Vector2(p.size.x - 60, 14), Vector2(46, 46)), Color(0.72, 0.1, 0.08))
		p.draw_string((Assets.font_ui if Assets.font_ui else ThemeDB.fallback_font), Vector2(p.size.x - 52, 46), str(gs.rank), HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Color(1, 0.9, 0.8))
