class_name RegionStamps
extends RefCounted
## 고장 도장: 권역마다 네 개(지도 · 유산 · 이야기 · 우호). 모은 수만큼 그 고장에서 알아보고 돕는다(싸움 능력치는 없다).

const KEYS := ["map", "heritage", "story", "favor"]
const NAMES := {"map": "지도", "heritage": "유산", "story": "이야기", "favor": "우호"}
const TITLES := {"MAP_01": "송악통", "MAP_02": "한양통", "MAP_03": "금강통", "MAP_04": "관동통", "MAP_05": "중원통", "MAP_06": "백제통", "MAP_07": "완산통",
	"MAP_08": "남도통", "MAP_09": "안동통", "MAP_10": "영남통", "MAP_11": "황주통", "MAP_12": "해주통", "MAP_13": "평양통", "MAP_14": "의주통",
	"MAP_15": "관북통", "MAP_16": "북관통", "MAP_17": "탐라통"}

static var _stories := {}  ## 권역 -> 그 고장에서 시작하는 이야기·의뢰 id


static func _region_stories(region: String) -> Array:
	if _stories.is_empty():
		for e in DataDB.table("20_events.json", "events"):
			var st: Array = e.get("stages", [])
			if not st.is_empty():
				_push(DataDB.region_of_node(DataDB.node_of(String(st[0].get("node", "")))), String(e["id"]))
		for q in DataDB.table("24_story.json", "quests"):
			var rt: Array = q.get("route", [])
			if not rt.is_empty():
				_push(DataDB.region_of_node(DataDB.node_of(String(rt[0]))), String(q["id"]))
	return _stories.get(region, [])


static func _push(region: String, id: String) -> void:
	if not _stories.has(region):
		_stories[region] = []
	_stories[region].append(id)


## {열쇠: {have, need, done}}
static func status(region: String) -> Dictionary:
	var gs := GameState
	var her: Array = DataDB.heritage_list().filter(func(h): return DataDB.region_of_node(String(h.get("node", ""))) == region)
	var her_have := her.filter(func(h): return gs.heritage_state.has(String(h["id"]))).size()
	var her_need := mini(20, ceili(her.size() * 0.6))
	var st := _region_stories(region)
	var st_have := st.filter(func(id): return id in gs.completed_quests or String(gs.events_state.get(id, {}).get("status", "")) == "done").size()
	var st_need := mini(15, ceili(st.size() * 0.5))
	var pct := MapRecord.percent(region)
	var fav: int = Balance.capital_level(region)
	return {
		"map": {"have": pct, "need": 100, "done": pct >= 100},
		"heritage": {"have": her_have, "need": her_need, "done": her_need > 0 and her_have >= her_need},
		"story": {"have": st_have, "need": st_need, "done": st_need > 0 and st_have >= st_need},
		"favor": {"have": fav, "need": 2, "done": fav >= 2}}


static func count(region: String) -> int:
	var s := status(region)
	return KEYS.filter(func(k): return bool(s[k]["done"])).size()


## 이미 받은 도장 수(보답이 켜지는 기준). 한 번 받은 도장은 거두지 않는다
static func earned(region: String) -> int:
	return int(GameState.flags.get("stamps", {}).get(region, 0))


## 거점에 닿거나 지도를 완성했을 때 새 도장을 확인해 보답을 준다
static func check(region: String) -> void:
	var gs := GameState
	var had := earned(region)
	if had >= 4:
		return
	var now := count(region)
	if now <= had:
		return
	var all: Dictionary = gs.flags.get("stamps", {})
	all[region] = now
	gs.flags["stamps"] = all
	var nm := DataDB.display_name(region)
	gs.note("【고장 도장】 %s 도장 %d개를 모았습니다." % [nm, now])
	for k in range(had + 1, now + 1):
		match k:
			1:
				gs.note("%s 사람들이 이제 그대를 알아봅니다." % nm)
			2:
				var clue := HiddenSystem.reveal_region_hidden(region, "", "고장 도장:")
				if clue != "":
					gs.note(clue)
			3:
				gs.note("%s 특산물을 도시 발전도 한 단계 앞서 살 수 있습니다." % nm)
			4:
				var title := String(TITLES.get(region, nm + "통"))
				var titles: Array = gs.flags.get("region_titles", [])
				titles.append(title)
				gs.flags["region_titles"] = titles
				gs.reveal_queue.append({"kind": "plain", "kicker": "고장 도장 네 개", "title": title, "tex": String(DataDB.get_row(region).get("map_texture", "")),
					"lines": ["동구 밖까지 사람들이 따라 나왔다. 누군가 도장 네 개가 찍힌 지도를 두 손으로 내밀었다.", "“이 고장을 우리보다 잘 아는 분이십니다.” 그날부터 사람들은 그대를 「%s」이라 불렀다." % title]})


## 도장 세 개면 그 고장 특산물을 한 단계 일찍 산다
static func dev_bonus(region: String) -> int:
	return 1 if earned(region) >= 3 else 0


static func summary(region: String) -> String:
	var s := status(region)
	return "지도 %d%% · 유산 %d/%d · 이야기 %d/%d · 우호 %d/2" % [int(s["map"]["have"]), int(s["heritage"]["have"]), int(s["heritage"]["need"]),
		int(s["story"]["have"]), int(s["story"]["need"]), int(s["favor"]["have"])]


## 알아보는 인사말("" = 아직 모름)
static func greeting(region: String, seed_i: int) -> String:
	var n := earned(region)
	if n <= 0:
		return ""
	if n >= 4:
		return "아이고, 「%s」 어른 아니십니까! 어서 들어오세요." % String(TITLES.get(region, ""))
	return ["또 오셨군요. 이 고장 길은 이제 훤하시지요?", "소문 들었습니다. 우리 고장 일을 많이 도와주셨다고요.", "낯익은 얼굴이 오니 반갑습니다."][seed_i % 3]
