shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
// Region ground. One flat grid mesh per chunk is lifted by the height map, so the
// repository stores a height field instead of megabytes of triangles.
// Layers, in slice order: 0 ash, 1 sand, 2 rock, 3 scree, 4 moss, 5 cracked ground.

#include "res://src/world/materials/night_common.gdshaderinc"

uniform sampler2D height_map : filter_nearest, repeat_disable;
// rg = normal xz, b = sky occlusion, a = trodden path
uniform sampler2D shape_map : filter_linear_mipmap, repeat_disable;
// sand, rock, scree, moss (ash is what is left)
uniform sampler2D control_a : filter_linear_mipmap, repeat_disable;
// cracked, wet, ember, unused
uniform sampler2D control_b : filter_linear_mipmap, repeat_disable;
uniform sampler2DArray layers_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray layers_normal : filter_linear_mipmap_anisotropic, repeat_enable;

uniform vec2 region_origin = vec2(0.0);
uniform vec2 region_cells = vec2(256.0);
uniform float cell_size = 1.0;
uniform float skirt_depth = 3.0;
uniform float ember_energy : hint_range(0.0, 20.0) = 5.0;
uniform vec3 ground_tint : source_color = vec3(1.0);
uniform float normal_strength : hint_range(0.0, 2.0) = 1.0;

const float TILE[6] = {3.1, 5.3, 6.5, 3.7, 4.3, 4.7};
const float ROUGH_BIAS[6] = {0.12, 0.10, 0.0, 0.05, 0.08, 0.05};

varying vec3 world_pos;

vec2 region_uv(vec2 xz) {
	return ((xz - region_origin) / cell_size + 0.5) / (region_cells + 1.0);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	ivec2 texel = ivec2(round((world_pos.xz - region_origin) / cell_size));
	texel = clamp(texel, ivec2(0), ivec2(region_cells));
	world_pos.y = texelFetch(height_map, texel, 0).r;
	vec2 slope = textureLod(shape_map, region_uv(world_pos.xz), 0.0).rg * 2.0 - 1.0;
	NORMAL = vec3(slope.x, sqrt(max(1.0 - dot(slope, slope), 0.02)), slope.y);
	world_pos.y -= COLOR.r * skirt_depth;
	VERTEX.y = world_pos.y - MODEL_MATRIX[3].y;
}

void sample_layer(int layer, vec2 uv, vec2 dx, vec2 dy, out vec4 albedo, out vec4 surface) {
	albedo = textureGrad(layers_albedo, vec3(uv, float(layer)), dx, dy);
	surface = textureGrad(layers_normal, vec3(uv, float(layer)), dx, dy);
}

void fragment() {
	vec2 uv = region_uv(world_pos.xz);
	vec4 shape = texture(shape_map, uv);
	vec2 slope = shape.rg * 2.0 - 1.0;
	vec3 base = normalize(vec3(slope.x, sqrt(max(1.0 - dot(slope, slope), 0.02)), slope.y));
	vec4 a = texture(control_a, uv);
	vec4 b = texture(control_b, uv);
	float eye = length(VERTEX);

	// Large, untiled variation: broad drifts and smaller stains.
	float broad = nv_fbm2(world_pos.xz * 0.021);
	float stain = nv_noise2(world_pos.xz * 0.37 + 9.0);

	float weight[6];
	float used = a.r + a.g + a.b + a.a + b.r;
	weight[0] = max(1.0 - used, 0.0);
	weight[1] = a.r;
	weight[2] = a.g;
	weight[3] = a.b;
	weight[4] = a.a;
	weight[5] = b.r;
	// Nothing loose clings to a steep face, whatever the masks say.
	float steep = smoothstep(0.80, 0.62, base.y + (broad - 0.5) * 0.12);
	for (int i = 0; i < 6; i++) {
		weight[i] *= 1.0 - steep;
	}
	weight[2] += steep;

	vec4 albedo_sum = vec4(0.0);
	vec3 normal_sum = vec3(0.0);
	vec2 rough_ao = vec2(0.0);
	float total = 0.0;
	float crack = 1.0;
	vec3 wdx = dFdx(world_pos);
	vec3 wdy = dFdy(world_pos);
	vec3 side = abs(base);
	bool wall = steep > 0.05;
	for (int i = 0; i < 6; i++) {
		if (weight[i] < 0.03) {
			continue;
		}
		float tile = 1.0 / TILE[i];
		vec4 colour;
		vec4 surface;
		vec3 tangent_normal;
		if (i == 2 && wall) {
			// Two-plane projection on cliffs: the dominant wall axis, plus the top.
			bool along_x = side.x > side.z;
			vec2 wall_uv = along_x ? world_pos.zy : world_pos.xy;
			vec2 gx = along_x ? wdx.zy : wdx.xy;
			vec2 gy = along_x ? wdy.zy : wdy.xy;
			sample_layer(2, vec2(wall_uv.x, -wall_uv.y) * tile, vec2(gx.x, -gx.y) * tile, vec2(gy.x, -gy.y) * tile, colour, surface);
			vec2 n = surface.rg * 2.0 - 1.0;
			tangent_normal = along_x
				? vec3(0.0, n.y, n.x) * vec3(1.0, 1.0, 1.0)
				: vec3(n.x, n.y, 0.0);
		} else {
			vec2 ground_uv = world_pos.xz * tile + stain * 0.02;
			sample_layer(i, ground_uv, wdx.xz * tile, wdy.xz * tile, colour, surface);
			vec2 n = surface.rg * 2.0 - 1.0;
			tangent_normal = vec3(n.x, 0.0, -n.y);
			if (eye > 9.0) {
				// Swap towards a much larger, turned tile with distance so that repeats never line up.
				vec2 far_uv = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * world_pos.xz * tile * 0.173;
				mat2 turn = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * 0.173 * tile;
				vec4 far_colour = textureGrad(layers_albedo, vec3(far_uv, float(i)), turn * wdx.xz, turn * wdy.xz);
				float blend = smoothstep(9.0, 45.0, eye) * 0.75;
				colour = mix(colour, far_colour, blend);
			}
		}
		// Height blending: the taller grain wins, so edges between layers break up.
		float w = weight[i] * (0.15 + colour.a) + weight[i] * weight[i];
		w = w * w;
		albedo_sum += colour * w;
		normal_sum += tangent_normal * w;
		rough_ao += vec2(surface.b + ROUGH_BIAS[i], surface.a) * w;
		total += w;
		if (i == 5) {
			crack = colour.a;
		}
	}
	total = max(total, 1e-4);
	vec4 ground = albedo_sum / total;
	vec3 detail = normal_sum / total;
	rough_ao /= total;

	float detail_fade = 1.0 - smoothstep(60.0, 260.0, eye) * 0.7;
	vec3 normal = normalize(base + detail * normal_strength * detail_fade);

	vec3 colour = ground.rgb * ground_tint;
	colour *= mix(0.62, 1.38, broad) * mix(0.90, 1.10, stain);
	// Trodden ground is packed, slightly darker and smoother: the eye finds the way by it.
	float trodden = shape.a;
	colour *= 1.0 - 0.26 * trodden;
	normal = normalize(mix(normal, base, trodden * 0.35));

	float wet = b.g * (1.0 - steep * 0.5);
	float pool = smoothstep(0.45, 0.8, wet + (0.5 - ground.a) * 0.35);
	colour *= mix(1.0, 0.42, max(wet * 0.8, pool));
	float roughness = clamp(rough_ao.x, 0.05, 1.0);
	roughness = mix(roughness, 0.28, wet * 0.8);
	roughness = mix(roughness, 0.05, pool);
	normal = normalize(mix(normal, vec3(0.0, 1.0, 0.0), pool * 0.95));

	// Ember veins live in the cracks and breathe slowly.
	float ember = b.b;
	if (ember > 0.01) {
		float breath = 0.65 + 0.35 * sin(TIME * 0.7 + broad * 21.0) * nv_noise2(world_pos.xz * 0.6 + TIME * 0.12);
		float depth_in = 1.0 - smoothstep(0.10, 0.42, crack);
		float heat = depth_in * ember * breath * (0.7 + 0.6 * nv_noise2(world_pos.xz * 1.7));
		EMISSION = nv_fire(heat) * heat * ember_energy;
		colour *= mix(1.0, 0.35, ember);
	}

	ALBEDO = colour;
	ROUGHNESS = roughness;
	SPECULAR = mix(0.25, 0.5, max(wet, pool));
	AO = shape.b * mix(1.0, rough_ao.y, 0.8);
	AO_LIGHT_AFFECT = 0.25;
	NORMAL = normalize((VIEW_MATRIX * vec4(normal, 0.0)).xyz);
}
