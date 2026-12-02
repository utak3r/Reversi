// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Piotr 'utak3r' Borys <piotr.borys@gmail.com>

#pragma once

// ============================================================================
// Reversi (Othello) AI Engine
// by Piotr 'utak3r' Borys <piotr.borys@gmail.com>
// ============================================================================
//
// Board Representation
// --------------------
// Internally, the 8x8 board is represented as two 64-bit bitboards (`me`, `opp`),
// where bit `row * 8 + col` corresponds to square (row, col). Legal move
// generation (`get_moves`) and disc flipping (`get_flips`) use branchless
// Kogge-Stone parallel prefix bit-shifts across all 8 directions (see
// `src/core/bitboard.hpp`) with portable C++20 `<bit>` intrinsics.
//
// Difficulty Levels & Search Algorithms
// -------------------------------------
// 1. Beginner (Greedy 1-ply):
//    Evaluates all legal moves and picks one maximizing immediate flipped discs,
//    breaking ties uniformly at random via `std::mt19937`.
//
// 2. Intermediate (Shallow Alpha-Beta Negamax):
//    Runs a fixed depth-4 alpha-beta negamax search (handling pass turns and
//    terminal disc differentials) using a static 8x8 positional weight table
//    (corner bonuses +100, X-square -40 / C-square -20 penalties, edge bonuses
//    +10) plus a mobility term `5 * (my_moves - opp_moves)`.
//
// 3. Expert (Pattern-Guided Iterative Deepening + Exact Endgame Solver):
//    - Midgame (> 20 empty squares):
//      Iterative deepening with aspiration windows (+/-180 centi-discs for
//      depth >= 5), Principal Variation Search (PVS / zero-window scouting),
//      Multi-ProbCut (MPC pruning at depth >= 7), and a 1,048,576-entry
//      transposition table (lazily allocated on first Expert call). Move
//      ordering prioritizes TT moves, opponent-mobility minimization (depth >= 7),
//      two killer slots per ply, history heuristic, and static square weights.
//    - Endgame (<= 20 empty squares):
//      Runs a shallow midgame search to seed TT move ordering, an optional
//      Win/Loss/Draw (WLD, [-1, 1]) pass when `empty > 14` to tighten alpha/beta
//      bounds, and then an exact disc-differential PVS solve down to terminal
//      states with specialized 1-empty (`solve_1`) and 2-empty (`solve_2`)
//      unrolled leaf solvers and parity/mobility move ordering.
//
// Pattern Evaluator & How Weights Were Computed
// ---------------------------------------------
// Expert leaf positions are scored in centi-discs (100 = 1 disc) by
// `PatternEvaluator` (`src/core/pattern_weights.{hpp,cpp}`):
// - Features: 9 geometric pattern types across 34 board instances (4x 3x3
//   corners, 4x 8-edges, 4x row-2/3/4, 2x 8-diagonals, 4x 7/6/5-diagonals)
//   indexed in base-3 (empty/me/opp), plus 3 scalars (bias, mobility diff,
//   disc diff), separated into 4 game phases (<18, <32, <46, >=46 discs).
// - Symmetry reduction: Reflection symmetry and color-swap anti-symmetry
//   (`eval(opp, me) = -eval(me, opp)`) canonicalize pattern indices, reducing
//   the parameter count by ~4x while guaranteeing symmetric evaluation.
// - Training (`trainer.cpp`): Computed offline via 3 rounds of bootstrapped
//   self-play (~100,000 games total: Round 1 = 40k games with a hand-crafted
//   edge/stability heuristic at depth 4 + exact 10-empty endgame; Round 2 = 35k
//   games with R1 pattern weights at depth 4 + exact 12-empty; Round 3 = 25k
//   games with R2 pattern weights at depth 5 + exact 12-empty). Each sampled
//   position was labeled with the game's final disc differential and fitted via
//   AdaGrad SGD (base LR 0.25 with epoch decay, clipped gradients [-20, 20],
//   L2 lambda = 0.0003) over 14-18 epochs per round.
// - Storage: Final weights were quantized and RLE-encoded into ~35 KB of
//   printable ASCII (`PATTERN_WEIGHTS_DATA`), decoded once into heap-allocated
//   lookup tables when `PatternEvaluator` is constructed.
// ============================================================================

#include <array>
#include <cstdint>
#include <memory>

namespace reversi {

enum class Cell : int {
    Empty = 0,
    Black = 1,
    White = 2,
};

enum class Difficulty : int {
    Beginner = 0,
    Intermediate = 1,
    Expert = 2,
};

struct MoveResult {
    int row = -1;
    int col = -1;

    constexpr bool has_move() const noexcept {
        return row >= 0 && col >= 0;
    }
};

class ReversiAIEngine {
public:
    explicit ReversiAIEngine(uint32_t seed = 0xC0FFEEu);
    ~ReversiAIEngine();

    ReversiAIEngine(const ReversiAIEngine&) = delete;
    ReversiAIEngine& operator=(const ReversiAIEngine&) = delete;
    ReversiAIEngine(ReversiAIEngine&&) noexcept;
    ReversiAIEngine& operator=(ReversiAIEngine&&) noexcept;

    void set_debug_logging(bool enabled) noexcept;
    bool is_debug_logging() const noexcept;

    MoveResult compute_move(
        const std::array<int, 64>& board,
        Cell player,
        Difficulty difficulty,
        int time_budget_ms = 250);

private:
    struct Impl;
    std::unique_ptr<Impl> impl_;
};

} // namespace reversi
