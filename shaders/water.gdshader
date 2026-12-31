shader_type spatial;
render_mode blend_mix, cull_disabled, world_vertex_coords;

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 shallow_col : source_color = vec3(0.18, 0.56, 0.52);
uniform vec3 deep_col : source_color = vec3(0.05, 0.24, 0.30);
uniform vec3 foam_col : source_color = vec3(0.84, 0.94, 0.90);

varying vec3 wp;

float sd_ellipse(vec2 p, vec2 c, vec2 r) {
	vec2 q = (p - c) / r;
	return (length(q) - 1.0) * min(r.x, r.y);
}

float sd_capsule(vec2 p, vec2 a, vec2 b, float r) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
	return length(pa - ba * h) - r;
}

float smin(float a, float b, float k) {
	float h = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0);
	return mix(b, a, h) - k * h * (1.0 - h);
}

float water_sdf(vec2 p) {
	float main_pond = sd_ellipse(p, vec2(0.0, -1.0), vec2(5.8, 3.9));
	float west_ch = sd_capsule(p, vec2(-17.5, -1.4), vec2(-5.2, -1.0), 1.15);
	float east_ch = sd_capsule(p, vec2(5.2, 0.6), vec2(17.5, 1.4), 1.15);
	float d = smin(main_pond, west_ch, 1.2);
	d = smin(d, east_ch, 1.2);
	d += 0.22 * sin(p.x * 0.55) * cos(p.y * 0.55);
	return d;
}

void vertex() {
	wp = VERTEX;
	float ripple = sin(wp.x * 2.4 + TIME * 1.9) * cos(wp.z * 2.1 - TIME * 1.5) * 0.012;
	VERTEX.y += ripple;
}

void fragment() {
	float d = water_sdf(wp.xz);
	if (d > 0.14) discard;
	float depth = clamp(-d / 2.2, 0.0, 1.0);
	vec2 uv1 = wp.xz * 0.14 + vec2(TIME * 0.025, TIME * 0.018);
	vec2 uv2 = wp.xz * 0.22 - vec2(TIME * 0.02, -TIME * 0.028);
	float n1 = texture(noise_tex, uv1).r;
	float n2 = texture(noise_tex, uv2).r;
	float caustic = smoothstep(0.56, 0.86, (n1 + n2) * 0.5);
	vec3 col = mix(shallow_col, deep_col, smoothstep(0.0, 0.85, depth));
	col += vec3(0.18, 0.28, 0.22) * caustic * (1.0 - depth * 0.55);
	float shore = smoothstep(-0.34, 0.06, d + (n1 - 0.5) * 0.22);
	col = mix(col, foam_col, shore * 0.58);
	float alpha = smoothstep(0.14, -0.22, d) * mix(0.76, 0.94, depth);
	ALBEDO = col;
	ALPHA = alpha;
	ROUGHNESS = mix(0.08, 0.22, shore);
	SPECULAR = 0.85;
	METALLIC = 0.08;
	vec3 n_perturb = normalize(vec3((n1 - 0.5) * 0.22, 1.0, (n2 - 0.5) * 0.22));
	NORMAL = normalize((VIEW_MATRIX * vec4(n_perturb, 0.0)).xyz);
}
