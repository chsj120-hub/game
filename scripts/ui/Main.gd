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
	if intro_view != null and intro_view.visible:
		intro_view.move_to_front()  # 컷신 영상 재생 중에는 최상단 유지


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
	if gs.day() == 1 and gs.scenario_id != "" and gs.visited_nodes.size() <= 1:
		AudioManager.play_hero_bgm()
	else:
		AudioManager.play_city_bgm() if gs.inside_node else AudioManager.play_field_bgm()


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
	return title_active or in_battle or _mg_active() or dlg != null or camp_open() or (intro_view != null and intro_view.visible)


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
	FacilityMenu._open_facilities(self)


## 사람들과 이야기: 오늘 이 거점에 있는 엑스트라(초상 아이콘) → 고르면 대화(인사 + 귀띔)
func _open_townsfolk() -> void:
	FacilityMenu._open_townsfolk(self)


## 거점 정보·유산·이벤트·화첩 목록(성 밖이면 [거점 진입하기] 포함). 거점 화면의 [유산·이야기] 버튼도 여기로
func _open_node_list() -> void:
	FacilityMenu._open_node_list(self)


func _open_facility(fac: String) -> void:
	FacilityMenu._open_facility(self, fac)


func _facility_action(fac: String, aid: String) -> void:
	FacilityMenu._facility_action(self, fac, aid)


# ================================================================ 도시 특별 건물 · 명소
func _open_landmark(lm_id: String) -> void:
	LandmarkMenu._open_landmark(self, lm_id)


func _open_landmark_menu(lm_id: String) -> void:
	LandmarkMenu._open_landmark_menu(self, lm_id)


func _landmark_action(lm_id: String, aid: String) -> void:
	LandmarkMenu._landmark_action(self, lm_id, aid)


# ================================================================ 유산
func _heritage_node(her_id: String) -> void:
	LandmarkMenu._heritage_node(self, her_id)


## 전설 퀘스트로 잠긴 국보급 유산: 사유 + 바로 수락
func _lore_locked(her_id: String, reason: String) -> void:
	LandmarkMenu._lore_locked(self, her_id, reason)


func _on_investigate_done(ok: bool, her_id: String) -> void:
	LandmarkMenu._on_investigate_done(self, ok, her_id)


## 발견하면 창을 띄우지 않는다. 유물은 visit() 이 배낭에 넣고 알림도 남긴다.
func _heritage_found(her_id: String) -> void:
	LandmarkMenu._heritage_found(self, her_id)


func _resolve_her(her_id: String, choice: String) -> void:
	LandmarkMenu._resolve_her(self, her_id, choice)


## 유물 봉납(관아·향교) · 매각(골동상·암시장). fac 가 비면 이 고을에 있는 곳으로.
func _open_pending(fac: String = "") -> void:
	LandmarkMenu._open_pending(self, fac)


# ================================================================ 필드 미니게임
func _play_field_mg(mg_id: String, cb: Callable, overrides: Dictionary = {}) -> void:
	LandmarkMenu._play_field_mg(self, mg_id, cb, overrides)


func _on_field_mg_done(ok: bool, cb: Callable) -> void:
	LandmarkMenu._on_field_mg_done(self, ok, cb)


func _do_takbon() -> void:
	LandmarkMenu._do_takbon(self)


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
	QuestMenu._open_trade(self)


func _open_quest_board(fac: String) -> void:
	QuestMenu._open_quest_board(self, fac)


func _open_retire_cycle() -> void:
	HeroMenu._open_retire_cycle(self)


func _open_ngplus_setup(selected_perks: Array = []) -> void:
	HeroMenu._open_ngplus_setup(self, selected_perks)


func _open_ngplus_hero(chosen_perks: Array) -> void:
	HeroMenu._open_ngplus_hero(self, chosen_perks)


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
	HeroMenu._open_knowledge(self)


func _open_skill_loadout() -> void:
	HeroMenu._open_skill_loadout(self)


func _open_curriculum_log() -> void:
	HeroMenu._open_curriculum_log(self)


# ================================================================ 퀘스트·이벤트·수배·제작·동료
func _open_quests() -> void:
	_close_all_modals()
	codex_quest_modal.open_quests()


func _abandon_quest(qid: String) -> void:
	RouteQueue.fail_quest(qid)


func _event_choice(eid: String, choice: String) -> void:
	EventSystem.resolve_stage(eid, {"ok": true, "choice": choice})


func _open_events() -> void:
	QuestMenu._open_events(self)


## 이벤트 단계: 먼저 대화 장면(stage.dialogue 또는 text) → talk 는 진행, choice 는 가운데 선택지(조건 미충족 비활성), 나머지는 행동 실행
func _event_stage(eid: String) -> void:
	QuestMenu._event_stage(self, eid)


func _event_after_dialogue(choice: String, eid: String) -> void:
	QuestMenu._event_after_dialogue(self, choice, eid)


func _open_bounties() -> void:
	QuestMenu._open_bounties(self)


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
	QuestMenu._open_outpost(self, fac)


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
	BattleFlow._start_instance(self, inst_id, qid)


## 보스 재전 — 퀘스트를 마친 결전지에서 일정 주기마다. 퀘스트 보상은 없고 재료는 확률로만.
func _start_rematch(inst_id: String) -> void:
	BattleFlow._start_rematch(self, inst_id)


func _start_hidden_boss(boss: Dictionary, qid: String) -> void:
	BattleFlow._start_hidden_boss(self, boss, qid)


func _begin_battle(inst: Dictionary, qid: String) -> void:
	BattleFlow._begin_battle(self, inst, qid)


func _on_battle_finished(result: String, summary: Dictionary) -> void:
	BattleFlow._on_battle_finished(self, result, summary)



# ================================================================ 대화 (24 시트 서사 · 이벤트 단계)
## 대기열의 대화를 하나씩 재생. 전투·필드 미니게임·행군 중에는 기다렸다가 끝난 뒤 재생
func _pump_dialogue() -> void:
	if dlg != null or in_battle or traveler.moving or GameState.dialogue_queue.is_empty() or (intro_view != null and intro_view.visible):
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
	TutorialPanel._build_tutorial_panel(self)


func _tut_next_pressed() -> void:
	TutorialPanel._tut_next_pressed(self)


## 읽었으면 닫기: 이 단계 안내는 다시 뜨지 않는다(조건을 채우면 다음 단계 안내가 한 번 뜸)
func _tut_close_pressed() -> void:
	TutorialPanel._tut_close_pressed(self)


func _tut_skip_pressed() -> void:
	TutorialPanel._tut_skip_pressed(self)


var _tut_queued := false


func _queue_tutorial() -> void:
	TutorialPanel._queue_tutorial(self)


func _do_tutorial() -> void:
	TutorialPanel._do_tutorial(self)


func _refresh_tutorial() -> void:
	TutorialPanel._refresh_tutorial(self)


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
	SettingsMenu._open_settings(self, from_title)


func _setting_row(o: Array, from_title: bool) -> void:
	SettingsMenu._setting_row(self, o, from_title)


func _setting_label(key: String, v) -> String:
	return SettingsMenu._setting_label(self, key, v)


func _setting_style(b: Button, on: bool) -> void:
	SettingsMenu._setting_style(self, b, on)


func _settings_reset(from_title: bool) -> void:
	SettingsMenu._settings_reset(self, from_title)


func _tutorial_restart() -> void:
	SettingsMenu._tutorial_restart(self)


