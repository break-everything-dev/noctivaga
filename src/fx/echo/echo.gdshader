shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, cull_disabled, fog_disabled, shadows_disabled;
// Sound that draws the ground. Every echo is a front that runs out from where something struck,
// and for a while leaves behind what it touched: height lines, like an engraved map, closer
// together where it is steep. Holes and drops stay black, and their rims are drawn hard.
//
// Drawn over the finished picture from the depth buffer, so it works on everything there is.

#include "res://src/world/materials/night_common.gdshaderinc"

const int COUNT = 24;

uniform sampler2D depth_map : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec4 place[COUNT]; // xyz where, w radius in metres
uniform vec4 course[COUNT]; // x age in seconds, y loudness, z seconds it lingers, w level it keeps
uniform vec3 colour : source_color = vec3(0.60, 0.76, 0.84);
uniform float speed = 13.0;
uniform float gain = 1.0;

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0);
}

vec3 world_at(vec2 uv, mat4 inv_projection, mat4 inv_view, out float distance_away) {
	float depth = textureLod(depth_map, uv, 0.0).r;
	vec4 view = inv_projection * vec4(uv * 2.0 - 1.0, depth, 1.0);
	view.xyz /= view.w;
	distance_away = depth <= 0.0 ? 1e5 : -view.z;
	return (inv_view * vec4(view.xyz, 1.0)).xyz;
}

// 1 on a line every `step_size` metres, as thin as the picture allows.
float height_line(float height, float step_size, float thickness) {
	float cell = height / step_size;
	float width = max(fwidth(cell), 1e-4);
	float to_line = abs(fract(cell - 0.5) - 0.5);
	float line = 1.0 - smoothstep(width * thickness, width * (thickness + 1.0), to_line);
	// Where the lines would run together they become an even tone.
	return mix(line, 0.45, smoothstep(0.35, 0.9, width));
}

void fragment() {
	float away;
	vec3 at = world_at(SCREEN_UV, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX, away);
	vec3 normal = normalize(cross(dFdy(at), dFdx(at)) + vec3(0.0, 1e-6, 0.0));
	normal *= sign(dot(normal, CAMERA_POSITION_WORLD - at));

	// Rims: where the picture falls away behind an edge.
	vec2 pixel = 1.6 / VIEWPORT_SIZE;
	float rim = 0.0;
	for (int i = 0; i < 4; i++) {
		vec2 side = vec2(i == 0 ? 1.0 : i == 1 ? -1.0 : 0.0, i == 2 ? 1.0 : i == 3 ? -1.0 : 0.0);
		float other;
		world_at(SCREEN_UV + side * pixel, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX, other);
		rim = max(rim, smoothstep(0.05, 0.16, (other - away) / max(away, 0.5)));
	}

	float slope = 1.0 - clamp(normal.y, 0.0, 1.0);
	float steep = smoothstep(0.45, 0.9, slope);
	float heights = max(height_line(at.y, 0.4, 0.3) * 0.4, height_line(at.y, 2.0, 0.7));
	// Broken strokes, as if the line had been cut by hand.
	float worn = 0.55 + 0.45 * smoothstep(0.3, 0.6, nv_noise2(at.xz * 1.7) * 0.6 + nv_noise2(at.xz * 7.0) * 0.4);
	heights *= mix(worn, 0.55, steep);

	float light = 0.0;
	for (int i = 0; i < COUNT; i++) {
		if (course[i].y <= 0.0) {
			continue;
		}
		float radius = place[i].w;
		float out_there = distance(at, place[i].xyz);
		if (out_there > radius) {
			continue;
		}
		float since = course[i].x - out_there / speed;
		if (since < 0.0) {
			continue;
		}
		// One ripple for each pace away from where it struck: rings to count by.
		float ripples = height_line(out_there, 1.0, 0.25) * worn * (1.0 - steep);
		float drawing = max(max(heights, ripples * 0.6), max(rim, 0.05));
		float edge = 1.0 - smoothstep(0.5, 1.0, out_there / radius);
		float front = exp(-since * 9.0) * (0.3 + drawing);
		float trace = drawing * max(exp(-since / max(course[i].z, 0.01)), course[i].w);
		light = max(light, course[i].y * edge * (front + trace * 0.8));
	}
	ALBEDO = colour * light * gain;
	ALPHA = 1.0;
}
