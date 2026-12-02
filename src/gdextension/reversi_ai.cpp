// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Piotr 'utak3r' Borys <piotr.borys@gmail.com>

#include "gdextension/reversi_ai.hpp"

#include <array>

#include <godot_cpp/core/class_db.hpp>
#include <godot_cpp/core/error_macros.hpp>

void ReversiAI::_bind_methods() {
    godot::ClassDB::bind_method(
        godot::D_METHOD("compute_move", "board", "player", "difficulty", "time_budget_ms"),
        &ReversiAI::compute_move,
        DEFVAL(250));
    godot::ClassDB::bind_method(
        godot::D_METHOD("set_debug_logging", "enabled"),
        &ReversiAI::set_debug_logging);
    godot::ClassDB::bind_method(
        godot::D_METHOD("is_debug_logging"),
        &ReversiAI::is_debug_logging);

    BIND_CONSTANT(DIFFICULTY_BEGINNER);
    BIND_CONSTANT(DIFFICULTY_INTERMEDIATE);
    BIND_CONSTANT(DIFFICULTY_EXPERT);
    BIND_CONSTANT(CELL_EMPTY);
    BIND_CONSTANT(CELL_BLACK);
    BIND_CONSTANT(CELL_WHITE);
}

godot::Vector2i ReversiAI::compute_move(
    const godot::PackedInt32Array &board,
    int player,
    int difficulty,
    int time_budget_ms) {
    ERR_FAIL_COND_V_MSG(
        board.size() != 64,
        godot::Vector2i(-1, -1),
        "ReversiAI.compute_move: board must have exactly 64 elements.");
    ERR_FAIL_COND_V_MSG(
        player != CELL_BLACK && player != CELL_WHITE,
        godot::Vector2i(-1, -1),
        "ReversiAI.compute_move: player must be CELL_BLACK (1) or CELL_WHITE (2).");
    ERR_FAIL_COND_V_MSG(
        difficulty < DIFFICULTY_BEGINNER || difficulty > DIFFICULTY_EXPERT,
        godot::Vector2i(-1, -1),
        "ReversiAI.compute_move: difficulty must be between 0 (Beginner) and 2 (Expert).");

    std::array<int, 64> cells{};
    const int32_t *ptr = board.ptr();
    for (int i = 0; i < 64; ++i) {
        cells[static_cast<std::size_t>(i)] = static_cast<int>(ptr[i]);
    }

    const reversi::MoveResult result = engine_.compute_move(
        cells,
        static_cast<reversi::Cell>(player),
        static_cast<reversi::Difficulty>(difficulty),
        time_budget_ms);

    if (!result.has_move()) {
        return godot::Vector2i(-1, -1);
    }
    return godot::Vector2i(result.col, result.row);
}

void ReversiAI::set_debug_logging(bool enabled) {
    engine_.set_debug_logging(enabled);
}

bool ReversiAI::is_debug_logging() const {
    return engine_.is_debug_logging();
}
