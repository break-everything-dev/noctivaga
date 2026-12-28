shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled, fog_disabled;
// The blue, luminous ring that hangs above the Watcher of the North-East. Drawn on a flat
// disc: a thin hot line, a wide breath round it, and slow beads that travel along it.

#include "res://src/world/materials/night_common.gdshaderinc"

uniform vec3 colour : source_color = vec3(0.36, 0.62, 1.0);
uniform float energy : hint_range(0.0, 40.0) = 7.0;
uniform float radius : hint_range(0.1, 1.0) = 0.70;
uniform float stir : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float angle = atan(p.y, p.x);
	float wave = 0.006 * sin(angle * 5.0 + TIME * 0.5) + 0.012 * stir * sin(angle * 23.0 - TIME * 17.0);
	float off = abs(r - radius - wave);
	// Seen nearly edge-on the line must not fall below a pixel.
	float grain = max(fwidth(r), 0.0005);
	float line = smoothstep(0.012 + grain, 0.0, off);
	float halo = exp(-off * 17.0) * 0.22 + exp(-off * 5.5) * 0.05;
	float beads = 0.75 + 0.45 * nv_noise2(vec2(angle * 9.0 + TIME * 0.35, TIME * 0.2)) + stir * 0.5 * nv_noise2(vec2(angle * 40.0, TIME * 9.0));
	float shape = (line * 1.5 + halo) * beads * smoothstep(1.0, 0.86, r);
	ALBEDO = mix(colour, vec3(0.85, 0.93, 1.0), line * 0.6) * shape * energy * (1.0 + stir * 0.8);
	ALPHA = 1.0;
}
