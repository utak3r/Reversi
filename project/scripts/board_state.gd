# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Piotr 'utak3r' Borys <piotr.borys@gmail.com>

class_name BoardState
extends RefCounted

const EMPTY := 0
const BLACK := 1
const WHITE := 2
const BOARD_SIZE := 8

const DIRECTIONS: Array[Vector2i] = [
	Vector2i(-1, -1),
	Vector2i(0, -1),
	Vector2i(1, -1),
	Vector2i(-1, 0),
	Vector2i(1, 0),
	Vector2i(-1, 1),
	Vector2i(0, 1),
	Vector2i(1, 1),
]

var cells: PackedInt32Array = PackedInt32Array()


func _init() -> void:
	reset()


func reset() -> void:
	cells.resize(BOARD_SIZE * BOARD_SIZE)
	cells.fill(EMPTY)
	set_cell(3, 3, WHITE)
	set_cell(4, 4, WHITE)
	set_cell(4, 3, BLACK)
	set_cell(3, 4, BLACK)


func clone() -> BoardState:
	var copy := BoardState.new()
	copy.cells = cells.duplicate()
	return copy


static func is_in_bounds(col: int, row: int) -> bool:
	return col >= 0 and col < BOARD_SIZE and row >= 0 and row < BOARD_SIZE


static func opponent(player: int) -> int:
	if player == BLACK:
		return WHITE
	if player == WHITE:
		return BLACK
	return EMPTY


func get_cell(col: int, row: int) -> int:
	if not is_in_bounds(col, row):
		return EMPTY
	return cells[row * BOARD_SIZE + col]


func set_cell(col: int, row: int, value: int) -> void:
	if not is_in_bounds(col, row):
		return
	cells[row * BOARD_SIZE + col] = value


func get_flips(col: int, row: int, player: int) -> Array[Vector2i]:
	var flips: Array[Vector2i] = []
	var opp := opponent(player)
	if opp == EMPTY or not is_in_bounds(col, row):
		return flips
	if get_cell(col, row) != EMPTY:
		return flips

	for dir in DIRECTIONS:
		var line: Array[Vector2i] = []
		var c := col + dir.x
		var r := row + dir.y
		while is_in_bounds(c, r) and get_cell(c, r) == opp:
			line.append(Vector2i(c, r))
			c += dir.x
			r += dir.y
		if not line.is_empty() and is_in_bounds(c, r) and get_cell(c, r) == player:
			flips.append_array(line)

	return flips


func get_legal_moves(player: int) -> Array[Vector2i]:
	var moves: Array[Vector2i] = []
	if opponent(player) == EMPTY:
		return moves
	for row in range(BOARD_SIZE):
		for col in range(BOARD_SIZE):
			if get_cell(col, row) == EMPTY and not get_flips(col, row, player).is_empty():
				moves.append(Vector2i(col, row))
	return moves


func apply_move(col: int, row: int, player: int) -> Array[Vector2i]:
	var flips := get_flips(col, row, player)
	if flips.is_empty():
		return flips
	set_cell(col, row, player)
	for pos in flips:
		set_cell(pos.x, pos.y, player)
	return flips


func get_score() -> Vector2i:
	var black_count := 0
	var white_count := 0
	for cell in cells:
		if cell == BLACK:
			black_count += 1
		elif cell == WHITE:
			white_count += 1
	return Vector2i(black_count, white_count)


func is_game_over() -> bool:
	return get_legal_moves(BLACK).is_empty() and get_legal_moves(WHITE).is_empty()
