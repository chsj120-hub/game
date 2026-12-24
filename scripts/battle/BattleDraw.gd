class_name BattleDraw
extends RefCounted
## 전투 화면 그리기 (BattleView 에서 분리).


static func _draw_bottom(host) -> void:
	host.draw_rect(Rect2(0, host.SCENE.y, 1920, 1080 - host.SCENE.y), Color(0.29, 0.18, 0.09))
	host.draw_rect(Rect2(0, host.SCENE.y, 1920, 6), Color(0.85, 0.65, 0.23))
	if host._panel_style == null:  # [P1] 창 스타일은 한 번만 만듦(매 프레임 StyleBox 할당 제거)
		host._panel_style = Assets.frame_style("lattice_panel", 34, 0, 0)
		if host._panel_style == null:
			host._panel_style = Assets.panel_style("battle", Color(0.97, 0.93, 0.83), Color(0.55, 0.36, 0.18))
		host._order_style = Assets.frame_style("scroll_btn", 24, 0, 0)
		if host._order_style == null:
			host._order_style = host._panel_style
	host.draw_style_box(host._panel_style, host.PARTY_PANEL)
	host.draw_style_box(host._panel_style, host.LOG_PANEL)


## 위쪽: 향후 7턴 행동 순서(둥근 말) + 웨이브. x 1030 부터는 튜토리얼 안내창 자리
static func _draw_timeline(host) -> void:
	if host._order_style == null:
		host._draw_bottom()
	host.draw_style_box(host._order_style, Rect2(330, 10, 684, 106))
	host.draw_rect(Rect2(351, 22, 642, 82), Assets.INDIGO)
	host.draw_string(host.font, Vector2(360, 70), "차례", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, Assets.BRASS)
	if host._timeline_dirty:  # [P1] 행동 순서 시뮬레이션은 턴 상태가 바뀔 때만
		host._timeline = host.engine.preview(host.TIMELINE_TURNS)
		host._timeline_dirty = false
	var x = 446.0
	var idx = 0
	for c in host._timeline:
		var r = 29.0 if idx == 0 else 24.0
		var at = Vector2(x + idx * 62, 63)
		host.draw_circle(at, r + 4.0, Color(1.0, 0.82, 0.25) if idx == 0 else Color(0.96, 0.93, 0.85))
		host.draw_circle(at, r, Color("245981") if c.side == "ally" else Color("893923"))
		var label: String = "적%d" % c.wave_slot if c.wave_slot > 0 else c.name.left(2)
		if c.side == "ally":
			label = c.name if c.name.length() <= 3 else "아군"
		var fs := 16 if label.length() == 3 else 20
		host.draw_string(host.font, at + Vector2(-r, 7), label, HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, fs, Color.WHITE)
		if c == host.selected_target:
			host.draw_line(at + Vector2(-15, 30), at + Vector2(15, 30), Color("63ebcd"), 4)
		idx += 1
	host.draw_string(host.font, Vector2(864, 56), "웨이브 %d/%d" % [host.engine.wave_index + 1, host.engine.waves.size()], HORIZONTAL_ALIGNMENT_LEFT, 124, 20, Assets.PAPER)
	host.draw_string(host.font, Vector2(864, 86), "내 턴 %d" % host.engine.hero_turns, HORIZONTAL_ALIGNMENT_LEFT, 124, 19, Assets.BRASS)


## 아래 왼쪽: 주인공 상태 + 동행 동료
static func _draw_party(host) -> void:
	if host.engine.allies.is_empty():
		return
	var hero: Combatant = host.engine.allies[0]
	var o = host.PARTY_PANEL.position
	var ink = Color(0.17, 0.11, 0.05)
	var face := Assets.hero_face()
	var box = Rect2(o + Vector2(34, 32), Vector2(78, 78))
	host.draw_rect(box, Assets.PORTRAIT_BG)
	if face:
		var side = minf(face.get_width(), face.get_height())
		host.draw_texture_rect_region(face, box, Rect2((face.get_width() - side) / 2.0, 0, side, side))
	host.draw_string(host.font, o + Vector2(126, 62), hero.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 27, ink)
	host.draw_string(host.font, o + Vector2(126, 96), "공격 %d · 방어 %d" % [int(hero.atk()), int(hero.defense())], HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(0.36, 0.25, 0.12))
	host.draw_string(host.font, o + Vector2(34, 148), "체력", HORIZONTAL_ALIGNMENT_LEFT, -1, 21, ink)
	Assets.draw_bar(host, Rect2(o + Vector2(104, 126), Vector2(340, 30)), hero.hp_ratio(), Color("d43d2b"), "%d / %d" % [int(hero.hp), int(hero.max_hp)], 19)
	host.draw_string(host.font, o + Vector2(34, 188), "행동력", HORIZONTAL_ALIGNMENT_LEFT, -1, 21, ink)
	Assets.draw_ap(host, o + Vector2(122, 181), hero.ap, hero.ap_max, minf(40.0, 320.0 / maxf(1.0, hero.ap_max)), 13.0)
	if GameState.party.is_empty():
		host.draw_string(host.font, o + Vector2(34, 238), "동행 동료 없음", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(0.45, 0.35, 0.22))
		return
	host.draw_string(host.font, o + Vector2(34, 222), "동행 동료 (행동력 +%d/턴)" % (hero.ap_regen - int(DataDB.overview.get("battle", {}).get("ap", {}).get("per_turn", 2))), HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.45, 0.25, 0.08))
	var n = 0
	for cid in GameState.party:
		var c = String(cid)
		var r = Rect2(o + Vector2(32 + (n % 2) * 212, 232 + (n / 2) * 34), Vector2(206, 31))
		var acted = hero.used_comp.has(c)
		host.draw_rect(r, Color(1.0, 0.97, 0.89) if not acted else Color(0.72, 0.68, 0.6))
		host.draw_rect(r, Color(0.79, 0.6, 0.31), false, 2.0)
		var pt = Assets.portrait(c)
		if pt:
			host.draw_texture_rect(pt, Rect2(r.position + Vector2(3, 2), Vector2(27, 27)), false)
		var star = int(GameState.companions.get(c, {}).get("star", 1))
		host.draw_string(host.font, r.position + Vector2(34, 22), "%s ★%d%s" % [DataDB.display_name(c), star, " 완료" if acted else ""], HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 38, 17, ink)
		n += 1


static func _draw_vfx_and_popups(host) -> void:
	for v in host._vfx_list:
		var prog = clampf(float(v["t"]) / maxf(0.01, float(v["dur"])), 0.0, 1.0)
		var p: Vector2 = v["to_pos"]
		var col: Color = v["col"]
		var a = (1.0 - prog)
		var kind = String(v["kind"])
		if kind == "sheet":
			BattleSheets.draw(host, v)
		elif kind == "attack":
			var s0 = p + Vector2(-58.0, -52.0).lerp(Vector2(56.0, 48.0), prog * 0.4)
			var s1 = p + Vector2(-20.0, -20.0).lerp(Vector2(64.0, 56.0), minf(1.0, prog * 1.4))
			host.draw_line(s0, s1, Color(col.r, col.g, col.b, a), 10.0 * a + 2.0)
			host.draw_line(s0 + Vector2(0, -14), s1 + Vector2(0, 14), Color(1, 1, 1, a * 0.85), 4.0)
			host.draw_arc(p, 24.0 + prog * 54.0, -0.8, 1.2, 16, Color(col.r, col.g, col.b, a * 0.7), 5.0 * a)
		elif kind == "magic":
			host.draw_arc(p, 18.0 + prog * 72.0, 0.0, TAU, 24, Color(col.r, col.g, col.b, a), 6.0 * a + 1.0)
			host.draw_circle(p, (1.0 - prog) * 32.0, Color(col.r, col.g, col.b, a * 0.35))
		elif kind == "heal":
			host.draw_arc(p + Vector2(0, 20.0 - prog * 50.0), 34.0 + prog * 28.0, 0.0, TAU, 24, Color(0.4, 0.96, 0.55, a), 4.0)
		elif kind == "shield":
			host.draw_arc(p, 48.0 + prog * 14.0, -PI * 0.45, PI * 0.45, 18, Color(col.r, col.g, col.b, a * 0.85), 6.0)
	for pop in host._popups:
		var prog = clampf(float(pop["t"]) / maxf(0.01, float(pop["dur"])), 0.0, 1.0)
		var a = 1.0 - maxf(0.0, (prog - 0.55) / 0.45)
		var col: Color = pop["col"]
		var rise := float(pop["vy"]) * (1.0 - exp(-4.0 * float(pop["t"]))) / 4.0
		var pp: Vector2 = pop["pos"] + Vector2(-95, rise)
		var fsz := roundi(float(pop["scale"]) * (1.0 + 0.23 * maxf(0.0, 1.0 - prog * 5.0)))
		var face: Font = Assets.font_title if Assets.font_title else host.font
		host.draw_string_outline(face, pp, String(pop["text"]), HORIZONTAL_ALIGNMENT_CENTER, 190, fsz, 8, Color(0.08, 0.04, 0.02, a))
		host.draw_string(face, pp, String(pop["text"]), HORIZONTAL_ALIGNMENT_CENTER, 190, fsz, Color(col.r, col.g, col.b, a))


static func _pixel_x2(host, src: Texture2D) -> Texture2D:
	if src == null:
		return null
	var key = src.resource_path
	if not host._pixel_cache.has(key):
		if host._pixel_cache.size() > 64:
			host._pixel_cache.clear()
		var img = src.get_image()
		if img == null:
			return src
		if img.is_compressed():
			img.decompress()
		img.resize(img.get_width() * 2, img.get_height() * 2, Image.INTERPOLATE_NEAREST)
		var big = ImageTexture.create_from_image(img)
		big.set_meta("pixel", true)
		host._pixel_cache[key] = big
	return host._pixel_cache[key]


static func _strip_frames(host, id: String, pose: String) -> Array:
	var key = id + "/" + pose
	if not host._strips.has(key):
		if host._strips.size() > 48:
			host._strips.clear()
		var out: Array = []
		var strip = Assets.sprite_sheet(id, pose + "_strip")
		if strip:
			var img = strip.get_image()
			if img != null:
				if img.is_compressed():
					img.decompress()
				var h = img.get_height()
				if h > 0:
					for i in int(img.get_width() / float(h)):
						var cell = img.get_region(Rect2i(i * h, 0, h, h))
						cell.resize(h * 2, h * 2, Image.INTERPOLATE_NEAREST)
						var t = ImageTexture.create_from_image(cell)
						t.set_meta("pixel", true)
						out.append(t)
		host._strips[key] = out
	return host._strips[key]


## 전투 캐릭터 그림: 주인공 = 필드 걷기/공격 도트, 적 = 도트(동작 스트립이 있으면 프레임)/고화질 초상
static func _fighter_tex(host, c: Combatant, pose: String = "idle", progress := 0.0) -> Texture2D:
	if pose != "idle" and c.side != "ally":
		var fr = host._strip_frames(c.id, pose)
		if not fr.is_empty():
			return fr[clampi(int(progress * fr.size()), 0, fr.size() - 1)]
	if c.side == "ally" and host.engine.allies.find(c) == 0:
		if pose == "attack":
			var atk = Assets.sprite_sheet("hero_" + GameState.class_id, "attack")
			if atk:
				return host._pixel_x2(atk)
		var sheet = Assets.sprite_sheet("hero_" + GameState.class_id, "idle")
		if sheet:
			return host._pixel_x2(sheet)
	# 적·보스 세트: 전투 = 도트(characters/<id>/idle.png), 보스전 대화 = 일러스트(portraits/boss/<id>.png)
	var px = Assets.sprite_sheet(c.id, "idle")
	if px:
		return host._pixel_x2(px) if px.get_height() <= 128 else px
	return Assets.boss_art(c.id)


static func _draw_fighter(host, c: Combatant) -> void:
	var st = host._get_fx(c.uid)
	var prog = 1.0 - float(st["pose_t"]) / maxf(0.01, float(st.get("pose_len", 0.45)))
	var tex = host._fighter_tex(c, String(st["pose"]), prog)
	if tex == null:
		return
	var base = host._fighter_center(c)
	var list = host.engine.allies if c.side == "ally" else host.engine.enemies
	var i = list.find(c)
	var ts = tex.get_size()
	var pixel = tex.has_meta("pixel")
	var h = (host.PIXEL_H if pixel else host.FIGHTER_H) * (1.25 if c.is_boss() else 1.0)
	var w = h * ts.x / maxf(1.0, ts.y)
	var breath = sin(Time.get_ticks_msec() / 280.0 + float(i) * 1.1) if c.is_alive() else 0.0
	var sx = float(st["sx"]) * (1.0 - breath * 0.015)
	var sy = float(st["sy"]) * (1.0 + breath * 0.025)
	var shake_x := roundf(sin(float(st["shake"]) * 66.0) * float(st["shake"]) * 42.0)
	var pos_foot = base + Vector2(float(st["ox"]) + shake_x, float(st["oy"]))
	host.draw_ellipse_shadow(Vector2(base.x + float(st["ox"]) * 0.5, host.GROUND_Y), w * (0.3 if pixel else 0.4) * sx)
	if c == host.selected_target and c.is_alive():
		host.draw_set_transform(Vector2(base.x, host.GROUND_Y), 0.0, Vector2(1, 0.24))
		host.draw_arc(Vector2.ZERO, 102, 0, TAU, 56, Assets.JADE, 15, true)
		host.draw_arc(Vector2.ZERO, 94, 0, TAU, 56, Assets.PAPER, 7, true)
		host.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	var dw = w * sx
	var dh = h * sy
	var rect = Rect2(Vector2(-dw / 2.0, -dh), Vector2(dw, dh))
	var tilt = (float(st["tilt"]) * (1.0 if c.side == "enemy" else -1.0)) if not c.is_alive() else 0.0
	var mod = Color(1, 1, 1, 1) if c.is_alive() else Color(0.45, 0.35, 0.35, 0.42)
	if float(st["flash"]) > 0.05:
		var f = float(st["flash"])
		mod = Color(1.0 + f * 1.8, 1.0 + f * 1.8, 1.0 + f * 1.8, mod.a)
	elif c == host.current:
		mod = Color(1.12, 1.10, 0.96, 1.0)
	host.draw_set_transform(pos_foot, tilt, Vector2.ONE)
	host.draw_texture_rect(tex, rect, false, mod)
	host.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func _draw_companion_action(host) -> void:
	if host._comp_act.is_empty():
		return
	var cid := String(host._comp_act.get("cid", ""))
	if cid == "":
		return
	var prog := clampf(float(host._comp_act.get("t", 0.0)) / maxf(0.01, float(host._comp_act.get("dur", 0.72))), 0.0, 1.0)
	var frames: Array = host._strip_frames(cid, "attack")
	var tex: Texture2D = null
	if not frames.is_empty():
		tex = frames[clampi(int(prog * frames.size()), 0, frames.size() - 1)]
	else:
		tex = Assets.party_sprite(cid)
		if tex and tex.get_height() <= 128:
			tex = host._pixel_x2(tex)
	if tex == null:
		return
	var rush := sin(prog * PI)
	var pos_foot := Vector2(540.0 + 150.0 * rush, host.GROUND_Y - 12.0 * rush)
	var ts := tex.get_size()
	var h := float(host.PIXEL_H) * 0.92
	var w := h * ts.x / maxf(1.0, ts.y)
	var sx := 1.0 + 0.14 * rush
	var sy := 1.0 - 0.08 * rush
	var alpha := minf(1.0, prog * 5.0) * minf(1.0, (1.0 - prog) * 4.5)
	if bool(host._comp_act.get("is_spirit", false)):
		host.draw_circle(pos_foot + Vector2(0, -h * 0.45), h * 0.42, Color(0.95, 0.85, 0.45, 0.25 * alpha))
	host.draw_ellipse_shadow(Vector2(pos_foot.x, host.GROUND_Y), w * 0.28 * sx)
	var mod := Color(1.08, 1.05, 0.98, alpha) if bool(host._comp_act.get("is_spirit", false)) else Color(1, 1, 1, alpha)
	host.draw_set_transform(pos_foot, 0.0, Vector2.ONE)
	host.draw_texture_rect(tex, Rect2(Vector2(-w * sx / 2.0, -h * sy), Vector2(w * sx, h * sy)), false, mod)
	host.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


static func draw_ellipse_shadow(host, center: Vector2, rx: float) -> void:
	if host._unit_shadow.is_empty():
		for k in 24:
			var a = TAU * k / 24.0
			host._unit_shadow.append(Vector2(cos(a), sin(a) * 0.22))
	host._shadow_pts.resize(24)
	for k in 24:
		host._shadow_pts[k] = center + host._unit_shadow[k] * rx
	host.draw_colored_polygon(host._shadow_pts, Color(0.14, 0.07, 0.02, 0.3))


## 캐릭터 머리 위: 크림 이름판 — 이름·속성 / 체력 막대(숫자) / 행동 차례 게이지 / 행동력 구슬·상태
static func _draw_slot(host, c: Combatant) -> void:
	var r = host._plate_rect(c)
	var ally = c.side == "ally"
	var edge = Color("2f5f9e") if ally else Color("9e3222")
	if c == host.current:
		edge = Color("f2a900")
	elif c == host.selected_target:
		edge = Assets.JADE
	if host._plate_box == null:
		host._plate_box = StyleBoxFlat.new()
		host._plate_box.set_corner_radius_all(12)
		host._plate_box.shadow_size = 5
		host._plate_box.shadow_offset = Vector2(1, 3)
	host._plate_box.bg_color = Color("fff3d9") if c.is_alive() else Color("b9b1a2")
	host._plate_box.border_color = edge
	host._plate_box.set_border_width_all(5 if c == host.current or c == host.selected_target else 3)
	host.draw_style_box(host._plate_box, r)
	if c == host.current or c == host.selected_target:
		var badge := Rect2(r.get_center().x - 60, r.position.y - 30, 120, 32)
		var selected: bool = c == host.selected_target
		host.draw_rect(badge, Assets.JADE if selected else Assets.BRASS)
		host.draw_string(host.font, badge.position + Vector2(0, 23), "선택 대상" if selected else "현재 차례",
			HORIZONTAL_ALIGNMENT_CENTER, badge.size.x, 19, Assets.PAPER if selected else Assets.INDIGO)
	var tag: Dictionary = BattleSpecial.plate_tag(host, c)
	if not tag.is_empty():  # 통하는 방법을 아는 적: 금색 = 지금 쓸 수 있음, 붉은색 = 아직 모자람
		var ty: float = r.position.y - (62.0 if c == host.current or c == host.selected_target else 32.0)
		var tr := Rect2(r.position.x, ty, r.size.x, 30)
		host.draw_rect(tr, Color("ffd873") if tag["ready"] else Color("6b2a1c"))
		host.draw_rect(tr, Color("b5480a"), false, 2.0)
		var ts := 19
		while ts > 13 and host.font.get_string_size(String(tag["text"]), HORIZONTAL_ALIGNMENT_LEFT, -1, ts).x > tr.size.x - 12:
			ts -= 1
		host.draw_string(host.font, tr.position + Vector2(6, 21), String(tag["text"]), HORIZONTAL_ALIGNMENT_CENTER, tr.size.x - 12, ts, Color("5a1c05") if tag["ready"] else Color("ffd9c9"))
	var ink = Color("2e1a0a")
	var w = r.size.x - 20
	var title: String = ("【보스】" if c.is_boss() else "") + c.name + " [%s]" % {"yu": "유", "bul": "불", "seon": "선"}.get(c.aff, "무")
	var title_font: Font = Assets.font_title if Assets.font_title else host.font
	var title_size = 21
	while title_size > 12 and title_font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, title_size).x > w:  # 긴 이름은 글자를 줄인다
		title_size -= 1
	host.draw_string(title_font, r.position + Vector2(10, 26), title, HORIZONTAL_ALIGNMENT_CENTER, w, title_size, ink)
	var fx: Dictionary = host._get_fx(c.uid)
	var hp := c.hp_ratio()
	fx["last_hp"] = hp
	var fade := smoothstep(0.04, 0.29, float(fx["pose_t"])) if fx["pose"] == "hit" else 0.0
	if fade == 0.0:
		fx["trail"] = 0.0
	var trail := lerpf(hp, float(fx.get("trail", hp)), fade)
	Assets.draw_bar(host, Rect2(r.position + Vector2(10, 33), Vector2(w, 24)), hp, Color("4a9b3c") if ally else Color("d43d2b"), "%d / %d" % [int(c.hp), int(c.max_hp)], 18, trail)
	host.draw_rect(Rect2(r.position + Vector2(12, 60), Vector2((w - 4) * clampf(c.gauge / Balance.gauge_max(), 0, 1), 4)), Color("e09a12"))
	var shown = mini(c.ap_max, 6)
	Assets.draw_ap(host, r.position + Vector2(20, 77), mini(c.ap, shown), shown, 18.0, 5.5)
	var flags = PackedStringArray()
	for sid in c.statuses.keys():
		flags.append(String(DataDB.status_battle.get(sid, {}).get("name", sid)))
	if c.taunt_turns > 0: flags.append("도발")
	if c.enraged: flags.append("격노")
	if c.ward_label() != "": flags.append(c.ward_label())
	if c.atk_mult < 1.0: flags.append("약화")
	var dull := SpecialSystem.debuff_turns(c)
	if dull > 0: flags.append("기세 꺾임 %d턴" % dull)
	var extra := " ".join(flags)
	if flags.is_empty() and c == host.selected_target:
		extra = "공 %d 방 %d" % [int(c.atk()), int(c.defense())]
	var left = 22.0 + shown * 18.0
	host.draw_string(host.font, r.position + Vector2(left, 83), extra, HORIZONTAL_ALIGNMENT_RIGHT, r.size.x - left - 10, 17, Color("a8340f") if flags.size() > 0 else Color("6b5234"))
