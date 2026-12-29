shader_type spatial;
render_mode blend_mix, depth_draw_never;
// White ash on the side of a body that faced the flame, and a line of char where the burn ends.

#include "res://src/world/materials/night_common.gdshaderinc"

uniform vec3 middle;
uniform vec3 towards = vec3(1.0, 0.0, 0.0);
uniform vec3 ash : source_color = vec3(0.86, 0.84, 0.80);
uniform vec3 char_colour : source_color = vec3(0.02, 0.018, 0.018);

varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float grain = nv_fbm3(at * 5.0);
	float side = dot(at - middle, towards) + (grain - 0.5) * 0.34;
	float white = smoothstep(0.02, 0.12, side);
	float singed = smoothstep(-0.30, 0.0, side);
	ALBEDO = mix(char_colour, ash * mix(0.7, 1.1, grain), white);
	ROUGHNESS = 1.0;
	SPECULAR = 0.05;
	ALPHA = max(singed * 0.85, white);
}
