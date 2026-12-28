shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// The Last Road: grey metal in broad plates, worn bright by seven thousand years of the dead,
// moving without a sound. A line of the Earth-Current runs along each kerb.

#include "res://src/world/materials/night_common.gdshaderinc"

uniform vec3 metal : source_color = vec3(0.42, 0.42, 0.43);
uniform vec3 current : source_color = vec3(1.0, 0.78, 0.46);
uniform float energy = 2.2;
uniform float travelled = 0.0;

void fragment() {
	float along = UV.y - travelled;
	float across = abs(UV.x - 0.5) * 2.0;
	// The moving part is a file of broad plates, laid crosswise like the treads of a stair.
	float moving = 1.0 - smoothstep(0.60, 0.606, across);
	float tread = fract(along / 2.2);
	float plate = nv_hash12(vec2(floor(along / 2.2), 1.0));
	float brush = nv_noise2(vec2(UV.x * 7.0, along * 60.0)) * 0.6 + nv_noise2(vec2(UV.x * 30.0, along * 4.0)) * 0.4;
	float lip = smoothstep(0.90, 0.985, tread) * moving;
	float seam = smoothstep(0.985, 0.992, tread) * moving;
	vec3 colour = metal * metal * mix(0.70, 1.15, plate) * mix(0.80, 1.10, brush);
	colour *= 1.0 + lip * 0.55;
	colour *= 1.0 - seam * 0.85;
	// On either side a still margin of pale stone, worn by those who walked beside.
	float slab = nv_hash12(vec2(floor(UV.y / 1.7), sign(UV.x - 0.5)));
	float joint = smoothstep(0.96, 1.0, abs(fract(UV.y / 1.7) - 0.5) * 2.0);
	vec3 stone = vec3(0.115, 0.112, 0.105) * mix(0.8, 1.1, slab) * (1.0 - joint * 0.35) * mix(0.85, 1.1, nv_noise2(UV * vec2(40.0, 3.0)));
	colour = mix(stone, colour, moving);
	colour *= 1.0 - smoothstep(0.012, 0.0, abs(across - 0.603)) * 0.8;
	ALBEDO = colour;
	// Small lamps are let into the stone, one for every city.
	vec2 lamp_at = vec2((across - 0.80) * 4.5, (fract(UV.y / 6.0) - 0.5) * 6.0);
	EMISSION = current * exp(-dot(lamp_at, lamp_at) * 60.0) * energy;
	METALLIC = 0.5 * moving;
	ROUGHNESS = mix(0.8, 0.30 + brush * 0.2, moving);
}
