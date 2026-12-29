shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, depth_draw_never, shadows_disabled;
// The last sky that had a sun in it. nv_age swells and reddens the sun, drags the light down
// through ember to nothing, and leaves the sky of the Night Land behind.

#include "res://src/world/materials/night_common.gdshaderinc"
#include "res://src/world/meadow/meadow_common.gdshaderinc"

uniform vec3 sun_direction = vec3(0.4, 0.14, -0.9);
uniform vec3 night_zenith : source_color = vec3(0.045, 0.05, 0.065);
uniform vec3 night_horizon : source_color = vec3(0.42, 0.44, 0.50);
// What is left of the light in the end.
uniform float left = 1.0;

varying vec3 ray;

void vertex() {
	ray = VERTEX;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(INV_VIEW_MATRIX[3].xyz + VERTEX * 100.0, 1.0);
	POSITION.z = 0.0;
}

void fragment() {
	vec3 dir = normalize(ray);
	float up = max(dir.y, 0.0);
	vec3 sun = normalize(sun_direction);
	float toward = max(dot(dir, sun), 0.0);
	float red = smoothstep(0.0, 0.45, nv_age);
	float ember = smoothstep(0.35, 0.75, nv_age);
	float dead = smoothstep(0.68, 0.96, nv_age);

	vec3 high = mix(vec3(0.20, 0.36, 0.62), vec3(0.20, 0.13, 0.19), red);
	vec3 low = mix(vec3(1.05, 0.74, 0.40), vec3(0.95, 0.24, 0.07), red);
	high = mix(high, vec3(0.035, 0.018, 0.018), ember);
	low = mix(low, vec3(0.26, 0.045, 0.012), ember);
	vec3 sky = mix(low, high, pow(up, mix(0.42, 0.62, red)));
	sky += low * pow(toward, 5.0) * mix(0.55, 0.35, ember);
	sky += low * pow(toward, 60.0) * mix(1.4, 0.4, ember);

	// Thin high cloud, lit from beneath near the sun.
	vec2 deck = dir.xz / (0.16 + up);
	float wisps = nv_fbm2(deck * vec2(0.9, 2.3) + vec2(TIME * 0.006, 3.0));
	float cloud = smoothstep(0.42, 0.78, wisps) * smoothstep(0.02, 0.22, up) * 0.75;
	vec3 lit = mix(vec3(1.5, 1.05, 0.68), vec3(1.15, 0.26, 0.10), red) * mix(0.55, 1.5, pow(toward, 2.0));
	sky = mix(sky, lit * mix(1.0, 0.22, ember), cloud * 0.6);

	// The sun: gold and too bright to have an edge, then a red coal that can be looked at.
	float size = mix(0.021, 0.075, smoothstep(0.1, 0.72, nv_age));
	float off = acos(clamp(dot(dir, sun), -1.0, 1.0)) / size;
	float disc = smoothstep(1.02, mix(0.90, 0.985, red), off);
	float limb = sqrt(max(1.0 - off * off, 0.0));
	vec3 skin = dir * 46.0;
	float crust = smoothstep(0.35, 0.65, nv_fbm3(skin + vec3(TIME * 0.02)));
	vec3 gold = vec3(24.0, 17.0, 9.0);
	vec3 coal = mix(vec3(3.4, 0.42, 0.06), vec3(0.35, 0.03, 0.01), crust * ember) * mix(0.45, 1.0, limb);
	vec3 body = mix(gold, vec3(9.0, 1.9, 0.35) * mix(0.6, 1.0, limb), smoothstep(0.0, 0.32, nv_age));
	body = mix(body, coal, smoothstep(0.30, 0.62, nv_age)) * (1.0 - smoothstep(0.80, 0.93, nv_age));
	sky = mix(sky, body, disc);

	vec3 night = mix(night_zenith, night_horizon, exp(-up * 3.6));
	float sheet = nv_fbm3(vec3(dir.x, dir.y * 2.6, dir.z) / (0.35 + up) * 1.15);
	night *= mix(0.6, 1.3, smoothstep(0.3, 0.72, sheet));
	sky = mix(sky, night, dead * (1.0 - disc * (1.0 - smoothstep(0.86, 0.95, nv_age))));
	ALBEDO = sky * left + (nv_hash12(FRAGCOORD.xy + fract(TIME) * 61.0) - 0.5) * 0.004;
}
