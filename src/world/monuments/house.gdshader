shader_type spatial;
render_mode diffuse_burley, specular_disabled, cull_disabled;
// The House of Silence: limewash, old tiles, white timber, brick, and lamplight behind blinds.
//
// Every other light in the Land flickers. These do not. Vertex green is the material (see
// build_house.py); vertex alpha is light: 1 panes, 0.75 the hall, 0.3 the reveals.

#include "res://src/world/materials/night_common.gdshaderinc"

uniform vec3 lime : source_color = vec3(0.70, 0.645, 0.555);
uniform vec3 tile : source_color = vec3(0.36, 0.215, 0.165);
uniform vec3 paint : source_color = vec3(0.80, 0.775, 0.72);
uniform vec3 brick : source_color = vec3(0.46, 0.275, 0.21);
uniform vec3 stone : source_color = vec3(0.60, 0.575, 0.52);
uniform vec3 leaf : source_color = vec3(0.16, 0.20, 0.12);
uniform vec3 light : source_color = vec3(1.0, 0.70, 0.37);
uniform float energy : hint_range(0.0, 20.0) = 2.1;
// 0 is only a lit house. Towards 1 it has noticed someone, and its light grows a shade too kind.
uniform float regard : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float kind = COLOR.g;
	float lit = COLOR.a;
	vec2 at = UV;
	vec3 colour;
	if (kind < 0.1) {
		// Limewash over uneven plaster. No stain, no crack, no ivy: nothing has ever happened to it.
		colour = lime * mix(0.93, 1.05, nv_fbm2(at * 1.6)) * mix(0.97, 1.02, nv_noise2(at * 23.0));
	} else if (kind < 0.3) {
		float course = at.y / 0.24;
		vec2 one = vec2(at.x / 0.19 + 0.5 * mod(floor(course), 2.0), course);
		float lip = smoothstep(0.0, 0.28, fract(one.y));
		float gap = smoothstep(0.90, 1.0, abs(fract(one.x) - 0.5) * 2.0);
		float far = clamp(max(fwidth(one.x), fwidth(one.y)) * 1.2, 0.0, 1.0);
		colour = tile * mix(mix(0.72, 1.18, nv_hash12(floor(one))), 0.95, far);
		colour *= mix(mix(0.42, 1.0, lip) * (1.0 - gap * 0.35), 0.80, far);
	} else if (kind < 0.5) {
		colour = paint * mix(0.96, 1.02, nv_noise2(at * vec2(40.0, 5.0)));
		// Shutters are drawn darker, and louvred.
		if (COLOR.r < 0.45) {
			colour = vec3(0.215, 0.275, 0.245) * mix(0.75, 1.1, smoothstep(0.2, 0.6, fract(at.y / 0.075)));
		}
	} else if (kind < 0.7) {
		float row = at.y / 0.085;
		vec2 one = vec2(at.x / 0.23 + 0.5 * mod(floor(row), 2.0), row);
		float mortar = max(smoothstep(0.86, 1.0, abs(fract(one.x) - 0.5) * 2.0), smoothstep(0.72, 1.0, abs(fract(one.y) - 0.5) * 2.0));
		float far = clamp(fwidth(one.y) * 1.3, 0.0, 1.0);
		colour = mix(brick * mix(0.75, 1.15, nv_hash12(floor(one))), lime * 0.7, mortar * 0.7 * (1.0 - far));
	} else if (kind < 0.9) {
		colour = stone * mix(0.92, 1.05, nv_fbm2(at * 2.1));
	} else {
		colour = leaf * mix(0.45, 1.35, nv_fbm2(at * 9.0) * nv_noise2(at * 31.0) * 2.4);
	}
	colour *= colour * (COLOR.r < 0.45 ? 1.0 : COLOR.r);

	vec3 lamp = mix(light, vec3(1.0, 0.80, 0.52), regard);
	vec3 glow = vec3(0.0);
	if (lit > 0.95) {
		// Panes: leaded lights over a drawn blind. The blind is evenly bright, and no shadow ever
		// crosses it. That is what is wrong with it.
		vec2 lead = abs(fract(at / vec2(0.225, 0.30)) - 0.5) * 2.0;
		vec2 fine = clamp(fwidth(at) / vec2(0.225, 0.30) * 2.0, vec2(0.0), vec2(1.0));
		float bars = max(smoothstep(0.86, 0.93, lead.x) * (1.0 - fine.x), smoothstep(0.89, 0.95, lead.y) * (1.0 - fine.y));
		float folds = 0.93 + 0.07 * sin(at.x * 38.0);
		glow = lamp * folds * (1.0 - bars * 0.90) * energy;
		colour = vec3(0.0);
	} else if (lit > 0.5) {
		glow = lamp * energy * 0.85;
		colour *= 0.3;
	} else if (lit > 0.1) {
		glow = lamp * energy * 0.22;
	}
	ALBEDO = colour;
	EMISSION = glow * mix(1.0, 1.35, regard);
	ROUGHNESS = 0.95;
}
