class_name CodexGallery
extends VBoxContainer
## 도감 카드 갤러리. 그림은 작게 줄여(thumbnail) 몇 장씩 나눠 불러온다.

signal card_picked(entry: Dictionary)

const CARD := Vector2(182, 196)
const THUMB := 256
const PER_FRAME := 3
const MAX_THUMBS := 160

static var _thumbs: Dictionary = {}   ## path -> Texture2D
static var _thumb_order: Array[String] = []
static var _sb_norm: StyleBoxFlat
static var _sb_hov: StyleBoxFlat

var _pending: Array = []              ## [TextureRect, path]
var _pend_i: int = 0
var _groups: Array = []               ## {head, flow, cards: [[Button, search_text]]}


static func _ensure_card_styles() -> void:
	if _sb_norm != null:
		return
	_sb_norm = StyleBoxFlat.new()
	_sb_norm.bg_color = Color(0.99, 0.96, 0.89, 0.92)
	_sb_norm.border_color = Color(0.55, 0.4, 0.22, 0.5)
	_sb_norm.set_border_width_all(2)
	_sb_norm.set_corner_radius_all(8)
	_sb_hov = StyleBoxFlat.new()
	_sb_hov.bg_color = Color(1.0, 0.98, 0.9)
	_sb_hov.border_color = Color(0.75, 0.45, 0.1)
	_sb_hov.set_border_width_all(2)
	_sb_hov.set_corner_radius_all(8)


static func thumbnail(path: String) -> Texture2D:
	if _thumbs.has(path):
		return _thumbs[path]
	var tex := ResourceLoader.load(path, "Texture2D", ResourceLoader.CACHE_MODE_IGNORE) as Texture2D
	if tex == null:
		return null
	var out := tex
	if maxi(tex.get_width(), tex.get_height()) > THUMB:
		var img := tex.get_image()
		if img != null:
			if img.is_compressed():
				img.decompress()
			var k := float(THUMB) / maxf(1.0, float(maxi(img.get_width(), img.get_height())))
			img.resize(maxi(1, int(img.get_width() * k)), maxi(1, int(img.get_height() * k)), Image.INTERPOLATE_BILINEAR)
			out = ImageTexture.create_from_image(img)
	_thumbs[path] = out
	_thumb_order.append(path)
	while _thumb_order.size() > MAX_THUMBS:
		_thumbs.erase(_thumb_order.pop_front())
	return out


func build(groups: Array) -> void:
	add_theme_constant_override("separation", 6)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for g in groups:
		var head := Label.new()
		head.text = "%s  %d / %d" % [g["title"], int(g["have"]), g["items"].size()]
		head.add_theme_font_size_override("font_size", 22)
		head.add_theme_color_override("font_color", Color(0.45, 0.2, 0.04))
		add_child(head)
		var flow := HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", 8)
		flow.add_theme_constant_override("v_separation", 8)
		add_child(flow)
		var cards := []
		for e in g["items"]:
			var b := _card(e)
			flow.add_child(b)
			cards.append([b, (String(e["name"]) + " " + String(e["detail"])).to_lower()])
		_groups.append({"head": head, "flow": flow, "cards": cards})
	set_process(not _pending.is_empty())


func filter(q: String) -> void:
	var needle := q.strip_edges().to_lower()
	for g in _groups:
		var n := 0
		for c in g["cards"]:
			var ok: bool = needle == "" or String(c[1]).contains(needle)
			c[0].visible = ok
			n += int(ok)
		g["head"].visible = n > 0
		g["flow"].visible = n > 0


func _process(_delta: float) -> void:
	for i in PER_FRAME:
		if _pend_i >= _pending.size():
			_pending.clear()
			_pend_i = 0
			set_process(false)
			return
		var job: Array = _pending[_pend_i]
		_pend_i += 1
		if not is_instance_valid(job[0]):
			continue
		var t := thumbnail(String(job[1]))
		if t and is_instance_valid(job[0]):
			_set_picture(job[0], t)


static func _set_picture(tr: TextureRect, t: Texture2D) -> void:
	tr.texture = t
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if t.get_width() <= 128 else CanvasItem.TEXTURE_FILTER_LINEAR


func _card(e: Dictionary) -> Button:
	_ensure_card_styles()
	var b := Button.new()
	b.custom_minimum_size = CARD
	b.add_theme_stylebox_override("normal", _sb_norm)
	b.add_theme_stylebox_override("focus", _sb_norm)
	b.add_theme_stylebox_override("hover", _sb_hov)
	b.add_theme_stylebox_override("pressed", _sb_hov)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 0)
	b.add_child(v)
	var tr := TextureRect.new()
	tr.custom_minimum_size = Vector2(170, 130)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var dim := int(e["dim"])
	tr.modulate = Color(0.16, 0.13, 0.1, 0.75) if dim == 2 else (Color(0.75, 0.75, 0.75, 0.55) if dim == 1 else Color.WHITE)
	v.add_child(tr)
	if e["icon"] != null:
		_set_picture(tr, e["icon"])
	if not e["paths"].is_empty():
		_pending.append([tr, e["paths"][0]])
	for pair in [[String(e["name"]), 18, Color(0.2, 0.12, 0.05)], [String(e["sub"]), 15, Color(0.45, 0.35, 0.25)]]:
		var l := Label.new()
		l.text = pair[0]
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.clip_text = true
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.add_theme_font_size_override("font_size", pair[1])
		l.add_theme_color_override("font_color", pair[2])
		v.add_child(l)
	b.pressed.connect(func(): card_picked.emit(e))
	return b
