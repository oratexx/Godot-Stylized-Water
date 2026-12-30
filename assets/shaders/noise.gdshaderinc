float vnoise(vec2 p) {
	return texture(noisetex2, p / 16.0).r;
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;

	#ifdef WATER_SHADER
		for (int i = 0; i < 2; i++) {
	#else
		for (int i = 0; i < 5; i++) {
	#endif
		v += a * vnoise(p);
		p = mat2(vec2(1.6, 1.2), vec2(-1.2, 1.6)) * p + vec2(13.7, 7.1);
		a *= 0.5;
	}
	return v / 0.96875;
}
