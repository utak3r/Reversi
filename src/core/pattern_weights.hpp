// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Piotr 'utak3r' Borys <piotr.borys@gmail.com>

#pragma once

#include <array>
#include <cstdint>
#include <vector>

namespace reversi {

constexpr int WIN_SCORE = 500000;

class PatternEvaluator {
public:
    static constexpr int NUM_PHASES = 4;
    static constexpr int NUM_PATTERNS = 9;
    static constexpr int NUM_SCALARS = 3;

    PatternEvaluator();

    int evaluate(uint64_t me, uint64_t opp, uint64_t my_moves) const;

private:
    std::array<uint16_t, 256> byte_to_tern_{};
    std::array<std::array<std::vector<int16_t>, NUM_PATTERNS>, NUM_PHASES> eval_w_{};
    std::array<std::array<int16_t, NUM_SCALARS>, NUM_PHASES> scalar_w_{};
};

} // namespace reversi
