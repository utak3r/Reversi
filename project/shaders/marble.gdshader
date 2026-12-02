// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Piotr 'utak3r' Borys <piotr.borys@gmail.com>

shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 base_color : source_color = vec3(0.84, 0.82, 0.78);
uniform vec3 cloud_color : source_color = vec3(0.74, 0.72, 0.69);
uniform vec3 vein_color_primary : source_color = vec3(0.42, 0.41, 0.43);
uniform vec3 vein_color_secondary : source_color = vec3(0.58, 0.55, 0.52);
uniform float vein_scale = 3.8;
uniform float vein_sharpness = 5.5;
uniform float vein_strength : hint_range(0.0, 1.0) = 0.72;
uniform float roughness_min : hint_range(0.02, 0.6) = 0.10;
uniform float roughness_max : hint_range(0.05, 0.8) = 0.24;
uniform float clearcoat_amount : hint_range(0.0, 1.0) = 0.88;
uniform float clearcoat_rough : hint_range(0.02, 0.4) = 0.08;

instance uniform vec3 stone_seed = vec3(0.0, 0.0, 0.0);
instance uniform float dissolve : hint_range(0.0, 1.0) = 0.0;

varying vec3 v_local_pos;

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
	for (int i = 0; i < 5; i++) {
		v += a * noise3(p);
		p = p * 2.07 + vec3(13.7, 27.3, 9.1);
		a *= 0.5;
	}
	return v;
}

void vertex() {
	v_local_pos = VERTEX;
}

void fragment() {
	vec3 p = v_local_pos * vein_scale + stone_seed;

	// Soft mineral clouding across the stone
	float cloud = fbm(p * 0.75);

	// Domain-warped diagonal marble veins
	float warp1 = fbm(p * 1.15);
	float warp2 = fbm(p * 2.3 + vec3(warp1 * 2.1));

	float band1 = abs(sin((p.x * 1.6 + p.z * 1.1 + p.y * 0.9) + warp1 * 5.2 + warp2 * 1.6));
	float primary_vein = pow(1.0 - band1, vein_sharpness);

	float band2 = abs(sin((p.x * 2.9 - p.z * 2.2 + p.y * 1.4) + warp2 * 6.0));
	float secondary_vein = pow(1.0 - band2, vein_sharpness + 2.5) * 0.55;

	// Subtle crystalline mineral fleck
	float fleck = smoothstep(0.76, 0.96, noise3(p * 11.0)) * 0.08;

	vec3 col = mix(base_color, cloud_color, smoothstep(0.28, 0.78, cloud) * 0.65);
	col = mix(col, vein_color_secondary, clamp(secondary_vein * vein_strength, 0.0, 0.85));
	col = mix(col, vein_color_primary, clamp(primary_vein * vein_strength, 0.0, 0.92));
	col += vec3(fleck);

	float vein_mask = clamp(primary_vein + secondary_vein, 0.0, 1.0);

	ALBEDO = col;
	METALLIC = 0.02;
	ROUGHNESS = mix(roughness_min, roughness_max, vein_mask * 0.75 + cloud * 0.25);
	SPECULAR = 0.58;
	CLEARCOAT = clearcoat_amount;
	CLEARCOAT_ROUGHNESS = clearcoat_rough;

	if (dissolve > 0.001) {
		float burn_n = fbm(p * 1.65);
		float threshold = dissolve * 1.15 - 0.05;
		if (burn_n < threshold) {
			discard;
		}
		float edge = 1.0 - smoothstep(0.0, 0.22, burn_n - threshold);
		float glow_ramp = smoothstep(0.0, 0.25, dissolve) * (1.0 - smoothstep(0.75, 1.0, dissolve) * 0.35);
		vec3 ember = mix(vec3(1.0, 0.42, 0.06), vec3(1.0, 0.92, 0.58), edge);
		EMISSION = ember * (edge * 5.2 + glow_ramp * 1.5);
	}
}
