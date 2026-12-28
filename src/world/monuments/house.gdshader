shader_type spatial;
render_mode diffuse_burley, specular_disabled;
// The House of Silence. Every other light in the Land flickers. These do not, and that is all
// that is wrong with them. Vertex alpha: panes 1, hall and reveals less, walls 0.

#include "res://src/world/materials/night_common.gdshaderinc"

uniform vec3 wall : source_color = vec3(0.47, 0.46, 0.45);
uniform vec3 slate : source_color = vec3(0.17, 0.17, 0.19);
uniform vec3 light : source_color = vec3(1.0, 0.90, 0.72);
uniform float energy : hint_range(0.0, 20.0) = 3.2;
// 0 is only a lit house. Towards 1 it has noticed someone: the light grows flat and white.
uniform float regard : hint_range(0.0, 1.0) = 0.0;

varying vec3 local_pos;

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	vec3 normal = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float roof = smoothstep(0.12, 0.3, normal.y) * (1.0 - step(0.02, COLOR.a));
	float course = smoothstep(0.86, 1.0, abs(fract(UV.y / 1.15) - 0.5) * 2.0);
	float block = nv_hash12(floor(vec2(UV.x / 2.3 + 0.5 * mod(floor(UV.y / 1.15), 2.0), UV.y / 1.15)));
	float stain = nv_fbm2(vec2(UV.x * 0.21, UV.y * 0.045));
	vec3 stone = wall * wall * mix(0.80, 1.08, block) * mix(0.55, 1.25, stain) * (1.0 - course * 0.22);
	stone *= mix(0.42, 1.0, smoothstep(-1.0, 13.0, local_pos.y));
	float tiles = smoothstep(0.75, 1.0, abs(fract(UV.y / 0.55) - 0.5) * 2.0);
	vec3 top = slate * slate * mix(0.7, 1.2, stain) * (1.0 - tiles * 0.3);
	ALBEDO = mix(stone, top, roof) * COLOR.r * (1.0 - step(0.5, COLOR.a));
	float lit = smoothstep(0.02, 1.0, COLOR.a);
	vec3 glow = mix(light, vec3(0.93, 0.97, 1.0), regard * 0.8);
	// A pane is a little brighter in its middle, as if the room behind it were very deep.
	EMISSION = glow * lit * lit * energy * mix(1.0, 1.7, regard);
	ROUGHNESS = 0.95;
}
