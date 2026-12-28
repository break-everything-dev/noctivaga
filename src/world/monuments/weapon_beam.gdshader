shader_type spatial;
render_mode unshaded, blend_add, fog_disabled, depth_draw_never, shadows_disabled, cull_disabled;
// A bolt along a unit cylinder (y 0 to 1): white core, blue mantle, torn at the edge.

#include "res://src/world/materials/night_common.gdshaderinc"
#include "res://src/world/monuments/vast.gdshaderinc"

uniform vec3 colour : source_color = vec3(0.62, 0.80, 1.0);
uniform float power : hint_range(0.0, 2.0) = 1.0;
uniform float head : hint_range(0.0, 1.0) = 1.0;
uniform float energy = 26.0;

varying float along;
varying float rim;

void vertex() {
	along = VERTEX.y;
	vec3 view = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 normal = normalize(MODELVIEW_NORMAL_MATRIX * NORMAL);
	rim = abs(dot(normal, normalize(-view)));
	POSITION = nv_vast_clip(PROJECTION_MATRIX, view);
}

void fragment() {
	float core = smoothstep(0.55, 1.0, rim);
	float mantle = pow(rim, 2.5);
	float torn = 0.7 + 0.3 * nv_noise2(vec2(along * 260.0 - TIME * 40.0, TIME * 9.0));
	float reach = step(along, head);
	ALBEDO = (vec3(1.0) * core * 1.4 + colour * mantle * 0.6 * torn) * power * energy * reach;
	ALPHA = 1.0;
}
