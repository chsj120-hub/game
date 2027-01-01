class_name InventoryText
extends RefCounted
## 배낭 상세 설명 글 (GridInventoryModal 에서 분리).


## 설명이 이름으로 시작하면 이름을 떼고 괄호 속 수치만 남긴다
static func _skill_desc(sk: Dictionary) -> String:
	var d := String(sk.get("desc", "")).trim_prefix("패시브: ")
	var nm := String(sk.get("name", ""))
	return d.trim_prefix(nm).strip_edges() if nm != "" and d.begins_with(nm) else d


## 장비가 주는 패시브·액티브(고정 + 제작으로 붙은 것)를 한 줄씩. 같은 종류는 높은 등급만 켜진다는 안내 포함.
static func _gear_effect_lines(host, id: String) -> PackedStringArray:
	var r := DataDB.get_row(id)
	var out := PackedStringArray()
	var mods: Dictionary = GameState.item_mods.get(id, {})
	var pas: Array = []
	var act: Array = []
	if String(r.get("passive_skill", "")) != "":
		pas.append(String(r["passive_skill"]))
	var gr: Dictionary = r.get("granted_skills", {})
	if String(gr.get("passive", "")) != "":
		pas.append(String(gr["passive"]))
	if String(gr.get("active", "")) != "":
		act.append(String(gr["active"]))
	for p in mods.get("passive", []):
		pas.append(String(p))
	if String(mods.get("active", "")) != "":
		act.append(String(mods["active"]))
	for sid in pas:
		var sk := DataDB.skill(sid)
		if sk.get("gear_only", false) or String(sk.get("owner", "")) == "gear" or String(sk.get("group", "")) != "":
			out.append("◇ 패시브 「%s」 %s" % [String(sk.get("name", sid)), String(sk.get("desc", "")).trim_prefix("패시브: ")])
	for sid in act:
		var sk := DataDB.skill(sid)
		out.append("◆ 기술 「%s」 %s — 빈자리가 있으면 저절로 끼우고, 없으면 [기술]에서 갈아 끼웁니다" % [String(sk.get("name", sid)), host._skill_desc(sk)])
	if String(mods.get("element", "")) != "" and host.ELEMENT_KO.has(String(mods["element"])):
		out.append("◇ 제작 속성: %s" % host.ELEMENT_KO[String(mods["element"])])
	if not out.is_empty():
		out.append("같은 종류의 패시브·기술은 가장 높은 등급 하나만 켜집니다.")
	return out


static func _traits_text(host, id: String) -> String:
	var r := DataDB.get_row(id)
	var parts := PackedStringArray()
	var el := String(r.get("element", "none"))
	if host.ELEMENT_KO.has(el):
		parts.append("%s 속성" % host.ELEMENT_KO[el])
	var af := String(r.get("affinity", "none"))
	if host.AFF_KO.has(af):
		parts.append("%s 계열" % host.AFF_KO[af])
	var cr: Array = r.get("class_restriction", [])
	if not cr.is_empty():
		parts.append("/".join(PackedStringArray(cr.map(func(c): return DataDB.display_name(String(c))))) + " 전용")
	var ps := String(r.get("passive_skill", ""))
	if ps != "":
		parts.append("특기 「%s」" % String(DataDB.skill(ps).get("name", ps)))
	return " · ".join(parts)


static func _compare_text(host, a_id: String, b_id: String) -> String:
	var a: Dictionary = DataDB.get_row(a_id).get("stats", {})
	var b: Dictionary = DataDB.get_row(b_id).get("stats", {})
	var keys := a.keys()
	for k in b.keys():
		if not (k in keys):
			keys.append(k)
	var parts := PackedStringArray()
	for k in keys:
		var d := float(a.get(k, 0)) - float(b.get(k, 0))
		if absf(d) < 0.001:
			continue
		var pct := maxf(absf(float(a.get(k, 0))), absf(float(b.get(k, 0)))) < 1.0
		parts.append("%s %s%d%s" % [host.STAT_KO.get(k, k), "▲" if d > 0 else "▼", int(round(absf(d) * (100 if pct else 1))), "%" if pct else ""])
	return " · ".join(parts)


static func _stats_text(host, id: String) -> String:
	var r := DataDB.get_row(id)
	var parts := PackedStringArray()
	for key in ["stats", "buffs"]:
		var d = r.get(key, {})
		if d is Dictionary:
			for k in d.keys():
				var val = d[k]
				if not (val is float or val is int):
					continue
				var pct: bool = absf(float(val)) < 1.0
				parts.append("%s %s%s" % [host.STAT_KO.get(k, k), "+" if float(val) > 0 else "", ("%d%%" % int(round(float(val) * 100))) if pct else str(int(round(float(val))))])
	if r.has("v_mount"):
		parts.append("탈것 속도 %d" % int(r["v_mount"]))
	if float(r.get("satiety", 0)) > 0:
		parts.append("포만 +%d" % int(r["satiety"]))
	return " · ".join(parts)
