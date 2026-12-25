class_name StoryPaths
extends RefCounted
## 이야기로 열리는 길: 사람을 돕거나 인연이 깊어지면 샛길·뱃길이 열린다. 본편은 이 길 없이도 갈 수 있다.
## 자료는 data/33_story_paths.json. 열린 길은 flags["paths_open"]에 남고, 길 그래프에는 임시 간선으로 놓는다


static func list() -> Array:
	return DataDB.docs.get("33_story_paths.json", {}).get("paths", [])


static func is_open(id: String) -> bool:
	return id in GameState.flags.get("paths_open", [])


## 열린 길을 그래프에 다시 놓는다(불러오기·우회로 정리 뒤)
static func lay() -> void:
	for p in list():
		if not is_open(String(p["id"])):
			continue
		if String(p["kind"]) == "ferry":
			DataDB.add_runtime_link(String(p["a"]), String(p["b"]), {"li": 0.0, "terrain": "water", "kind": "ferry", "fare": int(p["fare"]), "days": int(p["days"]), "wind": true, "story": String(p["id"])})
		else:
			DataDB.add_runtime_link(String(p["a"]), String(p["b"]), {"li": float(p["li"]), "terrain": String(p["terrain"]), "kind": "border", "story": String(p["id"])})


## 거점에 닿을 때마다 새로 열 수 있는 길을 살핀다
static func check() -> void:
	var gs := GameState
	var added := false
	for p in list():
		var id := String(p["id"])
		if is_open(id) or DialogueSystem.check_req(p.get("req", {})) != "":
			continue
		var opened: Array = gs.flags.get("paths_open", [])
		opened.append(id)
		gs.flags["paths_open"] = opened
		added = true
		var where := "%s ↔ %s" % [DataDB.display_name(String(p["a"])), DataDB.display_name(String(p["b"]))]
		gs.note("【새 길】 %s — %s" % [String(p["title"]), where])
		gs.add_hint("새 길", "%s: %s. 지도에서 그곳을 고르면 이 길도 함께 셈한다" % [String(p["title"]), where])
		var bg := DialogueSystem.type_background(String(p["a"]))
		gs.reveal_queue.append({"kind": "plain", "kicker": "새 길이 열렸다", "title": String(p["title"]), "tex": bg, "lines": p["lines"]})
	if added:
		lay()
