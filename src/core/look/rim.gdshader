shader_type spatial;
render_mode blend_add, depth_draw_never, ambient_light_disabled, specular_disabled, fog_disabled;
// Light from behind that catches on the edge of a body: on hair most, on skin and cloth a little.
// Lies over the whole mesh as an extra, added layer (see character_import.gd). UV2.x says how strongly
// a surface catches it; bodies without a second UV set get none.

// Brightness against a light that shines on the body with the same strength from the front.
uniform float strength : hint_range(0.0, 2.0) = 0.7;
// How narrow the edge is. A small figure far away needs a wider one to be seen at all.
uniform float narrow : hint_range(1.0, 8.0) = 3.2;
// The brightest that the sun may make it, and any one fire or lamp. In the Night Land it must stay quiet:
// there a body beside a fire shows by its dark side.
uniform float limit_sun = 1.6;
uniform float limit_fire = 0.35;
// Beyond this distance, in metres, it fades away.
uniform float far = 60.0;
// The body must not hide the light from its own edge: shadows are looked up a little outside of it.
const float OUTWARD = 0.07;
const float BEYOND = 0.32;

varying float catches;
varying float edge;

void vertex() {
	catches = UV2.x * strength;
}

void fragment() {
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	edge = catches * pow(1.0 - facing, narrow) * (1.0 - smoothstep(far * 0.6, far, -VERTEX.z));
	if (edge < 0.004) {
		discard;
	}
	ALBEDO = vec3(1.0);
	ROUGHNESS = 1.0;
	LIGHT_VERTEX = VERTEX + NORMAL * OUTWARD - VIEW * BEYOND;
}

void light() {
	// 0 for a light beside or before the body, 1 for one straight behind it.
	float behind = smoothstep(0.0, 0.8, -dot(LIGHT, VIEW));
	// The edge that is turned towards the light catches more of it.
	float turned = smoothstep(-0.75, 0.35, dot(NORMAL, LIGHT));
	vec3 light = LIGHT_COLOR * ATTENUATION / PI;
	float brightest = max(max(light.r, light.g), max(light.b, 0.0001));
	float limit = LIGHT_IS_DIRECTIONAL ? limit_sun : limit_fire;
	DIFFUSE_LIGHT += light * min(1.0, limit / brightest) * edge * behind * turned;
}
