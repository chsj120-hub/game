class_name MuseumLink
extends RefCounted
## 게임 속 유산·물건과 이어지는 박물관 소장품, 국가유산청 녹음 해설 주소.
## 원본은 tools/heritage 의 museum.txt·voice.json 이고 apply_links.py 가 35_museum.json 으로 묶는다.

const REL_KO := {"same": "소장 유물", "near": "같은 곳에서 나온 유물", "kind": "같은 종류의 유물", "tool": "이어지는 생활 도구", "about": "이곳을 담은 유물"}


static func item(id: String) -> Dictionary:
	return DataDB.docs.get("35_museum.json", {}).get("items", {}).get(id, {})


## 녹음 해설 주소(없으면 "")
static func voice(id: String) -> String:
	return String(DataDB.docs.get("35_museum.json", {}).get("voice", {}).get(id, ""))


## 도감 끝의 [박물관에서 보기]. 같은 물건이 아니면 그렇다고 밝힌다. 없으면 ""
static func text(id: String) -> String:
	var m := item(id)
	if m.is_empty():
		return ""
	var facts := [m["era"], m["material"], m["size"]].filter(func(x): return String(x) != "")
	return "\n\n【박물관에서 보기】\n%s: %s (%s)\n%s 소장. 지금 전시하는지는 가기 전에 확인하세요." % [REL_KO[m["rel"]], m["name"], " · ".join(PackedStringArray(facts)), m["holder"]]


## 옛 사진(국립중앙박물관 유리건판, tools/heritage/photos.txt). 없거나 그림 파일이 없으면 {}
static func photo(id: String) -> Dictionary:
	var p: Dictionary = DataDB.docs.get("35_museum.json", {}).get("photos", {}).get(id, {})
	if p.is_empty():
		return {}
	var path := "res://assets/codex/photos/%s.jpg" % p["file"]
	if not ResourceLoader.exists(path):
		return {}
	return {"path": path, "name": String(p["name"]), "note": "%s\n%s에 찍은 조사 사진 — 국립중앙박물관 소장 유리건판" % [p["name"], p["era"]]}


## 배낭·가게의 물건 설명에 붙는 한 줄
static func short(id: String) -> String:
	var m := item(id)
	if m.is_empty():
		return ""
	return "박물관에서 보기: %s (%s)" % [m["name"], m["holder"]]
