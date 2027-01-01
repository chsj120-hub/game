class_name MinigameBase
extends Control
## 4대 전투 미니게임 공통 베이스. 성공/실패를 finished 로 알린다.
## 결과 효과는 17_instances.json minigames.<type>.effects 가 CTBEngine.set_minigame 으로 적용한다.

signal finished(success: bool)

var title: String = ""
var instruction: String = ""
var time_limit: float = 15.0
var time_left: float = 15.0
var done: bool = false
var font: Font


static func create(kind: String, cfg: Dictionary, variant: String = "") -> MinigameBase:
	var mg: MinigameBase
	match kind:
		"archery": mg = load("res://scripts/minigames/ArcheryMinigame.gd").new()
		"bagua": mg = load("res://scripts/minigames/BaguaMinigame.gd").new()
		"ssireum": mg = load("res://scripts/minigames/SsireumMinigame.gd").new()
		"rhythm": mg = load("res://scripts/minigames/RhythmMinigame.gd").new()
		_: return null
	mg.title = String(cfg.get("name", kind)) + ("" if variant == "" else " — " + variant)
	mg.time_limit = float(cfg.get("time_limit", 15))
	return mg


const IMPL := {
	"archery": "res://scripts/minigames/ArcheryMinigame.gd", "bagua": "res://scripts/minigames/BaguaMinigame.gd",
	"ssireum": "res://scripts/minigames/SsireumMinigame.gd", "rhythm": "res://scripts/minigames/RhythmMinigame.gd",
	"quiz": "res://scripts/minigames/QuizMinigame.gd", "gauge": "res://scripts/minigames/GaugeMinigame.gd",
	"sliding": "res://scripts/minigames/SlidingMinigame.gd", "trace": "res://scripts/minigames/TraceMinigame.gd",
	"rubbing": "res://scripts/minigames/RubbingMinigame.gd", "timing": "res://scripts/minigames/TimingMinigame.gd",
}

var params: Dictionary = {}


## 21 시트 카탈로그 id 로 생성. 제한시간 = time × (1 + 0.03 × 해당 지식 랭크)
## overrides: 유산별 변형(24_story mg_variants) — params 키를 얕게 덮어씀(bank·size·zone·seed …). "_title" 은 제목 뒤에 붙임
static func create_from_catalog(mg_id: String, overrides: Dictionary = {}) -> MinigameBase:
	var row := DataDB.minigame(mg_id)
	if row.is_empty() or not IMPL.has(String(row.get("impl", ""))):
		push_warning("미니게임 정의 없음: " + mg_id)
		return null
	var mg: MinigameBase = load(IMPL[row["impl"]]).new()
	mg.title = String(row.get("name", mg_id))
	var p: Dictionary = row.get("params", {}).duplicate()
	for k in overrides.keys():
		if not String(k).begins_with("_"):
			p[k] = overrides[k]
	if overrides.has("_brief"):  # 현장 안내판(문답형에서 보여 준다)
		p["_brief"] = overrides["_brief"]
		p["_her"] = overrides.get("_her", "")  # 족자에 걸 유산 그림
	if String(overrides.get("_title", "")) != "":
		mg.title += " — " + String(overrides["_title"])
	mg.params = p
	var k := String(row.get("knowledge", "sa"))
	var bonus := float(DataDB.classes_doc.get("life_effects", {}).get("sa", {}).get("puzzle_time", 0.03))
	mg.time_limit = float(row.get("time", 20)) * (1.0 + bonus * int(GameState.party_knowledge().get(k, 0)))
	return mg


func _ready() -> void:
	font = (Assets.font_ui if Assets.font_ui else ThemeDB.fallback_font)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)  # anchors 만 바꾸면 크기가 0으로 남음
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	time_left = time_limit
	grab_focus()
	_setup()


func _setup() -> void:
	pass


func _process(delta: float) -> void:
	if done:
		return
	time_left -= delta
	_tick(delta)
	if time_left <= 0.0:
		_end(_on_timeout())
	queue_redraw()


func _tick(_delta: float) -> void:
	pass


## 시간 초과 시 성공 여부 판정 (기본: 실패)
func _on_timeout() -> bool:
	return false


func _end(success: bool) -> void:
	if done:
		return
	done = true
	for c in get_children():  # 글과 단추가 [종료] 위에 겹치지 않게(문답)
		if c is CanvasItem:
			c.hide()
	queue_redraw()
	await get_tree().create_timer(0.9).timeout
	finished.emit(success)
	queue_free()


func _draw() -> void:
	_draw_backdrop()
	var tf: Font = Assets.font_title if Assets.font_title else font
	draw_string(tf, Vector2(56, 62), title, HORIZONTAL_ALIGNMENT_LEFT, size.x - 300.0, 34, UiKit.CREAM)
	draw_string(font, Vector2(56, 102), instruction, HORIZONTAL_ALIGNMENT_LEFT, size.x - 112.0, 24, Color("e6eeea"))
	var bar_w := size.x - 112.0
	draw_rect(Rect2(56, 118, bar_w, 10), Color(0, 0, 0, 0.35))
	if time_limit > 0.0:  # [M9] 0 나누기 방지
		draw_rect(Rect2(56, 118, bar_w * clampf(time_left / time_limit, 0, 1), 10), UiKit.LINE if time_left > time_limit * 0.25 else Color("e0553a"))
	draw_string(tf, Vector2(size.x - 216, 62), "%.1f초" % maxf(time_left, 0), HORIZONTAL_ALIGNMENT_RIGHT, 160, 30, UiKit.GOLD)
	_draw_game()
	if done:
		var c := size / 2.0
		draw_style_box(_done_box, Rect2(c - Vector2(150, 56), Vector2(300, 112)))
		draw_string(tf, c + Vector2(-150, 18), "종료", HORIZONTAL_ALIGNMENT_CENTER, 300, 48, UiKit.CREAM)


var _done_box: StyleBox = UiKit.plate(0.96)
var _back_tex: Texture2D = UiKit.tex("back")


## 뒤판: 쪽빛 천에 금줄. 놀이마다 그 위에 자기 그림을 그린다
func _draw_backdrop() -> void:
	if _back_tex:
		draw_texture_rect(_back_tex, Rect2(Vector2.ZERO, size), true)
	else:
		draw_rect(Rect2(Vector2.ZERO, size), UiKit.DEEP)
	draw_rect(Rect2(20, 14, size.x - 40, 126), Color(UiKit.SHADE, 0.5))
	draw_rect(Rect2(12, 8, size.x - 24, size.y - 16), UiKit.LINE, false, 3.0)
	draw_rect(Rect2(20, 14, size.x - 40, size.y - 28), Color(UiKit.LINE, 0.45), false, 1.5)


func _draw_game() -> void:
	pass


var _paper_box: StyleBox = Assets.frame_style("lattice_panel", 34, 0, 0)
var _groove_box: StyleBoxFlat = UiKit.box(UiKit.SHADE, UiKit.LINE, 2, 6, 0, 0)


## 한지 판(천 테두리). r 은 종이 안쪽 크기
func _draw_paper(r: Rect2) -> void:
	if _paper_box:
		draw_style_box(_paper_box, r.grow(14))
	else:
		draw_rect(r, Assets.PAPER)


## 금줄 두른 홈(막대 놀이의 바탕)
func _draw_groove(r: Rect2) -> void:
	draw_style_box(_groove_box, r.grow(4))


## 왼쪽 아래 진행 글
func _draw_note(text: String) -> void:
	draw_string(font, Vector2(56, size.y - 30), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 25, UiKit.GOLD)


## 맞음은 동그라미, 빗나감은 가위표: 색을 가리기 어려워도 모양으로 안다
func _draw_ox(at: Vector2, ok: bool, r: float, col: Color) -> void:
	if ok:
		draw_arc(at, r, 0, TAU, 24, col, 3)
	else:
		draw_line(at - Vector2(r, r), at + Vector2(r, r), col, 3)
		draw_line(at - Vector2(r, -r), at + Vector2(r, -r), col, 3)


func _draw_center_text(text: String, y: float, fs: int, col: Color) -> void:
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(font, Vector2((size.x - w) / 2.0, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
