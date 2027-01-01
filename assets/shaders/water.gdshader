shader_type spatial;
render_mode ambient_light_disabled;
// Cartoon water: pastel turquoise with drifting white foam lines.
uniform vec3 deep_color : source_color = vec3(0.40, 0.78, 0.88);

float h(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float cell(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	float a = 9.0, b = 9.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 g = vec2(float(x), float(y));
			vec2 o = 0.5 + 0.4 * sin(TIME * 0.8 + 6.28 * vec2(h(i + g), h(i + g + 7.7)));
			float d = length(g + o - f);
			if (d < a) { b = a; a = d; } else if (d < b) { b = d; }
		}
	}
	return b - a;
}

void fragment() {
	vec2 p = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xz;
	float foam = (1.0 - smoothstep(0.03, 0.08, cell(p * 0.8))) * (1.0 - smoothstep(8.0, 40.0, length(VERTEX)));
	ALBEDO = mix(deep_color, vec3(1.0), foam * 0.6);
	EMISSION = ALBEDO * 0.45;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

#include "res://assets/shaders/toon_light.gdshaderinc"
