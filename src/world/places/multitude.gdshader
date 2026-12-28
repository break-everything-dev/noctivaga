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

varying float seed;
varying float lamp;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	seed = nv_hash12(origin.xz * 2.3);
	lamp = COLOR.a;
	float up = max(VERTEX.y, 0.0);
	float wave = sin(TIME * 0.9 - origin.x * 0.05 - origin.z * 0.03 + seed * 0.8);
	VERTEX.x += (sin(TIME * (0.5 + seed * 0.4) + seed * 40.0) * 0.018 + wave * 0.03 * swell) * up;
	VERTEX.y *= mix(0.88, 1.08, seed);
	VERTEX += vec3(0.0, 0.10 + wave * 0.06, 0.0) * lamp * swell;
	// Far lamps would fall below a pixel: let them grow just enough to stay a point.
	float away = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	vec3 heart = vec3(0.0, 1.22, 0.26);
	VERTEX = mix(VERTEX, heart + (VERTEX - heart) * max(1.0, away / 55.0), lamp);
}

void fragment() {
	float shade = mix(0.45, 1.3, nv_hash12(vec2(seed * 91.0, 3.0)));
	// Undyed greys and blues, here and there white or a deep colour.
	vec3 tone = seed > 0.93 ? vec3(2.0, 1.95, 1.85) : (seed > 0.86 ? vec3(0.55, 0.30, 0.30) : mix(vec3(0.85, 0.95, 1.15), vec3(1.05, 1.0, 0.95), seed));
	ALBEDO = mix(cloth * cloth * shade * tone, vec3(0.0), lamp) * COLOR.r;
	float burning = step(1.0 - lamps, seed * 0.98 + 0.01);
	float quiver = 0.86 + 0.14 * sin(TIME * (5.0 + seed * 5.0) + seed * 70.0);
	// The lamp warms the face and hands that hold it.
	EMISSION = light * energy * lamp * burning * quiver * (0.8 + swell * 0.7) + light * COLOR.g * COLOR.g * 0.020 * burning * quiver;
	ROUGHNESS = 1.0;
}
