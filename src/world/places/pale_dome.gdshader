shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, depth_draw_never;
// A dome of pale radiance: the Glowing Dome that holds back the Watcher of the South, and the
// luminous vapour of the Earth-Current at the end of the Last Road.

#include "res://src/world/materials/night_common.gdshaderinc"
#include "res://src/world/monuments/vast.gdshaderinc"

uniform vec3 colour : source_color = vec3(0.80, 0.87, 0.92);
uniform float energy : hint_range(0.0, 8.0) = 1.3;
uniform float stir : hint_range(0.0, 1.0) = 0.0;
// 1 for a dome that was built: smooth, ribbed, brightest at the foot where the Crack lies.
uniform float vault : hint_range(0.0, 1.0) = 0.0;

varying vec3 place;
varying float rim;

void vertex() {
	place = VERTEX;
	vec3 view = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	rim = 1.0 - abs(dot(normalize(MODELVIEW_NORMAL_MATRIX * NORMAL), normalize(-view)));
	POSITION = nv_vast_clip(PROJECTION_MATRIX, view);
}

void fragment() {
	float roll = nv_fbm3(place * 3.0 + vec3(0.0, -TIME * 0.03, TIME * 0.015));
	float curl = nv_fbm3(place * 8.0 + roll * 2.0 - TIME * 0.02);
	float light = mix(0.55, 1.25, smoothstep(0.3, 0.7, roll)) * mix(0.8, 1.15, curl);
	light *= mix(1.0, 0.55, rim * rim) * mix(0.9, 1.5, stir * roll);
	float foot = smoothstep(0.0, 0.10, place.y);
	float turn = atan(place.x, place.z);
	float rib = smoothstep(0.90, 1.0, cos(turn * 28.0)) * smoothstep(0.97, 0.6, place.y);
	float hoop = smoothstep(0.93, 1.0, cos(asin(clamp(place.y, 0.0, 1.0)) * 34.0));
	float built = mix(2.9, 0.42, pow(clamp(place.y, 0.0, 1.0), 0.42)) * (1.0 - (rib + hoop * 0.5) * 0.05) * mix(1.0, 1.25, rim) * mix(0.96, 1.04, roll);
	light = mix(light * mix(1.2, 1.0, foot), built, vault);
	ALBEDO = colour * light * energy;
	// A built dome is seen through its own radiance and the vapour that lies about it: it has
	// no edge, only a place where the light ends, and rags of mist drift over it.
	float mist = nv_fbm3(place * vec3(2.2, 3.4, 2.2) + vec3(TIME * 0.012, 0.0, 4.0));
	float soft = pow(1.0 - rim, 1.7) * smoothstep(0.92, 0.10, place.y) * mix(1.0, smoothstep(0.25, 0.62, mist), 0.65);
	ALPHA = mix(1.0, soft, vault);
}
