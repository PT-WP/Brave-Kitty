// "Knuddelwelt" surface: flat pastel colour, tinted shadows, soft rim light.
// Cartoon.toon() builds the variants (render mode, #define TOON_BLEND / TOON_SCISSOR).
uniform sampler2D tex : source_color, hint_default_white, filter_linear_mipmap, repeat_enable;
uniform vec4 col : source_color = vec4(1.0);
uniform vec2 uv_scale = vec2(1.0);
uniform float vcol = 0.0;    // use vertex colours
uniform float pastel = 1.0;  // lift towards pastel (0 = colour is already a palette colour)
uniform float grid = 0.0;    // paving joints every n metres
uniform float puff = 0.0;    // inflates the mesh along its normals (chubby cat)
uniform float lift = 0.0;    // lightens black fur so its shape stays readable
uniform vec3 emi : source_color = vec3(0.0);
uniform vec3 shade : source_color = vec3(0.86, 0.82, 0.98);

varying vec3 wp;

void vertex() {
	VERTEX += NORMAL * puff;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec4 t = texture(tex, UV * uv_scale);
	vec3 c = t.rgb * col.rgb * mix(vec3(1.0), COLOR.rgb, vcol);
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	vec3 p = max(mix(vec3(l), c, 1.25), 0.0) * 1.4;
	p = pow(p, vec3(0.66)) * 0.9 + 0.03;
	c = mix(c, p, pastel);
	c += lift * vec3(0.95, 0.92, 1.2) * (1.0 - smoothstep(0.0, 0.5, l));
	if (grid > 0.0) {
		vec2 g = abs(fract(wp.xz / grid) - 0.5);
		vec2 fw = fwidth(wp.xz / grid);
		c *= 1.0 - 0.10 * smoothstep(0.49 - fw.x, 0.49 + fw.x, max(g.x, g.y));
	}
	ALBEDO = clamp(c, 0.0, 1.0);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y * 0.5 + 0.5;
	float fr = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = ALBEDO * shade * mix(0.38, 0.56, up) + emi + smoothstep(0.35, 0.7, fr) * up * 0.10 * (ALBEDO + 0.12);
#ifdef TOON_BLEND
	ALPHA = t.a * col.a;
#endif
#ifdef TOON_SCISSOR
	ALPHA = t.a * col.a;
	ALPHA_SCISSOR_THRESHOLD = 0.45;
#endif
}

#include "res://assets/shaders/toon_light.gdshaderinc"
