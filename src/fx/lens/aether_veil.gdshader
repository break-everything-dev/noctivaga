shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;
// Beats of the Word and of the calls, drawn onto the world itself.
//
// A full-screen quad reads the depth, finds the place behind each pixel, and lights it when a
// front passes over: a thick band for a heavy beat, a single thread for a light one.

#include "res://src/world/materials/night_common.gdshaderinc"

const int RINGS = 16;

uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;
// xyz = where, w = seconds since it was made
uniform vec4 ring_at[RINGS];
// x = weight (1 heavy, about 0.4 light), y = metres it reaches
uniform vec4 ring_kind[RINGS];
uniform int ring_count = 0;
uniform float listen : hint_range(0.0, 1.0) = 0.0;
uniform vec3 call_colour : source_color = vec3(0.62, 0.82, 1.0);
uniform float call_speed = 26.0;
uniform float energy = 1.0;

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0);
}

void fragment() {
	float depth = texture(depth_texture, SCREEN_UV).r;
	vec4 view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	view.xyz /= view.w;
	vec3 at = (INV_VIEW_MATRIX * vec4(view.xyz, 1.0)).xyz;
	float away = length(view.xyz);
	bool sky = depth <= 0.0 || away > 4000.0;
	vec3 normal = normalize(cross(dFdy(at), dFdx(at)) + vec3(0.0, 1e-6, 0.0));
	normal *= sign(normal.y + 1e-6);
	vec3 light = vec3(0.0);

	for (int i = 0; i < ring_count; i++) {
		float age = ring_at[i].w;
		float weight = ring_kind[i].x;
		float reach = ring_kind[i].y;
		float far = distance(at, ring_at[i].xyz);
		if (sky || far > reach * 1.05) {
			continue;
		}
		float faint = 1.0 - smoothstep(reach * 0.55, reach, far);
		float behind = age * call_speed - far;
		// A heavy beat has a second line inside its band.
		float width = mix(0.22, 1.15, smoothstep(0.35, 0.9, weight)) * (1.0 + far * 0.012);
		float band = exp(-pow(behind / width, 2.0));
		float inner = exp(-pow((behind - width * 2.3) / (width * 0.35), 2.0)) * smoothstep(0.6, 0.9, weight);
		float wake = smoothstep(9.0, 0.0, behind) * step(0.0, behind) * smoothstep(0.75, 1.0, cos(behind * 5.2)) * 0.16;
		// The false calls are drawn no differently: only their beat gives them away.
		light += call_colour * (band * 1.5 + inner * 0.7 + wake) * faint * mix(0.55, 1.0, weight);
	}
	if (listen > 0.001) {
		// The aether itself: a thin tide that lies on every edge and slope.
		float tide = nv_noise2(at.xz * 0.23 + TIME * vec2(0.21, -0.16)) * nv_noise2(at.xz * 0.061 - TIME * 0.05);
		float thread = smoothstep(0.90, 1.0, sin(at.y * 7.0 + nv_noise2(at.xz * 0.4) * 5.0 - TIME * 1.1));
		float edge = 1.0 - abs(dot(normalize((VIEW_MATRIX * vec4(normal, 0.0)).xyz), vec3(0.0, 0.0, 1.0)));
		float veil = (tide * 0.10 + thread * 0.045) * (0.35 + edge) * exp(-away * 0.012);
		light += vec3(0.42, 0.62, 0.86) * veil * listen * (sky ? 0.0 : 1.0);
	}
	ALBEDO = light * energy;
	ALPHA = 1.0;
}
