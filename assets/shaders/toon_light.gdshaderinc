// Soft toy lighting: one wide, smooth light-to-shadow step, no highlights.
const float BAND = 0.0;
const float SOFT = 0.75;

void light() {
	float nl = dot(NORMAL, LIGHT);
	float sh = LIGHT_IS_DIRECTIONAL ? smoothstep(0.05, 0.95, ATTENUATION) : ATTENUATION;
	DIFFUSE_LIGHT += LIGHT_COLOR / PI * smoothstep(BAND - SOFT, BAND + SOFT, nl) * sh;
}
