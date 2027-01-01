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
	"her_n288": "그림: 강서대묘 현무도를 바탕으로 한 상상도 (AI 생성)",
	"her_n024": "그림: 청자 상감운학문 매병 상상도 (AI 생성)",
}


static func _entry(name: String, sub: String, detail: String, paths: Array, icon: Texture2D = null, dim := 0, node := "") -> Dictionary:
	return {"name": name, "sub": sub, "detail": detail, "paths": paths.filter(func(p): return ResourceLoader.exists(p)), "icon": icon, "dim": dim, "node": node}


## 글 끝에 붙는 〔각색〕·〔창작〕 안내
static func _note(id: String, q: Dictionary = {}) -> String:
	var t := LoreNote.text(id, q)
	return "\n\n" + t if t != "" else ""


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
		var hint := "%s 거점을 방문해 답사할 수 있습니다." % DataDB.display_name(nid)
		if not known:
			hint = "주막 소문이나 사람들 이야기, [탐색]으로 어디쯤인지 알아내세요."
		elif HiddenSystem.is_off_map(nid):
			hint = "들은 곳: %s — 그 부근으로 걸어가 찾아보세요." % HiddenSystem.clue_text(nid)
		if lock != "":
			hint = lock
		var tag := "미발견 · 은닉" if hidden else "미발견"
		return _entry(title, "%s · %d등급" % [tag, tier], "[%s · %d등급 · %s] %s\n%s%s" % [tag, tier, reg, title, hint, credit if known else ""],
			paths if known else [], Assets.any_icon(hid), 1 if known else 2, nid if known else "")
	var state := String(CodexQuestModal.STATE_KO.get(String(gs.heritage_state.get(hid, "")), "답사"))
	var pd: Dictionary = h.get("public_data", {})
	var src := "\n지정 정보: %s" % String(pd.get("provider", "")) if String(pd.get("provider", "")) != "" else ""
	var reward := String(h.get("reward", ""))
	var exhibit := {
		"meta": "%s · %d등급 · %s · %s" % [h.get("designation", "국가유산"), tier, reg, state],
		"body": String(h.get("desc", "")) + _note(hid) + visit_text(pd) + MuseumLink.text(hid) + LoreNote.heritage_stories(hid),
		"url": String(pd.get("source_url", "")),
		"voice": MuseumLink.voice(hid),
		"photo": MuseumLink.photo(hid),
		"voice_own": String(pd.get("relation", "")) == "same",
		"reward": "보상: %s %s" % [HeritageSystem.reward_type_label(HeritageSystem.reward_type(h)), DataDB.display_name(reward)],
		"source": (src + credit).strip_edges()
	}
	var title := String(h.get("name", hid))
	var detail := "[%s] %s\n%s\n%s%s" % [exhibit.meta, title, exhibit.body, exhibit.reward, src + credit]
	var entry := _entry(title, "%s · %d등급" % [state, tier], detail, paths, Assets.any_icon(hid), 0, nid)
	entry["exhibit"] = exhibit
	return entry


## 도감 끝의 [실제로 보러 가기]: 국가유산청 기록의 이름과 지금 있는 곳. 이어진 기록이 없으면 ""
## relation: same 같은 유산 · related 그 안이나 바로 이어지는 지정유산 · place 장소만 확인됨 (tools/heritage/links.txt)
static func visit_text(pd: Dictionary) -> String:
	var rel := String(pd.get("relation", ""))
	if rel == "":
		return ""
	var living := String(pd["official_kind"]).contains("무형유산")
	var lines := PackedStringArray(["【%s】" % ("지금도 이어지는 유산" if living else "실제로 보러 가기")])
	var label: String = {"same": "공식 이름", "related": "관련 지정유산", "place": "관련 장소"}[rel]
	lines.append("%s: %s (%s)" % [label, pd["official_name"], pd["official_kind"]])
	if String(pd["address"]) != "":
		lines.append("%s: %s" % ["전승 지역" if living else "있는 곳", pd["address"]])
	if not living:
		lines.append("가기 전에 문을 여는 때와 공개 여부를 확인하세요.")
	return "\n\n" + "\n".join(lines)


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
		var src := visit_text(pd) + MuseumLink.text(id)
		var text := String(r.get("desc", r.get("codex", r.get("era_note", ""))))  # 이벤트 글은 codex, 본편은 era_note
		var e := _entry(DataDB.display_name(id), "", "%s\n%s%s%s" % [DataDB.display_name(id), text, src, _note(id)], [], Assets.any_icon(id))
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
	var quests := []
	for q in LoreNote.finished_quests(tab):  # 마친 의뢰: 어디까지가 전해 오는 이야기인지 여기서 확인한다
		var qid := String(q["id"])
		var sub := String(DialogueSystem.narrative(qid).get("title", ""))
		quests.append(_entry(String(q["name"]), "%d등급 의뢰" % int(q.get("tier", 1)),
			("%s\n%s" % [q["name"], String(q.get("summary", sub if sub != String(q["name"]) else ""))]).strip_edges() + _note(qid, q), [], _scroll_icon()))
	return _groups([["인물", people], ["사건", events], ["유산", relics], ["마친 의뢰", quests], ["기타", others]])


# ------------------------------------------------------------ 인물 도감
static func _trace_lines(pid: String, show_all: bool) -> String:
	var all := PeopleSystem.traces_of(pid)
	if all.is_empty():
		return ""
	var lines := PackedStringArray()
	var hidden_n := 0
	for t in all:
		if PeopleSystem.trace_found(String(t.get("id", ""))):
			lines.append("· %s (%s) — %s" % [t.get("name", ""), t.get("place", ""), t.get("text", "")])
		elif show_all:
			lines.append("· ??? (%s)" % t.get("place", ""))
		else:
			hidden_n += 1
	if hidden_n > 0:
		lines.append("· 아직 발견하지 못한 흔적 %d건 — 길 위에서 전설과 기록의 자취를 찾아보세요." % hidden_n)
	return "\n\n【흔적】\n" + "\n".join(lines)


static func people(show_all: bool) -> Array:
	var gs := GameState
	var mains := []
	var others := []
	for e in PeopleSystem.entries():
		var pid := String(e["id"])
		var open := PeopleSystem.known(e)
		var paths := [A + "portraits/%s.png" % String(e.get("portrait", pid))]
		var sub := "%s · %s" % [e.get("kind", ""), e.get("era", "")]
		var entry: Dictionary
		if open:
			var detail := "%s (%s · %s)\n%s\n\n%s%s%s" % [e["name"], e.get("kind", ""), e.get("era", ""), e.get("intro", ""), e.get("desc", ""), _trace_lines(pid, show_all), _note(pid)]
			entry = _entry(String(e["name"]), sub, detail, paths, null, 0)
		elif show_all:
			entry = _entry(String(e["name"]), sub, "%s (%s)\n아직 만나지 못했습니다.%s" % [e["name"], e.get("kind", ""), _trace_lines(pid, true)], paths, null, 1)
		else:
			entry = _entry("???", "미지의 인물", "아직 만나지 못한 인물입니다. 이야기를 따라가다 보면 만나게 됩니다.", [], null, 2)
		if String(e.get("kind", "")) == "주인공":
			mains.append(entry)
		else:
			others.append(entry)
	var by_cat := {}
	var rows: Array = DataDB.docs.get("13_companions.json", {}).get("companions", [])
	for r in rows:
		var cid := String(r.get("id", ""))
		var owned: bool = gs.companions.has(cid)
		var seen: bool = owned or bool(gs.flags.get("ppl_seen_" + cid, false))
		var cat := String(r.get("category", "동료"))
		var cp := [A + "portraits/%s.png" % cid]
		var item: Dictionary
		if seen:
			var st := "동행한 적 있는 동료" if owned else "만난 적 있는 인물"
			var sig := String(r.get("signature_item", ""))
			var detail := "%s (%s · %s)\n%s%s\n\n%s%s" % [r.get("name", cid), cat, r.get("era", ""), r.get("desc", ""), "\n애장품: %s" % sig if sig != "" else "", st, _note(cid)]
			item = _entry(String(r.get("name", cid)), "%s · %s" % [cat, r.get("era", "")], detail, cp, null, 0)
		elif show_all:
			item = _entry(String(r.get("name", cid)), cat, "%s (%s)\n아직 만나지 못했습니다." % [r.get("name", cid), cat], cp, null, 1)
		else:
			item = _entry("???", cat, "아직 만나지 못한 인물입니다.", [], null, 2)
		if not by_cat.has(cat):
			by_cat[cat] = []
		by_cat[cat].append(item)
	var groups := [["주인공", mains], ["역사 인물·NPC", others]]
	for cat in by_cat.keys():
		groups.append(["동료 · %s" % cat, by_cat[cat]])
	groups.append(["협동 기술", joints(show_all)])
	return _groups(groups)


## 협동 기술: 아직 못 찾은 것은 어울리는 사람의 실마리만 보여 준다
static func joints(show_all: bool) -> Array:
	var out := []
	for r in JointSystem.rows():
		var sid := String(r["id"])
		var cond := String(r["joint"].get("cond", ""))
		if JointSystem.known(sid) or show_all:
			var trio := "\n셋이 맞으면: %s" % r["trio"]["desc"] if r.has("trio") else ""
			out.append(_entry(String(r["name"]), cond, "%s\n함께할 사람: %s\n\n“%s”\n\n%s%s%s" % [r["name"], cond, r["joint"].get("line", ""), r["desc"], trio, _note(sid)],
				[JointSystem.bg_path(sid)], _scroll_icon(), 0 if JointSystem.known(sid) else 1))
		else:
			out.append(_entry("???", cond, "아직 찾지 못한 협동 기술입니다.\n실마리: %s 함께 걸으면 알게 됩니다." % (cond + (" —" if cond != "" else "")), [], _scroll_icon(), 2))
	return out


static func goods() -> Array:
	var out := []
	for k in GameState.codex.keys():
		if String(GameState.codex[k].get("cat", "")) != "물산":
			continue
		var id := String(k)
		var r := DataDB.get_row(id)
		var nm := String(r.get("name", id))
		out.append(_entry(nm, "%d등급" % int(r.get("tier", 1)), "%s (%d등급) — %s\n%s%s" % [nm, int(r.get("tier", 1)), r.get("real_name", ""), r.get("desc", ""), MuseumLink.text(id)], [], Assets.any_icon(id)))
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
			var heard := not SpecialSystem.known(id).is_empty() or SpecialSystem.fights(id) > 0  # 약점만 전해 들은 적: 이름은 알지만 아직 물리치지는 못함
			var nm := String(r.get("name", id)) if met or show_all or heard else "???"
			var detail := "아직 물리치거나 사로잡지 못했습니다."
			if met:
				detail = "%s (%d등급 · %s)\n%s\n격파 %d · 포획 %d" % [nm, int(r.get("tier", 1)), kind[1], r.get("desc", ""), int(rec.get("kill", 0)), int(rec.get("capture", 0))]
			elif show_all or heard:
				detail = "%s (%d등급 · %s)\n아직 물리치거나 사로잡지 못했습니다." % [nm, int(r.get("tier", 1)), kind[1]]
			if (met or heard) and not SpecialSystem.methods(id).is_empty():
				detail += "\n\n【특수 행동】\n" + "\n".join(SpecialSystem.codex_lines(id))
			if met or show_all or heard:
				detail += _note(id)
			out.append(_entry(nm, "%d등급" % int(r.get("tier", 1)), detail, enemy_paths(id), null, 0 if met else (1 if heard else 2)))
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
	var recipes := []
	for c in CraftingSystem.known_recipes():
		if String(c.get("kind", "")) in ["unpack", "repair"]:
			continue
		var out_id := String(c.get("output", c["id"]))
		var ic: Texture2D = Assets.any_icon(out_id)
		recipes.append(_entry(String(c["name"]), CraftingSystem.place_text(c),
			"%s\n만드는 곳: %s\n재료: %s" % [c["name"], CraftingSystem.place_text(c), CraftingSystem.materials_text(c.get("materials", []))],
			[], ic if ic != null else _scroll_icon(), 0))
	return _groups([["제작법", recipes], ["공예품", wares], ["대동여지도 탁본", sheets]])


# ------------------------------------------------------------ 답사록·화첩 (도록)
## 답사로 모은 《답사록》(rec_*) 과 풍속 화첩 장면을 그림으로 늘어놓는다. 아직 못 모은 것은 흐리게/실루엣
static func records(show_all: bool) -> Array:
	var recs := []
	var gs := GameState
	for h in DataDB.heritage_list():
		var hid := String(h["id"])
		if not String(h.get("reward", "")).begins_with("rec_"):
			continue
		var e := heritage(hid)
		var got: bool = gs.heritage_state.has(hid)
		e["sub"] = "《답사록》 · " + ("%s" % String(CodexQuestModal.STATE_KO.get(String(gs.heritage_state.get(hid, "")), "답사")) if got else "미수집")
		if not got and not show_all:  # 못 모은 답사록은 이름도 가린다([전체 보기]로 힌트)
			e["dim"] = 2
			e["name"] = "???"
			e["paths"] = []
			e["detail"] = "아직 모으지 못한 《답사록》입니다. 유산을 답사해 채워 보세요."
		recs.append(e)
	var scrolls := []
	for sc in SideSystems._sd().get("hwacheop", {}).get("scenes", []):
		var sid := String(sc["id"])
		var got := not GameState.hwacheop.keys().filter(func(k): return String(k) == sid or String(k).begins_with(sid + "@")).is_empty()
		var nm := String(sc.get("title", sid)) if got or show_all else "???"
		scrolls.append(_entry(nm, String(sc.get("painter", "")), "%s · %s\n%s" % [nm, sc.get("painter", ""), "화첩에 기록했습니다." if got else "조건이 맞는 곳에서 [화첩 기록]으로 남깁니다."],
			[A + "codex/hwacheop/%s.png" % sid], _scroll_icon(), 0 if got else (1 if show_all else 2)))
	return _groups([["고장 도장", [_stamp_map()]], ["《유람록》", travelogue(show_all)],["《답사록》", recs], ["풍속 화첩", scrolls]])


## 도장 찍힌 전국 지도 한 장
static func _stamp_map() -> Dictionary:
	var list := StampMap.marks()
	var n := StampMap.total(list)
	var full := list.filter(func(m): return false not in m["done"]).map(func(m): return String(m["name"]))
	var e := _entry("팔도 도장 지도", "도장 %d/%d" % [n, list.size() * 4], "팔도 도장 지도\n\n모은 도장 %d개 (모두 %d개)\n네 개를 모두 모은 고장: %s\n\n지 — 걸어서 갈 수 있는 땅을 모두 밝히면\n유 — 그 고장의 유산을 넉넉히 답사하면\n이 — 그 고장의 이야기를 여럿 마치면\n우 — 감영이 두 단계 자라면\n\n지도를 아래로 내리면 남쪽 고장이 보입니다." % [n, list.size() * 4, "아직 없음" if full.is_empty() else ", ".join(PackedStringArray(full))],
		[A + "maps/hanji/overworld.webp"], _scroll_icon())
	e["stamp_map"] = true
	return e


## 유람록: 이름난 풍경 한 곳이 한 쪽. 아직 못 간 곳은 이름만 흐리게(숨은 곳은 ???)
static func travelogue(show_all: bool) -> Array:
	var out := []
	for p in TravelogueSystem.pages():
		var pid := String(p["id"])
		var nid := String(p["node"])
		var bg := String(p.get("bg", nid))
		var pic := [bg if bg.begins_with("res://") else A + "scenes/nodes/%s.png" % bg]
		if TravelogueSystem.written().has(pid):
			var note: Array = p.get("note", [])
			var tail := "\n\n〔%s〕 %s" % [note[0], note[1]] if note.size() == 2 else ""
			out.append(_entry(String(p["title"]), String(TravelogueSystem.written()[pid].get("term", "")),
				"“%s”\n%s%s" % [TravelogueSystem.recorded_line(pid), TravelogueSystem.memo(pid), tail], pic, _scroll_icon(), 0, nid))
			continue
		var secret := HiddenSystem.is_off_map(nid) and not show_all
		out.append(_entry("???" if secret else String(p["title"]), "빈 쪽", "아직 비어 있는 쪽입니다. %s" % ("그 산의 이야기를 하나 마친 뒤 정상까지 오르면 채워집니다." if p.get("climb", false) else "직접 찾아가 풍경을 보면 채워집니다."),
			[] if secret else pic, _scroll_icon(), 2 if secret else 1, "" if secret else nid))
	return out


static func _groups(pairs: Array) -> Array:
	var out := []
	for p in pairs:
		if not p[1].is_empty():
			out.append({"title": p[0], "items": p[1], "have": p[1].filter(func(e): return int(e["dim"]) == 0).size()})
	return out
