shader_type spatial;
render_mode fog_disabled, shadows_disabled, diffuse_burley, specular_disabled, depth_draw_always;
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
uniform vec2 pitch = vec2(5.6, 4.6);
uniform vec2 opening = vec2(0.34, 0.40);
// The book has them begin half a mile up. A man who walks level towards the Gate would then
// never see one: from the Circle the top of his view is 600 m up the wall.
uniform float first_window = 170.0;
uniform float top = 12900.0;
uniform float energy : hint_range(0.0, 40.0) = 5.0;
// Metres of one city: a dozen floors, a dark deck, and a terrace with its line of lamps.
uniform float city_height = 168.0;
// Warm haze that so many lights make in the air before the wall, thickest half way up.
uniform vec3 gold : source_color = vec3(0.90, 0.77, 0.58);
uniform float gold_amount : hint_range(0.0, 1.0) = 0.42;
// Above this share of the height the mountain is lost in the dark, and only the star is left.
uniform float lost_from : hint_range(0.0, 1.0) = 0.54;
// The Great Gate stands in the middle of the northern face. 0 for a building without one.
uniform float terrace_light : hint_range(0.0, 1.0) = 0.10;
uniform float gate : hint_range(0.0, 1.0) = 1.0;
uniform float vapour : hint_range(0.0, 1.0) = 0.75;
uniform float occupied : hint_range(0.0, 1.0) = 0.66;
uniform float haze_low : hint_range(0.0, 1.0) = 0.64;
uniform float haze_high : hint_range(0.0, 1.0) = 0.16;
// 1 all lit, 0 all out. In between, a front climbs from the foot to the peak.
uniform float lit : hint_range(0.0, 1.0) = 1.0;
uniform float beat : hint_range(0.0, 1.0) = 0.0;
// Above 1 the dark lingers over the lowest cities, the ones seen from the ground.
uniform float linger : hint_range(1.0, 4.0) = 3.0;
// 1 while the lights come back: not as a wave, but window by window.
uniform float returning : hint_range(0.0, 1.0) = 0.0;
// Extra trembling, for a failing current.
uniform float unsteady : hint_range(0.0, 1.0) = 0.0;

// Where the Great Gate stands, from the middle of the base.
const float GATE_PLANE = -4373.0;

varying vec2 metres;
varying float face;
varying vec3 local_pos;

void vertex() {
	metres = UV;
	local_pos = VERTEX;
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
	// Each household has its own moment to light the lamp again.
	float home = nv_hash13(seed + 41.0);
	float kindled = mix(step(home, lit * 1.001), clamp(lit * 1.4 - home * 0.4, 0.0, 1.0), gathered);
	on *= mix(1.0, kindled, returning);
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

	// Cities, one above the other, each with a dark deck and a terrace; every one its own habits.
	float floors = metres.y / city_height;
	float in_city = fract(floors);
	float deck_soft = clamp(footprint.y / city_height * 1.5, 0.004, 0.5);
	float city = smoothstep(0.10 - deck_soft, 0.10 + deck_soft, in_city) * smoothstep(1.0 + deck_soft, 0.93 - deck_soft, in_city);
	// Floors come in fours, so that rows can be told apart.
	float rows = metres.y / (pitch.y * 4.0);
	float row_soft = clamp(footprint.y / (pitch.y * 4.0) * 1.6, 0.0, 1.0);
	city *= mix(step(0.22, fract(rows)), 0.78, row_soft);
	// Pilasters, no two bays alike: something to measure the wall by that is not a grid.
	float story = floor(floors);
	float pushed = metres.x + (nv_noise2(vec2(metres.x / 140.0, story * 3.1)) - 0.5) * 70.0;
	float bay_id = floor(pushed / 58.0);
	float bay = abs(fract(pushed / 58.0) - 0.5) * 2.0;
	float narrow = mix(0.03, 0.42, pow(nv_hash12(vec2(bay_id, story + face * 40.0)), 2.2));
	float bay_soft = clamp(footprint.x / 58.0 * 2.0, 0.01, 1.0);
	float pier = smoothstep(1.0 - narrow - bay_soft, 1.0 - narrow + bay_soft, bay) * (1.0 - bay_soft * 0.6);
	city *= 1.0 - pier;
	float quarter = nv_noise2(vec2(metres.x / 260.0 + face * 9.0, floor(floors) * 1.71)) * 0.6
		+ nv_hash12(vec2(floor(metres.x / 46.0) + face * 17.0, floor(rows / 3.0))) * 0.4;
	float district = mix(0.05, 1.5, smoothstep(0.30, 0.80, quarter));
	// One great quarter has gone dark, nobody remembers when; and one shaft burns brighter.
	float ruin = nv_noise2(vec2(metres.x / 1100.0 + face * 13.0 + 3.7, metres.y / 1500.0 + 1.3));
	district *= mix(1.0, 0.10, smoothstep(0.66, 0.76, ruin + (quarter - 0.5) * 0.18));
	float shaft_at = 640.0 + face * 310.0;
	float shaft = smoothstep(46.0 + footprint.x, 40.0 - footprint.x, abs(metres.x - shaft_at)) * smoothstep(1500.0, 1700.0, metres.y);
	district = max(district, shaft * 2.4);
	pier *= 1.0 - shaft;
	// The lowest cities are the oldest, and half dark: the light has no hard lower edge.
	float lowest = smoothstep(first_window, first_window * 2.1, metres.y + (quarter - 0.5) * first_window * 1.2);
	light *= city * district * COLOR.b * step(first_window, metres.y) * mix(0.12, 1.0, lowest);
	// A terrace runs along the foot of each city, with lamps too small to part.
	float terrace_at = in_city * city_height - 9.0;
	float terrace_soft = max(footprint.y, 2.0);
	float terrace = exp(-pow(terrace_at / terrace_soft, 2.0)) * 2.0 / terrace_soft;
	terrace *= lowest * step(first_window * 0.9, metres.y) * mix(0.3, 1.0, nv_noise2(vec2(metres.x / 90.0, floor(floors))));

	// The lights go out in a wave that climbs, ragged, each city flickering as it goes.
	float jitter = (nv_hash12(vec2(floor(floors), floor(metres.x / 184.0) + face * 40.0)) - 0.5) * mix(0.07, 0.07 * clamp(up * 5.0 + 0.10, 0.0, 1.0), step(1.5, linger));
	float gone = 1.0 - lit;
	float front = linger > 1.5 ? pow(gone, linger) * 1.14 - 0.004 : gone * 1.16 - 0.05;
	float guttering = linger > 1.5 ? mix(0.012, 0.09, smoothstep(0.0, 0.3, front)) : 0.09;
	float height = clamp(up + jitter, 0.0, 1.05);
	float alive = smoothstep(front - 0.004, front + 0.004, height);
	float gutter = smoothstep(front + guttering, front, height) * step(0.001, 1.0 - lit);
	alive *= mix(1.0, step(0.45, nv_hash12(vec2(floor(TIME * 13.0), floor(floors)))), gutter);
	alive = mix(alive, smoothstep(0.0, 1.0, lit), returning);
	alive *= 1.0 - unsteady * 0.75 * nv_noise2(vec2(TIME * 7.0, floor(floors) * 0.3));

	vec3 colour = mix(warm, pale, smoothstep(0.72, 0.98, tone) * 0.8);
	float shown = mix(alive, 1.0, returning);
	// The nearest cities are the ones that greet him: theirs burn a little brighter.
	light *= mix(1.0 + gate * 0.9, 1.0, smoothstep(0.04, 0.22, up));
	vec3 glow = colour * (light * shown + terrace * terrace_light * alive) * energy * (1.0 + beat * 2.6);

	// Metal: plates a hundred metres across, streaked, with a lamp-line under every ledge.
	vec2 plate = metres / vec2(118.0, 74.0);
	vec2 seam = abs(fract(plate) - 0.5) * 2.0;
	vec2 seam_soft = clamp(footprint / vec2(118.0, 74.0) * 3.0, 0.01, 1.0);
	float seams = max(smoothstep(0.985 - seam_soft.x, 1.0, seam.x) * (1.0 - seam_soft.x), smoothstep(0.985 - seam_soft.y, 1.0, seam.y) * (1.0 - seam_soft.y));
	float worn = nv_hash12(floor(plate) + face * 11.0);
	float streak = nv_noise2(vec2(metres.x / 23.0, metres.y / 900.0));
	vec3 base = metal * metal * mix(0.72, 1.12, worn) * mix(0.8, 1.1, streak) * (1.0 - seams * 0.3) * COLOR.r;
	base *= 1.0 + pier * 0.9;
	base *= mix(0.55, 1.0, smoothstep(0.0, 0.16, in_city));

	// The lowest mile has no windows. It is laid in courses of metal as high as cathedrals.
	float low = 1.0 - smoothstep(first_window * 0.95, first_window * 1.1, metres.y);
	float course_at = metres.y / 61.0;
	float shift = nv_hash12(vec2(floor(course_at), face)) * 200.0;
	vec2 block = vec2((metres.x + shift) / 173.0, course_at);
	vec2 rim_at = abs(fract(block) - 0.5) * 2.0;
	vec2 rim_soft = clamp(footprint / vec2(173.0, 61.0) * 2.0, 0.004, 0.6);
	float rim = max(smoothstep(0.975 - rim_soft.x, 0.99, rim_at.x), smoothstep(0.93 - rim_soft.y, 0.97, rim_at.y));
	float plinth = mix(0.62, 1.45, nv_hash12(floor(block) + face * 7.0)) * mix(0.75, 1.2, streak);
	base *= mix(1.0, plinth * 1.7 * (1.0 - rim * 0.72), low);
	// Each course catches a little light along its upper edge.
	base += metal * metal * low * smoothstep(0.80, 0.93, fract(course_at)) * (1.0 - rim) * 0.55;
	// Red beacons on the buttresses, slow as breath.
	vec2 mark = vec2(metres.x / 690.0, metres.y / 130.0);
	vec2 mark_id = floor(mark);
	vec2 mark_off = (fract(mark) - 0.5 - (nv_hash22(mark_id + face * 3.0) - 0.5) * 0.5) * vec2(690.0, 130.0);
	float mark_size = max(5.0, max(footprint.x, footprint.y) * 0.9);
	float beacon = exp(-dot(mark_off, mark_off) / (mark_size * mark_size)) * step(0.62, nv_hash12(mark_id + 5.0));
	beacon *= gate * step(1.0, mark_id.y) * (1.0 - step(390.0, metres.y));
	glow += vec3(1.0, 0.10, 0.04) * beacon * (0.55 + 0.45 * sin(TIME * 0.9 + mark_id.x * 2.1)) * 5.0 * max(lit, 0.25);
	// The Great Gate: a slit as tall as a hill, and a hair of light where the leaves meet.
	float northern = gate * (1.0 - step(0.5, face)) * step(metres.y, 420.0);
	// The walls before it stand in steps, hundreds of metres one behind the other. Painted on each of
	// them, the slit would look broken from the side; so it is seen on one plane, wherever one stands.
	vec3 eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	float reach = (GATE_PLANE - eye.z) / max(abs(local_pos.z - eye.z), 1.0);
	float gate_edge = abs(eye.x + (local_pos.x - eye.x) * abs(reach));
	float mouth = smoothstep(27.0 + footprint.x, 24.0 - footprint.x, gate_edge) * smoothstep(332.0, 326.0, metres.y) * northern;
	float hair_width = max(1.6, footprint.x * 0.8);
	float hair = exp(-pow(gate_edge / hair_width, 2.0)) * smoothstep(318.0, 300.0, metres.y) * northern;
	base *= 1.0 - mouth * 0.93;
	glow = mix(glow, warm * hair * 6.0 * lit, max(mouth, hair));

	// The air before the wall. Vapour hangs across the flanks in long banks and drifts along
	// them; the light of a million rooms turns it gold where it is thin.
	float bank = nv_fbm2(vec2(metres.x / 2100.0 + face * 5.0 + TIME * 0.0016, metres.y / 760.0 - TIME * 0.0005));
	float shred = nv_fbm2(vec2(metres.x / 520.0 - TIME * 0.004, metres.y / 240.0) + bank * 1.5);
	float veil = smoothstep(0.40, 0.62, bank * 0.72 + shred * 0.28) * vapour * smoothstep(-0.02, 0.10, up);
	float haze = mix(haze_low, haze_high, smoothstep(0.0, 0.30, up));
	// Down here the vapour comes and goes in rags, so the courses show and are lost again.
	haze *= mix(1.0, 0.86 + 0.30 * smoothstep(0.30, 0.66, shred), low);
	haze = max(haze, veil * 0.82);
	haze *= 1.0 - max(hair, beacon * 0.8) * 0.7;
	float lit_air = alive * COLOR.b * smoothstep(0.03, 0.34, up) * gold_amount;
	vec3 air = nv_haze.rgb * mix(1.0, 0.42, smoothstep(0.0, 0.5, up)) * mix(0.55, 1.0, max(lit, 0.0));
	air += gold * 0.62 * smoothstep(0.03, 0.40, up) * alive * gold_amount * (0.45 + veil * 0.8) * (1.0 + beat * 0.7);
	// The upper third goes into gold, then into cloud, then into the night: the peak is guessed.
	float cloud = (bank - 0.5) * 0.75 + (shred - 0.5) * 0.35;
	float gilded = smoothstep(lost_from - 0.22, lost_from + 0.16, up + cloud * 0.6);
	air = mix(air, gold * 0.30 * (1.0 - smoothstep(0.50, 0.86, up)) * alive * (0.75 + shred * 0.6) * (1.0 + beat * 0.7) + nv_haze.rgb * 0.35, gilded);
	haze = max(haze, gilded * 0.88);
	ALBEDO = base * (1.0 - haze);
	EMISSION = glow * (1.0 - haze * 0.80) + base * lit_air * warm * 0.5 + air * haze;
	ALPHA = 1.0 - smoothstep(lost_from - 0.06, lost_from + 0.36, up + cloud * 0.8);
	// What cannot be seen must not hide the star that stands behind it.
	if (ALPHA < 0.03) {
		discard;
	}
	ROUGHNESS = 0.7;
	AO = COLOR.r;
}
