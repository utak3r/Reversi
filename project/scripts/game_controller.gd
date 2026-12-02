# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Piotr 'utak3r' Borys <piotr.borys@gmail.com>

class_name GameController
extends Node3D

enum TurnState {
	WAITING_FOR_HUMAN,
	AI_THINKING,
	ANIMATING,
	PASS_BANNER,
	GAME_OVER,
}

const AI_TIME_BUDGET_MS := 250
const AI_MIN_THINK_TIME_SEC := 0.25
const PASS_DISPLAY_SEC := 1.2

@onready var board_view: BoardView = $BoardView
@onready var hud: GameHUD = $GameHUD

var _state := BoardState.new()
var _ai := ReversiAI.new()
var _turn_state: TurnState = TurnState.WAITING_FOR_HUMAN
var _current_player: int = BoardState.BLACK
var _match_generation: int = 0
var _ai_task_id: int = -1
var _ai_result: Vector2i = Vector2i(-1, -1)
var _ai_result_ready: bool = false
var _ai_task_generation: int = -1
var _ai_think_elapsed: float = 0.0
var _ai_mutex := Mutex.new()
var _pass_timer: float = 0.0


func _ready() -> void:
	board_view.square_clicked.connect(_on_square_clicked)
	board_view.animation_finished.connect(_on_animation_finished)
	board_view.victory_animation_finished.connect(_on_victory_animation_finished)
	hud.restart_requested.connect(start_new_game)
	hud.main_menu_requested.connect(_on_main_menu_requested)
	AudioManager.play_gameplay_music()
	start_new_game()


func _process(delta: float) -> void:
	if hud.is_pause_open():
		return
	if _turn_state == TurnState.PASS_BANNER:
		_pass_timer -= delta
		if _pass_timer <= 0.0:
			_pass_timer = 0.0
			_begin_turn()
	elif _turn_state == TurnState.AI_THINKING:
		_ai_think_elapsed += delta
		if (
			_ai_task_id != -1
			and WorkerThreadPool.is_task_completed(_ai_task_id)
			and _ai_think_elapsed >= AI_MIN_THINK_TIME_SEC
		):
			WorkerThreadPool.wait_for_task_completion(_ai_task_id)
			_ai_task_id = -1

			_ai_mutex.lock()
			var move := _ai_result
			var result_gen := _ai_task_generation
			var ready := _ai_result_ready
			_ai_result_ready = false
			_ai_mutex.unlock()

			if not ready or result_gen != _match_generation:
				return

			var legal := _state.get_legal_moves(_current_player)
			if legal.is_empty():
				_begin_turn()
				return

			if not legal.has(move):
				push_error(
					"GameController: AI returned illegal move %s for player %d; falling back to %s."
					% [str(move), _current_player, str(legal[0])]
				)
				move = legal[0]

			_execute_move(move.x, move.y)


func _exit_tree() -> void:
	_match_generation += 1
	_wait_for_ai_task()


func start_new_game() -> void:
	_match_generation += 1
	_wait_for_ai_task()

	_state.reset()
	_current_player = BoardState.BLACK
	_pass_timer = 0.0
	_ai_think_elapsed = 0.0

	hud.hide_overlays()
	board_view.sync_board(_state)
	var score := _state.get_score()
	hud.update_scores(score.x, score.y)
	_begin_turn()


func _is_human_turn(player: int) -> bool:
	if SettingsManager.game_mode == SettingsManager.GameMode.HUMAN_VS_HUMAN:
		return true
	return player == SettingsManager.human_color


func _begin_turn() -> void:
	var legal := _state.get_legal_moves(_current_player)
	if legal.is_empty():
		var opp := BoardState.opponent(_current_player)
		if _state.get_legal_moves(opp).is_empty():
			_enter_game_over()
		else:
			_turn_state = TurnState.PASS_BANNER
			board_view.clear_valid_moves()
			hud.show_pass_toast(
				"%s has no legal moves — Pass" % _color_name(_current_player),
				PASS_DISPLAY_SEC
			)
			_pass_timer = PASS_DISPLAY_SEC
			_current_player = opp
		return

	if _is_human_turn(_current_player):
		_turn_state = TurnState.WAITING_FOR_HUMAN
		hud.set_turn_text("%s's Turn" % _color_name(_current_player))
		board_view.set_valid_moves(legal)
	else:
		_turn_state = TurnState.AI_THINKING
		board_view.clear_valid_moves()
		hud.set_turn_text("AI Thinking... (%s)" % _color_name(_current_player))
		_start_ai_task()


func _start_ai_task() -> void:
	_wait_for_ai_task()
	_ai_think_elapsed = 0.0

	_ai_mutex.lock()
	_ai_result = Vector2i(-1, -1)
	_ai_result_ready = false
	_ai_task_generation = -1
	_ai_mutex.unlock()

	var board_copy: PackedInt32Array = _state.cells.duplicate()
	var player := _current_player
	var difficulty := SettingsManager.difficulty
	var gen := _match_generation
	_ai_task_id = WorkerThreadPool.add_task(
		_run_ai_worker.bind(board_copy, player, difficulty, AI_TIME_BUDGET_MS, gen)
	)


func _run_ai_worker(
	board_copy: PackedInt32Array,
	player: int,
	difficulty: int,
	time_budget_ms: int,
	generation: int
) -> void:
	var move: Vector2i = _ai.compute_move(board_copy, player, difficulty, time_budget_ms)
	_ai_mutex.lock()
	_ai_result = move
	_ai_task_generation = generation
	_ai_result_ready = true
	_ai_mutex.unlock()


func _wait_for_ai_task() -> void:
	if _ai_task_id != -1:
		WorkerThreadPool.wait_for_task_completion(_ai_task_id)
		_ai_task_id = -1
	_ai_mutex.lock()
	_ai_result_ready = false
	_ai_mutex.unlock()


func _on_square_clicked(col: int, row: int) -> void:
	if _turn_state != TurnState.WAITING_FOR_HUMAN or hud.is_pause_open():
		return
	if _state.get_flips(col, row, _current_player).is_empty():
		return
	_execute_move(col, row)


func _execute_move(col: int, row: int) -> void:
	var flipped := _state.apply_move(col, row, _current_player)
	_turn_state = TurnState.ANIMATING
	board_view.clear_valid_moves()
	var score := _state.get_score()
	hud.update_scores(score.x, score.y)
	board_view.play_move_animation(col, row, _current_player, flipped)


func _on_animation_finished() -> void:
	if _turn_state != TurnState.ANIMATING:
		return
	_current_player = BoardState.opponent(_current_player)
	_begin_turn()


func _enter_game_over() -> void:
	_turn_state = TurnState.GAME_OVER
	board_view.clear_valid_moves()
	var score := _state.get_score()
	hud.update_scores(score.x, score.y)
	if score.x > score.y:
		hud.set_turn_text("Black Wins!")
		board_view.play_victory_animation(BoardState.BLACK)
	elif score.y > score.x:
		hud.set_turn_text("White Wins!")
		board_view.play_victory_animation(BoardState.WHITE)
	else:
		hud.set_turn_text("It's a Draw!")
		hud.show_game_over(score.x, score.y)


func _on_victory_animation_finished() -> void:
	if _turn_state != TurnState.GAME_OVER:
		return
	var score := _state.get_score()
	hud.show_game_over(score.x, score.y)


func _on_main_menu_requested() -> void:
	_match_generation += 1
	_wait_for_ai_task()
	get_tree().change_scene_to_file("res://scenes/MainMenu.tscn")


func _color_name(player: int) -> String:
	return "Black" if player == BoardState.BLACK else "White"
