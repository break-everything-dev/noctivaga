shader_type spatial;
render_mode fog_disabled, shadows_disabled, diffuse_burley, specular_disabled;
// Walls of the two Redoubts: grey metal and lit windows by the hundred thousand.
//
// UV is in metres. Each window is a cell of a grid; when cells get smaller than a pixel the
// grid is swapped for one twice as coarse whose cells carry the average light and their own
// random brightness. So the rows stay sharp close by and melt, high up, into one glimmering fire
// without ever crawling.

#include "res://src/world/materials/night_common.gdshaderinc"
#include "res://src/world/monuments/vast.gdshaderinc"

global uniform vec4 nv_haze;

uniform vec3 metal : source_color = vec3(0.36, 0.37, 0.40);
uniform vec3 warm : source_color = vec3(1.0, 0.70, 0.38);
uniform vec3 pale : source_color = vec3(0.86, 0.90, 1.0);
// Metres between windows, along and up.
uniform vec2 pitch = vec2(17.0, 10.5);
uniform vec2 opening = vec2(0.36, 0.34);
uniform float first_window = 800.0;
uniform float top = 12900.0;
uniform float energy : hint_range(0.0, 40.0) = 11.0;
uniform float occupied : hint_range(0.0, 1.0) = 0.66;
uniform float haze_low : hint_range(0.0, 1.0) = 0.80;
uniform float haze_high : hint_range(0.0, 1.0) = 0.16;
// 1 all lit, 0 all out. In between, a front climbs from the foot to the peak.
uniform float lit : hint_range(0.0, 1.0) = 1.0;
uniform float beat : hint_range(0.0, 1.0) = 0.0;
// Extra trembling, for a failing current.
uniform float unsteady : hint_range(0.0, 1.0) = 0.0;

varying vec2 metres;
varying float face;

void vertex() {
	metres = UV;
	face = floor(COLOR.a * 4.0 + 0.5);
	POSITION = nv_vast_clip(PROJECTION_MATRIX, (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
}

// Light of the window grid at one level: 0 is single windows, each further level is twice as coarse.
vec4 windows(vec2 at, float level, vec2 footprint) {
	float size = exp2(level);
	vec2 cell = pitch * size;
	vec2 grid = at / cell;
	vec2 id = floor(grid);
	vec2 inside = abs(fract(grid) - 0.5) * 2.0;
	vec2 soft = clamp(footprint / cell * 1.6, vec2(0.02), vec2(1.0));
	vec2 open = mix(opening, vec2(0.50, 0.46), clamp(level * 0.5, 0.0, 1.0));
	vec2 edge = smoothstep(open + soft, open - soft, inside);
	float shape = edge.x * edge.y;
	vec3 seed = vec3(id, level * 7.0 + face * 31.0);
	float pick = nv_hash13(seed);
	float mood = nv_hash13(seed + 17.0);
	// Averages gather more windows, so fewer of them are wholly dark and none is wholly bright.
	float gathered = clamp(level * 0.34, 0.0, 1.0);
	float on = mix(step(pick, occupied), occupied * mix(0.12, 2.6, pick * pick * pick), gathered);
	// Coarse cells are drawn a little brighter than the true average: distance must not turn a
	// thousand sparks into a grey.
	float fill = mix(1.0, opening.x * opening.y / (0.50 * 0.46) * 1.7, gathered);
	// People pass before the light.
	float stir = 0.80 + 0.20 * sin(TIME * mix(0.4, 2.6, mood) + pick * 80.0);
	stir *= mix(1.0, step(0.25, fract(pick * 13.0 + TIME * 0.11 * mood)), 0.10);
	return vec4(vec3(mix(0.35, 1.0, mood)) * on * fill * stir * shape, mood);
}

void fragment() {
	vec2 footprint = max(fwidth(metres), vec2(0.01));
	float level = max(log2(max(footprint.x / pitch.x, footprint.y / pitch.y) * 1.45), 0.0);
	float whole = floor(level);
	vec4 near = windows(metres, whole, footprint);
	vec4 far = windows(metres, whole + 1.0, footprint);
	float light = mix(near.r, far.r, level - whole);
	float tone = mix(near.a, far.a, level - whole);
	float up = metres.y / top;

	// Cities: bands of a dozen floors with dark decks between them.
	float floors = metres.y / (pitch.y * 13.0);
	float deck = abs(fract(floors) - 0.5) * 2.0;
	float deck_soft = clamp(footprint.y / (pitch.y * 13.0) * 2.0, 0.02, 1.0);
	float city = mix(smoothstep(0.93 + deck_soft, 0.93 - deck_soft, deck), 0.93, clamp(deck_soft * 1.6 - 0.4, 0.0, 1.0));
	// Some quarters sleep while others wake.
	float quarter = nv_noise2(vec2(metres.x / 300.0 + face * 9.0, floor(floors) * 0.71)) * 0.65
		+ nv_hash12(vec2(floor(metres.x / (pitch.x * 12.0)) + face * 17.0, floor(floors))) * 0.35;
	float district = mix(0.10, 1.75, smoothstep(0.22, 0.85, quarter));
	light *= city * district * COLOR.b * step(first_window, metres.y);
	// Every sixth city has one row of far greater windows.
	float great = step(0.83, fract(floor(floors) / 6.0 + 0.01)) * smoothstep(0.16, 0.10, abs(fract(floors) - 0.5));
	light *= 1.0 + great * 1.6;
	// Near the peak the windows crowd into a single glimmering fire.
	light *= mix(1.0, 2.3, smoothstep(0.45, 0.95, up));

	// The lights go out in a wave that climbs, ragged, each city flickering as it goes.
	float jitter = (nv_hash12(vec2(floor(floors), floor(metres.x / 210.0) + face * 40.0)) - 0.5) * 0.10;
	float front = (1.0 - lit) * 1.16 - 0.05;
	float height = clamp(up + jitter, 0.0, 1.05);
	float alive = smoothstep(front - 0.004, front + 0.004, height);
	float gutter = smoothstep(front + 0.09, front, height) * step(0.001, 1.0 - lit);
	alive *= mix(1.0, step(0.45, nv_hash12(vec2(floor(TIME * 13.0), floor(floors)))), gutter);
	alive *= 1.0 - unsteady * 0.75 * nv_noise2(vec2(TIME * 7.0, floor(floors) * 0.3));

	vec3 colour = mix(warm, pale, smoothstep(0.72, 0.98, tone) * 0.8);
	vec3 glow = colour * light * alive * energy * (1.0 + beat * 1.5);

	// Metal: plates a hundred metres across, streaked, with a lamp-line under every ledge.
	vec2 plate = metres / vec2(118.0, 74.0);
	vec2 seam = abs(fract(plate) - 0.5) * 2.0;
	vec2 seam_soft = clamp(footprint / vec2(118.0, 74.0) * 3.0, 0.01, 1.0);
	float seams = max(smoothstep(0.985 - seam_soft.x, 1.0, seam.x) * (1.0 - seam_soft.x), smoothstep(0.985 - seam_soft.y, 1.0, seam.y) * (1.0 - seam_soft.y));
	float worn = nv_hash12(floor(plate) + face * 11.0);
	float streak = nv_noise2(vec2(metres.x / 23.0, metres.y / 900.0));
	vec3 base = metal * mix(0.72, 1.12, worn) * mix(0.8, 1.1, streak) * (1.0 - seams * 0.4) * COLOR.r;
	// The windows light the metal round them; from below the whole wall is softly aglow.
	float spill = COLOR.b * alive * step(first_window * 0.6, metres.y) * mix(0.03, 0.075, up);
	glow += warm * base * spill * energy * (0.6 + beat * 0.8);

	float haze = mix(haze_low, haze_high, smoothstep(0.0, 0.42, up));
	ALBEDO = base * (1.0 - haze);
	EMISSION = glow * (1.0 - haze * 0.55) + nv_haze.rgb * haze * mix(1.0, 0.45, smoothstep(0.0, 0.8, up));
	ROUGHNESS = 0.7;
	AO = COLOR.r;
}
