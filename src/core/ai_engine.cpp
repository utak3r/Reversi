// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Piotr 'utak3r' Borys <piotr.borys@gmail.com>

#include "core/ai_engine.hpp"

#include "core/bitboard.hpp"
#include "core/pattern_weights.hpp"

#include <algorithm>
#include <chrono>
#include <cstdlib>
#include <iostream>
#include <random>
#include <utility>
#include <vector>

namespace reversi {
namespace {

constexpr int INF = 1000000;
constexpr int MAX_MOVES = 64;

constexpr int MOVE_ORDER_WEIGHTS[64] = {
    120, -25,  20,   5,   5,  20, -25, 120,
    -25, -45,  -5,  -5,  -5,  -5, -45, -25,
     20,  -5,  15,   3,   3,  15,  -5,  20,
      5,  -5,   3,   3,   3,   3,  -5,   5,
      5,  -5,   3,   3,   3,   3,  -5,   5,
     20,  -5,  15,   3,   3,  15,  -5,  20,
    -25, -45,  -5,  -5,  -5,  -5, -45, -25,
    120, -25,  20,   5,   5,  20, -25, 120
};

constexpr int INTERMEDIATE_WEIGHTS[64] = {
    100, -20,  10,  10,  10,  10, -20, 100,
    -20, -40,  -2,  -2,  -2,  -2, -40, -20,
     10,  -2,   2,   2,   2,   2,  -2,  10,
     10,  -2,   2,   2,   2,   2,  -2,  10,
     10,  -2,   2,   2,   2,   2,  -2,  10,
     10,  -2,   2,   2,   2,   2,  -2,  10,
    -20, -40,  -2,  -2,  -2,  -2, -40, -20,
    100, -20,  10,  10,  10,  10, -20, 100
};

constexpr size_t TT_SIZE = 1u << 20; // 1,048,576 entries
constexpr size_t TT_MASK = TT_SIZE - 1;

enum Bound : uint8_t {
    NONE = 0,
    EXACT = 1,
    LOWER = 2,
    UPPER = 3
};

struct TTEntry {
    uint64_t me = 0;
    uint64_t opp = 0;
    int32_t score = 0;
    int8_t depth = -1;
    int8_t best_move = -1;
    uint8_t flags = 0; // bits 0-1: Bound, bit 2: is_endgame
};

inline uint64_t hash_board(uint64_t me, uint64_t opp) {
    uint64_t h = (me * 0x9e3779b97f4a7c15ULL) ^ (opp * 0xbf58476d1ce4e5b9ULL);
    h ^= h >> 30;
    h *= 0xbf58476d1ce4e5b9ULL;
    h ^= h >> 27;
    return h;
}

int evaluate_intermediate(uint64_t me, uint64_t opp, uint64_t my_moves) {
    int score = 0;
    uint64_t b = me;
    while (b) {
        score += INTERMEDIATE_WEIGHTS[ctz(b)];
        b &= b - 1;
    }
    b = opp;
    while (b) {
        score -= INTERMEDIATE_WEIGHTS[ctz(b)];
        b &= b - 1;
    }
    const int my_mob = popcnt(my_moves);
    const int opp_mob = popcnt(get_moves(opp, me));
    return score + 5 * (my_mob - opp_mob);
}

int intermediate_negamax(uint64_t me, uint64_t opp, int depth, int alpha, int beta, bool passed) {
    const uint64_t moves = get_moves(me, opp);
    if (moves == 0) {
        if (passed) {
            const int diff = popcnt(me) - popcnt(opp);
            if (diff > 0) return WIN_SCORE + diff;
            if (diff < 0) return -WIN_SCORE + diff;
            return 0;
        }
        return -intermediate_negamax(opp, me, depth, -beta, -alpha, true);
    }

    if (depth == 0) {
        return evaluate_intermediate(me, opp, moves);
    }

    int move_list[MAX_MOVES];
    uint64_t flip_list[MAX_MOVES];
    int move_scores[MAX_MOVES];
    int n = 0;
    uint64_t b = moves;
    while (b) {
        const int sq = ctz(b);
        const uint64_t pos = 1ULL << sq;
        move_list[n] = sq;
        flip_list[n] = get_flips(pos, me, opp);
        move_scores[n] = INTERMEDIATE_WEIGHTS[sq];
        ++n;
        b &= b - 1;
    }

    int best_score = -INF;
    for (int i = 0; i < n; ++i) {
        int best_idx = i;
        for (int j = i + 1; j < n; ++j) {
            if (move_scores[j] > move_scores[best_idx]) {
                best_idx = j;
            }
        }
        std::swap(move_list[i], move_list[best_idx]);
        std::swap(flip_list[i], flip_list[best_idx]);
        std::swap(move_scores[i], move_scores[best_idx]);

        const uint64_t pos = 1ULL << move_list[i];
        const uint64_t flips = flip_list[i];
        const int val = -intermediate_negamax(opp ^ flips, me | pos | flips, depth - 1, -beta, -alpha, false);
        if (val > best_score) {
            best_score = val;
        }
        if (best_score > alpha) {
            alpha = best_score;
        }
        if (alpha >= beta) {
            break;
        }
    }

    return best_score;
}

int compute_intermediate_move(uint64_t me, uint64_t opp, uint64_t moves) {
    if ((moves & (moves - 1)) == 0) {
        return ctz(moves);
    }

    int move_list[MAX_MOVES];
    uint64_t flip_list[MAX_MOVES];
    int move_scores[MAX_MOVES];
    int n = 0;
    uint64_t b = moves;
    while (b) {
        const int sq = ctz(b);
        const uint64_t pos = 1ULL << sq;
        move_list[n] = sq;
        flip_list[n] = get_flips(pos, me, opp);
        move_scores[n] = INTERMEDIATE_WEIGHTS[sq];
        ++n;
        b &= b - 1;
    }

    int alpha = -INF;
    const int beta = INF;
    int best_score = -INF;
    int best_sq = move_list[0];

    for (int i = 0; i < n; ++i) {
        int best_idx = i;
        for (int j = i + 1; j < n; ++j) {
            if (move_scores[j] > move_scores[best_idx]) {
                best_idx = j;
            }
        }
        std::swap(move_list[i], move_list[best_idx]);
        std::swap(flip_list[i], flip_list[best_idx]);
        std::swap(move_scores[i], move_scores[best_idx]);

        const int sq = move_list[i];
        const uint64_t pos = 1ULL << sq;
        const uint64_t flips = flip_list[i];
        const int val = -intermediate_negamax(opp ^ flips, me | pos | flips, 3, -beta, -alpha, false);
        if (val > best_score) {
            best_score = val;
            best_sq = sq;
        }
        if (best_score > alpha) {
            alpha = best_score;
        }
    }

    return best_sq;
}

struct Searcher {
    const PatternEvaluator& evaluator;
    std::vector<TTEntry>& tt;
    bool debug_logging = false;

    std::chrono::steady_clock::time_point deadline{};
    bool timed_out = false;
    uint64_t nodes = 0;
    int killer[64][2]{};
    int history[64]{};

    Searcher(const PatternEvaluator& eval, std::vector<TTEntry>& table, bool debug)
        : evaluator(eval), tt(table), debug_logging(debug) {}

    void clear_heuristics() {
        for (int i = 0; i < 64; ++i) {
            killer[i][0] = -1;
            killer[i][1] = -1;
            history[i] = 0;
        }
    }

    inline bool check_time() {
        if ((++nodes & 1023ULL) == 0) {
            if (std::chrono::steady_clock::now() >= deadline) {
                timed_out = true;
            }
        }
        return timed_out;
    }

    static inline int solve_1(uint64_t me, uint64_t opp) {
        const uint64_t last = ~(me | opp);
        const uint64_t flips = get_flips(last, me, opp);
        if (flips) return popcnt(me | last | flips) - popcnt(opp ^ flips);
        const uint64_t opp_flips = get_flips(last, opp, me);
        if (opp_flips) return popcnt(me ^ opp_flips) - popcnt(opp | last | opp_flips);
        return popcnt(me) - popcnt(opp);
    }

    static inline int solve_2(uint64_t me, uint64_t opp, int alpha, int beta, bool passed) {
        const uint64_t empty = ~(me | opp);
        const uint64_t sq1 = lsb(empty);
        const uint64_t sq2 = empty ^ sq1;

        int best = -65;
        bool moved = false;

        const uint64_t f1 = get_flips(sq1, me, opp);
        if (f1) {
            moved = true;
            const int val = -solve_1(opp ^ f1, me | sq1 | f1);
            if (val > best) best = val;
            if (best >= beta) return best;
            if (best > alpha) alpha = best;
        }
        const uint64_t f2 = get_flips(sq2, me, opp);
        if (f2) {
            moved = true;
            const int val = -solve_1(opp ^ f2, me | sq2 | f2);
            if (val > best) best = val;
            return best;
        }
        if (moved) return best;
        if (passed) return popcnt(me) - popcnt(opp);
        return -solve_2(opp, me, -beta, -alpha, true);
    }

    int endgame_solve(
        uint64_t me,
        uint64_t opp,
        int empty_cnt,
        int alpha,
        int beta,
        bool passed,
        int* out_best_move = nullptr) {
        if (empty_cnt == 2 && out_best_move == nullptr) return solve_2(me, opp, alpha, beta, passed);
        if (empty_cnt == 1) return solve_1(me, opp);
        if (empty_cnt == 0) return popcnt(me) - popcnt(opp);

        if (check_time()) return 0;

        int tt_move = -1;
        const int alpha_orig = alpha;
        TTEntry* entry_ptr = nullptr;

        if (empty_cnt >= 5) {
            const uint64_t h = hash_board(me, opp);
            entry_ptr = &tt[h & TT_MASK];
            if ((entry_ptr->flags & 4u) && (entry_ptr->flags & 3u) != NONE &&
                entry_ptr->me == me && entry_ptr->opp == opp) {
                tt_move = entry_ptr->best_move;
                const uint8_t bnd = static_cast<uint8_t>(entry_ptr->flags & 3u);
                if (bnd == EXACT) {
                    if (out_best_move != nullptr && tt_move >= 0) *out_best_move = tt_move;
                    return entry_ptr->score;
                }
                if (bnd == LOWER) alpha = std::max(alpha, static_cast<int>(entry_ptr->score));
                else if (bnd == UPPER) beta = std::min(beta, static_cast<int>(entry_ptr->score));
                if (alpha >= beta) {
                    if (out_best_move != nullptr && tt_move >= 0) *out_best_move = tt_move;
                    return entry_ptr->score;
                }
            }
        }

        const uint64_t moves = get_moves(me, opp);
        if (moves == 0) {
            if (passed) return popcnt(me) - popcnt(opp);
            return -endgame_solve(opp, me, empty_cnt, -beta, -alpha, true);
        }

        const uint64_t empty_mask = ~(me | opp);
        int move_list[MAX_MOVES];
        uint64_t flip_list[MAX_MOVES];
        int move_scores[MAX_MOVES];
        int n = 0;
        uint64_t b = moves;

        while (b) {
            const int sq = ctz(b);
            const uint64_t pos = 1ULL << sq;
            const uint64_t flips = get_flips(pos, me, opp);
            move_list[n] = sq;
            flip_list[n] = flips;

            if (sq == tt_move) {
                move_scores[n] = 100000;
            } else if (empty_cnt >= 7) {
                const int opp_mob = popcnt(get_moves(opp ^ flips, me | pos | flips));
                const int parity_bonus = ((neighbors(pos) & empty_mask) == 0) ? 48 : 0;
                move_scores[n] = -opp_mob * 16 + parity_bonus + ((pos & CORNERS) ? 40 : 0);
            } else {
                const int parity_bonus = ((neighbors(pos) & empty_mask) == 0) ? 200 : 0;
                move_scores[n] = MOVE_ORDER_WEIGHTS[sq] + parity_bonus;
            }
            ++n;
            b &= b - 1;
        }

        int best_score = -65;
        int best_sq = move_list[0];

        for (int i = 0; i < n; ++i) {
            if (empty_cnt >= 4) {
                int best_idx = i;
                for (int j = i + 1; j < n; ++j) {
                    if (move_scores[j] > move_scores[best_idx]) best_idx = j;
                }
                std::swap(move_list[i], move_list[best_idx]);
                std::swap(flip_list[i], flip_list[best_idx]);
                std::swap(move_scores[i], move_scores[best_idx]);
            }

            const int sq = move_list[i];
            const uint64_t pos = 1ULL << sq;
            const uint64_t flips = flip_list[i];
            const uint64_t next_me = opp ^ flips;
            const uint64_t next_opp = me | pos | flips;

            int val;
            if (i == 0) {
                val = -endgame_solve(next_me, next_opp, empty_cnt - 1, -beta, -alpha, false);
            } else {
                val = -endgame_solve(next_me, next_opp, empty_cnt - 1, -alpha - 1, -alpha, false);
                if (!timed_out && val > alpha && val < beta) {
                    val = -endgame_solve(next_me, next_opp, empty_cnt - 1, -beta, -alpha, false);
                }
            }
            if (timed_out) return 0;

            if (val > best_score) {
                best_score = val;
                best_sq = sq;
            }
            if (best_score > alpha) alpha = best_score;
            if (alpha >= beta) break;
        }

        if (out_best_move != nullptr) {
            *out_best_move = best_sq;
        }

        if (entry_ptr) {
            entry_ptr->me = me;
            entry_ptr->opp = opp;
            entry_ptr->score = best_score;
            entry_ptr->depth = static_cast<int8_t>(empty_cnt);
            entry_ptr->best_move = static_cast<int8_t>(best_sq);
            const uint8_t bnd = (best_score <= alpha_orig) ? UPPER : (best_score >= beta ? LOWER : EXACT);
            entry_ptr->flags = static_cast<uint8_t>(bnd | 4u);
        }

        return best_score;
    }

    int negamax(
        uint64_t me,
        uint64_t opp,
        int depth,
        int alpha,
        int beta,
        bool passed,
        bool allow_mpc = true,
        int* out_best_move = nullptr) {
        if (check_time()) return 0;

        const uint64_t moves = get_moves(me, opp);
        if (moves == 0) {
            if (passed) {
                const int diff = popcnt(me) - popcnt(opp);
                if (diff > 0) return WIN_SCORE + diff;
                if (diff < 0) return -WIN_SCORE + diff;
                return 0;
            }
            return -negamax(opp, me, depth, -beta, -alpha, true, allow_mpc);
        }

        if (depth == 0) {
            return evaluator.evaluate(me, opp, moves);
        }

        const int alpha_orig = alpha;
        int tt_move = -1;
        TTEntry* entry_ptr = nullptr;

        if (depth >= 2) {
            const uint64_t h = hash_board(me, opp);
            entry_ptr = &tt[h & TT_MASK];
            if (!(entry_ptr->flags & 4u) && (entry_ptr->flags & 3u) != NONE &&
                entry_ptr->me == me && entry_ptr->opp == opp) {
                tt_move = entry_ptr->best_move;
                if (entry_ptr->depth >= depth) {
                    const uint8_t bnd = static_cast<uint8_t>(entry_ptr->flags & 3u);
                    if (bnd == EXACT) {
                        if (out_best_move != nullptr && tt_move >= 0) *out_best_move = tt_move;
                        return entry_ptr->score;
                    }
                    if (bnd == LOWER) alpha = std::max(alpha, static_cast<int>(entry_ptr->score));
                    else if (bnd == UPPER) beta = std::min(beta, static_cast<int>(entry_ptr->score));
                    if (alpha >= beta) {
                        if (out_best_move != nullptr && tt_move >= 0) *out_best_move = tt_move;
                        return entry_ptr->score;
                    }
                }
            }
        }

        // ProbCut (MPC): calibrated in centi-discs (100 = 1 disc)
        if (allow_mpc && depth >= 7 && beta - alpha == 1 && std::abs(beta) < WIN_SCORE - 1000) {
            const int shallow_d = depth - 4;
            const int margin = 350 + 35 * depth;
            int bound = beta + margin;
            int s_val = negamax(me, opp, shallow_d, bound - 1, bound, passed, false);
            if (timed_out) return 0;
            if (s_val >= bound) return beta;

            bound = alpha - margin;
            s_val = negamax(me, opp, shallow_d, bound, bound + 1, passed, false);
            if (timed_out) return 0;
            if (s_val <= bound) return alpha;
        }

        int move_list[MAX_MOVES];
        uint64_t flip_list[MAX_MOVES];
        int move_scores[MAX_MOVES];
        int n = 0;
        uint64_t b = moves;
        const int k0 = killer[depth][0];
        const int k1 = killer[depth][1];

        while (b) {
            const int sq = ctz(b);
            const uint64_t pos = 1ULL << sq;
            const uint64_t flips = get_flips(pos, me, opp);
            move_list[n] = sq;
            flip_list[n] = flips;

            if (sq == tt_move) {
                move_scores[n] = 1000000;
            } else if (depth >= 7) {
                const int opp_mob = popcnt(get_moves(opp ^ flips, me | pos | flips));
                move_scores[n] = 10000 + MOVE_ORDER_WEIGHTS[sq] * 4 - opp_mob * 14;
            } else if (sq == k0) {
                move_scores[n] = 50000;
            } else if (sq == k1) {
                move_scores[n] = 40000;
            } else {
                move_scores[n] = MOVE_ORDER_WEIGHTS[sq] * 8 + std::min(history[sq], 10000);
            }
            ++n;
            b &= b - 1;
        }

        int best_score = -INF;
        int best_sq = move_list[0];

        for (int i = 0; i < n; ++i) {
            int best_idx = i;
            for (int j = i + 1; j < n; ++j) {
                if (move_scores[j] > move_scores[best_idx]) best_idx = j;
            }
            std::swap(move_list[i], move_list[best_idx]);
            std::swap(flip_list[i], flip_list[best_idx]);
            std::swap(move_scores[i], move_scores[best_idx]);

            const int sq = move_list[i];
            const uint64_t pos = 1ULL << sq;
            const uint64_t flips = flip_list[i];
            const uint64_t next_me = opp ^ flips;
            const uint64_t next_opp = me | pos | flips;

            int val;
            if (i == 0) {
                val = -negamax(next_me, next_opp, depth - 1, -beta, -alpha, false, allow_mpc);
            } else {
                val = -negamax(next_me, next_opp, depth - 1, -alpha - 1, -alpha, false, allow_mpc);
                if (!timed_out && val > alpha && val < beta) {
                    val = -negamax(next_me, next_opp, depth - 1, -beta, -alpha, false, allow_mpc);
                }
            }
            if (timed_out) return 0;

            if (val > best_score) {
                best_score = val;
                best_sq = sq;
            }
            if (best_score > alpha) alpha = best_score;
            if (alpha >= beta) {
                if (sq != killer[depth][0]) {
                    killer[depth][1] = killer[depth][0];
                    killer[depth][0] = sq;
                }
                history[sq] += depth * depth;
                break;
            }
        }

        if (out_best_move != nullptr) {
            *out_best_move = best_sq;
        }

        if (entry_ptr) {
            const bool same_pos = (entry_ptr->me == me && entry_ptr->opp == opp);
            const bool is_endgame_entry = (entry_ptr->flags & 4u) != 0;
            if (!same_pos || (!is_endgame_entry && entry_ptr->depth <= depth)) {
                entry_ptr->me = me;
                entry_ptr->opp = opp;
                entry_ptr->score = best_score;
                entry_ptr->depth = static_cast<int8_t>(depth);
                entry_ptr->best_move = static_cast<int8_t>(best_sq);
                const uint8_t bnd = (best_score <= alpha_orig) ? UPPER : (best_score >= beta ? LOWER : EXACT);
                entry_ptr->flags = bnd;
            }
        }

        return best_score;
    }

    int find_best_move(uint64_t me, uint64_t opp, int time_limit_ms) {
        deadline = std::chrono::steady_clock::now() + std::chrono::milliseconds(time_limit_ms);
        timed_out = false;
        nodes = 0;
        clear_heuristics();

        const uint64_t moves = get_moves(me, opp);
        if (moves == 0) return -1;
        if ((moves & (moves - 1)) == 0) return ctz(moves);

        const int empty = 64 - popcnt(me | opp);
        int best_move = ctz(moves);

        // Endgame exact solver when <= 20 empty squares
        if (empty <= 20) {
            int root_move = -1;
            negamax(me, opp, std::min(7, empty), -INF, INF, false, true, &root_move);
            if (!timed_out && root_move >= 0) {
                best_move = root_move;
            }

            int wld = 0;
            bool wld_done = false;
            if (!timed_out && empty > 14) {
                root_move = -1;
                wld = endgame_solve(me, opp, empty, -1, 1, false, &root_move);
                if (!timed_out) {
                    wld_done = true;
                    if (root_move >= 0) {
                        best_move = root_move;
                    }
                }
            }

            if (!timed_out) {
                int lo = -64;
                int hi = 64;
                if (wld_done) {
                    if (wld > 0) lo = 0;
                    else if (wld < 0) hi = 0;
                }
                root_move = -1;
                const int diff = endgame_solve(me, opp, empty, lo, hi, false, &root_move);
                if (!timed_out) {
                    if (root_move >= 0) {
                        best_move = root_move;
                    }
                    if (debug_logging) {
                        std::cerr << "ENDGAME exact empty=" << empty << " diff=" << diff << " nodes=" << nodes << "\n";
                    }
                    return best_move;
                }
            }
            if (debug_logging) {
                std::cerr << "ENDGAME wld=" << (wld_done ? wld : 99) << " empty=" << empty << " nodes=" << nodes << "\n";
            }
            return best_move;
        }

        // Midgame iterative deepening with aspiration windows
        int prev_score = 0;
        int reached_depth = 0;
        for (int depth = 1; depth <= empty; ++depth) {
            int alpha = -INF;
            int beta = INF;
            if (depth >= 5) {
                alpha = prev_score - 180;
                beta = prev_score + 180;
            }

            int root_move = -1;
            int val = negamax(me, opp, depth, alpha, beta, false, true, &root_move);
            if (!timed_out && (val <= alpha || val >= beta)) {
                root_move = -1;
                val = negamax(me, opp, depth, -INF, INF, false, true, &root_move);
            }
            if (timed_out) break;

            prev_score = val;
            reached_depth = depth;

            if (root_move >= 0) {
                best_move = root_move;
            }
            if (std::abs(val) >= WIN_SCORE - 100) break;
        }
        if (debug_logging) {
            std::cerr << "MID d=" << reached_depth << " score=" << prev_score << " nodes=" << nodes << "\n";
        }
        return best_move;
    }
};

} // namespace

struct ReversiAIEngine::Impl {
    PatternEvaluator evaluator;
    std::vector<TTEntry> tt;
    std::mt19937 rng;
    bool debug_logging = false;

    explicit Impl(uint32_t seed)
        : evaluator(), tt(), rng(seed), debug_logging(false) {}

    int compute_beginner_move(uint64_t me, uint64_t opp, uint64_t moves) {
        int best_moves[64];
        int count = 0;
        int max_flips = -1;

        uint64_t b = moves;
        while (b) {
            const int sq = ctz(b);
            const uint64_t pos = 1ULL << sq;
            const int flips = popcnt(get_flips(pos, me, opp));
            if (flips > max_flips) {
                max_flips = flips;
                best_moves[0] = sq;
                count = 1;
            } else if (flips == max_flips) {
                best_moves[count++] = sq;
            }
            b &= b - 1;
        }

        if (count == 1) {
            return best_moves[0];
        }
        std::uniform_int_distribution<int> dist(0, count - 1);
        return best_moves[dist(rng)];
    }
};

ReversiAIEngine::ReversiAIEngine(uint32_t seed)
    : impl_(std::make_unique<Impl>(seed)) {}

ReversiAIEngine::~ReversiAIEngine() = default;

ReversiAIEngine::ReversiAIEngine(ReversiAIEngine&&) noexcept = default;
ReversiAIEngine& ReversiAIEngine::operator=(ReversiAIEngine&&) noexcept = default;

void ReversiAIEngine::set_debug_logging(bool enabled) noexcept {
    if (impl_) {
        impl_->debug_logging = enabled;
    }
}

bool ReversiAIEngine::is_debug_logging() const noexcept {
    return impl_ ? impl_->debug_logging : false;
}

MoveResult ReversiAIEngine::compute_move(
    const std::array<int, 64>& board,
    Cell player,
    Difficulty difficulty,
    int time_budget_ms) {
    if (!impl_) {
        return MoveResult{};
    }

    if (player != Cell::Black && player != Cell::White) {
        return MoveResult{};
    }

    if (difficulty != Difficulty::Beginner &&
        difficulty != Difficulty::Intermediate &&
        difficulty != Difficulty::Expert) {
        return MoveResult{};
    }

    const int clamped_budget_ms = std::max(1, time_budget_ms);

    uint64_t black_bb = 0;
    uint64_t white_bb = 0;
    for (int i = 0; i < 64; ++i) {
        const int cell_value = board[static_cast<size_t>(i)];
        if (cell_value == static_cast<int>(Cell::Black)) {
            black_bb |= (1ULL << i);
        } else if (cell_value == static_cast<int>(Cell::White)) {
            white_bb |= (1ULL << i);
        } else if (cell_value != static_cast<int>(Cell::Empty)) {
            return MoveResult{};
        }
    }

    const uint64_t me = (player == Cell::Black) ? black_bb : white_bb;
    const uint64_t opp = (player == Cell::Black) ? white_bb : black_bb;
    const uint64_t moves = get_moves(me, opp);
    if (moves == 0) {
        return MoveResult{};
    }

    int sq = -1;
    switch (difficulty) {
        case Difficulty::Beginner:
            sq = impl_->compute_beginner_move(me, opp, moves);
            break;
        case Difficulty::Intermediate:
            sq = compute_intermediate_move(me, opp, moves);
            break;
        case Difficulty::Expert: {
            if (impl_->tt.empty()) {
                impl_->tt.resize(TT_SIZE);
            }
            Searcher searcher(impl_->evaluator, impl_->tt, impl_->debug_logging);
            sq = searcher.find_best_move(me, opp, clamped_budget_ms);
            break;
        }
    }

    if (sq < 0 || sq >= 64) {
        return MoveResult{};
    }
    return MoveResult{ sq >> 3, sq & 7 };
}

} // namespace reversi
