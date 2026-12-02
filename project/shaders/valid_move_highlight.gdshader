// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Piotr 'utak3r' Borys <piotr.borys@gmail.com>

shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

uniform vec3 ring_color : source_color = vec3(0.98, 0.80, 0.36);
uniform vec3 shadow_color : source_color = vec3(0.08, 0.04, 0.02);
uniform float opacity : hint_range(0.0, 1.0) = 0.85;
uniform float hover_fill : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 centered = UV * 2.0 - vec2(1.0);
	float r = length(centered);

	// Dual-contrast circular target ring:
	// Dark espresso shadow band pops on light oak; warm gold core pops on dark walnut.
	float ring_dist = abs(r - 0.52);
	float gold_ring = 1.0 - smoothstep(0.045, 0.075, ring_dist);
	float dark_outline = 1.0 - smoothstep(0.09, 0.16, ring_dist);

	// Small center pip with matching dark contrast halo
	float gold_dot = 1.0 - smoothstep(0.10, 0.14, r);
	float dark_dot_halo = 1.0 - smoothstep(0.15, 0.23, r);

	// Subtle stone-silhouette fill on hover
	float fill = (1.0 - smoothstep(0.48, 0.56, r)) * hover_fill * 0.28;

	float gold_mask = clamp(max(gold_ring, gold_dot) + fill, 0.0, 1.0);
	float shadow_mask = clamp(max(dark_outline, dark_dot_halo) * (1.0 - gold_mask * 0.85), 0.0, 1.0);

	float total = clamp(gold_mask + shadow_mask * 0.78, 0.0, 1.0);
	vec3 col = mix(shadow_color, ring_color, gold_mask / max(total, 0.001));
	float alpha = clamp(total * opacity, 0.0, 0.95);

	ALBEDO = col;
	ALPHA = alpha;
}
