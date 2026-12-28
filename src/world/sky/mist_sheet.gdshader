shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix, fog_disabled;
// Ground mist as one flat sheet with soft contact. Costs a few texture-free layers of noise,
// no volumetrics, so it is the same on every preset.

#include "res://src/world/materials/night_common.gdshaderinc"

global uniform vec4 nv_wind;
// A place that the mist keeps away from: xyz and radius.
global uniform vec4 nv_clearing;

uniform vec3 colour : source_color = vec3(0.2, 0.21, 0.24);
uniform float thickness : hint_range(0.0, 1.0) = 0.4;
uniform float reach = 90.0;
uniform float soft = 1.6;
instance uniform float seed = 0.0;
uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float depth = texture(depth_texture, SCREEN_UV).r;
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	float gap = VERTEX.z - behind.z / behind.w;
	vec2 at = world_pos.xz * 0.035 + seed * 7.1 - nv_wind.xy * TIME * 0.012;
	float form = nv_fbm2(at + nv_noise2(at * 2.3 + TIME * 0.02) * 0.6);
	float body = smoothstep(0.34, 0.74, form);
	float eye = length(VERTEX);
	float fade = smoothstep(1.5, 9.0, eye) * (1.0 - smoothstep(reach * 0.45, reach, eye));
	if (nv_clearing.w > 0.0) {
		fade *= smoothstep(nv_clearing.w * 0.75, nv_clearing.w * 1.25, distance(world_pos.xz, nv_clearing.xyz.xz) + (form - 0.5) * 18.0);
	}
	// Looking along the sheet it is thick; looking straight down it is nothing.
	float grazing = 1.0 - abs(normalize((INV_VIEW_MATRIX * vec4(VERTEX, 0.0)).xyz).y);
	ALBEDO = colour;
	ALPHA = clamp(body * thickness * fade * smoothstep(0.0, soft, gap) * mix(0.25, 1.0, grazing * grazing), 0.0, 1.0);
}
