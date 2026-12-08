extends Node
## 선택적 에셋 로더. 파일이 없으면 null 을 돌려주고 호출 측이 절차적 그리기로 대체한다.
## 경로·규격은 README.md '에셋 삽입 사양' 과 assets/ASSET_MANIFEST.json(tools/gen_asset_manifest.py) 참조.

const ROOT := "res://assets/"
var _cache: Dictionary = {}

## 폰트: UI 고운돋움 · 본문/굵게 고운바탕 · 한자 대체 Noto Serif KR (모두 SIL OFL, assets/fonts/OFL_*.txt)
const FONT_UI := "res://assets/fonts/GowunDodum-Regular.ttf"
const FONT_TEXT := "res://assets/fonts/GowunBatang-Regular.ttf"
const FONT_BOLD := "res://assets/fonts/GowunBatang-Bold.ttf"
const FONT_HANJA := "res://assets/fonts/NotoSerifKR-Regular.otf"
const FONT_TITLE := "res://assets/fonts/NanumBrush.ttf"  ## 나눔손글씨 붓 — 제목·칭호·지명(나눔글꼴 라이선스)
var font_ui: Font
var font_text: Font
var font_bold: Font
var font_title: Font


func _ready() -> void:
	_apply_fonts()


func _load_font(path: String, fallback: Font) -> Font:
	if not ResourceLoader.exists(path):
		return null
	var f := load(path) as FontFile
	if f == null:
		return null
	if fallback != null:
		var fb: Array[Font] = [fallback]
		f.fallbacks = fb  # 고운 계열에 없는 한자(不可殺伊·鶴翼陣 등)는 Noto Serif KR 로
	return f


## 창 전체에 기본 테마 적용 — 모든 Control 이 상속. 폰트 파일이 없으면 엔진 기본 폰트 유지
func _apply_fonts() -> void:
	var hanja := _load_font(FONT_HANJA, null)
	font_ui = _load_font(FONT_UI, hanja)
	font_text = _load_font(FONT_TEXT, hanja)
	font_bold = _load_font(FONT_BOLD, hanja)
	# v2(게임풍): 제목도 붓글씨 대신 둥근 고딕(고운돋움)을 굵게. 붓글씨는 수묵 느낌이 강해 쓰지 않음
	if font_ui:
		var fv := FontVariation.new()
		fv.base_font = font_ui
		fv.variation_embolden = 0.9
		font_title = fv
	if font_ui == null:
		return
	var th := Theme.new()
	th.default_font = font_ui
	th.default_font_size = 16
	_game_theme(th)
	if font_text:
		th.set_font("normal_font", "RichTextLabel", font_text)
	if font_bold:
		th.set_font("bold_font", "RichTextLabel", font_bold)
	if font_title:
		th.set_type_variation("TitleLabel", "Label")
		th.set_font("font", "TitleLabel", font_title)
		th.set_font_size("font_size", "TitleLabel", 34)
	get_tree().root.theme = th
	# CanvasLayer 아래 컨트롤은 창 테마를 이어받지 못하므로, 모든 컨트롤의 마지막 기본값인 기본 테마에도 적용
	var dt := ThemeDB.get_default_theme()
	if dt:
		_game_theme(dt)


## v2 게임 UI 색 — 기준: 아이콘·거점 시트의 청록 배경, 목재 테두리, 감귤 주황 강조
const UI_PANEL := Color(0.13, 0.27, 0.31, 0.97)    # 짙은 청록 창
const UI_BORDER := Color(0.55, 0.36, 0.18)          # 목재 테두리
const UI_BTN := Color(0.98, 0.95, 0.86)             # 밝은 크림 버튼
const UI_BTN_HOVER := Color(1.0, 0.86, 0.55)        # 감귤빛 하이라이트
const UI_BTN_TEXT := Color(0.24, 0.16, 0.08)


func _box(bg: Color, border: Color, bw: int, radius: int, pad: int) -> StyleBoxFlat:
	var f := StyleBoxFlat.new()
	f.bg_color = bg
	f.border_color = border
	f.set_border_width_all(bw)
	f.set_corner_radius_all(radius)
	f.set_content_margin_all(pad)
	f.content_margin_left = pad + 4
	f.content_margin_right = pad + 4
	return f


const UI_INK := Color(0.22, 0.14, 0.06)  ## 한지·나무 위 글씨(짙은 갈색)


## 9-패치 텍스처 스타일(ui/panels/<name>.png). 없으면 null
func _tex_box(name: String, margin_h: int, margin_v: int, pad_h: int, pad_v: int) -> StyleBoxTexture:
	var t := tex(ROOT + "ui/panels/%s.png" % name)
	if t == null:
		return null
	var sb := StyleBoxTexture.new()
	sb.texture = t
	sb.texture_margin_left = margin_h
	sb.texture_margin_right = margin_h
	sb.texture_margin_top = margin_v
	sb.texture_margin_bottom = margin_v
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	return sb


## 버튼·창 모양: 나무판 버튼 · 나무 틀 한지 창(기준: assets/concept/anchors/ui_kit_sheet.png). 텍스처가 없으면 단색 둥근 버튼
func _game_theme(th: Theme) -> void:
	var wood := _tex_box("btn_normal", 34, 30, 30, 8)
	if wood:
		th.set_stylebox("normal", "Button", wood)
		th.set_stylebox("hover", "Button", _tex_box("btn_hover", 44, 40, 34, 8))
		th.set_stylebox("pressed", "Button", _tex_box("btn_hover", 44, 40, 34, 10))
		th.set_stylebox("disabled", "Button", _tex_box("btn_disabled", 34, 30, 30, 8))
		th.set_stylebox("focus", "Button", StyleBoxEmpty.new())
		var frame := _tex_box("modal", 60, 60, 46, 40)
		th.set_stylebox("panel", "PanelContainer", frame)
		th.set_color("font_color", "Label", UI_INK)
		# 목록 행(메뉴·상점·배낭): 나무판 대신 한지 위 줄 — 마우스를 올리면 감귤빛
		th.set_type_variation("ListButton", "Button")
		var row := StyleBoxFlat.new()
		row.bg_color = Color(1, 1, 1, 0)
		row.border_color = Color(0.55, 0.4, 0.22, 0.35)
		row.border_width_bottom = 2
		row.set_content_margin_all(6)
		row.content_margin_left = 12
		var row_h := row.duplicate() as StyleBoxFlat
		row_h.bg_color = Color(1.0, 0.78, 0.4, 0.45)
		row_h.set_corner_radius_all(8)
		var row_d := row.duplicate() as StyleBoxFlat
		th.set_stylebox("normal", "ListButton", row)
		th.set_stylebox("hover", "ListButton", row_h)
		th.set_stylebox("pressed", "ListButton", row_h)
		th.set_stylebox("disabled", "ListButton", row_d)
		th.set_color("font_disabled_color", "ListButton", Color(0.55, 0.5, 0.45))
		th.set_color("default_color", "RichTextLabel", UI_INK)
	else:
		th.set_stylebox("normal", "Button", _box(UI_BTN, UI_BORDER, 2, 10, 6))
		th.set_stylebox("hover", "Button", _box(UI_BTN_HOVER, Color(0.85, 0.45, 0.1), 3, 10, 6))
		th.set_stylebox("pressed", "Button", _box(Color(0.93, 0.7, 0.35), Color(0.6, 0.3, 0.08), 3, 10, 6))
		th.set_stylebox("focus", "Button", StyleBoxEmpty.new())
		th.set_stylebox("disabled", "Button", _box(Color(0.82, 0.82, 0.8, 0.8), Color(0.6, 0.6, 0.58), 2, 10, 6))
		th.set_stylebox("panel", "PanelContainer", _box(UI_PANEL, UI_BORDER, 4, 16, 14))
	th.set_color("font_color", "Button", UI_BTN_TEXT)
	th.set_color("font_hover_color", "Button", UI_BTN_TEXT)
	th.set_color("font_pressed_color", "Button", UI_BTN_TEXT)
	th.set_color("font_focus_color", "Button", UI_BTN_TEXT)
	th.set_color("font_disabled_color", "Button", Color(0.45, 0.45, 0.43))
	var grab := _box(Color(1, 0.82, 0.45), Color(1, 0.82, 0.45), 0, 6, 0)
	th.set_stylebox("grabber", "VScrollBar", grab)
	th.set_stylebox("grabber_highlight", "VScrollBar", grab)
	th.set_stylebox("scroll", "VScrollBar", _box(Color(0, 0, 0, 0.25), Color(0, 0, 0, 0), 0, 6, 2))


## 제목용 굵은 글씨 적용(Label·RichTextLabel)
func title(c: Control, size: int) -> void:
	if font_title == null:
		return
	size = int(size * 0.8)  # 예전 붓글씨(획이 가늘어 1.4배)용 크기를 둥근 고딕에 맞게 줄임
	if c is RichTextLabel:
		c.add_theme_font_override("normal_font", font_title)
		c.add_theme_font_override("bold_font", font_title)
		c.add_theme_font_size_override("normal_font_size", size)
		c.add_theme_font_size_override("bold_font_size", size)
	else:
		c.add_theme_font_override("font", font_title)
		c.add_theme_font_size_override("font_size", size)


## [P3] 큰 지도·배경(4K 권역 지도·마스크·장면·전투 배경)은 최근 BIG_MAX 장만 붙잡아 둠
const BIG_MAX := 4
const BIG_DIRS := ["/maps/", "/scenes/", "/battle/bg_", "/parallax/"]
var _big_order: Array = []


func _is_big(path: String) -> bool:
	for d in BIG_DIRS:
		if d in path:
			return true
	return false


func tex(path: String) -> Texture2D:
	if _cache.has(path):
		if _cache[path] != null and _is_big(path) and (_big_order.is_empty() or _big_order.back() != path):
			_big_order.erase(path)
			_big_order.append(path)
		return _cache[path]
	var t: Texture2D = null
	if path != "" and ResourceLoader.exists(path):
		t = load(path)
	_cache[path] = t
	if t != null and _is_big(path):
		_big_order.append(path)
		while _big_order.size() > BIG_MAX:
			_cache.erase(_big_order.pop_front())  # 참조가 사라지면 엔진이 텍스처 메모리를 놓음
	return t


func item_icon(id: String) -> Texture2D:
	var row := DataDB.get_row(id)
	if row.has("icon"):
		var t := tex(ROOT + "icons/common/" + String(row["icon"]))
		if t:
			return t
	var t_own := tex(ROOT + "icons/items/%s.png" % id)
	if t_own:
		return t_own
	if row.has("icon_item"):
		return tex(ROOT + "icons/items/%s.png" % String(row["icon_item"]))
	return null


func heritage_icon(her_id: String) -> Texture2D:
	return tex(ROOT + "icons/heritage/%s.png" % her_id)


## id 종류를 몰라도 되는 아이콘 찾기: 유산(her_*)은 heritage/, 나머지는 items/. 없으면 null(메뉴는 아이콘 없이 표시)
func any_icon(id: String) -> Texture2D:
	if id.begins_with("her_"):
		var h := heritage_icon(id)
		if h:
			return h
	return item_icon(id)


func node_marker(node_type: String) -> Texture2D:
	return tex(ROOT + "ui/markers/%s.png" % node_type)


func portrait(id: String) -> Texture2D:
	return tex(ROOT + "portraits/%s.png" % id)


func portrait_expr(base_id: String, expr: String) -> Texture2D:
	if expr != "":
		var t := tex(ROOT + "portraits/expr/%s_%s.png" % [base_id, expr])
		if t:
			return t
	return portrait(base_id)


func battle_portrait(id: String) -> Texture2D:
	var t := tex(ROOT + "portraits/battle/%s.png" % id)
	return t if t else portrait(id)


func boss_cutin(id: String) -> Texture2D:
	return tex(ROOT + "scenes/boss/%s.png" % id)


## 보스·적 고화질 일러스트(portraits/boss/<id>.png) — 보스전 대화·큰 전투 그림. 없으면 일반 초상
func boss_art(id: String) -> Texture2D:
	var t := tex(ROOT + "portraits/boss/%s.png" % id)
	return t if t else portrait(id)


func class_icon(class_id: String) -> Texture2D:
	return tex(ROOT + "ui/class/%s.png" % class_id)


func ui_icon(id: String) -> Texture2D:
	return tex(ROOT + "ui/icons/%s.png" % id)


func status_icon(sid: String) -> Texture2D:
	return tex(ROOT + "ui/status/%s.png" % sid)


func region_map(region_id: String) -> Texture2D:
	return tex(String(DataDB.get_row(region_id).get("map_texture", "")))


func parallax(region_id: String, layer: String) -> Texture2D:
	return tex(String(DataDB.get_row(region_id).get("parallax_dir", "")) + layer + ".png")


func sprite_sheet(id: String, anim: String) -> Texture2D:
	return tex(ROOT + "characters/%s/%s.png" % [id, anim])


func overworld() -> Texture2D:
	return tex(ROOT + "maps/overworld.png")


## 9-패치 패널 (없으면 StyleBoxFlat 대체)
func panel_style(name: String, fallback_bg: Color, border: Color) -> StyleBox:
	# v2: 모든 창은 나무 틀 한지 창(ui/panels/modal.png). 이름별 전용 그림(ui/panels/<name>_frame.png 또는 <name>.png)이 있으면 우선 사용
	var sb := _tex_box(name + "_frame", 60, 60, 46, 40)
	if sb == null:
		sb = _tex_box(name, 60, 60, 46, 40)
	if sb == null:
		sb = _tex_box("modal", 60, 60, 46, 40)
	if sb:
		return sb
	# v2: 예전 짙은 갈색 창 대신 게임풍 청록 창(둥근 모서리·목재 테두리). 호출부 색은 투명도만 반영
	return _box(Color(UI_PANEL.r, UI_PANEL.g, UI_PANEL.b, minf(fallback_bg.a, UI_PANEL.a)), UI_BORDER, 4, 16, 14)
