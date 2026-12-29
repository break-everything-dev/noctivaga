shader_type spatial;
render_mode diffuse_lambert_wrap, specular_disabled, cull_disabled;
// Countless people, each a small dark shape with one small light held before it. They breathe,
// they shift their weight, and when they sing (swell) the lights lift together.

#include "res://src/world/materials/night_common.gdshaderinc"

uniform vec3 cloth : source_color = vec3(0.42, 0.44, 0.49);
uniform vec3 light : source_color = vec3(1.0, 0.80, 0.50);
uniform float energy = 4.0;
uniform float swell : hint_range(0.0, 1.0) = 0.0;
// 1 every lamp burns; towards 0 they are lowered and covered, the near ones last.
uniform float lamps : hint_range(0.0, 1.0) = 1.0;
// A wave of lifted lights that runs across the land: where it is now, on the z axis of the world.
uniform float crest = 100000.0;
// Farther along -z than this nobody is left, once the wave has gone by.
uniform float nobody_beyond = -100000.0;

varying float seed;
varying float lamp;
varying float lifted;
varying vec3 local_pos;
varying vec3 local_normal;

// Where each of them holds the light, before the breast.
const vec3 HEART = vec3(0.0, 1.22, 0.26);

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	seed = nv_hash12(origin.xz * 2.3);
	lamp = COLOR.a;
	local_pos = VERTEX;
	local_normal = NORMAL;
	float up = max(VERTEX.y, 0.0);
	float wave = sin(TIME * 0.9 - origin.x * 0.05 - origin.z * 0.03 + seed * 0.8);
	VERTEX.x += (sin(TIME * (0.5 + seed * 0.4) + seed * 40.0) * 0.018 + wave * 0.03 * swell) * up;
	VERTEX.y *= mix(0.88, 1.08, seed);
	VERTEX += vec3(0.0, 0.10 + wave * 0.06, 0.0) * lamp * swell;
	float behind = (origin.z + abs(origin.x) * 0.3 - crest + (seed - 0.5) * 12.0) / 30.0;
	lifted = exp(-behind * behind);
	VERTEX.y += lifted * 0.75 * lamp;
	// Far lamps would fall below a pixel: let them grow just enough to stay a point.
	float away = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	VERTEX = mix(VERTEX, HEART + (VERTEX - HEART) * max(1.0, away / 60.0) * (1.0 + lifted * 0.6), lamp);
	float gone = step(origin.z, nobody_beyond + (seed - 0.5) * 14.0) * smoothstep(1.0, 1.9, behind);
	VERTEX *= 1.0 - gone;
}

void fragment() {
	bool skin = COLOR.b > 0.8 && local_normal.z > -0.35;
	float shade = mix(0.45, 1.3, nv_hash12(vec2(seed * 91.0, 3.0)));
	// Undyed greys and soft blues; here and there white, or one deep colour.
	vec3 dyed = seed > 0.93 ? vec3(1.9, 1.8, 1.6) : (seed > 0.86 ? vec3(0.70, 0.34, 0.30) : mix(vec3(0.85, 0.92, 1.08), vec3(1.08, 1.0, 0.90), seed));
	vec3 garment = cloth * cloth * shade * dyed;
	vec3 face = mix(vec3(0.17, 0.09, 0.055), vec3(0.60, 0.42, 0.31), nv_hash12(vec2(seed * 37.0, 8.0)));
	vec3 hair = mix(vec3(0.02, 0.016, 0.013), vec3(0.16, 0.13, 0.11), nv_hash12(vec2(seed * 53.0, 2.0)));
	vec3 colour = COLOR.b > 0.8 ? (skin ? face : hair) : garment;
	float burning = step(1.0 - lamps, seed * 0.98 + 0.01);
	float quiver = 0.86 + 0.14 * sin(TIME * (5.0 + seed * 5.0) + seed * 70.0);
	// The light falls on the hands, the breast, and upward on the face that looks at the road.
	vec3 to_lamp = HEART - local_pos;
	float reach = dot(to_lamp, to_lamp);
	float falls = max(dot(normalize(local_normal), normalize(to_lamp)) * 0.75 + 0.25, 0.0) / (reach * 9.0 + 0.35);
	ALBEDO = mix(colour, vec3(0.0), lamp) * COLOR.r;
	EMISSION = light * energy * lamp * burning * quiver * (0.9 + swell * 0.7 + lifted * 2.6)
		+ colour * light * falls * (1.0 - lamp) * burning * quiver * (1.0 + swell * 0.6 + lifted * 1.4);
	ROUGHNESS = 1.0;
}
