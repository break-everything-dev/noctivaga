shader_type spatial;
render_mode diffuse_burley, specular_disabled, fog_disabled, shadows_disabled;
// Hills beyond the region. Mostly shape: they lose colour into the horizon but never vanish.

#include "res://src/world/materials/night_common.gdshaderinc"

global uniform vec4 nv_haze;
uniform vec3 ground : source_color = vec3(0.33, 0.325, 0.32);
uniform vec3 rock : source_color = vec3(0.22, 0.22, 0.235);
// Metres at which about two thirds of the hill has gone into haze.
uniform float reach = 2600.0;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 normal = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float grain = nv_fbm2(world_pos.xz * 0.012);
	float fine = nv_noise2(world_pos.xz * 0.09);
	float steep = smoothstep(0.90, 0.68, normal.y + (grain - 0.5) * 0.25);
	ALBEDO = mix(ground, rock, steep) * mix(0.6, 1.3, grain) * mix(0.85, 1.12, fine);
	ROUGHNESS = 1.0;
	float eye = length(VERTEX);
	float haze = 1.0 - exp(-eye / reach);
	FOG = vec4(nv_haze.rgb, haze * 0.86);
}
