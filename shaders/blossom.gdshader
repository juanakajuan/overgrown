shader_type spatial;
render_mode cull_disabled, diffuse_burley;
// Jacaranda canopy: most leaf cards turned to lilac blossom, light passing through, slow sway.
uniform sampler2D leaf_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
uniform vec3 shade : source_color = vec3(0.35, 0.22, 0.62);
uniform vec3 petal : source_color = vec3(0.76, 0.58, 0.96);
varying float bloom;
varying float tone;
void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float a = textureLod(noise_tex, wp.xz * 0.11 + wp.y * 0.07, 0.0).r;
	bloom = smoothstep(0.30, 0.44, a);
	tone = textureLod(noise_tex, wp.zx * 0.5 + wp.y * 0.3, 0.0).r;
	float g = textureLod(noise_tex, wp.xz * 0.02 - vec2(0.8, 0.6) * TIME * 0.04, 0.0).r;
	VERTEX += vec3(sin(TIME * 1.3 + wp.x), 0.4 * sin(TIME * 1.9 + wp.z), cos(TIME * 1.1 + wp.y)) * 0.06 * g;
}
void fragment() {
	vec4 t = texture(leaf_tex, UV);
	float l = clamp(dot(t.rgb, vec3(0.3, 0.55, 0.15)) * 4.2, 0.0, 1.0);
	vec3 flower = mix(shade, petal, clamp(l * 0.7 + tone * 0.55, 0.0, 1.0));
	vec3 col = mix(t.rgb * vec3(1.5, 1.5, 0.9), flower, bloom);
	ALBEDO = col;
	BACKLIGHT = col * 0.8;
	ROUGHNESS = 0.75;
	SPECULAR = 0.15;
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.4;
	ALPHA_ANTIALIASING_EDGE = 0.3;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(textureSize(leaf_tex, 0));
}
