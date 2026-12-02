# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Piotr 'utak3r' Borys <piotr.borys@gmail.com>

class_name Piece3D
extends Node3D

const PIECE_RADIUS := 0.415
const HALF_HEIGHT := 0.095
const LIFT_HEIGHT := 0.48
const PLACE_DROP_HEIGHT := 0.35
const PLACE_DURATION := 0.18
const FLIP_DURATION := 0.36
const CELEBRATE_LIFT_HEIGHT := 0.62
const CELEBRATE_FLIP_DURATION := 0.54
const BURN_DURATION := 0.65
const RADIAL_SEGMENTS := 48

static var _cached_half_mesh: ArrayMesh = null

var current_color: int = BoardState.BLACK
var _active_tween: Tween = null
var _top_mesh: MeshInstance3D = null
var _bottom_mesh: MeshInstance3D = null
var _meshes_built: bool = false


func _ready() -> void:
	_ensure_meshes()


func setup(black_mat: Material, white_mat: Material, stone_seed: Vector3 = Vector3.ZERO) -> void:
	_ensure_meshes()
	_top_mesh.material_override = black_mat
	_bottom_mesh.material_override = white_mat
	_top_mesh.set_instance_shader_parameter("stone_seed", stone_seed)
	_bottom_mesh.set_instance_shader_parameter("stone_seed", stone_seed + Vector3(7.3, 3.1, 11.9))
	set_dissolve(0.0)


func set_dissolve(value: float) -> void:
	var v := clampf(value, 0.0, 1.0)
	if _top_mesh != null:
		_top_mesh.set_instance_shader_parameter("dissolve", v)
	if _bottom_mesh != null:
		_bottom_mesh.set_instance_shader_parameter("dissolve", v)


func set_color_immediate(color: int, resting_y: float) -> void:
	_cancel_tween()
	current_color = color
	visible = true
	set_dissolve(0.0)
	if _top_mesh != null:
		_top_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if _bottom_mesh != null:
		_bottom_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	position.y = resting_y
	rotation = Vector3(0.0 if color == BoardState.BLACK else PI, 0.0, 0.0)


func animate_place(color: int, resting_y: float) -> Tween:
	_cancel_tween()
	current_color = color
	rotation = Vector3(0.0 if color == BoardState.BLACK else PI, 0.0, 0.0)
	position.y = resting_y + PLACE_DROP_HEIGHT

	_active_tween = create_tween()
	_active_tween.tween_property(self, "position:y", resting_y, PLACE_DURATION) \
		.set_trans(Tween.TRANS_QUAD) \
		.set_ease(Tween.EASE_OUT)
	return _active_tween


func animate_flip(new_color: int, resting_y: float, delay: float) -> Tween:
	_cancel_tween()
	current_color = new_color

	rotation.x = wrapf(rotation.x, 0.0, TAU)
	var final_rot_x: float = 0.0 if new_color == BoardState.BLACK else PI
	var target_rot_x: float = final_rot_x
	if target_rot_x <= rotation.x + 0.01:
		target_rot_x += TAU
	var half_dur: float = FLIP_DURATION * 0.5
	var start_delay: float = maxf(delay, 0.0)

	_active_tween = create_tween()
	_active_tween.set_parallel(true)
	_active_tween.tween_property(self, "position:y", resting_y + LIFT_HEIGHT, half_dur) \
		.set_delay(start_delay) \
		.set_trans(Tween.TRANS_QUAD) \
		.set_ease(Tween.EASE_OUT)
	_active_tween.tween_property(self, "position:y", resting_y, half_dur) \
		.set_delay(start_delay + half_dur) \
		.set_trans(Tween.TRANS_QUAD) \
		.set_ease(Tween.EASE_IN)
	_active_tween.tween_property(self, "rotation:x", target_rot_x, FLIP_DURATION) \
		.set_delay(start_delay) \
		.set_trans(Tween.TRANS_QUAD) \
		.set_ease(Tween.EASE_IN_OUT)
	_active_tween.set_parallel(false)
	_active_tween.tween_callback(func() -> void:
		rotation = Vector3(final_rot_x, 0.0, 0.0)
		position.y = resting_y
	)
	return _active_tween


func animate_celebrate_flip(resting_y: float, delay: float) -> Tween:
	_cancel_tween()
	var base_rot_x: float = 0.0 if current_color == BoardState.BLACK else PI
	rotation = Vector3(base_rot_x, 0.0, 0.0)
	position.y = resting_y
	var half_dur: float = CELEBRATE_FLIP_DURATION * 0.5
	var start_delay: float = maxf(delay, 0.0)

	_active_tween = create_tween()
	_active_tween.set_parallel(true)
	_active_tween.tween_property(self, "position:y", resting_y + CELEBRATE_LIFT_HEIGHT, half_dur) \
		.set_delay(start_delay) \
		.set_trans(Tween.TRANS_QUAD) \
		.set_ease(Tween.EASE_OUT)
	_active_tween.tween_property(self, "position:y", resting_y, half_dur) \
		.set_delay(start_delay + half_dur) \
		.set_trans(Tween.TRANS_QUAD) \
		.set_ease(Tween.EASE_IN)
	_active_tween.tween_property(self, "rotation:x", base_rot_x + TAU, CELEBRATE_FLIP_DURATION) \
		.set_delay(start_delay) \
		.set_trans(Tween.TRANS_QUAD) \
		.set_ease(Tween.EASE_IN_OUT)
	_active_tween.set_parallel(false)
	_active_tween.tween_callback(func() -> void:
		rotation = Vector3(base_rot_x, 0.0, 0.0)
		position.y = resting_y
	)
	return _active_tween


func animate_burn_dissolve(delay: float) -> Tween:
	_cancel_tween()
	var start_delay: float = maxf(delay, 0.0)
	set_dissolve(0.0)

	_active_tween = create_tween()
	if start_delay > 0.0:
		_active_tween.tween_interval(start_delay)
	_active_tween.tween_method(set_dissolve, 0.0, 1.0, BURN_DURATION) \
		.set_trans(Tween.TRANS_SINE) \
		.set_ease(Tween.EASE_IN_OUT)
	_active_tween.tween_callback(func() -> void:
		visible = false
		if _top_mesh != null:
			_top_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if _bottom_mesh != null:
			_bottom_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)
	return _active_tween


func _ensure_meshes() -> void:
	if _meshes_built:
		return
	_meshes_built = true

	var half_mesh := _get_half_mesh()

	_top_mesh = MeshInstance3D.new()
	_top_mesh.name = "TopHalf"
	_top_mesh.mesh = half_mesh
	_top_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(_top_mesh)

	_bottom_mesh = MeshInstance3D.new()
	_bottom_mesh.name = "BottomHalf"
	_bottom_mesh.mesh = half_mesh
	_bottom_mesh.rotation.x = PI
	_bottom_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(_bottom_mesh)


static func _get_half_mesh() -> ArrayMesh:
	if _cached_half_mesh != null:
		return _cached_half_mesh

	# Smooth beveled dome profile (radius, y) from equator y=0 to top center y=HALF_HEIGHT.
	var profile: Array[Vector2] = [
		Vector2(PIECE_RADIUS, 0.0),
		Vector2(PIECE_RADIUS, HALF_HEIGHT * 0.28),
		Vector2(PIECE_RADIUS * 0.965, HALF_HEIGHT * 0.56),
		Vector2(PIECE_RADIUS * 0.89, HALF_HEIGHT * 0.78),
		Vector2(PIECE_RADIUS * 0.75, HALF_HEIGHT * 0.92),
		Vector2(PIECE_RADIUS * 0.44, HALF_HEIGHT * 0.985),
	]

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)

	# Side + beveled shoulder rings
	for ring_i in range(profile.size() - 1):
		var p0 := profile[ring_i]
		var p1 := profile[ring_i + 1]
		for seg in range(RADIAL_SEGMENTS):
			var a0 := TAU * float(seg) / float(RADIAL_SEGMENTS)
			var a1 := TAU * float(seg + 1) / float(RADIAL_SEGMENTS)
			var c0 := cos(a0)
			var s0 := sin(a0)
			var c1 := cos(a1)
			var s1 := sin(a1)

			var v00 := Vector3(p0.x * c0, p0.y, p0.x * s0)
			var v10 := Vector3(p0.x * c1, p0.y, p0.x * s1)
			var v01 := Vector3(p1.x * c0, p1.y, p1.x * s0)
			var v11 := Vector3(p1.x * c1, p1.y, p1.x * s1)

			# Outward-facing winding (Godot front face is CW when viewed from outside)
			st.add_vertex(v00)
			st.add_vertex(v10)
			st.add_vertex(v01)

			st.add_vertex(v10)
			st.add_vertex(v11)
			st.add_vertex(v01)

	# Top cap fan to pole (outward +Y normal)
	var top_ring := profile[profile.size() - 1]
	var pole := Vector3(0.0, HALF_HEIGHT, 0.0)
	for seg in range(RADIAL_SEGMENTS):
		var a0 := TAU * float(seg) / float(RADIAL_SEGMENTS)
		var a1 := TAU * float(seg + 1) / float(RADIAL_SEGMENTS)
		var v0 := Vector3(top_ring.x * cos(a0), top_ring.y, top_ring.x * sin(a0))
		var v1 := Vector3(top_ring.x * cos(a1), top_ring.y, top_ring.x * sin(a1))
		st.add_vertex(v0)
		st.add_vertex(v1)
		st.add_vertex(pole)

	st.generate_normals()
	_cached_half_mesh = st.commit()
	return _cached_half_mesh


func _cancel_tween() -> void:
	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()
	_active_tween = null
