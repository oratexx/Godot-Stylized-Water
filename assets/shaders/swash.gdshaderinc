const float SEA_LEVEL = 0.13;
const float SWASH_HEIGHT = 0.18;
const float SWASH_PERIOD = 6.0;
const float SWASH_RISE = 0.3;
const float DRY_TIME = 4.0;
const float WET_SOFT = 0.07;

float swash_phase(vec2 p, float time) {
	return fract(time / SWASH_PERIOD + vnoise(p / 14.0) * 0.6);
}

float swash_level(vec2 p, float time) {
	float ph = swash_phase(p, time);
	float k = ph < SWASH_RISE
		? smoothstep(0.0, SWASH_RISE, ph)
		: 1.0 - (ph - SWASH_RISE) / (1.0 - SWASH_RISE);

	return SWASH_HEIGHT * k;
}

float swash_wet(vec3 pos, float time) {
	float h = pos.y - SEA_LEVEL + (vnoise(pos.xz * 2.0) - 0.5) * 0.04;
	float now = 1.0 - smoothstep(0.0, WET_SOFT, h - swash_level(pos.xz, time));
	float left_at = SWASH_RISE + (1.0 - SWASH_RISE) * (1.0 - clamp(h / SWASH_HEIGHT, 0.0, 1.0));
	float since = fract(swash_phase(pos.xz, time) - left_at) * SWASH_PERIOD;
	float top = 1.0 - smoothstep(SWASH_HEIGHT - WET_SOFT, SWASH_HEIGHT + 0.02, h);
	float trail = top * (1.0 - smoothstep(0.0, DRY_TIME, since));

	return max(now, trail);
}
