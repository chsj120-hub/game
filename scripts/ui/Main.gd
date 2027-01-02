extends Control
## 메인 씬 — 완전판 11.3 CanvasLayer 분리:
##   월드/전투 뷰어 : SubViewportContainer(1920×908) > SubViewport > FieldView | BattleView
##   그 위의 층     : CanvasLayer(layer 5) > CityView · 아래 쪽빛 띠 Dashboard(1920×172) · 지도 버튼 · 메뉴/시설 창 · 대화 · 지도 · 미니게임
##   (띠의 카드와 초상이 고을 그림 위로 솟으므로 띠는 고을 화면 바로 다음에 둔다)
## 시설 모달은 상태 머신(CLOSED→FACILITY_LIST→FACILITY→ACTION)으로 동작한다.

enum FacState { CLOSED, FACILITY_LIST, FACILITY, ACTION }
enum GameMode { TITLE, FIELD, CITY, BATTLE, DIALOGUE, MINIGAME }
signal mode_changed(new_mode: int)

const TOP := Vector2(1920, 1080 - Dashboard.H)  ## 아래 띠를 뺀 화면

var top_vp: SubViewport
var field: FieldView
var battle: BattleView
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
var tut_pointer: TutorialPointer
var tut_panel: PanelContainer
var tut_title: Label
var tut_body: Label
var tut_next: Button
var tut_close: Button
var tut_fold: Button           ## 안내 쪽지의 [접기 ✕]
var tut_tab: Button            ## 접어 둔 쪽지를 다시 펴는 작은 [지금 할 일]
var tut_busy := false          ## 대화·문답·전투 같은 장면이 떠 있어 안내를 치워 둔 상태
var tut_folded := ""          ## 접어 둔 안내 단계 id(다음 단계로 넘어가면 저절로 다시 펴진다)
var story_visit := ""         ## StoryFlow: 지금 들어와 있는 곳
var story_tried := {}         ## StoryFlow: 이번 방문에서 저절로 열어 본 장면
var story_chapter := {}       ## StoryFlow: 이번 방문에서 이어 온 장
var story_wait := 0.0
var dlg: DialogueView = null  ## 재생 중인 대화(없으면 null)
var title_active := false     ## [H8] 시작 화면이 떠 있는 동안 HUD·단축키 막음
var city: CityView             ## 거점 화면(세일링 에라식 — 왼쪽 시설 메뉴, 시설마다 배경·사람이 바뀜)
var toast_overlay: ToastOverlay
var craft_place: String = ""  ## 마지막으로 제작을 연 곳
var discovery_modal: DiscoveryCardModal
var grid_modal: GridInventoryModal
var ledger_modal: TradeLedgerModal
var expedition_modal: ExpeditionModal
var barracks_modal: ExpeditionModal
var codex_quest_modal: CodexQuestModal
var journal_modal: QuestJournalModal
var board_modal: QuestBoardModal
var title_view: TitleView
var intro_view: IntroView
var opening_seq: OpeningSequence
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
	battle = BattleView.new()
	top_vp.add_child(battle)
	battle.hide()
	battle.visibility_changed.connect(_layout_for_battle)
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
	dash = Dashboard.new()
	dash.position = Vector2(0, TOP.y)
	dash.size = Vector2(1920, Dashboard.H)
	overlay.add_child(dash)
	_build_map_button()
	_build_visit_button()
	goal_strip = GoalStrip.new()
	goal_strip.pressed.connect(func(): GoalStrip.open(self))
	overlay.add_child(goal_strip)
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
	expedition_modal = ExpeditionModal.new()  # 동료창(정보)
	expedition_modal.mode = "info"
	overlay.add_child(expedition_modal)
	barracks_modal = ExpeditionModal.new()  # 막사창(편성·파견)
	barracks_modal.mode = "barracks"
	overlay.add_child(barracks_modal)
	expedition_modal.open_barracks_requested.connect(_open_barracks)
	codex_quest_modal = CodexQuestModal.new()
	overlay.add_child(codex_quest_modal)
	codex_quest_modal.track_on_map.connect(func(nid): map_modal.focus_node(nid))
	codex_quest_modal.start_instance_requested.connect(_start_instance)
	codex_quest_modal.start_hidden_boss_requested.connect(_start_hidden_boss)
	board_modal = QuestBoardModal.new()
	overlay.add_child(board_modal)
	journal_modal = QuestJournalModal.new()
	overlay.add_child(journal_modal)
	journal_modal.track_on_map.connect(func(nid): map_modal.focus_node(nid))
	journal_modal.start_instance_requested.connect(_start_instance)
	journal_modal.start_hidden_boss_requested.connect(_start_hidden_boss)
	journal_modal.open_board_requested.connect(func():
		journal_modal.close()
		codex_quest_modal.open_quests("avail"))
	for m in [grid_modal, ledger_modal, expedition_modal, barracks_modal, codex_quest_modal, board_modal, journal_modal]:
		m.close_requested.connect(_close_menu)
	title_view = TitleView.new()
	overlay.add_child(title_view)
	title_view.continue_pressed.connect(func():
		QuickStart.set_on(false)
		_continue_game())
	title_view.new_game_pressed.connect(_new_game_with_intro)
	title_view.intro_pressed.connect(_watch_intro)
	title_view.ngplus_pressed.connect(func():
		QuickStart.set_on(false)
		_open_ngplus_setup())
	title_view.quick_pressed.connect(_quick_start)
	title_view.demo_pressed.connect(_demo_start)
	title_view.settings_pressed.connect(_open_settings.bind(true))
	title_view.help_pressed.connect(_open_help.bind(true))
	map_modal = MapModal.new()
	map_modal.size = Vector2(1920, 1080)
	overlay.add_child(map_modal)
	toast_overlay = ToastOverlay.new()
	overlay.add_child(toast_overlay)
	intro_view = IntroView.new()
	overlay.add_child(intro_view)
	intro_view.finished.connect(func(): _pump_dialogue.call_deferred())  # 영상이 도는 동안 미뤄 둔 대화를 잇는다
	opening_seq = OpeningSequence.new()
	overlay.add_child(opening_seq)
	opening_seq.visibility_changed.connect(func():
		if not opening_seq.visible:
			_pump_dialogue.call_deferred())
	traveler = TravelController.new()
	add_child(traveler)
	field.traveler = traveler
	field.covers = [city, map_modal]  # [P4] 거점 화면·지도가 덮으면 들판 리드로우 멈춤
	map_modal.traveler = traveler
	var warm := WarmUp.new()  # 지도·가게·전투에서 곧 쓸 그림을 뒤에서 미리 읽는다
	warm.host = self
	add_child(warm)
	traveler.arrived.connect(_on_arrived)
	traveler.encounter.connect(_on_encounter)
	traveler.stopped.connect(_on_stopped)
	map_modal.travel_requested.connect(_start_travel)
	map_modal.fast_travel_requested.connect(_fast_travel)
	map_modal.free_travel_requested.connect(_start_free_travel)
	traveler.arrived_field.connect(func(_p): _pump_dialogue())
	dash.command.connect(_on_command)
	battle.battle_finished.connect(_on_battle_finished)
	battle.menu_command.connect(_on_command)
	battle.hold = func(): return MainMenuModal.any_open(self)  # 설정·도감을 보는 동안 자동 전투도 기다린다
	GameState.rank_up.connect(func(_r): field.queue_redraw())
	GameState.log_message.connect(_on_toast_log)
	_build_tutorial_panel()
	GameState.stats_changed.connect(_queue_tutorial)
	GameState.dialogue_requested.connect(_pump_dialogue)
	GameState.cutscene_requested.connect(func(clips: Array, once: String): IntroView.cutscene(clips, once))
	Settings.changed.connect(func(_k): _refresh_tutorial())
	_title_screen()


## 전투 중에는 전투 화면이 아래 창 자리까지 전부 쓴다(명령창이 전투 화면 안에 있음)
func _layout_for_battle() -> void:
	var on := battle.visible
	top_box.size = Vector2(TOP.x, 1080.0 if on else TOP.y)
	if dash == null:
		return
	if on:  # 아래 띠는 같은 자리에 두고 카드만 바꾼다
		dash.sink(map_button)
	else:
		dash.rise(map_button)


## 지도는 수시로 부르므로 도시·이동 화면 어디서나 같은 자리(하단 창 오른쪽 끝)에 크게 둔다
func _build_map_button() -> void:
	var ic := Assets.fac_icon("fmap")
	map_button = UiKit.medal("지도 (M)", ic if ic != null else Assets.tex("res://assets/ui/icons/map.png"), 132, 24)
	map_button.position = Vector2(1772, 908)
	map_button.size = Vector2(144, 168)
	map_button.pressed.connect(func(): _on_command("map"))
	overlay.add_child(map_button)


# ================================================================ 범용 메뉴(MainMenuModal 위임)
func _build_menu() -> void:
	MainMenuModal.build_menu(self)


func open_menu(title: String, entries: Array) -> void:
	MainMenuModal.open_menu(self, title, entries)


func _menu_pick(cb: Callable, keep: bool) -> void:
	AudioManager.play_sfx("ui_click")
	if not keep:
		menu.hide()
	cb.call()


func _close_all_modals() -> void:
	MainMenuModal.close_all_modals(self)


func _close_menu() -> void:
	MainMenuModal.close_menu(self)


func _menu_back() -> void:
	MainMenuModal.menu_back(self)


# ================================================================ 시작 화면
var _dev_started := false


## 개발·시험용: 실행 인자 `-- --dev-quest=<퀘스트id>` 가 있으면 시작 화면 없이, 그 퀘스트의 첫 장소에서 수락한 상태로 바로 시작한다(실행기: 퀘스트_바로시험.bat)
func _dev_quick_start() -> bool:
	if _dev_started:
		return false
	var qid := ""
	for a in OS.get_cmdline_user_args():
		if String(a).begins_with("--dev-quest="):
			qid = String(a).substr("--dev-quest=".length())
	if qid == "":
		return false
	_dev_started = true
	var q := {}
	for sq in DataDB.story_quests():
		if String(sq["id"]) == qid:
			q = sq
	if q.is_empty():
		push_warning("dev-quest: 없는 퀘스트 %s" % qid)
		return false
	var cls := String(q.get("hero_bias", "cls_merchant"))
	Settings.data["tutorial"] = false
	GameState.new_game(cls, NewGameSetup.hero_scenario(cls))
	var gs := GameState
	var first := String(q["route"][0])
	gs.rank = maxi(gs.rank, int(q.get("min_rank", 1)))
	gs.money = maxi(gs.money, 1000)
	gs.current_node = first
	gs.current_region = DataDB.region_of_node(first)
	gs.visited_nodes[first] = true
	for k in q.get("avail", {}).get("min_knowledge", {}).keys():
		gs.knowledge_xp[k] = maxi(int(gs.knowledge_xp.get(k, 0)), 999)
	gs.unlock_quest(qid)
	_after_start()
	RouteQueue.start_quest(q)
	return true


## 앞 여정의 화면 상태를 치운다(시작 화면으로 갈 때, 다른 기록을 불러올 때): 남은 대화·발견 창·이야기 시도 기록
func _clear_journey() -> void:
	traveler.stop("reset")
	GameState.dialogue_queue.clear()
	GameState.reveal_queue.clear()
	GameState.credits_due = ""
	if dlg != null:
		dlg.queue_free()
		dlg = null
	for c in overlay.get_children():
		if c is DiscoveryReveal or c is SeaVoyage or c is StationRide:
			c.queue_free()
	RevealFlow.reset()
	StoryFlow.reset(self)
	tut_folded = ""
	map_modal.close()
	camp_view.close()
	fac_state = FacState.CLOSED


func _title_screen() -> void:
	if _dev_quick_start():
		return
	_clear_journey()
	_close_all_modals()
	DemoMode.set_on(false)
	QuickStart.set_on(false)  # 시작 화면의 [이어하기]·회차 기록은 언제나 실제 여정 것
	title_active = true
	AudioManager.play_bgm("title")
	title_view.open()


func _continue_game() -> void:
	if not GameState.load_game():  # 실패하면 새 캐릭터로 시작해 기존 기록을 덮어쓰지 않도록 타이틀에 머문다
		toast_overlay.show_toast("저장된 여정을 불러오지 못했습니다. 파일이 손상되었을 수 있어 기존 기록은 그대로 두었습니다.", "warn")
		return
	_after_start()


## 빠른 테스트: mode 가 "load" 면 시험 저장을 잇고, "ng" 면 시험 회차 기록으로 다음 회차를 고른다
func _quick_start(cls: String, mode: String) -> void:
	QuickStart.set_on(true)
	if mode == "ng":
		_open_ngplus_setup()
		return
	if mode == "load":
		_continue_game()
		if title_active:
			QuickStart.set_on(false)
		return
	QuickStart.begin(cls, mode)
	SideSystems.refresh_bounties()
	_after_start()


## 30분 체험: 정해진 이야기 하나를 처음부터 끝까지 따라간다
func _demo_start() -> void:
	DemoMode.begin()
	SideSystems.refresh_bounties()
	GameState.request_dialogue(DemoMode.opening(), func(_c): TutorialPanel._queue_tutorial(self))  # 여는 이야기가 끝나면 바로 첫 안내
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
	# 새 게임의 안내는 이전 시험에서 읽었어도 처음부터(1번) 다시 들려 준다
	if GameState.tutorial_id != "":
		var seen: Dictionary = Dictionary(Settings.get_value("tutorial_seen")).duplicate()
		for st in TutorialSystem.steps(GameState.tutorial_id):
			seen.erase(String(st.get("id", "")))
		Settings.set_value("tutorial_seen", seen)
	_play_opening()  # 첫 이야기가 먼저, 안내 인물의 첫 마디가 그 뒤
	_after_start()


## 새 게임 첫 장면: 시나리오 전용 오프닝 대화(opening_dialogue)가 있으면 일러스트·NPC 대화로 바로 재생, 없으면 기본 소개
func _play_opening() -> void:
	var gs := GameState
	if gs.scenario_id == "":
		return
	var sc := DataDB.get_row(gs.scenario_id)
	var main_ev := DataDB.get_row(String(sc.get("main", "")))
	var op: Dictionary = main_ev.get("opening_dialogue", {})
	if not op.is_empty() and not Array(op.get("lines", [])).is_empty():
		var d := op.duplicate(true)
		d["bg"] = String(d.get("bg", gs.current_node))
		d["title"] = String(d.get("title", sc.get("name", "")))
		d["key"] = "opening:" + gs.scenario_id
		var goal_note := String(d.get("goal_note", ""))
		if goal_note != "":
			gs.note("【첫 목표】 " + goal_note)
		var pro: Dictionary = main_ev.get("opening_prologue", {})
		var goal_cb := func(_c = null) -> void:
			if goal_note != "" and opening_seq != null:
				var to_node := ""
				var chs0: Array = main_ev.get("chapters", [])
				if not chs0.is_empty() and not chs0[0].get("stages", []).is_empty():
					to_node = String(chs0[0]["stages"][0].get("node", ""))
				if to_node != "" and to_node != gs.current_node:
					opening_seq.show_goal(DataDB.display_name(gs.current_node), DataDB.display_name(to_node), goal_note, _refresh_tutorial, gs.current_node, to_node)
					return
			_refresh_tutorial()
		var talk := func() -> void:
			gs.request_dialogue(d, goal_cb)
		if not pro.is_empty() and opening_seq != null:
			opening_seq.play(pro, talk)
		else:
			d["lines"] = OpeningSequence.DISCLAIMER_LINES + Array(d["lines"])  # 삽화 프롤로그가 없으면 첫 안내를 대화로 보인다
			talk.call()
		return
	var here := DataDB.display_name(gs.current_node)
	var hero := gs.hero_name if gs.hero_name != "" else "나그네"
	var lines := []
	lines.append({"who": "narration", "text": "【%s】" % String(sc.get("name", ""))})
	lines.append_array(OpeningSequence.DISCLAIMER_LINES)
	if main_ev.has("era_note"):
		lines.append({"who": "narration", "text": String(main_ev["era_note"])})
	elif String(sc.get("desc", "")) != "":
		lines.append({"who": "narration", "text": String(sc["desc"])})
	lines.append({"who": "narration", "text": "%s. %s의 이야기가 이곳에서 시작된다." % [here, hero]})
	lines.append({"who": "narration", "text": "봇짐 맨 위에 집에서 챙겨 온 짚신 한 켤레와 낡은 천릭, 호신용 박달 목검이 얹혀 있다. 길을 떠나기 전에 먼저 이것들부터 차려입자 — [배낭]을 열어 눌러 장착하면 된다. 더 쓸 만한 장비는 길에서 벌거나 구해야 한다."})
	var goal := ""
	var chs: Array = main_ev.get("chapters", [])
	if not chs.is_empty() and not chs[0].get("stages", []).is_empty():
		var s0: Dictionary = chs[0]["stages"][0]
		var node := String(s0.get("node", ""))
		var title := String(chs[0].get("title", ""))
		if node == gs.current_node:
			goal = "이곳 %s에서 「%s」의 첫걸음을 뗀다." % [here, title]
		elif node != "":
			goal = "「%s」의 첫걸음은 %s에서 시작된다. [지도]를 열어 그곳으로 가자." % [title, DataDB.display_name(node)]
	if goal != "":
		lines.append({"who": "hero@resolve", "text": goal})
		lines.append({"who": "narration", "text": "【첫 목표】 " + goal})
		gs.note("【첫 목표】 " + goal)
	gs.request_dialogue({"bg": gs.current_node, "cast": ["hero"], "lines": lines,
		"title": String(sc.get("name", "")), "key": "opening:" + gs.scenario_id})


func _after_start() -> void:
	title_active = false
	StoryFlow.reset(self)
	tut_folded = ""  # 앞사람이 접어 둔 안내가 새로 시작한 사람에게 이어지지 않게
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
		gs.note("%s에서 %s의 여정이 시작됩니다. [지도]로 목적지를 정하고, [거점 시설]에서 주막·관아·장터를 이용하세요." % [DataDB.display_name(gs.current_node), gs.hero_name if gs.hero_name != "" else "나그네"])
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
		elif in_battle and battle.visible and dlg == null and not _mg_active():
			if MainMenuModal.any_open(self):
				_close_menu()
			else:
				battle.toggle_menu()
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
	return title_active or in_battle or _mg_active() or dlg != null or camp_open() or (intro_view != null and intro_view.visible) or CreditsRoll.active() or QuestMenu.growth_open()


## 발견·이동 장면이 떠 있거나 차례를 기다리는가. RevealFlow 가 스스로 막히지 않게 _is_modal_blocked 에는 넣지 않는다
func _reveal_waiting() -> bool:
	return RevealFlow.active() or not GameState.reveal_queue.is_empty() or DiscoveryReveal.open_in(self)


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
	if GameState.credits_due != "" and GameState.dialogue_queue.is_empty() and not _is_modal_blocked() and not _reveal_waiting():
		var kind := GameState.credits_due  # 마지막 대화·영상이 모두 끝난 뒤에 튼다
		GameState.credits_due = ""
		CreditsRoll.roll(self, kind, CreditsRoll.snapshot(), _pump_dialogue)
	if DemoMode.finished() and GameState.dialogue_queue.is_empty() and not _is_modal_blocked() and not _reveal_waiting():
		GameState.request_dialogue(DemoMode.ending(), func(choice: String):
			if choice == "home":
				_title_screen())
	RevealFlow.tick(self)
	var lock := _is_modal_blocked()
	if lock != _hud_locked:
		_hud_locked = lock
		dash.set_enabled(not lock)
	dash.set_context(city != null and city.visible, traveler != null and traveler.moving)
	if map_button:
		map_button.visible = dash.visible
		map_button.disabled = lock or (discovery_modal != null and discovery_modal.visible)
	_sync_visit(lock)
	StoryFlow.tick(self, _d)
	TutorialPanel.place(self)
	goal_strip.sync(self, _d)


func _on_command(cmd: String) -> void:
	if cmd == "quit":  # 급할 때 바로 끄기: 어느 화면에서도 메뉴의 [종료] 한 번이면 닫는다
		get_tree().quit()
		return
	if (title_active or _mg_active() or dlg != null) and not (cmd in ["help", "settings"]):
		return
	if in_battle and not (cmd in ["codex", "knowledge", "help", "settings"]):
		return
	if camp_open() and not (cmd in ["help", "settings"]):
		return
	if not title_active and MainMenuModal.showing(self, cmd):  # 이미 열린 창의 단추를 다시 누르면 닫는다
		_close_menu()
		return
	if traveler.moving and not (cmd in ["stop", "ff", "map", "codex", "knowledge", "bag", "help", "settings"]):
		GameState.note("행군 중입니다 — 먼저 정지(Space)하세요.")
		return
	if city != null and city.visible and cmd in Dashboard.CITY_OFF:
		GameState.note("거점 안에서는 탐색만 할 수 있습니다. 쉬려면 주막, 그 밖의 일은 성 밖에서 하세요.")
		return
	if not title_active and not (cmd in ["map", "stop", "ff"]) and MainMenuModal.wide_open(self):
		_close_menu()  # 다른 일을 고르면 떠 있던 넓은 창은 먼저 닫는다
	match cmd:
		"map":
			if map_modal.visible:
				map_modal.close()
				return
			map_modal.open()
			GameState.bump("open_map")
		"help": _open_help()
		"settings": _open_settings()
		"bag":
			_open_bag()
		"equip": _open_equip()
		"codex": _open_codex()
		"camp":
			_open_camp()
		"search":
			field.play_action("search")
			SideSystems.last_report = {}
			SideSystems.search()
			FieldReport.show(overlay, SideSystems.last_report)
		"gather":
			field.play_action("gather")
			SideSystems.last_report = {}
			SideSystems.gather()
			GameState.bump("gather")
			SideSystems.reveal_by_skill("gather")
			FieldReport.show(overlay, SideSystems.last_report)
		"hunt":
			field.play_action("hunt")
			SideSystems.last_report = {}
			SideSystems.reveal_by_skill("hunt")
			var w := SideSystems.hunt_waves()
			if not w.is_empty():
				_begin_battle({"id": "hunt", "name": "사냥", "waves": w, "enemy_scale": TravelSystem.early_enemy_scale(Vector2.INF, "hunt")}, "")
			else:
				FieldReport.show(overlay, SideSystems.last_report)
		"here": _open_facilities()
		"ledger": _open_ledger()
		"event": _open_events()
		"quest": _open_quests()
		"recipes": CraftModalBuilder.open_recipes(self)
		"party": _open_party()
		"knowledge": _open_knowledge()
		"stop": traveler.stop("user")
		"ff":
			traveler.fast_forward = float(Settings.get_value("fast_forward")) if traveler.fast_forward < 1.5 else 1.0
			GameState.note("행군 배속 ×%d" % int(traveler.fast_forward))


# ================================================================ 이동
## by_pass: 지도에서 [고개로 질러가기]를 골랐을 때만 참. 기본은 관도
func _start_travel(dest: String, by_pass: bool = false) -> void:
	var legs := TravelSystem.find_path(GameState.current_node, dest, by_pass)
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
	else:
		_close_menu()  # 떠나온 역참의 시설 상태를 새 고을로 끌고 가지 않는다


## 가려던 곳(또는 [들르기]로 고른 곳)이면 묻지 않고 바로 들어간다. 나가려면 거점 화면의 [성 밖으로]
func _on_arrived(_node_id: String, _is_final: bool) -> void:
	_enter_node()
	_pump_dialogue()


var goal_strip: GoalStrip  ## 지금 할 일 한 줄(고을·걷는 화면 왼쪽 위)
var visit_btn: Button  ## 걷는 화면 왼쪽 위(할 일 줄 아래): 지나는 길의 다음 거점에 들르기
var _visit_id := ""
var _visit_goal := false


func _build_visit_button() -> void:
	visit_btn = UiKit.label("", Assets.fac_icon("gate"))
	visit_btn.position = Vector2(28, 232)
	visit_btn.add_theme_font_size_override("font_size", 24)
	visit_btn.tooltip_text = "누르면 지나가지 않고 그 거점에 들어갑니다. 다시 누르면 취소합니다"
	visit_btn.pressed.connect(func():
		traveler.visit = "" if traveler.visit == _visit_id else _visit_id)
	visit_btn.hide()
	overlay.add_child(visit_btn)


func _sync_visit(lock: bool) -> void:
	if GameState.inside_node:  # 대화 끝에 실려 가거나 안으로 들어갔으면 길을 잇지 않는다
		traveler.talk_pause = false
	if traveler.talk_pause and not lock and GameState.dialogue_queue.is_empty() and not _reveal_waiting() and not menu.visible:
		traveler.continue_march()
	var stop := {} if lock or map_modal.visible else traveler.next_stop()
	visit_btn.visible = not stop.is_empty()
	if stop.is_empty():
		return
	if stop["id"] != _visit_id:
		_visit_id = stop["id"]
		_visit_goal = _visit_id in map_modal.targets_now()
	var on := traveler.visit == _visit_id
	var nm := DataDB.display_name(_visit_id)
	var text := "%s에 들릅니다 · 취소" % nm if on else "%s에 들르기 · %d리 앞%s" % [nm, ceili(float(stop["li"])), " ★할 일" if _visit_goal else ""]
	if visit_btn.text != text:
		visit_btn.text = text
		visit_btn.reset_size()
		UiKit.glow(visit_btn, on)


func _enter_node() -> void:
	GameState.inside_node = true
	EventSystem.play_later()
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
	var pid: String = traveler.pass_now()
	var rule := TravelSystem.early_rule(traveler.pos, traveler.terrain_now) if pid == "" else PassSystem.fight_rule(pid)
	GameState.note("%s 부근에서 적과 조우했습니다!" % DataDB.display_name(near) if pid == "" else "%s 길목을 지키던 무리가 앞을 막아섭니다!" % PassSystem.title(pid))
	_begin_battle({"id": "encounter", "name": "노상 조우" if pid == "" else PassSystem.title(pid), "waves": waves, "resume_travel": true, "pass": pid, "terrain": traveler.terrain_now,
		"enemy_scale": float(rule.get("enemy_scale", 1.0)), "loot_chance": float(rule.get("loot_chance", 0.0))}, "")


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
	MainMenuModal.open_ferry(self)


func _open_fast_travel() -> void:
	MainMenuModal.open_fast_travel(self)


# ================================================================ 배낭·장착·도감·지식
func _open_bag() -> void:
	_close_all_modals()
	grid_modal.open_bag()


func _open_equip() -> void:
	_close_all_modals()
	grid_modal.open_equip()


func _open_codex(tab: String = "") -> void:
	_close_all_modals()
	if tab != "":
		codex_quest_modal.open_codex(tab)
	else:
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
	journal_modal.open_journal()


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


func _open_craft(place: String = "") -> void:
	CraftModalBuilder.open_craft(self, place)


func _craft(card: Dictionary) -> void:
	CraftModalBuilder.craft_item(self, card)


func _craft_go(card: Dictionary) -> void:
	MainMenuModal.craft_go(self, card)


func _craft_done(ok: bool, card: Dictionary) -> void:
	CraftingSystem.craft(card, 1.0 if ok else 0.0)
	_open_craft()


func _open_upgrade() -> void:
	CraftModalBuilder.open_upgrade(self)


func _party_cmd(kind: String, cid: String, arg: String) -> void:
	MainMenuModal.party_cmd(self, kind, cid, arg)


## 거점 파견소 메뉴: 거점 삼기 · 건설/확장 · 파견 현황 · 막사 열기
func _open_outpost(fac: String) -> void:
	QuestMenu._open_outpost(self, fac)


## 거점 성장 연출 시험용(게임 안에서 바로 불러 볼 수 있다)
func _play_growth(from_stage: int, to_stage: int) -> void:
	QuestMenu.play_growth(self, from_stage, to_stage)


func _open_party() -> void:
	_close_all_modals()
	expedition_modal.open()


## 막사창: 객주·주막·병영에서만 연다(동행 편성·해고·파견)
func _open_barracks() -> void:
	if not CompanionSystem.can_use_barracks():
		GameState.note("막사는 객주·주막·병영에서만 열 수 있습니다.")
		return
	_close_all_modals()
	barracks_modal.open()


func _on_toast_log(t: String) -> void:
	MainMenuModal.on_toast_log(self, t)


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



# ================================================================ 대화 (MainMenuModal 위임)
func _pump_dialogue() -> void:
	MainMenuModal.pump_dialogue(self)


func _on_dialogue_done(choice: String, entry: Dictionary) -> void:
	MainMenuModal.on_dialogue_done(self, choice, entry)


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
	MainMenuModal.open_help(self, from_title)


func _show_help(hid: String, from_title := false) -> void:
	MainMenuModal.show_help(self, hid, from_title)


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


