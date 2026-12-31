shader_type spatial;
// Old cream paint flaking off weathered planks, moss creeping up from the soil.
uniform sampler2D wood_d : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D wood_n : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D wood_r : filter_linear_mipmap_anisotropic;
uniform sampler2D noise_tex : filter_linear_mipmap;
uniform vec3 paint : source_color = vec3(0.86, 0.81, 0.69);
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec3 wood = texture(wood_d, UV).rgb;
	float lum = dot(wood, vec3(0.33));
	vec3 grey = mix(wood, vec3(lum), 0.45) * vec3(2.5, 2.3, 2.0);
	float n = texture(noise_tex, vec2((wp.x + wp.z) * 1.5 + UV2.x * 7.0, wp.y * 0.30 + UV2.x * 3.0)).r;
	float fine = texture(noise_tex, vec2((wp.x + wp.z) * 5.0 + UV2.x, wp.y * 0.9 + UV2.x * 5.0)).r;
	float flake = smoothstep(0.56, 0.66, n * 0.62 + fine * 0.30 + (0.16 - lum) * 0.9 + (0.35 - UV2.y) * 0.16 + UV2.x * 0.05);
	vec3 coat = paint * (0.88 + 0.16 * fine) * mix(0.78, 1.0, smoothstep(0.02, 0.10, lum));
	vec3 col = mix(coat, grey, flake);
	float moss = smoothstep(0.45, 0.0, UV2.y) * smoothstep(0.35, 0.65, n);
	col = mix(col, vec3(0.13, 0.17, 0.05), moss * 0.85);
	ALBEDO = col;
	NORMAL_MAP = texture(wood_n, UV).rgb;
	NORMAL_MAP_DEPTH = mix(0.45, 1.0, flake);
	ROUGHNESS = mix(0.55, 0.88, max(flake, moss));
	SPECULAR = 0.35;
}
