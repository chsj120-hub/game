class_name DialogueSystem
extends RefCounted
## 대화 장면 데이터(24_story) 해석: 조건(req) 판정 · 효과(effects) 적용 · 화자(who) 해석 · 퀘스트 서사 조회.
## 장면 = {bg, cast[], lines[줄], choices[{id, text, req, effects, result}]}
## 줄 = {who, text} 또는 확장 줄(docs/대사_작성_지침.md):
##   {line_id, who, role_type, text, emotion, reaction{sfx, anim, follow_up}, illust{needed, illust_id, illust_prompt}, scene_desc}
## who = "hero" | 동료 id | "npc:<역할>:<이름>" | "enemy:<적 id>" (+ "@표정")
## 상황별 대사(이벤트·시나리오 단계, 퀘스트 서사): minigame_dialogue{before,on_success,on_fail} ·
##   battle_dialogue{intro_banter,victory,defeat} · deliver_dialogue{on_hand_over,on_complete}
## 화면 표시는 DialogueView, 재생 순서는 GameState.dialogue_queue(요청 → Main 이 전투·미니게임이 아닐 때 재생).

## 이름이 정해진 NPC 전용 초상("역할:이름" → portraits/ 파일 이름). 없으면 역할 기본 초상
const NAMED_NPC_PORTRAIT := {
	"guide:만복": "npc_manbok",  # 박문수의 종복 (복순과 다른 얼굴)
	"guide:솔이": "npc_soli",  # 전우치의 시중드는 소녀
	"guide_boksun:복순": "npc_guide",  # 거점 상주 안내인(사람들과 이야기)
	"guide_manbok:만복": "npc_manbok",
	"guide_soli:솔이": "npc_soli",
	"official:화성 서리": "npc_seori",
	"official:승정원 승지": "npc_seungji",
	"scholar:첨성대 관리": "npc_cheomseong_official",
	"scholar:경주 첨성대 관측관": "npc_cheomseong_official",
	"merchant:한양 객주": "npc_hanyang_gakju",
	"elder:제주 노인": "npc_jeju_elder",
	"monk:용주사 노승": "npc_yongjusa_monk",
	"monk:불국사 노승": "npc_bulguk_monk",
	"monk:불국사 스님": "npc_bulguk_monk",
	"market_girl:콩쥐": "npc_kongjwi",
	"market_girl:도미 부인": "npc_domi_wife",
	"fisher:도미": "npc_domi",
	"sanggung:허황옥": "npc_heohwangok",
	"sanggung:평강공주": "npc_pyeonggang",
	"elder:평강공주": "npc_pyeonggang",
	"market_girl:단야": "npc_danya",
	"child_boy:서동": "npc_seodong",
	"market_girl:김정호의 딸": "npc_kimjeongho_daughter",
	"scholar:김정호": "cp_c12",
	"hyeongam:안핵사 박규수": "npc_parkgyusu",
	"gisaeng:선녀 무용수": "npc_seonnyeo",
	"scholar:최제우": "npc_choejeu",
	"market_girl:아랑": "npc_arang",  # 한을 다 풀어낸 뒤의 모습(그 전에는 원혼 en_arang)
}

const NPC_COLOR := {
	"official": Color(0.35, 0.42, 0.62), "monk": Color(0.55, 0.45, 0.3), "elder": Color(0.5, 0.48, 0.42), "soldier": Color(0.55, 0.3, 0.28),
	"merchant": Color(0.42, 0.52, 0.35), "shaman": Color(0.65, 0.3, 0.45), "scholar": Color(0.3, 0.45, 0.5), "fisher": Color(0.28, 0.45, 0.58),
	"innkeeper": Color(0.62, 0.48, 0.3), "traveler": Color(0.45, 0.5, 0.45), "sejong_spirit": Color(0.78, 0.62, 0.22), "yisunsin_spirit": Color(0.3, 0.45, 0.7),
}


## emotion → 초상 표정 파일 접미사(portraits/expr/<id>_<표정>.png). who 에 @표정이 있으면 그것이 우선
const EMOTION_EXPR := {"neutral": "", "warm": "joy", "serious": "think", "determined": "resolve", "surprised": "surprise",
	"humorous": "cheer", "sad": "sad", "angry": "angry"}
## 대사 효과음 이름 → 28_audio 효과음(전용 음원이 생기면 28_audio 에 같은 이름을 넣으면 그것을 씀)
const SFX_ALIAS := {
	"se_paper_rustle": "page_turn", "se_sword_draw": "hit", "se_drum_hit": "battle_start", "se_chime": "discover_gong",
	"se_illust_chime_soft": "se_wind_chime", "se_illust_heritage_resonance": "discover_gong",
	"se_illust_folktale_chime": "se_wind_chime", "se_illust_comic_pop": "ui_click",
	"se_illust_compass_chime": "se_scroll_open", "se_illust_sesi_chime": "se_drum_soft",
	"se_illust_craft_reuse": "ui_click", "se_illust_page_turn_chime": "page_turn",
}


## 확장 줄의 화면용 화자(emotion 을 @표정으로)
static func line_who(ln: Dictionary) -> String:
	var who := String(ln.get("who", ""))
	if who.find("@") > 0:
		return who
	var ex := String(EMOTION_EXPR.get(String(ln.get("emotion", "")), ""))
	return who + ("@" + ex if ex != "" else "")


## 주인공 성격별 대사 분기(hero_variants: merchant/eosa/dosa) 또는 기본 text 반환
static func hero_voice_key() -> String:
	var gs := GameState
	if gs.scenario_id == "sc_jeju_mandeok" or gs.class_id == "cls_merchant":
		return "merchant"
	if gs.scenario_id == "sc_nation_tongsinsa" or gs.class_id == "cls_eosa":
		return "eosa"
	if gs.scenario_id == "sc_nation_baekdu_halla" or gs.class_id == "cls_dosa":
		return "dosa"
	return ""


static func line_text(ln: Dictionary) -> String:
	var hv = ln.get("hero_variants", {})
	if typeof(hv) == TYPE_DICTIONARY and not Dictionary(hv).is_empty():
		var vk := hero_voice_key()
		if vk != "" and hv.has(vk) and String(hv[vk]).strip_edges() != "":
			return String(hv[vk])
	return String(ln.get("text", ""))


static func reaction(ln: Dictionary) -> Dictionary:
	var r = ln.get("reaction", {})
	return r if typeof(r) == TYPE_DICTIONARY else {}


## 음원이 아직 없는 se_* 는 이름 속 낱말로 비슷한 기존 효과음을 고른다(없으면 소리 없음)
const SFX_WORDS := [["chime", "discover_gong"], ["bell", "discover_gong"], ["gong", "discover_gong"], ["drum", "battle_start"],
	["foot", "step"], ["step", "step"], ["paper", "page_turn"], ["page", "page_turn"], ["scroll", "page_turn"], ["sword", "hit"],
	["blade", "hit"], ["hit", "hit"], ["coin", "coin"], ["water", "ferry_water"], ["wave", "ferry_water"], ["fire", "camp_fire"], ["horse", "horse"]]


static func sfx_key(s: String) -> String:
	if s == "" or AudioManager.catalog().get("sfx", {}).has(s):
		return s
	if SFX_ALIAS.has(s):
		return String(SFX_ALIAS[s])
	for pair in SFX_WORDS:
		if s.contains(String(pair[0])):
			return String(pair[1])
	return s


## 쉬운 말 풀이(glossary_refs) — 대화창 아래 "※ 말: 풀이"
static func glossary_note(ln: Dictionary) -> String:
	var g: Dictionary = doc().get("glossary", {})
	var out := PackedStringArray()
	for k in ln.get("glossary_refs", []):
		if g.has(String(k)):
			out.append("※ %s: %s" % [String(k), String(g[String(k)])])
	return "  ".join(out)


## 하이라이트 일러스트(illust.needed) — 파일이 아직 없으면 null(평소 배경·초상으로 진행)
static func illust_tex(ln: Dictionary) -> Texture2D:
	var il = ln.get("illust", {})
	if typeof(il) != TYPE_DICTIONARY or not bool(il.get("needed", false)) or il.get("illust_id") == null:
		return null
	return Assets.tex(Assets.ROOT + "illust/%s.png" % String(il["illust_id"]))


## 상황별 대사 줄 목록(kind = minigame_dialogue | battle_dialogue | deliver_dialogue)
static func situational(src: Dictionary, kind: String, part: String) -> Array:
	var k = src.get(kind, {})
	if typeof(k) != TYPE_DICTIONARY:
		return []
	var ls = k.get(part, [])
	return ls.duplicate(true) if typeof(ls) == TYPE_ARRAY else []


## 상황별 대사를 대화 대기열에 올린다. 없으면 false
static func play_situational(src: Dictionary, kind: String, part: String, bg: String, title := "", cb := Callable()) -> bool:
	var ls := situational(src, kind, part)
	if ls.is_empty():
		return false
	GameState.request_dialogue({"bg": bg, "lines": ls, "title": title, "key": "%s:%s:%s" % [title, kind, part]}, cb)
	return true


static func doc() -> Dictionary:
	return DataDB.docs.get("24_story.json", {})


static func narrative(qid: String) -> Dictionary:
	return doc().get("narratives", {}).get("quest:" + qid, {})


## part = intro | outro | step (i = 동선 인덱스)
static func narrative_scene(qid: String, part: String, i: int = -1) -> Dictionary:
	var n := narrative(qid)
	if n.is_empty():
		return {}
	if part == "step":
		var st: Array = n.get("steps", [])
		return st[i] if i >= 0 and i < st.size() else {}
	return n.get(part, {})


## 퀘스트 서사 장면을 대화 대기열에 올린다(없으면 아무것도 안 함)
static func play_quest(qid: String, part: String, i: int = -1) -> void:
	var sc := narrative_scene(qid, part, i)
	if sc.is_empty() or Array(sc.get("lines", [])).is_empty():
		return
	var d := sc.duplicate(true)
	var shown := []  # 줄에 req 가 있으면 조건이 맞을 때만(앞서 고른 선택에 따라 달라지는 여운 줄)
	for ln in Array(d.get("lines", [])):
		if typeof(ln) != TYPE_DICTIONARY or check_req(ln.get("req", {})) == "":
			shown.append(ln)
	d["lines"] = shown
	d["title"] = String(narrative(qid).get("title", ""))
	d["key"] = "quest:%s:%s%s" % [qid, part, "" if i < 0 else str(i)]
	GameState.request_dialogue(d, Callable())


# ---------------------------------------------------------------- 화자
static func split_who(who: String) -> Dictionary:
	var idx := who.rfind("@")
	if idx > 0:
		return {"base": who.substr(0, idx), "expr": who.substr(idx + 1)}
	return {"base": who, "expr": ""}


static func speaker(who: String) -> Dictionary:
	var gs := GameState
	var sp := split_who(who)
	var base := String(sp["base"])
	var expr := String(sp["expr"])
	if base == "" or base == "narration":
		return {"name": "", "portrait": null, "color": Color(0.3, 0.3, 0.3), "role": "narration", "base": base, "expr": expr}
	if base == "hero":
		var nm := gs.hero_name if gs.hero_name != "" else String(DataDB.class_row(gs.class_id).get("name", "나그네"))
		var p: Texture2D = null
		var sc_path := String(DataDB.get_row(gs.scenario_id).get("portrait", "")) if gs.scenario_id != "" else ""
		var stem := sc_path.get_file().get_basename() if sc_path != "" else ("hero_" + gs.class_id)
		if expr != "":
			p = Assets.tex(Assets.ROOT + "portraits/expr/%s_%s.png" % [stem, expr])
		if p == null and sc_path != "":  # 시나리오 주인공 초상(23 시트 portrait) → 직업 초상
			p = Assets.tex(sc_path)
		if p == null:
			p = Assets.portrait("hero_" + gs.class_id)
		return {"name": nm, "portrait": p, "color": Color(0.72, 0.55, 0.28), "role": "hero", "base": base, "expr": expr}
	if base.begins_with("npc:"):
		var parts := base.split(":", false, 2)
		var role := parts[1] if parts.size() > 1 else "elder"
		var nm2 := parts[2] if parts.size() > 2 else role
		PeopleSystem.meet_speaker(base, nm2)
		var pid := String(NAMED_NPC_PORTRAIT.get(role + ":" + nm2, "npc_" + role))
		return {"name": nm2, "portrait": Assets.portrait_expr(pid, expr), "color": NPC_COLOR.get(role, Color(0.45, 0.45, 0.45)), "role": role, "base": base, "expr": expr}
	if base.begins_with("enemy:"):
		base = base.substr(6)
	var row := DataDB.get_row(base)
	PeopleSystem.meet_speaker(base, "")
	var col := Color(0.4, 0.5, 0.6)
	match String(row.get("family", row.get("yu_bul_seon_type", ""))):
		"yu": col = Color(0.3, 0.45, 0.62)
		"bul": col = Color(0.62, 0.45, 0.25)
		"seon": col = Color(0.4, 0.6, 0.45)
	var ep: Texture2D = Assets.tex(Assets.ROOT + "portraits/expr/%s_%s.png" % [base, expr]) if expr != "" else null
	if ep == null:
		ep = Assets.boss_art(base)
	return {"name": String(row.get("name", base)), "portrait": ep, "color": col, "role": "enemy" if row.has("boss_tier") or row.has("enemy_tier") else "companion",
		"base": String(sp["base"]), "expr": expr}


# ---------------------------------------------------------------- 조건
## 조건 사유("" = 충족). req 키: any[대안 req 묶음, 하나만 맞아도 됨] · kin(동행 동료 계통 유·불·선·주지식키|[]) · bond{동료id:친밀도} · job(직능id|[]) · rank · money · items{} · knowledge{} · party(id|[]) · class(id|[]) · flag(이름|!이름|[]) · visited(노드|[])
const VALUE_NAMES := {"uiri": "의리", "silri": "실리", "wonchik": "원칙", "jabi": "자비", "jayu": "자유", "tamgu": "탐구"}


static func check_req(req: Dictionary) -> String:
	var gs := GameState
	if req.is_empty():
		return ""
	if req.has("rank") and gs.rank < int(req["rank"]):
		return "신분 Rank %d 필요" % int(req["rank"])
	if req.has("turf") and RivalSystem.turf(gs.current_region) < int(req["turf"]):  # 이 고장의 내 터(0~100)
		return "이 고장의 %s %d 필요" % [RivalSystem.turf_name(), int(req["turf"])]
	if req.has("money") and gs.money < int(req["money"]):
		return "엽전 %d냥 필요(보유 %d)" % [int(req["money"]), gs.money]
	var items: Dictionary = req.get("items", {})
	for id in items.keys():
		if not gs.has_item(String(id), int(items[id])):
			return "%s ×%d 필요" % [DataDB.display_name(String(id)), int(items[id])]
	var kn: Dictionary = req.get("knowledge", {})
	if not kn.is_empty():
		var pk := gs.party_knowledge()
		var names: Dictionary = DataDB.classes_doc.get("knowledge", {}).get("names", {})
		for k in kn.keys():
			if int(pk.get(k, 0)) < int(kn[k]):
				return "%s 지식 %d 필요(일행 %d)" % [names.get(k, k), int(kn[k]), int(pk.get(k, 0))]
	for cid in as_list(req.get("party", [])):
		if not (cid in gs.party):
			return "%s 동행 필요" % DataDB.display_name(String(cid))
	var cls := as_list(req.get("class", []))
	if not cls.is_empty() and not (gs.class_id in cls):
		return "%s 전용" % " · ".join(PackedStringArray(cls.map(func(c): return String(DataDB.class_row(String(c)).get("name", c)))))
	for f in as_list(req.get("flag", [])):
		var fs := String(f)
		var neg := fs.begins_with("!")
		var key := fs.substr(1) if neg else fs
		if bool(gs.flags.get(key, false)) == neg:
			return "조건 미충족" if not neg else "이미 선택한 길"
	var vq: Dictionary = req.get("value", {})  # {가치관: 최소 누적 횟수} — 지금까지 고른 성향
	for vk in vq.keys():
		if int(gs.flags.get("val_" + String(vk), 0)) < int(vq[vk]):
			return "%s 성향 %d회 이상 필요" % [VALUE_NAMES.get(String(vk), String(vk)), int(vq[vk])]
	var bq: Dictionary = req.get("bond", {})  # {동료id: 최소 친밀도} — 동행 중이어야 함
	for cid in bq.keys():
		if not (cid in gs.party):
			return "%s 동행 필요" % DataDB.display_name(String(cid))
		if CompanionSystem.bond_of(String(cid)) < int(bq[cid]):
			return "%s와(과) 친밀도 %d 필요" % [DataDB.display_name(String(cid)), int(bq[cid])]
	var jb := as_list(req.get("job", []))  # 동행 중인 동료의 직능(job id) 중 하나
	if not jb.is_empty():
		var have := false
		for cid in gs.party:
			if String(CompanionSystem.job_of(String(cid)).get("id", "")) in jb:
				have = true
		if not have:
			return "%s 직능 동료 필요" % " · ".join(PackedStringArray(jb.map(func(j): return CompanionSystem.job_name(String(j)))))
	for nd in as_list(req.get("visited", [])):
		if not gs.visited_nodes.has(String(nd)):
			return "%s 방문 필요" % DataDB.display_name(String(nd))
	var kin := as_list(req.get("kin", []))  # 동행 동료 중 같은 계통(계열 유·불·선 또는 주 지식 키)이 한 명이라도 있으면 충족
	if not kin.is_empty():
		var kin_ok := false
		for cid in gs.party:
			var crow: Dictionary = DataDB.get_row(String(cid))
			if String(crow.get("family", "")) in kin or String(crow.get("primary_knowledge", "")) in kin:
				kin_ok = true
		if not kin_ok:
			var kn_names: Dictionary = DataDB.classes_doc.get("knowledge", {}).get("names", {})
			return "%s 계통 동료 필요" % " · ".join(PackedStringArray(kin.map(func(k): return String(kn_names.get(String(k), k)))))
	var alts := as_list(req.get("any", []))  # 대안 조건 묶음: 하나라도 충족하면 열린다(직업 전용·지식·동료 혼합용)
	if not alts.is_empty():
		var any_ok := false
		var why := []
		for alt in alts:
			var e := check_req(alt) if typeof(alt) == TYPE_DICTIONARY else "조건 오류"
			if e == "":
				any_ok = true
				break
			why.append(e)
		if not any_ok:
			return "다음 중 하나 필요: " + " / ".join(PackedStringArray(why))
	var lm_err := LandmarkSystem.check_req(req)
	if lm_err != "":
		return lm_err
	return ""


## 하나만 적힌 값도 목록으로(조건 공용 — ConditionEval · EventSystem 도 씀)
static func as_list(v) -> Array:
	if typeof(v) == TYPE_ARRAY:
		return v
	if typeof(v) == TYPE_STRING and String(v) != "":
		return [v]
	return []


# ---------------------------------------------------------------- 효과
## effects 키: bond{동료id|"party":±} · knowledge_xp{} · money(±) · money_mult · give{} · take{} · flag(이름|!이름|[]) · reputation · recruit · rumor · homestead(true: 거점 건물 개설)
## 반환: {"money_mult": x} (이벤트 보상 배율처럼 호출한 쪽이 쓰는 값)
static func apply_effects(fx: Dictionary) -> Dictionary:
	var gs := GameState
	var out := {}
	for k in fx.get("knowledge_xp", {}).keys():
		gs.add_knowledge_xp(String(k), int(fx["knowledge_xp"][k]))
	if fx.has("money"):
		var m := int(fx["money"])
		if m < 0:
			gs.money = maxi(0, gs.money + m)
			gs.note("엽전 %d냥 지출" % -m)
		elif m > 0:
			gs.add_money(m)
	var tk: Dictionary = fx.get("take", {})
	for id in tk.keys():
		gs.remove_item(String(id), int(tk[id]))
	var gv: Dictionary = fx.get("give", {})
	for id in gv.keys():
		gs.add_item(String(id), int(gv[id]))
		gs.note("획득: %s ×%d" % [DataDB.display_name(String(id)), int(gv[id])])
	for f in as_list(fx.get("flag", [])):
		var fs := String(f)
		if fs.begins_with("!"):
			gs.flags.erase(fs.substr(1))
		else:
			if fs.begins_with("trace_") and not gs.flags.has(fs):
				PeopleSystem.on_trace(fs.substr(6))
			gs.flags[fs] = true
	var vd: Dictionary = fx.get("value", {})  # 가치관 누적: {가치관: 횟수} — 선택한 성향이 쌓인다(flags 'val_<이름>')
	for vk in vd.keys():
		gs.flags["val_" + String(vk)] = int(gs.flags.get("val_" + String(vk), 0)) + int(vd[vk])
	var bd: Dictionary = fx.get("bond", {})  # 동료 친밀도: {동료id|"party": 증감}
	for k in bd.keys():
		var ids: Array = Array(gs.party) if String(k) == "party" else [String(k)]
		for cid in ids:
			if gs.companions.has(String(cid)):
				CompanionSystem.add_bond(String(cid), int(bd[k]), "선택")
	if bool(fx.get("homestead", false)):  # 1장 끝: 거점 건물을 세운다(OutpostSystem.open_home)
		var he := OutpostSystem.open_home()
		if he != "":
			gs.note(he)
	if fx.has("reputation"):
		gs.note("명성 +%d" % gs.add_reputation(int(fx["reputation"]), gs.current_region))
	for cid in as_list(fx.get("recruit", [])):
		CompanionSystem.add_companion(String(cid), false)
	for ntxt in as_list(fx.get("note", [])):  # 선택 결과 한 줄 기록(소문·여운 등 자유 문장)
		gs.note(String(ntxt))
	for nid in as_list(fx.get("rumor", [])):
		HiddenSystem.add_rumor(String(nid), "이야기 속 소문:")
	for lid in as_list(fx.get("unlock_landmark", [])):
		gs.unlock_landmark(String(lid))
		EventSystem.check_triggers()
	if fx.has("money_mult"):
		out["money_mult"] = float(fx["money_mult"])
	gs.stats_changed.emit()
	return out


## 대화가 끝난 뒤: 고른 선택지의 효과 적용
static func apply_choice(d: Dictionary, choice_id: String) -> Dictionary:
	for c in d.get("choices", []):
		if String(c.get("id", "")) == choice_id:
			if check_req(c.get("req", {})) != "":
				return {}
			GameState.flags["choice:%s" % String(d.get("key", ""))] = choice_id
			return apply_effects(c.get("effects", {}))
	return {}


# ---------------------------------------------------------------- 이벤트 단계 → 장면
## stage.dialogue 가 있으면 그대로, 없으면 text + choices 로 한 장면을 만든다
static func from_stage(eid: String, s: Dictionary) -> Dictionary:
	var d: Dictionary = s.get("dialogue", {}).duplicate(true)
	var node := String(s.get("node", GameState.current_node))
	if d.is_empty():
		var who := String(s.get("who", npc_for(node)))
		# 단계 글("…를 막는다")은 해설이다. 상대가 제 입으로 읽지 않게 하고, 묻는 말인 선택 단계만 상대가 말한다
		var teller := who if String(s.get("action", "talk")) == "choice" else "narration"
		d = {"bg": node, "lines": [{"who": teller, "text": String(s.get("text", ""))}]}
		if s.has("illust"):  # 대사 묶음 없이 글만 있는 장면의 삽화
			d["lines"][0]["illust"] = s["illust"]
		if s.has("choices"):
			d["choices"] = s["choices"]
		d["cast"] = ["hero", who]
	if not d.has("bg"):
		d["bg"] = node
	if not d.has("choices") and s.has("choices"):
		d["choices"] = s["choices"]
	if s.has("illust") and not Array(d.get("lines", [])).is_empty() and not Dictionary(d["lines"][0]).has("illust"):
		d["lines"][0]["illust"] = s["illust"]
	match String(s.get("action", "talk")):   # 행동 직전 대사(미니게임 before · 전투 intro_banter)를 장면 끝에 잇는다
		"minigame":
			d["lines"] = Array(d.get("lines", [])) + situational(s, "minigame_dialogue", "before")
		"battle", "instance":
			d["lines"] = Array(d.get("lines", [])) + situational(s, "battle_dialogue", "intro_banter")
	var shown := []  # 줄에 req 가 있으면 조건이 맞을 때만(앞 이야기에서 고른 선택에 따라 달라지는 줄)
	for ln in Array(d.get("lines", [])):
		if typeof(ln) != TYPE_DICTIONARY or check_req(ln.get("req", {})) == "":
			shown.append(ln)
	d["lines"] = shown
	d["title"] = String(EventSystem.definition(eid).get("name", ""))
	if eid.begins_with("ev_her_") and int(EventSystem.state(eid).get("stage", 0)) == 0:  # 유산 이야기 첫 장면: 그 유산 그림을 함께 보인다
		d["relic"] = eid.trim_prefix("ev_")
	d["key"] = "event:%s:%d" % [eid, int(EventSystem.state(eid).get("stage", 0))]
	return d


const NT_ROLE := {"city": ["official", "아전"], "temple": ["monk", "노승"], "station": ["soldier", "역졸"], "town": ["elder", "촌로"],
	"spring": ["innkeeper", "주모"], "fort": ["soldier", "군관"], "scenic": ["traveler", "유람객"], "tomb": ["official", "능참봉"],
	"seowon": ["scholar", "유생"], "shrine": ["shaman", "무녀"], "stupa": ["monk", "노승"], "ruin": ["elder", "촌로"],
	"wreck": ["fisher", "어부"], "beacon": ["soldier", "봉수군"]}


static func npc_for(node_id: String) -> String:
	var t := String(DataDB.get_row(DataDB.node_of(node_id)).get("type", "town"))
	var r: Array = NT_ROLE.get(t, ["elder", "촌로"])
	return "npc:%s:%s" % [r[0], r[1]]


## 배경 텍스처: 노드 전용 삽화 → 공식 노드 삽화 → 노드 유형 배경 → null(색 배경)
static func background(bg: String) -> Texture2D:
	if bg.begins_with("res://"):
		var direct := Assets.tex(bg)
		if direct != null:
			return direct
		# 직접 지정한 그림이 없으면 지금 있는 곳의 그림 → 유형 배경으로 대신한다(빈 화면 방지)
		var cur := GameState.current_node
		var alt := Assets.tex("res://assets/scenes/nodes/%s.png" % cur)
		if alt == null:
			alt = type_background(cur)
		return alt
	var lm := DataDB.landmark(bg)
	if not lm.is_empty():
		return Assets.tex(LandmarkSystem.bg_path(lm))
	var nid := DataDB.node_of(bg)
	var t := Assets.tex("res://assets/scenes/nodes/%s.png" % nid)
	if t == null and bg != nid:
		t = Assets.tex("res://assets/scenes/heritage/%s.png" % bg)
	if t == null:
		var ill := String(DataDB.get_row(nid).get("official", {}).get("illustration", ""))
		if ill != "":
			t = Assets.tex(ill)
	if t == null:
		t = type_background(nid)
	return t


const MOUNTAIN_REGIONS := ["MAP_03", "MAP_04", "MAP_05", "MAP_14", "MAP_15", "MAP_16"]


## 전용 그림이 없는 곳이 함께 쓰는 유형 배경. <유형>.png 는 검은 돌담이 있는 제주 풍경이라 뭍에서는 <유형>_1~3.png 를 쓴다
static func type_background(nid: String) -> Texture2D:
	var row := DataDB.get_row(nid)
	var type := String(row.get("type", "town"))
	if String(row.get("region", "")) != "MAP_17":
		var no := absi(hash(nid)) % 3 + 1
		if type == "town":  # 마을은 자리에 맞춘다: 포구 → 바닷가, 산이 많은 권역 → 산골, 나머지 → 들
			no = 3 if "ferry" in row.get("facilities", []) else (2 if String(row.get("region", "")) in MOUNTAIN_REGIONS else 1)
		elif type == "temple":  # 2번은 단풍 든 절, 온천 3번은 눈 온 온천이라 그 철에만 쓴다
			no = 2 if GameState.season() == 2 else (1 if no == 2 else no)
		elif type == "spring":
			no = 3 if GameState.season() == 3 else (1 if no == 3 else no)
		for k in [no, 1]:
			var t := Assets.tex("res://assets/scenes/%s_%d.png" % [type, k])
			if t != null:
				return t
	return Assets.tex("res://assets/scenes/%s.png" % type)


const BG_COLOR := {"city": Color(0.22, 0.2, 0.26), "town": Color(0.26, 0.24, 0.18), "temple": Color(0.2, 0.24, 0.18), "stupa": Color(0.22, 0.22, 0.2),
	"scenic": Color(0.16, 0.26, 0.28), "fort": Color(0.26, 0.18, 0.16), "station": Color(0.24, 0.2, 0.16), "shrine": Color(0.26, 0.14, 0.2),
	"tomb": Color(0.16, 0.2, 0.16), "seowon": Color(0.18, 0.2, 0.26), "ruin": Color(0.22, 0.2, 0.18), "wreck": Color(0.12, 0.18, 0.26),
	"spring": Color(0.24, 0.2, 0.2), "beacon": Color(0.26, 0.16, 0.12)}


static func background_color(bg: String) -> Color:
	return BG_COLOR.get(String(DataDB.get_row(DataDB.node_of(bg)).get("type", "")), Color(0.16, 0.14, 0.12))
