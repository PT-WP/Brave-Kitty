shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, specular_schlick_ggx;

// Thin sheet of water falling over the fountain bowl rim: streaks scroll down,
// the sheet thins out and breaks up towards the bottom.

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), u.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

void fragment() {
	// UV.x goes around, UV.y from top (0) to bottom (1)
	vec2 p = vec2(UV.x * 90.0, UV.y * 3.0 - TIME * 2.6);
	float streaks = noise(vec2(p.x, p.y * 0.25)) * 0.6 + noise(p * vec2(2.3, 1.2)) * 0.4;
	float sheet = smoothstep(0.25, 0.75, streaks);
	float fade = (1.0 - smoothstep(0.55, 1.0, UV.y)) * smoothstep(0.0, 0.04, UV.y);
	ALBEDO = mix(vec3(0.55, 0.68, 0.72), vec3(0.95, 0.98, 1.0), sheet);
	ROUGHNESS = 0.08;
	SPECULAR = 0.8;
	ALPHA = clamp((0.12 + sheet * 0.55) * fade + (1.0 - UV.y) * 0.08, 0.0, 0.8);
}
