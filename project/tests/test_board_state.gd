# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Piotr 'utak3r' Borys <piotr.borys@gmail.com>

extends SceneTree

const BoardStateScript = preload("res://scripts/board_state.gd")

var _failures: int = 0


func _assert(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: " + message)


func _init() -> void:
	_test_initial_setup()
	_test_apply_move()
	_test_illegal_moves()
	_test_multi_directional_flips()
	_test_pass_detection()
	_test_game_over_detection()
	_test_gdextension_ai()

	if _failures > 0:
		printerr("TESTS FAILED: %d failure(s)." % _failures)
		quit(1)
	else:
		print("ALL TESTS PASSED.")
		quit(0)


func _test_initial_setup() -> void:
	var state := BoardStateScript.new()
	_assert(state.get_score() == Vector2i(2, 2), "Initial score should be (2, 2), got %s" % str(state.get_score()))

	var moves: Array[Vector2i] = state.get_legal_moves(BoardStateScript.BLACK)
	_assert(moves.size() == 4, "Black should have 4 initial legal moves, got %d" % moves.size())

	var expected: Array[Vector2i] = [
		Vector2i(3, 2),
		Vector2i(2, 3),
		Vector2i(5, 4),
		Vector2i(4, 5),
	]
	for pos in expected:
		_assert(pos in moves, "Expected initial legal move %s in %s" % [str(pos), str(moves)])


func _test_apply_move() -> void:
	var state := BoardStateScript.new()
	var flips: Array[Vector2i] = state.apply_move(3, 2, BoardStateScript.BLACK)
	_assert(flips.size() == 1 and flips[0] == Vector2i(3, 3), "apply_move(3, 2, BLACK) should flip [(3, 3)], got %s" % str(flips))
	_assert(state.get_cell(3, 2) == BoardStateScript.BLACK, "Cell (3, 2) should be BLACK after move")
	_assert(state.get_cell(3, 3) == BoardStateScript.BLACK, "Cell (3, 3) should be flipped to BLACK")
	_assert(state.get_score() == Vector2i(4, 1), "Score after (3, 2) should be (4, 1), got %s" % str(state.get_score()))


func _test_illegal_moves() -> void:
	var state := BoardStateScript.new()
	var before := state.cells.duplicate()

	var occupied_flips := state.apply_move(3, 3, BoardStateScript.BLACK)
	_assert(occupied_flips.is_empty(), "Occupied square move should return empty flips")
	_assert(state.cells == before, "Board should be unchanged after occupied square move")

	var oob_flips := state.apply_move(-1, 0, BoardStateScript.BLACK)
	_assert(oob_flips.is_empty(), "Out-of-bounds move (-1, 0) should return empty flips")
	var oob_flips2 := state.apply_move(8, 8, BoardStateScript.BLACK)
	_assert(oob_flips2.is_empty(), "Out-of-bounds move (8, 8) should return empty flips")
	_assert(state.cells == before, "Board should be unchanged after out-of-bounds move")

	var non_flipping := state.apply_move(0, 0, BoardStateScript.BLACK)
	_assert(non_flipping.is_empty(), "Non-flipping square (0, 0) should return empty flips")
	_assert(state.cells == before, "Board should be unchanged after non-flipping move")


func _test_multi_directional_flips() -> void:
	var state := BoardStateScript.new()
	state.cells.fill(BoardStateScript.EMPTY)

	# Set up a position where Black playing at (2, 2) flips:
	# - East: (3, 2) with anchor (4, 2)
	# - South: (2, 3) with anchor (2, 4)
	# - South-East: (3, 3) with anchor (4, 4)
	state.set_cell(3, 2, BoardStateScript.WHITE)
	state.set_cell(4, 2, BoardStateScript.BLACK)

	state.set_cell(2, 3, BoardStateScript.WHITE)
	state.set_cell(2, 4, BoardStateScript.BLACK)

	state.set_cell(3, 3, BoardStateScript.WHITE)
	state.set_cell(4, 4, BoardStateScript.BLACK)

	var flips := state.apply_move(2, 2, BoardStateScript.BLACK)
	_assert(flips.size() == 3, "Multi-directional move should flip 3 discs, got %d (%s)" % [flips.size(), str(flips)])
	_assert(Vector2i(3, 2) in flips, "Expected (3, 2) to be flipped")
	_assert(Vector2i(2, 3) in flips, "Expected (2, 3) to be flipped")
	_assert(Vector2i(3, 3) in flips, "Expected (3, 3) to be flipped")
	_assert(state.get_score() == Vector2i(7, 0), "Score after multi-directional flip should be (7, 0), got %s" % str(state.get_score()))


func _test_pass_detection() -> void:
	var state := BoardStateScript.new()
	state.cells.fill(BoardStateScript.EMPTY)

	# Row 0: [BLACK, WHITE, WHITE, EMPTY, ...]
	# Black can play at (3, 0) to flip (1, 0) and (2, 0).
	# White has no legal moves because (0, 0) is at the edge and there is no empty square to its left.
	state.set_cell(0, 0, BoardStateScript.BLACK)
	state.set_cell(1, 0, BoardStateScript.WHITE)
	state.set_cell(2, 0, BoardStateScript.WHITE)

	_assert(state.get_legal_moves(BoardStateScript.WHITE).is_empty(), "White should have 0 legal moves")
	_assert(state.get_legal_moves(BoardStateScript.BLACK).size() == 1, "Black should have 1 legal move")
	_assert(not state.is_game_over(), "Game should not be over when one player still has legal moves")


func _test_game_over_detection() -> void:
	var state := BoardStateScript.new()
	state.cells.fill(BoardStateScript.EMPTY)

	# Only Black discs on board -> neither player has legal moves.
	state.set_cell(3, 3, BoardStateScript.BLACK)
	state.set_cell(4, 4, BoardStateScript.BLACK)

	_assert(state.get_legal_moves(BoardStateScript.BLACK).is_empty(), "Black should have 0 legal moves")
	_assert(state.get_legal_moves(BoardStateScript.WHITE).is_empty(), "White should have 0 legal moves")
	_assert(state.is_game_over(), "Game should be over when neither player has legal moves")


func _test_gdextension_ai() -> void:
	_assert(ClassDB.class_exists("ReversiAI"), "GDExtension class 'ReversiAI' must be registered in ClassDB")
	if not ClassDB.class_exists("ReversiAI"):
		return

	var ai := ReversiAI.new()
	_assert(ai != null, "ReversiAI.new() should return a valid instance")
	if ai == null:
		return

	var state := BoardStateScript.new()
	var legal_moves := state.get_legal_moves(BoardStateScript.BLACK)

	for diff in [ReversiAI.DIFFICULTY_BEGINNER, ReversiAI.DIFFICULTY_INTERMEDIATE, ReversiAI.DIFFICULTY_EXPERT]:
		var move: Vector2i = ai.compute_move(state.cells, BoardStateScript.BLACK, diff)
		_assert(move in legal_moves, "AI move %s for difficulty %d must be in legal moves %s" % [str(move), diff, str(legal_moves)])

	var no_move_state := BoardStateScript.new()
	no_move_state.cells.fill(BoardStateScript.EMPTY)
	no_move_state.set_cell(0, 0, BoardStateScript.BLACK)
	var pass_move: Vector2i = ai.compute_move(no_move_state.cells, BoardStateScript.BLACK, ReversiAI.DIFFICULTY_BEGINNER)
	_assert(pass_move == Vector2i(-1, -1), "AI should return (-1, -1) when no legal moves exist, got %s" % str(pass_move))
