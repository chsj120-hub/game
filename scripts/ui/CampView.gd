class_name CampView
extends Control
## 야영 화면 (A안): 위 720 = 도트 야영 그림, 아래 360 = 저녁밥 · 밤에 할 일을 한 번에 고른다.
## 실제 처리는 CampModalBuilder.exec_camp 그대로.

const SCENE := Rect2(0, 0, 1920, 720)
const HERO_AT := Rect2(522, 364, 256, 256)  ## 모닥불 왼쪽에 앉는 자리 (도트 2배)
const FIRE := Vector2(868, 540)
## [id(= ui/act 아이콘 이름), 이름, 설명]
const ACTIVITIES := [
	["rest", "푹 쉬기", "친밀도 +3"],
	["perform", "풍류 공연", "예 +28 · 하루 1번"],
	["meditate", "명상", "선 +25 · 피로 −8"],
	["tinker", "행장 손질", "공 +16·내구 15%"],
	["guard", "싸움 채비", "내일 공·방 +8%"],
]
const INK := Color(0.17, 0.11, 0.05)
const GOLD := Color(1.0, 0.91, 0.72)

var main
var food := "__auto"
var activity := "rest"
var place_label: Label
var food_row: HBoxContainer
var act_buttons := {}
var gift_btn: Button
var cook_btn: Button
var go_btn: Button
var forecast := {}  ## key → [예상 막대, 현재 막대, 글]
var note_label: Label
var chat: Panel          ## 동료 말풍선 (동행이 있을 때만)
var chat_face: TextureRect
var chat_name: Label
var chat_text: Label
var t := 0.0


func _init(owner_main) -> void:
	main = owner_main
	size = Vector2(1920, 1080)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	visible = false


func _ready() -> void:
	_build_top()
	_build_chat()
	_build_forecast()
	_build_choices()
	_build_right()
	GameState.stats_changed.connect(func(): if visible: refresh())


func open() -> void:
	food = "__auto"
	activity = "rest"
	refresh()
	_pick_chat()
	show()
	AudioManager.play_situation_bgm("camp")
	AudioManager.play_sfx("camp_fire")


func close() -> void:
	var was_open := visible
	hide()
	if was_open:
		AudioManager.play_city_bgm() if GameState.inside_node else AudioManager.play_field_bgm()


func sleep_now() -> void:
	var f := food
	var a := activity
	close()  # 야영 중에 뜨는 대화·알림이 가려지지 않게 먼저 닫는다
	CampModalBuilder.exec_camp(f, a)


func pick_food(id: String) -> void:
	food = id
	AudioManager.play_sfx("ui_click")
	refresh()


func pick_activity(id: String) -> void:
	activity = id
	AudioManager.play_sfx("ui_click")
	refresh()


# ---------------------------------------------------------------- 만들기
func _label(parent: Control, text: String, rect: Rect2, fs: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.position = rect.position
	l.size = rect.size
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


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


func _button(text: String, rect: Rect2, fs: int, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.position = rect.position
	b.size = rect.size
	b.clip_text = true
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", fs)
	b.pressed.connect(cb)
	add_child(b)
	return b


func _card_icon(b: Button, icon_name: String, px: int, stacked: bool) -> void:
	b.icon = Assets.act_icon(icon_name)
	b.expand_icon = true
	b.add_theme_constant_override("icon_max_width", px)
	b.add_theme_constant_override("h_separation", 12)
	if stacked:
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP


## 고르는 카드: 눌린 것은 주황 테두리
func _card(b: Button) -> void:
	b.toggle_mode = true
	b.focus_mode = Control.FOCUS_NONE
	var looks := {
		"normal": [Color(1.0, 0.98, 0.93), Color(0.85, 0.65, 0.4), 3],
		"hover": [Color(1.0, 0.96, 0.84), Color(0.85, 0.55, 0.25), 3],
		"pressed": [Color(1.0, 0.95, 0.79), Color(0.91, 0.45, 0.11), 6],
		"hover_pressed": [Color(1.0, 0.95, 0.79), Color(0.91, 0.45, 0.11), 6],
		"disabled": [Color(0.72, 0.68, 0.6), Color(0.5, 0.43, 0.34), 3],
	}
	for k in looks:
		var sb := StyleBoxFlat.new()
		sb.bg_color = looks[k][0]
		sb.border_color = looks[k][1]
		sb.set_border_width_all(looks[k][2])
		sb.set_corner_radius_all(14)
		sb.set_content_margin_all(8)
		b.add_theme_stylebox_override(k, sb)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, INK)
	b.add_theme_color_override("font_disabled_color", Color(0.3, 0.25, 0.2))
	b.add_theme_constant_override("outline_size", 0)


func _build_top() -> void:
	var p := _framed(Rect2(20, 16, 380, 108), "lattice_panel", 34)
	var fire := TextureRect.new()
	fire.texture = Assets.act_icon("camp")
	fire.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fire.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	fire.position = Vector2(30, 14)
	fire.size = Vector2(48, 48)
	fire.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(fire)
	_label(p, "야영", Rect2(86, 20, 270, 40), 30, INK)
	place_label = _label(p, "", Rect2(36, 62, 320, 28), 19, Color(0.35, 0.24, 0.11))
	_button("✕ 그만두기", Rect2(420, 32, 190, 76), 23, close).theme_type_variation = "TileButton"  # 오른쪽 위는 길잡이 창 자리


func _build_chat() -> void:
	chat = _framed(Rect2(300, 180, 700, 150), "lattice_panel", 34)
	chat_face = TextureRect.new()
	chat_face.position = Vector2(34, 24)
	chat_face.size = Vector2(102, 102)
	chat_face.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	chat_face.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	chat_face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chat.add_child(chat_face)
	chat_name = _label(chat, "", Rect2(154, 24, 510, 30), 22, Color(0.6, 0.21, 0.07))
	chat_text = _label(chat, "", Rect2(154, 56, 514, 72), 21, INK)
	chat_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	chat_text.clip_text = true


## 동행 한 명이 건네는 한마디. 보여 주기만 하므로 게임 난수·친밀도는 건드리지 않는다
## (실제 야영 대화는 하룻밤을 보낼 때 RoadEventSystem 이 처리)
func _pick_chat() -> void:
	var gs := GameState
	var pool: Array = RoadEventSystem.doc().get("camp_banter_any", [])
	chat.visible = not gs.party.is_empty() and not pool.is_empty()
	if not chat.visible:
		return
	var cid := String(gs.party[randi() % gs.party.size()])
	var row := DataDB.get_row(cid)
	var fam := String(row.get("family", row.get("yu_bul_seon_type", "")))
	var role := "scholar" if fam == "yu" else ("spiritual" if fam in ["bul", "seon"] else ("merchant" if row.get("knowledge_add", {}).has("sang") else "any"))
	var fit := pool.filter(func(r): return String(r.get("role", "any")) in ["any", role])
	if fit.is_empty():
		fit = pool
	var region := String(DataDB.region_row(gs.current_region).get("name", "이 고을"))
	var place := DataDB.display_name(gs.current_node) if gs.current_node != "" else region
	var hero := gs.hero_name if gs.hero_name != "" else DataDB.display_name(gs.class_id)
	chat_name.text = DataDB.display_name(cid)
	chat_text.text = String(fit[randi() % fit.size()].get("text", "")).replace("{region}", region).replace("{place}", place).replace("{name}", hero)
	var tex := Assets.portrait(cid)
	chat_face.texture = null
	if tex:  # 전신 그림에서 얼굴 쪽만
		var face := AtlasTexture.new()
		face.atlas = tex
		var w := tex.get_width() * 0.62
		face.region = Rect2((tex.get_width() - w) / 2.0, 0, w, w)
		chat_face.texture = face


func _build_forecast() -> void:
	var p := _framed(Rect2(14, 734, 536, 334), "lattice_panel", 34)
	_label(p, "자고 일어나면", Rect2(42, 32, 440, 34), 25, Color(0.6, 0.39, 0.13))
	var y := 86.0
	for k in [["hp", "체력", Color(0.84, 0.24, 0.17), "heart"], ["satiety", "포만", Color(0.85, 0.6, 0.1), "rice"], ["fatigue", "피로", Color(0.18, 0.5, 0.82), "drop"]]:
		var ic := TextureRect.new()
		ic.texture = Assets.tex("res://assets/ui/stat/%s.png" % k[3])
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.position = Vector2(38, y - 6)
		ic.size = Vector2(40, 40)
		ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_child(ic)
		_label(p, k[1], Rect2(86, y - 1, 56, 30), 22, INK)
		var back := _bar(p, Rect2(146, y + 3, 190, 24), Color(k[2], 0.42), true)
		var front := _bar(p, Rect2(146, y + 3, 190, 24), k[2], false)
		var v := _label(p, "", Rect2(348, y - 1, 170, 30), 21, INK)
		forecast[k[0]] = [back, front, v]
		y += 54
	note_label = _label(p, "", Rect2(42, 256, 460, 56), 19, Color(0.35, 0.24, 0.11))
	note_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART


func _bar(parent: Control, rect: Rect2, color: Color, with_bg: bool) -> ProgressBar:
	var pb := ProgressBar.new()
	pb.position = rect.position
	pb.size = rect.size
	pb.show_percentage = false
	pb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var looks: Array = Assets.bar_styles(color)
	pb.add_theme_stylebox_override("fill", looks[1])
	pb.add_theme_stylebox_override("background", looks[0] if with_bg else StyleBoxEmpty.new())
	parent.add_child(pb)
	return pb


func _build_choices() -> void:
	_label(self, "① 저녁밥", Rect2(568, 732, 300, 34), 24, GOLD)
	var sc := ScrollContainer.new()  # 먹을거리가 많으면 옆으로 넘긴다
	sc.position = Vector2(564, 768)
	sc.size = Vector2(834, 104)
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(sc)
	food_row = HBoxContainer.new()
	food_row.add_theme_constant_override("separation", 12)
	sc.add_child(food_row)
	_label(self, "② 밤에 할 일", Rect2(568, 880, 300, 34), 24, GOLD)
	for i in ACTIVITIES.size():
		var id: String = ACTIVITIES[i][0]
		var b := _button("", Rect2(564 + i * 169, 916, 161, 148), 18, pick_activity.bind(id))
		_card(b)
		_card_icon(b, id, 66, true)
		act_buttons[id] = b


## 오른쪽 두 버튼은 가운데 두 줄(저녁밥 · 밤에 할 일)과 위아래를 맞춘다
func _build_right() -> void:
	cook_btn = _button("요리·제작", Rect2(1414, 768, 240, 104), 25, func(): CraftModalBuilder.open_craft(main, "camp"))
	Assets.make_tile(cook_btn, "cook", 60, false)
	gift_btn = _button("선물하기", Rect2(1666, 768, 240, 104), 25, func(): CampModalBuilder.open_gift_menu(main, true))
	Assets.make_tile(gift_btn, "gift", 60, false)
	go_btn = _button("하룻밤 보내기 ▶", Rect2(1414, 916, 492, 148), 36, sleep_now)
	_card_icon(go_btn, "sleep", 80, false)
	for k in ["normal", "hover", "pressed"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.77, 0.27, 0.1) if k == "normal" else Color(0.86, 0.35, 0.13)
		sb.border_color = Color(1.0, 0.83, 0.42)
		sb.set_border_width_all(6)
		sb.set_corner_radius_all(22)
		go_btn.add_theme_stylebox_override(k, sb)
	for c in ["font_color", "font_hover_color", "font_pressed_color"]:
		go_btn.add_theme_color_override(c, Color.WHITE)


# ---------------------------------------------------------------- 갱신
func foods() -> Array:
	var out := []
	for id in GameState.inventory.keys():
		var r := DataDB.get_row(String(id))
		var sat := float(r.get("satiety", r.get("effect", {}).get("satiety", 0)))
		if sat > 0 and String(r.get("kind", "")) != "staple" and int(GameState.inventory[id]) > 0:
			out.append(String(id))
	return out


func refresh() -> void:
	var gs := GameState
	var list := foods()
	if food != "__auto" and food != "none" and not list.has(food):
		food = "__auto"
	place_label.text = "%s · %d일차 %02d:00" % [DataDB.display_name(gs.current_region), gs.day(), gs.hour()]

	for c in food_row.get_children():
		food_row.remove_child(c)
		c.queue_free()
	_food_card("__auto", "알아서 먹기\n%s" % ("상하기 쉬운 것부터" if not list.is_empty() else "먹을 것이 없음"), Assets.act_icon("meal"))
	_food_card("none", "거르기\n식량 아끼기", Assets.act_icon("nomeal"))
	for id in list:
		var r := DataDB.get_row(id)
		var sat := float(r.get("satiety", r.get("effect", {}).get("satiety", 0)))
		_food_card(id, "%s\n×%d · 포만 +%.0f" % [gs.item_display_name(id), int(gs.inventory[id]), sat], Assets.any_icon(id))

	var done := int(gs.daily_limits.get("camp_act", -1)) == gs.day()
	if done:
		activity = "rest"
	for a in ACTIVITIES:
		var b: Button = act_buttons[a[0]]
		var used: bool = done and a[0] != "rest"
		b.disabled = used
		b.text = "%s\n%s" % [a[1], "오늘은 마침" if used else a[2]]
		b.set_pressed_no_signal(activity == a[0])
	gift_btn.visible = not gs.party.is_empty() or not gs.companions.is_empty()
	cook_btn.size.x = 240.0 if gift_btn.visible else 492.0  # 선물 버튼이 없으면 한 줄을 다 쓴다
	_refresh_forecast(list)


func _food_card(id: String, text: String, icon: Texture2D) -> void:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(266, 88)
	b.clip_text = true
	b.add_theme_font_size_override("font_size", 20)
	_card(b)
	if icon:
		b.icon = icon
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", 44)
	b.set_pressed_no_signal(food == id)
	b.pressed.connect(pick_food.bind(id))
	food_row.add_child(b)


## 포만·체력은 고른 음식에서, 피로는 야영 규칙의 범위에서 어림한다
func _refresh_forecast(list: Array) -> void:
	var gs := GameState
	var rule: Dictionary = DataDB.overview.get("survival", {}).get("camp", {})
	var id := ""
	if food == "__auto":
		id = _auto_pick(list)
	elif food != "none":
		id = food
	var sat := gs.satiety
	var hp := gs.hp
	if id != "":
		var r := DataDB.get_row(id)
		var q := 1.0 + float(gs.item_quality.get(id, 0.0))
		var fresh := maxf(0.5, float(gs.freshness.get(id, 100.0)) / 100.0)
		var mult := 1.35 if gs.has_life_passive("pas_nong") else 1.0
		sat = minf(100.0, sat + float(r.get("satiety", r.get("effect", {}).get("satiety", 0))) * fresh * q * mult)
		hp = minf(gs.hp_max(), hp + gs.hp_max() * float(r.get("effect", {}).get("heal_pct", 0.0)) * q)
	_set_bar("hp", gs.hp, hp, gs.hp_max(), "%.0f" % gs.hp if is_equal_approx(hp, gs.hp) else "%.0f → %.0f" % [gs.hp, hp])
	_set_bar("satiety", gs.satiety, sat, 100.0, "%.0f" % gs.satiety if is_equal_approx(sat, gs.satiety) else "%.0f → %.0f" % [gs.satiety, sat])

	var range_: Array = rule.get("fatigue_recover", [30, 50])
	var bonus := gs.life_effect("gong", "camp_fatigue") + gs.life_effect("ye", "camp_fatigue") + float(gs.buff_totals().get("camp_recover", 0.0))
	if gs.has_item("item_tent"):
		bonus += 10.0
	if activity == "meditate":
		bonus += 8.0
	var best := maxf(0.0, gs.fatigue - float(range_[1]) - bonus)
	var worst := maxf(0.0, gs.fatigue - float(range_[0]) - bonus)
	var words := "%.0f" % worst if is_equal_approx(best, worst) else "%.0f~%.0f" % [best, worst]
	_set_bar("fatigue", gs.fatigue, worst, 100.0, "%.0f → %s" % [gs.fatigue, words])

	var lines := ["%d시간이 지납니다." % int(rule.get("hours", 8))]
	if not gs.party.is_empty():
		lines.append("동행 친밀도 +%d" % (5 if activity == "perform" else 3))
	if food != "none" and id == "":
		lines.append("먹을 것이 없어 굶고 잡니다.")
	note_label.text = " · ".join(lines)


## SurvivalSystem.auto_eat 이 고르는 것과 같은 음식
func _auto_pick(list: Array) -> String:
	var best := ""
	var score := 1.0e9
	for id in list:
		var r := DataDB.get_row(id)
		var sat := float(r.get("satiety", r.get("effect", {}).get("satiety", 0)))
		var s := float(r.get("price", 10)) / sat - float(100 - float(GameState.freshness.get(id, 100))) * 0.01
		if s < score:
			score = s
			best = id
	return best


func _set_bar(key: String, now: float, after: float, top: float, text: String) -> void:
	var f: Array = forecast[key]
	for pb in [f[0], f[1]]:
		pb.max_value = top
	f[0].value = maxf(now, after)  # 옅은 부분 = 바뀌는 만큼
	f[1].value = minf(now, after)
	f[2].text = text


# ---------------------------------------------------------------- 그림
func _process(delta: float) -> void:
	if visible:
		t += delta
		queue_redraw()


func _draw() -> void:
	var bg := Assets.tex("res://assets/camp/bg.png")
	if bg:
		draw_texture_rect(bg, SCENE, false)
	else:
		draw_rect(SCENE, Color(0.07, 0.1, 0.2))
	# 모닥불 빛이 일렁인다
	var flick := 0.85 + 0.1 * sin(t * 9.0) + 0.05 * sin(t * 23.0)
	for i in 4:
		draw_circle(FIRE, (210.0 - i * 45.0) * flick, Color(1.0, 0.6, 0.2, 0.025))
	for i in 7:  # 불티
		var k := fmod(t * 0.45 + i * 0.143, 1.0)
		var at := FIRE + Vector2(sin(t * 2.0 + i * 2.1) * 22.0 * k + (i - 3) * 6.0, -60.0 - k * 170.0)
		draw_rect(Rect2((at / 4.0).floor() * 4.0, Vector2(4, 4)), Color(1.0, 0.75, 0.3, 1.0 - k))
	var hero := Assets.sprite_sheet("hero_" + GameState.class_id, "sit")
	if hero:
		draw_set_transform(Vector2(HERO_AT.position.x * 2.0 + HERO_AT.size.x, 0), 0.0, Vector2(-1, 1))  # 불 쪽(오른쪽)을 보게 뒤집기
		draw_texture_rect(hero, HERO_AT, false)
		draw_set_transform(Vector2.ZERO)
	draw_rect(Rect2(0, 720, 1920, 360), Color(0.29, 0.18, 0.09))
	draw_rect(Rect2(0, 720, 1920, 6), Color(0.85, 0.65, 0.23))
