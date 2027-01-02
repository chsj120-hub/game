class_name FieldView
extends Control
## 걷기 화면(SubViewport 내부). 그림은 1920×720 으로 그리고 1.5배로 키워 1920×908 창에 맞춘다(보이는 곳은 LEFT~LEFT+1280, 115~720):
## 5층 동적 패럴럭스(동적 하늘·해/달·별·구름 → far_skyfree → mid → 지형 바닥길·발자국·캐릭터/동료 → near)
## + 2중 입체 GPUParticles2D 날씨(원경 뒤 / 근경 앞) + 24절기/낮밤 분위기 셰이더.

var traveler: TravelController
var font: Font
var weather_rect: ColorRect
var t := 0.0

const LAYERS := [
	{"name": "far", "par": 0.2, "y": 330.0, "amp": 120.0, "freq": 0.004, "col": Color(0.42, 0.5, 0.55)},
	{"name": "mid", "par": 0.5, "y": 430.0, "amp": 90.0, "freq": 0.007, "col": Color(0.3, 0.38, 0.36)},
	{"name": "near", "par": 1.25, "y": 560.0, "amp": 50.0, "freq": 0.012, "col": Color(0.2, 0.26, 0.22)},
]
const WEATHER_IDX := {"clear": 0, "rain": 1, "storm": 2, "snow": 3, "fog": 4}
const GROUND_Y := 604.0
const ZOOM := 1.5
const LEFT := 90.0   ## 창 왼쪽 끝에 오는 그림 x(일행 셋과 짐말까지 보이는 자리)
const VIEW := Vector2(1920, 1080 - Dashboard.H)
const HERO_SCALE := 0.78  ## 주인공 도트를 일행(키 100~114px)과 같은 키·머리 크기로 맞춘다
## 길 종류(RoadStrip.kind_for)마다 흙빛만 다르다. 길 그림은 깨끗한 흙길 한 장을 같이 쓴다
const ROAD_TINT := {"basalt": Color(0.72, 0.70, 0.70), "forest": Color(0.74, 0.70, 0.60), "pass": Color(0.80, 0.78, 0.74), "sea": Color(1.0, 1.0, 0.88),
	"river": Color(0.88, 0.86, 0.76), "paddy": Color(0.92, 0.88, 0.76), "wall": Color(0.98, 0.95, 0.84), "highway": Color(1.0, 0.97, 0.88)}
const SCROLL_MUL := 1.0  ## 걸은 거리 → 화면 흐름 배율. 걷는 모션에 맞춰 배경이 빨리 흐른다
var _road_tint := Color(0, 0, 0, 0)  ## 지금 흙빛(지형이 바뀌면 서서히 옮겨 간다). a = 0 이면 아직 정하지 않음
const SKY_DIR := "res://assets/parallax/sky/"
const SHARED_ROAD := "res://assets/parallax/map_02/ground.png"  ## 모든 지역이 함께 쓰는 흙길
const SHARED_NEAR := "res://assets/parallax/map_02/near.png"    ## 모든 지역이 함께 쓰는 발밑 풀
const RIVER_DIR := "res://assets/parallax/river/"
const RIVER_LAYERS := [["far", 0.12], ["mid", 0.4], ["ground", 1.0]]  ## [파일, 흐르는 속도]
const BOAT_BOTTOM := 664.0  ## 뱃바닥 화면 높이
const FRONT_Y := 636.0  ## near 그림은 이 줄 아래만 사람 앞에 온다. 윗부분은 사람 뒤.

var covers: Array = []  ## [P4] 이 화면을 덮는 창(거점 화면·지도). 하나라도 보이면 다시 그리지 않음

var _bg_layer: Control
var _weather_far: GPUParticles2D
var _weather_near: GPUParticles2D
var _hud_layer: Control  ## 길 이름 천·남은 길(원래 크기 1920×908 로 그림)
var _sun_layer: Control  ## 맑은 낮의 햇살과 금빛 티끌
var _sun_glow: GradientTexture2D
var _cloth: StyleBox
var _plate: StyleBox
var _brush: Font
var _goal := ""          ## 지금 가는 곳(바뀌면 전체 거리를 새로 잰다)
var _goal_li := 1.0
var _dust: Array = []  ## 발자국 흙먼지/눈가루 입자 [{x, y, vx, vy, life, max_life, size, col}]
var _dust_acc := 0.0
var _act := ""        ## 지금 하는 행동 모션(search·gather·hunt)
var _act_left := 0.0
var _act_t := 0.0
var _lightning_flash := 0.0
var _lightning_cd := 4.0

var _refresh_queued := false
var _dirty := true
var _last_shader_key := ""
var _last_weather_key := ""
var _par_region := ""
var _par_tex: Dictionary = {}
var _rails: Dictionary = {}  ## 배 그림 → 난간 줄
var _palette_shader: Shader
var _comp_mats: Dictionary = {}  ## cid -> ShaderMaterial


func _ready() -> void:
	font = (Assets.font_ui if Assets.font_ui else ThemeDB.fallback_font)
	size = Vector2(1920, 720)
	scale = Vector2(ZOOM, ZOOM)
	position = Vector2(-LEFT * ZOOM, VIEW.y - 720.0 * ZOOM)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST  # 도트가 흐려지지 않게(자식 층도 따름)
	if ResourceLoader.exists("res://shaders/palette_tint.gdshader"):
		_palette_shader = load("res://shaders/palette_tint.gdshader") as Shader

	# 1) 배경 레이어 (하늘·해/달·구름·far_skyfree·mid·바닥 길) — 부모(캐릭터) 뒤에 그림
	_bg_layer = Control.new()
	_bg_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg_layer.show_behind_parent = true
	var foliage := ShaderMaterial.new()
	foliage.shader = preload("res://shaders/season_foliage.gdshader")
	_bg_layer.material = foliage
	_bg_layer.draw.connect(_draw_bg_layer)
	add_child(_bg_layer)

	# 2) 원경 날씨 파티클 (캐릭터 뒤)
	_weather_far = _make_weather_particles(true)
	_weather_far.show_behind_parent = true
	add_child(_weather_far)

	# 3) 근경 날씨 파티클 (캐릭터 앞)
	_weather_near = _make_weather_particles(false)
	add_child(_weather_near)

	# 4) 절기·낮밤·안개 분위기 셰이더
	weather_rect = ColorRect.new()
	weather_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	weather_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/season_weather.gdshader")
	weather_rect.material = mat
	add_child(weather_rect)

	# 5) 햇살(더하기로 겹침)과 길 이름 천 (조명 셰이더 위, 항상 선명)
	_sun_layer = _flat_layer(_draw_sunlight)
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_sun_layer.material = add
	_sun_glow = GradientTexture2D.new()
	_sun_glow.fill = GradientTexture2D.FILL_RADIAL
	_sun_glow.fill_from = Vector2(0.5, 0.5)
	_sun_glow.fill_to = Vector2(1.0, 0.5)
	_sun_glow.gradient = Gradient.new()
	_sun_glow.gradient.set_color(0, Color.WHITE)
	_sun_glow.gradient.set_color(1, Color(1, 1, 1, 0))
	_hud_layer = _flat_layer(_draw_strip)
	_cloth = UiKit.cloth_title()
	_plate = UiKit.plate(0.86)
	_brush = UiKit.brush()

	GameState.stats_changed.connect(_queue_refresh)
	Settings.changed.connect(func(k):
		if k == "quality":
			_apply_quality())
	_apply_quality()
	_refresh()


## 화면 품질: [가볍게]에서는 날씨 입자·햇살·흙먼지를 쉬게 한다. 밤낮·안개의 빛깔은 그대로라 날씨는 알아볼 수 있다
func _apply_quality() -> void:
	_sun_layer.visible = not Settings.low()
	_dust.clear()
	_last_weather_key = ""
	_queue_refresh()


# ------------------------------------------------------------ 전투와 이어지는 장면
const HERO_X := 0.42           ## 걸을 때 주인공 자리(화면 폭 비율)
const SCREEN_GROUND := VIEW.y + (GROUND_Y - 720.0) * ZOOM  ## 창에서 본 발 높이(전투도 이 줄에 선다)
const HERO_H := 256.0 * HERO_SCALE * ZOOM                  ## 창에서 본 주인공 그림 높이
var fight := false             ## 이 풍경 위에서 싸우는 중(주인공은 전투 화면이 그린다)
var _away := 0.0               ## 0 = 걷는 자리, 1 = 싸우는 자리(일행은 화면 왼쪽 밖)
var _away_tw: Tween


static func hero_screen_x() -> float:
	return (1920.0 * HERO_X - LEFT) * ZOOM


## 걷던 풍경을 전투 배경으로 내준다. 배를 탄 채면 쓰지 않는다
func enter_battle() -> bool:
	if _boat_id() != "":
		return false
	fight = true
	_slide(0.0, 1.0)
	return true


## 싸움이 끝나면 주인공이 걷던 자리로 걸어 나오고 일행이 따라붙는다
func leave_battle() -> void:
	if fight:
		fight = false
		_slide(1.0, 0.0)


func _slide(from: float, to: float) -> void:
	if _away_tw:
		_away_tw.kill()
	_away = to
	_hud_layer.visible = not fight
	_dirty = true
	if DisplayServer.get_name() == "headless" or not is_inside_tree():
		return
	_away = from
	_away_tw = create_tween()
	_away_tw.tween_property(self, "_away", to, 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## 키우지 않은 원래 크기(1920×908)로 그리는 층
func _flat_layer(draw_cb: Callable) -> Control:
	var c := Control.new()
	c.size = VIEW
	c.scale = Vector2.ONE / ZOOM
	c.position = -position / ZOOM
	c.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(draw_cb)
	add_child(c)
	return c


func _make_weather_particles(is_far: bool) -> GPUParticles2D:
	var p := GPUParticles2D.new()
	p.position = Vector2(960.0, -20.0)
	p.amount = 90 if is_far else 140
	p.lifetime = 2.6 if is_far else 1.8
	p.preprocess = 1.5
	p.emitting = false
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(1060.0, 20.0, 1.0)
	pm.direction = Vector3(-0.15, 1.0, 0.0)
	pm.spread = 8.0
	pm.gravity = Vector3(0.0, 260.0, 0.0)
	pm.initial_velocity_min = 240.0 if is_far else 420.0
	pm.initial_velocity_max = 320.0 if is_far else 560.0
	pm.scale_min = 0.45 if is_far else 0.85
	pm.scale_max = 0.7 if is_far else 1.25
	p.process_material = pm
	p.texture = _particle_tex("snow")
	return p


## 도트 한 칸 = 2px 인 작은 모양
const PARTICLE_ART := {
	"rain": ["...#", "...#", "..#.", "..#.", "..o.", ".o..", ".o..", ".o..", "o...", "o..."],
	"snow": ["..o..", ".o#o.", "o###o", ".o#o.", "..o.."],
	"petal": [".##.", "###o", "##o.", ".o.."],
}


func _particle_tex(kind: String) -> Texture2D:
	var art: Array = PARTICLE_ART[kind]
	var img := Image.create(String(art[0]).length() * 2, art.size() * 2, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in art.size():
		var row := String(art[y])
		for x in row.length():
			if row[x] != ".":
				img.fill_rect(Rect2i(x * 2, y * 2, 2, 2), Color(1, 1, 1, 1.0 if row[x] == "#" else 0.6))
	return ImageTexture.create_from_image(img)


func _update_weather_particles() -> void:
	var gs := GameState
	var wkey := "%s|%d|%s" % [gs.weather, gs.season(), gs.season() == 1 and gs.is_night()]
	if wkey == _last_weather_key:
		return
	_last_weather_key = wkey
	_weather_far.visible = not Settings.low()
	_weather_near.visible = not Settings.low()
	if DisplayServer.get_name() == "headless" or Settings.low():
		_weather_far.emitting = false
		_weather_near.emitting = false
		return
	var w := gs.weather
	var s := gs.season()
	var mode := "none"
	if w in ["rain", "storm"]:
		mode = w
	elif w == "snow":
		mode = "snow"
	elif w == "clear" and s == 0:
		mode = "sakura"
	elif w == "clear" and s == 1 and gs.is_night():
		mode = "firefly"
	elif w == "clear" and s == 2:
		mode = "leaf"

	if mode == "none":
		_weather_far.emitting = false
		_weather_near.emitting = false
		return

	_weather_far.emitting = true
	_weather_near.emitting = true
	for idx in 2:
		var is_far := (idx == 0)
		var p: GPUParticles2D = _weather_far if is_far else _weather_near
		var pm := p.process_material as ParticleProcessMaterial
		p.position.y = 510.0 if mode == "firefly" else -20.0
		pm.emission_box_extents.y = 92.0 if mode == "firefly" else 20.0
		pm.color_ramp = null
		match mode:
			"firefly":
				p.texture = _particle_tex("snow")
				p.amount = 24 if is_far else 12
				p.lifetime = 3.8
				pm.gravity = Vector3(2, -3, 0)
				pm.direction = Vector3(-0.6, -0.4, 0)
				pm.initial_velocity_min = 6.0
				pm.initial_velocity_max = 20.0
				pm.angular_velocity_min = 0.0
				pm.angular_velocity_max = 0.0
				pm.color = Color("f4ff8c")
				var glow := GradientTexture1D.new()
				glow.gradient = Gradient.new()
				glow.gradient.set_color(0, Color.TRANSPARENT)
				glow.gradient.set_color(1, Color.TRANSPARENT)
				glow.gradient.add_point(0.4, Color.WHITE)
				pm.color_ramp = glow
			"rain", "storm":
				var is_storm := (mode == "storm")
				p.texture = _particle_tex("rain")
				p.amount = (140 if is_far else 220) if is_storm else (85 if is_far else 130)
				p.lifetime = 0.85 if is_storm else 1.15
				pm.gravity = Vector3(-180.0 if is_storm else -60.0, 900.0 if is_storm else 640.0, 0.0)
				pm.direction = Vector3(-0.35 if is_storm else -0.14, 1.0, 0.0)
				pm.initial_velocity_min = 420.0 if is_far else 680.0
				pm.initial_velocity_max = 560.0 if is_far else 880.0
				pm.color = Color(0.78, 0.86, 0.98, 0.55 if is_far else 0.78)
				pm.angular_velocity_min = 0.0
				pm.angular_velocity_max = 0.0
			"snow":
				p.texture = _particle_tex("snow")
				p.amount = 75 if is_far else 110
				p.lifetime = 4.2 if is_far else 3.0
				pm.gravity = Vector3(12.0, 38.0, 0.0)
				pm.direction = Vector3(0.08, 1.0, 0.0)
				pm.initial_velocity_min = 38.0 if is_far else 65.0
				pm.initial_velocity_max = 68.0 if is_far else 110.0
				pm.color = Color(0.96, 0.98, 1.0, 0.55 if is_far else 0.88)
				pm.angular_velocity_min = -40.0
				pm.angular_velocity_max = 40.0
			"sakura", "leaf":
				p.texture = _particle_tex("petal")
				p.amount = 28 if is_far else 40
				p.lifetime = 4.6 if is_far else 3.4
				pm.gravity = Vector3(-22.0, 32.0, 0.0)
				pm.direction = Vector3(-0.35, 1.0, 0.0)
				pm.initial_velocity_min = 45.0 if is_far else 75.0
				pm.initial_velocity_max = 80.0 if is_far else 125.0
				pm.color = Color(1.0, 0.76, 0.84, 0.75) if mode == "sakura" else Color(0.88, 0.42, 0.14, 0.82)
				pm.angular_velocity_min = -90.0
				pm.angular_velocity_max = 90.0
		p.restart()


## 탐색·채집·사냥 도트 모션을 잠깐 보인다
func play_action(anim: String) -> void:
	_act = anim
	_act_left = 1.8
	_act_t = 0.0
	_dirty = true


func _queue_refresh() -> void:
	_dirty = true
	if not _refresh_queued:
		_refresh_queued = true
		call_deferred("_do_refresh")


func _do_refresh() -> void:
	_refresh_queued = false
	_refresh()


func _refresh() -> void:
	var gs := GameState
	_update_weather_particles()
	var skey := "%d|%s|%d|%s" % [gs.season(), gs.weather, int(gs.minutes / 5), gs.current_region]
	if skey == _last_shader_key:
		return
	_last_shader_key = skey
	var foliage := _bg_layer.material as ShaderMaterial
	foliage.set_shader_parameter("season", gs.season())
	foliage.set_shader_parameter("frost", gs.weather == "snow")
	var mat := weather_rect.material as ShaderMaterial
	mat.set_shader_parameter("season", gs.season())
	mat.set_shader_parameter("weather", int(WEATHER_IDX.get(gs.weather, 0)))
	mat.set_shader_parameter("term_progress", float(gs.solar_term_index() % 6) / 6.0)
	mat.set_shader_parameter("night", _night_factor())
	var clim := String(DataDB.get_row(gs.current_region).get("climate", "temperate"))
	mat.set_shader_parameter("intensity", {"warm": 0.45, "temperate": 0.6, "cold": 0.75, "frigid": 0.9}.get(clim, 0.6))
	_dirty = true


func _night_factor() -> float:
	var m := float(GameState.minutes % 1440) / 60.0
	var dh: Array = DataDB.overview.get("time", {}).get("day_hours", [5, 19])
	var dawn := float(dh[0])
	var dusk := float(dh[1])
	if m >= dawn + 1 and m <= dusk - 1:
		return 0.0
	if m > dusk - 1 and m < dusk + 1:
		return (m - (dusk - 1)) / 2.0
	if m > dawn - 1 and m < dawn + 1:
		return 1.0 - (m - (dawn - 1)) / 2.0
	return 1.0


func _dawn_dusk_factor() -> float:
	var m := float(GameState.minutes % 1440) / 60.0
	var dh: Array = DataDB.overview.get("time", {}).get("day_hours", [5, 19])
	var dawn := float(dh[0])
	var dusk := float(dh[1])
	var d_dawn := maxf(0.0, 1.0 - absf(m - dawn) / 1.3)
	var d_dusk := maxf(0.0, 1.0 - absf(m - dusk) / 1.4)
	return maxf(d_dawn, d_dusk)


func _redraw_all() -> void:
	_bg_layer.queue_redraw()
	queue_redraw()
	_sun_layer.queue_redraw()
	_hud_layer.queue_redraw()


func _process(delta: float) -> void:
	for c in covers:
		if is_instance_valid(c) and c.visible:
			return
	var moving := traveler != null and traveler.moving and not fight
	if not moving and _away_tw and _away_tw.is_running():  # 싸움터로 물러서거나 돌아오는 동안
		t += delta
		_dirty = true
	if _act_left > 0.0:  # 탐색·채집·사냥 동작
		_act_left -= delta
		_act_t += delta
		if _act_left <= 0.0:
			_act = ""
		_dirty = true
	if _lightning_flash > 0.0:
		_lightning_flash = maxf(0.0, _lightning_flash - delta * 3.5)
		_dirty = true
	if GameState.weather == "storm" and DisplayServer.get_name() != "headless":
		_lightning_cd -= delta
		if _lightning_cd <= 0.0:
			_lightning_cd = randf_range(5.0, 11.0)
			_lightning_flash = 0.75
			_dirty = true
	if moving:
		t += delta
		_step_dust(delta)
		_refresh()
		_dirty = false
		_redraw_all()
	elif not _dust.is_empty():
		_step_dust(delta)
		_redraw_all()
	elif _dirty:
		_dirty = false
		_redraw_all()


func _step_dust(delta: float) -> void:
	var moving := traveler != null and traveler.moving and not fight
	if moving and not Settings.low():
		_dust_acc += delta
		if _dust_acc >= 0.14:
			_dust_acc = 0.0
			var is_snow := GameState.season() == 3 or GameState.weather == "snow"
			var is_wet := GameState.weather in ["rain", "storm"]
			var col := Color(0.95, 0.97, 1.0, 0.75) if is_snow else (Color(0.65, 0.78, 0.92, 0.6) if is_wet else Color(0.62, 0.50, 0.36, 0.55))
			_dust.append({
				"x": size.x * 0.42 - 12.0 + randf_range(-8.0, 8.0),
				"y": GROUND_Y - 2.0,
				"vx": -randf_range(35.0, 75.0),
				"vy": -randf_range(14.0, 34.0),
				"life": 0.55,
				"max_life": 0.55,
				"size": randf_range(2.5, 5.5),
				"col": col,
			})
	for i in range(_dust.size() - 1, -1, -1):
		var d: Dictionary = _dust[i]
		d["life"] = float(d["life"]) - delta
		if float(d["life"]) <= 0.0:
			_dust.remove_at(i)
		else:
			d["x"] = float(d["x"]) + float(d["vx"]) * delta
			d["y"] = float(d["y"]) + float(d["vy"]) * delta
			d["vy"] = float(d["vy"]) + 38.0 * delta


func _scroll() -> float:
	return traveler.walked_total * SCROLL_MUL if traveler else 0.0


func _ensure_parallax_cache() -> void:
	var gs := GameState
	if _par_region != gs.current_region:
		_par_region = gs.current_region
		_road_tint.a = 0.0  # 새 권역은 제 흙빛으로 바로 시작한다
		_par_tex.clear()
		Assets.preload_region(gs.current_region, false)
		for L in LAYERS:
			var lname := String(L["name"])
			if lname == "near" or (_par_region == "MAP_17" and lname == "mid" and _par_tex.get("far")):
				continue  # 제주의 원경에 이미 산·중경·민가가 모두 그려져 있다.
			_par_tex[lname] = Assets.parallax(gs.current_region, lname)
		_par_tex["ground"] = Assets.tex(SHARED_ROAD)
		_par_tex["near"] = Assets.tex(SHARED_NEAR)


## 그림 전체에 입히는 색: 노을은 주황, 밤은 푸른빛, 비는 가라앉은 색
func _layer_tint() -> Color:
	var dd := _dawn_dusk_factor()
	var c := Color.WHITE.lerp(Color(0.38, 0.44, 0.70), _night_factor() * (1.0 - dd * 0.65))
	c = c.lerp(c * Color(1.12, 0.86, 0.68), dd)
	var w: String = GameState.weather
	if w == "rain":
		c *= Color(0.68, 0.73, 0.82)
	elif w == "storm":
		c *= Color(0.60, 0.65, 0.76)
	elif w == "snow":
		c *= Color(0.94, 0.96, 1.0)
	return c


## 하늘 그림(낮·비·눈) 위에 밤 → 노을 순서로 겹쳐서 시간이 부드럽게 바뀐다
func _draw_sky_and_celestial(canvas: Control) -> void:
	var gs := GameState
	var night := _night_factor()
	var dd := _dawn_dusk_factor()
	var w: String = gs.weather
	var cloudy := w in ["rain", "storm", "snow", "fog"]
	var base := "rain" if w in ["rain", "storm"] else ("snow" if w in ["snow", "fog"] else "day")
	_draw_sky(canvas, base, Color(0.75, 0.75, 0.82) if w == "storm" else Color.WHITE)
	if night > 0.0:
		_draw_sky(canvas, "night", Color(1, 1, 1, night * (0.82 if cloudy else 1.0)))
	if dd > 0.0:
		_draw_sky(canvas, "dusk", Color(1, 1, 1, dd * (0.3 if cloudy else 0.92)))

	if not cloudy:  # 해와 달
		if night < 0.85:
			var prog := clampf((float(gs.minutes % 1440) / 60.0 - 5.0) / 14.0, 0.0, 1.0)
			var sun_p := Vector2(LEFT + 110.0 + prog * 1060.0, 330.0 - sin(prog * PI) * 130.0)
			var sun_c := Color(1.0, 0.95, 0.78).lerp(Color(1.0, 0.62, 0.30), dd)
			_pixel_disc(canvas, sun_p, 44.0, Color(sun_c, (1.0 - night) * 0.22))
			_pixel_disc(canvas, sun_p, 26.0, Color(sun_c, (1.0 - night) * 0.95))
		else:
			var moon_p := Vector2(LEFT + 1010.0, 245.0)
			_pixel_disc(canvas, moon_p, 38.0, Color(0.85, 0.90, 1.0, night * 0.16))
			_pixel_disc(canvas, moon_p, 24.0, Color(0.96, 0.95, 0.85, night * 0.95))

	if _lightning_flash > 0.0:
		canvas.draw_rect(Rect2(0, 0, size.x, 560), Color(0.9, 0.95, 1.0, _lightning_flash * 0.55))


func _draw_sky(canvas: Control, kind: String, col: Color) -> void:
	var tex := Assets.tex(SKY_DIR + kind + ".png")
	if tex == null:
		canvas.draw_rect(Rect2(0, 0, size.x, 560), Color(0.5, 0.7, 0.9) * col)
		return
	var off := roundf(fmod(_scroll() * 0.03 + t * 3.0, size.x) / 2.0) * 2.0
	for x in [-off, size.x - off]:
		canvas.draw_texture_rect(tex, Rect2(x, 0, size.x, 560), false, col)


## 4px 칸으로 그린 둥근 해·달
func _pixel_disc(canvas: Control, c: Vector2, r: float, col: Color) -> void:
	var y := -r
	while y < r:
		var half := roundf(sqrt(maxf(0.0, r * r - (y + 2.0) * (y + 2.0))) / 4.0) * 4.0
		canvas.draw_rect(Rect2(c.x - half, c.y + y, half * 2.0, 4.0), col)
		y += 4.0


func _draw_terrain_road(canvas: Control) -> void:
	var gs := GameState
	var terr := traveler.terrain_now if traveler and traveler.terrain_now != "" else "road"
	var is_winter := gs.season() == 3 or gs.weather == "snow"
	var ground_tex: Texture2D = _par_tex.get("ground")
	if ground_tex:
		var kind := RoadStrip.kind_for(terr, traveler.near_water if traveler else "", String(DataDB.get_row(gs.current_node).get("type", "")), gs.season(), gs.current_region)
		var want: Color = ROAD_TINT.get(kind, Color(1.0, 0.96, 0.86))
		_road_tint = want if _road_tint.a == 0.0 else _road_tint.lerp(want, 0.02)
		var goff := fmod(_scroll(), size.x)
		for x in [-goff, size.x - goff]:
			canvas.draw_texture_rect(ground_tex, Rect2(x, 0, size.x, size.y), false, _road_tint * _layer_tint())
		if is_winter:  # 겨울에는 맑아도 길에 눈
			_draw_snow_cover(canvas, goff)
		_draw_dust(canvas)
		return
	var road_top := 580.0
	var ground_col := Color(0.48, 0.40, 0.30)
	var stripe_col := Color(0.38, 0.30, 0.22, 0.55)
	if is_winter:
		ground_col = Color(0.84, 0.88, 0.94)
		stripe_col = Color(0.68, 0.75, 0.84, 0.55)
	elif terr == "mountain":
		ground_col = Color(0.39, 0.36, 0.32)
		stripe_col = Color(0.28, 0.25, 0.22, 0.6)
	elif terr == "water":
		ground_col = Color(0.55, 0.50, 0.40)
		stripe_col = Color(0.24, 0.46, 0.62, 0.45)
	ground_col *= _layer_tint()

	canvas.draw_rect(Rect2(0, road_top, size.x, size.y - road_top), ground_col)
	canvas.draw_rect(Rect2(0, road_top, size.x, 4.0), ground_col.darkened(0.25))
	var off := fmod(_scroll() * 1.0, 120.0)
	for i in range(-1, 18):
		var sx := float(i * 120) - off
		canvas.draw_rect(Rect2(sx + 10.0, road_top + 28.0, 38.0, 6.0), stripe_col)
		canvas.draw_rect(Rect2(sx + 66.0, road_top + 64.0, 26.0, 5.0), stripe_col)
	_draw_dust(canvas)


## 눈 오는 날: 길에 쌓인 눈과 얼룩
func _draw_snow_cover(canvas: Control, goff: float) -> void:
	var tint := _layer_tint()
	for band in 8:
		canvas.draw_rect(Rect2(0, 566 + band * 4, size.x, 4), Color(0.93, 0.95, 1.0, band * 0.08) * tint)
	canvas.draw_rect(Rect2(0, 598, size.x, size.y - 598), Color(0.93, 0.95, 1.0, 0.64) * tint)
	for i in 60:
		var x := snappedf(fposmod(float(i * 173) - goff, size.x), 2.0)
		var y := 580.0 + float((i * 47) % 68) * 2.0
		canvas.draw_rect(Rect2(x, y, 12.0 + float(i % 4) * 8.0, 4.0), Color(1, 1, 1, 0.9) * tint)


func _draw_scroll(canvas: Control, tex: Texture2D, par: float) -> void:
	if tex == null:
		return
	var off := fmod(_scroll() * par, size.x)
	for x in [-off, size.x - off]:
		canvas.draw_texture_rect(tex, Rect2(x, 0, size.x, size.y), false, _layer_tint())


func _draw_dust(canvas: Control) -> void:
	for d in _dust:
		var a := clampf(float(d["life"]) / float(d["max_life"]), 0.0, 1.0)
		var dc: Color = d["col"]
		canvas.draw_circle(Vector2(float(d["x"]), float(d["y"])), float(d["size"]) * (1.3 - a * 0.4), Color(dc.r, dc.g, dc.b, dc.a * a))


## 같은 봉우리 두 개가 한 화면에 잡히지 않도록 제주 원경은 넓혀 왕복 연결한다.
func _draw_jeju_panorama(tex: Texture2D, distance: float) -> void:
	# 원화의 오른쪽 끝에는 두 번째 봉우리가 있어 첫 봉우리 주변만 사용한다.
	var src := Rect2(tex.get_width() * 0.05, 0, tex.get_width() * 0.75, tex.get_height())
	var width := roundf(size.x * 1.25)
	if width <= 0:
		return
	var index := floori(distance / width)
	var x := -fposmod(distance, width)
	var tint := _layer_tint()
	while x < size.x:
		var rect := Rect2(roundf(x), -44, width if index % 2 == 0 else -width, size.y + 90)
		_bg_layer.draw_texture_rect_region(tex, rect, src, tint)
		x += width
		index += 1


func _draw_bg_layer() -> void:
	_ensure_parallax_cache()
	_draw_sky_and_celestial(_bg_layer)
	if _boat_id() != "":  # 뱃길: 집·길 대신 강 풍경
		for L in RIVER_LAYERS:
			_draw_scroll(_bg_layer, Assets.tex(RIVER_DIR + String(L[0]) + ".png"), float(L[1]))
		return
	var has_far: bool = _par_tex.get("far") != null
	for L in LAYERS:
		var lname := String(L["name"])
		if lname == "near":
			continue  # near 는 캐릭터 앞 전경 층(FieldView._draw)에서 그림
		var tex: Texture2D = _par_tex.get(lname)
		var off := fmod(_scroll() * float(L["par"]), size.x)
		if tex and lname == "far" and _par_region == "MAP_17":
			_draw_jeju_panorama(tex, _scroll() * float(L["par"]))
		elif tex:
			_bg_layer.draw_texture_rect(tex, Rect2(-off, 0, size.x, size.y), false, _layer_tint())
			_bg_layer.draw_texture_rect(tex, Rect2(size.x - off, 0, size.x, size.y), false, _layer_tint())
		elif not has_far:
			_procedural_ridge(_bg_layer, L, _scroll() * float(L["par"]))
	_draw_terrain_road(_bg_layer)
	_draw_near(_bg_layer, 0.0, FRONT_Y)


## 그리는 순서(뒤 → 앞): 하늘 → 먼 산 → 중경 → 길 → near 윗부분 → [일행·주인공] → near 발밑 띠
## 어느 지역 그림이 아무리 높아도 사람 몸을 가리지 않는다.
func _draw() -> void:
	_ensure_parallax_cache()
	_draw_walker()
	_draw_near(self, FRONT_Y, size.y)
	if GameState.weather in ["rain", "storm"]:
		_draw_splashes()


## 땅이나 물에 빗방울이 튀는 자국
func _draw_splashes() -> void:
	var step := int(t * 9.0)
	for i in 26:
		var k := (i * 37 + (step + i) / 3 * 131) % 1000
		var p := Vector2(float((k * 73 + i * 211) % 960) * 2.0, 610.0 + float((k * 29) % 52) * 2.0)
		var phase := (step + i) % 3
		var col := Color(0.86, 0.92, 1.0, 0.7 - 0.2 * phase)
		if phase == 0:
			draw_rect(Rect2(p, Vector2(4, 4)), col)
		else:
			draw_rect(Rect2(p + Vector2(-4 * phase, 0), Vector2(4, 2)), col)
			draw_rect(Rect2(p + Vector2(4 * phase, 0), Vector2(4, 2)), col)


## near 그림의 y0~y1 가로 띠만 그린다
func _draw_near(canvas: Control, y0: float, y1: float) -> void:
	var near_tex: Texture2D = _par_tex.get("near")
	if near_tex == null or _boat_id() != "":
		return
	var off := fmod(_scroll() * 1.25, size.x)
	var k := near_tex.get_height() / size.y
	var src := Rect2(0, y0 * k, near_tex.get_width(), (y1 - y0) * k)
	for x in [-off, size.x - off]:
		canvas.draw_texture_rect_region(near_tex, Rect2(x, y0, size.x, y1 - y0), src, _layer_tint())


func _procedural_ridge(canvas: Control, L: Dictionary, shift: float) -> void:
	var pts := PackedVector2Array()
	pts.append(Vector2(0, size.y))
	var x := 0.0
	var f := float(L["freq"])
	while x <= size.x + 16:
		var xx := x + shift
		var y: float = float(L["y"]) - float(L["amp"]) * (0.6 * sin(xx * f) + 0.4 * sin(xx * f * 2.7 + 1.3)) * 0.5 - float(L["amp"]) * 0.5
		pts.append(Vector2(x, y))
		x += 16.0
	pts.append(Vector2(size.x, size.y))
	canvas.draw_colored_polygon(pts, L["col"])


func _draw_walker() -> void:
	var gs := GameState
	if fight:  # 주인공은 전투 화면이 그린다. 일행은 왼쪽으로 물러난다
		if _away < 1.0:
			_draw_party_line(Vector2(size.x * HERO_X - _away * 900.0, GROUND_Y), true)
		return
	var moving := (traveler != null and traveler.moving) or _away > 0.0
	var base := Vector2(lerpf(size.x * HERO_X, LEFT + BattleFx.ALLY_X / ZOOM, _away), GROUND_Y)
	var bob := sin(t * 10.0) * 3.0 if moving else sin(t * 2.4) * 1.2
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	var boat := _boat_id()
	var deck := {}
	if boat != "":  # 물길: 배 → 사람 → 뱃전(다리를 가림) → 물결
		deck = _draw_boat(boat)
		if not deck.is_empty():
			base = deck["hero"]
			moving = false  # 배 위에서는 걷지 않는다
			bob = 0.0
	else:
		_draw_party_line(base - Vector2(_away * 500.0, 0), moving)
		draw_colored_polygon(_ellipse(base + Vector2(0, 2), 56.0, 12.0), Color(0.15, 0.08, 0.03, 0.15))
		draw_colored_polygon(_ellipse(base + Vector2(0, 2), 40.0, 7.0), Color(0.08, 0.04, 0.02, 0.23))

	var acting := _act != "" and not moving and boat == ""
	var sheet := Assets.sprite_sheet("hero_" + gs.class_id, _act if acting else ("walk" if moving else "idle"))
	if sheet == null and acting:
		sheet = Assets.sprite_sheet("hero_" + gs.class_id, "idle")
		acting = false
	if sheet:  # 128×128 프레임 가로 배열
		var frames := maxi(1, int(sheet.get_width() / 128))
		var fi := int(t * 10.0) % frames if moving else 0
		if acting:
			fi = int(_act_t * 3.0) % frames
			bob = 0.0
		draw_texture_rect_region(sheet, Rect2(base + Vector2(-128, -254) * HERO_SCALE + Vector2(0, bob), Vector2(256, 256) * HERO_SCALE), Rect2(fi * 128, 0, 128, 128),
			Color.WHITE.lerp(_layer_tint(), 0.5))  # 주인공은 조금 덜 어둡게
	else:
		var p := base + Vector2(0, bob)
		draw_colored_polygon(PackedVector2Array([p + Vector2(-22, 0), p + Vector2(-14, -60), p + Vector2(14, -60), p + Vector2(22, 0)]), Color(0.92, 0.9, 0.85))
		draw_circle(p + Vector2(0, -74), 13, Color(0.93, 0.78, 0.62))
		draw_rect(Rect2(p + Vector2(-26, -90), Vector2(52, 4)), Color(0.1, 0.1, 0.1))
		draw_rect(Rect2(p + Vector2(-9, -104), Vector2(18, 14)), Color(0.1, 0.1, 0.1))
		if moving:
			var sw := sin(t * 10.0) * 10.0
			draw_line(p + Vector2(-6, 0), p + Vector2(-6 + sw, 18), Color(0.3, 0.25, 0.2), 4)
			draw_line(p + Vector2(6, 0), p + Vector2(6 - sw, 18), Color(0.3, 0.25, 0.2), 4)
	if not deck.is_empty():
		_draw_boat_front(deck)


## 물길을 건널 때 탈 배. 장착한 배가 먼저, 없으면 배낭의 배
func _boat_id() -> String:
	if traveler == null or traveler.terrain_now != "water":
		return ""
	var ids: Array = [String(GameState.equipped.get("mount", ""))] + GameState.inventory.keys()
	for id in ids:
		if String(id) != "" and String(DataDB.get_row(String(id)).get("terrain", "")) == "water":
			return String(id)
	return ""


## 배를 그리고, 사람이 설 자리와 뱃전 위치를 돌려준다. 동행은 갑판에 한 명씩 선다
func _draw_boat(boat: String) -> Dictionary:
	var tex := Assets.sprite_sheet(boat, "walk")
	if tex == null:
		return {}
	var sz := tex.get_size() * 2.0
	var sway := roundf(sin(t * 2.2) * 2.0) * 2.0
	var pos := Vector2(roundf(size.x * 0.42 - sz.x * 0.55), BOAT_BOTTOM - sz.y + sway)
	draw_texture_rect(tex, Rect2(pos, sz), false, _layer_tint())
	var rail := _rail_row(tex)
	var feet := pos.y + rail * 2.0 + 34.0
	var gs := GameState
	for i in range(mini(gs.party.size(), 3) - 1, -1, -1):
		var crew := Assets.sprite_sheet("crew_" + gs.class_id, str(i + 1))
		if crew:
			var cs := crew.get_size() * 2.0
			var cx := pos.x + sz.x * (0.66 - 0.13 * i)
			draw_texture_rect(crew, Rect2(Vector2(cx - cs.x / 2.0, feet - cs.y), cs), false, _layer_tint())
	return {"tex": tex, "pos": pos, "rail": rail, "hero": Vector2(pos.x + sz.x * 0.82, feet)}


## 갑판 난간이 시작하는 도트 줄 (배 앞쪽 2/3 지점에서 처음 칠해진 줄)
func _rail_row(tex: Texture2D) -> int:
	var key := tex.get_instance_id()
	if not _rails.has(key):
		var img := tex.get_image()
		if img.is_compressed():
			img.decompress()
		var x := int(img.get_width() * 0.65)
		var y := 0
		while y < img.get_height() - 1 and img.get_pixel(x, y).a < 0.5:
			y += 1
		_rails[key] = y
	return _rails[key]


func _draw_boat_front(deck: Dictionary) -> void:
	var tex: Texture2D = deck["tex"]
	var pos: Vector2 = deck["pos"]
	var rail: int = deck["rail"]
	var h := tex.get_height() - rail
	draw_texture_rect_region(tex, Rect2(pos + Vector2(0, rail * 2.0), Vector2(tex.get_width() * 2.0, h * 2.0)),
		Rect2(0, rail, tex.get_width(), h), _layer_tint())
	# 물에 잠긴 뱃바닥: 같은 강물 그림을 덮어 이음매가 없게
	var water := Assets.tex(RIVER_DIR + "ground.png")
	if water:
		var off := fmod(_scroll(), size.x)
		var y := BOAT_BOTTOM - 14.0
		for x in [-off, size.x - off]:
			draw_texture_rect_region(water, Rect2(x, y, size.x, 40), Rect2(0, y, size.x, 40), _layer_tint())


## 주인공 뒤를 따르는 탈것(짐을 싣고 끌려감) + 동행이 있으면 직업별 일행(상단·유랑단·수행원).
## 동료 개개인은 그리지 않는다.
func _draw_party_line(base: Vector2, moving: bool) -> void:
	var gs := GameState
	var x := base.x - 72.0
	var mount_id := String(gs.equipped.get("mount", ""))
	if gs.mounted() and String(DataDB.get_row(mount_id).get("terrain", "")) != "water":
		var tex := Assets.sprite_sheet(mount_id, "walk")
		if tex:
			var half := tex.get_width()  # 화면 폭의 절반 = 도트 폭
			var air := String(DataDB.get_row(mount_id).get("terrain", "")) == "air"
			var hop := absf(sin(t * 8.0)) * 5.0 if moving else sin(t * 2.0) * 1.0
			x -= half
			_draw_follower(mount_id, "walk", x, -hop - (26.0 + sin(t * 3.0) * 8.0 if air else 0.0), half * 0.75)
			x -= half + 40.0
	else:
		x -= 20.0
	for i in mini(gs.party.size(), 3):
		var hop := absf(sin(t * 9.0 + i * 1.7)) * 6.0 if moving else sin(t * 2.4 + i) * 1.0
		_draw_follower("crew_" + gs.class_id, str(i + 1), x - 40.0, -hop, 40.0)
		x -= 126.0


## 도트 한 장을 2배로, 발끝을 (x, 땅 + dy) 에
func _draw_follower(id: String, anim: String, x: float, dy: float, shadow: float) -> void:
	var tex := Assets.sprite_sheet(id, anim)
	if tex == null:
		return
	if shadow > 0.0:
		draw_colored_polygon(_ellipse(Vector2(x, GROUND_Y + 2), shadow, 9.0), Color(0, 0, 0, 0.24))
	var sz := tex.get_size() * 2.0
	draw_texture_rect(tex, Rect2(Vector2(x - sz.x / 2.0, GROUND_Y - sz.y + dy), sz), false, _layer_tint())


func _ellipse(center: Vector2, rx: float, ry: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for k in 16:
		var a := TAU * float(k) / 16.0
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	return pts


func _draw_strip() -> void:
	var gs := GameState
	var walking: bool = traveler != null and traveler.moving
	var short := func(id: String) -> String: return String(DataDB.get_row(id).get("name", id))
	var head: String = short.call(gs.current_node)
	var line1 := DataDB.display_name(gs.current_region)
	if walking and (traveler.free_mode or traveler.leg_i < traveler.legs.size()):
		var to: String = traveler.free_dest if traveler.free_mode else String(traveler.legs[-1]["to"])
		head = "%s 가는 길" % short.call(to) if to != "" else "들판을 걷는 길"
		var land: Dictionary = {"road": "평지", "mountain": "산길", "water": "강 건너기", "trail": "오솔길"} if traveler.free_mode else {"road": "관로", "mountain": "산길", "water": "수로", "trail": "오솔길"}
		line1 = "남은 %.0f리 · %s" % [traveler.remaining_li(), land.get(traveler.terrain_now, "")]
	elif gs.in_field() and traveler:
		head = "%s 부근" % short.call(traveler.nearest_node(gs.field_pos))
		line1 += " 들판"
	elif not gs.inside_node:
		head += " 외곽"
	var line2 := "%s · %s%s" % [gs.clock_text(), GameState.WEATHER_KO.get(gs.weather, gs.weather), " · 밤" if gs.is_night() else ""]
	# 이름 천: 큰 붓글씨 + 두 줄
	var fs := UiKit.fit(_brush, head, 88, 520.0)
	var tw := _brush.get_string_size(head, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var sw := maxf(font.get_string_size(line1, HORIZONTAL_ALIGNMENT_LEFT, -1, 25).x, font.get_string_size(line2, HORIZONTAL_ALIGNMENT_LEFT, -1, 25).x)
	_hud_layer.draw_style_box(_cloth, Rect2(-24, 16, 64 + tw + 26 + sw + 116, 136))
	var base := 84.0 + (_brush.get_ascent(fs) - _brush.get_descent(fs)) / 2.0
	_hud_layer.draw_string(_brush, Vector2(40, base + 3), head, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UiKit.SHADE)
	_hud_layer.draw_string(_brush, Vector2(40, base), head, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, UiKit.CREAM)
	_hud_layer.draw_string(font, Vector2(40 + tw + 26, 76), line1, HORIZONTAL_ALIGNMENT_LEFT, -1, 25, Color("e9f1ee"))
	_hud_layer.draw_string(font, Vector2(40 + tw + 26, 112), line2, HORIZONTAL_ALIGNMENT_LEFT, -1, 25, Color("e9f1ee"))
	if walking:
		_draw_route()


## 남은 길: 떠난 곳 — 마름모 다섯 — 가는 곳, 그 아래 걸음 빠르기
func _draw_route() -> void:
	var free: bool = traveler.free_mode
	var from := "" if free or traveler.legs.is_empty() else String(DataDB.get_row(String(traveler.legs[0]["from"])).get("name", ""))
	var to_id: String = traveler.free_dest if free else (String(traveler.legs[-1]["to"]) if not traveler.legs.is_empty() else "")
	var to := String(DataDB.get_row(to_id).get("name", "들판")) if to_id != "" else "들판"
	var left := traveler.remaining_li()
	var key := "%s|%s|%d" % [from, to_id, traveler.free_pts.size() if free else traveler.legs.size()]
	if key != _goal or left > _goal_li:
		_goal = key
		_goal_li = maxf(left, 0.1)
	var done := clampf(1.0 - left / _goal_li, 0.0, 1.0)
	var bf := Assets.font_bold if Assets.font_bold else font
	var speed := SurvivalSystem.speed_note(traveler.terrain_now, traveler.speed_now)
	var slow := not SurvivalSystem.speed_factors(traveler.terrain_now).is_empty()
	_hud_layer.draw_style_box(_plate, Rect2(1324, 28, 560, 100))
	_hud_layer.draw_string(bf, Vector2(1352, 68), from if from != "" else "떠난 곳", HORIZONTAL_ALIGNMENT_LEFT, 240, 26, UiKit.CREAM)
	_hud_layer.draw_string(bf, Vector2(1612, 68), to, HORIZONTAL_ALIGNMENT_RIGHT, 244, 26, UiKit.CREAM)
	_hud_layer.draw_rect(Rect2(1354, 97, 500, 6), Color("0a1a24"))
	_hud_layer.draw_rect(Rect2(1354, 97, 500 * done, 6), Color("ffd98a"))
	for i in 5:
		var c := Vector2(1354 + 125 * i, 100)
		var pts := PackedVector2Array([c + Vector2(0, -11), c + Vector2(11, 0), c + Vector2(0, 11), c + Vector2(-11, 0)])
		_hud_layer.draw_colored_polygon(pts, Color("ffd98a") if done >= i / 4.0 - 0.001 else Color("10303c"))
		pts.append(pts[0])
		_hud_layer.draw_polyline(pts, Color("ffe9b4"), 2.0, true)
	var w := font.get_string_size(speed, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	_hud_layer.draw_style_box(_plate, Rect2(1884 - w - 32, 136, w + 32, 40))
	_hud_layer.draw_string(font, Vector2(1868 - w, 163), speed, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color("ffcea1") if slow else Color("d4f4da"))


## 맑은 낮: 오른쪽 위에서 내리는 햇살 네 줄기와 떠다니는 금빛 티끌. 흐리거나 밤이면 없다
func _draw_sunlight() -> void:
	if GameState.weather != "clear" or _night_factor() > 0.35:
		return
	var k := 1.0 - _night_factor() / 0.35
	var warm := Color(1.0, 0.86, 0.55).lerp(Color(1.0, 0.62, 0.32), _dawn_dusk_factor())
	_sun_layer.draw_texture_rect(_sun_glow, Rect2(1050, -720, 1400, 1300), false, Color(warm, 0.62 * k))
	var i := 0
	for s in [[1610, 90, 0.15], [1730, 46, 0.11], [1830, 120, 0.13], [2010, 70, 0.10]]:  # [위 x, 폭, 세기]
		var a: float = float(s[2]) * k * (0.82 + 0.18 * sin(t * 0.7 + i * 1.9))
		var x := float(s[0])
		var w := float(s[1])
		_sun_layer.draw_polygon(PackedVector2Array([Vector2(x, 0), Vector2(x + w, 0), Vector2(x + w * 1.9 - 420, 760), Vector2(x - 420, 760)]),
			PackedColorArray([Color(warm, a), Color(warm, a), Color(warm, 0), Color(warm, 0)]))
		i += 1
	for n in 30:
		var seed := float(n * 7919 % 997) / 997.0
		var seed2 := float(n * 104729 % 991) / 991.0
		var p := Vector2(fposmod(seed * 1920.0 - t * (10.0 + 14.0 * seed2) - _scroll() * 0.4, 1920.0), 190.0 + seed2 * 620.0 + sin(t * 0.8 + n) * 14.0)
		_sun_layer.draw_circle(p, 2.0 + 2.6 * seed, Color(1.0, 0.86, 0.5, k * (0.35 + 0.3 * sin(t * 1.6 + n * 2.1))))
