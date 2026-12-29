// The House of Silence: limewash, slate, timber, brick, and behind every pane the same room.
//
// Vertex green is the material, vertex alpha what the wall holds, vertex blue the width of a
// window cell (see build_house.py). Windows are not geometry: the eye's ray is followed through
// the pane into a room with a lit ceiling, a corner, an empty picture and a chair. Every other
// light in the Land flickers. These do not, and there is never anybody in the chair.

#include "res://src/world/materials/night_common.gdshaderinc"

global uniform vec4 nv_haze;

uniform vec3 lime : source_color = vec3(0.60, 0.555, 0.48);
uniform vec3 slate : source_color = vec3(0.115, 0.115, 0.13);
uniform vec3 timber : source_color = vec3(0.17, 0.15, 0.135);
uniform vec3 paint : source_color = vec3(0.72, 0.69, 0.62);
uniform vec3 brick : source_color = vec3(0.25, 0.205, 0.19);
uniform vec3 stone : source_color = vec3(0.50, 0.48, 0.44);
uniform vec3 leaf : source_color = vec3(0.27, 0.33, 0.19);
uniform vec3 warm : source_color = vec3(1.0, 0.67, 0.35);
uniform vec3 pale : source_color = vec3(0.90, 0.95, 1.0);
uniform float energy : hint_range(0.0, 20.0) = 1.7;
// Metres at which the warmth has gone out of the light, and between which the House itself goes.
uniform float white_from = 88.0;
uniform vec2 lost = vec2(104.0, 160.0);
// 0 is only a lit house. Towards 1 it has noticed someone, and its light grows a shade too kind.
uniform float regard : hint_range(0.0, 1.0) = 0.0;

varying vec3 local_pos;
varying vec3 local_normal;
varying vec3 local_ray;

// One cell, in metres of the lowest storey: 3 wide, 3.3 high, floor at -1.65.
const vec2 CELL = vec2(3.0, 3.3);
const vec2 PANE_MIDDLE = vec2(0.0, 0.10);
const vec2 PANE_HALF = vec2(0.60, 0.88);
const float REVEAL = 0.24;
const vec3 ROOM = vec3(1.42, 1.40, 3.5);

float box_mask(vec2 p, vec2 half_size, float soft) {
	vec2 edge = smoothstep(half_size + soft, half_size - soft, abs(p));
	return edge.x * edge.y;
}

// How bright the room is along a ray that enters it at q (on the pane) in direction d (z inward).
float room(vec2 q, vec3 d) {
	// Never quite level, but with its own sign: else the wall lies behind the eye and the light is endless.
	vec2 aside = vec2(d.x > 0.0 ? max(d.x, 1e-4) : min(d.x, -1e-4), d.y > 0.0 ? max(d.y, 1e-4) : min(d.y, -1e-4));
	vec3 far = vec3(((d.x > 0.0 ? ROOM.x : -ROOM.x) - q.x) / aside.x,
		((d.y > 0.0 ? ROOM.y : -1.65) - q.y) / aside.y, ROOM.z / max(d.z, 1e-4));
	float t = min(far.x, min(far.y, far.z));
	vec3 h = vec3(q, 0.0) + d * t;
	float light;
	// The lamp hangs unseen under the ceiling, in the same place in every room.
	float near_lamp = exp(-dot(h - vec3(0.0, ROOM.y, 1.7), h - vec3(0.0, ROOM.y, 1.7)) * 0.42);
	if (t == far.y) {
		light = d.y > 0.0 ? 0.80 + near_lamp * 1.15 : 0.16 + 0.10 * step(0.5, fract(h.x * 3.5));
	} else {
		light = 0.38 + near_lamp * 0.65;
		// Paper with a stripe in it, a rail, a skirting board.
		float across = t == far.z ? h.x : h.z;
		light *= 0.94 + 0.06 * step(0.5, fract(across * 5.0));
		light *= 1.0 - 0.35 * step(abs(h.y - 0.78), 0.025) - 0.45 * step(h.y, -1.48);
		if (t == far.z) {
			vec2 frame = abs(h.xy - vec2(-0.55, 0.12));
			light *= 1.0 - 0.72 * step(frame.x, 0.36) * step(frame.y, 0.27) + 0.42 * step(frame.x, 0.30) * step(frame.y, 0.21);
		}
	}
	vec3 rim = vec3(ROOM.x - abs(h.x), min(ROOM.y - h.y, h.y + 1.65), ROOM.z - h.z);
	float corner = t == far.x ? min(rim.y, rim.z) : (t == far.y ? min(rim.x, rim.z) : min(rim.x, rim.y));
	light *= 1.0 - 0.42 * exp(-max(corner, 0.0) * 5.0);
	// The chair, with its back half turned to the window.
	for (int leg = 0; leg < 2; leg++) {
		float at = leg == 0 ? 2.15 : 2.62;
		vec3 c = vec3(q, 0.0) + d * (at / max(d.z, 1e-4)) - vec3(0.50 + (leg == 0 ? 0.0 : 0.10), 0.0, 0.0);
		bool hit = c.y < -1.18 && c.y > -1.65 && abs(abs(c.x) - 0.21) < 0.025;
		if (leg == 0) {
			hit = hit || (abs(c.y + 1.19) < 0.035 && abs(c.x) < 0.25);
			bool back = c.y > -1.18 && c.y < -0.28 && abs(c.x) < 0.24;
			hit = hit || (back && (abs(c.x) > 0.19 || c.y > -0.42 || abs(c.x) < 0.035 || abs(abs(c.x) - 0.115) < 0.018));
		}
		if (hit && at / max(d.z, 1e-4) < t) {
			return 0.055;
		}
	}
	return light;
}

// rgb = light that leaves the window here, a = 1 where there is window at all.
vec4 window(vec2 uv, vec3 ray, float far) {
	vec2 p = (fract(uv) - 0.5) * CELL - PANE_MIDDLE;
	float grain = clamp(max(fwidth(uv.x) * CELL.x, fwidth(uv.y) * CELL.y), 0.004, 1.2);
	float open = box_mask(p, PANE_HALF, grain * 0.6);
	if (open <= 0.0) {
		return vec4(0.0);
	}
	float light = 0.80;
	if (far < 1.0) {
		vec3 d = normalize(ray);
		vec2 q = p + d.xy * (REVEAL / max(d.z, 1e-3));
		float seen;
		if (any(greaterThan(abs(q), PANE_HALF))) {
			seen = 0.34 + 0.25 * step(PANE_HALF.y, -q.y);
		} else {
			// Sashes: one bar down, a thick one across, thin ones between.
			float thin = max(grain, 0.004);
			float bars = smoothstep(0.022 + thin, 0.022 - thin, abs(q.x));
			bars = max(bars, smoothstep(0.036 + thin, 0.036 - thin, abs(q.y)));
			bars = max(bars, smoothstep(0.018 + thin, 0.018 - thin, abs(abs(q.y) - 0.44)));
			bars = max(bars, 1.0 - box_mask(q, PANE_HALF - 0.045, thin));
			seen = mix(room(q + PANE_MIDDLE, d), 0.10, bars);
		}
		light = mix(seen, light, far);
	}
	return vec4(vec3(light), open);
}

void shade(vec2 uv, vec4 mark, float eye, out vec3 colour, out vec3 glow, out float vanish) {
	float kind = mark.g;
	float holds = mark.a;
	float up = local_pos.y;
	float height = smoothstep(4.0, white_from, up);
	vec3 lamp = mix(warm, pale, height);
	lamp = mix(lamp, vec3(1.0, 0.86, 0.66), regard * 0.6 * (1.0 - height));
	float power = energy * mix(1.0, 0.72, height) * mix(1.0, 1.45, regard);
	glow = vec3(0.0);
	if (kind < 0.1) {
		// Limewash. No stain, no crack, no ivy: nothing has ever happened to it.
		colour = lime * mix(0.94, 1.04, nv_fbm2(local_pos.xy * 0.9 + local_pos.z)) * mix(vec3(1.0), vec3(1.06, 1.14, 1.28), height);
	} else if (kind < 0.3) {
		float far = clamp(max(fwidth(uv.x), fwidth(uv.y)) * 4.0, 0.0, 1.0);
		float course = uv.y / 0.26;
		vec2 one = vec2(uv.x / 0.22 + 0.5 * mod(floor(course), 2.0), course);
		colour = slate * mix(mix(0.7, 1.25, nv_hash12(floor(one))) * mix(0.55, 1.0, smoothstep(0.0, 0.25, fract(one.y))), 0.85, far);
	} else if (kind < 0.5) {
		// Painted by the door, bare and dark everywhere else.
		colour = mark.r > 0.45 ? paint : timber * mark.r;
	} else if (kind < 0.7) {
		float far = clamp(fwidth(uv.y) * 9.0, 0.0, 1.0);
		float row = uv.y / 0.085;
		vec2 one = vec2(uv.x / 0.23 + 0.5 * mod(floor(row), 2.0), row);
		colour = brick * mix(mix(0.75, 1.2, nv_hash12(floor(one))), 0.95, far);
	} else if (kind < 0.9) {
		colour = stone * mix(0.9, 1.05, nv_fbm2(local_pos.xz * 1.9 + local_pos.y));
	} else {
		colour = leaf * mix(0.45, 1.3, nv_noise3(local_pos * 21.0));
	}
	colour *= colour * mark.r;

	if (holds > 0.9) {
		vec3 normal = normalize(local_normal);
		vec3 along = normalize(cross(vec3(0.0, 1.0, 0.0), normal));
		vec3 ray = vec3(dot(local_ray, along), local_ray.y, -dot(local_ray, normal));
		float grain = max(fwidth(uv.x) * CELL.x, fwidth(uv.y) * CELL.y);
		vec4 pane = window(uv, ray, smoothstep(0.10, 0.34, grain));
		vec2 p = (fract(uv) - 0.5) * CELL - PANE_MIDDLE;
		float soft = clamp(grain, 0.004, 0.6);
		// A plain frame and a sill, and the wall round them a little lit by the room.
		float frame = box_mask(p - vec2(0.0, -0.03), PANE_HALF + vec2(0.10, 0.13), soft);
		colour = mix(colour, paint * paint * 0.62, frame * (1.0 - height * 0.5) * (1.0 - smoothstep(0.2, 0.6, grain)));
		vec2 off = max(abs(p) - PANE_HALF, 0.0);
		float spill = exp(-dot(off, off) * 7.0) * 0.050 + 0.012;
		glow = lamp * power * mix(spill, pane.r, pane.a);
		colour *= 1.0 - pane.a;
	} else if (holds > 0.5) {
		// The hall: brighter the farther in one looks, and not one thing in it.
		float within = clamp((9.6 - local_pos.z) / 8.0, 0.0, 1.0);
		glow = warm * power * mark.r * mix(0.55, 1.25, within);
		colour = vec3(0.0);
	} else if (holds > 0.1) {
		glow = warm * power * 0.10;
	}
	// Near black must stay near black over half a mile, or the outline is lost in the haze.
	float haze = (1.0 - exp(-eye / 2600.0)) * 0.5;
	colour *= 1.0 - haze;
	glow = glow * (1.0 - haze * 0.5) + nv_haze.rgb * haze;
	// The air up there does not move, so neither does the edge of what it hides.
	float still = nv_fbm3(local_pos * vec3(0.022, 0.034, 0.022) + 7.0);
	vanish = smoothstep(lost.x, lost.y, up + (still - 0.5) * 46.0);
}
