// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Piotr 'utak3r' Borys <piotr.borys@gmail.com>

#pragma once

#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/packed_int32_array.hpp>
#include <godot_cpp/variant/vector2i.hpp>

#include "core/ai_engine.hpp"

class ReversiAI : public godot::RefCounted {
    GDCLASS(ReversiAI, godot::RefCounted)

public:
    enum {
        DIFFICULTY_BEGINNER = static_cast<int>(reversi::Difficulty::Beginner),
        DIFFICULTY_INTERMEDIATE = static_cast<int>(reversi::Difficulty::Intermediate),
        DIFFICULTY_EXPERT = static_cast<int>(reversi::Difficulty::Expert),
        CELL_EMPTY = static_cast<int>(reversi::Cell::Empty),
        CELL_BLACK = static_cast<int>(reversi::Cell::Black),
        CELL_WHITE = static_cast<int>(reversi::Cell::White),
    };

    ReversiAI() = default;
    ~ReversiAI() override = default;

    godot::Vector2i compute_move(
        const godot::PackedInt32Array &board,
        int player,
        int difficulty,
        int time_budget_ms = 250);

    void set_debug_logging(bool enabled);
    bool is_debug_logging() const;

protected:
    static void _bind_methods();

private:
    reversi::ReversiAIEngine engine_;
};
