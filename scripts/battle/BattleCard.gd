class_name BattleCard
extends RefCounted
## 전투 명령창의 단추 두 가지: 명령 칸(tile) · 기술/물품 카드(row). 카드에 적을 효과 한 줄도 여기서 만든다.

const TILE := Dashboard.CARD       ## 걷기 화면의 행동 카드와 같은 크기
const ROW := Vector2(341, 76)
const STATUS := {"burn": "화상", "charm": "홀림", "bleed": "출혈", "fear": "겁먹음", "stun": "기절", "frost": "얼어붙음", "curse": "저주", "poison": "중독", "shoeless": "신발 벗겨짐"}
const STAT := {"atk_pct": "공격", "def_pct": "방어", "speed_pct": "속도", "spd_bonus": "속도", "res_all": "내성", "hp_pct": "체력"}
const ELEM := {"fire": "불", "water": "물", "wood": "나무", "metal": "쇠", "earth": "흙", "holy": "신성", "yin": "음기", "wind": "바람"}
const KIND := {"ghost": "귀신", "yokai": "요괴", "beast": "짐승", "human": "사람"}
const TARGET := {"enemies": "적 모두", "all_enemies": "적 모두", "allies": "일행"}


## 똑같은 크기의 명령 칸(걷기 화면의 행동 카드와 같은 모양): 위에 그림, 아래에 이름과 짧은 글 한 줄.
## sub = 온전한 설명(단추 글), shown = 카드에 보이는 짧은 글(비우면 sub 의 첫 줄)
static func tile(host, title: String, sub: String, icon: String, cb: Callable, off := false, sub_col := UiKit.INK, shown := "") -> Button:
	var b := _base(host, title + ("\n" + sub if sub != "" else ""), cb, TILE, Assets.act_icon(icon), 66, off, true)
	var n := _text(b, title, 24, Rect2(5, 102, TILE.x - 10, 32), off)
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	n.add_theme_font_size_override("font_size", UiKit.fit(n.get_theme_font("font"), title, 24, TILE.x - 14))
	var s := _text(b, shown if shown != "" else sub.get_slice("\n", 0), 17, Rect2(4, 132, TILE.x - 8, 26), off, sub_col)
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var fs := 17
	while fs > 13 and s.get_theme_font("font").get_string_size(s.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > TILE.x - 12:
		fs -= 1
	s.add_theme_font_size_override("font_size", fs)
	return b


## 고르는 카드: 그림 · 이름 · 드는 행동력(마름모) · 효과. 못 쓰면 마름모 자리에 까닭을 붉게 적는다
static func row(host, title: String, effect: String, icon: Texture2D, ap: int, why: String, cb: Callable) -> Button:
	var off := why != ""
	var b := _base(host, title, cb, ROW, icon, 58, off)
	var right := 0.0
	if off:
		var w := _text(b, why, 17, Rect2(ROW.x - 172, 7, 160, 26), false, UiKit.RED)
		w.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		right = 26.0 + w.get_theme_font("font").get_string_size(why, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	else:
		var gem := Control.new()
		gem.mouse_filter = Control.MOUSE_FILTER_IGNORE
		gem.position = Vector2(ROW.x - 6.0 - ap * 20.0, 21)
		gem.draw.connect(func(): Assets.draw_ap(gem, Vector2.ZERO, ap, ap, 20.0, 6.5))
		b.add_child(gem)
		right = 22.0 + ap * 20.0
	var wide := ROW.x - 88.0 - right
	var n := _text(b, title, 22, Rect2(88, 2, wide, 30), off)
	n.add_theme_font_size_override("font_size", UiKit.fit(n.get_theme_font("font"), title, 22, wide))
	var e := _text(b, effect, 16, Rect2(88, 26, ROW.x - 96, 50), off, Color("4a3b2a"))
	e.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	e.max_lines_visible = 2
	return b


static func _base(host, text: String, cb: Callable, size: Vector2, icon: Texture2D, px: int, off: bool, upright := false) -> Button:
	var b: Button = host._add_btn(text, cb, size)
	if upright:
		UiKit.skin(b, "card", [0, 0, 0, 0], [8, 36, 8, 8])
	else:
		UiKit.skin(b, "label", [78, 10, 10, 10], [91, 5, 10, 5])
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_disabled_color"]:
		b.add_theme_color_override(k, Color.TRANSPARENT)  # 글은 아래 이름표들이 보여 준다
	b.disabled = off
	var ic := TextureRect.new()
	ic.name = "Icon"
	ic.texture = icon if icon != null else Assets.act_icon("skill")
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic.position = Vector2((size.x - px) / 2.0, 36.0) if upright else Vector2(39.0 - px / 2.0, (size.y - px) / 2.0)
	ic.size = Vector2(px, px)
	ic.modulate = Color(0.7, 0.7, 0.7) if off else Color.WHITE
	b.add_child(ic)
	return b


static func _text(b: Button, text: String, fs: int, r: Rect2, off: bool, col := UiKit.INK) -> Label:
	var l := Label.new()
	l.text = text
	UiKit.bold(l, fs)
	l.add_theme_color_override("font_color", Color(col, 0.62) if off else col)
	l.add_theme_constant_override("line_spacing", 0)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.clip_text = true
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.position = r.position
	l.size = r.size
	b.add_child(l)
	return l


# ------------------------------------------------------------ 효과 글
## 기술 한 줄: "피해 약 42 · 불 · 기절 1턴". 피해는 지금 고른 적(없으면 자동으로 맞을 적) 기준
static func skill_effect(host, sid: String) -> String:
	var sk: Dictionary = host.engine.skill_row(sid)
	var fx: Dictionary = sk.get("effects", {})
	var out := PackedStringArray()
	var tgt := String(sk.get("target", "enemy"))
	if sk.has("solo_power") and host.engine.living(host.engine.enemies).size() == 1:
		out.append("한곳에 몰아 침")
	elif TARGET.has(tgt):
		out.append(TARGET[tgt])
	if fx.has("one_of"):
		out.append("%s 가운데 하나" % ", ".join(fx["one_of"].map(func(o): return String(o.get("label", "")))))
	if float(sk.get("power", 0.0)) > 0.0:
		var est: int = host.engine.estimate(host.current, sid, host.selected_target)
		out.append("피해 약 %d" % est if est > 0 else "지금은 통하지 않음")
		if ELEM.has(String(sk.get("element", ""))):
			out.append(ELEM[sk["element"]])
	var mult := 1.0
	if host.current.comp_skills.has(sid):
		mult = float(host.current.comp_skills[sid].get("mult", 1.0))
	out.append_array(_effects(fx, mult))
	return " · ".join(out) if not out.is_empty() else plain(String(sk.get("desc", "")))


static func item_effect(id: String) -> String:
	var r := DataDB.get_row(id)
	var fx: Dictionary = r.get("effect", {})
	var out := PackedStringArray()
	if fx.has("flee_guaranteed"):
		return "잃는 것 없이 싸움에서 빠져나옵니다(우두머리에게는 안 됨)"
	if fx.get("aoe", false):
		out.append("적 모두")
	if fx.has("damage"):
		out.append("피해 %d" % int(fx["damage"]))
		for k in fx.get("kind_mult", {}):
			out.append("%s에게 %.1f배" % [KIND.get(k, k), float(fx["kind_mult"][k])])
	out.append_array(_effects(fx, 1.0))
	return " · ".join(out) if not out.is_empty() else String(r.get("desc", ""))


static func _effects(fx: Dictionary, mult: float) -> PackedStringArray:
	var out := PackedStringArray()
	if fx.has("heal_pct"):
		out.append("체력 %d%% 회복" % roundi(float(fx["heal_pct"]) * mult * 100.0))
	if fx.has("party_heal_pct"):
		out.append("일행 체력 %d%% 회복" % roundi(float(fx["party_heal_pct"]) * mult * 100.0))
	if fx.has("cure"):
		out.append("%s 풀림" % ", ".join(fx["cure"].map(func(c): return STATUS.get(String(c), String(c)))))
	if fx.get("cleanse", false):
		out.append("나쁜 상태 풀림")
	if fx.has("death_ward"):
		out.append("%d턴 동안 쓰러지지 않음" % int(fx["death_ward"].get("turns", 3)))
	var turns := int(fx.get("buff_turns", 3))
	for k in fx.get("buff", {}):
		if STAT.has(k):
			out.append("%s +%d%% %d턴" % [STAT[k], roundi(absf(float(fx["buff"][k])) * 100.0), turns])
	for k in fx.get("debuff", {}):
		if STAT.has(k):
			out.append("적 %s −%d%%" % [STAT[k], roundi(absf(float(fx["debuff"][k])) * 100.0)])
	if fx.get("status") is Dictionary:
		var st: Dictionary = fx["status"]
		var pct := roundi(float(st.get("chance", 1.0)) * 100.0)
		out.append("%s %d턴%s" % [STATUS.get(String(st.get("id", "")), "이상"), int(st.get("turns", 1)), "(%d%%)" % pct if pct < 100 else ""])
	elif fx.has("status"):
		out.append("%s %d턴" % [STATUS.get(String(fx["status"]), "이상"), int(fx.get("status_turns", 2))])
	if fx.has("stun_turns"):
		out.append("기절 %d턴" % int(fx["stun_turns"]))
	if fx.has("def_ignore"):
		out.append("방어 %d%% 무시" % roundi(float(fx["def_ignore"]) * 100.0))
	if fx.has("gauge_push"):
		out.append("적 차례 늦춤")
	if fx.has("gauge_boost"):
		out.append("내 차례 당김")
	if fx.has("taunt_turns"):
		out.append("적의 눈길을 끎 %d턴" % int(fx["taunt_turns"]))
	if fx.has("empower"):
		out.append("다음 공격 %.1f배" % float(fx["empower"].get("mult", 1.0)))
	if fx.get("dispel", false):
		out.append("적의 보호막 풀림")
	if fx.get("break_charge", false):
		out.append("모으던 기운 끊음")
	if fx.has("money_cost"):
		out.append("엽전 %d냥 씀" % int(fx["money_cost"]))
	return out


## 설명 글에서 끝의 (행동력 2 · 대기 1턴) 따위를 뗀다. 그 값은 카드가 따로 보여 준다
static func plain(desc: String) -> String:
	var at := desc.rfind(" (")
	return desc.left(at) if at > 0 and desc.strip_edges().ends_with(")") else desc


## 주인공 기본 기술의 그림. 나머지는 하는 일(상태 이상·속성·회복·능력)로 고른다
const SKILL_ART := {"sk_eosa_double": "act/combo", "sk_eosa_focus": "act/meditate", "sk_eosa_mapae": "act/quest", "sk_mer_coin": "stat/coin",
	"sk_mer_bargain": "act/gift", "sk_mer_supply": "stat/bundle", "sk_dosa_fire": "status/burn", "sk_dosa_ward": "act/guard", "sk_dosa_thunder": "status/stun"}
const ELEM_ART := {"fire": "status/burn", "water": "stat/drop", "yin": "status/curse", "wood": "act/gather", "earth": "act/tinker", "wind": "act/fast"}


static func _skill_art(sid: String, sk: Dictionary) -> String:
	if SKILL_ART.has(sid):
		return SKILL_ART[sid]
	var fx: Dictionary = sk.get("effects", {})
	var hits := float(sk.get("power", 0.0)) > 0.0
	var st := String(fx["status"].get("id", "")) if fx.get("status") is Dictionary else String(fx.get("status", ""))
	if st == "" and (fx.has("stun_turns") or fx.has("stun_kinds")):
		st = "stun"
	if not hits and (fx.has("heal_pct") or fx.has("party_heal_pct")):
		return "stat/heart"
	if ResourceLoader.exists("res://assets/ui/status/%s.png" % st):
		return "status/" + st
	if fx.has("death_ward"):
		return "status/death_ward"
	if hits:
		var el := String(sk.get("element", "weapon"))
		return ELEM_ART.get(el, "act/attack" if el in ["weapon", "metal"] else "act/skill")
	if fx.has("cure") or fx.get("cleanse", false):
		return "stat/drop"
	if fx.has("debuff"):
		return "status/fear"
	if fx.has("gauge_boost") or fx.get("buff", {}).has("speed_pct"):
		return "act/fast"
	if fx.get("buff", {}).has("atk_pct") or fx.has("empower"):
		return "act/meditate"
	return "act/guard"


static func skill_icon(host, sid: String) -> Texture2D:
	if host.current.comp_skills.has(sid):
		var face := Assets.portrait(String(host.current.comp_skills[sid].get("cid", "")))
		if face != null:
			return face
	if host.current.joint_skills.has(sid):
		return Assets.act_icon("combo")
	return Assets.tex("res://assets/ui/%s.png" % _skill_art(sid, host.engine.skill_row(sid)))
