shader_type canvas_item;
// 배경의 풀빛만 바꾼 뒤 원래의 시간대·날씨별 변조색을 적용한다.
uniform int season = 0;
uniform bool frost = false;
varying vec4 lighting;

void vertex() {
	lighting = COLOR;
}

void fragment() {
	vec4 src = texture(TEXTURE, UV);
	vec3 c = src.rgb;
	// 길 조각에 남은 형광 풀빛은 억새색으로 누른다.
	float vivid = smoothstep(0.28, 0.53, c.g - c.r) * smoothstep(0.5, 0.8, c.g) * smoothstep(0.0, 0.16, c.g - c.b);
	c = mix(c, vec3(0.55, 0.66, 0.23), vivid);
	float leaf = smoothstep(0.02, 0.13, min(c.g - c.b, c.g - c.r + 0.08));
	float light = dot(c, vec3(0.28, 0.60, 0.12));
	vec3 target = c * vec3(1.05, 1.08, 0.98);
	if (season == 3 || frost) {
		target = vec3(0.92, 1.0, 1.07) * light + smoothstep(0.22, 0.75, light) * (frost ? 0.37 : 0.17);
	} else if (season == 2) {
		target = light * vec3(1.39, 0.9, 0.49);
	} else if (season == 1) {
		target = c * vec3(0.84, 1.0, 1.05);
	}
	COLOR = vec4(mix(c, target, leaf), src.a) * lighting;
}
