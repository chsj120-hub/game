class_name BattleCutin
extends RefCounted
## 보스·필살기 컷인 연출 (BattleView 에서 분리).


## 연출 자리는 높이 720 기준으로 적혀 있다. 전장이 더 높은 만큼 가운데로 내린다
static func drop(host) -> float:
	return (host.SCENE.y - 720.0) / 2.0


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
			frame.position = Vector2(260, 48 + drop(host))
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
			plate.position = Vector2(560, 592 + drop(host))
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


## 협동 기술: 배경 그림 띠 위에 함께 나선 두세 사람이 양쪽에서 들어온다. 배경이 없으면 어두운 띠만
static func play_joint(host, cids: Array, sid: String, skill_name: String) -> void:
	host.last_skill_cutin = sid
	if DisplayServer.get_name() == "headless" or not host.is_inside_tree():
		return
	if host._comp_cutin and is_instance_valid(host._comp_cutin):
		host._comp_cutin.queue_free()
	var box := Control.new()
	box.position.y = drop(host)
	box.size = Vector2(host.SCENE.x, 720)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.clip_contents = true
	var top := 70.0
	var h := 576.0
	var dim := ColorRect.new()
	dim.position = Vector2(0, top)
	dim.size = Vector2(host.SCENE.x, h)
	dim.color = Color(0.08, 0.05, 0.03, 0.9)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(dim)
	var bg := JointSystem.bg_path(sid)
	if ResourceLoader.exists(bg):
		var scene := TextureRect.new()
		scene.texture = Assets.tex(bg)
		scene.position = dim.position
		scene.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		scene.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		scene.size = dim.size
		scene.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(scene)
	var tw := box.create_tween()
	tw.set_parallel(true)
	var spots := [0.2, 0.8] if cids.size() == 2 else [0.17, 0.83, 0.5]
	for i in cids.size():
		var tex: Texture2D = Assets.battle_portrait(String(cids[i]))
		if tex == null:
			continue
		var pic := TextureRect.new()
		pic.texture = tex
		pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		pic.size = Vector2(560, h - 24.0)
		var to_x: float = host.SCENE.x * float(spots[i]) - 280.0
		pic.position = Vector2(-620.0 if i == 0 else (host.SCENE.x + 60.0 if i == 1 else to_x), top + 12.0 + (h if i == 2 else 0.0))
		pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(pic)
		tw.tween_property(pic, "position", Vector2(to_x, top + 12.0), 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT).set_delay(0.06 * i)
	for y in [top, top + h - 4.0]:
		var edge := ColorRect.new()
		edge.position = Vector2(0, y)
		edge.size = Vector2(host.SCENE.x, 4)
		edge.color = Color(0.95, 0.78, 0.35)
		edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_child(edge)
	var plate := ColorRect.new()
	plate.position = Vector2(0, top + h - 150.0)
	plate.size = Vector2(host.SCENE.x, 128)
	plate.color = Color(0.08, 0.05, 0.03, 0.72)
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(plate)
	for w in [[JointSystem.names(cids), 30, Color(1.0, 0.86, 0.5), 6.0], ["「%s」" % skill_name, 58, Color.WHITE, 42.0]]:
		var l := Label.new()
		l.text = w[0]
		l.position = Vector2(0, w[3])
		l.size = Vector2(host.SCENE.x, 70)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", w[1])
		l.add_theme_color_override("font_color", w[2])
		l.add_theme_color_override("font_outline_color", Color(0.15, 0.08, 0.03))
		l.add_theme_constant_override("outline_size", 8)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		plate.add_child(l)
	host.add_child(box)
	host._comp_cutin = box
	tw.chain().tween_interval(1.3)
	tw.chain().tween_property(box, "modulate:a", 0.0, 0.25)
	tw.chain().tween_callback(box.queue_free)


## 동료는 평소 화면에 없고, 기술을 쓸 때만 크게 나타났다 사라진다
static func _play_skill_cutin(host, cid: String, skill_name: String = "") -> void:
	if cid == "":
		return
	var tex = Assets.battle_portrait(cid)
	if tex == null:
		return
	host.last_skill_cutin = cid
	if DisplayServer.get_name() == "headless" or not host.is_inside_tree():
		return
	if host._comp_cutin and is_instance_valid(host._comp_cutin):
		host._comp_cutin.queue_free()
	var box = Control.new()
	box.position.y = drop(host)
	box.size = Vector2(host.SCENE.x, 720)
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
