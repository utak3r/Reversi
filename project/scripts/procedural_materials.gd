# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Piotr 'utak3r' Borys <piotr.borys@gmail.com>

class_name ProceduralMaterials
extends RefCounted

const WOOD_SHADER: Shader = preload("res://shaders/wood.gdshader")
const MARBLE_SHADER: Shader = preload("res://shaders/marble.gdshader")
const HIGHLIGHT_SHADER: Shader = preload("res://shaders/valid_move_highlight.gdshader")


static func create_wood_frame_material(along_z: bool = false) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = WOOD_SHADER
	mat.set_shader_parameter("wood_color_light", Color(0.24, 0.13, 0.07))
	mat.set_shader_parameter("wood_color_dark", Color(0.11, 0.055, 0.03))
	mat.set_shader_parameter("pore_color", Color(0.05, 0.025, 0.012))
	mat.set_shader_parameter("grain_scale", 1.8)
	mat.set_shader_parameter("ring_frequency", 16.0)
	mat.set_shader_parameter("roughness_base", 0.30)
	mat.set_shader_parameter("clearcoat_amount", 0.45)
	mat.set_shader_parameter("bump_strength", 0.25)
	mat.set_shader_parameter("per_tile_variation", false)
	mat.set_shader_parameter("grain_along_z", along_z)
	return mat


static func create_board_tile_material(is_dark: bool) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = WOOD_SHADER
	if is_dark:
		# Rich medium walnut inlay
		mat.set_shader_parameter("wood_color_light", Color(0.46, 0.29, 0.16))
		mat.set_shader_parameter("wood_color_dark", Color(0.29, 0.17, 0.085))
		mat.set_shader_parameter("pore_color", Color(0.15, 0.08, 0.04))
		mat.set_shader_parameter("grain_scale", 2.3)
		mat.set_shader_parameter("ring_frequency", 13.0)
	else:
		# Warm honey oak / maple inlay
		mat.set_shader_parameter("wood_color_light", Color(0.73, 0.56, 0.36))
		mat.set_shader_parameter("wood_color_dark", Color(0.57, 0.40, 0.23))
		mat.set_shader_parameter("pore_color", Color(0.36, 0.23, 0.12))
		mat.set_shader_parameter("grain_scale", 2.5)
		mat.set_shader_parameter("ring_frequency", 11.5)
	mat.set_shader_parameter("roughness_base", 0.32)
	mat.set_shader_parameter("clearcoat_amount", 0.42)
	mat.set_shader_parameter("bump_strength", 0.20)
	mat.set_shader_parameter("per_tile_variation", true)
	mat.set_shader_parameter("grain_along_z", false)
	return mat


static func create_grid_line_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.08, 0.045, 0.025)
	mat.roughness = 0.68
	mat.metallic = 0.0
	return mat


static func create_tabletop_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.08, 0.065, 0.055)
	mat.roughness = 0.85
	mat.metallic = 0.0
	return mat


static func create_black_marble_material() -> ShaderMaterial:
	# Polished Nero Marquina black marble with crisp ivory/smoky-grey veins
	var mat := ShaderMaterial.new()
	mat.shader = MARBLE_SHADER
	mat.set_shader_parameter("base_color", Color(0.032, 0.035, 0.042))
	mat.set_shader_parameter("cloud_color", Color(0.075, 0.08, 0.095))
	mat.set_shader_parameter("vein_color_primary", Color(0.62, 0.60, 0.56))
	mat.set_shader_parameter("vein_color_secondary", Color(0.28, 0.29, 0.32))
	mat.set_shader_parameter("vein_scale", 3.6)
	mat.set_shader_parameter("vein_sharpness", 9.0)
	mat.set_shader_parameter("vein_strength", 0.78)
	mat.set_shader_parameter("roughness_min", 0.09)
	mat.set_shader_parameter("roughness_max", 0.22)
	mat.set_shader_parameter("clearcoat_amount", 0.92)
	mat.set_shader_parameter("clearcoat_rough", 0.07)
	return mat


static func create_white_marble_material() -> ShaderMaterial:
	# Polished Carrara white marble with delicate warm-grey veins (non-clipping albedo)
	var mat := ShaderMaterial.new()
	mat.shader = MARBLE_SHADER
	mat.set_shader_parameter("base_color", Color(0.83, 0.81, 0.77))
	mat.set_shader_parameter("cloud_color", Color(0.71, 0.69, 0.66))
	mat.set_shader_parameter("vein_color_primary", Color(0.36, 0.36, 0.39))
	mat.set_shader_parameter("vein_color_secondary", Color(0.55, 0.53, 0.50))
	mat.set_shader_parameter("vein_scale", 3.8)
	mat.set_shader_parameter("vein_sharpness", 7.5)
	mat.set_shader_parameter("vein_strength", 0.72)
	mat.set_shader_parameter("roughness_min", 0.10)
	mat.set_shader_parameter("roughness_max", 0.24)
	mat.set_shader_parameter("clearcoat_amount", 0.88)
	mat.set_shader_parameter("clearcoat_rough", 0.08)
	return mat


static func create_highlight_material(is_hover: bool = false) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = HIGHLIGHT_SHADER
	if is_hover:
		mat.set_shader_parameter("ring_color", Color(1.0, 0.90, 0.55))
		mat.set_shader_parameter("shadow_color", Color(0.06, 0.03, 0.015))
		mat.set_shader_parameter("opacity", 0.96)
		mat.set_shader_parameter("hover_fill", 1.0)
	else:
		mat.set_shader_parameter("ring_color", Color(0.98, 0.80, 0.36))
		mat.set_shader_parameter("shadow_color", Color(0.08, 0.04, 0.02))
		mat.set_shader_parameter("opacity", 0.82)
		mat.set_shader_parameter("hover_fill", 0.0)
	return mat
