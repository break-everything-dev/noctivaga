shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
// The roof of the Underground Fields: grey metal a quarter of a mile up, ribbed like a hull,
// with the made light hung from it in long rows.

#include "res://src/world/materials/night_common.gdshaderinc"
#include "res://src/world/monuments/vast.gdshaderinc"

uniform vec3 metal : source_color = vec3(0.50, 0.49, 0.47);
uniform vec3 lamp : source_color = vec3(1.0, 0.94, 0.80);
uniform vec3 haze : source_color = vec3(0.84, 0.81, 0.70);
uniform float energy = 3.4;
uniform float haze_reach = 1500.0;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	POSITION = nv_vast_clip(PROJECTION_MATRIX, (VIEW_MATRIX * vec4(world_pos, 1.0)).xyz);
}

void fragment() {
	vec2 at = world_pos.xz;
	vec2 grain = max(fwidth(at), vec2(0.01));
	vec2 rib_at = abs(fract(at / vec2(64.0, 160.0)) - 0.5) * vec2(64.0, 160.0);
	float rib = 1.0 - smoothstep(29.5 - grain.x, 30.5 + grain.x, 32.0 - rib_at.x + 29.0);
	float great = smoothstep(76.0 - grain.y, 77.0 + grain.y, rib_at.y);
	float plate = nv_hash12(floor(at / vec2(16.0, 32.0)));
	vec3 colour = metal * metal * mix(0.75, 1.1, plate) * (1.0 - great * 0.35);
	// Lamps: round, in rows between the ribs. Far off they melt into lines of light.
	vec2 cell = (fract(at / vec2(64.0, 40.0)) - 0.5) * vec2(64.0, 40.0);
	float soft = max(grain.x, grain.y);
	float disc = smoothstep(7.0 + soft, 7.0 - soft, length(cell));
	float cover = PI * 49.0 / (64.0 * 40.0);
	disc = mix(disc, cover, smoothstep(9.0, 30.0, soft));
	float halo = exp(-dot(cell, cell) * 0.004) * 0.30;
	colour += lamp * (disc * energy + halo * 0.5);
	float away = length(world_pos - INV_VIEW_MATRIX[3].xyz);
	ALBEDO = mix(colour * mix(1.0, 0.7, rib), haze * 0.86, 1.0 - exp(-away / haze_reach));
}
