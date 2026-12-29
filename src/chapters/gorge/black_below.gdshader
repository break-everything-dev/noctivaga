shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, fog_disabled, shadows_disabled;
// Black, and along its shore, where the ground goes under, the glint of a far lamp behind the
// viewer: strongest straight in front of him, as on wet stone.

#include "res://src/world/materials/night_common.gdshaderinc"

uniform sampler2D depth_map : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 lamp;
uniform vec3 glint : source_color = vec3(1.0, 0.74, 0.42);
uniform float strength : hint_range(0.0, 1.0) = 1.0;

varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float depth = textureLod(depth_map, SCREEN_UV, 0.0).r;
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	vec3 ground = (INV_VIEW_MATRIX * vec4(view.xyz / view.w, 1.0)).xyz;
	float under = depth <= 0.0 ? 1e3 : max(at.y - ground.y, 0.0);

	vec2 way = normalize(CAMERA_POSITION_WORLD.xz - lamp.xz);
	vec2 off = at.xz - CAMERA_POSITION_WORLD.xz;
	float ahead = dot(off, way);
	float aside = abs(dot(off, vec2(-way.y, way.x)));
	float glade = exp(-pow(aside / (1.1 + max(ahead, 0.0) * 0.13), 2.0)) * step(0.0, ahead);
	glade *= 1.0 - smoothstep(30.0, 60.0, ahead);
	float facets = smoothstep(0.42, 0.78, nv_noise2(at.xz * vec2(5.0, 9.0)) * 0.7 + nv_noise2(at.xz * 23.0) * 0.45);
	float shore = smoothstep(0.02, 0.10, under) * (1.0 - smoothstep(0.12, 0.62, under));

	ALBEDO = glint * shore * (glade * (0.25 + 1.5 * facets) + 0.006 * step(ahead, 60.0));
	ALPHA = strength * smoothstep(0.0, 0.22, under);
}
