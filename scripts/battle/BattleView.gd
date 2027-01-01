class_name BattleView
extends Control
## 전투 화면(1920×1080): 위 908 = 전장 + 행동 순서, 아래 172 = 걷기 화면과 같은 띠(내 상태 · 명령 카드 · 동행).
## 길에서 만난 싸움은 걷던 풍경(backdrop = FieldView)을 그대로 두고 그 위에 그린다.

signal battle_finished(result: String, summary: Dictionary)

const TIMELINE_TURNS := 7
const SCENE := Vector2(1920, 1080 - Dashboard.H)
const PIC_GROUND := 600.0 * (1080 - Dashboard.H) / 720.0   ## 배경 그림(높이 720)의 흙길 600 을 전장 높이에 맞춘 값
const CARDS := Rect2(Dashboard.CARD_X, SCENE.y - 12, 706, 184)   ## 명령 카드 여섯(걷기 화면의 행동 카드와 같은 자리)
const REST := Rect2(Dashboard.CARD_X, SCENE.y + 12, 706, 150)    ## 정비·결과·물음의 글 단추
const PICK := Rect2(700, SCENE.y - 142, 738, 306)                ## 고르는 창(기술·협공·물품·특수 행동): 카드 자리에서 위로 펼친다
const LIST := Rect2(PICK.position.x + 16, PICK.position.y + 58, 706, 238)
const STRIP_Y := SCENE.y - 60
const INFO := Rect2(360, STRIP_Y, 1200, 44)        ## 띠 위 가운데 안내 한 줄
const INFO_PICK := Rect2(PICK.position.x + 20, PICK.position.y + 1, 568, 58)  ## 고르는 창이 열리면 그 머리글이 된다
const LIST_BTN := Vector2(341, 64)
const SIDE_X := 1438.0                             ## 카드 오른쪽: 작은 단추 셋, 그 옆에 전투 기록
const LOG := Rect2(1604, SCENE.y + 10, 302, 154)
const MENU := [["settings", "설정", "act:tinker"], ["codex", "도감", "ui:codex"], ["help", "도움말", "act:unknown"], ["quit", "게임 끄기", "act:flee"]]

signal menu_command(cmd: String)  ## 전투 중 [메뉴]에서 고른 것(Main 이 연다)

var engine: CTBEngine
var instance: Dictionary = {}
var quest_id: String = ""
var current: Combatant = null
var selected_target: Combatant = null
## 자동 전투. auto_on 은 플레이어가 켜 둔 것(다음 싸움에도 이어짐, 게임을 끄면 풀림), auto_mode 는 지금 이 싸움에서 돌고 있는지.
## 우두머리를 만나거나 체력이 바닥나면 auto_mode 만 멈춘다. 그때 다시 누르면 그 까닭으로는 더 멈추지 않는다
static var auto_on := false
const SPEEDS := [1, 2, 4, 0]  ## 0 = 바로(기다림·연출 없이)
const AUTO_LOW := 0.25   ## 이 아래로 떨어지면 차례를 돌려준다
var auto_mode := false
var auto_btn: Button
var speed_btn: Button
var back_btn: Button
var _back_cb := Callable()
var _auto_ok: Dictionary = {}  ## 이 싸움에서 플레이어가 "그래도 자동"이라 한 까닭
var _auto_note := ""
var _bar_ver := 0         ## 명령칸이 바뀔 때마다 오른다(기다리는 사이 플레이어가 눌렀는지 본다)
var _own_scale := 0.0     ## 배속을 걸기 전 Engine.time_scale. 0 이면 걸지 않은 상태
var font: Font
var bar: HFlowContainer
var info_label: Label
var log_label: RichTextLabel  ## 펼치는 기록
var log_panel: Panel
var log_mini: Button          ## 띠 오른쪽의 가장 새 기록 몇 줄. 누르면 펼친다
var _log_tail: Array = []
var side: Control             ## 띠 오른쪽 묶음(작은 단추와 기록)
var end_btn: Button
var flee_btn: Button
var menu_btn: Button
var menu_pop: Panel
var quit_btn: Button
var pick_panel: Panel
var hold := Callable()        ## 창이 떠 있으면 true 를 돌려주는 함수(Main 이 준다). 그동안 싸움을 멈춘다
var backdrop: FieldView = null    ## 걷던 풍경 위에서 싸우는 중이면 그 화면
var under: Control = null         ## 배경 그림으로 싸울 때, 겹쳐 바뀌는 동안만 밑에 남겨 두는 길 풍경
var enter_k := 1.0               ## 등장 연출 0→1 (BattleFx.enter_offset)
var _rise_due := false
var _rise_tw: Tween
var intermission_left := 0
var used_gimmicks: Dictionary = {}  ## 이 싸움에서 이미 쓴 특수 행동 "uid:방법"
var sub_menu := ""  ## 열어 둔 고르는 창: hero | comp | item | special. 다른 적을 눌러도 그 창에 머문다
var _busy := false
var bar_scroll: ScrollContainer
var last_boss_cutin: String = ""
var last_skill_cutin: String = ""
var _comp_cutin: Control
var _cutin_skip := false
var _fx_state: Dictionary = {}  ## uid -> {ox, oy, sx, sy, flash, shake, tilt, pose, pose_t}
var _vfx_list: Array = []       ## [{kind, elem, from_pos, to_pos, t, dur, col}]
var _comp_act: Dictionary = {}  ## {cid, t, dur, is_spirit} 동료 협공 SD 등장 연출
var _popups: Array = []         ## [{pos, vy, text, col, t, dur, scale}]
var _hitstop := 0.0
var _cam_shake := 0.0


func _ready() -> void:
	font = (Assets.font_ui if Assets.font_ui else ThemeDB.fallback_font)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_side()
	pick_panel = Panel.new()
	pick_panel.position = PICK.position
	pick_panel.size = PICK.size
	pick_panel.add_theme_stylebox_override("panel", UiKit.plate(0.97))
	pick_panel.hide()
	info_label = Label.new()
	info_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	info_label.clip_text = true
	info_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	info_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_label.add_theme_color_override("font_color", Color(1, 0.93, 0.75))
	info_label.add_theme_font_size_override("font_size", 22)
	var info_strip := Control.new()  # 글 뒤에 까는 쪽빛 줄
	info_strip.position = INFO.position
	info_strip.size = INFO.size
	info_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info_strip.draw.connect(func():
		if info_label.text != "" and not pick_panel.visible:
			_center_strip(info_strip))
	info_label.draw.connect(info_strip.queue_redraw)
	add_child(info_strip)
	add_child(pick_panel)
	add_child(info_label)
	# 명령 버튼은 스크롤 상자 안에 — 기술·물품 목록이 길어도 넘치지 않게
	bar_scroll = ScrollContainer.new()
	bar_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(bar_scroll)
	bar = HFlowContainer.new()
	bar_scroll.add_child(bar)
	bar.resized.connect(_fit_pick, CONNECT_DEFERRED)  # 자리를 잡는 도중에 다시 불리면 판과 글이 어긋난다
	_list_mode()
	back_btn = _corner_btn(Rect2(PICK.end.x - 140, PICK.position.y + 8, 126, 44), func(): _back_cb.call())
	back_btn.text = "◀ 뒤로"
	auto_btn = UiKit.label("자동 전투", Assets.act_icon("auto"))
	auto_btn.position = Vector2(14, 14)
	auto_btn.custom_minimum_size = Vector2(190, 54)
	auto_btn.add_theme_font_size_override("font_size", 21)
	auto_btn.pressed.connect(_toggle_auto)
	auto_btn.tooltip_text = "한 번 켜면 다음 싸움에도 이어집니다. 우두머리를 만나거나 체력이 바닥나면 멈춥니다"
	add_child(auto_btn)
	speed_btn = _corner_btn(Rect2(212, 14, 108, 54), _next_speed)
	speed_btn.tooltip_text = "자동 전투의 빠르기"
	visibility_changed.connect(_apply_speed)
	Settings.changed.connect(func(k):  # 전투 중 설정 창에서 빠르기를 바꿨을 때
		if k == "battle_speed":
			_sync_auto())
	_sync_auto()


## 띠 오른쪽: 턴 종료 · 도주 · 메뉴(작은 단추), 그 옆에 최근 기록
func _build_side() -> void:
	side = Control.new()
	side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	side.size = Vector2(1920, 1080)
	add_child(side)
	end_btn = _side_btn(0, "턴 종료", "endturn", _cmd.bind("end_turn"))
	flee_btn = _side_btn(1, "도주", "flee", _cmd.bind("flee"))
	menu_btn = _side_btn(2, "메뉴", "menu", toggle_menu)
	menu_btn.tooltip_text = "소리·화면 설정, 도감, 도움말, 게임 끄기 (Esc)"
	log_mini = Button.new()
	log_mini.position = LOG.position
	log_mini.size = LOG.size
	log_mini.clip_contents = true
	log_mini.focus_mode = Control.FOCUS_NONE
	log_mini.tooltip_text = "누르면 전투 기록을 펼칩니다"
	var well := UiKit.box(Color(UiKit.SHADE, 0.55), Color(UiKit.LINE, 0.45), 1, 8, 0, 0)
	for st in ["normal", "hover", "pressed", "disabled"]:
		log_mini.add_theme_stylebox_override(st, well)
	log_mini.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	log_mini.draw.connect(_draw_log_mini)
	log_mini.pressed.connect(func():
		menu_pop.hide()
		log_panel.visible = not log_panel.visible)
	side.add_child(log_mini)
	_build_log()
	menu_pop = Panel.new()
	menu_pop.position = Vector2(1474, STRIP_Y - 210)
	menu_pop.size = Vector2(432, 204)
	menu_pop.z_index = 6
	menu_pop.add_theme_stylebox_override("panel", UiKit.plate(0.97))
	add_child(menu_pop)
	for i in MENU.size():
		var k: PackedStringArray = String(MENU[i][2]).split(":")
		var b := UiKit.label(MENU[i][1], Assets.ui_icon(k[1]) if k[0] == "ui" else Assets.act_icon(k[1]))
		b.add_theme_font_size_override("font_size", 22)
		b.position = Vector2(16 + (i % 2) * 204, 16 + (i / 2) * 74)
		b.size = Vector2(196, 66)
		b.pressed.connect(_menu_pick.bind(String(MENU[i][0])))
		menu_pop.add_child(b)
		if MENU[i][0] == "quit":
			quit_btn = b
	var note := Label.new()
	note.text = "끄면 마지막 저장 뒤의 여정은 사라집니다"
	note.position = Vector2(16, 162)
	note.size = Vector2(400, 30)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.add_theme_font_size_override("font_size", 18)
	note.add_theme_color_override("font_color", Color("b9c4c4"))
	menu_pop.add_child(note)
	menu_pop.hide()


func _side_btn(i: int, text: String, icon: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.icon = Assets.act_icon(icon)
	b.expand_icon = true
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_constant_override("icon_max_width", 30)
	UiKit.bold(b, 20)
	b.position = Vector2(SIDE_X, SCENE.y + 10 + i * 53)
	b.size = Vector2(156, 48)
	b.pressed.connect(cb)
	side.add_child(b)
	return b


func toggle_menu() -> void:
	log_panel.hide()
	quit_btn.text = "게임 끄기"
	menu_pop.visible = not menu_pop.visible


## 끄기는 두 번 눌러야 한다(이 싸움은 저장되지 않는다)
func _menu_pick(cmd: String) -> void:
	if cmd == "quit" and quit_btn.text == "게임 끄기":
		quit_btn.text = "정말 끄기"
		return
	menu_pop.hide()
	menu_command.emit(cmd)


## 최근 기록: 아래가 가장 새 줄. 자리에 들어가는 만큼만 보인다
func _draw_log_mini() -> void:
	var w := LOG.size.x - 24.0
	var y := LOG.size.y - 8.0
	for i in range(_log_tail.size() - 1, -1, -1):
		var h := font.get_multiline_string_size(_log_tail[i], HORIZONTAL_ALIGNMENT_LEFT, w, 18).y
		if y - h < 4.0:
			break
		y -= h
		log_mini.draw_multiline_string(font, Vector2(12, y + font.get_ascent(18)), _log_tail[i], HORIZONTAL_ALIGNMENT_LEFT, w, 18, -1,
			Color("fff1cc") if i == _log_tail.size() - 1 else Color("a9bcbd"))
		y -= 4.0


## 가운데가 짙고 양 끝이 옅은 쪽빛 줄
func _center_strip(c: Control) -> void:
	var want := font.get_string_size(info_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x + 260.0
	var w := minf(c.size.x, want)
	var x := (c.size.x - w) / 2.0
	var h := c.size.y
	var a := Color(0.04, 0.2, 0.27, 0.9)
	var z := Color(a, 0.0)
	c.draw_polygon(PackedVector2Array([Vector2(x, 0), Vector2(x + 110, 0), Vector2(x + w - 110, 0), Vector2(x + w, 0), Vector2(x + w, h), Vector2(x + w - 110, h), Vector2(x + 110, h), Vector2(x, h)]),
		PackedColorArray([z, a, a, z, z, a, a, z]))


## 펼치는 기록
func _build_log() -> void:
	log_panel = Panel.new()
	log_panel.position = Vector2(1144, STRIP_Y - 330)
	log_panel.size = Vector2(760, 322)
	log_panel.z_index = 5
	log_panel.add_theme_stylebox_override("panel", UiKit.plate(0.96))
	add_child(log_panel)
	log_label = RichTextLabel.new()
	log_label.position = Vector2(26, 20)
	log_label.size = log_panel.size - Vector2(52, 40)
	log_label.scroll_following = true
	log_label.add_theme_color_override("default_color", Color("f8f2e2"))
	if Assets.font_ui:
		log_label.add_theme_font_override("normal_font", Assets.font_ui)
	log_label.add_theme_constant_override("line_separation", 3)
	log_label.add_theme_font_size_override("normal_font_size", 21)
	log_panel.add_child(log_label)
	log_panel.hide()


## 전투 기록 한 줄: 펼치는 기록에 쌓고, 짧게 줄여(행동력 셈은 빼고) 띠에도 보인다
func log_text(text: String) -> void:
	log_label.append_text(text + "\n")
	if _ap_note == null:
		_ap_note = RegEx.create_from_string("\\s*\\(행동력[^)]*\\)")
	_log_tail.append(_ap_note.sub(text, " ", true).strip_edges())
	if _log_tail.size() > 8:
		_log_tail.pop_front()
	log_mini.queue_redraw()


static var _ap_note: RegEx


## 명령 카드 여섯: 걷기 화면의 행동 카드와 같은 자리에서 띠 위로 조금 솟는다
func _cards_mode() -> void:
	_place_bar(CARDS, 6, false)
	if _rise_due:  # 싸움의 첫 차례: 걷기 카드가 내려간 자리에 전투 카드가 올라온다
		_rise_due = false
		if DisplayServer.get_name() != "headless" and not quick():
			bar_scroll.position.y = CARDS.position.y + 200.0
			_rise_tw = create_tween()
			_rise_tw.tween_property(bar_scroll, "position:y", CARDS.position.y, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## 글 단추(정비·결과·물음): 카드 자리 가운데에 놓는다
func _list_mode() -> void:
	pick_panel.hide()
	info_label.position = INFO.position
	info_label.size = INFO.size
	info_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	info_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info_label.add_theme_font_size_override("font_size", 22)
	_place_bar(REST, 8, true)
	bar.alignment = FlowContainer.ALIGNMENT_CENTER


## 고르는 창: 카드 자리에서 위로 펼친 쪽빛 판. 한 줄에 둘, 넘치면 아래로 굴린다
func _pick_mode() -> void:
	pick_panel.show()
	info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	info_label.add_theme_font_size_override("font_size", 19)
	_place_bar(LIST, 8, true)
	bar.alignment = FlowContainer.ALIGNMENT_BEGIN
	_fit_pick()


## 고를 것이 적으면 판도 낮아진다(아래쪽은 늘 같은 자리)
func _fit_pick() -> void:
	if pick_panel == null or not pick_panel.visible:
		return
	var h := clampf(bar.size.y, 76.0, LIST.size.y)
	var drop := LIST.size.y - h
	var up := minf(8.0, drop)  # 두 줄 안내의 위 여백
	pick_panel.position.y = PICK.position.y + drop - up
	pick_panel.size = Vector2(PICK.size.x, PICK.size.y - drop + up)
	bar_scroll.position.y = LIST.position.y + drop
	bar_scroll.size.y = h + 2.0
	info_label.position = INFO_PICK.position + Vector2(0, drop)
	info_label.size = INFO_PICK.size
	back_btn.position.y = PICK.position.y + 8.0 + drop - up / 2.0


func _place_bar(r: Rect2, gap: int, scrolls: bool) -> void:
	if _rise_tw:
		_rise_tw.kill()
	bar_scroll.position = r.position
	bar_scroll.size = r.size
	bar_scroll.scroll_vertical = 0
	bar_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO if scrolls else ScrollContainer.SCROLL_MODE_DISABLED
	bar.custom_minimum_size = Vector2(r.size.x - (14 if scrolls else 0), 0)
	bar.add_theme_constant_override("h_separation", gap)
	bar.add_theme_constant_override("v_separation", 6)


func _exit_tree() -> void:
	auto_mode = false
	_apply_speed()


func _corner_btn(r: Rect2, cb: Callable) -> Button:
	var b := Button.new()
	b.position = r.position
	b.custom_minimum_size = r.size
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 20)
	b.pressed.connect(cb)
	b.hide()
	add_child(b)
	return b


## 고르는 창으로 바꾸고 머리글 오른쪽에 [뒤로]를 놓는다
func _show_back(cb: Callable) -> void:
	_back_cb = cb
	back_btn.show()
	_pick_mode()
	BattleCommands.side_state(self)


# ------------------------------------------------------------ 자동 전투 · 배속
func _toggle_auto() -> void:
	if not auto_mode:
		_cmd("auto")
		return
	auto_on = false
	auto_mode = false
	if not _busy:  # 정비 화면에서 껐다
		_bar_ver += 1
	_sync_auto()


func _next_speed() -> void:
	Settings.set_value("battle_speed", SPEEDS[(SPEEDS.find(_speed()) + 1) % SPEEDS.size()])
	_sync_auto()


func _speed() -> int:
	var v := int(Settings.get_value("battle_speed"))
	return v if v in SPEEDS else 2


## 기다림과 연출을 건너뛰는 [바로]
func quick() -> bool:
	return auto_mode and _speed() == 0


func _sync_auto() -> void:
	var live := engine != null and engine.state in [CTBEngine.State.RUNNING, CTBEngine.State.INTERMISSION]
	auto_btn.visible = live
	auto_btn.text = "직접 하기" if auto_mode else "자동 전투"
	(auto_btn.get_node("Icon") as TextureRect).texture = Assets.act_icon("stop" if auto_mode else "auto")
	speed_btn.visible = live and auto_mode
	speed_btn.text = "바로" if _speed() == 0 else "%d배" % _speed()
	_apply_speed()


## 자동 전투가 도는 동안만 화면을 빨리 돌린다
func _apply_speed() -> void:
	var on := auto_mode and is_visible_in_tree() and engine != null and engine.state in [CTBEngine.State.RUNNING, CTBEngine.State.INTERMISSION]
	if on:
		if _own_scale == 0.0:
			_own_scale = Engine.time_scale
		Engine.time_scale = _own_scale * (4.0 if _speed() == 0 else float(_speed()))
	elif _own_scale > 0.0:
		Engine.time_scale = _own_scale
		_own_scale = 0.0


## 차례를 플레이어에게 돌려줄 까닭들
func _auto_reasons() -> Array:
	var out := []
	if engine.living(engine.enemies).any(func(e): return e.is_boss()):
		out.append("boss")
	if not engine.allies.is_empty() and engine.allies[0].hp_ratio() < AUTO_LOW:
		out.append("low")
	return out


func _auto_check() -> void:
	if not auto_mode:
		return
	for why in _auto_reasons():
		if not _auto_ok.has(why):
			auto_mode = false
			_auto_note = "우두머리입니다! 자동 전투를 잠시 멈췄습니다" if why == "boss" else "체력이 바닥나 자동 전투를 멈췄습니다. 회복하세요"
			log_text(_auto_note)
			_sync_auto()
			return


func _pause(sec: float) -> void:
	if quick():
		await get_tree().process_frame
	else:
		await get_tree().create_timer(sec).timeout
	while is_inside_tree() and visible and held():  # 메뉴나 설정을 보는 동안은 싸움이 멈춘다
		await get_tree().process_frame


func held() -> bool:
	return menu_pop.visible or (hold.is_valid() and hold.call())


## 정비를 건너뛰고 다음 웨이브로. 많이 다쳤고 쓸 약이 있으면 플레이어에게 맡긴다
func _auto_next_wave() -> void:
	if engine.allies[0].hp_ratio() < 0.5 and intermission_left > 0 and not BattleCommands.battle_items(self, true).is_empty():
		info_label.text = "많이 다쳐서 잠시 멈췄습니다. 약을 쓰거나 [다음 웨이브]를 누르세요"
		return
	var ver := _bar_ver
	await _pause(0.6)
	if ver == _bar_ver and auto_mode and is_inside_tree() and visible and engine.state == CTBEngine.State.INTERMISSION:
		_cmd("next_wave")


## 전투 배경: 보스전은 전용 그림(결전 id → 보스 id 순)이 있으면 그것을, 없으면 지역 배경
## assets/battle/boss/<결전id 또는 보스 enemy id>.png (1920x720, 바닥은 지역 배경처럼 y≈600 흙길)
func _pick_background() -> Texture2D:
	var own := _boss_art(instance)
	return own if own else Assets.tex("res://assets/battle/bg_%s.png" % GameState.current_region.to_lower())


func _boss_art(inst: Dictionary) -> Texture2D:
	var keys: Array = [String(inst.get("id", ""))]
	for wv in inst.get("waves", []):
		for eid in wv:
			if int(DataDB.get_row(String(eid)).get("boss_tier", 0)) > 0:
				keys.append(String(eid))
	for k in keys:
		if k == "":
			continue
		var t := Assets.tex("res://assets/battle/boss/%s.png" % k)
		if t:
			return t
	return null


## 걷던 풍경 위에서 벌일 싸움인가(뱃길과 전용 그림이 있는 결전은 아니다)
func uses_road(inst: Dictionary) -> bool:
	return not inst.get("sea", false) and _boss_art(inst) == null


var _bg_tex: Texture2D


func start(instance_row: Dictionary, q_id: String = "") -> void:
	instance = instance_row
	_bg_tex = null if backdrop else _pick_background()  # 길에서는 걷던 풍경을 쓰므로 전투 배경을 읽지 않는다
	quest_id = q_id
	used_gimmicks = {}
	auto_mode = auto_on
	_auto_ok = {}
	_auto_note = ""
	selected_target = null
	current = null
	_clear_bar()
	info_label.text = ""
	log_label.clear()
	_log_tail.clear()
	log_mini.queue_redraw()
	log_panel.hide()
	menu_pop.hide()
	engine = null  # 지난 싸움의 모습이 남지 않게
	enter_k = 1.0
	_rise_due = true
	ground_y = FieldView.SCREEN_GROUND if backdrop else PIC_GROUND
	_sync_auto()
	var mg := String(instance.get("minigame", ""))
	if mg != "":
		_ask_minigame(mg)
	else:
		_begin({}, 1.0)


func _ask_minigame(kind: String) -> void:
	var cfg: Dictionary = DataDB.battle_minigames.get(kind, {})
	_clear_bar()
	info_label.text = "현장 미니게임: %s — 성공 시 적의 선제 방어막을 해체합니다." % cfg.get("name", kind)
	_add_btn("도전하기", _play_minigame.bind(kind, cfg))
	_add_btn("건너뛰기", _begin.bind({}, 1.0))


func _play_minigame(kind: String, cfg: Dictionary) -> void:
	_clear_bar()
	var mg := MinigameBase.create(kind, cfg, String(instance.get("minigame_variant", "")))
	if mg == null:  # [M7] 알 수 없는 미니게임 종류 → 효과 없이 전투 시작
		_begin({}, float(cfg.get("boss_scale", 1.0)))
		return
	add_child(mg)
	mg.finished.connect(_on_minigame_done.bind(cfg))


func _on_minigame_done(ok: bool, cfg: Dictionary) -> void:
	GameState.note("미니게임 %s" % ("성공!" if ok else "실패…"))
	_begin(cfg.get("effects", {}) if ok else {}, float(cfg.get("boss_scale", 1.0)))


func _begin(mg_effects: Dictionary, boss_scale: float) -> void:
	_clear_bar()  # 묻던 단추가 등장 연출 동안 남아 두 번 눌리지 않게
	info_label.text = ""
	engine = CTBEngine.new()
	engine.event.connect(log_text)
	engine.action_performed.connect(_on_action_performed)
	_fx_state.clear()
	_vfx_list.clear()
	_popups.clear()
	_hitstop = 0.0
	_cam_shake = 0.0
	engine.instance_id = String(instance.get("id", ""))
	engine.enemy_scale = float(instance.get("enemy_scale", 1.0))
	engine.at_sea = bool(instance.get("sea", false))
	JointSystem.discover()
	if not mg_effects.is_empty():
		engine.set_minigame(mg_effects, String(instance.get("minigame_applies_to", "final_wave")), boss_scale)
	_busy = false  # 끝나기 전에 닫힌 전투의 대기 상태를 물려받지 않게
	engine.setup(GameState.party_combat_stats(), instance.get("waves", []), GameState.inventory)
	var told := {}
	for e in engine.enemies:  # 마주친 적 소개 한 줄(설명이 있는 적만, 같은 종은 한 번)
		var row := DataDB.get_row(e.id)
		if row.has("desc") and not told.has(e.id):
			told[e.id] = true
			log_text("%s — %s" % [e.name, row["desc"]])
	_auto_check()
	_sync_auto()
	var mine := engine
	await _enter()
	if engine != mine:
		return
	await _maybe_boss_cutin()
	_advance()


## 등장: 주인공이 물러서고 적이 걸어 나온다. 화면 없는 시험과 자동 전투 [바로]에서는 건너뛴다
func _enter() -> void:
	if DisplayServer.get_name() == "headless" or quick() or not is_visible_in_tree():
		_drop_under()
		return
	_cutin_busy = true  # 자리를 잡는 동안 명령을 받지 않는다
	enter_k = 0.0
	queue_redraw()
	side.position.y = 200.0  # 걷기 단추가 내려간 자리로 전투 단추와 기록이 올라온다
	var tw := create_tween()
	tw.tween_property(self, "enter_k", 1.0, 0.8)
	tw.parallel().tween_property(side, "position:y", 0.0, 0.3).set_delay(0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	await tw.finished
	_drop_under()
	_cutin_busy = false


## 배경 그림이 다 겹쳐 나온 뒤에는 밑에 깔린 길 풍경을 쉬게 한다
func _drop_under() -> void:
	if under and visible:
		under.hide()
	under = null


# ------------------------------------------------------------ 턴 진행
func _advance() -> void:
	if _busy:
		return
	_busy = true
	_clear_bar()
	var battle_engine := engine
	while true:
		if engine.state == CTBEngine.State.INTERMISSION:
			_show_intermission()
			break
		if engine.is_over():
			_show_result()
			break
		current = engine.begin_next_turn()
		if current == null or engine.state != CTBEngine.State.RUNNING:
			continue
		_refresh_state()
		if auto_mode:
			info_label.text = "자동 전투 중 · 왼쪽 위 [직접 하기]를 누르면 다음 차례부터 직접 싸웁니다"
		if current.side == "enemy":
			await _pause(0.4)
			if engine != battle_engine:
				return  # 새 전투가 시작됨 — 예전 차례는 버린다
			if not is_inside_tree() or not visible:  # [M7] 기다리는 사이 전투 창이 닫힘
				_busy = false
				return
			engine.enemy_act(current)
			continue
		_auto_check()
		if auto_mode:
			await _pause(0.25)
			if engine != battle_engine:
				return
			if not is_inside_tree() or not visible:
				_busy = false
				return
			if auto_mode:  # 기다리는 사이 [직접 하기]를 눌렀으면 차례를 넘겨준다
				engine.auto_ally_turn(current)
				continue
		_show_commands()
		if _auto_note != "":
			info_label.text = _auto_note
			_auto_note = ""
		break
	_busy = false
	_refresh_state()
	if auto_mode and engine.state == CTBEngine.State.INTERMISSION:
		_auto_next_wave()


func _after_action() -> void:
	selected_target = null
	_advance()


## 주인공 턴 안에서의 한 수 뒤: 전투 상태가 바뀌었으면 진행, AP 가 다 떨어지면 자동 턴 종료, 아니면 계속 선택
func _continue_turn() -> void:
	if engine.state != CTBEngine.State.RUNNING or not current.is_alive():
		if engine.state == CTBEngine.State.INTERMISSION and current.is_alive() and current.side == "ally":
			engine._finish(current)  # 웨이브를 끝낸 차례도 한 차례로 친다(재사용 대기·강화 남은 턴이 자동 전투와 같게)
		_after_action()
		return
	var any := false
	for sid in current.skills:
		if engine.can_use(current, String(sid)):
			any = true
			break
	if current.ap <= 0 or not any:
		engine.end_ally_turn(current)
		_after_action()
		return
	_show_commands()
	_refresh_state()


func _show_commands() -> void:
	sub_menu = ""
	BattleCommands.show_commands(self)


func _open_hero_skills() -> void:
	BattleCommands.open_hero_skills(self)


func _open_comp_skills() -> void:
	BattleCommands.open_comp_skills(self)


func _open_special() -> void:
	BattleSpecial.open(self)


var _cutin_busy := false
var _idle_redraw_acc := 0.0


func _cmd(kind: String) -> void:
	if _cutin_busy:
		return
	match kind:
		"defend": engine.defend(current)
		"end_turn": engine.end_ally_turn(current)
		"flee": engine.try_flee(current)
		"auto":
			auto_on = true
			auto_mode = true
			for why in _auto_reasons():
				_auto_ok[why] = true
			_sync_auto()
			if _busy or get_children().any(func(c): return c is MinigameBase):
				return  # 도는 차례가 끝나면 이어받는다
			if engine.state == CTBEngine.State.INTERMISSION:
				_auto_next_wave()
				return
			if current and current.side == "ally" and engine.state == CTBEngine.State.RUNNING:
				engine.auto_ally_turn(current)
		"next_wave":
			_clear_bar()
			engine.remove_meta("im")
			intermission_left = 0
			engine.next_wave()
			_auto_check()
			await _maybe_boss_cutin()
		"retreat":
			engine.escape = "retreat"
			engine.state = CTBEngine.State.FLED
			_show_result()
			return
	_after_action()


func _do_skill(sid: String) -> void:
	var sk := engine.skill_row(sid)
	var fx: Dictionary = sk.get("effects", {})
	if float(fx.get("heal_pct", 0.0)) > 0.0 or float(fx.get("party_heal_pct", 0.0)) > 0.0:
		AudioManager.play_sfx("heal")
	elif int(sk.get("ap_cost", 1)) >= 2:
		AudioManager.play_sfx("crit")
	else:
		AudioManager.play_sfx("hit")
	engine.use_skill(current, sid, selected_target)
	selected_target = null
	_continue_turn()


func _maybe_boss_cutin() -> void:
	_cutin_busy = true  # 연출이 도는 동안 적을 눌러 명령 창이 뜨지 않게
	await BattleCutin._maybe_boss_cutin(self)
	_cutin_busy = false


## 동료는 평소 화면에 없고, 기술을 쓸 때만 크게 나타났다 사라진다
func _play_skill_cutin(cid: String, skill_name: String = "") -> void:
	BattleCutin._play_skill_cutin(self, cid, skill_name)


func _battle_items() -> Array:
	return BattleCommands.battle_items(self)


func _open_items(free: bool) -> void:
	BattleCommands.open_items(self, free)


func _use_item(id: String, free: bool) -> void:
	var row := DataDB.get_row(id)
	var tgt_kind := String(row.get("target", "ally"))
	var t: Combatant
	if tgt_kind in ["enemy", "all_enemies"]:
		var foes := engine.living(engine.enemies)
		t = selected_target if selected_target and selected_target.is_alive() and selected_target.side == "enemy" else (foes[0] if not foes.is_empty() else null)
	else:
		t = selected_target if selected_target and selected_target.side == "ally" else _most_wounded(false)  # 선단(불사)도 살아 있는 아군 대상
	var alive_allies := engine.living(engine.allies)
	if free and (alive_allies.is_empty() or engine.state != CTBEngine.State.INTERMISSION or not BattleCommands.rest_usable(row)):
		return
	var actor: Combatant = current if not free else alive_allies[0]
	engine.use_item(actor, id, t, free)
	if free:
		intermission_left -= 1
		_show_intermission()
	else:
		_continue_turn()


func _most_wounded(include_dead: bool) -> Combatant:
	var best: Combatant = null
	for a in engine.allies:
		if (a.is_alive() or include_dead) and (best == null or a.hp_ratio() < best.hp_ratio()):
			best = a
	return best


func _open_capture() -> void:
	BattleCommands.open_capture(self)


func _capture(id: String, t: Combatant) -> void:
	var r := DataDB.get_row(id)
	var why: String = engine.can_capture(current, r, t)  # [H5] 도구·AP 쓰기 전에 검사
	if why != "":
		log_text("포획 불가 — %s" % why)
		_show_commands()
		return
	GameState.remove_item(id)
	engine.items[id] = GameState.count(id)
	var ok: bool = engine.try_capture(current, r, t, CompanionSystem.capture_bonus(r) + engine.capture_bonus)
	if ok:  # 반환값으로만 판정(같은 종을 이미 잡았어도 실패면 동료 중복 획득 없음)
		CompanionSystem.on_captured(t.id, r)
	_continue_turn()


# ------------------------------------------------------------ 정비 · 결과
func _show_intermission() -> void:
	_clear_bar()
	if intermission_left <= 0 and engine.state == CTBEngine.State.INTERMISSION and not engine.has_meta("im"):
		intermission_left = int(DataDB.overview.get("battle", {}).get("wave_intermission_free_actions", 1)) * engine.living(engine.allies).size()
		engine.set_meta("im", true)
	info_label.text = "웨이브 %d/%d 돌파 — 간이 정비 (남은 무료 행동 %d)" % [engine.wave_index + 1, engine.waves.size(), intermission_left]
	if intermission_left > 0:
		_add_btn("한방약/음식 복용", _open_items.bind(true))
	_add_btn("다음 웨이브 ▶", _cmd.bind("next_wave"))
	var lose := SpecialSystem.flee_text(instance)
	_add_btn("물러나기%s" % (" (%s)" % lose if lose != "" else ""), _cmd.bind("retreat"))


func _show_result() -> void:
	_clear_bar()
	var summary := {"money": 0, "reputation": 0, "drops": [], "killed": [], "captured": engine.captured.duplicate(), "hero_turns": engine.hero_turns, "escape": engine.escape}
	var result := "fled"
	for row in engine.defeated:
		CodexSystem.record_enemy(String(row.get("id", "")), "kill")
	for cid in engine.captured:
		CodexSystem.record_enemy(String(cid), "capture")
	if engine.state == CTBEngine.State.VICTORY:
		result = "victory"
		var rematch := bool(instance.get("rematch", false))
		for row in engine.defeated:
			var boss_row := int(row.get("boss_tier", 0)) > 0
			summary["money"] += int(int(row.get("money_reward", 0)) * (0.5 if rematch else 1.0))
			if boss_row and not rematch:
				summary["rep_boss"] = int(summary.get("rep_boss", 0)) + int(row.get("rep_reward", 0))
			else:
				summary["reputation"] += int(int(row.get("rep_reward", 0)) * (0.3 if rematch and boss_row else 1.0))
			summary["killed"].append(String(row.get("id", "")))
			for d in row.get("drops", []):
				# 보스 전용 드롭: 퀘스트 첫 결전은 확정, 재전은 확률(원래 비율의 절반 이하)
				var rate := float(d["rate"])
				if boss_row:
					rate = minf(rate * 0.5, 0.5) if (rematch or GameState.flags.get("boss_cleared_" + String(instance.get("id", "")), false)) else 1.0
				if GameState.rng.randf() < rate:
					summary["drops"].append(d["id"])
			var extra := SideSystems.bonus_drop(DataDB.get_row(String(row.get("id", ""))))
			if extra != "":
				summary["drops"].append(extra)
		summary["money"] = int(summary["money"] * (1.0 + engine.money_bonus))  # 협동 기술 [장터 한판]
		for d2 in ([] if rematch else instance.get("rewards", {}).get("items", [])):
			if GameState.rng.randf() < float(d2["rate"]):
				summary["drops"].append(d2["id"])
		if GameState.rng.randf() < float(instance.get("loot_chance", 0.0)) and not engine.defeated.is_empty():  # 산길 싸움의 덤: 그 고장 재료 하나
			var spoil := SideSystems.mountain_spoil(engine.defeated)
			if spoil != "":
				summary["drops"].append(spoil)
				GameState.note("산길에서 귀한 재료를 챙겼습니다 — %s" % DataDB.display_name(spoil))
		if String(instance.get("id", "")) == "hunt":
			GameState.add_knowledge_xp("nong", int(DataDB.classes_doc.get("knowledge", {}).get("xp_sources", {}).get("hunt_nong", 12)) + 3)
	elif engine.state == CTBEngine.State.DEFEAT:
		result = "defeat"
	GameState.sync_after_battle(engine)
	if result != "fled":
		SpecialSystem.note_fights(engine.met.keys())
	info_label.text = {"victory": "승리! 명성 +%d · 엽전 +%d냥 · 전리품 %d · 포획 %d (주인공 %d턴)" % [int(summary["reputation"]) + int(summary.get("rep_boss", 0)), summary["money"], summary["drops"].size(), summary["captured"].size(), engine.hero_turns],
		"defeat": "패배… 가까운 주막으로 후송됩니다", "fled": "무사히 빠져나왔습니다."}[result]
	_add_btn("필드로 돌아가기", func(): battle_finished.emit(result, summary))
	_refresh_state()
	var auto_won := auto_mode and result == "victory"
	_sync_auto()
	if auto_won:  # 자동으로 이겼으면 결과를 잠깐 보여 주고 길을 잇는다
		var ver := _bar_ver
		var fought := engine
		await get_tree().create_timer(1.4).timeout
		while is_inside_tree() and visible and held():
			await get_tree().process_frame
		if is_inside_tree() and visible and engine == fought and ver == _bar_ver:
			battle_finished.emit(result, summary)


# ------------------------------------------------------------ 입력·그리기
func _gui_input(ev: InputEvent) -> void:
	if engine == null or not (ev is InputEventMouseButton) or not ev.pressed:
		return
	for c in engine.allies + engine.enemies:
		if c.is_alive() and _slot_rect(c).has_point(ev.position):
			selected_target = c
			if current and current.side == "ally" and engine.state == CTBEngine.State.RUNNING and not _busy and not _cutin_busy:
				match sub_menu if c.side == "enemy" else "":  # 고르던 창에 머물며 새 적 기준으로 다시 적는다
					"special": _open_special()
					"hero": _open_hero_skills()
					"comp": _open_comp_skills()
					"item": _open_items(false)
					_: _show_commands()
			_refresh_state()
			return


## 머리 위 정보판 자리(그림에서 실제로 보이는 윗부분 바로 위)
func _plate_rect(c: Combatant) -> Rect2:
	var foot := _fighter_center(c)
	var top := ground_y - _visible_height(c) - PLATE.y - 8.0
	return Rect2(Vector2(foot.x - PLATE.x / 2.0, clampf(top, 152.0, ground_y - PLATE.y)), PLATE)


func _visible_height(c: Combatant) -> float:
	var tex := _fighter_tex(c)
	if tex == null:
		return 160.0
	var key := tex.resource_path if tex.resource_path != "" else str(tex.get_instance_id())
	if not _used_top.has(key):
		if _used_top.size() > 96:
			_used_top.clear()
		var img := tex.get_image()
		if img == null:
			_used_top[key] = 0.0
		else:
			if img.is_compressed():
				img.decompress()
			_used_top[key] = float(img.get_used_rect().position.y) / maxf(1.0, img.get_height())
	var h := (PIXEL_H if tex.has_meta("pixel") else FIGHTER_H) * (1.25 if c.is_boss() else 1.0)
	return h * (1.0 - float(_used_top[key]))


## 눌러서 대상을 고르는 자리 = 정보판 + 몸
func _slot_rect(c: Combatant) -> Rect2:
	var p := _plate_rect(c)
	return Rect2(p.position, Vector2(p.size.x, ground_y - p.position.y + 12.0))


func _draw() -> void:
	# 흔들리는 동안 배경의 가장자리를 고정하고 중앙만 미세하게 당긴다.
	var kick := roundf(_cam_shake * sin(_cam_shake * 2.8))
	var bgt: Texture2D = null
	if not backdrop:
		bgt = _bg_tex if _bg_tex else Assets.tex("res://assets/battle/bg_%s.png" % GameState.current_region.to_lower())
	if backdrop:
		pass  # 걷던 풍경이 뒤에 그대로 있다
	elif instance.get("sea", false):
		SeaVoyage.paint_deck(self, SCENE, ground_y, GameState.is_night())
	elif bgt:  # 비율을 지켜 전장을 채운다(높이에 맞추고 양옆은 잘린다)
		var w := maxf(SCENE.x, SCENE.y * bgt.get_width() / bgt.get_height())
		draw_texture_rect(bgt, Rect2(Vector2((SCENE.x - w) / 2.0 + kick, 0), Vector2(w, SCENE.y)).grow(ceilf(_cam_shake)), false,
			Color(1, 1, 1, smoothstep(0.0, 0.6, enter_k) if under else 1.0))
	else:
		draw_rect(Rect2(Vector2.ZERO, SCENE), Color(0.1, 0.09, 0.12))
		draw_rect(Rect2(0, 430, SCENE.x, 120), Color(0.16, 0.13, 0.1))
	if engine == null:
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		_draw_bottom()
		return
	for c in engine.allies + engine.enemies:
		_draw_fighter(c)
	BattleDraw._draw_companion_action(self)
	_draw_vfx_and_popups()
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if enter_k >= 1.0:
		_draw_timeline()
		for c in engine.allies + engine.enemies:
			_draw_slot(c)
	_draw_bottom()
	_draw_party()


func _draw_bottom() -> void:
	BattleDraw._draw_bottom(self)


## 위쪽: 향후 7턴 행동 순서(둥근 말) + 웨이브. x 1030 부터는 튜토리얼 안내창 자리
func _draw_timeline() -> void:
	BattleDraw._draw_timeline(self)


## 아래 띠: 왼쪽 주인공 상태, 오른쪽 동행
func _draw_party() -> void:
	BattleDraw._draw_party(self)


var _order_style: StyleBox
var _used_top: Dictionary = {}  ## 그림 id -> 위쪽 빈 부분 비율
const PLATE := Vector2(236, 94)
var _timeline: Array = []
var _timeline_dirty := true


## 턴 상태가 바뀜 → 타임라인 다시 계산 + 다시 그리기
var _tag_cache: Dictionary = {}  ## 적 이름판 위 특수 행동 꼬리표(BattleSpecial.plate_tag)


func _refresh_state() -> void:
	_timeline_dirty = true
	_tag_cache.clear()
	queue_redraw()


func _process(delta: float) -> void:
	if not visible or engine == null:
		return
	if _hitstop > 0.0:
		_hitstop = maxf(0.0, _hitstop - delta)
		queue_redraw()
		return
	var active_anim := enter_k < 1.0 or _cam_shake > 0.2 or not _vfx_list.is_empty() or not _popups.is_empty() or not _comp_act.is_empty()
	_cam_shake = maxf(0.0, _cam_shake - delta * 32.0)
	for uid in _fx_state.keys():
		var st: Dictionary = _fx_state[uid]
		if absf(float(st["ox"])) > 0.25 or absf(float(st["oy"])) > 0.25 or absf(float(st["sx"]) - 1.0) > 0.004 or absf(float(st["sy"]) - 1.0) > 0.004 or float(st["flash"]) > 0.01 or float(st["shake"]) > 0.01 or float(st["pose_t"]) > 0.0:
			active_anim = true
		st["ox"] = lerpf(float(st["ox"]), 0.0, minf(1.0, delta * 11.0))
		st["oy"] = lerpf(float(st["oy"]), 0.0, minf(1.0, delta * 11.0))
		st["sx"] = lerpf(float(st["sx"]), 1.0, minf(1.0, delta * 12.0))
		st["sy"] = lerpf(float(st["sy"]), 1.0, minf(1.0, delta * 12.0))
		st["flash"] = maxf(0.0, float(st["flash"]) - delta * 5.0)
		st["shake"] = maxf(0.0, float(st["shake"]) - delta * 2.5)
		if float(st["pose_t"]) > 0.0:
			st["pose_t"] = float(st["pose_t"]) - delta
			if float(st["pose_t"]) <= 0.0:
				st["pose"] = "idle"
		if bool(st.get("dead", false)) and absf(float(st["tilt"]) - 0.42) > 0.005:
			active_anim = true
			st["tilt"] = lerpf(float(st["tilt"]), 0.42, minf(1.0, delta * 6.0))
	for i in range(_vfx_list.size() - 1, -1, -1):
		_vfx_list[i]["t"] = float(_vfx_list[i]["t"]) + delta
		if float(_vfx_list[i]["t"]) >= float(_vfx_list[i]["dur"]):
			_vfx_list.remove_at(i)
	if not _comp_act.is_empty():
		_comp_act["t"] = float(_comp_act["t"]) + delta
		if float(_comp_act["t"]) >= float(_comp_act.get("dur", 0.72)):
			_comp_act = {}
	for i in range(_popups.size() - 1, -1, -1):
		var pop: Dictionary = _popups[i]
		pop["t"] = float(pop["t"]) + delta
		if float(pop["t"]) >= float(pop["dur"]):
			_popups.remove_at(i)
	if active_anim:
		_idle_redraw_acc = 0.0
		queue_redraw()
	else:
		_idle_redraw_acc += delta
		if _idle_redraw_acc >= 0.066:  # 대기 중 호흡 애니메이션만 ~15FPS 로 경량 갱신
			_idle_redraw_acc = 0.0
			queue_redraw()


func _get_fx(uid: int) -> Dictionary:
	return BattleFx._get_fx(self, uid)


func _fighter_center(c: Combatant) -> Vector2:
	return BattleFx._fighter_center(self, c)


func _on_action_performed(info: Dictionary) -> void:
	BattleFx._on_action_performed(self, info)


func _draw_vfx_and_popups() -> void:
	BattleDraw._draw_vfx_and_popups(self)


var ground_y := PIC_GROUND  ## 캐릭터 발 위치(배경 그림의 흙길, 또는 걷던 길)
const FIGHTER_H := 230.0
const PIXEL_H := 256.0  ## 도트(128px) 캐릭터는 정확히 2배
var _pixel_cache: Dictionary = {}  ## 원본 경로 -> 2배 확대본(흐려지지 않게)


func _pixel_x2(src: Texture2D) -> Texture2D:
	return BattleDraw._pixel_x2(self, src)


var _strips := {}  ## "id/동작" → 프레임 목록 (characters/<id>/<동작>_strip.png)


func _strip_frames(id: String, pose: String) -> Array:
	return BattleDraw._strip_frames(self, id, pose)


## 전투 캐릭터 그림: 주인공 = 필드 걷기/공격 도트, 적 = 도트(동작 스트립이 있으면 프레임)/고화질 초상
func _fighter_tex(c: Combatant, pose: String = "idle", progress := 0.0) -> Texture2D:
	return BattleDraw._fighter_tex(self, c, pose, progress)


func _draw_fighter(c: Combatant) -> void:
	BattleDraw._draw_fighter(self, c)


static var _unit_shadow := PackedVector2Array()  ## [P1] 24점 단위 타원(한 번만 계산)
var _shadow_pts := PackedVector2Array()


func draw_ellipse_shadow(center: Vector2, rx: float) -> void:
	BattleDraw.draw_ellipse_shadow(self, center, rx)


## 캐릭터 머리 위: 크림 이름판 — 이름·속성 / 체력 막대(숫자) / 행동 차례 게이지 / 행동력 구슬·상태
func _draw_slot(c: Combatant) -> void:
	BattleDraw._draw_slot(self, c)


var _plate_box: StyleBoxFlat
var _name_box: StyleBoxFlat


func _clear_bar() -> void:
	_bar_ver += 1
	back_btn.hide()
	_list_mode()
	BattleCommands.side_state(self, true)
	queue_redraw()
	for ch in bar.get_children():
		ch.hide()  # 지워지기 전 한 장면 동안 새 단추 자리를 밀지 않게
		ch.queue_free()


func _add_btn(text: String, cb: Callable, min_size := LIST_BTN, font_size := 21) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.clip_text = true
	b.add_theme_font_size_override("font_size", font_size)
	b.pressed.connect(cb)
	bar.add_child(b)
	return b
