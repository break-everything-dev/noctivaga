shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
// The roof of the Underground Fields: grey metal a quarter of a mile up, ribbed like a hull,
// with the made light hung from it in long rows.

#include "res://src/world/materials/night_common.gdshaderinc"
#include "res://src/world/monuments/vast.gdshaderinc"

uniform vec3 metal : source_color = vec3(0.50, 0.49, 0.47);
uniform vec3 lamp : source_color = vec3(1.0, 0.90, 0.70);
uniform vec3 haze : source_color = vec3(0.90, 0.83, 0.66);
uniform float energy = 2.2;
uniform float haze_reach = 1050.0;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	POSITION = nv_vast_clip(PROJECTION_MATRIX, (VIEW_MATRIX * vec4(world_pos, 1.0)).xyz);
}

void fragment() {
	vec2 at = world_pos.xz;
	float away = length(world_pos - INV_VIEW_MATRIX[3].xyz);
	float grain = max(max(fwidth(at.x), fwidth(at.y)), 0.01);
	// Great ribs cross the vault; between them plates, nearly lost in the bright air.
	float rib_at = abs(fract(at.y / 210.0) - 0.5) * 210.0;
	float rib = smoothstep(92.0 - grain, 96.0 + grain, rib_at);
	float beam = smoothstep(58.0 - grain, 60.0 + grain, abs(fract(at.x / 126.0) - 0.5) * 126.0);
	float plate = nv_hash12(floor(at / vec2(21.0, 35.0)));
	vec3 colour = metal * metal * mix(0.85, 1.08, plate) * (1.0 - max(rib, beam * 0.5) * 0.30);
	// Wide round lamps of old glass, few and large, each with a soft field of its own.
	vec2 cell = (fract(at / vec2(252.0, 210.0) + vec2(0.5, 0.0)) - 0.5) * vec2(252.0, 210.0);
	float off = length(cell);
	float disc = smoothstep(27.0 + grain, 23.0 - grain, off) * (0.82 + 0.18 * smoothstep(23.0, 6.0, off));
	float halo = exp(-off * 0.026) * 0.55;
	colour += lamp * (disc * energy + halo);
	float haze_amount = 1.0 - exp(-away / haze_reach);
	ALBEDO = mix(colour, haze, haze_amount);
}
