shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;
	
// r sand, g dirt, b grass, otherwise rock
uniform sampler2D splatmap : hint_default_black, filter_linear_mipmap, repeat_disable;

uniform sampler2D rock : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_r : hint_roughness_r, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_n : hint_roughness_normal, filter_linear_mipmap, repeat_enable;

uniform sampler2D sand : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D sand_r : hint_roughness_r, filter_linear_mipmap, repeat_enable;
uniform sampler2D sand_n : hint_roughness_normal, filter_linear_mipmap, repeat_enable;

uniform sampler2D grass : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D grass_r : hint_roughness_r, filter_linear_mipmap, repeat_enable;
uniform sampler2D grass_n : hint_roughness_normal, filter_linear_mipmap, repeat_enable;

uniform sampler2D dirt : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D dirt_r : hint_roughness_r, filter_linear_mipmap, repeat_enable;
uniform sampler2D dirt_n : hint_roughness_normal, filter_linear_mipmap, repeat_enable;

uniform sampler2D noisetex2 : filter_linear, repeat_enable;

uniform float map_size = 200.0;
uniform float tile_meters = 1.5;
uniform float blend_sharpness : hint_range(1.0, 8.0) = 2.0;
uniform float normal_depth : hint_range(0.0, 8.0) = 6.0;

uniform float variation_size = 3.0;
uniform float rotation_angle : hint_range(0.0, 180.0) = 67.0;
uniform float macro_strength : hint_range(0.0, 0.5) = 0.15;

varying vec2 world_xz;
varying float world_y;

#include "sky.gdshaderinc"
#include "noise.gdshaderinc"
#include "swash.gdshaderinc"

mat2 rot() {
	float a = radians(rotation_angle);
	return mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
}

vec2 alt_uv(vec2 uv) {
	return rot() * uv * 0.73 + vec2(0.37, 0.61);
}

vec3 vary(sampler2D tex, vec2 uv, float k) {
	return mix(texture(tex, uv).rgb, texture(tex, alt_uv(uv)).rgb, k);
}

vec3 vary_n(sampler2D tex, vec2 uv, float k) {
	vec2 a = texture(tex, uv).rg * 2.0 - 1.0;
	vec2 b = texture(tex, alt_uv(uv)).rg * 2.0 - 1.0;
	b = transpose(rot()) * vec2(b.x, -b.y);
	b.y = -b.y;
	return vec3(mix(a, b, k) * 0.5 + 0.5, 1.0);
}

// x sand, y dirt, z grass, w rock (total = 1)
vec4 get_weights(vec2 pos) {
	vec3 m = texture(splatmap, pos / map_size + 0.5).rgb;
	vec4 w = vec4(m, clamp(1.0 - m.r - m.g - m.b, 0.0, 1.0));
	w = pow(w, vec4(blend_sharpness));
	return w / max(dot(w, vec4(1.0)), 0.0001);
}

vec3 get_albedo(vec2 uv, vec4 w, float k) {
	return vary(sand, uv, 0.0) * w.x
			+ vary(dirt, uv, k) * w.y
			+ vary(grass, uv, k) * w.z
			+ vary(rock, uv, k) * w.w;
}

vec3 get_normal(vec2 uv, vec4 w, float k) {
	return vary_n(sand_n, uv, 0.0) * w.x
			+ vary_n(dirt_n, uv, k) * w.y
			+ vary_n(grass_n, uv, k) * w.z
			+ vary_n(rock_n, uv, k) * w.w;
}

float get_roughness(vec2 uv, vec4 w, float k) {
	return vary(sand_r, uv, 0.0).r * w.x
			+ vary(dirt_r, uv, k).r * w.y
			+ (vary(grass_r, uv, k).r * 1.3 + 0.08) * w.z
			+ vary(rock_r, uv, k).r * w.w;
}

void vertex() {
	TANGENT = normalize(vec3(1.0, 0.0, 0.0) - NORMAL * NORMAL.x);
	BINORMAL = normalize(cross(NORMAL, TANGENT));
	world_xz = VERTEX.xz;
	world_y = VERTEX.y;
}

void fragment() {
	vec4 w = get_weights(world_xz);
	vec2 uv = world_xz / tile_meters;

	float k = smoothstep(0.35, 0.65, vnoise(world_xz / variation_size));
	float macro = 1.0 + (vnoise(world_xz / 23.0 + 17.0) - 0.5) * 2.0 * macro_strength;
	float wet = swash_wet(vec3(world_xz.x, world_y, world_xz.y), TIME);
	
	ALBEDO = get_albedo(uv, w, k) * macro * mix(1.0, 0.55, wet);
	ROUGHNESS = mix(get_roughness(uv, w, k), 0.15, wet);
	
	NORMAL_MAP = get_normal(uv, w, k);
	NORMAL_MAP_DEPTH = normal_depth;
}
