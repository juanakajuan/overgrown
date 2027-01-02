shader_type spatial;
render_mode cull_disabled, world_vertex_coords;

// Each instance is one blade. Position, height, lean and colour all come from
// two maps: field (what grows here) and cut (what the mower did to it).

uniform sampler2D field_tex : repeat_disable, filter_linear; // R height, G toughness, B tint, A density
uniform sampler2D cut_tex : repeat_disable, filter_linear;   // R cut, GB mowing direction, A route flags
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform float map_size = 30.0;
uniform float max_height = 0.6;
uniform vec4 pushers[4];                                     // xyz, radius
uniform vec2 wind_dir = vec2(0.8, 0.6);
uniform float wind_strength = 1.0;
uniform float width_scale = 1.0;
uniform bool layered_wind = false;
uniform bool meadow = false;
uniform bool ground_detail = false;
uniform bool seed_heads = false;
uniform bool orchard = false;
uniform bool pond = false;
uniform bool greenhouse = false;
uniform bool vineyard = false;
uniform bool estate = false;

uniform vec3 root_col : source_color = vec3(0.10, 0.17, 0.07);
uniform vec3 mid_col : source_color = vec3(0.38, 0.54, 0.15);
uniform vec3 tip_col : source_color = vec3(0.76, 0.79, 0.33);
uniform vec3 dry_col : source_color = vec3(0.80, 0.66, 0.36);
uniform vec3 thick_col : source_color = vec3(0.17, 0.38, 0.22);
uniform vec3 bramble_col : source_color = vec3(0.27, 0.15, 0.12);
uniform vec3 bog_col : source_color = vec3(0.11, 0.24, 0.20);
uniform vec3 ivy_col : source_color = vec3(0.08, 0.26, 0.16);
uniform vec3 grape_col : source_color = vec3(0.26, 0.12, 0.16);
uniform vec3 lavender_col : source_color = vec3(0.54, 0.34, 0.84);
uniform vec3 estate_hedge_col : source_color = vec3(0.07, 0.21, 0.14);
uniform vec3 lawn_col : source_color = vec3(0.45, 0.66, 0.20);

varying vec3 v_normal;
varying float golden;
varying vec4 v_data;   // t, cut, tint, random
varying vec3 v_extra;  // toughness, stripe, gust
varying float v_lav;   // lavender row weight in vineyard

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	vec2 facing = MODEL_MATRIX[0].xz; // rigid, yaw-only instance transforms
	vec4 r = INSTANCE_CUSTOM;
	vec2 uv = root.xz / map_size + 0.5;
	vec4 field = textureLod(field_tex, uv, 0.0);
	vec4 cut = textureLod(cut_tex, uv, 0.0);
	float t = UV.y;
	golden = smoothstep(0.1, 0.48, cut.a);
	float c = (orchard || pond || greenhouse || vineyard || estate) ? cut.r : smoothstep(0.25, 0.75, cut.r);
	float presence = seed_heads ? max(golden, step(0.45, field.g)) * step(0.7, field.a) * (1.0 - step(0.25, cut.r)) : field.a;
	// Skip wind, mower interaction and bending for empty ground and missing seeds.
	if (presence < r.x * 0.96 + 0.02) {
		VERTEX = root - vec3(0.0, 0.05, 0.0);
	} else {
		// The shadow pass must orient each blade toward the same camera.
		vec3 to_eye = MAIN_CAM_INV_VIEW_MATRIX[3].xyz - root;
		float to_cam = length(to_eye);

		float h = field.r * max_height * (0.62 + 0.62 * r.y * r.y);
		if (seed_heads) h *= 1.28;
		h = mix(h, min(h, 0.026 + 0.012 * r.y), c);

		// resting lean, then wind, then whatever is driving past
		vec2 lean = facing * (0.18 + 0.55 * r.z);
		float gust = textureLod(noise_tex, root.xz * 0.035 - wind_dir * TIME * 0.055, 0.0).r;
		gust = smoothstep(0.35, 0.8, gust);
		float flutter = sin(TIME * (3.0 + 2.5 * r.w) + r.x * 6.283 + root.x * 2.0) * 0.06;
		lean += wind_dir * wind_strength * (0.10 + 0.62 * gust + flutter);
		// A second, slower wave crosses the prevailing wind. Both leaf
		// shapes follow the same moving gusts as the flowers.
		float broad = meadow ? smoothstep(0.54, 0.78, field.b * 0.6 + r.z * 0.4) : 0.0;
		h *= 1.0 - broad * 0.23 * (1.0 - c);
		if (layered_wind) {
			float wave = sin(dot(root.xz, vec2(1.7, 1.1)) - TIME * 2.6);
			lean += vec2(-wind_dir.y, wind_dir.x) * (wave * 0.24 + flutter * 1.6);
			lean += wind_dir * gust * wave * 0.38;
		}
		vec2 mow_dir = cut.gb * 2.0 - 1.0;
		lean = mix(lean, mow_dir * 0.85 + facing * 0.28, c);
		float squash = 1.0;
		for (int i = 0; i < 4; i++) {
			vec2 away = root.xz - pushers[i].xz;
			float d = length(away);
			float f = smoothstep(pushers[i].w, pushers[i].w * 0.45, d) * (1.0 - c);
			lean = mix(lean, away / max(d, 0.001) * 1.25, f);
			squash *= 1.0 - 0.45 * f;
		}
		h *= squash;
		float bend = min(length(lean), 1.3);
		vec2 dir = lean / max(length(lean), 0.001);
		float a = bend * t * 0.95;
		vec3 pos = root;
		pos.xz += dir * h * t * sin(a);
		pos.y += h * t * cos(a * 0.9);
		vec3 tangent = normalize(vec3(dir.x * sin(a), cos(a), dir.y * sin(a)));

		vec3 side = vec3(-facing.y, 0.0, facing.x);
		vec3 cam_side = normalize(cross(vec3(0.0, 1.0, 0.0), to_eye));
		side = normalize(mix(side, cam_side * sign(dot(side, cam_side) + 0.0001), 0.45));
		float w = mix(0.0030, 0.0052, r.x) * width_scale * (1.0 + to_cam * 0.085);
		float shape = seed_heads
			? mix(0.32, 1.55 * sin(clamp((t - 0.72) / 0.28, 0.0, 1.0) * 3.14159), step(0.72, t))
			: mix(1.0 - t * t, 1.05, c * 0.75);
		shape *= mix(1.0, 0.64 + 2.2 * sin(t * 3.14159), broad * (1.0 - c));
		bool clipping = ground_detail && c > 0.9 && r.w < 0.085;
		if (clipping) {
			// Reuse a few stubble blades as loose cuttings. No particle pool.
			pos = root + vec3(facing.x, 0.0, facing.y) * (t - 0.5) * (0.04 + 0.058 * r.y);
			pos.y += 0.014 + 0.008 * sin(t * 3.14159);
			side = vec3(-facing.y, 0.0, facing.x);
			shape = 1.05 - 0.72 * t;
		}
		pos += side * UV.x * w * shape;

		vec3 n = normalize(cross(side, tangent));
		n *= sign(dot(n, to_eye) + 0.0001);
		vec3 cut_n = n.y < 0.0 ? -n : n;
		vec3 tall_normal = normalize(n * 0.55 + side * UV.x * 0.45 + vec3(0.0, 0.75, 0.0));
		vec3 cut_normal = clipping ? vec3(0.0, 1.0, 0.0) : normalize(cut_n * 0.28 + vec3(0.0, 1.0, 0.0));
		v_normal = normalize(mix(tall_normal, cut_normal, c));
		VERTEX = pos;
		NORMAL = v_normal;
		v_data = vec4(t, c, field.b, r.w);
		v_extra = vec3(field.g, dot(mow_dir, normalize(-to_eye.xz)), gust);
		v_lav = vineyard ? (1.0 - smoothstep(0.35, 0.48, field.g)) : 0.0;
	}
}

void fragment() {
	float t = v_data.x, c = v_data.y;
	vec3 tall = mix(root_col, mid_col, smoothstep(0.0, 0.55, t));
	tall = mix(tall, tip_col, smoothstep(0.45, 1.0, t) * (0.35 + 0.65 * v_data.z));
	tall = mix(tall, thick_col * (0.35 + 0.95 * t), smoothstep(0.35, 0.7, v_extra.x) * 0.62);
	if (orchard) {
		float bramble = smoothstep(0.74, 0.86, v_extra.x) * (1.0 - smoothstep(0.45, 0.85, c));
		tall = mix(tall, bramble_col * (0.55 + 0.85 * t), bramble * 0.82);
	}
	if (pond) {
		float bog = smoothstep(0.72, 0.88, v_extra.x) * (1.0 - smoothstep(0.45, 0.85, c));
		tall = mix(tall, bog_col * (0.50 + 0.90 * t), bog * 0.85);
	}
	if (greenhouse) {
		float ivy = smoothstep(0.68, 0.86, v_extra.x) * (1.0 - smoothstep(0.45, 0.85, c));
		tall = mix(tall, ivy_col * (0.48 + 0.95 * t), ivy * 0.88);
	}
	if (vineyard) {
		float grape = smoothstep(0.68, 0.88, v_extra.x) * (1.0 - smoothstep(0.45, 0.85, c));
		tall = mix(tall, grape_col * (0.45 + 0.95 * t), grape * 0.86);
		tall = mix(tall, lavender_col * (0.55 + 0.78 * t), v_lav * smoothstep(0.22, 0.85, t) * 0.92);
	}
	if (estate) {
		float hedge = smoothstep(0.68, 0.88, v_extra.x) * (1.0 - smoothstep(0.45, 0.85, c));
		tall = mix(tall, estate_hedge_col * (0.45 + 0.90 * t), hedge * 0.86);
	}
	tall = mix(tall, dry_col, step(0.88, v_data.w) * smoothstep(0.15, 0.8, t) * 0.8);
	tall *= 0.92 + 0.22 * v_extra.z;
	if (seed_heads) tall = mix(mid_col * 0.8, dry_col, smoothstep(0.35, 0.8, t));
	tall = mix(tall, mix(vec3(0.65, 0.19, 0.012), vec3(1.0, 0.72, 0.095), t), golden * smoothstep(0.12, 0.65, t));
	vec3 lawn = lawn_col * mix(0.54, 1.08, t) * (1.0 + 0.18 * v_extra.y);
	lawn = mix(lawn, lawn * vec3(1.22, 1.06, 0.72), v_data.z * 0.45);
	if (meadow) {
		tall *= mix(vec3(0.55, 0.94, 0.86), vec3(1.14, 1.04, 0.62), smoothstep(0.26, 0.74, v_data.z));
	}
	if (ground_detail && c > 0.9 && v_data.w < 0.085) {
		lawn = mix(vec3(0.32, 0.50, 0.12), vec3(0.58, 0.62, 0.20), v_data.w * 11.7);
	}
	vec3 col = mix(tall, lawn, c) * (0.84 + 0.32 * v_data.w);
	ALBEDO = col;
	BACKLIGHT = col * mix(1.15, 0.45, c) * smoothstep(0.05, 0.7, t);
	ROUGHNESS = 0.62;
	SPECULAR = 0.28;
	AO = mix(mix(0.22, 1.0, smoothstep(0.0, 0.65, t)), mix(0.78, 1.0, t), c);
	AO_LIGHT_AFFECT = 0.55;
	NORMAL = normalize((VIEW_MATRIX * vec4(v_normal, 0.0)).xyz);
}
