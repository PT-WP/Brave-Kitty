shader_type spatial;
render_mode ambient_light_disabled;
// Soft cartoon lawn: one green with broad, gentle patches (world space).
uniform vec3 grass : source_color = vec3(0.60, 0.84, 0.47);
uniform sampler2D macro_noise : filter_linear_mipmap, repeat_enable;
varying vec3 wp;

void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	float n = smoothstep(0.42, 0.58, texture(macro_noise, wp.xz / 26.0).r);
	float d = smoothstep(0.55, 0.62, texture(macro_noise, wp.xz / 5.0 + 0.3).r);
	ALBEDO = grass * mix(0.90, 1.05, n) * mix(vec3(1.0), vec3(0.90, 0.97, 0.88), d);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	EMISSION = ALBEDO * vec3(0.72, 0.64, 0.95) * 0.54;
}

#include "res://assets/shaders/toon_light.gdshaderinc"
