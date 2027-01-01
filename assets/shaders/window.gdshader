shader_type spatial;
render_mode ambient_light_disabled;
// Cartoon window glass: sky blue with a diagonal shine.
varying vec3 wp;

void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	float s = fract((wp.x + wp.z + wp.y * 0.8) * 0.45);
	float k = step(0.55, s) * step(s, 0.72) + step(0.77, s) * step(s, 0.81);
	ALBEDO = mix(vec3(0.22, 0.48, 0.68), vec3(0.72, 0.90, 1.0), k * 0.7) * 0.7;
	EMISSION = ALBEDO * 0.7;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

#include "res://assets/shaders/toon_light.gdshaderinc"
