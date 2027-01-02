class_name SettingsMenu
extends RefCounted
## 설정 화면 (Main 에서 분리).


## 설정: 음량은 막대, 켜고 끄는 것은 스위치, 나머지는 나란한 선택 버튼
static func _open_settings(host, from_title := false) -> void:
	host.open_menu("설정", [{"text": "누르면 바로 적용됩니다."}])
	for o in Settings.OPTIONS:
		host._setting_row(o, from_title)
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_theme_constant_override("separation", 16)
	foot.custom_minimum_size = Vector2(940, 56)
	var rb := Button.new()
	rb.text = "기본값으로 되돌리기"
	rb.custom_minimum_size = Vector2(240, 48)
	rb.pressed.connect(host._settings_reset.bind(from_title))
	foot.add_child(rb)
	var crb := Button.new()
	crb.text = "출처 · 크레딧"
	crb.custom_minimum_size = Vector2(200, 48)
	crb.pressed.connect(func(): _open_credits(host, from_title))
	foot.add_child(crb)
	if not from_title:
		var tb := Button.new()
		tb.text = "시작 화면으로"
		tb.custom_minimum_size = Vector2(200, 48)
		tb.tooltip_text = "저장하지 않은 진행은 사라집니다"
		if host.in_battle or host._mg_active():
			tb.disabled = true
			tb.tooltip_text = "싸움이나 놀이가 끝난 뒤에 나갈 수 있습니다"
		tb.pressed.connect(func():
			if tb.text == "시작 화면으로":
				tb.text = "정말 나갈까요? (저장 안 한 진행은 사라짐)"
				tb.custom_minimum_size = Vector2(420, 48)
			else:
				host.traveler.stop("user")
				host._title_screen())
		foot.add_child(tb)
	var cb := Button.new()
	cb.text = "← 시작 화면" if from_title else "닫기"
	cb.custom_minimum_size = Vector2(200, 48)
	cb.pressed.connect(host._title_screen if from_title else host._close_menu)
	foot.add_child(cb)
	host.menu_list.add_child(foot)


static func _open_credits(host, from_title: bool) -> void:
	var rows := [
		{"text": "▶ 크레딧 영상으로 보기", "hint": "그림과 음악이 함께 나옵니다. ESC 로 닫습니다", "keep": true, "cb": func(): CreditsRoll.roll(host, "replay", {})},
		{"text": "대동여지도 어드벤처 — 외부 리소스 출처 · 라이선스"},
		{"text": "전투 도트 이펙트: pixelfx (patch-gg, MIT License) · github.com/patch-gg/pixelfx", "hint": "14종 도트 전투 이펙트"},
		{"text": "엔진: Godot Engine 4.7.2 (MIT License)", "hint": "게임 엔진"},
		{"text": "국가유산 이름·종목·소재지: 국가유산청 공공데이터 (이용허락범위 제한 없음)", "hint": "도감의 '실제로 보러 가기'와 유산 문제"},
		{"text": "녹음 해설: 국가유산청 음성 해설 (누를 때 인터넷으로 들음)", "hint": "도감의 [녹음 해설 듣기]"},
		{"text": "옛 사진: 국립중앙박물관 소장 유리건판 (전국 박물관 e뮤지엄)", "hint": "도감의 [옛 사진 보기] · 테두리를 자르고 크기를 줄였습니다"},
		{"text": "박물관 소장품 정보: 전국 박물관 e뮤지엄 · 국립중앙박물관 · 국립해양유산연구소 · 제주 민속자연사박물관", "hint": "도감과 물건 설명의 '박물관에서 보기'"},
		{"text": "도감 참고 사진: 국가유산청 · 국립중앙박물관 · 위키미디어 커먼즈 (공공누리 제1유형 / 퍼블릭 도메인 / CC0)", "hint": "도감 유물 그림"},
	]
	for hid in CodexEntries.PICTURE_CREDITS.keys():
		rows.append({"text": "  · %s: %s" % [DataDB.display_name(String(hid)), String(CodexEntries.PICTURE_CREDITS[hid])]})
	rows.append({"text": "국악 참고 음원(공유마당 CC BY · 기증): 결혼행진곡·꽃노래·사랑의인사·캐논·경기아리랑(한국저작권위원회), Beautiful Korea(윤영현), 우리네 소리를 듣다(임다솔), 러브 테마(김정식)", "hint": "docs/음원_출처.md 참고"})
	rows.append({"text": "← 설정으로 돌아가기", "cb": func(): _open_settings(host, from_title)})
	host.open_menu("출처 · 크레딧", rows)


static func _pct(v: float) -> String:
	return "꺼짐" if v <= 0.001 else "%d%%" % int(round(v * 100))


static func _setting_row(host, o: Array, from_title: bool) -> void:
	var key := String(o[0])
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.custom_minimum_size = Vector2(940, 46)
	var name_l := Label.new()
	name_l.text = String(o[1])
	name_l.tooltip_text = String(o[3])
	name_l.mouse_filter = Control.MOUSE_FILTER_STOP
	name_l.custom_minimum_size = Vector2(290, 0)
	name_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	name_l.add_theme_font_size_override("font_size", 23)
	name_l.add_theme_color_override("font_color", Color(0.3, 0.15, 0.03))
	row.add_child(name_l)
	var cur = Settings.get_value(key)
	if key.ends_with("volume"):
		var sl := HSlider.new()
		sl.min_value = 0.0
		sl.max_value = 1.0
		sl.step = 0.05
		sl.scrollable = false  # 목록을 휠로 내리다가 막대 위를 지나면 음량이 0까지 줄어 버린다
		sl.value = float(cur)
		sl.custom_minimum_size = Vector2(440, 40)
		sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var track := StyleBoxFlat.new()
		track.bg_color = Color(0.78, 0.66, 0.46)
		track.set_corner_radius_all(6)
		track.content_margin_top = 6
		track.content_margin_bottom = 6
		sl.add_theme_stylebox_override("slider", track)
		var fill := track.duplicate() as StyleBoxFlat
		fill.bg_color = Color("17566a")
		sl.add_theme_stylebox_override("grabber_area", fill)
		sl.add_theme_stylebox_override("grabber_area_highlight", fill)
		row.add_child(sl)
		var pct := Label.new()
		pct.text = _pct(float(cur))
		pct.custom_minimum_size = Vector2(90, 0)
		pct.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		pct.add_theme_font_size_override("font_size", 23)
		pct.add_theme_color_override("font_color", Color(0.3, 0.15, 0.03))
		row.add_child(pct)
		sl.value_changed.connect(func(v):
			Settings.set_value(key, v)
			pct.text = _pct(v))
	elif cur is bool:
		var on: bool = cur
		var tg := Button.new()
		tg.text = "● 켜짐" if on else "○ 꺼짐"
		tg.custom_minimum_size = Vector2(180, 42)
		host._setting_style(tg, on)
		tg.pressed.connect(func():
			Settings.set_value(key, not on)
			if key == "read_aloud":
				ReadAloud.stop()
				ReadAloud.say("이제 글을 읽어 드립니다.")
			host._open_settings(from_title))
		row.add_child(tg)
		if key == "read_aloud" and ReadAloud.voice() == "":
			tg.disabled = not on
			var no_voice := Label.new()
			no_voice.text = "이 컴퓨터에 한국어 목소리가 없습니다"
			no_voice.add_theme_font_size_override("font_size", 19)
			no_voice.add_theme_color_override("font_color", Color(0.45, 0.3, 0.16))
			row.add_child(no_voice)
	else:
		var opts: Array = o[2]
		for v in opts:
			var b := Button.new()
			b.text = host._setting_label(key, v)
			b.custom_minimum_size = Vector2(120, 42)
			host._setting_style(b, v == cur)
			b.pressed.connect(func():
				Settings.set_value(key, v)
				host._open_settings(from_title))
			row.add_child(b)
	host.menu_list.add_child(row)


static func _setting_label(host, key: String, v) -> String:
	match key:
		"ui_scale": return {0.9: "작게", 1.0: "보통", 1.1: "크게"}.get(v, str(v))
		"read_size": return {1.0: "보통", 1.2: "크게", 1.4: "아주 크게"}.get(v, str(v))
		"quality": return {"normal": "보통", "low": "가볍게"}.get(v, str(v))
		"max_fps": return "제한 없음" if int(v) == 0 else "%d" % int(v)
		"march_speed": return {0.75: "느리게", 1.0: "보통", 1.25: "빠르게", 1.5: "아주 빠르게"}.get(v, str(v))
		"fast_forward": return "%d배" % int(v)
		"battle_speed": return "바로" if int(v) == 0 else "%d배" % int(v)
		"confirm_substitute": return {"confirm": "물어보기", "auto": "자동", "off": "안 씀"}.get(v, str(v))
	return "%s줄" % str(int(v))


static func _setting_style(host, b: Button, on: bool) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("17566a") if on else Color("fbf0d8")
	sb.border_color = Color("e3bd68") if on else Color("b08a3c")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	var hv := sb.duplicate() as StyleBoxFlat
	hv.bg_color = sb.bg_color.lightened(0.12) if on else Color(1.0, 0.88, 0.62)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", hv)
	b.add_theme_stylebox_override("pressed", sb)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(k, Color(1, 0.97, 0.9) if on else Color(0.3, 0.15, 0.03))
	b.add_theme_font_size_override("font_size", 21)


static func _settings_reset(host, from_title: bool) -> void:
	Settings.reset()
	host._open_settings(from_title)


static func _tutorial_restart(host) -> void:
	TutorialSystem.restart()
	Settings.set_value("tutorial", true)
	host._refresh_tutorial()
