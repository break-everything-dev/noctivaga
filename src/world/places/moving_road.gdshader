shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// The Last Road: grey metal in broad plates, worn bright by seven thousand years of the dead,
// moving without a sound. A line of the Earth-Current runs along each kerb.

#include "res://src/world/materials/night_common.gdshaderinc"

uniform vec3 metal : source_color = vec3(0.56, 0.58, 0.61);
uniform vec3 current : source_color = vec3(0.78, 0.90, 1.0);
uniform float energy = 2.2;
uniform float travelled = 0.0;

void fragment() {
	float along = UV.y - travelled;
	float across = abs(UV.x - 0.5) * 2.0;
	float moving = 1.0 - smoothstep(0.80, 0.805, across);
	float joint = smoothstep(0.985, 1.0, abs(fract(along / 3.0) - 0.5) * 2.0) * moving;
	float plate = nv_hash12(vec2(floor(along / 3.0), 1.0));
	float brush = nv_noise2(vec2(UV.x * 160.0, along * 1.2));
	vec3 colour = metal * metal * mix(0.75, 1.1, plate) * mix(0.85, 1.08, brush);
	colour *= mix(0.55, 1.0, moving) * (1.0 - joint * 0.6);
	float kerb = exp(-pow((across - 0.855) / 0.012, 2.0));
	ALBEDO = colour;
	EMISSION = current * kerb * energy;
	METALLIC = 0.55 * moving;
	ROUGHNESS = mix(0.75, 0.33 + brush * 0.12, moving);
}
