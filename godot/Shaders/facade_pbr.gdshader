shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Procedural PBR facade fallback. Replace with scanned/artist-authored maps for final photoreal assets.
uniform vec4 facade_tint : source_color = vec4(0.55, 0.58, 0.60, 1.0);
uniform float facade_metallic : hint_range(0.0, 1.0) = 0.12;
uniform float facade_roughness : hint_range(0.0, 1.0) = 0.72;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}
float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}
void fragment() {
	vec2 uv = UV * vec2(8.0, 5.0);
	vec2 cell = fract(uv);
	float mortar = step(0.94, cell.x) + step(0.94, cell.y);
	float grain = noise2(uv * 7.0) * 0.11 + noise2(uv * 29.0) * 0.035;
	float window_mask = step(0.18, cell.x) * (1.0 - step(0.82, cell.x)) * step(0.14, cell.y) * (1.0 - step(0.86, cell.y));
	vec3 wall = facade_tint.rgb * (0.82 + grain - mortar * 0.12);
	vec3 glass = mix(vec3(0.025, 0.055, 0.075), vec3(0.18, 0.30, 0.36), noise2(uv * 1.7));
	ALBEDO = mix(wall, glass, window_mask * 0.72);
	METALLIC = mix(facade_metallic, 0.58, window_mask * 0.72);
	ROUGHNESS = mix(clamp(facade_roughness + grain * 0.3, 0.28, 0.96), 0.18, window_mask * 0.72);
	float bump = grain + window_mask * 0.04;
	NORMAL_MAP = normalize(vec3(dFdx(bump) * 2.0, dFdy(bump) * 2.0, 1.0)) * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 0.22;
}
