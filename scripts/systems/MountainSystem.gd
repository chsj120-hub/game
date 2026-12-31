class_name MountainSystem
extends RefCounted
## 큰 산 답사(34_mountains.json): 능선 길과 정상 길. 이야기로 온 사람의 길은 건드리지 않는다.
## 갈림길마다 두 길 가운데 하나를 고르고, 맞는 채비가 있으면 쉬워진다. 정해진 수보다 많이 헛디디면 되돌아온다.
## 첫 등정의 상은 산마다 한 번. 약초는 다시 올라도 얻지만 며칠 쉬어야 한다.

const REST_DAYS := 5
const DAY_COIN := [28, 43, 90, 163, 216]

static var _run := {}  ## 지금 오르는 중인 기록(저장하지 않는다): {mt, route, i, miss, fought}


## 새 게임·불러오기 때 오르던 기록을 버린다
static func reset() -> void:
	_run = {}


static func doc() -> Dictionary:
	return DataDB.docs.get("34_mountains.json", {})


static func at(nid: String) -> Dictionary:
	for m in doc().get("mountains", []):
		if nid in m["starts"]:
			return m
	return {}


static func row(id: String) -> Dictionary:
	for m in doc().get("mountains", []):
		if String(m["id"]) == id:
			return m
	return {}


static func story_done(m: Dictionary) -> bool:
	return m["stories"].any(func(s): return s in GameState.completed_quests or String(GameState.events_state.get(s, {}).get("status", "")) == "done")


## 갖춘 채비
static func has_prep(m: Dictionary, key: String) -> bool:
	var gs := GameState
	match key:
		"food": return not gs.food_buff.is_empty()
		"shoes": return String(gs.equipped.get("shoes", "")) != ""
		"guide": return gs.party.any(func(c): return String(CompanionSystem.job_of(String(c)).get("id", "")) in ["guide", "stamina", "seer"])
		"help": return story_done(m)
		"know": return int(gs.party_knowledge().get("nong", 0)) >= 2
	return false


static func bad_weather() -> bool:
	return GameState.weather in ["rain", "snow", "storm", "fog"]


## 갈림길 하나의 성공률
static func chance(m: Dictionary, route: String, ease: String) -> float:
	var r: Dictionary = m["routes"][route]
	return clampf(float(r["base"]) + (float(r["ease"]) if has_prep(m, ease) else 0.0) - (0.1 if bad_weather() else 0.0), 0.05, 0.95)


static func lock(m: Dictionary, route: String) -> String:
	var last: int = GameState.flags.get("climbs", {}).get(String(m["id"]) + ":day", -99)
	if GameState.day() - last < REST_DAYS:
		return "%d일 뒤 다시 오를 수 있습니다" % (REST_DAYS - (GameState.day() - last))
	if GameState.fatigue >= 70.0:
		return "너무 지쳐 산에 오를 수 없습니다"
	if route == "summit" and not story_done(m):
		return "이 산의 이야기를 하나 마치면 길을 알려 줍니다"
	return ""


static func climbed(m: Dictionary, route: String) -> bool:
	return GameState.flags.get("climbs", {}).has(String(m["id"]) + ":" + route)


static func menu_action() -> Array:
	var m := at(GameState.current_node)
	return [] if m.is_empty() else [{"id": "climb", "text": "%s 오르기" % m["name"], "hint": "능선 길 · 정상 길 · 채비를 갖추면 쉬워집니다"}]


static func open(host, fac: String) -> void:
	var m := at(GameState.current_node)
	var names: Dictionary = doc()["preps"]
	var have := PackedStringArray()
	var lack := PackedStringArray()
	for k in names:
		(have if has_prep(m, k) else lack).append(String(names[k]))
	var list := [{"text": "갖춘 채비: %s\n모자란 채비: %s%s\n갈림길에서 두 번 헛디디면 되돌아옵니다." % ["없음" if have.is_empty() else ", ".join(have), "없음" if lack.is_empty() else ", ".join(lack), "\n날씨가 궂어 모든 갈림길이 조금 더 어렵습니다." if bad_weather() else ""]}]
	for r in ["ridge", "summit"]:
		var why := lock(m, r)
		var rt: Dictionary = m["routes"][r]
		var t := "%s · 갈림길 %d번%s%s" % [rt["name"], rt["forks"].size(), " · 싸움 1번 · 권장 신분 %d" % int(m["tier"]) if rt.has("fight") else "", " · 올라 본 길" if climbed(m, r) else ""]
		list.append({"text": t + ("" if why == "" else "\n" + why), "disabled": why != "", "cb": start.bind(host, String(m["id"]), r)})
	list.append({"text": "← 돌아가기", "cb": host._open_facility.bind(fac), "keep": true})
	host.open_menu("%s 오르기" % m["name"], list)


static func start(host, mid: String, route: String) -> void:
	if lock(row(mid), route) != "":
		return
	_run = {"mt": mid, "route": route, "i": 0, "miss": 0, "fought": false}
	var c: Dictionary = GameState.flags.get("climbs", {})
	c[mid + ":day"] = GameState.day()
	GameState.flags["climbs"] = c
	GameState.note("%s %s에 올랐습니다." % [row(mid)["name"], row(mid)["routes"][route]["name"]])
	_fork(host, [])


static func _line(t: String) -> Dictionary:
	return {"who": "narration", "role_type": "narration", "text": t, "emotion": "neutral"}


static func _ask(m: Dictionary, lines: Array, choices: Array, cb: Callable) -> void:
	var d := {"bg": String(m["bg"]), "cast": ["hero"], "title": "%s · %s" % [m["name"], m["routes"][_run["route"]]["name"]], "lines": lines}
	if not choices.is_empty():
		d["choices"] = choices
	GameState.request_dialogue(d, cb)


static func _fork(host, before: Array) -> void:
	var m := row(_run["mt"])
	var rt: Dictionary = m["routes"][_run["route"]]
	var i := int(_run["i"])
	var fight: Dictionary = rt.get("fight", {})
	if not fight.is_empty() and not _run["fought"] and i == int(fight["after"]):
		_run["fought"] = true
		var rule := TravelSystem.tier_rule(int(m["tier"]), "mountain")
		_ask(m, before + [_line(String(fight["text"]))], [], func(_c): host._begin_battle({"id": "climb", "name": String(fight["name"]), "waves": fight["waves"],
			"terrain": "mountain", "climb": true, "enemy_scale": float(rule.get("enemy_scale", 1.0))}, ""))
		return
	if i >= rt["forks"].size():
		_finish(m, rt, before)
		return
	var fork: Dictionary = rt["forks"][i]
	var names: Dictionary = doc()["preps"]
	var cs := []
	for k in fork["choices"].size():
		var o: Dictionary = fork["choices"][k]
		var ease := String(o["ease"])
		cs.append({"id": str(k), "text": "%s (%s %s · %d%%)" % [o["text"], names[ease], "있음" if has_prep(m, ease) else "없음", roundi(chance(m, _run["route"], ease) * 100)]})
	cs.append({"id": "back", "text": "오늘은 여기서 내려간다"})
	_ask(m, before + [_line(String(fork["text"]))], cs, _picked.bind(host))


static func _picked(choice: String, host) -> void:
	var gs := GameState
	var m := row(_run.get("mt", ""))
	if m.is_empty():
		return
	if not choice.is_valid_int():
		gs.note("%s에서 내려왔습니다." % m["name"])
		_run = {}
		return
	var rt: Dictionary = m["routes"][_run["route"]]
	var o: Dictionary = rt["forks"][_run["i"]]["choices"][int(choice)]
	gs.advance_minutes(int(rt["minutes"]))
	gs.fatigue = minf(95.0, gs.fatigue + 5.0)
	var ok: bool = gs.rng.randf() < chance(m, _run["route"], String(o["ease"]))
	_run["i"] = int(_run["i"]) + 1
	if not ok:
		_run["miss"] = int(_run["miss"]) + 1
		gs.fatigue = minf(95.0, gs.fatigue + 6.0)
		gs.hp = maxf(1.0, gs.hp - gs.hp_max() * 0.08)
	gs.stats_changed.emit()
	var said := [_line(String(o["ok"] if ok else o["bad"]))]
	if int(_run["miss"]) > int(rt["rest"]):
		_ask(m, said + [_line("더 오르면 돌아갈 힘이 남지 않는다. 산은 내일도 그 자리에 있다. 발길을 돌렸다.")], [], func(_c): pass)
		gs.note("%s에서 되돌아왔습니다. 며칠 쉬며 모자란 채비를 갖추면 다시 오를 수 있습니다." % m["name"])
		_run = {}
		return
	_fork(host, said)


## 산에서 벌인 싸움이 끝난 뒤(BattleFlow)
static func after_fight(host, won: bool) -> void:
	if _run.is_empty():
		return
	if won:
		_fork(host, [_line(String(row(_run["mt"])["routes"][_run["route"]]["fight"]["won"]))])
	else:
		GameState.note("%s 정상을 앞두고 물러났습니다." % row(_run["mt"])["name"])
		_run = {}


static func _finish(m: Dictionary, rt: Dictionary, before: Array) -> void:
	var gs := GameState
	var route := String(_run["route"])
	var first := not climbed(m, route)
	_run["done"] = true
	_ask(m, before + [_line(String(rt["end"]))], [], func(_c): pass)
	_run = {}
	for h in rt.get("herbs", {}).keys():
		gs.add_item(String(h), int(rt["herbs"][h]))
		gs.note("산에서 얻음: %s ×%d" % [DataDB.display_name(String(h)), int(rt["herbs"][h])])
	var c: Dictionary = gs.flags.get("climbs", {})
	c[String(m["id"]) + ":" + route] = gs.day()
	gs.flags["climbs"] = c
	if not first:
		return
	var t := int(m["tier"])
	if route == "ridge":
		gs.note("%s 능선에 처음 올랐습니다 — 명성 +%d" % [m["name"], gs.add_reputation(int(Balance.quest_reward(t, "exploration", "rep") * 0.2), String(m["region"]))])
		return
	var coin := int(DAY_COIN[t - 1] * 1.2)
	gs.add_money(coin)
	var rep: int = gs.add_reputation(int(Balance.quest_reward(t, "exploration", "rep") * 0.5), String(m["region"]))
	var titles: Array = gs.flags.get("region_titles", [])
	titles.append(String(m["title"]))
	gs.flags["region_titles"] = titles
	gs.note("【%s】 처음 정상에 섰습니다 — 노자 %d냥 · 명성 +%d · 칭호 「%s」" % [m["name"], coin, rep, m["title"]])
	TravelogueSystem.play(TravelogueSystem.page(String(m["page"])))
