
group_uniforms Sky;
uniform vec3 top_color : source_color = vec3(0.10, 0.37, 0.78);
uniform vec3 mid_color : source_color = vec3(0.34, 0.66, 0.93);
uniform vec3 horizon_color : source_color = vec3(0.74, 0.88, 0.94);
uniform vec3 ground_color : source_color = vec3(0.20, 0.45, 0.62);

group_uniforms Sun;
uniform vec3 sun_color : source_color = vec3(1.0, 0.93, 0.75);
uniform float sun_size : hint_range(0.5, 10.0) = 2.5;
uniform float sun_glow : hint_range(0.0, 1.0) = 0.35;

group_uniforms Cloud;
uniform vec3 cloud_light : source_color = vec3(1.0, 0.98, 0.95);
uniform vec3 cloud_shadow : source_color = vec3(0.68, 0.78, 0.92);
uniform float cloud_cover : hint_range(0.0, 1.0) = 0.5;
uniform float cloud_softness : hint_range(0.01, 0.3) = 0.04;
uniform float cloud_scale : hint_range(0.3, 4.0) = 2.2;
uniform float cloud_speed : hint_range(0.0, 0.1) = 0.01;

vec3 draw_sky(vec3 v) {
	float h = max(v.y, 0.0);
	vec3 sky = mix(horizon_color, mid_color, smoothstep(0.0, 0.25, h));
	sky = mix(sky, top_color, smoothstep(0.2, 0.85, h));
	sky = mix(sky, ground_color, smoothstep(0.0, 0.08, -v.y + 0.05));
	return sky;
}
