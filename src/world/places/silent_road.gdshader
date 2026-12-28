shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// The Road Where the Silent Ones Walk: "night-grey", smooth, older than anything near it, and
// just light enough to be seen when nothing lights it.

#include "res://src/world/materials/night_common.gdshaderinc"

uniform vec3 stone : source_color = vec3(0.50, 0.51, 0.54);
uniform float glimmer : hint_range(0.0, 1.0) = 0.10;
uniform float travelled = 0.0;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float across = abs(UV.x - 0.5) * 2.0;
	float worn = nv_fbm2(world_pos.xz * 0.5);
	float fine = nv_noise2(world_pos.xz * 7.0);
	float slab = nv_hash12(vec2(floor(UV.x * 5.0), floor(UV.y / 4.2 + 0.5 * mod(floor(UV.x * 5.0), 2.0))));
	vec2 joint_at = vec2(fract(UV.x * 5.0), fract(UV.y / 4.2 + 0.5 * mod(floor(UV.x * 5.0), 2.0)));
	float joint = max(smoothstep(0.98, 1.0, abs(joint_at.x - 0.5) * 2.0), smoothstep(0.988, 1.0, abs(joint_at.y - 0.5) * 2.0));
	vec3 colour = stone * stone * mix(0.88, 1.08, slab) * mix(0.7, 1.2, worn) * mix(0.94, 1.05, fine);
	// Ash drifts in from the verges and never reaches the middle, where they walk.
	float drift = smoothstep(0.62, 1.0, across + (worn - 0.5) * 0.7);
	ALBEDO = mix(colour * (1.0 - joint * 0.4), ASH_TINT, drift);
	EMISSION = stone * vec3(0.85, 0.95, 1.1) * glimmer * mix(0.6, 1.3, worn) * (1.0 - drift) * 0.5;
	ROUGHNESS = mix(0.42 + fine * 0.2, 1.0, drift);
	SPECULAR = 0.35;
}
