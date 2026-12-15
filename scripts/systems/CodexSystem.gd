class_name CodexSystem
extends RefCounted
## 팔도 도감 누적 마일스톤 · 6대 분류 컬렉션 · 《답사록》(rec_*) 수집 패시브 시스템.

const MILESTONES := [
	{"count": 15, "title": "초보 답사가", "bonus": {"reputation_gain": 0.03}},
	{"count": 40, "title": "팔도 기록자", "bonus": {"reputation_gain": 0.05, "knowledge_xp": 0.05}},
	{"count": 80, "title": "강호 박물학자", "bonus": {"reputation_gain": 0.08, "knowledge_xp": 0.10, "trade_price": 0.03}},
	{"count": 150, "title": "규장각 외사관", "bonus": {"reputation_gain": 0.12, "knowledge_xp": 0.15, "trade_price": 0.05, "speed_mult": 1.05}},
	{"count": 250, "title": "대동지리 편찬관", "bonus": {"reputation_gain": 0.16, "knowledge_xp": 0.20, "trade_price": 0.08, "speed_mult": 1.08, "atk_pct": 0.05, "def_pct": 0.05}},
	{"count": 400, "title": "팔도 국보 감식가", "bonus": {"reputation_gain": 0.20, "knowledge_xp": 0.25, "trade_price": 0.10, "speed_mult": 1.12, "atk_pct": 0.08, "def_pct": 0.08, "res_all": 0.05}},
	{"count": 521, "title": "대동여지 완성자", "bonus": {"reputation_gain": 0.25, "knowledge_xp": 0.30, "trade_price": 0.12, "speed_mult": 1.15, "atk_pct": 0.12, "def_pct": 0.12, "res_all": 0.08}},
]

const CATEGORIES := [
	{"id": "architecture", "name": "건축·석조", "tiers": [
		{"pct": 0.25, "bonus": {"def_pct": 0.02}, "desc": "방어 +2%"},
		{"pct": 0.60, "bonus": {"def_pct": 0.05}, "desc": "방어 +5%"},
		{"pct": 1.00, "bonus": {"def_pct": 0.08, "hp_pct": 0.05}, "desc": "방어 +8% · 체력 +5%"},
	]},
	{"id": "metal", "name": "금속 공예", "tiers": [
		{"pct": 0.25, "bonus": {"atk_pct": 0.02}, "desc": "공격 +2%"},
		{"pct": 0.60, "bonus": {"atk_pct": 0.05}, "desc": "공격 +5%"},
		{"pct": 1.00, "bonus": {"atk_pct": 0.08}, "desc": "공격 +8%"},
	]},
	{"id": "folk_craft", "name": "민속·불상 공예", "tiers": [
		{"pct": 0.25, "bonus": {"res_all": 0.02}, "desc": "모든 내성 +2%"},
		{"pct": 0.60, "bonus": {"res_all": 0.05}, "desc": "모든 내성 +5%"},
		{"pct": 1.00, "bonus": {"res_all": 0.08, "capture_rate": 0.05}, "desc": "모든 내성 +8% · 포획 +5%"},
	]},
	{"id": "document", "name": "전적·기록", "tiers": [
		{"pct": 0.25, "bonus": {"knowledge_xp": 0.04}, "desc": "지식XP +4%"},
		{"pct": 0.60, "bonus": {"knowledge_xp": 0.08}, "desc": "지식XP +8%"},
		{"pct": 1.00, "bonus": {"knowledge_xp": 0.12, "reputation_gain": 0.04}, "desc": "지식XP +12% · 명성 +4%"},
	]},
	{"id": "ceramic_specialty", "name": "도자·특산", "tiers": [
		{"pct": 0.25, "bonus": {"trade_price": 0.02}, "desc": "교역가 +2%"},
		{"pct": 0.60, "bonus": {"trade_price": 0.05}, "desc": "교역가 +5%"},
		{"pct": 1.00, "bonus": {"trade_price": 0.08, "carry_capacity": 20.0}, "desc": "교역가 +8% · 적재 +20"},
	]},
	{"id": "scenic", "name": "명승·절경", "tiers": [
		{"pct": 0.25, "bonus": {"speed_mult": 1.03}, "desc": "이동속도 +3%"},
		{"pct": 0.60, "bonus": {"speed_mult": 1.06}, "desc": "이동속도 +6%"},
		{"pct": 1.00, "bonus": {"speed_mult": 1.10, "fatigue_gain": -0.05}, "desc": "이동속도 +10% · 피로감소 5%"},
	]},
]


static func discovered_heritage_ids() -> Array:
	var out := []
	for k in GameState.heritage_state.keys():
		var sid := String(k)
		if sid.begins_with("_"):
			continue
		if DataDB.sheet_of(sid) == "01_heritage.json:heritage":
			out.append(sid)
	return out


static func discovered_count() -> int:
	return discovered_heritage_ids().size()


static func current_milestone() -> Dictionary:
	var cnt := discovered_count()
	var best := {"count": 0, "title": "견습 순례자", "bonus": {}}
	for m in MILESTONES:
		if cnt >= int(m["count"]):
			best = m
	return best


static func next_milestone() -> Dictionary:
	var cnt := discovered_count()
	for m in MILESTONES:
		if cnt < int(m["count"]):
			return m
	return {}


static func rec_progress() -> Dictionary:
	var total := 0
	var have := 0
	var hs := GameState.heritage_state
	for h in DataDB.heritage_list():
		if String(h.get("reward", "")).begins_with("rec_"):
			total += 1
			if hs.has(String(h["id"])):
				have += 1
	var steps := mini(35, int(have / 10))
	return {
		"have": have,
		"total": total,
		"steps": steps,
		"rep_bonus": float(steps) * 0.005,
		"hp_bonus": float(steps),
	}


static func category_rows() -> Array:
	var hs := GameState.heritage_state
	var totals := {}
	var haves := {}
	for h in DataDB.heritage_list():
		var c := String(h.get("category", ""))
		totals[c] = int(totals.get(c, 0)) + 1
		if hs.has(String(h["id"])):
			haves[c] = int(haves.get(c, 0)) + 1
	var out := []
	for cfg in CATEGORIES:
		var cid := String(cfg["id"])
		var tot := maxi(1, int(totals.get(cid, 0)))
		var hv := int(haves.get(cid, 0))
		var pct := float(hv) / float(tot)
		var best_tier := 0
		var best_bonus := {}
		var best_desc := "미달성 (25%부터 해금)"
		var tiers: Array = cfg["tiers"]
		for i in tiers.size():
			if pct >= float(tiers[i]["pct"]):
				best_tier = i + 1
				best_bonus = tiers[i]["bonus"]
				best_desc = String(tiers[i]["desc"])
		out.append({
			"id": cid, "name": String(cfg["name"]), "have": hv, "total": tot,
			"pct": pct, "tier": best_tier, "bonus": best_bonus, "desc": best_desc, "tiers": tiers,
		})
	return out


static func _merge_bonus(acc: Dictionary, add: Dictionary) -> void:
	for k in add.keys():
		var key := String(k)
		if key.ends_with("_mult"):
			acc[key] = float(acc.get(key, 1.0)) * float(add[k])
		else:
			acc[key] = float(acc.get(key, 0.0)) + float(add[k])


static func bonus_totals() -> Dictionary:
	var out := {}
	var ms := current_milestone()
	_merge_bonus(out, ms.get("bonus", {}))
	for row in category_rows():
		_merge_bonus(out, row.get("bonus", {}))
	var rp := rec_progress()
	if int(rp["steps"]) > 0:
		_merge_bonus(out, {"reputation_gain": float(rp["rep_bonus"]), "codex_flat_hp": float(rp["hp_bonus"])})
	return out


static func format_bonuses(b: Dictionary) -> String:
	if b.is_empty():
		return "없음 (유산 15건 또는 《답사록》 10권부터 활성화)"
	var parts := PackedStringArray()
	if float(b.get("reputation_gain", 0.0)) > 0.0:
		parts.append("명성 +%.1f%%" % (float(b["reputation_gain"]) * 100.0))
	if float(b.get("knowledge_xp", 0.0)) > 0.0:
		parts.append("지식XP +%d%%" % int(round(float(b["knowledge_xp"]) * 100.0)))
	if float(b.get("trade_price", 0.0)) > 0.0:
		parts.append("교역가 +%d%%" % int(round(float(b["trade_price"]) * 100.0)))
	if float(b.get("speed_mult", 1.0)) > 1.001:
		parts.append("이동속도 +%d%%" % int(round((float(b["speed_mult"]) - 1.0) * 100.0)))
	if float(b.get("codex_flat_hp", 0.0)) > 0.0:
		parts.append("최대체력 +%d" % int(round(float(b["codex_flat_hp"]))))
	if float(b.get("hp_pct", 0.0)) > 0.0:
		parts.append("체력 +%d%%" % int(round(float(b["hp_pct"]) * 100.0)))
	if float(b.get("atk_pct", 0.0)) > 0.0:
		parts.append("공격 +%d%%" % int(round(float(b["atk_pct"]) * 100.0)))
	if float(b.get("def_pct", 0.0)) > 0.0:
		parts.append("방어 +%d%%" % int(round(float(b["def_pct"]) * 100.0)))
	if float(b.get("res_all", 0.0)) > 0.0:
		parts.append("내성 +%d%%" % int(round(float(b["res_all"]) * 100.0)))
	if float(b.get("carry_capacity", 0.0)) > 0.0:
		parts.append("적재 +%d" % int(round(float(b["carry_capacity"]))))
	if float(b.get("capture_rate", 0.0)) > 0.0:
		parts.append("포획 +%d%%" % int(round(float(b["capture_rate"]) * 100.0)))
	if float(b.get("fatigue_gain", 0.0)) < 0.0:
		parts.append("피로감소 %d%%" % int(round(-float(b["fatigue_gain"]) * 100.0)))
	return " · ".join(parts) if not parts.is_empty() else "없음"

## 적 도감 기록: how = "kill" | "capture"
static func record_enemy(id: String, how: String) -> void:
	if id == "":
		return
	var rec: Dictionary = GameState.bestiary.get(id, {})
	rec[how] = int(rec.get(how, 0)) + 1
	GameState.bestiary[id] = rec
