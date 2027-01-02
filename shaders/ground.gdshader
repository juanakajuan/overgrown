shader_type spatial;
render_mode world_vertex_coords;

uniform sampler2D field_tex : repeat_disable, filter_linear;
uniform sampler2D cut_tex : repeat_disable, filter_linear;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform sampler2D soil_d : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D soil_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D soil_r : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D stone_d : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D stone_n : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D stone_r : repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec4 pushers[4];
uniform bool ambient_occlusion;
uniform bool ground_detail;
uniform bool orchard;
uniform bool pond = false;
uniform bool greenhouse = false;
uniform bool vineyard = false;
uniform bool estate = false;
uniform bool zen = false;
uniform vec2 dock;
uniform vec2 tree_at = vec2(6.4, -6.2);
uniform float map_size = 30.0;
uniform float lawn_half = 12.0;

varying vec3 wp;

float orchard_path_x(float z) { // keep in step with Lawn.path_x
	float dock_z = lawn_half - 2.4;
	float t = clamp((dock_z - z) / (dock_z + lawn_half + 0.25), 0.0, 1.0) * PI;
	return 1.8 * sin(t) * sin(3.0 * t);
}

float pond_path_x(float z) {
	if (z > 4.9) {
		float t = clamp((z - 4.9) / max(lawn_half - 4.9, 1.0), 0.0, 1.0);
		return sin(t * PI) * 0.8;
	}
	return 0.0;
}

float greenhouse_walkway_dist(vec2 p) {
	float ns = abs(p.x) - 1.10;
	float ew = abs(p.y) - 1.10;
	float plaza = length(p) - 2.75;
	float d = min(min(ns, ew), plaza);
	d = min(d, distance(p, vec2(-8.5, 0.0)) - 1.63);
	d = min(d, distance(p, vec2(8.5, 0.0)) - 1.63);
	d = min(d, distance(p, vec2(0.0, -9.0)) - 1.63);
	d = min(d, distance(p, vec2(0.0, 7.5)) - 1.63);
	return max(0.0, d + 0.56);
}

float estate_walkway_dist(vec2 p) {
	float ns = abs(p.x) - 1.55;
	float ew = abs(p.y) - 1.45;
	float plaza = length(p) - 5.85;
	float terrace = p.y + 16.6;
	float d = min(min(min(ns, ew), plaza), terrace);
	return max(0.0, d + 0.56);
}

float sd_box2d(vec2 p, vec2 c, vec2 h) {
	vec2 q = abs(p - c) - h;
	return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0);
}

float vineyard_stone_dist(vec2 p) {
	float lane = abs(p.x) - 1.12;
	float plaza = length(p) - 3.35;
	float d = min(lane, plaza);
	d = min(d, sd_box2d(p, vec2(-9.5, 6.0), vec2(1.6, 1.4)));
	d = min(d, sd_box2d(p, vec2(0.0, 6.0), vec2(1.6, 1.4)));
	d = min(d, sd_box2d(p, vec2(9.5, 6.0), vec2(1.6, 1.4)));
	d = min(d, sd_box2d(p, vec2(-9.5, -6.0), vec2(1.6, 1.4)));
	d = min(d, sd_box2d(p, vec2(0.0, -6.0), vec2(1.6, 1.4)));
	d = min(d, sd_box2d(p, vec2(9.5, -6.0), vec2(1.6, 1.4)));
	return max(0.0, d + 0.56);
}

float path_dist(vec2 p) {
	if (estate) {
		return estate_walkway_dist(p);
	}
	if (vineyard) {
		return vineyard_stone_dist(p);
	}
	if (greenhouse) {
		return greenhouse_walkway_dist(p);
	}
	if (pond) {
		float slope = (pond_path_x(p.y + 0.1) - pond_path_x(p.y - 0.1)) / 0.2;
		return abs(p.x - pond_path_x(p.y)) / sqrt(1.0 + slope * slope);
	}
	if (orchard) {
		float slope = (orchard_path_x(p.y + 0.1) - orchard_path_x(p.y - 0.1)) / 0.2;
		return abs(p.x - orchard_path_x(p.y)) / sqrt(1.0 + slope * slope);
	}
	float a = (9.6 - p.y) * 0.22;
	float slope = 4.5 * 0.22 * cos(a);
	return abs(p.x - 4.5 * sin(a)) / sqrt(1.0 + slope * slope);
}

void vertex() {
	wp = VERTEX;
	TANGENT = vec3(1.0, 0.0, 0.0);
	BINORMAL = vec3(0.0, 0.0, 1.0);
}

// Sample nearby standing grass in world space so the contact band follows
// the mower even when the blades themselves are outside the camera frustum.
float canopy(vec2 uv) {
	vec4 field = textureLod(field_tex, uv, 0.0);
	return field.r * field.a * (1.0 - textureLod(cut_tex, uv, 0.0).r);
}

float ground_occlusion(vec2 uv) {
	vec2 offset = vec2(0.15 / map_size, 0.0);
	float shade = canopy(uv + offset) + canopy(uv - offset)
		+ canopy(uv + offset.yx) + canopy(uv - offset.yx);
	float occlusion = 0.14 * shade;
	for (int i = 0; i < 4; i++) {
		vec3 delta = wp - pushers[i].xyz;
		float radius = i == 0 ? 0.52 : 0.34;
		occlusion += 0.48 * (1.0 - smoothstep(0.0, radius * radius, dot(delta, delta)));
	}
	return 1.0 - min(occlusion, 0.62);
}

void fragment() {
	vec2 uv = wp.xz / map_size + 0.5;
	vec4 field = texture(field_tex, uv);
	float cut = texture(cut_tex, uv).r;
	vec2 su = wp.xz / 1.9, pu = wp.xz / 1.7;
	float n = texture(noise_tex, wp.xz * 0.21).r;
	vec3 soil = texture(soil_d, su).rgb;
	vec3 stone = texture(stone_d, pu).rgb;
	vec3 stone_arm = texture(stone_r, pu).rgb;
	float pad = length((wp.xz - dock) / vec2(1.05, 1.15)) * 0.55;
	float inside = zen ? 0.0 : ((greenhouse || vineyard || estate) ? (step(-(lawn_half + 0.25), wp.z) * step(wp.z, lawn_half + 0.25)) : (pond ? (step(4.8, wp.z) * step(wp.z, lawn_half + 0.25)) : (orchard ? step(-(lawn_half + 0.25), wp.z) : step(wp.z, 9.7))));
	float d = min(mix(9.0, path_dist(wp.xz), inside), pad);
	float k = smoothstep(0.66, 0.46, d + (n - 0.5) * 0.28);
	// stones win over soil by their own height, so the edge follows the cobbles
	k = smoothstep(0.35, 0.65, k * 0.75 + k * stone_arm.r * 0.5);
	vec3 moss = vec3(0.10, 0.14, 0.035);
	stone = mix(stone * vec3(1.02, 0.94, 0.82), moss, smoothstep(0.62, 0.35, stone_arm.r) * 0.75);
	stone = mix(stone, moss * 1.1, smoothstep(0.55, 0.75, texture(noise_tex, wp.xz * 0.09 + 0.3).r) * 0.45);
	vec3 lawn = mix(soil * vec3(0.42, 0.62, 0.26), vec3(0.085, 0.155, 0.032), 0.48);
	vec3 under = mix(vec3(0.028, 0.042, 0.014), lawn, cut) * (0.90 + 0.24 * n);
	under = mix(soil * vec3(0.36, 0.38, 0.20), under, smoothstep(0.05, 0.6, field.a));
	if (ground_detail) {
		float flecks = texture(noise_tex, wp.xz * 2.3).r;
		float wear = smoothstep(0.64, 0.85, n * 0.68 + flecks * 0.32 + 0.14 * (1.0 - field.a));
		vec3 earth = vec3(0.165, 0.078, 0.028) * (0.45 + soil.r + flecks);
		under *= mix(vec3(0.88, 0.96, 0.88), vec3(1.08, 1.05, 0.88), n);
		under = mix(under, earth, wear * (1.0 - field.a));
	}
	vec3 col = mix(under, stone, k);
	// fallen blossom under the jacaranda
	float litter = smoothstep(0.60, 0.72, texture(noise_tex, wp.xz * 1.7).r + 0.32 * smoothstep(5.2, 1.0, distance(wp.xz, tree_at)) - 0.14);
	if (!zen && !orchard && !pond && !greenhouse && !vineyard && !estate) col = mix(col, vec3(0.34, 0.20, 0.62), litter * smoothstep(5.4, 3.0, distance(wp.xz, tree_at)) * 0.8 * max(cut, 1.0 - field.a));
	ALBEDO = col;
	NORMAL_MAP = mix(texture(soil_n, su).rgb, texture(stone_n, pu).rgb, k);
	NORMAL_MAP_DEPTH = mix(0.45, 1.1, k);
	ROUGHNESS = mix(0.95, stone_arm.g * 0.9, k);
	SPECULAR = mix(0.15, 0.4, k);
	AO = mix(mix(0.75, 1.0, cut), stone_arm.r, k);
	if (ambient_occlusion) {
		AO *= ground_occlusion(uv);
		AO_LIGHT_AFFECT = 0.32;
	}
}
