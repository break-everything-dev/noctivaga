shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, depth_draw_never, shadows_disabled;
// The roof over the Country of Silence, a hundred miles down: a dark vault, and in it "seven
// moons set in a mighty circle, and lit by the Earth-Current". Goes in NightSky.dome_material.

#include "res://src/world/materials/night_common.gdshaderinc"

uniform vec3 zenith : source_color = vec3(0.10, 0.12, 0.17);
uniform vec3 horizon : source_color = vec3(0.50, 0.58, 0.68);
uniform vec3 moon : source_color = vec3(0.96, 0.95, 0.86);
uniform float moon_energy = 1.15;
// How many of the seven to hang. None by default: over the Dome they read as spare moons.
uniform int moons : hint_range(0, 7) = 0;
// The circle of moons: its middle, as a direction, and its half-angle in radians.
uniform vec3 circle_middle = vec3(0.0, 0.80, -0.60);
uniform float circle_reach = 0.62;
uniform float moon_size = 0.021;

varying vec3 ray;

void vertex() {
	ray = VERTEX;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(INV_VIEW_MATRIX[3].xyz + VERTEX * 100.0, 1.0);
	POSITION.z = 0.0;
}

void fragment() {
	vec3 dir = normalize(ray);
	float up = max(dir.y, 0.0);
	vec3 colour = mix(zenith, horizon, exp(-up * 4.2));
	// Ribs of the vault, only just there.
	float bearing = atan(dir.x, -dir.z);
	float rib = smoothstep(0.93, 1.0, cos(bearing * 24.0)) * smoothstep(0.05, 0.4, up) * (1.0 - smoothstep(0.75, 0.98, up));
	float ring = smoothstep(0.96, 1.0, cos(asin(clamp(dir.y, 0.0, 1.0)) * 30.0));
	colour *= 1.0 + (rib + ring * 0.6) * 0.035;
	colour *= mix(0.82, 1.15, nv_fbm3(dir * 3.0 + TIME * 0.004));

	vec3 middle = normalize(circle_middle);
	vec3 side = normalize(cross(middle, vec3(0.0, 1.0, 0.02)));
	vec3 over = cross(side, middle);
	for (int i = 0; i < moons; i++) {
		float turn = TAU * (float(i) + 0.5) / 7.0;
		vec3 at = normalize(middle * cos(circle_reach) + (side * cos(turn) + over * sin(turn)) * sin(circle_reach));
		float off = acos(clamp(dot(dir, at), -1.0, 1.0));
		float edge = max(fwidth(off), 0.0004);
		float disc = smoothstep(moon_size + edge, moon_size - edge, off);
		float shade = 0.80 + 0.20 * nv_fbm3(dir * 60.0 + float(i) * 9.0);
		colour = mix(colour, moon * moon_energy * shade * (0.75 + 0.25 * sqrt(max(1.0 - pow(off / moon_size, 2.0), 0.0))), disc);
		colour += moon * (exp(-off * 30.0) * 0.16 + exp(-off * 7.0) * 0.05) * (1.0 - disc);
	}
	ALBEDO = colour + (nv_hash12(FRAGCOORD.xy + fract(TIME) * 61.0) - 0.5) * 0.003;
}
