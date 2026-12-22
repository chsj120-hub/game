class_name FacilityMenu
extends RefCounted
## 고을 시설·사람들 메뉴 (Main 에서 분리).


static func _open_facilities(host) -> void:
	host.fac_state = host.FacState.FACILITY_LIST
	var gs = GameState
	gs.counters["open_facilities"] = int(gs.counters.get("open_facilities", 0)) + 1
	host._refresh_tutorial()
	if gs.in_field():  # 들판: 거점 시설 대신 가까운 거점 안내
		var near = host.traveler.nearest_node(gs.field_pos)
		var li = gs.field_pos.distance_to(DataDB.node_pos(near)) / host.traveler.px_per_li()
		host.open_menu("들판", [{"text": "지금은 거점 밖 들판입니다. [탐색]·[채집]·[야영]·[사냥]은 여기서도 할 수 있습니다."},
			{"text": "가까운 거점 %s 로 가기 (%.0f리)" % [DataDB.display_name(near), li], "cb": host._go_nearest_from_field}])
		return
	if gs.inside_node and not host.in_battle:
		host._close_menu()
		host.city.open_city()
		return
	host._open_node_list()


## 사람들과 이야기: 오늘 이 거점에 있는 엑스트라(초상 아이콘) → 고르면 대화(인사 + 귀띔)
static func _open_townsfolk(host) -> void:
	var e = [{"text": "오늘 %s에서 만난 사람들 — 말을 걸면 소문·시세·길을 귀띔해 줍니다(한 번에 20분, 귀띔은 하루 한 번)." % DataDB.display_name(GameState.current_node)}]
	for r in TownsfolkSystem.people_here():
		var role: Dictionary = r
		var done = int(GameState.flags.get("talk:%s:%s" % [GameState.current_node, role["id"]], -1)) == GameState.day()
		e.append({"text": String(role["name"]), "hint": "오늘 이야기 들음" if done else "", "icon": Assets.portrait(TownsfolkSystem.portrait_id(role)),
			"cb": func(): TownsfolkSystem.talk(role)})
	host.open_menu("사람들과 이야기", e)


## 거점 정보·유산·이벤트·화첩 목록(성 밖이면 [거점 진입하기] 포함). 거점 화면의 [유산·이야기] 버튼도 여기로
static func _open_node_list(host) -> void:
	host.fac_state = host.FacState.FACILITY_LIST
	var gs = GameState
	var n = DataDB.get_row(gs.current_node)
	var entries = []
	var intro := "%s [%s] — %s" % [n["name"], n.get("type_label", ""), n.get("note", "")]
	if n.has("anachronism"):
		intro += "\n※ 고증 메모: " + String(n["anachronism"])
	intro += "\n이곳에서 알게 된 유적은 답사해 [답사록]에 적고, 눈에 담은 풍경은 [화첩]에 그립니다. 아직 모르는 곳은 소문·대화로 알아내야 합니다."
	if not gs.inside_node:
		entries.append({"text": "거점 진입하기", "icon": Assets.fac_icon("gate"), "cb": host._enter_node})
	else:
		if not host.city.visible:
			for f in FacilitySystem.facilities_here():
				entries.append({"text": FacilitySystem.name_of(String(f)), "icon": Assets.fac_icon(String(CityView.FAC_ICON.get(String(f), ""))), "cb": host._open_facility.bind(String(f)), "keep": true})
	var hs: Dictionary = HeritageSystem.status_at(gs.current_node)
	for her in Array(hs["open"]) + Array(hs["done"]):
		var st = String(gs.heritage_state.get(her["id"], ""))
		var desig = (" · " + String(her["designation"])) if her.has("designation") else ""
		var mark = "【답사록 작성함】 " if st != "" else "【답사록 작성】 "
		entries.append({"icon": Assets.fac_icon("pagoda"), "text": "%s%s (%d등급 · %s%s)" % [mark, her["name"], int(her["tier"]), HeritageSystem.reward_type_label(HeritageSystem.reward_type(her)), desig],
			"hint": ("전설 퀘스트 필요" if st == "" and HeritageSystem.lore_lock(String(her["id"])) != "" else {"": "답사 가능", "pending": "답사함 · 유물을 관아·향교에 보고하거나 쓸 곳을 정하세요"}.get(st, "답사 완료")),
			"cb": host._heritage_node.bind(String(her["id"])), "keep": true})
	if int(hs["hidden"]) > 0:
		entries.append({"icon": Assets.act_icon("unknown"), "text": "？ 아직 드러나지 않은 유적 %d곳" % int(hs["hidden"]),
			"hint": "주막 소문을 듣거나 학문 지식을 쌓거나 퀘스트를 따라가면 알게 됩니다", "disabled": true, "cb": func(): pass})
	for a in EventSystem.actionable_here():
		if gs.inside_node and story_fac(a) != "":
			continue  # 이 이야기는 해당 시설 사람(관아·주막·절…)에게 가서 듣는다
		entries.append(_story_card(a, host))
	for pq in RouteQueue.place_offers():
		var plock := RouteQueue.lock_reason(pq)
		entries.append({"icon": Assets.act_icon("party"), "text": "【동료 영입】 %s" %String(pq["name"]).replace("동료 영입: ", ""), "hint": plock if plock != "" else "이곳 사람에게 말을 걸어 시작합니다",
			"disabled": plock != "", "cb": func(): GameState.request_dialogue(RouteQueue.offer_scene(pq), func(choice: String):
				if choice == "accept":
					RouteQueue.start_quest(pq))})
	for pm in RouteQueue.pending_minigames():
		var qid = String(pm["qid"])
		var mg = String(pm["mg"])
		entries.append({"icon": Assets.act_icon("attack"), "text": "【현장 겨루기】 %s" %String(pm["label"]),
			"hint": "%s (+%d냥)" % [DataDB.minigame(mg).get("name", mg), int(pm["bonus_money"])],
			"cb": func(): host._play_field_mg(mg, func(ok): RouteQueue.claim_step_minigame(qid, ok))})
	for hw in SideSystems.hwacheop_available():
		entries.append({"icon": Assets.ui_icon("map"), "text": "【화첩】 「%s」 그려 남기기" % hw["scene"]["title"],
			"hint": "종이·물감 %d냥 · %d시간 (%s)" % [SideSystems.HW_COST, SideSystems.HW_MINUTES / 60, hw["scene"]["painter"]], "cb": func(): snapshot(host, hw)})
	open_cards(host, "답사록 · 화첩 — %s" % n["name"], entries, intro)


## 객주의 [상단 계약·소문]: 송상·만상·내상이 맡긴 납품 계약. 장부 대신 객주에게 직접 묻고 건넨다
static func _open_rivals(host) -> void:
	MarketEventSystem.ensure_cycle()
	var gs = GameState
	var cards := []
	var contracts: Dictionary = gs.rival_state.get("contracts", {})
	for rid in contracts.keys():
		var c: Dictionary = contracts[rid]
		var iid := String(c.get("item_id", ""))
		var qty := int(c.get("qty", 1))
		var nd := String(c.get("node", ""))
		var done := bool(c.get("done", false))
		var base := float(DataDB.get_row(iid).get("base_price", 20))
		var pay := maxi(20, int(round(base * qty * float(c.get("reward_mult", 1.6)))))
		var here: bool = gs.current_node == nd
		var have: bool = gs.has_item(iid, qty)
		var hint := "완료" if done else ("납품처: %s · 보상 %d냥·명성 +%d" % [DataDB.display_name(nd), pay, int(c.get("rep_bonus", 120))])
		if not done and here and have:
			hint = "▶ 지금 납품한다 (+%d냥)" % pay
		var rname := String(c.get("name", rid))
		gs.add_hint("상단 소문", "%s이(가) %s ×%d를 구한다. %s에 가져가면 %d냥을 쳐 준다고 한다" % [rname, DataDB.display_name(iid), qty, DataDB.display_name(nd), pay], gs.current_node)
		cards.append({"icon": Assets.any_icon(iid), "text": "%s\n%s ×%d (보유 %d)" % [rname, DataDB.display_name(iid), qty, gs.count(iid)], "hint": hint,
			"disabled": done or not (here and have), "keep": true,
			"cb": func():
				var err := MarketEventSystem.fulfill_rival(String(rid))
				if err != "":
					gs.note(err)
				_open_rivals(host)})
	if cards.is_empty():
		cards.append({"text": "지금은 들어온 계약이 없다", "hint": "장이 한 바퀴 돌면 새 계약이 들어옵니다", "disabled": true, "cb": func(): pass})
	open_cards(host, "객주 — 상단 계약·소문", cards, "송상·만상·내상 세 상단이 객주에 맡긴 납품 계약입니다. 들은 소문은 [퀘스트 → 단서]에 적어 둡니다.")


## 이야기 카드. 맡기 전에는 이름·내용·장소를 드러내지 않고 "말을 걸어 본다"만 보인다. 들은 내용은 퀘스트 장부에 남는다
static func _story_card(a: Dictionary, host) -> Dictionary:
	var blocked: bool = String(a["block"]) != ""
	if a.get("offer", false):
		var who := String(a.get("stage", {}).get("who", "")).split(":")
		var nm: String = who[-1] if who.size() >= 3 else "이곳 사람"
		return {"icon": Assets.act_icon("unknown") if blocked else Assets.ui_icon("quest"), "text": ("？ 이야기가 있는 듯한 %s" % nm) if blocked else "%s에게 말을 걸어 본다" % nm,
			"hint": String(a["block"]) if blocked else "무슨 이야기를 들려줄지는 들어 봐야 안다", "disabled": blocked, "cb": host._event_stage.bind(String(a["eid"]))}
	return {"icon": Assets.ui_icon("quest"), "text": "【진행 중】 %s" % EventSystem.definition(a["eid"]).get("name", ""),
		"hint": String(a["block"]) if blocked else "이어서 이야기한다 (들은 내용은 퀘스트 장부에서 다시 본다)", "disabled": blocked, "cb": host._event_stage.bind(String(a["eid"]))}


## 이야기를 내놓는 인물의 역할 → 그 사람이 있는 시설
const STORY_ROLE_FAC := {"official": ["gwana"], "innkeeper": ["jumak", "restaurant"], "merchant": ["gaekju", "market", "market5"],
	"monk": ["temple"], "scholar": ["hyanggyo", "bookstore"], "soldier": ["checkpoint", "drill", "yeokcham"], "fisher": ["ferry"]}


## 지금 거점에서 이 이야기를 들려줄 시설("" = 특정 시설 없음 → 유산·이야기 목록에 둔다)
static func story_fac(a: Dictionary) -> String:
	var parts := String(a.get("stage", {}).get("who", "")).split(":")
	if parts.size() < 2 or parts[0] != "npc":
		return ""
	var here := FacilitySystem.facilities_here()
	for f in STORY_ROLE_FAC.get(parts[1], []):
		if f in here:
			return String(f)
	for f in ["gwana", "jumak", "market", "market5", "gaekju"]:  # 맞는 시설이 없으면 고을의 중심 시설에서
		if f in here:
			return String(f)
	return ""


## 시설의 [대화하기]: 그 시설 사람이 들려주는 이야기(새 이야기·진행 중)와 사람들과의 대화
static func _open_talk(host, fac: String) -> void:
	var cards := []
	for ev in EventSystem.actionable_here():
		if story_fac(ev) == fac:
			cards.append(_story_card(ev, host))
	for r in TownsfolkSystem.people_at(fac):
		var role: Dictionary = r
		var done = int(GameState.flags.get("talk:%s:%s" % [GameState.current_node, role["id"]], -1)) == GameState.day()
		cards.append({"text": String(role["name"]), "hint": "오늘 이야기 들음 — 소문·시세·길 귀띔" if done else "말을 걸면 소문·시세·길을 귀띔해 줍니다",
			"icon": Assets.portrait(TownsfolkSystem.portrait_id(role)), "cb": func(): TownsfolkSystem.talk(role)})
	open_cards(host, "%s — 대화하기" % FacilitySystem.name_of(fac), cards, "이곳 사람들과 이야기를 나눕니다.")


static func _talk_count(fac: String) -> int:
	var c := TownsfolkSystem.people_at(fac).size()
	for ev in EventSystem.actionable_here():
		if story_fac(ev) == fac:
			c += 1
	return c


## 화첩 기록: 이 장면을 처음 남길 때만 큰 발견 연출, 반복 기록은 알림만
static func snapshot(host, entry: Dictionary) -> void:
	var gs = GameState
	var sc: Dictionary = entry["scene"]
	var sid := String(sc.get("id", ""))
	var first: bool = gs.hwacheop.keys().filter(func(k): return String(k) == sid or String(k).begins_with(sid + "@")).is_empty()
	if not SideSystems.take_snapshot(entry):
		return
	if not first:
		return
	var r: Dictionary = SideSystems._sd().get("hwacheop", {}).get("reward", {})
	var lines := ["화첩에 새 장면이 남았습니다 — %s" % String(sc.get("painter", ""))]
	var gain := []
	for k in r.get("knowledge_xp", {}).keys():
		gain.append("%s 경험 +%d" % [DataDB.classes_doc.get("knowledge", {}).get("names", {}).get(k, k), int(r["knowledge_xp"][k])])
	if int(r.get("reputation", 0)) > 0:
		gain.append("명성 +%d" % int(r["reputation"]))
	if not gain.is_empty():
		lines.append(" · ".join(gain))
	DiscoveryReveal.show_reveal(host, "화첩 새 장면", "「%s」" % String(sc.get("title", sid)),
		DiscoveryReveal.first_texture(["res://assets/codex/hwacheop/%s.png" % sid]), lines)


static func _open_facility(host, fac: String) -> void:
	host.fac_state = host.FacState.FACILITY
	host.fac_current = fac
	GameState.counters["open_facilities"] = int(GameState.counters.get("open_facilities", 0)) + 1  # 시설을 열어 본 적 있음(튜토리얼)
	host._refresh_tutorial.call_deferred()
	host.city.select(fac)  # 배경·사람을 시설 것으로
	var cards = []
	var tc := _talk_count(fac)
	if tc > 0:  # 이야기와 사람들은 시설 안에서 [대화하기]로 만난다
		cards.append({"text": "대화하기", "hint": "이야기·사람 %d" % tc, "icon": Assets.act_icon("party"), "cb": func(): _open_talk(host, fac)})
	for a in FacilitySystem.actions(fac):
		cards.append({"text": a["text"], "hint": a.get("hint", ""), "disabled": a.get("disabled", false), "icon": action_icon(fac, String(a["id"])),
			"cb": host._facility_action.bind(fac, String(a["id"]))})
	open_cards(host, "%s · %s" % [DataDB.display_name(GameState.current_node), FacilitySystem.name_of(fac)], cards, (OutpostSystem.building_desc() + "\n【그간 소식】 " + HomesteadLife.news_line()) if fac == "homestead" else String(FacilitySystem.DESC.get(fac, "")))


## 행동 아이콘: 행동 id → 그림 (없으면 시설 그림, 그것도 없으면 물음표)
const ACTION_ICONS := {
	"shop": "fac:shop", "sell": "fac:market", "trade": "ui:ledger", "quest_board": "ui:quest", "bounty_board": "fac:police",
	"inn": "act:sleep", "rumor": "act:search", "save": "ui:codex", "load": "ui:codex", "craft": "ui:craft", "upgrade": "fac:forge",
	"barracks": "act:party", "outpost": "ui:expedition", "give_gift": "act:gift", "city_perform": "act:perform", "promote": "fac:palace",
	"heritage_pending": "fac:pagoda", "gwana_doc": "ui:quest", "takbon": "fac:books", "seasonal": "act:special", "retire_cycle": "fac:gate",
	"caravan_upgrade": "ui:compass", "caravan_rivals": "ui:ledger","branch_setup": "fac:shop", "invest": "ui:ledger", "temple_rest": "act:rest", "blessing": "fac:pagoda",
	"haewon": "act:meditate", "swap_horse": "act:rest", "fast_travel": "ui:map", "stash": "ui:ledger", "depot": "ui:expedition", "home_trace": "act:search", "showcase": "fac:pagoda", "market_buy": "fac:market", "bath": "act:rest", "hwacheop": "ui:map",
	"ferry": "ui:compass", "cure_all": "fac:yakbang", "drill": "fac:police", "drill_joint": "fac:police", "investigate": "act:search",
	"palace_audience": "fac:palace", "palace_pray": "act:meditate", "gyujanggak_study": "fac:books", "gyujanggak_appraise": "act:search",
	"open_codex": "ui:codex", "podocheong_drill": "fac:police", "podocheong_pardon": "fac:police", "merchant_rates": "ui:ledger",
	"merchant_dividend": "ui:ledger", "observatory_watch": "ui:compass", "pavilion_banquet": "act:rest", "monument_pilgrim": "act:meditate",
	"view_illust": "act:search",
	"hazard_fight": "act:attack", "checkpoint_info": "fac:gate", "hyanggyo_study": "fac:books", "temple_study": "fac:pagoda", "shrine_meditate": "act:meditate",
}


static func action_icon(fac: String, aid: String) -> Texture2D:
	var key := String(ACTION_ICONS.get(aid, ""))
	if key == "" and aid.begins_with("read:"):
		key = "fac:books"
	if key == "" and aid.begins_with("rematch:"):
		key = "act:attack"
	var t: Texture2D = null
	if key != "":
		var p := key.split(":")
		match p[0]:
			"fac": t = Assets.fac_icon(p[1])
			"ui": t = Assets.ui_icon(p[1])
			"act": t = Assets.act_icon(p[1])
	if t == null:
		t = Assets.fac_icon(String(CityView.FAC_ICON.get(fac, "")))
	return t if t != null else Assets.act_icon("unknown")


## 행동 카드 격자 (3열). entries = [{text, hint, disabled, icon, cb}]. 못 쓰는 카드는 회색 + 사유
static func open_cards(host, title: String, entries: Array, intro := "") -> void:
	open_menu_shell(host, title, intro)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for e in entries:
		var b := Button.new()
		var hint := String(e.get("hint", ""))
		b.text = String(e["text"]) + ("" if hint == "" else "\n" + hint)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.clip_text = false
		b.custom_minimum_size = Vector2(300, 190)
		b.add_theme_font_size_override("font_size", 21)
		b.theme_type_variation = "TileButton"
		var ic: Texture2D = e.get("icon")
		if ic:
			b.icon = ic
			b.expand_icon = true
			b.add_theme_constant_override("icon_max_width", 64)
			b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		var off: bool = e.get("disabled", false)
		b.disabled = off
		if off:
			b.modulate = Color(0.62, 0.62, 0.62)
		b.pressed.connect(host._menu_pick.bind(e["cb"], e.get("keep", false)))
		grid.add_child(b)
	host.menu_list.add_child(grid)
	if entries.is_empty():
		host.menu_list.add_child(Label.new())


## 빈 메뉴 틀만 열기(제목 + 비우기)
static func open_menu_shell(host, title: String, intro := "") -> void:
	host.open_menu(title, [{"text": (intro + "\n" if intro != "" else "") + "하고 싶은 일을 고르세요. 회색 카드는 지금은 할 수 없는 일입니다."}])


## 거점 보관함: 맡기기(무게 제한 없음, 착용품 제외) / 꺼내기
static func _open_home_chat(host) -> void:
	var cards := []
	for cid in HomesteadLife.chat_candidates():
		var c := String(cid)
		var done := HomesteadLife.chatted_today(c)
		cards.append({"text": DataDB.display_name(c), "hint": "오늘 나눴습니다" if done else "친밀도 %d · 안부 나누기" % CompanionSystem.bond_of(c), "disabled": done,
			"icon": Assets.act_icon("party"), "cb": func():
				var e := HomesteadLife.chat(c)
				if e != "":
					GameState.note(e)
				_open_home_chat(host)})
	cards.append({"text": "← 거점 건물", "cb": host._open_facility.bind("homestead"), "keep": true})
	open_cards(host, "동료 안부 · 거점 건물", cards, "하루에 한 번, 동료마다 짧은 이야기를 나눕니다. 친밀도 구간(낯섦·익숙·집안)에 따라 말투가 달라집니다.")


static func _open_stash(host) -> void:
	var gs = GameState
	OutpostSystem.stash_age()
	var e := [{"text": "보관함 %d/%d종 — 맡기면 짐 무게에서 빠집니다. 상하는 음식은 맡겨 둔 날수만큼 신선도가 줄어 0이 되면 버려집니다." % [gs.stash.size(), OutpostSystem.stash_capacity()]}]
	e.append({"text": "← 거점 건물", "cb": host._open_facility.bind("homestead"), "keep": true})
	var ids: Array = gs.stash.keys()
	ids.sort()
	for id in ids:
		var fr := "" if not gs.stash_fresh.has(id) else " (신선도 %d%%)" % int(round(float(gs.stash_fresh[id].get("fresh", 100.0))))
		e.append({"text": "꺼내기 ▸ %s ×%d%s" % [DataDB.display_name(String(id)), int(gs.stash[id]), fr], "cb": _stash_do.bind(host, "take", String(id)), "keep": true})
	var mine: Array = gs.inventory.keys()
	mine.sort()
	for id in mine:
		var n := OutpostSystem.stashable(String(id))
		if n > 0:
			e.append({"text": "맡기기 ▸ %s ×%d" % [DataDB.display_name(String(id)), n], "cb": _stash_do.bind(host, "put", String(id)), "keep": true})
	host.open_menu("보관함 — " + OutpostSystem.building_name(), e)


static func _stash_do(host, kind: String, id: String) -> void:
	var err: String = OutpostSystem.stash_put(id, 9999) if kind == "put" else OutpostSystem.stash_take(id, 9999)
	if err != "":
		GameState.note(err)
	_open_stash(host)


## 택배 창고: 이전 회차에 남긴 장비·가보를 택배비·날짜를 내고 받아온다
static func _open_depot(host) -> void:
	var gs = GameState
	var e := [{"text": "이전 회차에서 남긴 장비·가보입니다. 부치면 택배비를 내고 며칠 뒤 이 거점으로 도착합니다(등급이 높을수록 비싸고 오래 걸립니다). 재료·음식은 남지 않습니다. 주문 %d/%d건" % [HomesteadDepot.parcels().size(), HomesteadDepot.MAX_PENDING]}]
	e.append({"text": "← 거점 건물", "cb": host._open_facility.bind("homestead"), "keep": true})
	var arr := HomesteadDepot.arrived().size()
	if arr > 0:
		e.append({"text": "★ 도착한 택배 %d건 받기" % arr, "cb": func():
			HomesteadDepot.collect()
			_open_depot(host), "keep": true})
	for p in HomesteadDepot.parcels():
		var left := int(p.get("due", 0)) - gs.day()
		if left > 0:
			e.append({"text": "배송 중 ▸ %s (%d일 남음)" % [DataDB.display_name(String(p["id"])), left]})
	var ids: Array = HomesteadDepot.depot().keys()
	ids.sort()
	for id in ids:
		var sid := String(id)
		e.append({"text": "부치기 ▸ %s ×%d" % [DataDB.display_name(sid), int(HomesteadDepot.depot()[sid].get("qty", 1))],
			"hint": "%d냥 · %d일" % [HomesteadDepot.fee_of(sid), HomesteadDepot.days_of(sid)], "icon": Assets.any_icon(sid),
			"cb": func():
				var err := HomesteadDepot.order(sid)
				if err != "":
					GameState.note(err)
				_open_depot(host), "keep": true})
	host.open_menu("택배 창고 — " + OutpostSystem.building_name(), e)


## 거점 진열실: 답사로 얻은 유물을 올린다(3점마다 명성)
static func _open_showcase(host) -> void:
	var gs = GameState
	var e := [{"text": "진열실 %d/%d점 — 답사로 얻은 《답사록》을 올립니다(가방에서 빠지며, 도감·업적에는 영향 없음). 3점째마다 소문이 퍼져 명성을 얻고, 건물이 커지면 칸이 늘어납니다." % [gs.showcase.size(), OutpostSystem.showcase_slots()]}]
	e.append({"text": "← 거점 건물", "cb": host._open_facility.bind("homestead"), "keep": true})
	for id in gs.showcase:
		e.append({"text": "거두기 ▸ %s" % DataDB.display_name(String(id)), "cb": _showcase_do.bind(host, "take", String(id)), "keep": true})
	for id in OutpostSystem.showcase_candidates():
		e.append({"text": "진열 ▸ %s" % DataDB.display_name(String(id)), "cb": _showcase_do.bind(host, "put", String(id)), "keep": true})
	host.open_menu("진열실 — " + OutpostSystem.building_name(), e)


static func _showcase_do(host, kind: String, id: String) -> void:
	var err: String = OutpostSystem.showcase_put(id) if kind == "put" else OutpostSystem.showcase_take(id)
	if err != "":
		GameState.note(err)
	_open_showcase(host)


static func _facility_action(host, fac: String, aid: String) -> void:
	host.fac_state = host.FacState.ACTION
	var gs = GameState
	var err = ""
	if aid.begins_with("read:"):
		err = FacilitySystem.read_book(aid.substr(5))
	elif aid.begins_with("rematch:"):
		host._start_rematch(aid.substr(8))
		return
	else:
		match aid:
			"promote": gs.promote()
			"heritage_pending": host._open_pending(fac)
			"gwana_doc":
				var q = FacilitySystem.gwana_doc_quest()
				if not q.is_empty():
					RouteQueue.start_quest(q)
			"quest_board": host._open_quest_board(fac)
			"caravan_rivals": _open_rivals(host)
			"caravan_upgrade":
				err = TradeSystem.upgrade_caravan()
				if err == "":
					host._open_facility(fac)
			"branch_setup":
				err = TradeSystem.setup_branch()
				if err == "":
					host._open_facility(fac)
			"retire_cycle": host._open_retire_cycle()
			"bounty_board": host._open_bounties()
			"takbon": host._do_takbon()
			"seasonal": err = SideSystems.do_seasonal()
			"inn":
				err = SurvivalSystem.inn_rest()
				if err == "":
					AudioManager.play_sfx("camp_fire")
			"rumor": err = HiddenSystem.hear_rumor()
			"save": gs.save_game()
			"load":
				gs.load_game()
			"craft": host._open_craft("jumak" if fac == "homestead" else fac)
			"stash": _open_stash(host)
			"depot": _open_depot(host)
			"home_trace":
				err = HomesteadDepot.trace_visit()
				if err == "":
					host._open_facility(fac)
			"showcase": _open_showcase(host)
			"market_buy": host._open_shop("market")
			"upgrade": host._open_upgrade()
			"barracks": host._open_barracks()
			"home_chat": _open_home_chat(host)
			"home_report":
				err = HomesteadLife.report()
				if err == "":
					host._open_facility(fac)
			"outpost": host._open_outpost(fac)
			"drill_joint": err = FacilitySystem.drill_joint()
			"trade": host._open_trade()
			"shop": host._open_shop("jumak" if fac == "homestead" else fac)
			"sell": host._open_sell("market" if fac == "homestead" else fac)
			"invest": TradeSystem.invest_town()
			"cure_all": gs.cure_field(gs.diseases())
			"swap_horse": err = FacilitySystem.swap_horse()
			"fast_travel": host._open_fast_travel()
			"temple_rest":
				err = SurvivalSystem.temple_rest()
				if err == "":
					AudioManager.play_sfx("camp_fire")
			"blessing": err = FacilitySystem.blessing()
			"haewon": host._play_field_mg("mg_bell", func(ok): FacilitySystem.haewon_done(ok))
			"bath": err = SurvivalSystem.spring_bath()
			"hyanggyo_study": err = FacilitySystem.hyanggyo_study()
			"temple_study": err = FacilitySystem.temple_study()
			"shrine_meditate": err = FacilitySystem.shrine_meditate()
			"give_gift": host._open_gift_menu(false)
			"city_perform":
				var perf_mg = "mg_jeonggan" if (gs.learned_skills.size() % 2 == 0) else "mg_tightrope"
				host._play_field_mg(perf_mg, func(ok): FacilitySystem.city_perform_done(ok))
			"checkpoint_info": pass
			"drill": err = FacilitySystem.drill()
			"hwacheop":
				var av = SideSystems.hwacheop_available()
				if av.is_empty():
					err = "지금 기록할 장면이 없습니다"
				else:
					snapshot(host, av[0])
			"investigate":
				var target = ""
				for h in HeritageSystem.status_at(gs.current_node)["open"]:  # 알려졌고 아직 답사하지 않은 첫 유산
					if not gs.heritage_state.has(h["id"]):
						target = String(h["id"])
						break
				if target == "":
					err = "조사할 유적이 없습니다(모두 답사함)"
				else:
					host._heritage_node(target)
			"ferry": host._open_ferry()
			"hazard_fight":
				var w = TravelSystem.roll_encounter("mountain", gs.current_node)
				if not w.is_empty():
					host._begin_battle({"id": "hazard", "name": "고개 돌파", "waves": w}, "")
	if err != "":
		gs.note(err)
