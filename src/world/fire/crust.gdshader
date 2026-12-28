shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// The baked crust round a vent. Uses the terrain's own cracked layer in the terrain's own
// projection, so its rim melts into the ground. Vertex alpha is heat.

#include "res://src/world/materials/night_common.gdshaderinc"

uniform sampler2DArray layers_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray layers_normal : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float energy : hint_range(0.0, 40.0) = 9.0;
uniform float gas : hint_range(0.0, 1.0) = 0.0;
instance uniform float heat_level : hint_range(0.0, 2.0) = 1.0;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv = world_pos.xz / 4.7;
	vec4 ground = texture(layers_albedo, vec3(uv, 5.0));
	vec4 surface = texture(layers_normal, vec3(uv, 5.0));
	vec2 n = surface.rg * 2.0 - 1.0;
	vec3 world_normal = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz + vec3(n.x, 0.0, -n.y));
	float hot = COLOR.a;
	float churn = nv_fbm2(world_pos.xz * 2.4 + vec2(TIME * 0.10, -TIME * 0.07));
	float crack = 1.0 - smoothstep(0.08, 0.42, ground.a);
	float heat = clamp(hot * (0.55 + churn * 0.9) + crack * smoothstep(0.02, 0.5, hot + 0.12) * 0.6, 0.0, 1.2);
	// Skins of slag drift over the melt.
	heat *= mix(1.0, smoothstep(0.32, 0.62, churn), smoothstep(0.7, 1.0, hot) * 0.75);
	heat *= heat_level;
	vec3 glow = mix(nv_fire(heat), vec3(0.10, 0.34, 1.0) * heat, gas);
	ALBEDO = ground.rgb * mix(0.85, 0.30, clamp(hot * 1.5, 0.0, 1.0));
	EMISSION = glow * heat * energy;
	ROUGHNESS = clamp(surface.b + 0.05, 0.0, 1.0);
	SPECULAR = 0.25;
	AO = COLOR.r * surface.a;
	AO_LIGHT_AFFECT = 0.3;
	NORMAL = normalize((VIEW_MATRIX * vec4(world_normal, 0.0)).xyz);
}
