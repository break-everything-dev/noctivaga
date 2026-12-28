shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
// A floor of fire seen from outside: molten rock (gas 0) for the Red Pit and the Vale of Red
// Fire, or the cold low burning (gas 1) of the Plain of Blue Fire.

#include "res://src/world/materials/night_common.gdshaderinc"

global uniform vec4 nv_haze;
uniform float gas : hint_range(0.0, 1.0) = 0.0;
uniform float grain = 26.0;
uniform float energy : hint_range(0.0, 20.0) = 3.0;
uniform float speed = 0.05;
uniform float radius = 100.0;
// Metres over which the haze takes half of it.
uniform float haze_reach = 1600.0;

varying vec3 world_pos;
varying vec2 local;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	local = VERTEX.xz;
}

void fragment() {
	vec2 at = world_pos.xz / grain;
	float drift = TIME * speed;
	float slab = nv_fbm2(at + vec2(drift, -drift * 0.6));
	float fine = nv_fbm2(at * 3.7 - drift * 2.0 + slab * 1.5);
	float crack = 1.0 - smoothstep(0.02, 0.16, abs(slab - 0.47) + abs(fine - 0.48) * 0.35);
	float lick = nv_noise2(at * 5.0 + vec2(TIME * 0.9, -TIME * 1.3)) * nv_noise2(at * 1.3 - TIME * 0.4);
	float red = crack + smoothstep(0.55, 0.85, fine) * 0.35;
	float blue = 0.16 + smoothstep(0.18, 0.5, lick) * 0.9 + crack * 0.25;
	float heat = mix(red, blue, gas);
	vec3 colour = mix(nv_fire(0.12 + heat * 0.7) * heat, vec3(0.08, 0.27, 0.95) * heat + vec3(0.35, 0.45, 0.5) * pow(heat, 4.0), gas);
	// The shore is ragged and dies into the ground.
	float rim = length(local) / radius + (nv_fbm2(world_pos.xz / (radius * 0.35)) - 0.5) * 0.35;
	float inside = 1.0 - smoothstep(0.86, 0.97, rim);
	float away = length(world_pos - INV_VIEW_MATRIX[3].xyz);
	float haze = (1.0 - exp(-away / haze_reach)) * 0.55;
	ALBEDO = mix(colour * energy, nv_haze.rgb, haze);
	ALPHA = inside;
}
