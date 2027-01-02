class_name MapSheet
extends Control
## 지도 창의 바탕: 구겨진 한지 위에 고장 그림(먹선·담채)을 곱해 한 장으로 보인다.
## 안 가 본 곳은 맨 한지에 옅은 먹 자국만 남고, 구김 등성이와 그림 끝은 물감이 닳아 있다.
## 그림은 tools/art/make_hanji_map.py 가 만든다.

const CODE := "
shader_type canvas_item;
uniform sampler2D map_tex : filter_linear_mipmap, repeat_disable;
uniform sampler2D fog_tex : filter_linear, repeat_disable;
uniform vec4 map_rect;   // 화면에서 그림이 놓인 자리(px)
uniform vec2 fog_size;   // 안개 그림이 덮는 크기(px)
uniform float faint = 0.17;
uniform bool plain = false;  // 가볍게: 물 번짐 무늬를 셈하지 않고 부드러운 안개만

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fbm(vec2 p) { return noise(p) * 0.55 + noise(p * 2.7 + 9.0) * 0.3 + noise(p * 8.1 + 31.0) * 0.15; }

void fragment() {
	vec4 paper = texture(TEXTURE, UV);
	vec2 px = UV * vec2(1920.0, 1080.0);
	vec2 at = px - map_rect.xy;
	vec2 m = at / map_rect.zw;
	float n = plain ? 0.5 : fbm(at / map_rect.z * 46.0);
	vec2 e = min(at, map_rect.zw - at);
	float edge = smoothstep(0.0, 46.0, min(e.x, e.y) + (n - 0.5) * 44.0);
	vec2 warp = plain ? vec2(0.0) : vec2(fbm(at / map_rect.z * 14.0 + 3.0), fbm(at / map_rect.z * 14.0 + 57.0)) - 0.5;
	float unseen = texture(fog_tex, (at + warp * map_rect.z * 0.045) / fog_size).a;  // 걷힌 자리의 가장자리를 물 번지듯 흩는다
	float seen = 1.0 - smoothstep(0.30, 0.70, unseen + (n - 0.5) * 0.55 * step(0.004, unseen) * step(unseen, 0.996));
	vec3 r = texture(map_tex, clamp(m, 0.0, 1.0)).rgb;
	float amount = paper.a * edge * mix(faint, 1.0, seen);
	if (min(e.x, e.y) <= 0.0) amount = 0.0;
	COLOR = vec4(paper.rgb * (1.0 - (1.0 - r) * amount), 1.0);
}
"

var _paper: Texture2D = UiKit.tex("map_paper")
var _mat := ShaderMaterial.new()
var _clear: ImageTexture
var _rect := Rect2()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	show_behind_parent = true
	var sh := Shader.new()
	sh.code = CODE
	_mat.shader = sh
	material = _mat
	var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 1, 1, 0))
	_clear = ImageTexture.create_from_image(img)


## 이번에 보일 그림과 자리. fog 가 없으면 다 밝은 지도
func lay(map: Texture2D, rect: Rect2, fog: Texture2D, fog_size: Vector2) -> void:
	_mat.set_shader_parameter("plain", Settings.low())
	_mat.set_shader_parameter("map_tex", map)
	_mat.set_shader_parameter("map_rect", Vector4(rect.position.x, rect.position.y, rect.size.x, rect.size.y))
	_mat.set_shader_parameter("fog_tex", fog if fog else _clear)
	_mat.set_shader_parameter("fog_size", fog_size)


func _draw() -> void:
	if _paper:
		draw_texture_rect(_paper, Rect2(Vector2.ZERO, size), false)
	else:
		draw_rect(Rect2(Vector2.ZERO, size), MapModal.PAPER)
