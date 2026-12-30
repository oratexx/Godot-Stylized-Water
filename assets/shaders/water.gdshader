shader_type spatial;
render_mode unshaded;

#define WATER_SHADER 1

uniform sampler2D shoredata : filter_linear, repeat_disable;
uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform sampler2D noisetex : filter_linear, repeat_enable;
uniform sampler2D noisetex2 : filter_linear, repeat_enable;

uniform float edge_soft = 0.08;

uniform float clarity = 0.35;
uniform vec3 foam_col : source_color = vec3(0.96, 1.0, 0.98);
uniform float foam_width = 0.25;

group_uniforms Wave;
uniform vec4 wave_a = vec4(1.0, 0.3, 0.07, 22.0);
uniform vec4 wave_b = vec4(0.6, 1.0, 0.06, 14.0);
uniform vec4 wave_c = vec4(-0.3, 0.9, 0.05, 9.0);
uniform vec4 wave_d = vec4(0.9, -0.5, 0.04, 6.0);
uniform float wave_speed = 1.3;
uniform float wave_strength : hint_range(0.0, 2.0) = 1.5;
uniform float ripple_strength : hint_range(0.0, 1.0) = 0.25;

group_uniforms Refraction;
uniform float ior : hint_range(1.0, 2.0) = 1.333;
uniform float chroma : hint_range(0.0, 0.2) = 0.04;
uniform float refraction_depth = 1.0;

group_uniforms Far_Wave;
uniform vec4 far_a = vec4(1.0, 0.45, 0.13, 55.0);
uniform vec4 far_b = vec4(0.45, 1.0, 0.10, 34.0);
uniform vec4 far_c = vec4(-0.5, 0.8, 0.08, 23.0);
uniform float far_start = 90.0;
uniform float far_full = 150.0;
uniform float far_contrast : hint_range(0.0, 0.6) = 0.22;
uniform float haze_start = 150.0;
uniform float haze_end = 500.0;

group_uniforms Foam;
uniform float crest_level : hint_range(0.0, 1.0) = 0.5;
uniform float crest_amount : hint_range(0.0, 1.0) = 0.7;

group_uniforms Sun;
uniform float sun_roughness : hint_range(0.02, 0.6) = 0.12;
uniform float sun_strength : hint_range(0.0, 10.0) = 2.0;
uniform float sun_glitter : hint_range(0.0, 1.5) = 0.6;

group_uniforms SSS;
uniform vec3 sss_col : source_color = vec3(0.1, 0.9, 0.68);
uniform float sss_strength : hint_range(0.0, 2.0) = 0.9;
uniform float sss_ambient : hint_range(0.0, 0.5) = 0.23;

group_uniforms SSR;
uniform int ssr_steps : hint_range(0, 48) = 20;
uniform float ssr_strength : hint_range(0.0, 1.0) = 0.85;
group_uniforms;

global uniform vec3 sundir;

varying vec2 uv;
varying vec3 world;
varying vec2 rest;
varying float amp;

#include "sky.gdshaderinc"
#include "noise.gdshaderinc"
#include "swash.gdshaderinc"

vec3 gerstner(vec4 wave, vec2 p, float t, float a, inout vec3 tangent, inout vec3 binormal) {
	float k = TAU / wave.w;
	vec2 d = normalize(wave.xy);
	float s = wave.z * a;
	float f = k * (dot(d, p) - sqrt(9.8 / k) * t);

	tangent += vec3(
		-d.x * d.x * s * sin(f),
		d.x * s * cos(f),
		-d.x * d.y * s * sin(f)
	);

	binormal += vec3(
		-d.x * d.y * s * sin(f),
		d.y * s * cos(f),
		-d.y * d.y * s * sin(f)
	);

	return vec3(d.x * cos(f), sin(f), d.y * cos(f)) * (s / k);
}

vec3 view_pos(vec2 suv, float d, mat4 inv_proj) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(suv, d) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(suv * 2.0 - 1.0, d);
#endif

	vec4 v = inv_proj * vec4(ndc, 1.0);
	return v.xyz / v.w;
}

vec2 to_screen(vec3 p, mat4 proj) {
	vec4 c = proj * vec4(p, 1.0);
	return c.xy / c.w * 0.5 + 0.5;
}

float ggx_sun(vec3 n, vec3 v, vec3 l, float rough) {
	vec3 h = normalize(v + l);
	float nl = max(dot(n, l), 0.0);
	float nv = max(dot(n, v), 0.001);
	float nh = max(dot(n, h), 0.0);
	float a2 = pow(rough, 4.0);
	float d = nh * nh * (a2 - 1.0) + 1.0;
	float D = a2 / (PI * d * d);
	float vis = 0.5 / max(nl * sqrt(nv * nv * (1.0 - a2) + a2) + nv * sqrt(nl * nl * (1.0 - a2) + a2), 0.0001);
	float F = 0.02 + 0.98 * pow(1.0 - max(dot(v, h), 0.0), 5.0);

	return D * vis * F * nl;
}

vec3 reflected_sky(vec3 r, float t) {
	vec3 sky = draw_sky(r);

	float ang = degrees(acos(clamp(dot(r, sundir), -1.0, 1.0)));
	sky += sun_color * sun_glow * exp(-ang / 12.0);

	if (r.y > 0.0) {
		vec2 p = r.xz / (r.y + 0.25) * cloud_scale + t * cloud_speed * vec2(1.0, 0.4);
		float edge = 1.0 - cloud_cover;
		float cloud = smoothstep(edge, edge + cloud_softness, fbm(p));
		sky = mix(sky, cloud_light, cloud * smoothstep(0.02, 0.2, r.y));
	}

	return sky;
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	rest = world.xz;

	float depth01 = textureLod(shoredata, (rest + 100.0) / 200.0, 0.0).r;
	amp = wave_strength * (1.0 - smoothstep(120.0, 148.0, length(rest))) * mix(0.15, 1.0, smoothstep(0.0, 0.2, depth01));

	float t = TIME * wave_speed;
	vec3 tg = vec3(1.0, 0.0, 0.0);
	vec3 bn = vec3(0.0, 0.0, 1.0);

	vec3 offset = gerstner(wave_a, rest, t, amp, tg, bn);
	offset += gerstner(wave_b, rest, t, amp, tg, bn);
	offset += gerstner(wave_c, rest, t, amp, tg, bn);
	offset += gerstner(wave_d, rest, t, amp, tg, bn);

	offset.y += swash_level(rest, TIME) * (1.0 - smoothstep(0.05, 0.25, depth01));

	VERTEX += offset;
	world += offset;
	uv = world.xz;
}

void fragment() {
	vec3 campos = INV_VIEW_MATRIX[3].xyz;
	vec3 viewdir = normalize(campos - world);
	float dist = length(world.xz - campos.xz);

	float t = TIME * wave_speed;
	vec3 tg = vec3(1.0, 0.0, 0.0);
	vec3 bn = vec3(0.0, 0.0, 1.0);

	float h_near = gerstner(wave_a, rest, t, amp, tg, bn).y;
	h_near += gerstner(wave_b, rest, t, amp, tg, bn).y;
	h_near += gerstner(wave_c, rest, t, amp, tg, bn).y;
	h_near += gerstner(wave_d, rest, t, amp, tg, bn).y;

	float far_w = smoothstep(far_start, far_full, length(rest)) * wave_strength;
	float h_far = gerstner(far_a, rest, t, far_w, tg, bn).y;
	h_far += gerstner(far_b, rest, t, far_w, tg, bn).y;
	h_far += gerstner(far_c, rest, t, far_w, tg, bn).y;

	h_near *= TAU / (wave_a.z * wave_a.w + wave_b.z * wave_b.w + wave_c.z * wave_c.w + wave_d.z * wave_d.w);
	h_far *= TAU / (far_a.z * far_a.w + far_b.z * far_b.w + far_c.z * far_c.w);

	vec3 n = normalize(cross(bn, tg));

	vec2 q = uv * 0.07 + TIME * vec2(0.35, 0.2);
	vec2 q2 = uv * 0.1 - TIME * vec2(0.25, 0.4);

	float h0 = texture(noisetex2, q).r + texture(noisetex2, q2).r * 0.5;

	vec2 g = vec2(texture(noisetex2, q + vec2(0.2, 0.0)).r + texture(noisetex2, q2 + vec2(0.2, 0.0)).r * 0.5, texture(noisetex2, q + vec2(0.0, 0.2)).r + texture(noisetex2, q2 + vec2(0.0, 0.2)).r * 0.5) - h0;

	n = normalize(n - vec3(g.x, 0.0, g.y) * ripple_strength / (1.0 + dist * 0.07));

	vec3 bottom = (INV_VIEW_MATRIX * vec4(view_pos(SCREEN_UV, textureLod(depth_tex, SCREEN_UV, 0.0).r, INV_PROJECTION_MATRIX), 1.0)).xyz;

	float depth_m = max(world.y - bottom.y, 0.0);

	float len_r = min(depth_m, refraction_depth);
	vec3 under;

	for (int i = 0; i < 3; i++) {
		float eta = 1.0 / max(ior + float(i - 1) * chroma, 1.0);
		vec3 bent = refract(-viewdir, n, eta);
		vec3 target = bottom + (bent + viewdir) * len_r;
		vec2 ruv = to_screen((VIEW_MATRIX * vec4(target, 1.0)).xyz, PROJECTION_MATRIX);
		float hit_y = (INV_VIEW_MATRIX * vec4(view_pos(ruv, textureLod(depth_tex, ruv, 0.0).r, INV_PROJECTION_MATRIX), 1.0)).y;

		if (hit_y > world.y) {
			ruv = SCREEN_UV;
		}

		under[i] = textureLod(screen, ruv, 0.0)[i];
	}

	vec3 water = mix(vec3(0.08, 0.72, 0.78), vec3(0.03, 0.31, 0.57), smoothstep(1.0, 8.0, depth_m));

	water = mix(under, water, 1.0 - exp(-depth_m * clarity));

	float wave_h = clamp(max(h_near, h_far) * 0.5 + 0.5, 0.0, 1.0);
	vec2 sun_flat = normalize(sundir.xz + vec2(0.00001));
	float toward_sun = pow(max(dot(normalize(-viewdir.xz + vec2(0.00001)), sun_flat), 0.0), 3.0);
	float back_face = clamp(0.4 - dot(n.xz, sun_flat) * 3.0, 0.0, 1.0);
	float sss = wave_h * wave_h * (sss_strength * toward_sun * back_face + sss_ambient);

	water = mix(water, sss_col, clamp(sss, 0.0, 1.0) * smoothstep(0.3, 2.0, depth_m));

	vec3 r = reflect(-viewdir, n);
	r.y = max(r.y, 0.02);
	r = normalize(r);

	vec3 refl = reflected_sky(r, TIME);

	vec3 dir = mat3(VIEW_MATRIX) * r;
	vec3 prev = VERTEX;
	vec3 p = VERTEX;
	float len = 0.6;

	for (int i = 0; i < ssr_steps; i++) {
		p += dir * len;

		if (p.z > -0.1) {
			break;
		}

		vec2 suv = to_screen(p, PROJECTION_MATRIX);

		if (suv.x < 0.0 || suv.x > 1.0 || suv.y < 0.0 || suv.y > 1.0) {
			break;
		}

		float behind = view_pos(suv, textureLod(depth_tex, suv, 0.0).r, INV_PROJECTION_MATRIX).z - p.z;

		if (behind > 0.0 && behind < len * 1.5 + 0.3) {
			vec3 lo = prev;
			vec3 hi = p;

			for (int j = 0; j < 5; j++) {
				vec3 mid = (lo + hi) * 0.5;
				vec2 muv = to_screen(mid, PROJECTION_MATRIX);

				if (view_pos(muv, textureLod(depth_tex, muv, 0.0).r, INV_PROJECTION_MATRIX).z > mid.z) {
					hi = mid;
				} else {
					lo = mid;
				}
			}
			suv = to_screen(hi, PROJECTION_MATRIX);

			vec2 edge = smoothstep(vec2(0.0), vec2(0.1), suv) * smoothstep(vec2(0.0), vec2(0.1), 1.0 - suv);

			refl = mix(refl, textureLod(screen, suv, 0.0).rgb, edge.x * edge.y * ssr_strength);
			break;
		}
		
		prev = p;
		len *= 1.14;
	}

	float fresnel = 0.02 + 0.98 * pow(1.0 - clamp(dot(n, viewdir), 0.0, 1.0), 4.0);
	ALBEDO = mix(water, refl, fresnel * smoothstep(0.0, 0.3, depth_m));

	float rough = clamp(sun_roughness + dist * 0.0006, 0.02, 0.6);

	vec2 m = uv * 4.0 + TIME * vec2(0.9, -0.7);
	float m0 = vnoise(m);
	vec2 mg = vec2(vnoise(m + vec2(0.2, 0.0)), vnoise(m + vec2(0.0, 0.2))) - m0;

	vec3 sn = normalize(n - vec3(mg.x, 0.0, mg.y) * sun_glitter / (1.0 + dist * 0.06));
	float spec = ggx_sun(sn, viewdir, normalize(sundir), rough);

	ALBEDO += sun_color * min(spec * sun_strength, 4.0) * smoothstep(0.0, 0.3, depth_m);

	ALBEDO *= 1.0 + clamp(h_far, -1.0, 1.0) * far_contrast;

	float big = texture(noisetex2, uv * 0.012 + TIME * vec2(0.004, 0.003)).r;
	float mid = texture(noisetex2, uv * 0.06 + TIME * vec2(0.018, 0.009)).r;
	float fine = texture(noisetex2, uv * 0.23 - TIME * vec2(0.012, 0.02)).r;

	float crest = smoothstep(crest_level - 0.35, crest_level + 0.35, max(h_near, h_far) + (mid - 0.5) * 0.6);

	crest *= smoothstep(0.35, 0.7, big);
	crest *= smoothstep(0.25, 0.75, mid * 0.4 + fine * 0.6);
	crest = clamp(crest * 1.6, 0.0, 1.0);
	crest *= 1.0 - 0.6 * smoothstep(120.0, 320.0, dist);
	crest *= smoothstep(1.0, 3.0, depth_m);
	
	float nz = texture(noisetex, uv / 8.0 + TIME * 0.02).r;
	float rim = 1.0 - smoothstep(foam_width * 0.6, foam_width, depth_m + (nz - 0.5) * 0.15);

	float line = smoothstep(0.45, 1.0, sin(depth_m * 8.0 + TIME * 2.0 + (nz - 0.5) * 3.0));
	line *= (1.0 - smoothstep(0.5, 1.4, depth_m)) * smoothstep(0.25, 0.75, nz);

	ALBEDO = mix(ALBEDO, foam_col, crest * crest_amount);

	ALBEDO = mix(ALBEDO, foam_col, max(rim, line * 0.7));

	ALBEDO = mix(ALBEDO, draw_sky(-viewdir), smoothstep(haze_start, haze_end, dist));

	float edge = smoothstep(0.0, edge_soft * (0.5 + nz), depth_m);
	ALBEDO = mix(textureLod(screen, SCREEN_UV, 0.0).rgb, ALBEDO, edge);
}
