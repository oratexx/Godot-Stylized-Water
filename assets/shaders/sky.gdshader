shader_type sky;

uniform sampler2D noisetex2 : filter_linear, repeat_enable;

#include "sky.gdshaderinc"
#include "noise.gdshaderinc"

void sky() {
	vec3 viewdir = EYEDIR;
	float h = max(viewdir.y - 0.05, 0.0);

	vec3 col = mix(horizon_color, mid_color, smoothstep(0.0, 0.25, h));
	col = mix(col, top_color, smoothstep(0.2, 0.85, h));

	vec3 sun_dir = LIGHT0_ENABLED ? LIGHT0_DIRECTION : normalize(vec3(-0.6, 0.6, 0.45));
	float ang = degrees(acos(clamp(dot(viewdir, sun_dir), -1.0, 1.0)));
	col += sun_color * sun_glow * exp(-ang / 12.0);
	col = mix(col, sun_color * 1.3, 1.0 - smoothstep(sun_size, sun_size + 0.25, ang));

	if (viewdir.y > 0.0) {
		vec2 uv = viewdir.xz / (viewdir.y + 0.25) * cloud_scale + TIME * cloud_speed * vec2(1.0, 0.4);
		float n = fbm(uv);
		float edge = 1.0 - cloud_cover * 0.9;
		float cloud = smoothstep(edge, edge + cloud_softness, n);
		float toward = fbm(uv + normalize(sun_dir.xz + vec2(0.0001)) * 0.18);
		float lit = 1.0 - smoothstep(-0.02, 0.06, toward - n);
		vec3 c = mix(cloud_shadow, cloud_light, lit);
		col = mix(col, c, cloud * smoothstep(0.02, 0.2, viewdir.y));
	}

	col = mix(col, ground_color, smoothstep(0.0, 0.08, -viewdir.y + 0.05));
	COLOR = col;
}
