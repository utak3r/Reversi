# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Piotr 'utak3r' Borys <piotr.borys@gmail.com>

class_name BoardView
extends Node3D

signal square_clicked(col: int, row: int)
signal animation_finished()
signal victory_animation_finished()

const TILE_SIZE := 1.0
const BOARD_SURFACE_Y := 0.0
const PIECE_RESTING_Y := BOARD_SURFACE_Y + Piece3D.HALF_HEIGHT
const HIGHLIGHT_Y := 0.008
# Delay after placement before the first adjacent disc starts flipping (syncs with stone landing).
const FLIP_START_OFFSET := 0.20
# Per-step wave delay between consecutive discs radiating outward from the placed piece.
const FLIP_WAVE_DELAY := 0.075
# Total animation time = FLIP_START_OFFSET + (NUMBER_OF_PIECES_TO_FLIP - 1) * FLIP_WAVE_DELAY + FLIP_DURATION
# FLIP_DURATION is defined in Piece3D class. 
const VICTORY_FLIP_WAVE_DELAY := 0.03
const VICTORY_BURN_STAGGER := 0.02
const VICTORY_PAUSE_SEC := 1.0

const PIECE_SCENE: PackedScene = preload("res://scenes/Piece3D.tscn")

var _wood_frame_ns_mat: Material
var _wood_frame_ew_mat: Material
var _tile_light_mat: Material
var _tile_dark_mat: Material
var _grid_line_mat: Material
var _tabletop_mat: Material
var _black_marble_mat: Material
var _white_marble_mat: Material
var _highlight_mat: ShaderMaterial
var _highlight_hover_mat: ShaderMaterial

var _board_root: Node3D
var _highlights_root: Node3D
var _pieces_root: Node3D

var _highlight_meshes: Array[MeshInstance3D] = []
var _pieces: Dictionary = {}
var _legal_moves: Dictionary = {}
var _hovered_square: Vector2i = Vector2i(-1, -1)

var _pulse_time: float = 0.0
var _anim_generation: int = 0
var _pending_tweens: int = 0


func _ready() -> void:
	_init_materials()
	_build_board_geometry()
	_build_highlights()

	_pieces_root = Node3D.new()
	_pieces_root.name = "Pieces"
	add_child(_pieces_root)


func _process(delta: float) -> void:
	_pulse_time += delta
	if _highlight_mat != null:
		var t: float = 0.5 + 0.5 * sin(_pulse_time * 3.5)
		_highlight_mat.set_shader_parameter("opacity", lerpf(0.70, 0.92, t))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		var sq := _raycast_board(motion.position)
		if sq != _hovered_square:
			_hovered_square = sq
			_refresh_highlight_materials()
	elif event is InputEventMouseButton:
		var btn := event as InputEventMouseButton
		if btn.button_index == MOUSE_BUTTON_LEFT and btn.pressed and not btn.is_echo():
			var sq := _raycast_board(btn.position)
			if sq.x >= 0:
				square_clicked.emit(sq.x, sq.y)


func board_to_world(col: int, row: int, y: float = PIECE_RESTING_Y) -> Vector3:
	return Vector3((float(col) - 3.5) * TILE_SIZE, y, (float(row) - 3.5) * TILE_SIZE)


func world_to_board(world_pos: Vector3) -> Vector2i:
	var col := int(floor(world_pos.x / TILE_SIZE + 4.0))
	var row := int(floor(world_pos.z / TILE_SIZE + 4.0))
	if not BoardState.is_in_bounds(col, row):
		return Vector2i(-1, -1)
	return Vector2i(col, row)


func sync_board(state: BoardState) -> void:
	_anim_generation += 1
	_pending_tweens = 0

	for piece in _pieces.values():
		if is_instance_valid(piece):
			(piece as Node).queue_free()
	_pieces.clear()

	clear_valid_moves()

	if state == null:
		return

	for row in range(BoardState.BOARD_SIZE):
		for col in range(BoardState.BOARD_SIZE):
			var cell := state.get_cell(col, row)
			if cell != BoardState.EMPTY:
				var piece := _spawn_piece(col, row)
				piece.set_color_immediate(cell, PIECE_RESTING_Y)


func set_valid_moves(moves: Array[Vector2i]) -> void:
	_legal_moves.clear()
	for sq in moves:
		if BoardState.is_in_bounds(sq.x, sq.y):
			_legal_moves[sq] = true

	for row in range(BoardState.BOARD_SIZE):
		for col in range(BoardState.BOARD_SIZE):
			var idx := row * BoardState.BOARD_SIZE + col
			var sq := Vector2i(col, row)
			var mesh := _highlight_meshes[idx]
			mesh.visible = _legal_moves.has(sq)

	_refresh_highlight_materials()


func clear_valid_moves() -> void:
	_legal_moves.clear()
	for mesh in _highlight_meshes:
		mesh.visible = false


func play_move_animation(col: int, row: int, player: int, flipped: Array[Vector2i]) -> void:
	_anim_generation += 1
	var gen := _anim_generation
	_pending_tweens = 0

	var target_sq := Vector2i(col, row)
	if _pieces.has(target_sq):
		var old_piece: Variant = _pieces[target_sq]
		if is_instance_valid(old_piece):
			(old_piece as Node).queue_free()
		_pieces.erase(target_sq)

	var placed_piece := _spawn_piece(col, row)
	var place_tween := placed_piece.animate_place(player, PIECE_RESTING_Y)
	if place_tween != null:
		place_tween.finished.connect(func() -> void:
			if gen == _anim_generation:
				AudioManager.play_place_sfx()
		)
	_track_tween(place_tween, gen)

	var scheduled_sfx_steps: Dictionary = {}
	for sq in flipped:
		var flip_piece: Piece3D = _pieces.get(sq, null) as Piece3D
		if flip_piece != null and is_instance_valid(flip_piece):
			var dist := maxi(absi(sq.x - col), absi(sq.y - row))
			var delay := FLIP_START_OFFSET + FLIP_WAVE_DELAY * float(maxi(dist - 1, 0))
			var flip_tween := flip_piece.animate_flip(player, PIECE_RESTING_Y, delay)
			if not scheduled_sfx_steps.has(dist):
				scheduled_sfx_steps[dist] = true
				_schedule_flip_sfx(delay, gen)
			_track_tween(flip_tween, gen)

	if _pending_tweens == 0:
		animation_finished.emit()


func play_victory_animation(winner_color: int) -> void:
	_anim_generation += 1
	var gen := _anim_generation
	_pending_tweens = 0
	clear_valid_moves()

	var winner_entries: Array[Dictionary] = []
	var loser_entries: Array[Dictionary] = []
	for sq: Vector2i in _pieces.keys():
		var piece: Piece3D = _pieces[sq] as Piece3D
		if piece == null or not is_instance_valid(piece):
			continue
		var dist_center := Vector2(float(sq.x) - 3.5, float(sq.y) - 3.5).length()
		var entry := {"piece": piece, "dist": dist_center}
		if piece.current_color == winner_color:
			winner_entries.append(entry)
		else:
			loser_entries.append(entry)

	if winner_entries.is_empty():
		_start_victory_burn(loser_entries, gen)
		return

	var remaining := [winner_entries.size()]
	var scheduled_sfx_rings: Dictionary = {}
	for entry in winner_entries:
		var piece: Piece3D = entry["piece"] as Piece3D
		var ring := int(floor(float(entry["dist"])))
		var delay := float(ring) * VICTORY_FLIP_WAVE_DELAY
		if not scheduled_sfx_rings.has(ring):
			scheduled_sfx_rings[ring] = true
			_schedule_flip_sfx(delay, gen)
		var tw := piece.animate_celebrate_flip(PIECE_RESTING_Y, delay)
		tw.finished.connect(func() -> void:
			if gen != _anim_generation:
				return
			remaining[0] -= 1
			if remaining[0] <= 0:
				_start_victory_burn(loser_entries, gen)
		)


func _start_victory_burn(loser_entries: Array[Dictionary], gen: int) -> void:
	if gen != _anim_generation:
		return
	if loser_entries.is_empty():
		_start_victory_pause(gen)
		return

	loser_entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["dist"]) < float(b["dist"])
	)
	var remaining := [loser_entries.size()]
	for i in range(loser_entries.size()):
		var piece: Piece3D = loser_entries[i]["piece"] as Piece3D
		var delay := float(i) * VICTORY_BURN_STAGGER
		var tw := piece.animate_burn_dissolve(delay)
		tw.finished.connect(func() -> void:
			if gen != _anim_generation:
				return
			remaining[0] -= 1
			if remaining[0] <= 0:
				_start_victory_pause(gen)
		)


func _start_victory_pause(gen: int) -> void:
	if gen != _anim_generation:
		return
	var timer := get_tree().create_timer(VICTORY_PAUSE_SEC)
	timer.timeout.connect(func() -> void:
		if gen == _anim_generation:
			victory_animation_finished.emit()
	)


func _init_materials() -> void:
	_wood_frame_ns_mat = ProceduralMaterials.create_wood_frame_material(false)
	_wood_frame_ew_mat = ProceduralMaterials.create_wood_frame_material(true)
	_tile_light_mat = ProceduralMaterials.create_board_tile_material(false)
	_tile_dark_mat = ProceduralMaterials.create_board_tile_material(true)
	_grid_line_mat = ProceduralMaterials.create_grid_line_material()
	_tabletop_mat = ProceduralMaterials.create_tabletop_material()
	_black_marble_mat = ProceduralMaterials.create_black_marble_material()
	_white_marble_mat = ProceduralMaterials.create_white_marble_material()
	_highlight_mat = ProceduralMaterials.create_highlight_material(false)
	_highlight_hover_mat = ProceduralMaterials.create_highlight_material(true)


func _build_board_geometry() -> void:
	_board_root = Node3D.new()
	_board_root.name = "BoardGeometry"
	add_child(_board_root)

	# Solid dark inlay base underneath tiles so tile gaps form subtle recessed grid seams.
	var base_mesh := BoxMesh.new()
	base_mesh.size = Vector3(8.0, 0.29, 8.0)
	var base_node := MeshInstance3D.new()
	base_node.name = "BoardBase"
	base_node.mesh = base_mesh
	base_node.material_override = _grid_line_mat
	base_node.position = Vector3(0.0, -0.155, 0.0)
	_board_root.add_child(base_node)

	# 64 alternating wood tiles flush with BOARD_SURFACE_Y = 0.0.
	var tile_mesh := BoxMesh.new()
	tile_mesh.size = Vector3(TILE_SIZE - 0.04, 0.02, TILE_SIZE - 0.04)
	for row in range(BoardState.BOARD_SIZE):
		for col in range(BoardState.BOARD_SIZE):
			var tile := MeshInstance3D.new()
			tile.name = "Tile_%d_%d" % [col, row]
			tile.mesh = tile_mesh
			tile.material_override = _tile_dark_mat if ((col + row) % 2 == 1) else _tile_light_mat
			tile.position = board_to_world(col, row, BOARD_SURFACE_Y - 0.01)
			_board_root.add_child(tile)

	# 4 raised outer walnut frame rails.
	var frame_width := 0.45
	var frame_height := 0.42
	var frame_center_y := -0.09 # bottom at -0.30, top at +0.12 (proud of 0.0)

	var ns_mesh := BoxMesh.new()
	ns_mesh.size = Vector3(8.0 + frame_width * 2.0, frame_height, frame_width)

	var north_rail := MeshInstance3D.new()
	north_rail.name = "FrameNorth"
	north_rail.mesh = ns_mesh
	north_rail.material_override = _wood_frame_ns_mat
	north_rail.position = Vector3(0.0, frame_center_y, - (4.0 + frame_width * 0.5))
	_board_root.add_child(north_rail)

	var south_rail := MeshInstance3D.new()
	south_rail.name = "FrameSouth"
	south_rail.mesh = ns_mesh
	south_rail.material_override = _wood_frame_ns_mat
	south_rail.position = Vector3(0.0, frame_center_y, 4.0 + frame_width * 0.5)
	_board_root.add_child(south_rail)

	var ew_mesh := BoxMesh.new()
	ew_mesh.size = Vector3(frame_width, frame_height, 8.0)

	var west_rail := MeshInstance3D.new()
	west_rail.name = "FrameWest"
	west_rail.mesh = ew_mesh
	west_rail.material_override = _wood_frame_ew_mat
	west_rail.position = Vector3(- (4.0 + frame_width * 0.5), frame_center_y, 0.0)
	_board_root.add_child(west_rail)

	var east_rail := MeshInstance3D.new()
	east_rail.name = "FrameEast"
	east_rail.mesh = ew_mesh
	east_rail.material_override = _wood_frame_ew_mat
	east_rail.position = Vector3(4.0 + frame_width * 0.5, frame_center_y, 0.0)
	_board_root.add_child(east_rail)

	# Grounded tabletop plane beneath the wooden board so the board casts a soft shadow.
	var table_mesh := PlaneMesh.new()
	table_mesh.size = Vector2(36.0, 36.0)
	var table_node := MeshInstance3D.new()
	table_node.name = "Tabletop"
	table_node.mesh = table_mesh
	table_node.material_override = _tabletop_mat
	table_node.position = Vector3(0.0, -0.305, 0.0)
	_board_root.add_child(table_node)


func _build_highlights() -> void:
	_highlights_root = Node3D.new()
	_highlights_root.name = "Highlights"
	add_child(_highlights_root)

	var quad := PlaneMesh.new()
	quad.size = Vector2(0.9, 0.9)

	_highlight_meshes.clear()
	for row in range(BoardState.BOARD_SIZE):
		for col in range(BoardState.BOARD_SIZE):
			var hl := MeshInstance3D.new()
			hl.name = "Highlight_%d_%d" % [col, row]
			hl.mesh = quad
			hl.material_override = _highlight_mat
			hl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			hl.position = board_to_world(col, row, HIGHLIGHT_Y)
			hl.visible = false
			_highlights_root.add_child(hl)
			_highlight_meshes.append(hl)


func _spawn_piece(col: int, row: int) -> Piece3D:
	var piece := PIECE_SCENE.instantiate() as Piece3D
	piece.name = "Piece_%d_%d" % [col, row]
	var seed_vec := Vector3(
		float(col) * 3.17 + float(row) * 1.43,
		float(col + row) * 2.11,
		float(row) * 4.29 - float(col) * 1.77
	)
	piece.setup(_black_marble_mat, _white_marble_mat, seed_vec)
	piece.position = board_to_world(col, row, PIECE_RESTING_Y)
	_pieces_root.add_child(piece)
	_pieces[Vector2i(col, row)] = piece
	return piece


func _raycast_board(screen_pos: Vector2) -> Vector2i:
	var viewport := get_viewport()
	if viewport == null:
		return Vector2i(-1, -1)
	var camera := viewport.get_camera_3d()
	if camera == null:
		return Vector2i(-1, -1)
	var ray_origin := camera.project_ray_origin(screen_pos)
	var ray_dir := camera.project_ray_normal(screen_pos)
	var plane := Plane(Vector3.UP, global_position.y + BOARD_SURFACE_Y)
	var hit: Variant = plane.intersects_ray(ray_origin, ray_dir)
	if hit == null:
		return Vector2i(-1, -1)
	return world_to_board(to_local(hit as Vector3))


func _refresh_highlight_materials() -> void:
	for sq: Vector2i in _legal_moves.keys():
		var idx := sq.y * BoardState.BOARD_SIZE + sq.x
		var mesh := _highlight_meshes[idx]
		mesh.material_override = _highlight_hover_mat if (sq == _hovered_square) else _highlight_mat


func _schedule_flip_sfx(delay: float, gen: int) -> void:
	if delay <= 0.0:
		AudioManager.play_flip_sfx()
		return
	var timer := get_tree().create_timer(delay)
	timer.timeout.connect(func() -> void:
		if gen == _anim_generation:
			AudioManager.play_flip_sfx()
	)


func _track_tween(tween: Tween, gen: int) -> void:
	if tween == null:
		return
	_pending_tweens += 1
	tween.finished.connect(func() -> void: _on_tween_done(gen))


func _on_tween_done(gen: int) -> void:
	if gen != _anim_generation:
		return
	_pending_tweens -= 1
	if _pending_tweens <= 0:
		_pending_tweens = 0
		animation_finished.emit()
