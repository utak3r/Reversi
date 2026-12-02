// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Piotr 'utak3r' Borys <piotr.borys@gmail.com>

shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 wood_color_light : source_color = vec3(0.62, 0.43, 0.25);
uniform vec3 wood_color_dark : source_color = vec3(0.36, 0.22, 0.11);
uniform vec3 pore_color : source_color = vec3(0.18, 0.10, 0.05);
uniform float grain_scale = 2.6;
uniform float ring_frequency = 14.0;
uniform float roughness_base : hint_range(0.05, 1.0) = 0.34;
uniform float clearcoat_amount : hint_range(0.0, 1.0) = 0.38;
uniform float bump_strength : hint_range(0.0, 1.0) = 0.22;
uniform bool per_tile_variation = true;
uniform bool grain_along_z = false;

varying vec3 v_world_pos;
varying vec3 v_local_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float hash31(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);

	float n000 = hash31(i + vec3(0.0, 0.0, 0.0));
	float n100 = hash31(i + vec3(1.0, 0.0, 0.0));
	float n010 = hash31(i + vec3(0.0, 1.0, 0.0));
	float n110 = hash31(i + vec3(1.0, 1.0, 0.0));
	float n001 = hash31(i + vec3(0.0, 0.0, 1.0));
	float n101 = hash31(i + vec3(1.0, 0.0, 1.0));
	float n011 = hash31(i + vec3(0.0, 1.0, 1.0));
	float n111 = hash31(i + vec3(1.0, 1.0, 1.0));

	float nx00 = mix(n000, n100, f.x);
	float nx10 = mix(n010, n110, f.x);
	float nx01 = mix(n001, n101, f.x);
	float nx11 = mix(n011, n111, f.x);

	float nxy0 = mix(nx00, nx10, f.y);
	float nxy1 = mix(nx01, nx11, f.y);
	return mix(nxy0, nxy1, f.z);
}

float fbm(vec3 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise3(p);
		p = p * 2.04 + vec3(17.1, 31.7, 11.3);
		a *= 0.5;
	}
	return v;
}

float wood_pattern(vec3 p, out float pores) {
	// Stretch along grain axis
	vec3 q = grain_along_z ? vec3(p.x * 2.8, p.y * 2.8, p.z * 0.45) : vec3(p.x * 0.45, p.y * 2.8, p.z * 2.8);
	float warp = fbm(q * 0.85) * 2.2;
	float radial = length(grain_along_z ? vec2(q.x + warp * 0.65, q.y * 0.6 + warp * 0.35) : vec2(q.z + warp * 0.65, q.y * 0.6 + warp * 0.35));
	float ring_val = sin((radial * ring_frequency) + warp * 4.5);
	float rings = smoothstep(-0.75, 0.85, ring_val);
	// Fine fibrous wood streaks
	float fibers = noise3(vec3(q.x * 9.0, q.y * 4.0, q.z * 26.0));
	pores = smoothstep(0.74, 0.94, noise3(vec3(q.x * 16.0, q.y * 8.0, q.z * 48.0)));
	return clamp(mix(rings, fibers, 0.24), 0.0, 1.0);
}

void vertex() {
	v_local_pos = VERTEX;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 sample_p = v_world_pos * grain_scale;
	float tile_tint = 1.0;
	float edge_ao = 1.0;

	if (per_tile_variation) {
		vec2 tile_id = floor(v_world_pos.xz + vec2(4.0));
		float h1 = hash21(tile_id + vec2(3.1, 7.7));
		float h2 = hash21(tile_id + vec2(19.3, 11.5));
		sample_p += vec3(h1 * 13.7, h2 * 7.3, (h1 - h2) * 11.1);
		tile_tint = mix(0.93, 1.07, h2);

		// Subtle inlaid edge bevel darkening near tile borders
		vec2 tile_uv = fract(v_world_pos.xz + vec2(4.0));
		float edge_dist = min(min(tile_uv.x, 1.0 - tile_uv.x), min(tile_uv.y, 1.0 - tile_uv.y));
		edge_ao = smoothstep(0.015, 0.09, edge_dist);
		edge_ao = mix(0.76, 1.0, edge_ao);
	}

	float pores = 0.0;
	float grain = wood_pattern(sample_p, pores);

	vec3 col = mix(wood_color_dark, wood_color_light, grain);
	col = mix(col, pore_color, pores * 0.45);
	col *= tile_tint * edge_ao;

	// Analytic micro-bump from wood grain gradient
	float eps = 0.012;
	float dummy = 0.0;
	float gx = wood_pattern(sample_p + vec3(eps, 0.0, 0.0), dummy) - grain;
	float gz = wood_pattern(sample_p + vec3(0.0, 0.0, eps), dummy) - grain;
	vec3 n_offset = normalize(vec3(-gx * bump_strength * 3.5, 1.0, -gz * bump_strength * 3.5));

	ALBEDO = col;
	METALLIC = 0.0;
	ROUGHNESS = clamp(roughness_base + (1.0 - grain) * 0.14 + pores * 0.22, 0.12, 0.85);
	SPECULAR = 0.48;
	CLEARCOAT = clearcoat_amount * (1.0 - pores * 0.5);
	CLEARCOAT_ROUGHNESS = 0.22;
	NORMAL = normalize(NORMAL + (TANGENT * n_offset.x + BINORMAL * n_offset.z) * 0.45);
}
