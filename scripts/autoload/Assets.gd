extends Node
## 선택적 에셋 로더. 파일이 없으면 null 을 돌려주고 호출 측이 절차적 그리기로 대체한다.
## 경로·규격은 README.md '에셋 삽입 사양' 과 assets/ASSET_MANIFEST.json(tools/gen_asset_manifest.py) 참조.

const ROOT := "res://assets/"
const INDIGO := Color("183954")
const BRASS := Color("efc06a")
const JADE := Color("006058")
const PAPER := Color("fff3d8")
var _cache: Dictionary = {}

## 폰트: UI 고운돋움 · 본문/굵게 고운바탕 · 한자 대체 Noto Serif KR (모두 SIL OFL, assets/fonts/OFL_*.txt)
const FONT_UI := "res://assets/fonts/GowunDodum-Regular.ttf"
const FONT_TEXT := "res://assets/fonts/GowunBatang-Regular.ttf"
const FONT_BOLD := "res://assets/fonts/GowunBatang-Bold.ttf"
const FONT_HANJA := "res://assets/fonts/NotoSerifKR-Regular.otf"
var font_ui: Font
var font_text: Font
var font_bold: Font
var font_title: Font


func _ready() -> void:
	set_process(false)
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
	th.default_font_size = 21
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
		# 글꼴도 넣는다: 비워 두면 한글이 윈도 글꼴로 나오고, 이름표 하나에 0.5ms 가 들어 창이 늦게 열린다
		var win := FontVariation.new()
		win.base_font = font_ui
		win.variation_embolden = 0.55
		win.spacing_top = -1  # 고운돋움은 줄이 높아, 전에 맞춰 둔 칸을 넘치지 않게 줄인다
		win.spacing_bottom = -1
		dt.default_font = win


## v2 게임 UI 색 — 기준: 아이콘·거점 시트의 청록 배경, 목재 테두리, 감귤 주황 강조
const UI_PANEL := Color(0.13, 0.27, 0.31, 0.97)    # 짙은 청록 창
const UI_BORDER := Color(0.55, 0.36, 0.18)          # 목재 테두리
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
const PORTRAIT_BG := Color(0.93, 0.85, 0.67)  ## 초상 뒤 바탕(누런 한지)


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


## 버튼·창 모양(2026-12-31 쪽빛·한지): 작은 버튼 = 금줄 두른 한지 조각 · 큰 버튼(TileButton) = 한지 카드 · 창 = 쪽빛 천 테두리 한지
func _game_theme(th: Theme) -> void:
	th.set_stylebox("normal", "Button", _cream_btn(Color("fbf0d8"), Color("b08a3c"), 3))
	th.set_stylebox("hover", "Button", _cream_btn(Color("ffe9b4"), Color("c7952c"), 3))
	th.set_stylebox("pressed", "Button", _cream_btn(Color("efd9a4"), Color("8a6a28"), 2))
	th.set_stylebox("disabled", "Button", _cream_btn(Color("ddd3be"), Color("a99c82"), 2))
	th.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	th.set_color("font_color", "Button", UI_BTN_TEXT)
	th.set_color("font_hover_color", "Button", UI_BTN_TEXT)
	th.set_color("font_pressed_color", "Button", UI_BTN_TEXT)
	th.set_color("font_focus_color", "Button", UI_BTN_TEXT)
	th.set_color("font_disabled_color", "Button", Color(0.45, 0.45, 0.43))
	th.set_type_variation("TileButton", "Button")
	for k in [["normal", Color.WHITE], ["hover", Color(1.14, 1.06, 0.9)], ["pressed", Color(0.9, 0.82, 0.7)], ["disabled", Color(0.86, 0.84, 0.81)]]:
		var tile := frame_style("wood_plate", 24, 14, 10)
		if tile:
			tile.content_margin_top = 33  # 구름 띠 아래부터
			tile.modulate_color = k[1]
			th.set_stylebox(k[0], "TileButton", tile)
	var window := frame_style("lattice_panel", 34, 32, 26)
	if window:
		th.set_stylebox("panel", "PanelContainer", window)
	# 목록 행(메뉴·상점·배낭): 한지 위 줄 — 마우스를 올리면 감귤빛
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
	th.set_stylebox("normal", "ListButton", row)
	th.set_stylebox("hover", "ListButton", row_h)
	th.set_stylebox("pressed", "ListButton", row_h)
	th.set_stylebox("disabled", "ListButton", row.duplicate())
	th.set_color("font_disabled_color", "ListButton", Color(0.55, 0.5, 0.45))
	th.set_color("default_color", "RichTextLabel", UI_INK)
	th.set_color("font_color", "Label", UI_INK)
	var gauge := bar_styles(Color("4a9b3c"))
	th.set_stylebox("background", "ProgressBar", gauge[0])
	th.set_stylebox("fill", "ProgressBar", gauge[1])
	th.set_color("font_color", "ProgressBar", Color.WHITE)
	th.set_color("font_outline_color", "ProgressBar", Color("3a1e0a"))
	th.set_constant("outline_size", "ProgressBar", 6)
	var grab := _box(Color("17566a"), Color("d8b566"), 1, 6, 0)
	th.set_stylebox("grabber", "VScrollBar", grab)
	th.set_stylebox("grabber_highlight", "VScrollBar", grab)
	th.set_stylebox("scroll", "VScrollBar", _box(Color(0, 0, 0, 0.12), Color(0, 0, 0, 0), 0, 6, 2))


func _cream_btn(bg: Color, border: Color, lip: int) -> StyleBoxFlat:
	var f := StyleBoxFlat.new()
	f.bg_color = bg
	f.border_color = border
	f.set_border_width_all(2)
	f.border_width_bottom = lip  # 아래가 두꺼워 눌리는 버튼처럼 보임
	f.set_corner_radius_all(6)
	f.content_margin_left = 16
	f.content_margin_right = 16
	f.content_margin_top = 6
	f.content_margin_bottom = 6
	return f


## 게이지 모양(체력·포만·피로·짐 공통): [바탕, 채움]
func bar_styles(color: Color) -> Array:
	var back := StyleBoxFlat.new()
	back.bg_color = Color("1a1f2d")
	back.border_color = Color("b99b5f")
	back.set_border_width_all(2)
	back.set_corner_radius_all(4)
	var fill := StyleBoxFlat.new()
	fill.bg_color = color
	fill.border_color = Color("b99b5f")
	fill.set_border_width_all(2)
	fill.set_corner_radius_all(4)
	return [back, fill]


var _bar_cache: Dictionary = {}


## _draw 안에서 그리는 게이지. text 가 있으면 가운데에 흰 글씨(검은 테)
func draw_bar(ci: CanvasItem, rect: Rect2, ratio: float, color: Color, text := "", fs := 17, trail := 0.0) -> void:
	if not _bar_cache.has(color):
		_bar_cache[color] = bar_styles(color)
	ci.draw_style_box(_bar_cache[color][0], rect)
	if trail > ratio:
		ci.draw_rect(Rect2(rect.position + Vector2(3, 3), Vector2((rect.size.x - 6) * trail, rect.size.y - 6)), BRASS)
	var w := rect.size.x * clampf(ratio, 0.0, 1.0)
	if w >= 1.0:
		ci.draw_style_box(_bar_cache[color][1], Rect2(rect.position, Vector2(maxf(w, 14.0), rect.size.y)))
	if text != "":
		draw_bar_text(ci, rect, text, fs)


## 게이지 가운데의 흰 글씨(짙은 테)
func draw_bar_text(ci: CanvasItem, rect: Rect2, text: String, fs := 17) -> void:
	var font: Font = font_title if font_title else ThemeDB.fallback_font
	var at := rect.position + Vector2(0, rect.size.y / 2.0 + fs * 0.36)
	ci.draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, fs, 6, Color("3a1e0a"))
	ci.draw_string(font, at, text, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, fs, Color.WHITE)


## 행동력 구슬: 찬 것은 금빛 마름모, 빈 것은 어두운 마름모
func draw_ap(ci: CanvasItem, at: Vector2, ap: int, ap_max: int, step: float, r: float) -> void:
	for i in ap_max:
		var c := at + Vector2(i * step, 0)
		for layer in [[r + 3.0, Color("5a3516")], [r, Color("ffbe2e") if i < ap else Color("cdbc98")]]:
			var d: float = layer[0]
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -d), c + Vector2(d, 0), c + Vector2(0, d), c + Vector2(-d, 0)]), layer[1])
		if i < ap:
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r * 0.7), c + Vector2(r * 0.35, -r * 0.25), c + Vector2(-r * 0.35, -r * 0.25)]), Color(1, 0.96, 0.75))


## 행동 버튼 아이콘(ui/act/<name>.png)
func act_icon(name: String) -> Texture2D:
	return tex(ROOT + "ui/act/%s.png" % name)


## 큰 버튼 꾸미기: 한지 딱지(왼쪽 쪽빛 칸에 아이콘). stacked 면 한지 카드(아이콘 위, 글자 아래)
func make_tile(b: Button, icon_name: String, icon_px: int, stacked: bool) -> void:
	var ic := act_icon(icon_name) if icon_name != "" else null
	if stacked or ic == null:
		b.theme_type_variation = "TileButton"
	else:
		var side := maxf(6.0, (78.0 - icon_px) / 2.0)
		UiKit.skin(b, "label", [78, 10, 10, 10], [side, 5, 10, 5])
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_constant_override("h_separation", int(78.0 - side - icon_px + 10.0))
	if ic == null:
		return
	b.icon = ic
	b.expand_icon = true
	b.add_theme_constant_override("icon_max_width", icon_px)
	if stacked:
		b.add_theme_constant_override("h_separation", 8)
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP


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


## 큰 지도·배경·일러스트는 카테고리별 독립 LRU 캐시로 관리 (스래싱·VRAM 누수 방지)
const BIG_MAX := 4  ## fix_stage2 호환용 상한 별칭
const BIG_LIMITS := {
	"maps": 3,
	"parallax": 6,
	"scenes": 6,
	"illust": 6,
	"battle": 4,
}
var _big_order: Array = []  ## fix_stage2 호환용 (maps 버킷 미러)
var _big_buckets: Dictionary = {}  ## cat -> Array[String]
var _pending_loads: Dictionary = {}  ## path -> true


func _big_category(path: String) -> String:
	if "/maps/" in path:
		return "maps"
	if "/parallax/" in path:
		return "parallax"
	if "/scenes/" in path:
		return "scenes"
	if "/illust/" in path:
		return "illust"
	if "/battle/bg_" in path or "/battle/boss/" in path or "/battle/joint/" in path:
		return "battle"
	return ""


static func _safe_tex_path(path: String) -> bool:
	if path == "" or ".." in path or "\\" in path:
		return false
	if not path.begins_with(ROOT):
		return false
	var low := path.to_lower()
	return low.ends_with(".png") or low.ends_with(".jpg") or low.ends_with(".jpeg") or low.ends_with(".webp") or low.ends_with(".svg")


static func _safe_icon_name(raw: String) -> String:
	var s := raw.strip_edges()
	if s == "" or "/" in s or "\\" in s or ".." in s:
		return ""
	return s


func preload_async(path: String) -> void:
	if path == "" or _cache.has(path) or _pending_loads.has(path):
		return
	if DisplayServer.get_name() == "headless" or not ResourceLoader.exists(path):
		return
	if ResourceLoader.load_threaded_request(path, "Texture2D") == OK:
		_pending_loads[path] = true
		set_process(true)


## 지도를 그리기 전에 닫아도 완료된 요청은 한 번씩 회수한다.
func _process(_delta: float) -> void:
	for path in _pending_loads.keys():
		if ResourceLoader.load_threaded_get_status(path) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			tex(path)
	set_process(not _pending_loads.is_empty())


func _exit_tree() -> void:
	for path in _pending_loads.keys():
		ResourceLoader.load_threaded_get(path)
	_pending_loads.clear()


## 지도와 필드는 서로 쓰지 않는 대형 그림을 요청하지 않는다.
func preload_region(region_id: String, with_map := true) -> void:
	var row := DataDB.get_row(region_id)
	if row.is_empty():
		return
	if with_map:
		preload_async(String(row.get("map_texture", "")))
		return
	var pdir := String(row.get("parallax_dir", ""))
	if pdir != "":
		if ResourceLoader.exists(pdir + "far_skyfree.png"):
			preload_async(pdir + "far_skyfree.png")
		else:
			preload_async(pdir + "far.png")
		# 제주 원경에 중경까지 포함된다. 원경이 없으면 FieldView에서 필요한 그림을 직접 읽는다.
		if region_id != "MAP_17":
			preload_async(pdir + "mid.png")
		preload_async(pdir + "near.png")


func _sync_big_alias() -> void:
	_big_order = _big_buckets.get("maps", [])


func tex(path: String) -> Texture2D:
	if not _safe_tex_path(path):
		return null
	var cat := _big_category(path)
	if _cache.has(path):
		if _cache[path] != null and cat != "":
			var bucket: Array = _big_buckets.get(cat, [])
			if bucket.is_empty() or bucket.back() != path:
				bucket.erase(path)
				bucket.append(path)
				_big_buckets[cat] = bucket
				_sync_big_alias()
		return _cache[path]
	var t: Texture2D = null
	if _pending_loads.has(path):
		# 실패한 요청도 get 호출이 있어야 Godot가 요청을 해제한다.
		t = ResourceLoader.load_threaded_get(path) as Texture2D
		_pending_loads.erase(path)
	if t == null and path != "" and ResourceLoader.exists(path):
		t = load(path)
	# 이 세 원화는 y=825부터 검은 띠와 표식이 있다. 거점·상점·명소에서 같은 영역을 쓴다.
	if t and path.begins_with(ROOT + "scenes/facility/") and path.get_file() in ["inn.png", "market.png", "ferry.png"] and t.get_size() == Vector2(1920, 1080):
		var clean := AtlasTexture.new()
		clean.atlas = t
		clean.region = Rect2(0, 90, 1920, 720)
		clean.filter_clip = true
		t = clean
	_cache[path] = t
	if t != null and cat != "":
		var bucket: Array = _big_buckets.get(cat, [])
		bucket.append(path)
		var limit: int = int(BIG_LIMITS.get(cat, 4))
		while bucket.size() > limit:
			_cache.erase(bucket.pop_front())  # 카테고리별 한도 초과 시 가장 오래된 텍스처만 해제
		_big_buckets[cat] = bucket
		_sync_big_alias()
	return t


func item_icon(id: String) -> Texture2D:
	var safe_id := _safe_icon_name(DataDB.base_id(id))
	if safe_id == "":
		return null
	var row := DataDB.get_row(safe_id)
	var t_own := tex(ROOT + "icons/items/%s.png" % safe_id)  # 전용 그림이 있으면 공용 그림보다 먼저
	if t_own:
		return t_own
	if row.has("icon"):
		var ic := _safe_icon_name(String(row["icon"]))
		if ic != "":
			var t := tex(ROOT + "icons/common/" + ic)
			if t:
				return t
	if row.has("icon_item"):
		var ii := _safe_icon_name(String(row["icon_item"]))
		if ii != "":
			return tex(ROOT + "icons/items/%s.png" % ii)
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


## 녹색 저고리 기본 표정이 추가되면 결의 자세보다 먼저 쓴다.
func mandeok_portrait() -> Texture2D:
	var neutral := portrait("expr/hero_mandeok_neutral")
	return neutral if neutral else portrait_expr("hero_mandeok", "resolve")


func hero_face() -> Texture2D:
	var scenario := DataDB.get_row(GameState.scenario_id) if GameState.scenario_id != "" else {}
	var fallback := ROOT + "portraits/hero_%s.png" % GameState.class_id
	if GameState.hero_name == "김만덕":
		fallback = ROOT + "portraits/hero_mandeok.png"
	var path := String(scenario.get("portrait", fallback))
	var face := tex(path.replace("/portraits/", "/portraits/hud/"))
	if not face:
		face = tex(path)
	return face if face else tex(fallback)


func portrait(id: String) -> Texture2D:
	var t := tex(ROOT + "portraits/%s.png" % id)
	if t == null:  # 변형 적은 원본 적의 초상을 같이 쓴다
		var base := String(DataDB.get_row(id).get("variant_of", ""))
		if base != "":
			t = tex(ROOT + "portraits/%s.png" % base)
		if t == null and id.begins_with("en_"):  # 초상이 아직 없는 새 적은 전투 도트를 대신 쓴다
			t = tex(ROOT + "characters/%s/idle.png" % id)
	return t


## 동료 편성 화면: SD 도트, 없으면 초상 (대화·도감은 초상 일러스트를 쓴다)
func party_sprite(cid: String) -> Texture2D:
	var t := tex(ROOT + "characters/%s/idle.png" % cid)
	return t if t else portrait(cid)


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


func region_map(region_id: String) -> Texture2D:
	return tex(String(DataDB.get_row(region_id).get("map_texture", "")))


## 지도 창에서 한지에 곱해 그리는 먹선·담채 그림(tools/art/make_hanji_map.py). region_id 가 "" 이면 전국
func hanji_path(region_id: String) -> String:
	return ROOT + "maps/hanji/%s.webp" % ("overworld" if region_id == "" else String(DataDB.get_row(region_id).get("map_texture", "")).get_file().get_basename())


## 지도 위 둥근 표시(없으면 핀 그림)
func round_marker(node_type: String) -> Texture2D:
	var t_ := tex(ROOT + "ui/markers/round/%s.png" % node_type)
	return t_ if t_ else node_marker(node_type)


func parallax(region_id: String, layer: String) -> Texture2D:
	var pdir := String(DataDB.get_row(region_id).get("parallax_dir", ""))
	if pdir == "":
		return null
	if layer == "far":
		var sf := tex(pdir + "far_skyfree.png")
		if sf:
			return sf
	return tex(pdir + layer + ".png")


func sprite_sheet(id: String, anim: String) -> Texture2D:
	return tex(ROOT + "characters/%s/%s.png" % [id, anim])


const COMP_PALETTES := [
	Color(0.86, 0.94, 1.0),   # 옥색
	Color(0.78, 0.86, 1.0),   # 청회
	Color(1.0, 0.86, 0.88),   # 연홍
	Color(0.88, 0.98, 0.86),  # 비취
	Color(1.0, 0.93, 0.78),   # 황토
	Color(0.92, 0.84, 1.0),   # 연자
	Color(0.98, 0.88, 0.76),  # 살구
	Color(0.82, 0.92, 0.92),  # 청자
]


func companion_archetype(cid: String) -> String:
	var row := DataDB.get_row(cid)
	var nm := String(row.get("name", ""))
	var fam := String(row.get("family", row.get("yu_bul_seon_type", "")))
	var role := String(row.get("role", ""))
	var cat := String(row.get("category", ""))
	if "여" in nm or "부인" in nm or "황진이" in nm or "사임당" in nm or "매창" in nm or "설죽" in nm or "논개" in nm or "계월향" in nm or "유관순" in nm or "바리" in nm or "심청" in nm or "자청비" in nm or "어우동" in nm or "허난설헌" in nm or "의녀" in nm or "해녀" in nm or "주모" in nm or "무당" in nm or "심방" in nm:
		return "arch_lady"
	if fam == "bul" or "대사" in nm or "스님" in nm or "원효" in nm or "의상" in nm or "도선" in nm or "진표" in nm or "혜초" in nm or "지눌" in nm:
		return "arch_monk"
	if fam == "seon" or "도사" in nm or "도령" in nm or "신선" in nm or "선녀" in nm or "홍길동" in nm or "전우치" in nm:
		return "arch_dosa"
	if role == "tank" or "장군" in nm or "착호" in nm or "병" in nm or "포졸" in nm or "의병" in nm or "이순신" in nm or "어영담" in nm or "나대용" in nm or "권율" in nm or "남이" in nm or "김종서" in nm or "김유신" in nm or "계백" in nm or "을지문덕" in nm:
		return "arch_warrior" if ("장" in nm or role == "attacker" or "유신" in nm or "순신" in nm or "영담" in nm or "대용" in nm or "권율" in nm or "종서" in nm) else "arch_guard"
	if "상인" in nm or "보부상" in nm or "사공" in nm or "뱃사람" in nm or "거상" in nm or "임상옥" in nm:
		return "arch_merchant"
	if fam == "yu" or "유생" in nm or "선비" in nm or "학자" in nm or "이황" in nm or "이이" in nm or "정약용" in nm or "박지원" in nm or "김정희" in nm or "신숙주" in nm:
		return "arch_scholar"
	if "군사" in cat or role == "attacker":
		return "arch_guard"
	return "arch_commoner"


func companion_palette_tint(cid: String) -> Color:
	return COMP_PALETTES[absi(cid.hash()) % COMP_PALETTES.size()]


func companion_sheet(cid: String, anim: String) -> Texture2D:
	var own := sprite_sheet(cid, anim)
	if own:
		return own
	var arch := companion_archetype(cid)
	var t := sprite_sheet(arch, anim)
	return t if t else sprite_sheet(arch, "idle")


func overworld() -> Texture2D:
	return tex(ROOT + "maps/overworld.png")


## 2026-12-31 새 틀(ui/kit): 예전 이름을 그대로 받아 쪽빛·한지 그림으로 바꿔 준다. [그림, 모서리 폭, 위쪽 띠 높이]
const KIT_FRAMES := {"lattice_panel": ["frame", 22, 22], "scroll_box": ["frame_l", 26, 26], "scroll_btn": ["plate", 14, 14], "wood_plate": ["tile", 12, 30], "window": ["win", 20, 64]}


## 테두리 그림(ui/kit, 없으면 옛 ui/frames/<name>.png). 그림은 최종 크기로 미리 줄여 둠. 없으면 null
func frame_style(name: String, corner: int, pad_h: int, pad_v: int) -> StyleBoxTexture:
	var kit: Array = KIT_FRAMES.get(name, [])
	var t := tex(ROOT + "ui/kit/%s.png" % kit[0]) if not kit.is_empty() else null
	var fresh := t != null
	if t == null:
		t = tex(ROOT + "ui/frames/%s.png" % name)
	if t == null:
		return null
	var sb := StyleBoxTexture.new()
	sb.texture = t
	sb.set_texture_margin_all(kit[1] if fresh else corner)
	if fresh:
		sb.texture_margin_top = kit[2]
		if name in ["window", "wood_plate"]:  # 구름 띠 무늬가 늘어지지 않게 이어 붙인다
			sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb


## 테두리 그림을 두른 판을 host 위에 놓는다(아래 메뉴·야영 화면 공용)
func framed(host: Control, rect: Rect2, frame: String, corner: int) -> Panel:
	var p := Panel.new()
	p.position = rect.position
	p.size = rect.size
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st: StyleBox = frame_style(frame, corner, 0, 0)
	if st == null:
		st = panel_style("hud", Color(0.97, 0.93, 0.83), Color(0.55, 0.36, 0.18))
	p.add_theme_stylebox_override("panel", st)
	host.add_child(p)
	return p


## 건물 아이콘(ui/fac/<name>.png)
func fac_icon(name: String) -> Texture2D:
	return tex(ROOT + "ui/fac/%s.png" % name) if name != "" else null


## 9-패치 패널 (없으면 StyleBoxFlat 대체)
func panel_style(name: String, fallback_bg: Color, border: Color) -> StyleBox:
	if name == "window":  # 큰 창: 위쪽 구름 띠(58px)에 제목 줄이 놓인다 → UiKit.window_head()
		var win := frame_style("window", 34, 38, 28)
		if win:
			win.content_margin_top = 8
			return win
		name = "modal"
	if name in ["modal", "hud", "battle"]:  # 작은 창: 쪽빛 천 테두리 한지
		var small := frame_style("lattice_panel", 34, 38, 30)
		if small:
			return small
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
