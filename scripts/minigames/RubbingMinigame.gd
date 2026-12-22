extends MinigameBase
## 대동여지도 목판 탁본 인출: 먹방망이(마우스 드래그)로 한지를 두드려 판목 전체를 coverage 이상 찍어낸다.
## 판목 이미지 res://assets/minigames/takbon/sheet_<nn>.png 가 있으면 사용, 없으면 절차적 산줄기·물길 패턴.

const GRID := 32
var covered: Dictionary = {}
var need := 0.85
var brush := 42.0
var tex: Texture2D
var pattern_seed := 0
const COVER_PX := 8  ## 덮개 이미지 한 칸 픽셀(선형 필터에도 칸 경계가 번지지 않게 크게)
var _cover_img: Image
var _cover_tex: ImageTexture
var _base_tex: Texture2D  ## 판목 그림 또는 절차적 무늬(32×32)


func _setup() -> void:
	need = float(params.get("coverage", 0.85))
	brush = float(params.get("brush", 42))
	var sheet := int(params.get("sheet", 1))
	var p := "res://assets/minigames/takbon/sheet_%02d.png" % sheet
	if ResourceLoader.exists(p):
		tex = load(p)
	pattern_seed = sheet
	instruction = "마우스를 누른 채 한지 위를 문질러 먹을 입히세요 — %d%% 이상 인출 시 성공" % int(need * 100)


func _area() -> Rect2:
	return Rect2(size.x * 0.15, 150, size.x * 0.7, size.y - 200)


func _ratio() -> float:
	return float(covered.size()) / float(GRID * GRID)


func _gui_input(ev: InputEvent) -> void:
	if done:
		return
	if (ev is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)) or (ev is InputEventMouseButton and ev.pressed):
		var a := _area()
		var cw := a.size.x / GRID
		var ch := a.size.y / GRID
		var r := int(ceil(brush / cw))
		var cx := int((ev.position.x - a.position.x) / cw)
		var cy := int((ev.position.y - a.position.y) / ch)
		for dx in range(-r, r + 1):
			for dy in range(-r, r + 1):
				var x := cx + dx
				var y := cy + dy
				if x >= 0 and y >= 0 and x < GRID and y < GRID and Vector2(dx * cw, dy * ch).length() <= brush:
					if not covered.has(y * GRID + x):
						covered[y * GRID + x] = true
						if _cover_img:
							_cover_img.fill_rect(Rect2i(x * COVER_PX, y * COVER_PX, COVER_PX, COVER_PX), Color(0, 0, 0, 0))
		if _cover_tex:
			_cover_tex.update(_cover_img)
		if _ratio() >= need:
			_end(true)
		accept_event()


func _build_textures() -> void:
	if tex:
		_base_tex = tex
	else:
		var pat := Image.create(GRID, GRID, false, Image.FORMAT_RGBA8)
		for y in GRID:
			for x in GRID:
				var v := sin(x * 0.4 + pattern_seed) * cos(y * 0.35) + sin((x + y) * 0.2)
				pat.set_pixel(x, y, Color(0.1, 0.09, 0.08) if absf(v) < 0.25 else Color(0.45, 0.42, 0.38))
		_base_tex = ImageTexture.create_from_image(pat)
	_cover_img = Image.create(GRID * COVER_PX, GRID * COVER_PX, false, Image.FORMAT_RGBA8)
	_cover_img.fill(Color(0.95, 0.92, 0.84))
	for k in covered.keys():
		_cover_img.fill_rect(Rect2i(int(k) % GRID * COVER_PX, int(k) / GRID * COVER_PX, COVER_PX, COVER_PX), Color(0, 0, 0, 0))
	_cover_tex = ImageTexture.create_from_image(_cover_img)


func _on_timeout() -> bool:
	return _ratio() >= need


func _draw_game() -> void:
	var a := _area()
	draw_rect(a, Color(0.95, 0.92, 0.84))
	if _cover_tex == null:  # [P4] 판목 1장 + 아직 안 찍힌 칸을 가리는 한지 덮개 1장 = 드로우 2회
		_build_textures()
	draw_texture_rect(_base_tex, a, false)
	draw_texture_rect(_cover_tex, a, false)
	_draw_center_text("인출 %.0f%% / %d%%" % [_ratio() * 100, int(need * 100)], size.y - 20, 24, Color.WHITE)
