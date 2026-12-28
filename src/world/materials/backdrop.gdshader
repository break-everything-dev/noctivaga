shader_type spatial;
render_mode diffuse_burley, specular_disabled, shadows_disabled, cull_disabled;
// Hills beyond the region. Mostly shape: they lose colour into the horizon but never vanish,
// because the haze of a Mood never takes the whole of a thing.

#include "res://src/world/materials/night_common.gdshaderinc"

uniform vec3 ground : source_color = vec3(0.33, 0.325, 0.32);
uniform vec3 rock : source_color = vec3(0.22, 0.22, 0.235);

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	// Land baked before the winding was corrected faces down; teeth have true normals.
	if (COLOR.g < 0.001 && world_normal.y < 0.0) {
		world_normal = -world_normal;
	}
}

void fragment() {
	vec3 normal = normalize(world_normal);
	NORMAL = normalize((VIEW_MATRIX * vec4(normal, 0.0)).xyz);
	float grain = nv_fbm2(world_pos.xz * 0.012);
	float fine = nv_noise2(world_pos.xz * 0.09);
	float steep = smoothstep(0.90, 0.68, normal.y + (grain - 0.5) * 0.25);
	ALBEDO = mix(ground, rock, steep) * mix(0.6, 1.3, grain) * mix(0.85, 1.12, fine);
	ROUGHNESS = 1.0;
}
