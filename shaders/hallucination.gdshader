shader_type canvas_item;

// 伪 3D 后处理：暗角 + 扫描线，污染幻觉时叠加扭曲与色差
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_nearest;
uniform float intensity : hint_range(0.0, 1.0) = 0.0;
uniform float darkness : hint_range(0.0, 0.9) = 0.42;
uniform vec3 tint = vec3(0.85, 0.12, 0.18);

void fragment() {
	vec2 uv = SCREEN_UV;
	float wobble = sin(uv.y * 26.0 + TIME * 2.6) * 0.008 * intensity;
	float ca = 0.004 * intensity;
	vec3 col;
	col.r = texture(screen_tex, uv + vec2(wobble + ca, 0.0)).r;
	col.g = texture(screen_tex, uv + vec2(wobble, 0.0)).g;
	col.b = texture(screen_tex, uv + vec2(wobble - ca, 0.0)).b;

	col = mix(col, tint, 0.22 * intensity);

	// 暗角：越靠边缘越暗，制造镜头感
	float dist = length(uv - 0.5);
	float vig = smoothstep(0.82, 0.30, dist);
	col *= mix(1.0 - darkness, 1.0, vig);

	// 低分辨率扫描线
	float scan = sin(uv.y * 620.0 + TIME * 8.0) * 0.018;
	col *= (1.0 - scan) * (1.0 - 0.06 * intensity);

	COLOR = vec4(col, 1.0);
}
