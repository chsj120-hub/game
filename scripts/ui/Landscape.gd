class_name Landscape
extends RefCounted
## 걷기 화면의 도트 풍경을 다른 화면(뱃길·역말·바다 싸움·길 위의 대화)에서도 그대로 쓰기 위한 그리기 모음.
## 부르는 쪽의 _draw 안에서 쓴다. ci 의 texture_filter 는 NEAREST 로 둔다.

const RIVER := "res://assets/parallax/river/"
const NIGHT := Color(0.42, 0.48, 0.74)
const ROAD_TOP := 576.0   ## 길 그림(1920×720)에서 땅이 시작하는 줄
const ROAD_END := 714.0
const SHORE := Vector2(284, 521)  ## 강 건너 산·물가 그림이 들어 있는 줄
const WATER := Vector2(512, 714)  ## 물결 그림이 들어 있는 줄


static func tint(night: bool) -> Color:
	return NIGHT if night else Color.WHITE


## 그림의 가로 띠(rows = 위·아래 줄)를 옆으로 이어 그린다. flip 이면 한 장씩 뒤집어 이어 금이 보이지 않게 한다
static func strip(ci: CanvasItem, tex: Texture2D, rows: Vector2, y: float, h: float, width: float, shift: float, tile_w: float, col: Color, flip := false) -> void:
	if tex == null:
		return
	var k := tex.get_height() / 720.0 if tex.get_height() >= 720 else 1.0
	var src := Rect2(0, rows.x * k, tex.get_width(), (rows.y - rows.x) * k)
	var i := floori(shift / tile_w)
	var x := -fposmod(shift, tile_w)
	while x < width:
		var w := tile_w + 1.0
		ci.draw_texture_rect_region(tex, Rect2(roundf(x), y, -w if flip and i % 2 != 0 else w, h), src, col)
		x += tile_w
		i += 1


static func sky(ci: CanvasItem, area: Vector2, h: float, scroll: float, night: bool) -> void:
	ci.draw_rect(Rect2(Vector2.ZERO, area), Color("2a3a63") if night else Color("8ec5e6"))
	var t := Assets.tex("res://assets/parallax/sky/%s.png" % ("night" if night else "day"))
	strip(ci, t, Vector2(0, 560), 0.0, h, area.x, scroll * 0.03, 1920.0 * 1.5, Color.WHITE)


## 고장의 먼 산·중간 풍경과 깨끗한 흙길. ground_y = 길이 시작하는 화면 줄, a = 진하기(다음 고장으로 겹쳐 바뀔 때)
static func land(ci: CanvasItem, area: Vector2, region: String, ground_y: float, scroll: float, night: bool, a := 1.0, zoom := 1.5) -> void:
	var c := Color(tint(night), a)
	var jeju := region == RoadStrip.JEJU
	var top := ground_y - ROAD_TOP * zoom
	for L in [["far", 0.12], ["mid", 0.4]]:
		if jeju and L[0] == "mid":  # 제주의 먼 그림에는 가운데 풍경까지 그려져 있다
			continue
		var t := Assets.parallax(region, String(L[0]))
		if jeju:  # 하늘을 뺀 그림은 한라산 둘레에 잘린 금이 남아 있어, 하늘까지 그려진 원본을 쓴다
			t = Assets.tex(String(DataDB.get_row(region).get("parallax_dir", "")) + "far.png")
		strip(ci, t, Vector2(0, 720), top, 720.0 * zoom, area.x, scroll * float(L[1]), 1920.0 * zoom, c, true)
	var soil: Color = FieldView.ROAD_TINT["basalt" if jeju else "highway"]
	strip(ci, Assets.tex(FieldView.SHARED_ROAD), Vector2(ROAD_TOP, ROAD_END), ground_y, area.y - ground_y, area.x, scroll, 1920.0 * zoom, Color(soil * tint(night), a))
	if GameState.season() == 3 or GameState.weather == "snow":
		ci.draw_rect(Rect2(0, ground_y + 20, area.x, area.y - ground_y), Color(Color(0.93, 0.95, 1.0) * tint(night), 0.6 * a))


## 하늘과 건너편 뭍, 물결. sea_y = 물이 시작하는 화면 줄
static func sea(ci: CanvasItem, area: Vector2, sea_y: float, scroll: float, night: bool) -> void:
	sky(ci, area, sea_y + 40.0, scroll, night)
	var far_h := (SHORE.y - SHORE.x) * 1.2
	strip(ci, Assets.tex(RIVER + "far.png"), SHORE, sea_y + 12.0 - far_h, far_h, area.x, scroll * 0.1, 1920.0 * 1.2, tint(night))
	water(ci, area, sea_y, scroll * 0.5, night)


## 물결만. 배 그림 위에 한 번 더 그려 뱃바닥을 물에 잠기게 한다.
## top = 뒤에 깐 물이 시작한 줄. 같은 scroll 로 부르면 뒤의 물과 금 없이 이어진다
static func water(ci: CanvasItem, area: Vector2, y: float, scroll: float, night: bool, top := -1.0) -> void:
	var cut := 0.0 if top < 0.0 else (y - top) / (area.y - top)
	strip(ci, Assets.tex(RIVER + "ground.png"), Vector2(lerpf(WATER.x, WATER.y, cut), WATER.y), y, area.y - y, area.x, scroll, 1920.0 * 1.5, tint(night))
