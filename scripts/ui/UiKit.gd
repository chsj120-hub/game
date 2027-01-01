class_name UiKit
extends RefCounted
## 화면 공통 꾸밈(2026-12-31 사용자 확정): 쪽빛 천·금줄·한지·둥근 금테.
##  · 이름 = 쪽빛 천(cloth_title) · 건물 단추 = 한지 딱지(label) · 행동 = 한지 카드(card) · 작은 도구 = 둥근 금테(medal)
## 그림은 assets/ui/kit/. 없으면 단색 상자로 대신한다.

const DIR := "res://assets/ui/kit/"
const CREAM := Color("fff1cc")
const GOLD := Color("ffe9b4")
const LINE := Color("d8b566")
const INK := Color("2b2119")
const DEEP := Color("0c3848")   ## 쪽빛(짙은)
const SHADE := Color("06222c")  ## 쪽빛 위 글씨 그림자
const RED := Color("a8321f")


static func tex(name: String) -> Texture2D:
	return Assets.tex(DIR + name + ".png")


static func box(bg: Color, border: Color, bw := 2, radius := 10, pad_h := 14, pad_v := 6) -> StyleBoxFlat:
	var f := StyleBoxFlat.new()
	f.bg_color = bg
	f.border_color = border
	f.set_border_width_all(bw)
	f.set_corner_radius_all(radius)
	f.content_margin_left = pad_h
	f.content_margin_right = pad_h
	f.content_margin_top = pad_v
	f.content_margin_bottom = pad_v
	return f


## 창 안에 놓는 한지 칸(알림 줄·물건 칸)
static func slot() -> StyleBoxFlat:
	var f := box(Color("fff8e6"), Color("d9bd86"), 2, 10, 14, 10)
	f.shadow_color = Color(0.35, 0.22, 0.08, 0.16)
	f.shadow_size = 3
	f.shadow_offset = Vector2(0, 2)
	return f


## 9-조각 그림 상자. m = [왼, 위, 오른, 아래] 모서리, c = 안쪽 여백
static func patch(name: String, m: Array, c: Array, tint := Color.WHITE) -> StyleBox:
	var t := tex(name)
	if t == null:
		return box(DEEP, LINE, 2, 10, int(c[0]), int(c[1]))
	var sb := StyleBoxTexture.new()
	sb.texture = t
	sb.texture_margin_left = m[0]
	sb.texture_margin_top = m[1]
	sb.texture_margin_right = m[2]
	sb.texture_margin_bottom = m[3]
	sb.content_margin_left = c[0]
	sb.content_margin_top = c[1]
	sb.content_margin_right = c[2]
	sb.content_margin_bottom = c[3]
	sb.modulate_color = tint
	return sb


## 버튼 네 상태에 같은 그림을 밝기만 달리해 입힌다
static func skin(b: Button, name: String, m: Array, c: Array) -> void:
	for st in [["normal", Color.WHITE], ["hover", Color(1.12, 1.07, 0.96)], ["pressed", Color(0.88, 0.84, 0.76)], ["disabled", Color(0.66, 0.66, 0.66)]]:
		b.add_theme_stylebox_override(st[0], patch(name, m, c, st[1]))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())


static func ink(c: Control, col: Color, shadow := false) -> void:
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		c.add_theme_color_override(k, col)
	if shadow:
		c.add_theme_color_override("font_outline_color", SHADE)
		c.add_theme_constant_override("outline_size", 6)


static func bold(c: Control, size: int) -> void:
	if Assets.font_bold:
		c.add_theme_font_override("font", Assets.font_bold)
	c.add_theme_font_size_override("font_size", size)


## 붓글씨: 고을 이름·길 이름처럼 큰 제목에만 쓴다
static func brush() -> Font:
	var f := load("res://assets/fonts/NanumBrush.ttf") as FontFile if ResourceLoader.exists("res://assets/fonts/NanumBrush.ttf") else null
	if f != null and Assets.font_bold != null:
		var fb: Array[Font] = [Assets.font_bold]
		f.fallbacks = fb
	return f if f != null else Assets.font_bold


## 폭을 넘지 않는 가장 큰 글씨 크기
static func fit(f: Font, text: String, want: int, width: float) -> int:
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, want).x
	return want if w <= width else maxi(18, int(want * width / w))


## 고을·길 이름을 얹는 쪽빛 천(높이 136, 오른쪽이 제비꼬리)
static func cloth_title() -> StyleBox:
	return patch("title_cloth", [20, 20, 110, 20], [64, 0, 120, 0])


## 화면 왼쪽 위에 거는 쪽빛 천 제목(ci 의 _draw 안에서). 걷기 화면의 길 이름과 같은 모양
static func draw_head(ci: CanvasItem, title: String, sub := "") -> void:
	var b := brush()
	var f: Font = Assets.font_ui if Assets.font_ui else ThemeDB.fallback_font
	var fs := fit(b, title, 84, 760.0)
	var tw := b.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var sw := f.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 27).x + 28.0 if sub != "" else 0.0
	ci.draw_style_box(cloth_title(), Rect2(-24, 16, 64 + tw + sw + 116, 136))
	var base := 84.0 + (b.get_ascent(fs) - b.get_descent(fs)) / 2.0
	ci.draw_string(b, Vector2(40, base + 3), title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, SHADE)
	ci.draw_string(b, Vector2(40, base), title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, CREAM)
	if sub != "":
		ci.draw_string(f, Vector2(40 + tw + 28, 94), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 27, Color("e9f1ee"))


## 반투명 쪽빛 판(구역 줄·남은 길·알림)
static func plate(alpha := 0.92) -> StyleBoxFlat:
	var f := box(Color(DEEP, alpha), LINE, 2, 10, 16, 6)
	f.shadow_color = Color(0, 0, 0, 0.28)
	f.shadow_size = 5
	return f


## 한지 딱지 단추: 왼쪽 쪽빛 칸에 그림, 오른쪽 한지에 이름
static func label(text: String, icon: Texture2D) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	skin(b, "label", [78, 10, 10, 10], [91, 5, 24, 5])
	bold(b, 28)
	ink(b, INK)
	b.add_theme_color_override("font_disabled_color", Color("5b5146"))
	b.custom_minimum_size = Vector2(0, 64)
	# 그림은 쪽빛 칸 안에 따로 놓는다(버튼 그림으로 넣으면 글자 자리를 밀지 못한다)
	var ic := TextureRect.new()
	ic.name = "Icon"
	ic.texture = icon if icon != null else Assets.act_icon("unknown")
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic.anchor_bottom = 1.0
	ic.offset_left = 11
	ic.offset_right = 67
	ic.offset_top = 5
	ic.offset_bottom = -5
	b.add_child(ic)
	_shade_behind(b)
	return b


## 한지 카드 단추(행동): 위에 그림, 아래에 이름
static func card(text: String, icon: Texture2D) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	skin(b, "card", [0, 0, 0, 0], [8, 36, 8, 8])
	bold(b, 25)
	ink(b, INK)
	b.add_theme_color_override("font_disabled_color", INK)
	b.add_theme_color_override("icon_disabled_color", Color(0.7, 0.7, 0.7))
	_icon_on_top(b, icon, 78)
	return b


## 둥근 금테 단추: 금테 안에 그림, 아래에 이름. px = 금테 지름
static func medal(text: String, icon: Texture2D, px := 84, fs := 22) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		var e := StyleBoxEmpty.new()
		e.content_margin_top = px * 0.19
		b.add_theme_stylebox_override(st, e)
	bold(b, fs)
	ink(b, CREAM, true)
	b.add_theme_color_override("font_hover_color", Color("ffe08a"))
	b.add_theme_color_override("font_disabled_color", Color("b9c4c4"))
	b.add_theme_color_override("icon_hover_color", Color(1.15, 1.1, 1.0))
	b.add_theme_color_override("icon_disabled_color", Color(0.7, 0.7, 0.7))
	_icon_on_top(b, icon, int(px * 0.62))
	var ring := TextureRect.new()
	ring.name = "Ring"
	ring.texture = tex("medal_l" if px > 100 else "medal_s")
	ring.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.show_behind_parent = true
	ring.anchor_left = 0.5
	ring.anchor_right = 0.5
	ring.offset_left = -px / 2.0
	ring.offset_right = px / 2.0
	ring.offset_bottom = px
	b.add_child(ring)
	return b


## 단추 오른쪽 위 모서리에서 off 만큼 떨어진 자리에 작은 표시(낙관·동그라미)를 붙인다
static func tag(b: Control, m: Control, off: Vector2) -> void:
	var sz := m.size
	m.anchor_left = 1.0
	m.anchor_right = 1.0
	m.offset_left = off.x
	m.offset_top = off.y
	m.offset_right = off.x + sz.x
	m.offset_bottom = off.y + sz.y
	b.add_child(m)


static func _icon_on_top(b: Button, icon: Texture2D, px: int) -> void:
	b.icon = icon
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	b.add_theme_constant_override("icon_max_width", px)
	b.add_theme_constant_override("h_separation", 2)


## 단추 뒤 그림자. glow() 를 켜면 금빛으로 바뀐다
static func _shade_behind(b: Button) -> Panel:
	var p := b.get_node_or_null("Shade") as Panel
	if p != null:
		return p
	p = Panel.new()
	p.name = "Shade"
	p.show_behind_parent = true
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.set_anchors_preset(Control.PRESET_FULL_RECT)
	b.add_child(p)
	glow(b, false)
	return p


static func glow(b: Button, on: bool) -> void:
	var p := b.get_node_or_null("Shade") as Panel
	if p == null:
		p = _shade_behind(b)
	var f := box(Color(0.9, 0.7, 0.3, 0.9) if on else Color(0, 0, 0, 0.0), Color.TRANSPARENT, 0, 8)
	f.shadow_color = Color(1.0, 0.8, 0.35, 0.75) if on else Color(0, 0, 0, 0.3)
	f.shadow_size = 13 if on else 4
	f.shadow_offset = Vector2.ZERO if on else Vector2(0, 4)
	p.add_theme_stylebox_override("panel", f)


## 큰 창(Assets.panel_style("window"))의 제목 줄: 구름 띠 안에 맞춰 놓고 제목을 크림색으로 바꾼다
static func window_head(head: HBoxContainer, title: Label) -> void:
	head.custom_minimum_size.y = 52
	var top := func(c: Node):
		if c is Control:
			(c as Control).size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	for c in head.get_children():
		top.call(c)
	head.child_entered_tree.connect(top)
	title.custom_minimum_size.y = 42
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ink(title, CREAM, true)


## 고른 단추·탭 표시: 쪽빛 바탕에 금줄, 크림 글씨. 끄면 원래 한지 단추로 돌아간다
static func pick(b: Button, on: bool) -> void:
	var cols := ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]
	if on == b.has_theme_stylebox_override("normal") and (not on or b.get_theme_stylebox("normal") == _picked):
		return  # 이미 그 모양이다(창을 새로 그릴 때마다 불린다)
	b.begin_bulk_theme_override()
	for st in ["normal", "hover", "pressed"]:
		if on:
			b.add_theme_stylebox_override(st, _picked)
		else:
			b.remove_theme_stylebox_override(st)
	for c in cols:
		if on:
			b.add_theme_color_override(c, CREAM)
		else:
			b.remove_theme_color_override(c)
	b.end_bulk_theme_override()


static var _picked: StyleBoxFlat = _make_picked()


static func _make_picked() -> StyleBoxFlat:
	return box(Color("17566a"), Color("e3bd68"), 2, 6, 16, 6)


## 붉은 낙관(유산 표시처럼 두 글자)
static func seal(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bold(l, 18)
	l.add_theme_color_override("font_color", Color("fbeed6"))
	l.add_theme_constant_override("line_spacing", -4)
	l.add_theme_stylebox_override("normal", box(RED, Color("f2d9bb"), 2, 6, 5, 2))
	l.size = Vector2(36, 54)
	return l


## 작은 붉은 동그라미 표시("!"·개수)
static func badge(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bold(l, 19)
	l.add_theme_color_override("font_color", Color.WHITE)
	l.add_theme_stylebox_override("normal", box(Color("c8371f"), Color("ffe08a"), 2, 16, 7, 0))
	l.size = Vector2(30, 30)
	return l


## 둥근 초상을 그린다(ci 의 _draw 안에서). 얼굴이 가운데 오도록 위쪽을 쓴다
static func draw_face(ci: CanvasItem, center: Vector2, r: float, t: Texture2D) -> void:
	ci.draw_circle(center, r, Assets.PORTRAIT_BG)
	if t == null:
		return
	var ts := t.get_size()
	var side := minf(ts.x, ts.y) * 0.84
	var org := Vector2((ts.x - side) / 2.0, ts.y * 0.02)
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	for i in 40:
		var d := Vector2.from_angle(TAU * i / 40.0)
		pts.append(center + d * r)
		uvs.append((org + (d * 0.5 + Vector2(0.5, 0.5)) * side) / ts)
	ci.draw_colored_polygon(pts, Color.WHITE, uvs, t)
