// The dead sky: no stars, no sun. A dome that travels with the camera and always lies behind
// everything. A mesh is used rather than a Sky resource so that no radiance map is rebuilt
// each frame while the vapour moves.

#include "res://src/world/materials/night_common.gdshaderinc"

// In front of the dome lies whatever air the scene has: rgb and share of the depth haze.
uniform vec4 haze = vec4(0.0);

const int GLOWS = 6;

uniform vec3 zenith : source_color = vec3(0.02, 0.02, 0.03);
uniform vec3 horizon : source_color = vec3(0.1, 0.1, 0.12);
uniform float vapour : hint_range(0.0, 1.0) = 0.5;
// xyzw = bearing, half width, height (radians), brightness
uniform vec4 glow_shape[GLOWS];
uniform vec4 glow_colour[GLOWS];
// xy = bearing and width in radians, z = brightness
uniform vec4 flare = vec4(0.0);
uniform vec3 flare_colour : source_color = vec3(1.0, 0.4, 0.2);

varying vec3 ray;

void vertex() {
	ray = VERTEX;
	vec3 world = INV_VIEW_MATRIX[3].xyz + VERTEX * 8000.0;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(world, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
	// Reversed depth: zero is infinitely far.
	POSITION.z = 0.0;
}

float ember_dome(float bearing, float up, vec4 shape) {
	float side = abs(mod(bearing - shape.x + PI, TAU) - PI) / max(shape.y, 0.001);
	float rise = max(up, 0.0) / max(shape.z, 0.001);
	return exp(-side * side * 1.4 - rise * 1.6) * shape.w;
}

void fragment() {
	vec3 dir = normalize(ray);
	float up = asin(clamp(dir.y, -1.0, 1.0));
	float bearing = atan(dir.x, -dir.z);
	float low = exp(-max(up, 0.0) * 3.6);
	vec3 colour = mix(zenith, horizon, low);

	// Vapour: broad slow sheets, flattened towards the horizon as cloud decks are.
	vec3 deck = vec3(dir.x, dir.y * 2.6, dir.z) / (0.35 + max(dir.y, 0.0));
	float drift = TIME * 0.004;
	float sheet = nv_fbm3(deck * 1.15 + vec3(drift, 0.0, drift * 0.6));
	float veil = nv_fbm3(deck * 2.7 + vec3(-drift * 1.7, sheet * 1.4, 0.0));
	float body = smoothstep(0.30, 0.72, sheet * 0.65 + veil * 0.35);
	colour *= mix(1.0, 0.45 + body * 1.25, vapour);

	for (int i = 0; i < GLOWS; i++) {
		if (glow_shape[i].w <= 0.0) {
			continue;
		}
		float near = ember_dome(bearing, up, glow_shape[i]);
		float breath = 0.86 + 0.14 * sin(TIME * 0.31 + float(i) * 2.4) * sin(TIME * 0.13 + float(i));
		colour += glow_colour[i].rgb * near * breath * mix(1.0, 0.35 + body * 1.1, vapour);
	}
	if (flare.z > 0.0) {
		float burst = ember_dome(bearing, up, vec4(flare.x, flare.y, 0.10, flare.z));
		colour += flare_colour * burst * (0.55 + body * 0.9);
	}
	// Below the horizon the dome is only seen through gaps; keep it at horizon value.
	colour += (nv_hash12(FRAGCOORD.xy + fract(TIME) * 61.0) - 0.5) * 0.0025;
	colour = max(colour, vec3(0.0));
	// The engine will lay the depth haze over this. Take it off beforehand, so that only the
	// lit, volumetric part of the air is seen against the sky.
	ALBEDO = (colour - haze.rgb * haze.a) / max(1.0 - haze.a, 0.05);
}
