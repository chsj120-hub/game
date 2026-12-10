shader_type canvas_item;
// 24절기·날씨·낮밤 분위기 조명·안개 오버레이 (비·눈·꽃잎은 FieldView 2중 GPUParticles2D 가 담당)
// season 0봄 1여름 2가을 3겨울 / weather 0맑음 1비 2폭풍우 3눈 4안개 / night 0~1(해질녘 보간)

uniform int season = 0;
uniform int weather = 0;
uniform float night = 0.0;
uniform float term_progress = 0.0;
uniform float intensity : hint_range(0.0, 1.0) = 0.6;
uniform float aspect = 2.6667;

float hash(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

float noise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}

vec3 season_tint(int s) {
	if (s == 0) return vec3(1.0, 0.94, 0.95);
	if (s == 1) return vec3(0.90, 0.97, 0.92);
	if (s == 2) return vec3(1.0, 0.90, 0.76);
	return vec3(0.88, 0.92, 1.0);
}

void fragment() {
	vec2 ua = vec2(UV.x * aspect, UV.y);
	float t = TIME;
	vec3 tint = mix(season_tint(season), season_tint((season + 1) % 4), term_progress * 0.35);
	if (weather == 1) tint *= 0.84;
	else if (weather == 2) tint *= 0.66;
	else if (weather == 3) tint = mix(tint, vec3(0.92, 0.95, 1.0), 0.35);

	float mist_base = (weather == 4) ? 0.36 : ((weather == 1 || weather == 2) ? 0.10 : 0.0);
	float mist = mist_base > 0.0 ? mist_base + 0.20 * noise(ua * 2.5 + vec2(t * 0.04, 0.0)) * (weather == 4 ? 1.0 : 0.35) : 0.0;
	// 하단보다 지평선 부근이 살짝 깊어지는 대기 원근감
	float horizon_haze = smoothstep(0.35, 0.95, UV.y) * (weather == 4 ? 0.25 : 0.06);

	vec3 night_col = vec3(0.05, 0.08, 0.20);
	vec3 col = mix(tint, vec3(0.84, 0.87, 0.90), clamp(mist, 0.0, 0.85));
	col = mix(col, night_col, night * 0.82);

	float alpha = 0.08 * intensity;
	alpha = max(alpha, mist * 0.85);
	alpha = max(alpha, horizon_haze * intensity);
	alpha = max(alpha, night * 0.48);
	COLOR = vec4(col, clamp(alpha, 0.0, 0.72));
}
