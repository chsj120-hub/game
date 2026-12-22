class_name BattleCutin
extends RefCounted
## 보스·필살기 컷인 연출 (BattleView 에서 분리).


static func _maybe_boss_cutin(host) -> void:
	if host.engine == null:
		return
	for c in host.engine.living(host.engine.enemies):
		if c.is_boss():
			var tex = Assets.boss_cutin(c.id)
			if tex == null:
				continue
			host.last_boss_cutin = c.id
			if DisplayServer.get_name() == "headless" or not host.is_inside_tree():
				return
			host._cutin_skip = false
			if IntroView.cutscene(["boss/" + c.id], "boss_" + c.id):  # 처음 만나는 강적은 8초 영상 먼저
				await IntroView.current.finished
				if not host.is_inside_tree() or not host.visible:
					return
			var overlay = Control.new()
			overlay.position = Vector2.ZERO
			overlay.size = host.SCENE
			overlay.mouse_filter = Control.MOUSE_FILTER_STOP
			overlay.gui_input.connect(func(ev):
				if ev is InputEventMouseButton and ev.pressed:
					host._cutin_skip = true)
			var dim = ColorRect.new()
			dim.size = overlay.size
			dim.color = Color(0.05, 0.03, 0.02, 0.72)
			dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
			overlay.add_child(dim)
			var frame = PanelContainer.new()
			frame.position = Vector2(260, 48)
			frame.size = Vector2(1400, 624)
			frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var fs = StyleBoxFlat.new()
			fs.bg_color = Color(0.1, 0.07, 0.05, 0.95)
			fs.border_color = Color(0.92, 0.72, 0.3)
			fs.set_border_width_all(4)
			frame.add_theme_stylebox_override("panel", fs)
			var pic = TextureRect.new()
			pic.texture = tex
			pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
			pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
			frame.add_child(pic)
			overlay.add_child(frame)
			var plate = PanelContainer.new()
			plate.position = Vector2(560, 592)
			plate.size = Vector2(800, 64)
			plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var ps = StyleBoxFlat.new()
			ps.bg_color = Color(0.1, 0.06, 0.04, 0.92)
			ps.border_color = Color(0.92, 0.72, 0.3)
			ps.set_border_width_all(2)
			plate.add_theme_stylebox_override("panel", ps)
			var lbl = Label.new()
			lbl.text = "【강적 출현】 " + c.name
			lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			Assets.title(lbl, 34)
			lbl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.45))
			plate.add_child(lbl)
			overlay.add_child(plate)
			host.add_child(overlay)
			var t = 0.0
			while t < 1.4 and not host._cutin_skip and host.is_inside_tree() and host.visible:
				await host.get_tree().process_frame
				t += host.get_process_delta_time()
				if Input.is_key_pressed(KEY_SPACE) or Input.is_key_pressed(KEY_ENTER):
					host._cutin_skip = true
			if is_instance_valid(overlay):
				overlay.queue_free()
			return


## 동료는 평소 화면에 없고, 기술을 쓸 때만 크게 나타났다 사라진다
static func _play_skill_cutin(host, cid: String, skill_name: String = "") -> void:
	if cid == "":
		return
	var tex = Assets.portrait(cid) if cid in host.CUTIN_PLAIN else Assets.battle_portrait(cid)
	if tex == null:
		return
	host.last_skill_cutin = cid
	if DisplayServer.get_name() == "headless" or not host.is_inside_tree():
		return
	if host._comp_cutin and is_instance_valid(host._comp_cutin):
		host._comp_cutin.queue_free()
	var box = Control.new()
	box.size = host.SCENE
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var band = ColorRect.new()
	band.position = Vector2(0, 430)
	band.size = Vector2(host.SCENE.x, 150)
	band.color = Color(0.08, 0.05, 0.03, 0.78)
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(band)
	for y in [430.0, 576.0]:
		var edge = ColorRect.new()
		edge.position = Vector2(0, y)
		edge.size = Vector2(host.SCENE.x, 4)
		edge.color = Color(0.95, 0.78, 0.35)
		edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(edge)
	if host.CUTIN_CROP.has(cid):
		var part = AtlasTexture.new()
		part.atlas = tex
		var r: Rect2 = host.CUTIN_CROP[cid]
		part.region = Rect2(r.position * tex.get_size(), r.size * tex.get_size())
		tex = part
	var pic = TextureRect.new()
	pic.texture = tex
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.position = Vector2(-620, 60)
	pic.size = Vector2(560, 660)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(pic)
	var words = [[DataDB.display_name(cid), 40, Color(1.0, 0.86, 0.5), 446.0], [skill_name, 54, Color.WHITE, 498.0]]
	for w in words:
		var l = Label.new()
		l.text = w[0]
		l.position = Vector2(640, w[3])
		l.add_theme_font_size_override("font_size", w[1])
		l.add_theme_color_override("font_color", w[2])
		l.add_theme_color_override("font_outline_color", Color(0.15, 0.08, 0.03))
		l.add_theme_constant_override("outline_size", 8)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(l)
	host.add_child(box)
	host._comp_cutin = box
	var tw = box.create_tween()
	tw.tween_property(pic, "position:x", 40.0, 0.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_interval(0.8)
	tw.tween_property(box, "modulate:a", 0.0, 0.2)
	tw.tween_callback(box.queue_free)
