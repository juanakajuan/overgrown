shader_type spatial;
render_mode cull_disabled, world_vertex_coords;

uniform sampler2D field_tex : repeat_disable, filter_linear;
uniform sampler2D cut_tex : repeat_disable, filter_linear;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform float map_size;
uniform bool layered_wind;
uniform vec4 pushers[3];
varying vec3 tint;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	vec2 uv = root.xz / map_size + 0.5;
	vec4 field = textureLod(field_tex, uv, 0.0);
	float cut = textureLod(cut_tex, uv, 0.0).r;
	float patchiness = textureLod(noise_tex, root.xz * 0.14, 0.0).r;
	vec4 r = INSTANCE_CUSTOM;
	// UV.x identifies the stem, petals and pollen disk above the clover.
	bool bloom = UV.x > 0.5;
	if (field.a < 0.75 || cut > 0.75 || patchiness < 0.43 + r.x * 0.19 ||
			(bloom && r.z > 0.4)) {
		VERTEX = root;
	} else {
		vec3 p = (VERTEX - root) * (0.72 + r.y * 0.62);
		p.y *= (0.62 + field.r * 0.95) * (1.0 - cut);
		float gust = layered_wind ? sin(dot(root.xz, vec2(1.7, 1.1)) - TIME * 2.6) : 0.0;
		p.xz += p.y * vec2(0.12 + 0.14 * gust, 0.09 * gust);
		for (int i = 0; i < 3; i++) {
			vec2 away = root.xz - pushers[i].xz;
			float d = length(away);
			p.xz += away / max(d, 0.001) * p.y * (1.0 - smoothstep(0.0, pushers[i].w, d));
		}
		VERTEX = root + p;
		tint = COLOR.rgb * (0.68 + 0.45 * r.x);
		if (UV.y > 0.5 && r.w < 0.36) tint *= vec3(1.0, 0.18, 0.12);
	}
}

void fragment() {
	// Pale chevrons along the folded clover leaflets. Stems and petals use UV2 = 0.
	float vein = abs(UV2.x - 0.62 + abs(UV2.y - 0.5) * 0.52);
	ALBEDO = tint + vec3(0.077, 0.11, 0.028) * (1.0 - smoothstep(0.0, 0.095, vein));
	BACKLIGHT = tint * 0.45;
	ROUGHNESS = 0.8;
}
