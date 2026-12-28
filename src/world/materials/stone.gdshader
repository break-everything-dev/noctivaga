shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Rock without a scan of its own: basalt, monuments, ruins. Takes one terrain layer from
// three sides, and lets ash settle on top like every other stone here.
// Vertex colour: r occlusion, b random tone per column.

#include "res://src/world/materials/night_common.gdshaderinc"

uniform sampler2DArray layers_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray layers_normal : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float layer = 2.0;
uniform vec3 tint : source_color = vec3(0.62, 0.63, 0.68);
uniform float tile = 4.0;
uniform float dust : hint_range(0.0, 1.0) = 0.6;
uniform float gloss : hint_range(0.0, 1.0) = 0.35;
uniform float normal_strength : hint_range(0.0, 2.0) = 0.8;

varying vec3 world_pos;
varying vec3 world_normal;
varying float above_ground;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	above_ground = world_pos.y - MODEL_MATRIX[3].y;
}

void fragment() {
	vec3 side = abs(normalize(world_normal));
	vec3 weight = pow(side, vec3(5.0));
	weight /= weight.x + weight.y + weight.z;
	vec3 at = world_pos / tile;
	vec4 ax = texture(layers_albedo, vec3(at.z, -at.y, layer));
	vec4 ay = texture(layers_albedo, vec3(at.xz, layer));
	vec4 az = texture(layers_albedo, vec3(at.x, -at.y, layer));
	vec4 nx = texture(layers_normal, vec3(at.z, -at.y, layer));
	vec4 ny = texture(layers_normal, vec3(at.xz, layer));
	vec4 nz = texture(layers_normal, vec3(at.x, -at.y, layer));
	vec4 rock = ax * weight.x + ay * weight.y + az * weight.z;
	vec2 rough_ao = nx.ba * weight.x + ny.ba * weight.y + nz.ba * weight.z;
	vec2 px = nx.rg * 2.0 - 1.0;
	vec2 py = ny.rg * 2.0 - 1.0;
	vec2 pz = nz.rg * 2.0 - 1.0;
	vec3 bump = vec3(0.0, px.y, px.x) * weight.x + vec3(py.x, 0.0, -py.y) * weight.y + vec3(pz.x, pz.y, 0.0) * weight.z;
	vec3 normal = normalize(world_normal + bump * normal_strength);

	float grain = nv_noise2(world_pos.xz * 2.7) * 0.6 + nv_noise2(world_pos.xz * 9.0) * 0.4;
	float settled = smoothstep(0.55, 0.88, normal.y + (grain - 0.5) * 0.45) * dust;
	vec3 colour = rock.rgb * tint * mix(0.75, 1.2, COLOR.b);
	colour = mix(colour, ASH_TINT * mix(0.8, 1.3, grain), settled);
	colour *= mix(0.5, 1.0, smoothstep(-0.1, 1.6, above_ground + grain * 0.6));
	ALBEDO = colour * mix(0.55, 1.0, COLOR.r);
	ROUGHNESS = mix(clamp(rough_ao.x * (1.0 - gloss) + 0.08, 0.05, 1.0), 0.95, settled);
	SPECULAR = mix(0.5, 0.15, settled);
	AO = rough_ao.y * COLOR.r;
	AO_LIGHT_AFFECT = 0.2;
	NORMAL = normalize((VIEW_MATRIX * vec4(normal, 0.0)).xyz);
}
