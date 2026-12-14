class_name CodexEntries
extends RefCounted
## 도감 갤러리 항목 만들기. 항목 = {name, sub, detail, paths[], icon, dim, node}
## dim: 0 보통 · 1 흐리게(미발견이지만 이름 공개) · 2 실루엣(아직 모름)

const A := "res://assets/"
const ENEMY_KINDS := [["human", "사람"], ["beast", "짐승"], ["yokai", "요괴"], ["ghost", "귀신"], ["dragon", "신수·용"]]
const PLACE_CATS := ["architecture", "scenic"]
const CRAFT_CATS := ["folk_craft", "ceramic_specialty"]
## 참고 사진의 이용조건이 출처 표기를 요구하는 도감 그림
const PICTURE_CREDITS := {
	"her_n084": "그림 참고 사진: 금관총 금관 — 국가유산청, 공공누리 제1유형",
	"her_n062": "그림 참고 사진: 나주 신촌리 금동관 — 국립중앙박물관, 공공누리 제1유형",
	"her_n209": "그림 참고 사진: 조선왕조실록(태백산사고본) — 국가유산청, 공공누리 제1유형",
	"her_n213": "그림 참고 사진: 신사임당 초충도 — 국립중앙박물관, 공공누리 제1유형",
}


static func _entry(name: String, sub: String, detail: String, paths: Array, icon: Texture2D = null, dim := 0, node := "") -> Dictionary:
	return {"name": name, "sub": sub, "detail": detail, "paths": paths.filter(func(p): return ResourceLoader.exists(p)), "icon": icon, "dim": dim, "node": node}


static func _scroll_icon() -> Texture2D:
	return Assets.tex(A + "icons/common/icon_scroll_jokja.png")


# ------------------------------------------------------------ 유산
static func heritage(hid: String) -> Dictionary:
	var gs := GameState
	var h := DataDB.get_row(hid)
	var nid := String(h.get("node", ""))
	var found: bool = gs.heritage_state.has(hid) or gs.codex.has(hid)
	var hidden := bool(h.get("hidden", false)) or bool(DataDB.get_row(nid).get("hidden", false))
	var known: bool = found or not hidden or gs.discovered.has(nid) or gs.sighted.has(nid)
	var reg := DataDB.display_name(String(h.get("region", "")))
	var tier := int(h.get("tier", 1))
	var paths := [A + "codex/heritage/%s.png" % hid]
	if String(h.get("category", "")) in PLACE_CATS:
		paths.append_array([A + "scenes/heritage/%s.png" % hid, A + "scenes/nodes/%s.png" % nid])
	var credit := "\n%s" % PICTURE_CREDITS[hid] if PICTURE_CREDITS.has(hid) and ResourceLoader.exists(paths[0]) else ""
	if not found:
		var title := String(h.get("name", hid)) if known else "???"
		var lock := HeritageSystem.lore_lock(hid)
		var hint := lock if lock != "" else ("%s 거점을 방문해 답사할 수 있습니다." % DataDB.display_name(nid) if known else "은닉지 소문·탐색으로 위치를 찾아내세요.")
		var tag := "미발견 · 은닉" if hidden else "미발견"
		return _entry(title, "%s · %d등급" % [tag, tier], "[%s · %d등급 · %s] %s\n%s%s" % [tag, tier, reg, title, hint, credit if known else ""],
			paths if known else [], Assets.any_icon(hid), 1 if known else 2, nid if known else "")
	var state := String(CodexQuestModal.STATE_KO.get(String(gs.heritage_state.get(hid, "")), "답사"))
	var pd: Dictionary = h.get("public_data", {})
	var src := "\n출처: %s" % String(pd.get("provider", "")) if String(pd.get("provider", "")) != "" else ""
	var reward := String(h.get("reward", ""))
	var detail := "[%s · %d등급 · %s · %s] %s\n%s\n보상: %s %s%s" % [
		String(h.get("designation", "국가유산")), tier, reg, state, String(h.get("name", hid)), String(h.get("desc", "")),
		HeritageSystem.reward_type_label(HeritageSystem.reward_type(h)), DataDB.display_name(reward), src + credit]
	return _entry(String(h.get("name", hid)), "%s · %d등급" % [state, tier], detail, paths, Assets.any_icon(hid), 0, nid)


# ------------------------------------------------------------ 역사·설화·창작
static func lore_tab(tab: String, show_all: bool) -> Array:
	var gs := GameState
	var people := []
	var events := []
	var relics := []
	var others := []
	var seen := {}
	var ids: Array = gs.codex.keys().filter(func(k): return String(gs.codex[k].get("cat", "")) == tab)
	for hid in CodexSystem.discovered_heritage_ids():
		if String(DataDB.get_row(String(hid)).get("lore", "역사")) == tab:
			ids.append(hid)
	for k in ids:
		var id := String(k)
		if seen.has(id):
			continue
		seen[id] = true
		if DataDB.sheet_of(id) == "01_heritage.json:heritage":
			relics.append(heritage(id))
			continue
		var r := DataDB.get_row(id)
		var pd: Dictionary = r.get("public_data", {})
		var src := "\n출처: %s (%s) %s" % [pd.get("provider", ""), pd.get("license", ""), pd.get("source_url", "")] if not pd.is_empty() else ""
		var text := String(r.get("desc", r.get("era_note", "")))
		var e := _entry(DataDB.display_name(id), "", "%s\n%s%s" % [DataDB.display_name(id), text, src], [], Assets.any_icon(id))
		if id.begins_with("cp_"):
			e["paths"] = [A + "portraits/%s.png" % id].filter(func(p): return ResourceLoader.exists(p))
			people.append(e)
		elif id.begins_with("ev_"):
			var re := RegEx.create_from_string("ill_[a-z0-9_]+")
			for m in re.search_all(JSON.stringify(r)):
				var p := A + "illust/%s.png" % m.get_string()
				if ResourceLoader.exists(p):
					e["paths"] = [p]
					break
			events.append(e)
		else:
			others.append(e)
	if show_all:
		for h in DataDB.heritage_list():
			var hid := String(h["id"])
			if String(h.get("lore", "역사")) == tab and not seen.has(hid) and not gs.heritage_state.has(hid):
				relics.append(heritage(hid))
	return _groups([["인물", people], ["사건", events], ["유산", relics], ["기타", others]])


static func goods() -> Array:
	var out := []
	for k in GameState.codex.keys():
		if String(GameState.codex[k].get("cat", "")) != "물산":
			continue
		var id := String(k)
		var r := DataDB.get_row(id)
		var nm := String(r.get("name", id))
		out.append(_entry(nm, "%d등급" % int(r.get("tier", 1)), "%s (%d등급) — %s\n%s" % [nm, int(r.get("tier", 1)), r.get("real_name", ""), r.get("desc", "")], [], Assets.any_icon(id)))
	return _groups([["물산", out]])


# ------------------------------------------------------------ 적 도감
static func enemy_paths(id: String) -> Array:
	var paths := [A + "portraits/boss/%s.png" % id, A + "portraits/%s.png" % id]
	var base := String(DataDB.get_row(id).get("variant_of", ""))
	if base != "":
		paths.append(A + "portraits/%s.png" % base)
	paths.append(A + "characters/%s/idle.png" % id)
	return paths


static func enemies(show_all: bool) -> Array:
	var rows: Array = DataDB.docs.get("12_enemies.json", {}).get("enemies", [])
	var groups := []
	for kind in ENEMY_KINDS:
		var list := rows.filter(func(r): return String(r.get("kind", "")) == kind[0])
		list.sort_custom(func(a, b): return int(a.get("tier", 1)) < int(b.get("tier", 1)))
		var out := []
		for r in list:
			var id := String(r["id"])
			var rec: Dictionary = GameState.bestiary.get(id, {})
			var met := not rec.is_empty()
			var nm := String(r.get("name", id)) if met or show_all else "???"
			var detail := "아직 물리치거나 사로잡지 못했습니다."
			if met:
				detail = "%s (%d등급 · %s)\n%s\n격파 %d · 포획 %d" % [nm, int(r.get("tier", 1)), kind[1], r.get("desc", ""), int(rec.get("kill", 0)), int(rec.get("capture", 0))]
			elif show_all:
				detail = "%s (%d등급 · %s)\n아직 물리치거나 사로잡지 못했습니다." % [nm, int(r.get("tier", 1)), kind[1]]
			out.append(_entry(nm, "%d등급" % int(r.get("tier", 1)), detail, enemy_paths(id), null, 0 if met else 2))
		groups.append([kind[1], out])
	return _groups(groups)


# ------------------------------------------------------------ 세시풍속
static func seasons(show_all: bool) -> Array:
	var out := []
	for s in SideSystems._sd().get("seasonal", []):
		var term := String(s["term"])
		var years: Array = GameState.seasonal_done.keys().filter(func(k): return String(k).get_slice(":", 1) == term)
		var done := not years.is_empty()
		var paths: Array = s.get("illust", []).map(func(n): return A + "illust/%s.png" % n)
		var activity := String(s.get("activity", ""))
		var shown := done or show_all
		var detail := "%s — %s\n%s" % [term, activity if shown else "???", "%d번 함께했습니다." % years.size() if done else "이 절기에 마을에서 풍속을 함께하면 기록됩니다."]
		out.append(_entry(term, activity if shown else "???", detail, paths, _scroll_icon(), 0 if done else (1 if show_all else 2)))
	return _groups([["24절기", out]])


# ------------------------------------------------------------ 공예·탁본
static func crafts(show_all: bool) -> Array:
	var wares := []
	for h in DataDB.heritage_list():
		if String(h.get("category", "")) in CRAFT_CATS:
			wares.append(heritage(String(h["id"])))
	var sheets := []
	for i in range(1, 23):
		var got: bool = GameState.takbon.has(str(i))
		sheets.append(_entry("대동여지도 %d첩" % i, "인출" if got else "미인출",
			"대동여지도 %d첩\n%s" % [i, "탁본을 인출해 보관 중입니다." if got else "봉수대·관아·서점에서 판목을 빌려 인출합니다."],
			[A + "minigames/takbon/sheet_%02d.png" % i], _scroll_icon(), 0 if got else (1 if show_all else 2)))
	var scrolls := []
	for sc in SideSystems._sd().get("hwacheop", {}).get("scenes", []):
		var sid := String(sc["id"])
		var got := not GameState.hwacheop.keys().filter(func(k): return String(k) == sid or String(k).begins_with(sid + "@")).is_empty()
		var nm := String(sc.get("title", sid)) if got or show_all else "???"
		scrolls.append(_entry(nm, String(sc.get("painter", "")), "%s · %s\n%s" % [nm, sc.get("painter", ""), "화첩에 기록했습니다." if got else "조건이 맞는 곳에서 [화첩 기록]으로 남깁니다."],
			[A + "codex/hwacheop/%s.png" % sid], _scroll_icon(), 0 if got else (1 if show_all else 2)))
	return _groups([["공예품", wares], ["대동여지도 탁본", sheets], ["풍속 화첩", scrolls]])


static func _groups(pairs: Array) -> Array:
	var out := []
	for p in pairs:
		if not p[1].is_empty():
			out.append({"title": p[0], "items": p[1], "have": p[1].filter(func(e): return int(e["dim"]) == 0).size()})
	return out
