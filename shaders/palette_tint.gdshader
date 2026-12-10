shader_type canvas_item;
// 조선 복식 원형 8종 베이스 시트용 전통 배색 팔레트 치환 셰이더
// 베이스 시트의 중간 채도·무채 의복 계열을 동료별 고유 한복/도포/갑옷 색으로 은은하게 변조(피부·얼굴 톤은 보존)

uniform vec4 target_tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float strength : hint_range(0.0, 1.0) = 0.55;

void fragment() {
	vec4 c = texture(TEXTURE, UV);
	if (c.a < 0.05) {
		COLOR = c;
	} else {
		// 살색(높은 R, 중간 G, 낮은 B) 영역은 변조 제외해 얼굴·손 자연 색 유지
		float is_skin = step(0.55, c.r) * step(0.10, c.r - c.b) * step(c.g, c.r);
		float lum = dot(c.rgb, vec3(0.299, 0.587, 0.114));
		vec3 tinted = mix(c.rgb, c.rgb * target_tint.rgb * 1.15, strength * (1.0 - is_skin * 0.85));
		// 어두운 윤곽선(lum < 0.16)은 선명하게 보존
		float outline = 1.0 - smoothstep(0.10, 0.22, lum);
		COLOR = vec4(mix(tinted, c.rgb, outline), c.a * target_tint.a);
	}
}
