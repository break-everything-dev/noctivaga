shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, depth_test_disabled, cull_disabled, fog_disabled, shadows_disabled;
// Sound that draws the ground. From where something struck, rings run out over whatever is there,
// and leave it engraved behind them: height lines cut deeper on the side that faces the sound,
// closer together where it is steep, with the ripples of the rings between them. After a few
// seconds the strokes break up and are gone. Holes stay black, and their rims are drawn hard.
//
// Drawn over the finished picture from the depth buffer, so it works on everything there is.

#include "res://src/world/materials/night_common.gdshaderinc"

const int COUNT = 24;
const float BEHIND = 1.35; // metres between the crest and the ripples that follow it

uniform sampler2D depth_map : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec4 place[COUNT]; // xyz where, w radius in metres
uniform vec4 course[COUNT]; // x age in seconds, y loudness, z seconds it lingers, w level it keeps
uniform vec3 crest_colour : source_color = vec3(0.90, 0.93, 0.92);
uniform vec3 stroke_colour : source_color = vec3(0.50, 0.68, 0.80);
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

// 1 on every whole number of `cell`. `width` is how much of a cell one pixel covers and `weight`
// the thickness of the stroke in pixels.
float stroke(float cell, float width, float weight) {
	float to_line = abs(fract(cell - 0.5) - 0.5);
	float line = 1.0 - smoothstep(width * weight, width * (weight + 1.0), to_line);
	// Where strokes would run together they become an even tone.
	return mix(line, 0.4, smoothstep(0.35, 0.9, width));
}

void fragment() {
	float away;
	vec3 at = world_at(SCREEN_UV, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX, away);
	vec3 normal = normalize(cross(dFdy(at), dFdx(at)) + vec3(0.0, 1e-6, 0.0));
	normal *= sign(dot(normal, CAMERA_POSITION_WORLD - at));

	// Rims: where the picture falls away behind an edge. One over the distance runs straight across
	// any flat thing, however slanted, so only a break counts; far slopes would else turn to dots.
	vec2 pixel = 1.5 / VIEWPORT_SIZE;
	float rim = 0.0;
	for (int i = 0; i < 2; i++) {
		vec2 side = i == 0 ? vec2(pixel.x, 0.0) : vec2(0.0, pixel.y);
		float one;
		float other;
		world_at(SCREEN_UV + side, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX, one);
		world_at(SCREEN_UV - side, INV_PROJECTION_MATRIX, INV_VIEW_MATRIX, other);
		rim = max(rim, smoothstep(0.05, 0.14, 2.0 - away / max(one, 0.1) - away / max(other, 0.1)));
	}

	float steep = smoothstep(0.25, 0.75, 1.0 - clamp(normal.y, 0.0, 1.0));
	// The hand that cut it: strokes wander a little, and are not equally deep everywhere.
	float hand = nv_noise2(at.xz * 1.3) * 0.65 + nv_noise2(at.xz * 5.5) * 0.35;
	float height = at.y + (hand - 0.5) * 0.10;
	float fine = nv_noise2(at.xz * 11.0 + at.y * 3.0);
	// Measured out here, because neighbouring pixels may take different ways through the loop.
	float rise = max(fwidth(height), 1e-4);
	float pace = max(max(length(dFdx(at)), length(dFdy(at))), 1e-4);

	vec3 light = vec3(0.0);
	for (int i = 0; i < COUNT; i++) {
		if (course[i].y <= 0.0) {
			continue;
		}
		vec3 offset = at - place[i].xyz;
		float out_there = length(offset);
		float radius = place[i].w;
		float since = course[i].x - out_there / speed;
		if (out_there > radius || since < 0.0) {
			continue;
		}
		// Ground turned towards the sound is cut deeper.
		float facing = clamp(dot(normal, -offset / max(out_there, 0.05)) * 1.6 + 0.35, 0.0, 1.0);
		float heights = max(
			stroke(height / 0.4, rise / 0.4, mix(0.05, 0.75, facing)) * 0.5,
			stroke(height / 2.0, rise / 2.0, mix(0.5, 1.6, facing))
		);
		float wander = out_there + (hand - 0.5) * 0.35;
		float ripples = max(stroke(wander, pace, 0.2) * 0.45, stroke(wander / 5.0, pace / 5.0, 0.7) * 0.8) * (1.0 - steep);
		float drawing = max(max(heights, ripples), rim);

		// The strokes do not fade as one: they are worn away, the thin places first.
		float left = max(1.0 - since / max(course[i].z, 0.01), 0.0);
		float worn = smoothstep(0.0, 0.35, left * 1.35 - fine * 0.75);
		float kept = max(worn * mix(0.45, 1.0, left), course[i].w * (0.4 + 0.6 * step(fine, 0.6)));

		float run = since * speed;
		float crest = exp(-run * 2.6);
		crest += 0.45 * exp(-pow((run - BEHIND) * 2.6, 2.0));
		crest += 0.22 * exp(-pow((run - BEHIND * 2.0) * 2.4, 2.0));

		float edge = 1.0 - smoothstep(0.6, 1.0, out_there / radius);
		float loud = course[i].y * edge;
		light = max(light, stroke_colour * drawing * kept * loud * 0.85);
		light += crest_colour * crest * (0.10 + drawing * 0.9) * loud;
	}
	ALBEDO = min(light, vec3(1.4)) * gain;
	ALPHA = 1.0;
}
