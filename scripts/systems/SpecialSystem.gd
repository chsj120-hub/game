class_name SpecialSystem
extends RefCounted
## 특수 행동: 고른 적 하나에게 돈·물건·말·의식을 써서 싸우지 않고 물리친다. 보스는 몇 턴 약해지기만 한다.
## 단추 표시·실행·도감이 모두 check()/cost() 를 함께 쓴다(보이는 비용과 내는 비용이 갈라지지 않게).
## 값: 00_overview battle.special · 적마다의 방법: 12_enemies gimmicks · 설명: docs/적_등장_규칙.md 10

const ITEM_TYPES := ["lure", "ward"]
const TALK_TYPES := ["persuade", "riddle", "debate", "purify"]
const BUFF_TAG := "special"


static func cfg() -> Dictionary:
	return DataDB.overview.get("battle", {}).get("special", {})


static func methods(id: String) -> Array:
	return DataDB.get_row(id).get("gimmicks", [])


## 방법 구분 이름. 같은 종류라도 물건이 다르면 다른 방법이다
static func key(g: Dictionary) -> String:
	var t := String(g.get("type", ""))
	return "%s:%s" % [t, String(g.get("item", ""))] if t in ITEM_TYPES else t


## 아는 것을 나누는 무리: 변종은 원종을 따라가되, 계통이 다르거나 통하는 방법이 하나도 겹치지 않으면 따로 센다
static func family(id: String) -> String:
	var cur := id
	for _i in 4:
		var row := DataDB.get_row(cur)
		var base := String(row.get("variant_of", ""))
		var b := DataDB.get_row(base) if base != "" else {}
		if b.is_empty() or b.get("kind", "") != row.get("kind", ""):
			return cur
		var keys := methods(base).map(func(g): return key(g))
		if not methods(cur).any(func(g): return key(g) in keys):
			return cur
		cur = base
	return cur


# ------------------------------------------------------------ 비용과 조건
static func _tier_val(name: String, tier: int, fallback: int) -> int:
	var a: Array = cfg().get(name, [])
	return int(a[clampi(tier, 1, a.size()) - 1]) if not a.is_empty() else fallback


## 같은 싸움에서 이미 한 무리를 물러나게 했으면, 다음 적은 값을 더 부른다(돈·물건만)
static func crowd_mult(engine: CTBEngine) -> float:
	return float(cfg().get("crowd_mult", 1.5)) if engine != null and engine.driven_off > 0 else 1.0


## 이 적에게 이 방법을 쓸 때 드는 것 {ap, money, item, qty, fatigue, rank}. 싸움 중이면 engine 을 함께 넘긴다
static func cost(g: Dictionary, row: Dictionary, engine: CTBEngine = null) -> Dictionary:
	var c := {"ap": 1, "money": 0, "item": "", "qty": 0, "fatigue": 0, "rank": 0}
	var t := String(g.get("type", ""))
	var tier := int(row.get("tier", 1))
	if t == "bribe":
		c["money"] = int(round(int(g.get("money", 0)) * float(GameState.class_passive().get("bribe_mult", 1.0)) * crowd_mult(engine)))
	elif t in ITEM_TYPES:
		c["item"] = String(g.get("item", ""))
		c["qty"] = int(ceil(int(g.get("qty", 1)) * crowd_mult(engine)))
	else:
		c["ap"] = _tier_val("talk_ap", tier, 1)
	if t == "persuade":
		var bonus := float(GameState.buff_totals().get("persuade_bonus", 0.0))
		c["fatigue"] = int(round(_tier_val("persuade_fatigue", tier, 5) * clampf(1.0 - bonus, 0.0, 1.0)))
		if not GameState.class_passive().get("persuade_any_rank", false):
			c["rank"] = maxi(1, int(g.get("min_rank", 1)) - (1 if bonus > 0.0 else 0))
	return c


static func cost_text(c: Dictionary) -> String:
	var p := PackedStringArray()
	if int(c["money"]) > 0:
		p.append("%d냥" % int(c["money"]))
	if String(c["item"]) != "":
		p.append("%s %d" % [DataDB.display_name(String(c["item"])), int(c["qty"])])
	if int(c["fatigue"]) > 0:
		p.append("피로 +%d" % int(c["fatigue"]))
	return " · ".join(p)


static func method_name(g: Dictionary, row: Dictionary) -> String:
	var kind := String(row.get("kind", ""))
	match String(g.get("type", "")):
		"bribe": return "뇌물"
		"lure": return "건네기" if kind == "human" else "달래기"
		"ward": return "제령" if kind in ["ghost", "yokai"] else "쫓기"
		"persuade": return "설득"
		"riddle": return "수수께끼 문답"
		"debate": return "삼도 문답"
		"purify": return "제령 장단"
	return String(g.get("type", ""))


## 지금 쓸 수 있는가. {ok, why, cost}. used = 이 싸움에서 이미 쓴 방법({"uid:방법": true})
static func check(g: Dictionary, target: Combatant, engine: CTBEngine, ap: int, used: Dictionary) -> Dictionary:
	var c := cost(g, DataDB.get_row(target.id), engine)
	var why := ""
	var item := String(c["item"])
	var have := int(engine.items.get(item, 0)) if item != "" else 0
	var money := GameState.money - engine.money_spent
	var req := String(g.get("requires_item", ""))
	if used.has("%d:%s" % [target.uid, key(g)]):
		why = "이 싸움에서는 이미 썼음"
	elif debuff_turns(target) > 0:
		why = "이미 약해져 있음(%d턴)" % debuff_turns(target)
	elif int(c["rank"]) > GameState.rank:
		why = "신분 %d 필요" % int(c["rank"])
	elif req != "" and not engine.items.keys().any(func(k): return DataDB.base_id(String(k)) == req and int(engine.items[k]) > 0):
		why = "%s 필요" % DataDB.display_name(req)
	elif int(c["money"]) > money:
		why = "엽전 %d냥 모자람" % (int(c["money"]) - money)
	elif item != "" and have < int(c["qty"]):
		why = "%d개 모자람 · 가진 것 %d" % [int(c["qty"]) - have, have]
	elif int(c["ap"]) > ap:
		why = "행동력 %d 필요" % int(c["ap"])
	return {"ok": why == "", "why": why, "cost": c, "used": used.has("%d:%s" % [target.uid, key(g)])}


## 물건은 engine.items 에서만 뺀다 — 가방에는 싸움이 끝날 때 한꺼번에 반영된다(물약과 같은 길)
static func pay(c: Dictionary, engine: CTBEngine, actor: Combatant) -> void:
	engine.money_spent += int(c["money"])
	if String(c["item"]) != "":
		engine.items[c["item"]] = int(engine.items.get(c["item"], 0)) - int(c["qty"])
	if int(c["fatigue"]) > 0:
		GameState.fatigue = clampf(GameState.fatigue + int(c["fatigue"]), 0.0, 100.0)
	spend_ap(actor, int(c["ap"]))


static func spend_ap(actor: Combatant, n: int) -> void:
	actor.ap -= n
	actor.spent += n


static func debuff_turns(c: Combatant) -> int:
	var t := 0
	for b in c.buffs:
		if String(b.get("src", "")) == BUFF_TAG:
			t = maxi(t, int(b["turns"]))
	return t


## 보스에게 통했을 때 떨어지는 공격·방어 {atk_pct, def_pct}
static func boss_debuff(g: Dictionary) -> Dictionary:
	return g.get("boss", cfg().get("boss_debuff", {"atk_pct": -0.2, "def_pct": -0.15}))


static func boss_turns() -> int:
	return int(cfg().get("boss_turns", 3))


static func effect_text(g: Dictionary, row: Dictionary) -> String:
	if int(row.get("boss_tier", 0)) <= 0:
		return "싸움을 그만두고 물러난다"
	var d := boss_debuff(g)
	var p := PackedStringArray()
	for pair in [["atk_pct", "공격"], ["def_pct", "방어"]]:
		if float(d.get(pair[0], 0.0)) != 0.0:
			p.append("%s −%d%%" % [pair[1], int(round(-float(d[pair[0]]) * 100.0))])
	return "%d턴 동안 %s" % [boss_turns(), " · ".join(p)]


# ------------------------------------------------------------ 아는 것(도감)
## 무리 기록 {known: [방법], no: [안 통한 물건 id | "money"], n: 싸운 횟수, look: 기색을 살폈나}
static func rec(id: String) -> Dictionary:
	return GameState.enemy_lore.get(family(id), {})


static func _rec_mut(id: String) -> Dictionary:
	var f := family(id)
	if not GameState.enemy_lore.has(f):
		GameState.enemy_lore[f] = {"known": [], "no": [], "n": 0, "look": false}
	return GameState.enemy_lore[f]


static func knows(id: String, g: Dictionary) -> bool:
	return key(g) in rec(id).get("known", [])


static func known(id: String) -> Array:
	return methods(id).filter(func(g): return knows(id, g))


static func unknown(id: String) -> Array:
	return methods(id).filter(func(g): return not knows(id, g))


## 새로 알게 되면 true
static func learn(id: String, g: Dictionary) -> bool:
	if knows(id, g):
		return false
	_rec_mut(id)["known"].append(key(g))
	return true


static func refused(id: String, what: String) -> bool:
	return what in rec(id).get("no", [])


static func refuse(id: String, what: String) -> void:
	if not refused(id, what):
		_rec_mut(id)["no"].append(what)


static func looked(id: String) -> bool:
	return bool(rec(id).get("look", false))


static func look(id: String) -> void:
	_rec_mut(id)["look"] = true
	for g in methods(id):
		if String(g.get("type", "")) in TALK_TYPES:
			learn(id, g)


## 기색을 살핀 뒤 보이는 실마리(아직 모르는 방법만)
static func clue_text(id: String) -> String:
	var likes := PackedStringArray()
	var hates := PackedStringArray()
	for g in unknown(id):  # 두 물건의 실마리가 같을 수 있다(민물고기·명태 → 비린 생선)
		var word := "엽전 소리" if g["type"] == "bribe" else String(g.get("clue", ""))
		var to := hates if g["type"] == "ward" else likes
		if word != "" and not (word in to):
			to.append(word)
	var p := PackedStringArray()
	if not likes.is_empty():
		p.append("%s에 마음이 끌리는 듯하다" % "·".join(likes))
	if not hates.is_empty():
		p.append("%s 꺼리는 기색이다" % TownsfolkSystem._j("·".join(hates), "을", "를"))
	return " / ".join(p)


## 한 싸움이 끝났을 때(도망친 싸움은 세지 않는다). 몇 번 싸우면 하나, 더 싸우면 모두 알게 된다
static func note_fights(ids: Array) -> void:
	var steps: Array = cfg().get("lore_fights", [3, 6])
	var done := {}
	for raw in ids:
		var id := String(raw)
		var f := family(id)
		if done.has(f) or methods(id).is_empty():
			continue
		done[f] = true
		var r := _rec_mut(id)
		r["n"] = int(r.get("n", 0)) + 1
		var n := int(r["n"])
		var left := unknown(id)
		if left.is_empty():
			continue
		var got := []
		if n >= int(steps[1]):
			got = left
		elif n == int(steps[0]):
			got = [left[0]]
		for g in got:
			learn(id, g)
			GameState.note("【적 도감】 %d번 싸워 보니 알겠다 — %s" % [n, tip_text(id, g)])


static func fights(id: String) -> int:
	return int(rec(id).get("n", 0))


## 비용 + 갖춰야 할 것(신분·장비) — 도감과 소문에 적는 글
static func need_text(g: Dictionary, row: Dictionary) -> String:
	var c := cost(g, row)
	var p := PackedStringArray()
	if int(c["rank"]) > 1:
		p.append("신분 %d 이상" % int(c["rank"]))
	if String(g.get("requires_item", "")) != "":
		p.append("%s 지님" % DataDB.display_name(String(g["requires_item"])))
	var ct := cost_text(c)
	if ct != "":
		p.append(ct)
	return " · ".join(p)


static func tip_text(id: String, g: Dictionary) -> String:
	var row := DataDB.get_row(id)
	var ct := need_text(g, row)
	return "%s: %s%s. %s" % [String(row.get("name", id)), method_name(g, row), "(%s)" % ct if ct != "" else "", String(g.get("note", ""))]


## 도감에 적는 줄
static func codex_lines(id: String) -> PackedStringArray:
	var row := DataDB.get_row(id)
	var out := PackedStringArray()
	for g in known(id):
		var ct := need_text(g, row)
		out.append("· %s%s — %s" % [method_name(g, row), "(%s)" % ct if ct != "" else "", String(g.get("note", ""))])
	var left := unknown(id).size()
	if left > 0:
		var steps: Array = cfg().get("lore_fights", [3, 6])
		var n := fights(id)
		var next := int(steps[0]) if n < int(steps[0]) else int(steps[1])
		out.append("· 모르는 방법 %d가지 — %d번 더 싸우거나 소문·병영에서 알 수 있다" % [left, maxi(1, next - n)])
	return out


# ------------------------------------------------------------ 소문·병영
## 이 고장에서 만날 만한 적 가운데 아직 모르는 방법이 남은 것. 싸워 본 적이 먼저, 그다음은 날마다 바뀌는 순서
static func lore_candidates(region: String) -> Array:
	var out := []
	var seen := {}
	for e in DataDB.table("12_enemies.json", "enemies"):
		var id := String(e["id"])
		var regs: Array = e.get("spawn_conditions", {}).get("regions", [])
		if e.get("quest_only") or int(e.get("tier", 1)) > GameState.rank + 1 or not ("*" in regs or region in regs):
			continue
		if seen.has(family(id)) or unknown(id).is_empty():
			continue
		seen[family(id)] = true
		out.append(id)
	var day := GameState.day()
	out.sort_custom(func(a, b):
		var fa := fights(a) > 0
		var fb := fights(b) > 0
		return fa if fa != fb else hash("%s%d" % [a, day]) < hash("%s%d" % [b, day]))
	return out


## 방법 하나를 전해 듣고 도감·단서에 적는다 {name 적 이름, say 말로 하는 이야기, tip 도감에 적는 글}. 들을 것이 없으면 {}
static func hear() -> Dictionary:
	var c := lore_candidates(GameState.current_region)
	if c.is_empty():
		return {}
	var id := String(c[0])
	var g: Dictionary = unknown(id)[0]
	learn(id, g)
	var tip := tip_text(id, g)
	GameState.add_hint("적의 약점", tip)
	return {"name": DataDB.display_name(id), "say": String(g.get("note", "")), "tip": tip}


## 주막 소문·고을 사람에게서 듣는 것은 하루 한 번
static func hear_daily() -> Dictionary:
	if int(GameState.daily_limits.get("enemy_lore", -1)) == GameState.day():
		return {}
	var h := hear()
	if not h.is_empty():
		GameState.daily_limits["enemy_lore"] = GameState.day()
	return h


## 들은 이야기를 대화 줄로
static func hear_lines(h: Dictionary, who: String) -> Array:
	return [{"who": who, "text": "참, 길에서 %s 만나거든 이 옛말을 떠올리시오. 「%s」" % [TownsfolkSystem._j(String(h["name"]), "을", "를"), h["say"]]},
		{"who": "narration", "text": "【적 도감】 %s" % h["tip"]}]


static func barracks_cost() -> int:
	var c := lore_candidates(GameState.current_region)
	return 0 if c.is_empty() else int(cfg().get("barracks", {}).get("cost_per_tier", 15)) * int(DataDB.get_row(String(c[0])).get("tier", 1))


static func barracks_action() -> Dictionary:
	var n := lore_candidates(GameState.current_region).size()
	return {"id": "enemy_lore", "text": "군관에게 적의 약점 묻기", "disabled": n == 0,
		"hint": "이 고장 적의 약점은 모두 안다" if n == 0 else "%d냥 · %d분 · 더 들을 적 %d무리" % [barracks_cost(), int(cfg().get("barracks", {}).get("minutes", 60)), n]}


## {err, tip}
static func ask_barracks() -> Dictionary:
	var price := barracks_cost()
	if price <= 0:
		return {"err": "이 고장 적의 약점은 모두 들었습니다", "tip": ""}
	if not GameState.spend_money(price):
		return {"err": "비용(%d냥) 부족" % price, "tip": ""}
	var h := hear()
	GameState.advance_minutes(int(cfg().get("barracks", {}).get("minutes", 60)))
	return {"err": "", "tip": String(h.get("tip", ""))}


# ------------------------------------------------------------ 도주 벌칙
## 도망쳤을 때 잃는 것 {minutes, fatigue}. 고갯길은 출발한 곳으로 돌아가는 것이 벌칙이라 따로 없다
static func flee_cost(inst: Dictionary) -> Dictionary:
	if String(inst.get("pass", "")) != "":
		return {}
	var c: Dictionary = DataDB.overview.get("battle", {}).get("flee_cost", {})
	return c.get("mountain" if String(inst.get("terrain", "")) == "mountain" else "road", {})


static func flee_text(inst: Dictionary) -> String:
	if String(inst.get("pass", "")) != "":
		return "출발지로"
	var c := flee_cost(inst)
	return "" if c.is_empty() else "−%d시간·피로 +%d" % [int(c.get("minutes", 0)) / 60, int(c.get("fatigue", 0))]


static func apply_flee(inst: Dictionary) -> void:
	var c := flee_cost(inst)
	if c.is_empty():
		return
	GameState.fatigue = clampf(GameState.fatigue + float(c.get("fatigue", 0)), 0.0, 100.0)
	GameState.advance_minutes(int(c.get("minutes", 0)))
	# 도망친 뒤에는 적이 뒤를 밟는다 — 싸워 이겼을 때보다 빨리 다시 마주친다
	var grace := int(DataDB.overview.get("battle", {}).get("flee_cost", {}).get("grace_minutes", 120))
	if int(GameState.flags.get("enc_grace_until", 0)) > GameState.minutes + grace:
		GameState.flags["enc_grace_until"] = GameState.minutes + grace
	GameState.note("길을 돌아 달아나느라 %d시간을 잃고 지쳤습니다(피로 +%d)." % [int(c.get("minutes", 0)) / 60, int(c.get("fatigue", 0))])
