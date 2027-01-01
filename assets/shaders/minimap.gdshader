shader_type canvas_item;

// Round, rotating minimap. UV space of map_tex: x = map x, y = map y.
uniform vec2 center = vec2(0.5);
uniform float rot = 0.0;
uniform float zoom = 0.14;
uniform vec2 target = vec2(0.5);
uniform bool has_target = false;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (r > 1.0) {
		discard;
	}
	float c = cos(rot);
	float s = sin(rot);
	vec2 q = vec2(c * p.x + s * p.y, -s * p.x + c * p.y);
	vec2 uv = center + q * zoom;
	vec4 col = texture(TEXTURE, uv);
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) {
		col = vec4(0.32, 0.42, 0.3, 1.0);
	}
	if (has_target) {
		vec2 d = (target - center) / zoom;
		vec2 tp = vec2(c * d.x - s * d.y, s * d.x + c * d.y);
		if (length(tp) > 0.86) {
			tp = normalize(tp) * 0.86;
		}
		float td = length(p - tp);
		col.rgb = mix(col.rgb, vec3(0.1, 0.08, 0.0), smoothstep(0.1, 0.085, td));
		col.rgb = mix(col.rgb, vec3(1.0, 0.82, 0.15), smoothstep(0.075, 0.06, td));
	}
	col.rgb = mix(col.rgb, vec3(0.08, 0.08, 0.1), smoothstep(0.9, 0.93, r));
	col.rgb = mix(col.rgb, vec3(0.95), smoothstep(0.95, 0.97, r));
	col.a = 0.92;
	COLOR = col;
}
