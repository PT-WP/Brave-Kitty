shader_type sky;
// Pastel sky with soft cartoon clouds.
uniform vec3 top : source_color = vec3(0.47, 0.77, 0.96);
uniform vec3 low : source_color = vec3(0.99, 0.93, 0.88);

float h(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float n(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h(i), h(i + vec2(1.0, 0.0)), f.x), mix(h(i + vec2(0.0, 1.0)), h(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fb(vec2 p) { return n(p) * 0.6 + n(p * 2.1) * 0.27 + n(p * 4.3) * 0.13; }

void sky() {
	float y = max(EYEDIR.y, 0.0);
	vec3 c = mix(low, top, smoothstep(0.0, 0.5, y));
	vec2 p = EYEDIR.xz / (y + 0.25) * 1.6 + 4.0;
	float m = smoothstep(0.54, 0.60, fb(p)) * smoothstep(0.03, 0.15, y);
	float s = smoothstep(0.56, 0.66, fb(p + vec2(0.12, 0.16)));
	COLOR = mix(c, mix(vec3(1.0), vec3(0.86, 0.89, 0.98), s), m);
}
