shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, shadows_disabled;
// The roof of the Underground Fields: grey metal a quarter of a mile up, ribbed like a hull, and
// before it so much lit air that it is an evening. The light stands where the sun stood in the
// first meadow: one great lamp of many panes, made by people who had read about it.

#include "res://src/world/materials/night_common.gdshaderinc"
#include "res://src/world/monuments/vast.gdshaderinc"

uniform vec3 sun_direction = vec3(0.22, 0.16, -0.96);
uniform vec3 metal : source_color = vec3(0.50, 0.49, 0.47);
uniform vec3 lamp : source_color = vec3(1.0, 0.86, 0.62);
uniform vec3 low : source_color = vec3(1.0, 0.86, 0.66);
uniform vec3 high : source_color = vec3(0.82, 0.79, 0.80);
// How far up the ribs and the lamps between them begin to be seen.
uniform float clear_from : hint_range(0.0, 1.0) = 0.30;
uniform float lamp_energy = 0.55;
// Half the width of the great lamp, in radians, and the size of its panes.
uniform float width = 0.030;
uniform float pane = 0.0085;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	POSITION = nv_vast_clip(PROJECTION_MATRIX, (VIEW_MATRIX * vec4(world_pos, 1.0)).xyz);
}

// Distance to the edge of the nearest pane in a honeycomb of size 1.
float honeycomb(vec2 p) {
	vec2 s = vec2(1.0, 1.7320508);
	vec2 a = mod(p, s) - s * 0.5;
	vec2 b = mod(p - s * 0.5, s) - s * 0.5;
	vec2 c = abs(dot(a, a) < dot(b, b) ? a : b);
	return 0.5 - max(dot(c, normalize(s)), c.x);
}

void fragment() {
	vec2 at = world_pos.xz;
	vec3 dir = normalize(world_pos - INV_VIEW_MATRIX[3].xyz);
	vec3 sun = normalize(sun_direction);
	float up = max(dir.y, 0.0);
	float toward = max(dot(dir, sun), 0.0);
	float grain = max(max(fwidth(at.x), fwidth(at.y)), 0.01);

	vec3 warm = low * low * 1.15;
	vec3 colour = mix(warm, high * high * 0.75, pow(up, 0.46));
	colour += warm * pow(toward, 5.0) * 0.50;
	colour += warm * pow(toward, 60.0) * 1.3;

	// Ribs and plates, lost in the bright air until one looks well up.
	float rib_at = abs(fract(at.y / 210.0) - 0.5) * 210.0;
	float rib = smoothstep(90.0 - grain, 97.0 + grain, rib_at);
	float beam = smoothstep(57.0 - grain, 61.0 + grain, abs(fract(at.x / 126.0) - 0.5) * 126.0);
	float plate = nv_hash12(floor(at / vec2(21.0, 35.0)));
	float bones = mix(0.92, 1.06, plate) * (1.0 - max(rib, beam * 0.5) * 0.34);
	float seen = smoothstep(clear_from, clear_from + 0.45, up);
	colour *= mix(1.0, bones, seen);
	// Small lamps between the ribs, soft, for those who lie on their backs.
	vec2 cell = (fract(at / vec2(252.0, 210.0) + vec2(0.5, 0.0)) - 0.5) * vec2(252.0, 210.0);
	float off = length(cell);
	float disc = smoothstep(26.0 + grain * 2.0, 18.0 - grain, off);
	colour += lamp * lamp * (disc * 0.8 + exp(-off * 0.022) * 0.5) * lamp_energy * seen;

	// The great lamp: panes of glass in thin leading, too bright to be sure of.
	vec3 side = normalize(cross(sun, vec3(0.0, 1.0, 0.0)));
	vec2 face = vec2(dot(dir, side), dot(dir, cross(side, sun)));
	float away = length(face) / width;
	float blur = fwidth(away);
	float glass = smoothstep(1.0 + blur, 1.0 - blur, away) * step(0.0, dot(dir, sun));
	float lead = smoothstep(0.0, 0.09 + fwidth(face.x / pane), honeycomb(face / pane));
	vec3 bright = vec3(24.0, 17.0, 9.0) * mix(0.34, 1.0, lead) * mix(0.75, 1.0, sqrt(max(1.0 - away * away, 0.0)));
	colour = mix(colour, bright, glass);
	ALBEDO = colour + (nv_hash12(FRAGCOORD.xy + fract(TIME) * 61.0) - 0.5) * 0.004;
}
