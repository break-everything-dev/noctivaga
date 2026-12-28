shader_type spatial;
render_mode unshaded, blend_add, fog_disabled, depth_draw_never, shadows_disabled, cull_disabled;
// The one light above all others. Keeps a least size on the screen, so that it stays a star
// from sixty miles, with a breath of glare about it.

#include "res://src/world/materials/night_common.gdshaderinc"
#include "res://src/world/monuments/vast.gdshaderinc"

uniform vec3 colour : source_color = vec3(1.0, 0.93, 0.80);
uniform float power : hint_range(0.0, 1.0) = 1.0;
uniform float energy : hint_range(0.0, 60.0) = 14.0;
uniform float size = 60.0;
// Half width in screen heights that it never falls below.
uniform float least = 0.034;

void vertex() {
	vec3 centre = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float away = length(centre);
	float reach = max(size, away * least * 2.0 / PROJECTION_MATRIX[1][1]);
	vec3 corner = centre + vec3(VERTEX.xy * reach, 0.0);
	// Drawn a mile nearer than it is, on the same spot of the screen: no wall may cover it.
	POSITION = nv_vast_clip(PROJECTION_MATRIX, corner * max((away - 1600.0) / away, 0.1));
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float core = smoothstep(0.115, 0.03, r) * 3.0;
	float halo = pow(max(1.0 - r, 0.0), 3.0) * 0.35;
	float angle = atan(p.y, p.x);
	float spokes = pow(max(1.0 - r, 0.0), 2.0) * pow(abs(cos(angle * 3.0 + 0.4)), 60.0) * 0.25;
	float breath = 0.94 + 0.06 * sin(TIME * 1.7) * sin(TIME * 0.61);
	ALBEDO = colour * (core + halo + spokes) * energy * power * breath;
	ALPHA = 1.0;
}
