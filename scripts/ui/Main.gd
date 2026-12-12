extends Control
## 메인 씬 — 완전판 11.3 CanvasLayer 분리:
##   상단 월드/전투 뷰어: SubViewportContainer(1920×720) > SubViewport > FieldView | BattleView
##   하단 대시보드 HUD : CanvasLayer(layer 1) > Dashboard(1920×360)
##   모달 오버레이     : CanvasLayer(layer 5) > MapModal · 메뉴/시설 모달 · 도착 분기 · 필드 미니게임
## 시설 모달은 상태 머신(CLOSED→FACILITY_LIST→FACILITY→ACTION)으로 동작한다.

enum FacState { CLOSED, FACILITY_LIST, FACILITY, ACTION }
enum GameMode { TITLE, FIELD, CITY, BATTLE, DIALOGUE, MINIGAME }
signal mode_changed(new_mode: int)

const TOP := Vector2(1920, 720)

var top_vp: SubViewport
var field: FieldView
var battle: BattleView
var hud: CanvasLayer
var dash: Dashboard
var overlay: CanvasLayer
var map_modal: MapModal
var menu: PanelContainer
var menu_title: Label
var menu_list: VBoxContainer
var mg_host: Control
var traveler: TravelController
var fac_state: int = FacState.CLOSED
var fac_current: String = ""
var game_mode: int = GameMode.TITLE
var in_battle := false
var tut_panel: PanelContainer
var tut_title: Label
var tut_body: Label
var tut_next: Button
var tut_close: Button
var dlg: DialogueView = null   ## 재생 중인 대화(없으면 null)
var title_active := false     ## [H8] 시작 화면이 떠 있는 동안 HUD·단축키 막음
var city: CityView             ## 거점 화면(세일링 에라식 — 왼쪽 시설 메뉴, 시설마다 배경·사람이 바뀜)
var toast_overlay: ToastOverlay
var discovery_modal: DiscoveryCardModal
var grid_modal: GridInventoryModal
var ledger_modal: TradeLedgerModal
var expedition_modal: ExpeditionModal
var codex_quest_modal: CodexQuestModal
var title_view: TitleView
var intro_view: IntroView
var camp_view: CampView
var map_button: Button        ## 하단 창 오른쪽 끝의 큰 [지도] 버튼
var top_box: SubViewportContainer


func _ready() -> void:
	var svc := SubViewportContainer.new()
	svc.position = Vector2.ZERO
	svc.size = TOP
	svc.stretch = true
	add_child(svc)
	top_box = svc
	top_vp = SubViewport.new()
	top_vp.size = Vector2i(TOP)
	top_vp.handle_input_locally = true
	svc.add_child(top_vp)
	field = FieldView.new()
	top_vp.add_child(field)
	field.size = TOP
	battle = BattleView.new()
	top_vp.add_child(battle)
	battle.size = TOP
	battle.hide()
	battle.visibility_changed.connect(_layout_for_battle)
	hud = CanvasLayer.new()
	hud.layer = 1
	add_child(hud)
	dash = Dashboard.new()
	dash.position = Vector2(0, TOP.y)
	dash.size = Vector2(1920, 360)
	hud.add_child(dash)
	overlay = CanvasLayer.new()
	overlay.layer = 5
	add_child(overlay)
	mg_host = Control.new()
	mg_host.position = Vector2.ZERO
	mg_host.size = TOP
	mg_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(mg_host)
	# 거점 화면이 나중에 추가되므로, 미니게임을 열 때마다 맨 위로(안 그러면 도시에서 가려짐)
	mg_host.child_entered_tree.connect(func(_c): mg_host.move_to_front.call_deferred())
	city = CityView.new()
	city.main = self
	overlay.add_child(city)  # 메뉴·지도·대화보다 아래
	_build_map_button()
	camp_view = CampView.new(self)
	overlay.add_child(camp_view)  # 지도 버튼·거점 위, 메뉴·대화 아래
	_build_menu()
	discovery_modal = DiscoveryCardModal.new()
	overlay.add_child(discovery_modal)
	discovery_modal.resolved.connect(_resolve_her)
	grid_modal = GridInventoryModal.new()
	overlay.add_child(grid_modal)
	ledger_modal = TradeLedgerModal.new()
	overlay.add_child(ledger_modal)
	expedition_modal = ExpeditionModal.new()
	overlay.add_child(expedition_modal)
	codex_quest_modal = CodexQuestModal.new()
	overlay.add_child(codex_quest_modal)
	codex_quest_modal.track_on_map.connect(func(nid): map_modal.focus_node(nid))
	codex_quest_modal.start_instance_requested.connect(_start_instance)
	codex_quest_modal.start_hidden_boss_requested.connect(_start_hidden_boss)
	title_view = TitleView.new()
	overlay.add_child(title_view)
	title_view.continue_pressed.connect(_continue_game)
	title_view.new_game_pressed.connect(_new_game_with_intro)
	title_view.intro_pressed.connect(_watch_intro)
	title_view.ngplus_pressed.connect(func(): _open_ngplus_setup())
	title_view.settings_pressed.connect(_open_settings.bind(true))
	title_view.help_pressed.connect(_open_help.bind(true))
	map_modal = MapModal.new()
	map_modal.size = Vector2(1920, 1080)
	overlay.add_child(map_modal)
	toast_overlay = ToastOverlay.new()
	overlay.add_child(toast_overlay)
	intro_view = IntroView.new()
	overlay.add_child(intro_view)
	traveler = TravelController.new()
	add_child(traveler)
	field.traveler = traveler
	field.covers = [city, map_modal]  # [P4] 거점 화면·지도가 덮으면 들판 리드로우 멈춤
	map_modal.traveler = traveler
	traveler.arrived.connect(_on_arrived)
	traveler.encounter.connect(_on_encounter)
	traveler.stopped.connect(_on_stopped)
	map_modal.travel_requested.connect(_start_travel)
	map_modal.fast_travel_requested.connect(_fast_travel)
	map_modal.free_travel_requested.connect(_start_free_travel)
	traveler.arrived_field.connect(func(_p): _pump_dialogue())
	dash.command.connect(_on_command)
	battle.battle_finished.connect(_on_battle_finished)
	GameState.rank_up.connect(func(_r): field.queue_redraw())
	GameState.log_message.connect(_on_toast_log)
	_build_tutorial_panel()
	GameState.stats_changed.connect(_queue_tutorial)
	GameState.dialogue_requested.connect(_pump_dialogue)
	Settings.changed.connect(func(_k): _refresh_tutorial())
	_title_screen()


## 전투 중에는 전투 화면이 아래 창 자리까지 전부 쓴다(명령창이 전투 화면 안에 있음)
func _layout_for_battle() -> void:
	var on := battle.visible
	top_box.size = Vector2(TOP.x, 1080.0 if on else TOP.y)
	if dash:
		dash.visible = not on


## 지도는 수시로 부르므로 도시·이동 화면 어디서나 같은 자리(하단 창 오른쪽 끝)에 크게 둔다
func _build_map_button() -> void:
	map_button = Button.new()
	map_button.text = "지도 (M)"
	map_button.position = Vector2(1614, 736)
	map_button.size = Vector2(292, 332)
	map_button.add_theme_font_size_override("font_size", 32)
	map_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	map_button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	var scroll_frame := Assets.frame_style("scroll_btn", 24, 18, 12)  # 눈에 띄어야 하는 곳은 남색 족자
	if scroll_frame:
		var lit := scroll_frame.duplicate() as StyleBoxTexture
		lit.modulate_color = Color(1.15, 1.08, 0.9)
		map_button.add_theme_stylebox_override("normal", scroll_frame)
		map_button.add_theme_stylebox_override("hover", lit)
		map_button.add_theme_stylebox_override("pressed", lit)
	var ic := Assets.fac_icon("fmap")
	if ic == null:
		ic = Assets.tex("res://assets/ui/icons/map.png")
	if ic:
		map_button.icon = ic
		map_button.expand_icon = true
		map_button.add_theme_constant_override("icon_max_width", 200)
	map_button.focus_mode = Control.FOCUS_NONE
	map_button.pressed.connect(func(): _on_command("map"))
	overlay.add_child(map_button)


# ================================================================ 범용 메뉴(시설·배낭·도감 등 모달)
func _build_menu() -> void:
	menu = PanelContainer.new()
	menu.position = Vector2(460, 40)
	menu.size = Vector2(1000, 660)
	menu.add_theme_stylebox_override("panel", Assets.panel_style("modal", Color(0.12, 0.09, 0.06, 0.97), Color(0.85, 0.68, 0.35)))
	var v := VBoxContainer.new()
	menu.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	menu_title = Label.new()
	menu_title.add_theme_font_size_override("font_size", 24)
	Assets.title(menu_title, 34)  # 메뉴 제목: 나눔손글씨 붓
	menu_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(menu_title)
	var back := Button.new()
	back.text = "← 뒤로"
	back.pressed.connect(_menu_back)
	head.add_child(back)
	var close := Button.new()
	close.text = "닫기 ✕"
	close.pressed.connect(_close_menu)
	head.add_child(close)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(960, 560)
	v.add_child(scroll)
	menu_list = VBoxContainer.new()
	menu_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(menu_list)
	overlay.add_child(menu)
	menu.hide()


const MENU_ICON := 44  ## 메뉴 아이콘 크기(px). 아이콘 원본은 128x128 투명 PNG


## entries: [{text, cb?, disabled?, hint?, icon?}]  icon = Texture2D(없거나 null 이면 글자만)
func open_menu(title: String, entries: Array) -> void:
	var was_open := menu.visible
	menu.position = Vector2(420, 30) if city != null and city.visible else Vector2(460, 40)
	menu_title.text = title
	for c in menu_list.get_children():
		c.queue_free()
	if entries.is_empty():
		entries = [{"text": "(항목 없음)"}]
	for e in entries:
		var icon: Texture2D = e.get("icon")
		if not e.has("cb"):
			var l := Label.new()
			l.text = String(e["text"])
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.add_theme_font_size_override("font_size", 22)
			l.add_theme_color_override("font_color", Color(0.45, 0.22, 0.05))
			if icon == null:
				l.custom_minimum_size = Vector2(940, 0)
				menu_list.add_child(l)
				continue
			var row := HBoxContainer.new()
			var tr := TextureRect.new()
			tr.texture = icon
			tr.custom_minimum_size = Vector2(MENU_ICON, MENU_ICON)
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			row.add_child(tr)
			l.custom_minimum_size = Vector2(940 - MENU_ICON - 8, 0)
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			row.add_child(l)
			menu_list.add_child(row)
			continue
		var b := Button.new()
		var hint := String(e.get("hint", ""))
		b.text = String(e["text"]) + ("" if hint == "" else "   — " + hint)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.theme_type_variation = "ListButton"  # v2: 목록 행은 한지 위 줄 모양
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # 긴 항목은 창을 넓히지 않고 줄바꿈
		b.disabled = e.get("disabled", false)
		b.custom_minimum_size = Vector2(940, MENU_ICON + 6 if icon else 40)
		if icon:
			b.icon = icon
			b.expand_icon = true
			b.add_theme_constant_override("icon_max_width", MENU_ICON)
		b.add_theme_font_size_override("font_size", 22)
		b.pressed.connect(_menu_pick.bind(e["cb"], e.get("keep", false)))
		menu_list.add_child(b)
	menu.show()
	menu.move_to_front()
	if not was_open and not title_active:
		AudioManager.play_sfx("ui_open")
	if dlg != null:
		dlg.move_to_front()  # 대화가 끝날 때까지 대화 화면이 위


func _menu_pick(cb: Callable, keep: bool) -> void:
	AudioManager.play_sfx("ui_click")
	if not keep:
		menu.hide()
	cb.call()


func _close_all_modals() -> void:
	menu.hide()
	if discovery_modal: discovery_modal.close()
	if grid_modal: grid_modal.close()
	if ledger_modal: ledger_modal.close()
	if expedition_modal: expedition_modal.close()
	if codex_quest_modal: codex_quest_modal.close()


func _close_menu() -> void:
	var any_open := menu.visible or (discovery_modal and discovery_modal.visible) or (grid_modal and grid_modal.visible) or (ledger_modal and ledger_modal.visible) or (expedition_modal and expedition_modal.visible) or (codex_quest_modal and codex_quest_modal.visible)
	_close_all_modals()
	if any_open and not title_active:
		AudioManager.play_sfx("ui_close")
	fac_state = FacState.CLOSED
	if city != null and city.visible:
		city.select("")  # 거점 전경으로


func _menu_back() -> void:
	match fac_state:
		FacState.ACTION:
			_open_facility(fac_current)
		FacState.FACILITY:
			if city.visible:
				_close_menu()
			else:
				_open_facilities()
		_:
			_close_menu()


# ================================================================ 시작 화면
func _title_screen() -> void:
	_close_all_modals()
	title_active = true
	AudioManager.play_bgm("title")
	title_view.open()


func _continue_game() -> void:
	GameState.load_game()
	_after_start()


## 시작 화면에서 고른 새 게임: 처음 한 번은 인트로 영상을 먼저 보여 준다
func _new_game_with_intro(cls: String, scenario := "") -> void:
	if intro_view.visible:
		return
	if not bool(Settings.get_value("intro_seen")) and intro_view.play():
		title_view.hide()  # 뒤에서 배경 영상이 같이 돌지 않게
		await intro_view.finished
		Settings.set_value("intro_seen", true)
	_new_game(cls, scenario)


func _watch_intro() -> void:
	if intro_view.visible or not intro_view.play():
		return
	title_view.hide()
	await intro_view.finished
	if title_active:
		title_view.open()


func _new_game(cls: String, scenario := "") -> void:
	GameState.new_game(cls, scenario)
	SideSystems.refresh_bounties()
	_after_start()


func _after_start() -> void:
	title_active = false
	if title_view:
		title_view.hide()
	var gs := GameState
	if gs.scenario_id != "":
		var sc := DataDB.get_row(gs.scenario_id)
		gs.note("【%s】 %s에서 %s의 이야기가 시작됩니다." % [sc.get("name", ""), DataDB.display_name(gs.current_node), gs.hero_name])
		var m := DataDB.get_row(String(sc.get("main", "")))
		if m.has("era_note"):
			gs.note("※ " + String(m["era_note"]))
	else:
		gs.note("한양 경조에서 여정을 시작합니다. [지도]로 목적지를 정하고, [거점 시설]에서 주막·관아·장터를 이용하세요.")
	gs.note("저장은 주막(온돌방)에서만 가능합니다. 이동 중 Space = 긴급 정지, M = 지도. 막히면 [≡ 메뉴 → 도움말].")
	EventSystem.check_triggers()
	field.queue_redraw()
	_refresh_tutorial()
	AudioManager.play_bgm("city") if gs.inside_node else AudioManager.play_field_bgm()


# ================================================================ 입력
func _unhandled_input(ev: InputEvent) -> void:
	if not (ev is InputEventKey) or not ev.pressed or ev.echo:
		return
	if ev.keycode == KEY_SPACE and traveler.moving:
		traveler.stop("user")
		get_viewport().set_input_as_handled()
	elif ev.keycode == KEY_ESCAPE:
		if map_modal.visible:
			map_modal.close()
			get_viewport().set_input_as_handled()
		elif not title_active and dlg == null and not in_battle:
			if camp_open() and not menu.visible:
				camp_view.close()
			else:
				_close_menu()
			get_viewport().set_input_as_handled()
	elif ev.keycode == KEY_M:
		if map_modal.visible:  # 열린 지도 닫기는 언제나 허용
			map_modal.close()
		elif _is_modal_blocked():
			return
		else:
			map_modal.open()
			GameState.bump("open_map")
		get_viewport().set_input_as_handled()


# ================================================================ 커맨드
## [H8] 시작 화면·전투·필드 미니게임·대화 중에는 하단 HUD와 전역 단축키를 막는다
func _mg_active() -> bool:
	for c in mg_host.get_children():
		if not c.is_queued_for_deletion():
			return true
	return false


func _is_modal_blocked() -> bool:
	return title_active or in_battle or _mg_active() or dlg != null or camp_open()


func camp_open() -> bool:
	return camp_view != null and camp_view.visible


var _hud_locked := false


func _sync_mode() -> void:
	var nm := GameMode.FIELD
	if title_active:
		nm = GameMode.TITLE
	elif in_battle:
		nm = GameMode.BATTLE
	elif _mg_active():
		nm = GameMode.MINIGAME
	elif dlg != null:
		nm = GameMode.DIALOGUE
	elif city != null and city.visible:
		nm = GameMode.CITY
	if nm != game_mode:
		game_mode = nm
		mode_changed.emit(nm)


func _process(_d: float) -> void:
	_sync_mode()
	var lock := _is_modal_blocked()
	if lock != _hud_locked:
		_hud_locked = lock
		dash.set_enabled(not lock)
	if map_button:
		var covered := menu.visible
		for m in [map_modal, discovery_modal, grid_modal, ledger_modal, expedition_modal, codex_quest_modal]:
			covered = covered or (m != null and m.visible)
		map_button.visible = not (covered or _is_modal_blocked())


func _on_command(cmd: String) -> void:
	if (title_active or _mg_active() or dlg != null) and not (cmd in ["help", "settings"]):
		return
	if in_battle and not (cmd in ["codex", "knowledge", "help", "settings"]):
		return
	if camp_open() and not (cmd in ["help", "settings"]):
		return
	if traveler.moving and not (cmd in ["stop", "ff", "map", "codex", "knowledge", "bag", "help", "settings"]):
		GameState.note("행군 중입니다 — 먼저 정지(Space)하세요.")
		return
	match cmd:
		"map":
			map_modal.open()
			GameState.bump("open_map")
		"help": _open_help()
		"settings": _open_settings()
		"bag": _open_bag()
		"equip": _open_equip()
		"codex": _open_codex()
		"camp":
			_open_camp()
		"search":
			SideSystems.search()
		"gather":
			SideSystems.gather()
			GameState.bump("gather")
			SideSystems.reveal_by_skill("gather")
		"hunt":
			SideSystems.reveal_by_skill("hunt")
			var w := SideSystems.hunt_waves()
			if not w.is_empty():
				_begin_battle({"id": "hunt", "name": "사냥", "waves": w}, "")
		"here": _open_facilities()
		"ledger": _open_ledger()
		"event": _open_events()
		"quest": _open_quests()
		"craft": _open_craft()
		"party": _open_party()
		"knowledge": _open_knowledge()
		"stop": traveler.stop("user")
		"ff":
			traveler.fast_forward = float(Settings.get_value("fast_forward")) if traveler.fast_forward < 1.5 else 1.0
			GameState.note("행군 배속 ×%d" % int(traveler.fast_forward))


# ================================================================ 이동
func _start_travel(dest: String) -> void:
	var legs := TravelSystem.find_path(GameState.current_node, dest)
	if legs.is_empty():
		GameState.note("경로를 찾을 수 없습니다.")
		return
	_close_menu()
	traveler.start(legs)


## 자유 이동(지도 오른쪽 클릭)
func _start_free_travel(pts: PackedVector2Array, dest_node: String) -> void:
	_close_menu()
	traveler.start_free(pts, dest_node)


func _go_nearest_from_field() -> void:
	var gs := GameState
	var near := traveler.nearest_node(gs.field_pos)
	var pts := FreePath.find(gs.current_region, gs.field_pos, DataDB.node_pos(near))
	if pts.size() >= 2:
		traveler.start_free(pts, near)


func _fast_travel(dest: String) -> void:
	var err := TravelSystem.station_fast_travel(dest)
	if err != "":
		GameState.note(err)


func _on_arrived(node_id: String, is_final: bool) -> void:
	var n := DataDB.get_row(node_id)
	var entries := [{"text": "%s [%s] 도착 — %s" % [n["name"], n.get("type_label", ""), "목적지" if is_final else "경유지"]}]
	entries.append({"text": "거점 진입하기", "cb": _enter_node})
	if not is_final:
		entries.append({"text": "외곽 통과 (계속 행군)", "cb": func(): traveler.continue_march()})
	else:
		entries.append({"text": "외곽에 머무르기", "cb": func(): pass})
	open_menu("거점 도달", entries)
	_pump_dialogue()


func _enter_node() -> void:
	GameState.inside_node = true
	GameState.stats_changed.emit()
	_open_facilities()


func _on_stopped(reason: String) -> void:
	_pump_dialogue.call_deferred()
	match reason:
		"exhausted":
			GameState.note("완전 탈진 — 야영하거나 탕약을 복용하기 전에는 움직일 수 없습니다.")
		"starved":
			SurvivalSystem.rescue_to_inn()
		"ferry":
			pass


func _on_encounter(waves: Array, near: String) -> void:
	GameState.note("%s 부근에서 적과 조우했습니다!" % DataDB.display_name(near))
	_begin_battle({"id": "encounter", "name": "노상 조우", "waves": waves, "resume_travel": true}, "")


# ================================================================ 시설 모달 (상태 머신)
func _open_facilities() -> void:
	fac_state = FacState.FACILITY_LIST
	var gs := GameState
	gs.counters["open_facilities"] = int(gs.counters.get("open_facilities", 0)) + 1
	_refresh_tutorial()
	if gs.in_field():  # 들판: 거점 시설 대신 가까운 거점 안내
		var near := traveler.nearest_node(gs.field_pos)
		var li := gs.field_pos.distance_to(DataDB.node_pos(near)) / traveler.px_per_li()
		open_menu("들판", [{"text": "지금은 거점 밖 들판입니다. [탐색]·[채집]·[야영]·[사냥]은 여기서도 할 수 있습니다."},
			{"text": "가까운 거점 %s 로 가기 (%.0f리)" % [DataDB.display_name(near), li], "cb": _go_nearest_from_field}])
		return
	if gs.inside_node and not in_battle:
		_close_menu()
		city.open_city()
		return
	_open_node_list()


## 사람들과 이야기: 오늘 이 거점에 있는 엑스트라(초상 아이콘) → 고르면 대화(인사 + 귀띔)
func _open_townsfolk() -> void:
	var e := [{"text": "오늘 %s에서 만난 사람들 — 말을 걸면 소문·시세·길을 귀띔해 줍니다(한 번에 20분, 귀띔은 하루 한 번)." % DataDB.display_name(GameState.current_node)}]
	for r in TownsfolkSystem.people_here():
		var role: Dictionary = r
		var done := int(GameState.flags.get("talk:%s:%s" % [GameState.current_node, role["id"]], -1)) == GameState.day()
		e.append({"text": String(role["name"]), "hint": "오늘 이야기 들음" if done else "", "icon": Assets.portrait("npc_" + String(role["id"])),
			"cb": func(): TownsfolkSystem.talk(role)})
	open_menu("사람들과 이야기", e)


## 거점 정보·유산·이벤트·화첩 목록(성 밖이면 [거점 진입하기] 포함). 거점 화면의 [유산·이야기] 버튼도 여기로
func _open_node_list() -> void:
	fac_state = FacState.FACILITY_LIST
	var gs := GameState
	var n := DataDB.get_row(gs.current_node)
	var entries := [{"text": "%s [%s] — %s" % [n["name"], n.get("type_label", ""), n.get("note", "")]}]
	if n.has("anachronism"):
		entries.append({"text": "※ 고증 메모: " + String(n["anachronism"])})
	if not gs.inside_node:
		entries.append({"text": "거점 진입하기", "cb": _enter_node})
	else:
		if not city.visible:
			for f in FacilitySystem.facilities_here():
				entries.append({"text": FacilitySystem.name_of(String(f)), "cb": _open_facility.bind(String(f)), "keep": true})
	for her in DataDB.heritages_at(gs.current_node):
		var st := String(gs.heritage_state.get(her["id"], ""))
		var desig := (" · " + String(her["designation"])) if her.has("designation") else ""
		entries.append({"text": "【유산】 %s (%d등급 · %s%s)" % [her["name"], int(her["tier"]), HeritageSystem.reward_type_label(HeritageSystem.reward_type(her)), desig],
			"hint": ("전설 퀘스트 필요" if st == "" and HeritageSystem.lore_lock(String(her["id"])) != "" else {"": "답사 가능", "pending": "유물 소장 중"}.get(st, "완료")),
			"cb": _heritage_node.bind(String(her["id"])), "keep": true})
	for a in EventSystem.actionable_here():
		entries.append({"text": "【이벤트】 %s" % EventSystem.definition(a["eid"]).get("name", ""), "hint": a["block"] if a["block"] != "" else String(a["stage"].get("text", "")).left(40),
			"disabled": a["block"] != "", "cb": _event_stage.bind(String(a["eid"]))})
	for pm in RouteQueue.pending_minigames():
		var qid := String(pm["qid"])
		var mg := String(pm["mg"])
		entries.append({"text": "【현장 겨루기】 %s" % String(pm["label"]),
			"hint": "%s (+%d냥)" % [DataDB.minigame(mg).get("name", mg), int(pm["bonus_money"])],
			"cb": func(): _play_field_mg(mg, func(ok): RouteQueue.claim_step_minigame(qid, ok))})
	for hw in SideSystems.hwacheop_available():
		entries.append({"text": "【화첩】 「%s」 스냅샷 (%s)" % [hw["scene"]["title"], hw["scene"]["painter"]], "cb": func(): SideSystems.take_snapshot(hw)})
	if not city.visible and TownsfolkSystem.people_here().size() > 0:
		entries.append({"text": "사람들과 이야기", "cb": _open_townsfolk, "keep": true})
	open_menu("거점 — %s" % n["name"], entries)


func _open_facility(fac: String) -> void:
	fac_state = FacState.FACILITY
	fac_current = fac
	city.select(fac)  # 배경·사람을 시설 것으로
	var entries := []
	for a in FacilitySystem.actions(fac):
		entries.append({"text": a["text"], "hint": a.get("hint", ""), "disabled": a.get("disabled", false), "cb": _facility_action.bind(fac, String(a["id"]))})
	open_menu("%s · %s" % [DataDB.display_name(GameState.current_node), FacilitySystem.name_of(fac)], entries)


func _facility_action(fac: String, aid: String) -> void:
	fac_state = FacState.ACTION
	var gs := GameState
	var err := ""
	if aid.begins_with("read:"):
		err = FacilitySystem.read_book(aid.substr(5))
	elif aid.begins_with("rematch:"):
		_start_rematch(aid.substr(8))
		return
	else:
		match aid:
			"promote": gs.promote()
			"heritage_pending": _open_pending(fac)
			"gwana_doc":
				var q := FacilitySystem.gwana_doc_quest()
				if not q.is_empty():
					RouteQueue.start_quest(q)
			"quest_board": _open_quest_board(fac)
			"caravan_upgrade":
				err = TradeSystem.upgrade_caravan()
				if err == "":
					_open_facility(fac)
			"branch_setup":
				err = TradeSystem.setup_branch()
				if err == "":
					_open_facility(fac)
			"retire_cycle": _open_retire_cycle()
			"bounty_board": _open_bounties()
			"takbon": _do_takbon()
			"seasonal": err = SideSystems.do_seasonal()
			"inn":
				err = SurvivalSystem.inn_rest()
				if err == "":
					AudioManager.play_sfx("camp_fire")
			"rumor": err = HiddenSystem.hear_rumor()
			"save": gs.save_game()
			"load":
				gs.load_game()
			"craft": _open_craft()
			"upgrade": _open_upgrade()
			"barracks": _open_party()
			"outpost": _open_outpost(fac)
			"drill_joint": err = FacilitySystem.drill_joint()
			"trade": _open_trade()
			"shop": _open_shop(fac)
			"sell": _open_sell(fac)
			"invest": TradeSystem.invest_town()
			"cure_all": gs.cure_field(gs.diseases())
			"swap_horse": err = FacilitySystem.swap_horse()
			"fast_travel": _open_fast_travel()
			"temple_rest":
				err = SurvivalSystem.temple_rest()
				if err == "":
					AudioManager.play_sfx("camp_fire")
			"blessing": err = FacilitySystem.blessing()
			"haewon": _play_field_mg("mg_bell", func(ok): FacilitySystem.haewon_done(ok))
			"bath": err = SurvivalSystem.spring_bath()
			"hyanggyo_study": err = FacilitySystem.hyanggyo_study()
			"temple_study": err = FacilitySystem.temple_study()
			"shrine_meditate": err = FacilitySystem.shrine_meditate()
			"give_gift": _open_gift_menu(false)
			"city_perform":
				var perf_mg := "mg_jeonggan" if (gs.learned_skills.size() % 2 == 0) else "mg_tightrope"
				_play_field_mg(perf_mg, func(ok): FacilitySystem.city_perform_done(ok))
			"checkpoint_info": pass
			"drill": err = FacilitySystem.drill()
			"hwacheop":
				var av := SideSystems.hwacheop_available()
				if av.is_empty():
					err = "지금 기록할 장면이 없습니다"
				else:
					SideSystems.take_snapshot(av[0])
			"investigate":
				var target := ""
				for h in DataDB.heritages_at(gs.current_node):  # 아직 답사하지 않은 첫 유산
					if not gs.heritage_state.has(h["id"]):
						target = String(h["id"])
						break
				if target == "":
					err = "조사할 유적이 없습니다(모두 답사함)"
				else:
					_heritage_node(target)
			"ferry": _open_ferry()
			"hazard_fight":
				var w := TravelSystem.roll_encounter("mountain", gs.current_node)
				if not w.is_empty():
					_begin_battle({"id": "hazard", "name": "고개 돌파", "waves": w}, "")
	if err != "":
		gs.note(err)


# ================================================================ 도시 특별 건물 · 명소
func _open_landmark(lm_id: String) -> void:
	var lm := DataDB.landmark(lm_id)
	if lm.is_empty():
		return
	city.select_landmark(lm)
	var first := GameState.visit_landmark(lm_id)
	if first:
		EventSystem.check_triggers()
		var lines: Array = lm.get("cutscene", [])
		if not lines.is_empty():
			GameState.request_dialogue({
				"bg": LandmarkSystem.bg_path(lm),
				"lines": lines,
				"title": String(lm.get("name", lm_id)),
				"key": "landmark:" + lm_id,
			}, func(_c): _open_landmark_menu(lm_id))
			return
	_open_landmark_menu(lm_id)


func _open_landmark_menu(lm_id: String) -> void:
	var lm := DataDB.landmark(lm_id)
	if lm.is_empty():
		return
	var entries := []
	if String(lm.get("desc", "")) != "":
		entries.append({"text": String(lm["desc"])})
	for a in LandmarkSystem.actions(lm_id):
		entries.append({
			"text": a["text"],
			"hint": a.get("hint", ""),
			"disabled": a.get("disabled", false),
			"cb": _landmark_action.bind(lm_id, String(a["id"])),
		})
	open_menu("%s · %s" % [DataDB.display_name(GameState.current_node), String(lm.get("name", lm_id))], entries)


func _landmark_action(lm_id: String, aid: String) -> void:
	var gs := GameState
	var lm := DataDB.landmark(lm_id)
	if aid.begins_with("her:"):
		_heritage_node(aid.substr(4))
		return
	if aid == "view_illust":
		var lines: Array = lm.get("cutscene", [])
		if lines.is_empty():
			lines = [{"who": "narration", "text": String(lm.get("desc", lm.get("name", "")))}]
		GameState.request_dialogue({
			"bg": LandmarkSystem.bg_path(lm),
			"lines": lines,
			"title": String(lm.get("name", lm_id)),
			"key": "landmark_view:" + lm_id,
		}, func(_c): _open_landmark_menu(lm_id))
		return
	var res := LandmarkSystem.execute(lm_id, aid)
	var err := String(res.get("err", ""))
	if err != "":
		gs.note(err)
		return
	match String(res.get("open", "")):
		"heritage_pending": _open_pending()
		"open_codex": _open_codex()
		"bounty_board": _open_bounties()
		"trade": _open_trade()
		"craft": _open_craft()
		"takbon": _do_takbon()
		"shop": _open_shop("luxury" if lm_id == "lm_hanyang_yukuijeon" else "")
		"ferry": _open_ferry()


# ================================================================ 유산
func _heritage_node(her_id: String) -> void:
	var gs := GameState
	var st := String(gs.heritage_state.get(her_id, ""))
	if st == "":
		var ll := HeritageSystem.lore_lock(her_id)
		if ll != "":
			_lore_locked(her_id, ll)
			return
		var err := HeritageSystem.can_visit(her_id)
		if err != "":
			gs.note(err)
			return
		var mg := HeritageSystem.required_minigame(DataDB.get_row(her_id))
		if mg == "":
			if HeritageSystem.visit(her_id, true) == "":
				_heritage_found(her_id)
		else:
			gs.note("유적 조사: %s" % DataDB.minigame(mg).get("name", mg))
			_play_field_mg(mg, _on_investigate_done.bind(her_id), HeritageSystem.minigame_overrides(her_id))
	elif st == "pending":
		gs.note("%s — 유물은 배낭에 있습니다. 관아·향교에서 봉납하거나 골동상에 팔 수 있습니다." % DataDB.display_name(her_id))
	else:
		RouteQueue.on_node_visited(her_id)
		gs.note("%s — 이미 답사 완료(%s)" % [DataDB.display_name(her_id), st])


## 전설 퀘스트로 잠긴 국보급 유산: 사유 + 바로 수락
func _lore_locked(her_id: String, reason: String) -> void:
	var qid := DataDB.lore_gate(her_id)
	var q := DataDB.get_row(qid)
	var e := [{"text": reason}]
	if not q.is_empty() and not GameState.active_quests.has(qid):
		var lock := RouteQueue.lock_reason(q)
		e.append({"text": "전설 따라가기 — %s" % RouteQueue.describe(q["route"]), "disabled": lock != "", "hint": lock, "cb": func(): RouteQueue.start_quest(q)})
	elif GameState.active_quests.has(qid):
		e.append({"text": "다음 목적지: %s" % DataDB.display_name(RouteQueue.current_target(qid))})
	open_menu(DataDB.display_name(her_id), e)


func _on_investigate_done(ok: bool, her_id: String) -> void:
	if HeritageSystem.visit(her_id, ok) == "" and ok:
		_heritage_found(her_id)


## 발견하면 창을 띄우지 않는다. 유물은 visit() 이 배낭에 넣고 알림도 남긴다.
func _heritage_found(her_id: String) -> void:
	GameState.note("유물은 배낭에 넣었습니다. 관아·향교에서 봉납하거나 골동상에 팔 수 있습니다.")
	if IntroView.HERITAGE_CLIPS.has(her_id):
		IntroView.cutscene([IntroView.HERITAGE_CLIPS[her_id]], her_id)


func _resolve_her(her_id: String, choice: String) -> void:
	var err := HeritageSystem.resolve(her_id, choice)
	if err != "":
		GameState.note(err)


## 유물 봉납(관아·향교) · 매각(골동상·암시장). fac 가 비면 이 고을에 있는 곳으로.
func _open_pending(fac: String = "") -> void:
	if fac == "":
		for v in HeritageSystem.DONATE_VENUES + HeritageSystem.SELL_VENUES:
			if DataDB.node_has(GameState.current_node, String(v)):
				fac = String(v)
				break
	if fac == "":
		GameState.note("유물은 관아·향교에서 봉납하거나 골동상·암시장에서 팔 수 있습니다.")
		return
	_close_all_modals()
	grid_modal.open_relic(fac)


# ================================================================ 필드 미니게임
func _play_field_mg(mg_id: String, cb: Callable, overrides: Dictionary = {}) -> void:
	var mg := MinigameBase.create_from_catalog(mg_id, overrides)
	if mg == null:
		cb.call(true)
		return
	menu.hide()
	mg_host.mouse_filter = Control.MOUSE_FILTER_STOP
	mg_host.add_child(mg)
	AudioManager.play_bgm("minigame")
	mg.finished.connect(_on_field_mg_done.bind(cb))


func _on_field_mg_done(ok: bool, cb: Callable) -> void:
	mg_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	AudioManager.play_sfx("mg_ok" if ok else "mg_fail")
	if city != null and city.visible:
		AudioManager.play_city_bgm()
	else:
		AudioManager.play_field_bgm()
	cb.call(ok)
	_pump_dialogue.call_deferred()


func _do_takbon() -> void:
	var err := SideSystems.takbon_can()
	if err != "":
		GameState.note(err)
		return
	var mg := MinigameBase.create_from_catalog("mg_takbon")
	if mg == null:
		return
	mg.params = mg.params.duplicate()
	mg.params["sheet"] = int(SideSystems.takbon_sheets_here()[0])
	menu.hide()
	mg_host.mouse_filter = Control.MOUSE_FILTER_STOP
	mg_host.add_child(mg)
	AudioManager.play_bgm("minigame")
	mg.finished.connect(_on_field_mg_done.bind(func(ok): SideSystems.takbon_done(ok)))


# ================================================================ 상점·무역·뱃길·쾌속
func _open_shop(fac: String = "") -> void:
	_close_all_modals()
	grid_modal.open_shop(fac)


func _open_sell(fac: String = "") -> void:
	_close_all_modals()
	grid_modal.open_sell(fac)


func _open_ledger() -> void:
	_close_all_modals()
	ledger_modal.open()


func _open_trade() -> void:
	var e := [{"text": "📒 팔도 무역 장부 · 시세 변동 · 라이벌 상단 보기", "icon": Assets.ui_icon("ledger"), "cb": _open_ledger}]
	for q in TradeSystem.trade_quests_here():
		var st := TradeSystem.quest_state(q)
		var terms := "위탁 운임 %d%% · 짐은 화주 제공(매 장 반복)" % int(float(q.get("margin", 0.3)) * 100) if q.get("consign", false) else "대금 %.1f배 + 명성" % float(q.get("margin", 1.8))
		if String(q.get("reward_item", "")) != "":
			terms += " + " + DataDB.display_name(String(q["reward_item"]))
		var desc := "%s: %s ×%d  %s → %s (%s)" % [q["name"], DataDB.display_name(String(q["item"])), int(q["qty"]), DataDB.display_name(String(q["from"])), DataDB.display_name(String(q["to"])), terms]
		if st == "":
			e.append({"text": desc, "hint": "수락", "cb": func(): TradeSystem.accept_trade(q)})
		elif st == "accepted":
			e.append({"text": desc, "hint": "납품", "cb": func(): TradeSystem.deliver_trade(q)})
	for b in DataDB.overview.get("trade", {}).get("seasonal_sell_bonus", []):
		e.append({"text": "계절 교역: %s — %s 매도가 ×%.2f" % [b["name"], DataDB.display_name(String(b["region"])), float(b["mult"])]})
	e.append({"text": "쌀 시세: %s %d냥 — 삼남(35냥)에서 사서 북방(80냥)에 팔면 차익. 1섬 무게 20" % [DataDB.display_name(GameState.current_region), Balance.regional_rice_price(GameState.current_region)]})
	open_menu("무역", e)


func _open_quest_board(fac: String) -> void:
	var list := RouteQueue.board_quests(GameState.current_node, fac)
	var e := [{"text": "%s 추천 의뢰 선별 (주인공 성향 보너스 +15%%)" % FacilitySystem.NAMES.get(fac, fac)}]
	for q in list:
		var qc: Dictionary = q
		var rec := " ★추천(+15%)" if RouteQueue.is_hero_recommended(qc) else ""
		var start_nm := DataDB.display_name(String(qc["route"][0])) if not qc.get("route", []).is_empty() else ""
		e.append({
			"text": "[%d등급] %s%s" % [int(qc.get("tier", 1)), String(qc["name"]), rec],
			"hint": "출발: %s · %s" % [start_nm, RouteQueue.describe(qc.get("route", []))],
			"cb": func(): RouteQueue.start_quest(qc)
		})
	if list.is_empty():
		e.append({"text": "지금 게시판에 새로 올라온 의뢰가 없습니다. (여정 장부 또는 다른 고을을 확인해 보세요)"})
	open_menu("의뢰 게시판", e)


func _open_retire_cycle() -> void:
	var err := NewGamePlusSystem.can_retire_here()
	if err != "":
		GameState.note(err)
		return
	var calc := NewGamePlusSystem.calc_legacy_points()
	var e := [{"text": "현재까지의 위업으로 다음 회차 계승 점수 %d점을 얻습니다." % int(calc["total"])}]
	for line in calc["breakdown"]:
		e.append({"text": "   · " + String(line)})
	e.append({"text": "── 가보('추억의 ○○') 선택 — 퀘스트 충돌 없이 다음 회차로 승계됩니다"})
	e.append({"text": "가보 없이 여정 마감", "cb": func():
		NewGamePlusSystem.retire_to_ngplus("")
		_title_screen()
	})
	for hid in NewGamePlusSystem.eligible_heirlooms():
		var sid := String(hid)
		e.append({"text": "추억의 %s 계승" % DataDB.display_name(sid), "icon": Assets.any_icon(sid), "cb": func():
			NewGamePlusSystem.retire_to_ngplus(sid)
			_title_screen()
		})
	open_menu("여정 마감 · 다음 회차 계승", e)


func _open_ngplus_setup(selected_perks: Array = []) -> void:
	var meta := NewGamePlusSystem.load_meta()
	if meta.is_empty():
		GameState.note("이전 회차 완결 기록이 없습니다.")
		return
	var budget := int(meta.get("legacy_points", 0))
	var spent := 0
	for p in selected_perks:
		spent += NewGamePlusSystem.perk_cost(String(p))
	var e := [{"text": "제%d회차 준비 — 사용 가능 계승 점수: %d / %d점 (선택 %d종)" % [int(meta.get("cycles_cleared", 1)) + 1, budget - spent, budget, selected_perks.size()]}]
	for perk in NewGamePlusSystem.perks():
		var pid := String(perk["id"])
		var pcost := int(perk["cost"])
		var on := pid in selected_perks
		var can_add := on or (spent + pcost <= budget)
		e.append({
			"text": "[%s] %s (%d점)" % ["✔ 선택" if on else "□", String(perk["name"]), pcost],
			"hint": String(perk.get("desc", "")),
			"disabled": not can_add,
			"cb": func():
				var nxt := selected_perks.duplicate()
				if on:
					nxt.erase(pid)
				else:
					nxt.append(pid)
				_open_ngplus_setup(nxt),
			"keep": true,
		})
	e.append({"text": "▶ 주인공 선택 후 다음 회차 출발", "cb": func(): _open_ngplus_hero(selected_perks), "keep": true})
	e.append({"text": "← 시작 화면", "cb": _title_screen, "keep": true})
	open_menu("다회차(NG+) 계승 특전 선택", e)


func _open_ngplus_hero(chosen_perks: Array) -> void:
	var e := [{"text": "선택한 특전 %d종을 가지고 출발할 주인공을 고르세요." % chosen_perks.size()}]
	for sc in DataDB.table("23_tutorial.json", "scenarios"):
		var cls := String(sc["class"])
		var sid := String(sc["id"])
		e.append({"text": "★ %s" % sc["name"], "hint": String(sc.get("desc", "")), "cb": func():
			var err := NewGamePlusSystem.start_ng_plus(cls, sid, chosen_perks)
			if err != "":
				GameState.note(err)
			else:
				SideSystems.refresh_bounties()
				_after_start()
		})
	for c in DataDB.table("19_classes_knowledge.json", "classes"):
		var cid := String(c["id"])
		e.append({"text": "[%s] 한양 출발" % String(c["name"]), "hint": String(c.get("desc", "")), "cb": func():
			var err := NewGamePlusSystem.start_ng_plus(cid, "", chosen_perks)
			if err != "":
				GameState.note(err)
			else:
				SideSystems.refresh_bounties()
				_after_start()
		})
	e.append({"text": "← 특전 다시 고르기", "cb": func(): _open_ngplus_setup(chosen_perks), "keep": true})
	open_menu("다회차(NG+) 주인공 선택", e)


func _open_ferry() -> void:
	var e := []
	for leg in DataDB.neighbors(GameState.current_node):
		if String(leg["kind"]) == "ferry":
			var to := String(leg["to"])
			e.append({"text": "%s 행 (%d일 · %d냥%s)" % [DataDB.display_name(to), int(leg.get("days", 1)), int(leg.get("fare", 0)), " · 풍향 영향" if leg.get("wind", false) else ""], "cb": _start_travel.bind(to)})
	open_menu("나루터 뱃길", e)


func _open_fast_travel() -> void:
	var e := []
	for n in DataDB.nodes_in(GameState.current_region) + DataDB.nodes().filter(func(x): return x["region"] in DataDB.adjacent(GameState.current_region)):
		if "yeokcham" in n.get("facilities", []) and n["id"] != GameState.current_node:
			e.append({"text": "%s (%s)" % [n["name"], DataDB.display_name(String(n["region"]))], "cb": _fast_travel.bind(String(n["id"]))})
	open_menu("역참 쾌속 이동 (현 권역·인접 권역)", e)


# ================================================================ 배낭·장착·도감·지식
func _open_bag() -> void:
	_close_all_modals()
	grid_modal.open_bag()


func _open_equip() -> void:
	_close_all_modals()
	grid_modal.open_equip()


func _open_codex() -> void:
	_close_all_modals()
	codex_quest_modal.open_codex()


func _open_camp() -> void:
	CampModalBuilder.open_camp(self)


func _exec_camp(food_choice: String, activity: String) -> void:
	CampModalBuilder.exec_camp(food_choice, activity)


func _open_gift_menu(from_camp: bool) -> void:
	CampModalBuilder.open_gift_menu(self, from_camp)


func _open_gift_items(cid: String, from_camp: bool) -> void:
	CampModalBuilder.open_gift_items(self, cid, from_camp)


func _open_knowledge() -> void:
	var gs := GameState
	var names: Dictionary = DataDB.classes_doc.get("knowledge", {}).get("names", {})
	var pk := gs.party_knowledge()
	var e := [
		{"text": "⚔ 전투 기술·패시브 편성 (액티브 %d/%d · 패시브 %d/%d)" % [gs.equipped_active_skills.size(), gs.active_skill_slots(), gs.equipped_passive_skills.size(), gs.passive_skill_slots()],
			"hint": "주인공 기술·패시브 교체 장착", "cb": _open_skill_loadout, "keep": true},
		{"text": "📜 팔도 강론 수료록 (향교·사찰·명상·병영)",
			"hint": "권역별 기초·심화 수료 현황 및 해설 열람", "cb": _open_curriculum_log, "keep": true},
		{"text": "8대 지식 랭크(본인 / 파티 합산) — 학식(유·불·선)은 상성 +8%/랭크, 생활(사·농·공·상·예)은 무상성·필드 효과"},
	]
	for k in GameState.KNOWLEDGE_KEYS:
		var r := int(gs.knowledge.get(k, 0))
		e.append({"text": "%s: %d / %d  (XP %d/%d)" % [names.get(k, k), r, int(pk.get(k, 0)), int(gs.knowledge_xp.get(k, 0)), Balance.knowledge_xp_to_next(maxi(1, r))]})
	for p in DataDB.classes_doc.get("four_passives", []):
		e.append({"text": "5랭크 특기 「%s」 %s" % [p["name"], "✔ 활성" if gs.has_life_passive(String(p["id"])) else "(조건 %s)" % JSON.stringify(p["req"])]})
	var cp: Dictionary = DataDB.class_row(gs.class_id).get("passive", {})
	e.append({"text": "클래스 패시브 「%s」 (상시 활성)" % cp.get("name", "")})
	open_menu("지식 · 기예 편성", e)


func _open_skill_loadout() -> void:
	var gs := GameState
	var mx_a := gs.active_skill_slots()
	var mx_p := gs.passive_skill_slots()
	var e := [
		{"text": "⚔ 기본 공격(고정): %s" % String(DataDB.skill(gs.hero_basic_skill()).get("name", gs.hero_basic_skill()))},
		{"text": "▣ 장착 액티브 (%d/%d슬롯 · Rank 4에 4슬롯)" % [gs.equipped_active_skills.size(), mx_a]},
	]
	for raw_sid in gs.available_active_skills():
		var sid := String(raw_sid)
		var sk := DataDB.skill(sid)
		var is_eq := sid in gs.equipped_active_skills
		e.append({
			"text": "%s %s [%dAP]" % ["✔ [장착중]" if is_eq else "○ [미장착]", String(sk.get("name", sid)), int(sk.get("ap_cost", 1))],
			"hint": String(sk.get("desc", "")),
			"cb": func():
				if is_eq:
					gs.unequip_active_skill(sid)
				else:
					var err := gs.equip_active_skill(sid)
					if err != "":
						gs.note(err)
				_open_skill_loadout(),
			"keep": true,
		})
	e.append({"text": "▣ 장착 패시브 (%d/%d슬롯 · 지식 5랭크/직업 패시브는 상시)" % [gs.equipped_passive_skills.size(), mx_p]})
	for raw_pid in gs.learned_passives:
		var pid := String(raw_pid)
		var ep := gs._equip_passive_row(pid)
		var is_peq := pid in gs.equipped_passive_skills
		e.append({
			"text": "%s %s (%s)" % ["✔ [장착중]" if is_peq else "○ [미장착]", String(ep.get("name", pid)), String(ep.get("source", ""))],
			"hint": String(ep.get("desc", "")),
			"cb": func():
				if is_peq:
					gs.unequip_passive_skill(pid)
				else:
					var err := gs.equip_passive_skill(pid)
					if err != "":
						gs.note(err)
				_open_skill_loadout(),
			"keep": true,
		})
	open_menu("전투 기술 · 패시브 편성", e)


func _open_curriculum_log() -> void:
	var gs := GameState
	var FS := preload("res://scripts/systems/FacilitySystem.gd")
	var e := [
		{"text": "팔도 강론 수료 현황 — 향교 %d/34 · 사찰 %d/34 · 선도 %d/34 · 병영 %d/34" % [
			FS.track_completed_count("hyanggyo"), FS.track_completed_count("temple"),
			FS.track_completed_count("shrine"), FS.track_completed_count("drill")]},
	]
	var track_names := {"hyanggyo": "향교", "temple": "사찰", "shrine": "선도", "drill": "병영"}
	var cur_reg: Dictionary = DataDB.classes_doc.get("curriculum", {}).get(gs.current_region, {})
	e.append({"text": "▣ 현재 권역(%s) 강론 목록" % String(DataDB.region_row(gs.current_region).get("name", gs.current_region))})
	for trk in ["hyanggyo", "temple", "shrine", "drill"]:
		var done_lv := FS.lesson_tier_done(gs.current_region, trk)
		for l in cur_reg.get(trk, []):
			var lv := int(l.get("tier", 1))
			var st := "✔ 수료" if done_lv >= lv else ("○ 수강 가능" if done_lv + 1 == lv else "🔒 기초 선행 필요")
			e.append({"text": "[%s · %s] %s — %s" % [track_names[trk], "기초" if lv == 1 else "심화", String(l["title"]), st],
				"hint": String(l.get("summary", ""))})
	open_menu("팔도 강론 수료록", e)


# ================================================================ 퀘스트·이벤트·수배·제작·동료
func _open_quests() -> void:
	_close_all_modals()
	codex_quest_modal.open_quests()


func _abandon_quest(qid: String) -> void:
	RouteQueue.fail_quest(qid)


func _event_choice(eid: String, choice: String) -> void:
	EventSystem.resolve_stage(eid, {"ok": true, "choice": choice})


func _open_events() -> void:
	var gs := GameState
	var e := []
	for eid in gs.events_state.keys():
		var st: Dictionary = gs.events_state[eid]
		var d := EventSystem.definition(eid)
		var status := String(st.get("status", ""))
		var left := ""
		if status == "active" and int(d.get("deadline_days", 0)) > 0:
			left = " · 기한 %d일" % (int(d["deadline_days"]) - (gs.day() - int(st.get("started", gs.day()))))
		e.append({"text": "%s [%s]%s" % [d.get("name", DataDB.display_name(eid)), {"active": "진행", "done": "완료", "resolved_by_court": "관군 수습"}.get(status, status), left],
			"hint": EventSystem.stage_text(eid) if status == "active" else ""})
	open_menu("이벤트·시나리오", e)


## 이벤트 단계: 먼저 대화 장면(stage.dialogue 또는 text) → talk 는 진행, choice 는 가운데 선택지(조건 미충족 비활성), 나머지는 행동 실행
func _event_stage(eid: String) -> void:
	var s := EventSystem.current_stage(eid)
	if s.is_empty():
		return
	var d := DialogueSystem.from_stage(eid, s)
	GameState.request_dialogue(d, _event_after_dialogue.bind(eid))


func _event_after_dialogue(choice: String, eid: String) -> void:
	var s := EventSystem.current_stage(eid)
	var bg := String(s.get("node", GameState.current_node))
	var ttl := String(EventSystem.definition(eid).get("name", ""))
	match String(s.get("action", "talk")):
		"talk":
			EventSystem.resolve_stage(eid, {"ok": true})
		"choice":
			if choice == "":
				GameState.note("【%s】 결정을 미뤘습니다 — 다시 [≡ 메뉴 → 이벤트]에서 이어 갈 수 있습니다." % EventSystem.definition(eid).get("name", eid))
			else:
				_event_choice(eid, choice)
		"minigame":
			_play_field_mg(String(s["minigame"]), func(ok):
				DialogueSystem.play_situational(s, "minigame_dialogue", "on_success" if ok else "on_fail", bg, ttl)
				EventSystem.resolve_stage(eid, {"ok": ok}))
		"deliver":
			var ok := GameState.remove_item(String(s["item"]), int(s.get("qty", 1)))
			if not ok:
				GameState.note("필요 물품: %s ×%d" % [DataDB.display_name(String(s["item"])), int(s.get("qty", 1))])
			else:
				DialogueSystem.play_situational(s, "deliver_dialogue", "on_hand_over", bg, ttl)
			EventSystem.resolve_stage(eid, {"ok": ok})
			if ok:
				DialogueSystem.play_situational(s, "deliver_dialogue", "on_complete", bg, ttl)
		"battle":
			_begin_battle({"id": "ev_" + eid, "name": EventSystem.definition(eid)["name"], "waves": s["waves"], "event": eid,
				"battle_dialogue": s.get("battle_dialogue", {}), "dlg_bg": bg}, "")
		"instance":
			var inst := DataDB.get_row(String(s["instance"]))
			var row := inst.duplicate()
			row["event"] = eid
			row["battle_dialogue"] = s.get("battle_dialogue", {})
			row["dlg_bg"] = bg
			_begin_battle(row, "")


func _open_bounties() -> void:
	var gs := GameState
	if gs.bounties.is_empty():
		SideSystems.refresh_bounties()
	var n := SideSystems.claim_bounties()
	var e := [{"text": "현상수배지 (%d일마다 갱신) — 수령 %d건" % [int(DataDB.side_doc.get("bounty", {}).get("refresh_days", 5)), n]}]
	for b in gs.bounties:
		e.append({"text": "%s ×%d (%d/%d) — 명성 %d · %d냥 · ~%d일" % [DataDB.display_name(String(b["enemy"])), int(b["count"]), int(b["killed"]), int(b["count"]), int(b["rep"]), int(b["money"]), int(b["expire"])]})
	open_menu("포도청 현상수배", e)


func _open_craft() -> void:
	CraftModalBuilder.open_craft(self)


func _craft(card: Dictionary) -> void:
	CraftModalBuilder.craft_item(self, card)


func _craft_go(card: Dictionary) -> void:
	if card.has("minigame"):
		var mg := MinigameBase.create_from_catalog(String(card["minigame"]))
		if mg:
			menu.hide()
			mg_host.mouse_filter = Control.MOUSE_FILTER_STOP
			mg_host.add_child(mg)
			AudioManager.play_bgm("minigame")
			mg.finished.connect(_on_field_mg_done.bind(_craft_done.bind(card)))
			return
	CraftingSystem.craft(card)


func _craft_done(ok: bool, card: Dictionary) -> void:
	CraftingSystem.craft(card, 1.0 if ok else 0.0)
	_open_craft()


func _open_upgrade() -> void:
	CraftModalBuilder.open_upgrade(self)


func _party_cmd(kind: String, cid: String, arg: String) -> void:
	var err := ""
	match kind:
		"barracks": err = CompanionSystem.to_barracks(cid)
		"party": err = CompanionSystem.to_party(cid)
		"dispatch": err = CompanionSystem.send_dispatch(cid, arg)
	if err != "":
		GameState.note(err)
	_open_party()


## 거점 파견소 메뉴: 거점 삼기 · 건설/확장 · 파견 현황 · 막사 열기
func _open_outpost(fac: String) -> void:
	var gs := GameState
	var es: Array = []
	es.append({"text": "거점 %s · 파견소 %s · 정원 %d/%d · 보상 ×%.2f\n파견은 7일/30일 동안 묶이고, 거점 밖에서는 편지 요금이 더 듭니다." % [
		OutpostSystem.home_name(), ("Lv.%d" % OutpostSystem.lv()) if OutpostSystem.lv() > 0 else "미건설",
		OutpostSystem.active_count(), OutpostSystem.slots(), OutpostSystem.XP_MULT[OutpostSystem.lv()]]})
	if gs.home_node != gs.current_node and (DataDB.node_has(gs.current_node, "gaekju") or DataDB.node_has(gs.current_node, "jumak")):
		var mv := OutpostSystem.has_home()
		es.append({"text": "이곳을 거점으로 %s (%d냥)" % ["이전" if mv else "삼기", OutpostSystem.HOME_MOVE_COST if mv else OutpostSystem.HOME_COST],
			"hint": "이전하면 파견소가 1단계 낮아집니다" if mv else "", "cb": func():
				var e := OutpostSystem.set_home()
				if e != "":
					gs.note(e)
				_open_outpost(fac)})
	if OutpostSystem.at_home() and OutpostSystem.lv() < OutpostSystem.MAX_LV:
		var nl := OutpostSystem.lv() + 1
		var blocked := OutpostSystem.upgrade_block()
		es.append({"text": "파견소 %s → Lv.%d (%d냥)" % ["건설" if nl == 1 else "확장", nl, OutpostSystem.upgrade_cost()],
			"hint": blocked if blocked != "" else "정원 %d명 · 보상 ×%.2f" % [OutpostSystem.SLOTS[nl], OutpostSystem.XP_MULT[nl]], "cb": func():
				var e2 := OutpostSystem.upgrade()
				if e2 != "":
					gs.note(e2)
				_open_outpost(fac)})
	if OutpostSystem.at_home() and OutpostSystem.home_dev() < int(DataDB.overview.get("town_dev", {}).get("max", 5)):
		es.append({"text": "거점 발전기금 투자", "hint": TradeSystem.invest_hint(gs.home_node), "cb": func():
			TradeSystem.invest_town()
			_open_outpost(fac)})
	if OutpostSystem.has_home() and OutpostSystem.lv() > 0:
		es.append({"text": "발전 지원 현황: 거점 %s 발전도 %d/5 · 지원 −%d%%  (파견 '발전 지원'으로 다음 단계 비용·명성 요건을 최대 50%%까지 덜어 줍니다)" % [
			OutpostSystem.home_name(), OutpostSystem.home_dev(), int(round(TradeSystem.dev_aid_of(gs.home_node) * 100.0))]})
	var job := OutpostSystem.city_job(gs.home_node)
	if not job.is_empty():
		es.append({"text": "★ 이 거점 전용 의뢰 【%s】 %s" % [job["name"], job["desc"]]})
	for cid in gs.dispatch.keys():
		es.append({"text": "  · %s — %s" % [DataDB.display_name(String(cid)), OutpostSystem.status_text(String(cid))]})
	es.append({"text": "막사 열기 (파견 보내기)", "cb": func(): _open_party()})
	open_menu("거점 파견소", es)


func _open_party() -> void:
	_close_all_modals()
	expedition_modal.open()


func _on_toast_log(t: String) -> void:
	if toast_overlay == null or title_active:
		return
	for kw in ["답사 완료", "신분 승급", "행단 배치", "동료 인연", "납품 경쟁", "숨은 장소 발견", "구매:", "매각:", "여정 기록 완료"]:
		if kw in t:
			var tone := "gold" if ("답사" in t or "승급" in t or "인연" in t or "납품" in t) else "info"
			toast_overlay.show_toast(t, tone)
			return


# ================================================================ 전투
func _start_instance(inst_id: String, qid: String) -> void:
	var inst := DataDB.get_row(inst_id).duplicate()
	if inst.is_empty():
		return
	# 퀘스트 결전: 서사(24 narratives)의 battle_dialogue — intro_banter 를 본 뒤 전투, 승패 뒤 victory/defeat
	var nv := DialogueSystem.narrative(qid)
	if nv.has("battle_dialogue"):
		inst["battle_dialogue"] = nv["battle_dialogue"]  # 서사가 없으면 결전 행 자신의 대사를 쓴다
	inst["dlg_bg"] = GameState.current_node
	if DialogueSystem.play_situational(inst, "battle_dialogue", "intro_banter", GameState.current_node, String(nv.get("title", inst.get("name", ""))),
			func(_c): _begin_battle(inst, qid)):
		_pump_dialogue.call_deferred()
	else:
		_begin_battle(inst, qid)


## 보스 재전 — 퀘스트를 마친 결전지에서 일정 주기마다. 퀘스트 보상은 없고 재료는 확률로만.
func _start_rematch(inst_id: String) -> void:
	var inst := DataDB.get_row(inst_id).duplicate(true)
	if inst.is_empty():
		return
	inst["rematch"] = true
	inst["name"] = "재전: " + String(inst.get("name", ""))
	inst["dlg_bg"] = GameState.current_node
	_begin_battle(inst, "")


func _start_hidden_boss(boss: Dictionary, qid: String) -> void:
	var nv := DialogueSystem.narrative(qid)
	var eid := String(boss.get("enemy_id", "en_samhan_imperial_dragon"))
	var inst := {
		"id": "hb_" + qid,
		"name": String(boss.get("name", DataDB.display_name(eid))),
		"waves": [[eid]],
		"is_hidden_boss": true,
		"battle_dialogue": nv.get("battle_dialogue", {}),
		"dlg_bg": GameState.current_node,
	}
	if DialogueSystem.play_situational(inst, "battle_dialogue", "intro_banter", GameState.current_node, String(nv.get("title", inst["name"])),
			func(_c): _begin_battle(inst, qid)):
		_pump_dialogue.call_deferred()
	else:
		_begin_battle(inst, qid)


func _begin_battle(inst: Dictionary, qid: String) -> void:
	_close_all_modals()
	map_modal.close()
	in_battle = true
	field.hide()
	battle.show()
	dash.set_enabled(false)
	GameState.note("전투 개시: %s" % inst.get("name", ""))
	AudioManager.play_sfx("battle_start")
	var has_boss := bool(inst.get("is_hidden_boss", false))
	for wv in inst.get("waves", []):
		for eid in wv:
			if int(DataDB.get_row(String(eid)).get("boss_tier", 0)) > 0:
				has_boss = true
				break
	AudioManager.play_bgm("boss" if has_boss else "battle")
	battle.start(inst, qid)


func _on_battle_finished(result: String, summary: Dictionary) -> void:
	var gs := GameState
	in_battle = false
	battle.hide()
	field.show()
	dash.set_enabled(true)
	AudioManager.play_field_bgm()
	gs.tick_battle_buffs()
	var inst := battle.instance
	if result in ["victory", "defeat"]:   # 전투 상황별 대사(승리·패배) — 전투 화면이 닫힌 뒤 재생
		DialogueSystem.play_situational(inst, "battle_dialogue", result, String(inst.get("dlg_bg", gs.current_node)), String(inst.get("name", "")))
	match result:
		"victory":
			AudioManager.play_sfx("quest_done")
			gs.add_money(int(summary["money"]))
			var rep := gs.add_reputation(int(summary["reputation"]), gs.current_region, true)  # 일반 처치 = 반복 원천
			rep += gs.add_reputation(int(summary.get("rep_boss", 0)), gs.current_region)     # 보스 = 1회성, 도 명성 적립
			gs.note("전투 보상: 명성 +%d · 엽전 +%d냥" % [rep, int(summary["money"])])
			gs.bump("battle_win")
			var killed_boss := bool(inst.get("is_hidden_boss", false))
			for k in summary["killed"]:
				SideSystems.on_kill(String(k))
				if int(DataDB.get_row(String(k)).get("boss_tier", 0)) > 0:
					killed_boss = true
			if killed_boss:
				gs.bump("boss_win")
			if bool(inst.get("rematch", false)):
				gs.flags["rematch_" + String(inst.get("id", ""))] = gs.day()
			elif killed_boss:
				gs.flags["boss_cleared_" + String(inst.get("id", ""))] = true  # 첫 결전 보상은 한 번만, 재전 해금 기준
			for d in summary["drops"]:
				gs.add_item(String(d))
				gs.note("전리품: %s" % DataDB.display_name(String(d)))
			if battle.quest_id != "":
				RouteQueue.complete_external(battle.quest_id)
			if inst.has("event"):
				EventSystem.resolve_stage(String(inst["event"]), {"ok": true})
			EventSystem.check_true_ending()
			if inst.get("resume_travel", false):
				traveler.resume()
		"defeat":
			AudioManager.play_sfx("defeat")
			SurvivalSystem.rescue_to_inn()
			if inst.has("event"):
				EventSystem.resolve_stage(String(inst["event"]), {"ok": false})
		_:
			gs.note("전장에서 이탈했습니다.")
			if inst.get("resume_travel", false):
				traveler.resume()
	gs.stats_changed.emit()
	_pump_dialogue.call_deferred()



# ================================================================ 대화 (24 시트 서사 · 이벤트 단계)
## 대기열의 대화를 하나씩 재생. 전투·필드 미니게임·행군 중에는 기다렸다가 끝난 뒤 재생
func _pump_dialogue() -> void:
	if dlg != null or in_battle or traveler.moving or GameState.dialogue_queue.is_empty():
		return
	for c in mg_host.get_children():  # 진행 중인 필드 미니게임(끝나서 지워지는 중인 것은 제외)
		if not c.is_queued_for_deletion():
			return
	var entry: Dictionary = GameState.dialogue_queue.pop_front()
	dlg = DialogueView.new()
	overlay.add_child(dlg)
	dlg.start(entry["dialogue"])
	dlg.finished.connect(_on_dialogue_done.bind(entry))


## cb 가 있으면 cb 가 선택 결과를 처리(이벤트), 없으면 선택지 효과를 여기서 적용(퀘스트 서사)
func _on_dialogue_done(choice: String, entry: Dictionary) -> void:
	dlg = null
	var cb: Callable = entry.get("cb", Callable())
	if cb.is_valid():
		cb.call(choice)
	elif choice != "":
		DialogueSystem.apply_choice(entry["dialogue"], choice)
	if entry.get("dialogue", {}).get("resume_travel", false) and not in_battle:
		traveler.resume()
	_pump_dialogue.call_deferred()


# ================================================================ 튜토리얼 안내 창 (23 시트 · TutorialSystem)
func _build_tutorial_panel() -> void:
	tut_panel = PanelContainer.new()
	tut_panel.position = Vector2(1030, 10)  ## 위쪽(오른쪽 위). 전투 메뉴는 그 아래 오른쪽
	tut_panel.custom_minimum_size = Vector2(860, 0)
	tut_panel.add_theme_stylebox_override("panel", Assets.panel_style("modal", Color(0.14, 0.1, 0.06, 0.94), Color(0.85, 0.68, 0.35)))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	tut_panel.add_child(v)
	tut_title = Label.new()
	tut_title.add_theme_color_override("font_color", Color(0.5, 0.24, 0.04))
	Assets.title(tut_title, 30)
	v.add_child(tut_title)
	tut_body = Label.new()
	tut_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tut_body.custom_minimum_size = Vector2(800, 0)
	tut_body.add_theme_font_size_override("font_size", 21)
	tut_body.add_theme_color_override("font_color", Color(0.22, 0.14, 0.06))
	v.add_child(tut_body)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 6)
	v.add_child(h)
	tut_next = Button.new()
	tut_next.text = "다음 ▶"
	tut_next.pressed.connect(_tut_next_pressed)
	h.add_child(tut_next)
	var hb := Button.new()
	hb.text = "도움말"
	hb.pressed.connect(_open_help)
	h.add_child(hb)
	tut_close = Button.new()
	tut_close.text = "확인 · 닫기"
	tut_close.pressed.connect(_tut_close_pressed)
	h.add_child(tut_close)
	var sk := Button.new()
	sk.text = "튜토리얼 끄기"
	sk.pressed.connect(_tut_skip_pressed)
	h.add_child(sk)
	overlay.add_child(tut_panel)
	tut_panel.hide()


func _tut_next_pressed() -> void:
	TutorialSystem.mark_seen()
	TutorialSystem.advance()
	_refresh_tutorial()


## 읽었으면 닫기: 이 단계 안내는 다시 뜨지 않는다(조건을 채우면 다음 단계 안내가 한 번 뜸)
func _tut_close_pressed() -> void:
	TutorialSystem.mark_seen()
	_refresh_tutorial()


func _tut_skip_pressed() -> void:
	TutorialSystem.skip_all()
	_refresh_tutorial()


var _tut_queued := false


func _queue_tutorial() -> void:
	if not _tut_queued:
		_tut_queued = true
		call_deferred("_do_tutorial")


func _do_tutorial() -> void:
	_tut_queued = false
	_refresh_tutorial()


func _refresh_tutorial() -> void:
	if tut_panel == null:
		return
	TutorialSystem.check()
	var st := TutorialSystem.current()
	if st.is_empty() or not bool(Settings.get_value("tutorial")) or TutorialSystem.seen(st):
		tut_panel.hide()
		return
	tut_title.text = "안내 %s · %s" % [TutorialSystem.progress_text(), st.get("title", "")]
	tut_body.text = "%s\n\n▶ %s" % [st.get("text", ""), st.get("hint", "")]
	var ack := String(st.get("cond", {}).get("type", "")) == "ack"
	tut_next.visible = ack
	tut_close.visible = not ack
	tut_panel.show()
	if dlg == null and not map_modal.visible and not in_battle and not _mg_active():  # [H10] 대화·지도·전투·미니게임 위로 올라오지 않게
		tut_panel.move_to_front()


# ================================================================ 도움말 (23 시트 help)
func _open_help(from_title := false) -> void:
	var e := [{"text": "시스템 설명 — 항목을 누르면 자세히 봅니다."}]
	for h in DataDB.table("23_tutorial.json", "help"):
		e.append({"text": "▸ " + String(h["title"]), "cb": _show_help.bind(String(h["id"]), from_title), "keep": true})
	if GameState.tutorial_id != "":
		e.append({"text": "튜토리얼 처음부터 다시 보기", "cb": _tutorial_restart})
	if from_title:
		e.append({"text": "← 시작 화면", "cb": _title_screen, "keep": true})
	open_menu("도움말", e)


func _show_help(hid: String, from_title := false) -> void:
	var h := DataDB.get_row(hid)
	open_menu("도움말 — " + String(h.get("title", "")), [{"text": String(h.get("text", ""))},
		{"text": "← 도움말 목록", "cb": _open_help.bind(from_title), "keep": true}])


# ================================================================ 설정 (Settings 자동 로드, user://settings.json)
## 설정: 음량은 막대, 켜고 끄는 것은 스위치, 나머지는 나란한 선택 버튼
func _open_settings(from_title := false) -> void:
	open_menu("설정", [{"text": "누르면 바로 적용됩니다."}])
	for o in Settings.OPTIONS:
		_setting_row(o, from_title)
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_theme_constant_override("separation", 16)
	foot.custom_minimum_size = Vector2(940, 56)
	var rb := Button.new()
	rb.text = "기본값으로 되돌리기"
	rb.custom_minimum_size = Vector2(260, 48)
	rb.pressed.connect(_settings_reset.bind(from_title))
	foot.add_child(rb)
	var cb := Button.new()
	cb.text = "← 시작 화면" if from_title else "닫기"
	cb.custom_minimum_size = Vector2(200, 48)
	cb.pressed.connect(_title_screen if from_title else _close_menu)
	foot.add_child(cb)
	menu_list.add_child(foot)


func _setting_row(o: Array, from_title: bool) -> void:
	var key := String(o[0])
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.custom_minimum_size = Vector2(940, 46)
	var name_l := Label.new()
	name_l.text = String(o[1])
	name_l.tooltip_text = String(o[3])
	name_l.mouse_filter = Control.MOUSE_FILTER_STOP
	name_l.custom_minimum_size = Vector2(290, 0)
	name_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_l.add_theme_font_size_override("font_size", 23)
	name_l.add_theme_color_override("font_color", Color(0.3, 0.15, 0.03))
	row.add_child(name_l)
	var cur = Settings.get_value(key)
	if key.ends_with("volume"):
		var sl := HSlider.new()
		sl.min_value = 0.0
		sl.max_value = 1.0
		sl.step = 0.05
		sl.value = float(cur)
		sl.custom_minimum_size = Vector2(440, 40)
		sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var track := StyleBoxFlat.new()
		track.bg_color = Color(0.78, 0.66, 0.46)
		track.set_corner_radius_all(6)
		track.content_margin_top = 6
		track.content_margin_bottom = 6
		sl.add_theme_stylebox_override("slider", track)
		var fill := track.duplicate() as StyleBoxFlat
		fill.bg_color = Color(0.78, 0.33, 0.1)
		sl.add_theme_stylebox_override("grabber_area", fill)
		sl.add_theme_stylebox_override("grabber_area_highlight", fill)
		row.add_child(sl)
		var pct := Label.new()
		pct.text = "%d%%" % int(round(float(cur) * 100))
		pct.custom_minimum_size = Vector2(90, 0)
		pct.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		pct.add_theme_font_size_override("font_size", 23)
		pct.add_theme_color_override("font_color", Color(0.3, 0.15, 0.03))
		row.add_child(pct)
		sl.value_changed.connect(func(v):
			Settings.set_value(key, v)
			pct.text = "%d%%" % int(round(v * 100)))
	elif cur is bool:
		var on: bool = cur
		var tg := Button.new()
		tg.text = "● 켜짐" if on else "○ 꺼짐"
		tg.custom_minimum_size = Vector2(180, 42)
		_setting_style(tg, on)
		tg.pressed.connect(func():
			Settings.set_value(key, not on)
			_open_settings(from_title))
		row.add_child(tg)
	else:
		var opts: Array = o[2]
		for v in opts:
			var b := Button.new()
			b.text = _setting_label(key, v)
			b.custom_minimum_size = Vector2(120, 42)
			_setting_style(b, v == cur)
			b.pressed.connect(func():
				Settings.set_value(key, v)
				_open_settings(from_title))
			row.add_child(b)
	menu_list.add_child(row)


func _setting_label(key: String, v) -> String:
	match key:
		"ui_scale": return {0.9: "작게", 1.0: "보통", 1.1: "크게"}.get(v, str(v))
		"march_speed": return {0.75: "느리게", 1.0: "보통", 1.25: "빠르게", 1.5: "아주 빠르게"}.get(v, str(v))
		"fast_forward": return "%d배" % int(v)
		"confirm_substitute": return {"confirm": "물어보기", "auto": "자동", "off": "안 씀"}.get(v, str(v))
	return "%s줄" % str(int(v))


func _setting_style(b: Button, on: bool) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.78, 0.33, 0.1) if on else Color(1.0, 0.96, 0.86)
	sb.border_color = Color(1.0, 0.82, 0.4) if on else Color(0.7, 0.52, 0.28)
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(10)
	var hv := sb.duplicate() as StyleBoxFlat
	hv.bg_color = sb.bg_color.lightened(0.12) if on else Color(1.0, 0.88, 0.62)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", hv)
	b.add_theme_stylebox_override("pressed", sb)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, Color(1, 0.97, 0.9) if on else Color(0.3, 0.15, 0.03))
	b.add_theme_font_size_override("font_size", 21)


func _settings_reset(from_title: bool) -> void:
	Settings.reset()
	_open_settings(from_title)


func _tutorial_restart() -> void:
	TutorialSystem.restart()
	Settings.set_value("tutorial", true)
	_refresh_tutorial()


