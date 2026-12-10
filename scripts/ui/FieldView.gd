class_name FieldView
extends Control
## 상단 월드 뷰어(1920×720, SubViewport 내부):
## 5층 동적 패럴럭스(동적 하늘·해/달·별·구름 → far_skyfree → mid → 지형 바닥길·발자국·캐릭터/동료 → near)
## + 2중 입체 GPUParticles2D 날씨(원경 뒤 / 근경 앞) + 24절기/낮밤 분위기 셰이더.

var traveler: TravelController
var font: Font
var weather_rect: ColorRect
var t := 0.0

const LAYERS := [
	{"name": "far", "par": 0.14, "y": 330.0, "amp": 120.0, "freq": 0.004, "col": Color(0.42, 0.5, 0.55)},
	{"name": "mid", "par": 0.42, "y": 430.0, "amp": 90.0, "freq": 0.007, "col": Color(0.3, 0.38, 0.36)},
	{"name": "near", "par": 1.25, "y": 560.0, "amp": 50.0, "freq": 0.012, "col": Color(0.2, 0.26, 0.22)},
]
const WEATHER_IDX := {"clear": 0, "rain": 1, "storm": 2, "snow": 3, "fog": 4}
const GROUND_Y := 604.0

var covers: Array = []  ## [P4] 이 화면을 덮는 창(거점 화면·지도). 하나라도 보이면 다시 그리지 않음

var _bg_layer: Control
var _weather_far: GPUParticles2D
var _weather_near: GPUParticles2D
var _hud_layer: Control
var _dust: Array = []  ## 발자국 흙먼지/눈가루 입자 [{x, y, vx, vy, life, max_life, size, col}]
var _dust_acc := 0.0
var _lightning_flash := 0.0
var _lightning_cd := 4.0

var _refresh_queued := false
var _dirty := true
var _last_shader_key := ""
var _last_weather_key := ""
var _par_region := ""
var _par_tex: Dictionary = {}
var _palette_shader: Shader
var _comp_mats: Dictionary = {}  ## cid -> ShaderMaterial


func _ready() -> void:
	font = (Assets.font_ui if Assets.font_ui else ThemeDB.fallback_font)
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists("res://shaders/palette_tint.gdshader"):
		_palette_shader = load("res://shaders/palette_tint.gdshader") as Shader

	# 1) 배경 레이어 (하늘·해/달·구름·far_skyfree·mid·바닥 길) — 부모(캐릭터) 뒤에 그림
	_bg_layer = Control.new()
	_bg_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg_layer.show_behind_parent = true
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

	# 5) 상단 정보 띠 (조명 셰이더 위, 항상 선명)
	_hud_layer = Control.new()
	_hud_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_layer.draw.connect(_draw_strip)
	add_child(_hud_layer)

	GameState.stats_changed.connect(_queue_refresh)
	_refresh()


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


func _particle_tex(kind: String) -> Texture2D:
	var img := Image.create(12, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	if kind == "rain":
		for y in range(1, 15):
			var x := clampi(6 - int((y - 7) * 0.25), 0, 11)
			img.set_pixel(x, y, Color(0.82, 0.90, 1.0, 0.72))
			if x + 1 < 12:
				img.set_pixel(x + 1, y, Color(0.82, 0.90, 1.0, 0.42))
	elif kind == "petal":
		for y in range(4, 11):
			for x in range(3, 9):
				var dx := absf(float(x) - 5.5) / 3.0
				var dy := absf(float(y) - 7.0) / 3.5
				if dx * dx + dy * dy <= 1.0:
					img.set_pixel(x, y, Color(1.0, 0.96, 0.98, 0.88))
	else:  # snow
		for y in range(2, 10):
			for x in range(2, 10):
				var d := Vector2(x - 5.5, y - 5.5).length()
				if d <= 3.5:
					img.set_pixel(x, y, Color(1.0, 1.0, 1.0, clampf(1.0 - d / 3.8, 0.15, 0.92)))
	return ImageTexture.create_from_image(img)


func _update_weather_particles() -> void:
	var gs := GameState
	var wkey := "%s|%d" % [gs.weather, gs.season()]
	if wkey == _last_weather_key:
		return
	_last_weather_key = wkey
	if DisplayServer.get_name() == "headless":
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
		match mode:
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
	_hud_layer.queue_redraw()


func _process(delta: float) -> void:
	for c in covers:
		if is_instance_valid(c) and c.visible:
			return
	var moving := traveler != null and traveler.moving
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
	var moving := traveler != null and traveler.moving
	if moving:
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
	return traveler.walked_total * 0.5 if traveler else 0.0


func _ensure_parallax_cache() -> void:
	var gs := GameState
	if _par_region != gs.current_region:
		_par_region = gs.current_region
		_par_tex.clear()
		Assets.preload_region(gs.current_region)
		for L in LAYERS:
			var lname := String(L["name"])
			_par_tex[lname] = Assets.parallax(gs.current_region, lname)


func _draw_sky_and_celestial(canvas: Control) -> void:
	var gs := GameState
	var night := _night_factor()
	var dd := _dawn_dusk_factor()
	var s := gs.season()
	var day_top: Color = [Color(0.38, 0.64, 0.88), Color(0.28, 0.58, 0.86), Color(0.46, 0.58, 0.78), Color(0.48, 0.60, 0.76)][s]
	var day_bot: Color = [Color(0.84, 0.91, 0.96), Color(0.76, 0.90, 0.96), Color(0.92, 0.82, 0.72), Color(0.84, 0.88, 0.94)][s]
	if gs.weather in ["rain", "storm", "fog"]:
		day_top = day_top.lerp(Color(0.36, 0.41, 0.48), 0.55 if gs.weather == "storm" else 0.38)
		day_bot = day_bot.lerp(Color(0.62, 0.66, 0.72), 0.55)
	var top_col: Color = day_top.lerp(Color(0.42, 0.28, 0.46), dd * 0.65).lerp(Color(0.06, 0.09, 0.22), night)
	var bot_col: Color = day_bot.lerp(Color(0.96, 0.58, 0.36), dd * 0.72).lerp(Color(0.14, 0.19, 0.34), night)
	if _lightning_flash > 0.0:
		top_col = top_col.lerp(Color(0.9, 0.95, 1.0), _lightning_flash * 0.6)
		bot_col = bot_col.lerp(Color(0.85, 0.92, 1.0), _lightning_flash * 0.45)

	# 수직 그라데이션(8단 밴드, 초저비용)
	var sky_h := 560.0
	var bands := 8
	for i in bands:
		var k := float(i) / float(bands - 1)
		var y0 := sky_h * float(i) / float(bands)
		var bh := sky_h / float(bands) + 1.0
		canvas.draw_rect(Rect2(0, y0, size.x, bh), top_col.lerp(bot_col, k))

	# 밤하늘 별빛
	if night > 0.25 and not (gs.weather in ["rain", "storm"]):
		var sa := (night - 0.25) / 0.75 * 0.75
		for i in 22:
			var sx := fmod(float(i * 197 + 73), size.x)
			var sy := 50.0 + fmod(float(i * 89 + 31), 240.0)
			var tw := 0.6 + 0.4 * sin(t * 2.2 + float(i))
			canvas.draw_circle(Vector2(sx, sy), 1.6 if i % 3 == 0 else 1.1, Color(0.96, 0.97, 1.0, sa * tw))

	# 해/달
	var hr := float(gs.minutes % 1440) / 60.0
	if night < 0.85:
		var prog := clampf((hr - 5.0) / 14.0, 0.0, 1.0)
		var sun_p := Vector2(240.0 + prog * 1440.0, 260.0 - sin(prog * PI) * 175.0)
		var sun_c := Color(1.0, 0.95, 0.78).lerp(Color(1.0, 0.48, 0.25), dd)
		sun_c.a = (1.0 - night) * (0.45 if gs.weather in ["rain", "storm"] else 0.92)
		canvas.draw_circle(sun_p, 46.0, Color(sun_c.r, sun_c.g, sun_c.b, sun_c.a * 0.22))
		canvas.draw_circle(sun_p, 26.0, sun_c)
	else:
		var moon_p := Vector2(1480.0, 125.0)
		canvas.draw_circle(moon_p, 38.0, Color(0.85, 0.90, 1.0, night * 0.16))
		canvas.draw_circle(moon_p, 22.0, Color(0.96, 0.95, 0.85, night * 0.88))

	# 천천히 흐르는 구름 (×0.04 패럴럭스 + 미세 시간 드리프트)
	var c_off := fmod(_scroll() * 0.04 + t * 4.0, size.x + 400.0)
	var c_col := Color(1.0, 1.0, 1.0, 0.34).lerp(Color(0.45, 0.48, 0.56, 0.48), 0.75 if gs.weather in ["rain", "storm"] else 0.0)
	c_col = c_col.lerp(Color(0.22, 0.26, 0.40, 0.25), night * 0.7)
	for ci in 5:
		var cx := fmod(float(ci * 430) - c_off + size.x + 400.0, size.x + 400.0) - 200.0
		var cy := 82.0 + float((ci % 3) * 44)
		canvas.draw_circle(Vector2(cx, cy), 42.0, c_col)
		canvas.draw_circle(Vector2(cx + 38.0, cy + 6.0), 34.0, c_col)
		canvas.draw_circle(Vector2(cx - 34.0, cy + 8.0), 30.0, c_col)


func _draw_terrain_road(canvas: Control) -> void:
	var gs := GameState
	var terr := traveler.terrain_now if traveler and traveler.terrain_now != "" else "road"
	var is_winter := gs.season() == 3 or gs.weather == "snow"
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

	canvas.draw_rect(Rect2(0, road_top, size.x, size.y - road_top), ground_col)
	canvas.draw_rect(Rect2(0, road_top, size.x, 4.0), ground_col.darkened(0.25))
	var off := fmod(_scroll() * 1.0, 120.0)
	for i in range(-1, 18):
		var sx := float(i * 120) - off
		canvas.draw_rect(Rect2(sx + 10.0, road_top + 28.0, 38.0, 6.0), stripe_col)
		canvas.draw_rect(Rect2(sx + 66.0, road_top + 64.0, 26.0, 5.0), stripe_col)
	for d in _dust:
		var a := clampf(float(d["life"]) / float(d["max_life"]), 0.0, 1.0)
		var dc: Color = d["col"]
		canvas.draw_circle(Vector2(float(d["x"]), float(d["y"])), float(d["size"]) * (1.3 - a * 0.4), Color(dc.r, dc.g, dc.b, dc.a * a))


func _draw_bg_layer() -> void:
	_ensure_parallax_cache()
	_draw_sky_and_celestial(_bg_layer)
	var has_far: bool = _par_tex.get("far") != null
	for L in LAYERS:
		var lname := String(L["name"])
		if lname == "near":
			continue  # near 는 캐릭터 앞 전경 층(FieldView._draw)에서 그림
		var tex: Texture2D = _par_tex.get(lname)
		var off := fmod(_scroll() * float(L["par"]), size.x)
		if tex:
			_bg_layer.draw_texture_rect(tex, Rect2(-off, 0, size.x, size.y), false)
			_bg_layer.draw_texture_rect(tex, Rect2(size.x - off, 0, size.x, size.y), false)
		elif not has_far:
			_procedural_ridge(_bg_layer, L, _scroll() * float(L["par"]))
	_draw_terrain_road(_bg_layer)


func _draw() -> void:
	_ensure_parallax_cache()
	_draw_walker()
	# Layer 5 (near 전경): 캐릭터 발 아래·가장자리 전경 겹침
	var near_tex: Texture2D = _par_tex.get("near")
	if near_tex:
		var off := fmod(_scroll() * 1.25, size.x)
		draw_texture_rect(near_tex, Rect2(-off, 0, size.x, size.y), false)
		draw_texture_rect(near_tex, Rect2(size.x - off, 0, size.x, size.y), false)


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
	var moving := traveler != null and traveler.moving
	var base := Vector2(size.x * 0.42, GROUND_Y)
	var bob := sin(t * 10.0) * 3.0 if moving else sin(t * 2.4) * 1.2
	# 접지 그림자
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_colored_polygon(_ellipse(base + Vector2(0, 2), 26.0, 7.0), Color(0, 0, 0, 0.28))

	var sheet := Assets.sprite_sheet("hero_" + gs.class_id, "walk" if moving else "idle")
	if sheet:  # 128×128 프레임 가로 배열
		var frames := maxi(1, int(sheet.get_width() / 128))
		var fi := int(t * 10.0) % frames if moving else 0
		draw_texture_rect_region(sheet, Rect2(base + Vector2(-64, -124 + bob), Vector2(128, 128)), Rect2(fi * 128, 0, 128, 128))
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
	if gs.mounted() and not sheet:
		draw_rect(Rect2(base + Vector2(-60, -10), Vector2(120, 34)), Color(0.45, 0.3, 0.2))
	# 동료 행렬 (Stage 2 에서 8원형 시트 + 팔레트 변조가 있으면 자동 사용)
	for i in gs.party.size():
		var cid := String(gs.party[i])
		var q := base + Vector2(-92 - i * 74, sin(t * 10.0 + i) * 2.5 if moving else sin(t * 2.4 + i) * 1.0)
		draw_colored_polygon(_ellipse(q + Vector2(0, 2), 20.0, 5.5), Color(0, 0, 0, 0.24))
		var ps := Assets.companion_sheet(cid, "walk" if moving else "idle") if Assets.has_method("companion_sheet") else Assets.sprite_sheet(cid, "walk")
		if ps:
			var fr := maxi(1, int(ps.get_width() / 128))
			var fi2 := int(t * 9.5 + i) % fr if moving else 0
			var tint: Color = Assets.companion_palette_tint(cid) if Assets.has_method("companion_palette_tint") else Color.WHITE
			draw_texture_rect_region(ps, Rect2(q + Vector2(-52, -102), Vector2(104, 104)), Rect2(fi2 * 128, 0, 128, 128), tint)
		else:
			draw_circle(q + Vector2(0, -40), 16, Color(0.55, 0.45, 0.35))
			draw_string(font, q + Vector2(-20, -64), DataDB.display_name(cid).left(3), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)


func _ellipse(center: Vector2, rx: float, ry: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for k in 16:
		var a := TAU * float(k) / 16.0
		pts.append(center + Vector2(cos(a) * rx, sin(a) * ry))
	return pts


func _draw_strip() -> void:
	var gs := GameState
	_hud_layer.draw_rect(Rect2(0, 0, size.x, 44), Color(0.05, 0.04, 0.03, 0.65))
	var where := DataDB.display_name(gs.current_node)
	if traveler and traveler.moving and traveler.free_mode:
		where = "%s 쪽으로 (남은 %.0f리 · %.0fpx/s · %s)" % [DataDB.display_name(traveler.free_dest) if traveler.free_dest != "" else "들판", traveler.remaining_li(), traveler.speed_now, {"road": "평지", "mountain": "산길", "water": "강 건너기"}.get(traveler.terrain_now, "")]
	elif gs.in_field() and traveler:
		where = "들판 (%s 부근)" % DataDB.display_name(traveler.nearest_node(gs.field_pos))
	elif traveler and traveler.moving and traveler.leg_i < traveler.legs.size():
		where = "%s → %s (남은 %.0f리 · %.0fpx/s · %s)" % [DataDB.display_name(String(traveler.legs[traveler.leg_i]["from"])),
			DataDB.display_name(String(traveler.legs[-1]["to"])), traveler.remaining_li(), traveler.speed_now, {"road": "관로", "mountain": "산길", "water": "수로", "trail": "오솔길"}.get(traveler.terrain_now, "")]
	elif not gs.inside_node:
		where += " (외곽)"
	_hud_layer.draw_string(font, Vector2(16, 30), "%s · %s │ %s │ %s · %s%s" % [DataDB.display_name(gs.current_region), where, gs.clock_text(),
		gs.solar_term(), GameState.WEATHER_KO.get(gs.weather, gs.weather), " · 밤" if gs.is_night() else ""], HORIZONTAL_ALIGNMENT_LEFT, size.x - 32, 20, Color(1, 0.93, 0.78))
