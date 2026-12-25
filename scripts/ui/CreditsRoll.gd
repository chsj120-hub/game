class_name CreditsRoll
extends Control
## 엔딩 크레딧 — 지나온 장면 그림 위로 글이 올라간다.
## 나오는 때: 본편 5장 완결 · 진엔딩 달성(GameState.credits_due 를 Main 이 보고 튼다) · 여정 마감 직후 · 설정의 [출처 · 크레딧]에서 다시 보기.
## 누르고 있으면(마우스·Space·Enter) 빨리 올라가고, ESC·[건너뛰기]로 닫는다. 화면이 없는 환경(헤드리스)에서는 곧바로 끝난다.

const SCENE := Vector2(1920, 1080)
const COL_X := 1090.0      ## 글이 올라가는 오른쪽 단
const COL_W := 740.0
const SPEED := 78.0        ## 1초에 올라가는 높이(px)
const FAST := 6.0
const GOLD := Color(1.0, 0.86, 0.5)
const IVORY := Color(1.0, 0.95, 0.85)

const CLOSING := {
	"cls_merchant": "곳간을 연 손은 비지 않았습니다.\n섬사람들의 밥 짓는 연기가 오늘도 바다를 건넙니다.",
	"cls_eosa": "마패는 품에 넣었으나 귀는 닫지 않았습니다.\n이름을 적은 공책은 아직 빈 장이 남았습니다.",
	"cls_dosa": "백두에서 한라까지, 산줄기는 다시 이어졌습니다.\n도사는 휘파람을 불며 다음 고개를 넘습니다.",
}
## 이야기 끝에 나오는 그림(assets/illust). 앞에는 그 주인공의 첫 장면 그림이 붙는다
const PICTURES := {
	"cls_merchant": ["ill_hero3_mandeok_gwandeok_porridge", "ill_hero3_mandeok_jeongjo_audience", "ill_hero3_mandeok_geumgang", "ill_nat_joun_ending"],
	"cls_eosa": ["ill_hero3_eosa_hwaseong_ledger", "ill_hero3_eosa_sangju_names", "ill_hero3_eosa_maphae_finale", "ill_nat_tongsinsa_ending"],
	"cls_dosa": ["ill_hero3_dosa_yanghwa_ghosts", "ill_hero3_dosa_crying_child", "ill_hero3_dosa_halla_seal", "ill_nat_baekdu_halla_ending"],
}

static var current: CreditsRoll

var _pics: Array = []
var _pic_a: TextureRect
var _pic_b: TextureRect
var _col: VBoxContainer
var _cb: Callable
var _pic_i := 0
var _pic_t := 0.0
var _pic_every := 9.0
var _t := 0.0
var _closing := false
var _bgm_before := ""


static func active() -> bool:
	return is_instance_valid(current)


## 지금 회차의 기록. 여정 마감은 상태를 지우므로 그 전에 떠 두어야 한다
static func snapshot() -> Dictionary:
	var gs := GameState
	var done_events := 0
	for eid in gs.events_state.keys():
		if String(gs.events_state[eid].get("status", "")) == "done":
			done_events += 1
	var mates: Array = []
	for cid in gs.companions.keys():
		mates.append(DataDB.display_name(String(cid)))
	return {
		"class": gs.class_id, "name": gs.hero_name, "scenario": gs.scenario_id, "cycle": gs.ng_cycle, "mates": mates,
		"home": OutpostSystem.building_image(OutpostSystem.building_stage()) if OutpostSystem.has_home() else "",
		"stats": [["길 위에서 보낸 날", "%d일" % gs.day()], ["발길이 닿은 고을", "%d곳" % gs.visited_nodes.size()],
			["찾아본 유산", "%d점" % gs.heritage_state.size()], ["매듭지은 이야기", "%d편" % (gs.completed_quests.size() + done_events)],
			["신분", Balance.rank_title(gs.rank, gs.class_id)]],
	}


## kind: ending(본편 완결) | true(진엔딩) | retire(여정 마감) | replay(설정에서 다시 보기: 결말 그림과 기록은 보이지 않음)
static func roll(host: Node, kind: String, snap: Dictionary, cb: Callable = Callable()) -> void:
	if DisplayServer.get_name() == "headless" or active() or host == null or not host.is_inside_tree():
		if cb.is_valid():
			cb.call()
		return
	var layer := CanvasLayer.new()  # HUD·메뉴보다 위에 그린다
	layer.layer = 110
	host.add_child(layer)
	var v := CreditsRoll.new()
	current = v
	layer.add_child(v)
	v._begin(kind, snap, cb)


func _begin(kind: String, snap: Dictionary, cb: Callable) -> void:
	_cb = cb
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var black := ColorRect.new()
	black.color = Color(0.03, 0.02, 0.015)
	_fill(black)
	_pic_a = _picture()
	_pic_b = _picture()
	var shade := TextureRect.new()  # 글이 놓이는 오른쪽으로 갈수록 어두워진다
	var gr := Gradient.new()
	gr.offsets = PackedFloat32Array([0.0, 0.42, 0.62, 1.0])
	gr.colors = PackedColorArray([Color(0, 0, 0, 0.05), Color(0.03, 0.02, 0.01, 0.35), Color(0.03, 0.02, 0.01, 0.86), Color(0.03, 0.02, 0.01, 0.92)])
	var gt := GradientTexture2D.new()
	gt.gradient = gr
	shade.texture = gt
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	_fill(shade)
	_col = VBoxContainer.new()
	_col.position = Vector2(COL_X, SCENE.y)
	_col.custom_minimum_size = Vector2(COL_W, 0)
	_col.add_theme_constant_override("separation", 10)
	_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_col)
	_write(kind, snap)
	var hint := Label.new()
	hint.text = "누르고 있으면 빨리 넘어갑니다"
	hint.position = Vector2(40, 1020)
	hint.add_theme_font_size_override("font_size", 24)
	hint.add_theme_color_override("font_color", Color(1, 0.95, 0.85, 0.7))
	hint.add_theme_color_override("font_outline_color", Color(0.1, 0.05, 0.02))
	hint.add_theme_constant_override("outline_size", 6)
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hint)
	var skip := Button.new()
	skip.text = "건너뛰기 ▶▶"
	skip.position = Vector2(40, 40)  # 글이 오른쪽 단으로 올라가므로 왼쪽에 둔다
	skip.size = Vector2(220, 60)
	skip.focus_mode = Control.FOCUS_NONE
	skip.pressed.connect(close)
	add_child(skip)
	_pics = _picture_list(kind, snap)
	if not _pics.is_empty():
		_pic_a.texture = _pics[0]
		_pic_a.modulate.a = 1.0
	_bgm_before = AudioManager.last_bgm
	AudioManager.play_bgm({"cls_merchant": "hero_merchant", "cls_eosa": "hero_eosa", "cls_dosa": "hero_dosa"}.get(String(snap.get("class", "")), "story_calm"), 1.6)
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 1.0)
	await get_tree().process_frame  # 글 높이는 한 번 배치된 뒤에 정해진다
	if not _pics.is_empty():
		_pic_every = maxf(5.0, (_col.size.y + SCENE.y) / SPEED / _pics.size())


func _fill(c: Control) -> void:
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(c)
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _picture() -> TextureRect:
	var t := TextureRect.new()
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	t.modulate.a = 0.0
	_fill(t)
	return t


func _picture_list(kind: String, snap: Dictionary) -> Array:
	var ids: Array = []
	var cls := String(snap.get("class", ""))
	var main_ev := DataDB.get_row(String(DataDB.get_row(String(snap.get("scenario", ""))).get("main", "")))
	for c in main_ev.get("opening_prologue", {}).get("cards", []):
		ids.append(String(c.get("illust", "")))
	if kind == "replay":  # 결말을 미리 보여 주지 않는다: 세 주인공의 첫 장면만
		ids.clear()
		for m in DataDB.main_scenarios():
			for c in m.get("opening_prologue", {}).get("cards", []):
				ids.append(String(c.get("illust", "")))
	else:
		ids.append_array(PICTURES.get(cls, []))
	var out: Array = []
	for id in ids:
		var tex: Texture2D = Assets.tex("res://assets/illust/%s.png" % String(id))
		if tex != null:
			out.append(tex)
	if kind != "replay" and String(snap.get("home", "")) != "":
		var h: Texture2D = Assets.tex(String(snap["home"]))
		if h != null:
			out.append(h)
	return out


func _write(kind: String, snap: Dictionary) -> void:
	_line("대동여지도 어드벤처", 58, GOLD)
	_line("삼한팔도 유람기", 36, IVORY)
	_gap(60)
	if kind != "replay":
		_line({"true": "진엔딩", "retire": "여정을 마치며"}.get(kind, "본편 완결"), 32, GOLD)
		if String(snap.get("name", "")) != "":
			_line(String(snap["name"]), 48, IVORY)
		_gap(10)
		_line(String(CLOSING.get(String(snap.get("class", "")), "길은 걷는 사람의 것이었습니다.")), 30, IVORY)
		_gap(70)
		_head("이번 여정" if int(snap.get("cycle", 1)) <= 1 else "제%d회차 여정" % int(snap["cycle"]))
		for s in snap.get("stats", []):
			_line("%s   %s" % [String(s[0]), String(s[1])], 30, IVORY)
		_gap(70)
		if not Array(snap.get("mates", [])).is_empty():
			_head("함께 걸은 사람들")
			_line(" · ".join(PackedStringArray(snap["mates"])), 28, IVORY)
			_gap(70)
	_head("이야기에 대하여")
	_line("우리 역사와 설화를 게임에 맞게 고쳐 쓴 것이며,\n새로 지어낸 이야기도 섞여 있습니다.\n도감 글 끝의 〔각색〕·〔창작〕 표시에서\n어디까지가 전해 오는 이야기인지 볼 수 있습니다.", 27, IVORY)
	_gap(70)
	_head("쓰인 도구와 자료")
	for r in [["게임 엔진", "Godot Engine 4.7.2 (MIT License)"], ["그림", "생성형 AI로 그린 뒤 골라 다듬음\nChatGPT · Gemini · ComfyUI"], ["영상", "Google Flow"],
			["배경 음악", "Suno로 만든 국악풍 창작곡"], ["효과음", "plinkfx"], ["전투 도트 효과", "pixelfx (patch-gg, MIT License)"],
			["글꼴", "고운바탕 · 고운돋움 · Noto Serif KR (SIL OFL 1.1)\n나눔손글씨 붓 (네이버 나눔글꼴)"],
			["유산 자료","국가유산청 공공데이터 · 위키미디어 커먼즈"]]:
		_line(String(r[0]), 23, GOLD)
		_line(String(r[1]), 27, IVORY)
		_gap(8)
	_gap(50)
	_head("국악 참고 음원 (공유마당 CC BY · 기증)")
	_line("한국저작권위원회 — 결혼행진곡 · 꽃노래 · 사랑의 인사 · 캐논 · 경기아리랑\n윤영현 — Beautiful Korea\n임다솔 — 우리네 소리를 듣다\n김정식 — 러브 테마", 25, IVORY)
	_gap(70)
	_head("유물 그림과 참고 사진")
	for hid in CodexEntries.PICTURE_CREDITS.keys():
		_line("%s — %s" % [DataDB.display_name(String(hid)), String(CodexEntries.PICTURE_CREDITS[hid])], 21, Color(1, 0.95, 0.85, 0.85))
	_gap(130)
	_line("함께 걸어 주셔서 고맙습니다", 40, GOLD)
	if kind in ["ending", "true"]:
		_gap(6)
		_line("길은 아직 이어집니다", 28, IVORY)
	_gap(360)


func _head(t: String) -> void:
	_line("─  %s  ─" % t, 28, GOLD)
	_gap(6)


func _gap(h: float) -> void:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_col.add_child(c)


func _line(t: String, fs: int, col: Color) -> void:
	var l := Label.new()
	l.text = t
	l.custom_minimum_size = Vector2(COL_W, 0)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", fs)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0.08, 0.04, 0.02))
	l.add_theme_constant_override("outline_size", 5)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_col.add_child(l)


func _process(delta: float) -> void:
	if _closing or _col == null:
		return
	_t += delta
	var fast := _t > 0.8 and (Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_ENTER))
	var k := delta * (FAST if fast else 1.0)
	_col.position.y -= SPEED * k
	_pic_t += k
	if _pic_t >= _pic_every and _pic_i + 1 < _pics.size():
		_pic_t = 0.0
		_pic_i += 1
		_pic_b.texture = _pics[_pic_i]
		_pic_b.modulate.a = 0.0
		var from := _pic_a
		_pic_a = _pic_b
		_pic_b = from
		var tw := create_tween().set_parallel(true)
		tw.tween_property(_pic_a, "modulate:a", 1.0, 1.2)
		tw.tween_property(from, "modulate:a", 0.0, 1.2)
	if _t > 1.0 and _col.position.y + _col.size.y < 0.0:
		close()


func close() -> void:
	if _closing:
		return
	_closing = true
	if _bgm_before != "":
		AudioManager.play_bgm(_bgm_before)
	if _cb.is_valid():
		_cb.call()  # 다음 화면을 뒤에 먼저 깔고 걷힌다
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.6)
	await tw.finished
	current = null
	get_parent().queue_free()  # 감싼 CanvasLayer 째로 지운다


func _input(ev: InputEvent) -> void:
	if not (ev is InputEventKey):
		return
	get_viewport().set_input_as_handled()  # 크레딧 중에는 게임 단축키를 막는다
	if ev.pressed and not ev.echo and ev.keycode == KEY_ESCAPE:
		close()
