shader_type spatial;
render_mode unshaded, cull_back;
// Backlit print (shop posters, lightbox signs): brand colours exactly as drawn
// (the cartoon world uses a linear tonemapper, so nothing to compensate).
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic;
uniform float aspect = 1.0;  // width / height, for round corners
uniform float corner = 0.0;  // corner radius relative to the height, 0 = square

void fragment() {
	vec2 half_size = vec2(aspect, 1.0) * 0.5;
	vec2 p = abs((UV - 0.5) * vec2(aspect, 1.0)) - half_size + corner;
	if (corner > 0.0 && length(max(p, 0.0)) > corner) {
		discard;
	}
	ALBEDO = texture(tex, UV).rgb;
}
