shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_schlick_ggx;
// Meadow grass and flowers. Tiles of this follow the camera; the vertex shader reads the
// height map, so no tile stores where the ground is. Three rings of tiles hand over to each
// other by growing out of and shrinking into the ground.

#include "res://src/world/materials/night_common.gdshaderinc"
#include "res://src/world/meadow/meadow_common.gdshaderinc"

global uniform vec4 nv_wind;
global uniform vec4 nv_player;

uniform sampler2D height_map : filter_nearest, repeat_disable;
uniform sampler2D shape_map : filter_linear, repeat_disable;
// a of control_b = 1 where no grass may grow; the trodden path is in shape_map a.
uniform sampler2D control_b : filter_linear, repeat_disable;
uniform vec2 region_origin = vec2(-96.0);
uniform vec2 region_cells = vec2(192.0);

uniform vec3 deep : source_color = vec3(0.13, 0.20, 0.055);
uniform vec3 bright : source_color = vec3(0.44, 0.50, 0.14);
uniform vec3 straw : source_color = vec3(0.56, 0.40, 0.17);
uniform vec3 seed_colour : source_color = vec3(0.62, 0.52, 0.30);
uniform bool flowers = false;
// Metres: grows in between x and y, shrinks out between z and w.
uniform vec4 ring = vec4(-1.0, 0.0, 18.0, 23.0);
uniform float height_scale = 1.0;

varying float pick;
varying float patch_tone;
varying float petal;

float ground(vec2 xz) {
	vec2 at = clamp(xz - region_origin, vec2(0.0), region_cells - 0.001);
	ivec2 cell = ivec2(floor(at));
	vec2 f = fract(at);
	float a = texelFetch(height_map, cell, 0).r;
	float b = texelFetch(height_map, cell + ivec2(1, 0), 0).r;
	float c = texelFetch(height_map, cell + ivec2(0, 1), 0).r;
	float d = texelFetch(height_map, cell + ivec2(1, 1), 0).r;
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	vec3 offset = mat3(MODEL_MATRIX) * VERTEX;
	vec2 uv = (root.xz - region_origin + 0.5) / (region_cells + 1.0);
	vec4 shape = textureLod(shape_map, uv, 0.0);
	float bare = textureLod(control_b, uv, 0.0).a;
	float trodden = smoothstep(0.20, 0.75, shape.a);
	vec2 inside = step(region_origin, root.xz) * step(root.xz, region_origin + region_cells);
	pick = nv_hash12(root.xz * 3.7 + COLOR.b);
	patch_tone = nv_noise2(root.xz * 0.11) * 0.65 + nv_noise2(root.xz * 0.5 + 7.0) * 0.35;
	petal = COLOR.a;

	float away = distance(root.xz, INV_VIEW_MATRIX[3].xz) + (pick - 0.5) * 3.0;
	float grown = smoothstep(ring.x, ring.y, away) * (1.0 - smoothstep(ring.z, ring.w, away));
	grown *= (1.0 - bare) * inside.x * inside.y;
	if (flowers) {
		// Flowers keep to their own patches.
		grown *= step(0.56, nv_noise2(root.xz * 0.16 + 31.0) * 0.6 + nv_hash12(floor(root.xz * 0.9)) * 0.4);
	}
	float size = mix(0.62, 1.2, patch_tone) * mix(0.85, 1.15, pick) * height_scale;
	size *= mix(1.0, 0.40, trodden);
	// Withered blades sink; ashen ones crumble, a few at a time.
	size *= mix(1.0, 0.72, nv_withered(pick)) * mix(1.0, 0.42, nv_ashen(pick));
	size *= step(0.18, pick + 1.0 - smoothstep(0.85, 1.0, nv_age));
	offset *= size * grown;

	float bend = COLOR.g * COLOR.g;
	// Gusts cross the field as slow waves, and each stalk trembles on its own.
	vec2 wind = normalize(nv_wind.xy + 1e-4);
	float wave = nv_noise2(root.xz * 0.075 - wind * TIME * 1.05) * 0.7 + nv_noise2(root.xz * 0.24 - wind * TIME * 1.7) * 0.3;
	float quiver = sin(TIME * (2.4 + pick * 2.0) + pick * 60.0) * 0.12;
	vec2 lean = wind * (0.10 + smoothstep(0.30, 0.85, wave) * 0.95) * nv_wind.z + quiver * nv_wind.w * vec2(wind.y, -wind.x);
	offset.xz += lean * bend * 0.62 * grown;
	offset.y -= dot(lean, lean) * bend * 0.20 * grown;
	vec3 from = root - vec3(nv_player.x, root.y, nv_player.z);
	float near = (1.0 - smoothstep(0.15, nv_player.w * 1.7, length(from))) * grown;
	offset.xz += normalize(from.xz + 1e-4) * near * bend * 0.42;
	offset.y *= 1.0 - near * 0.4;

	vec3 world = vec3(root.x, ground(root.xz), root.z) + offset;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(world, 1.0)).xyz;
	vec2 tilt = shape.rg * 2.0 - 1.0;
	NORMAL = normalize(vec3(tilt.x, 1.0, tilt.y) + NORMAL * 0.45);
}

void fragment() {
	float tip = COLOR.g;
	vec3 living = mix(deep, bright, clamp(tip * 0.85 + (patch_tone - 0.5) * 0.7, 0.0, 1.0));
	living = mix(living, straw * 0.8, smoothstep(0.62, 0.9, patch_tone) * tip * 0.5);
	if (petal > 0.1 && petal < 0.4) {
		living = mix(living, seed_colour, smoothstep(0.6, 0.8, tip));
	}
	float glow = 1.0;
	if (petal > 0.4) {
		// Four kinds of flower, yellow oftenest: she will wear them again at the end.
		vec3 kind = pick < 0.42 ? vec3(0.95, 0.72, 0.10) : (pick < 0.68 ? vec3(0.92, 0.90, 0.84)
			: (pick < 0.86 ? vec3(0.36, 0.42, 0.86) : vec3(0.80, 0.26, 0.24)));
		living = petal > 0.7 ? vec3(0.85, 0.55, 0.08) : kind * kind * mix(0.7, 1.1, COLOR.r);
		glow = 0.7;
	}
	vec3 colour = nv_age_colour(living, straw * straw * 1.5, pick);
	ALBEDO = colour * mix(0.32, 1.0, COLOR.r);
	BACKLIGHT = colour * vec3(1.15, 1.05, 0.55) * tip * glow * (1.0 - nv_ashen(pick) * 0.9);
	ROUGHNESS = 0.62;
	SPECULAR = 0.22 * tip * (1.0 - nv_withered(pick));
	AO = COLOR.r;
	AO_LIGHT_AFFECT = 0.55;
}
