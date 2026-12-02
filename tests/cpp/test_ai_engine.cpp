#include "core/ai_engine.hpp"
#include "core/bitboard.hpp"
#include "core/pattern_weights.hpp"

#include <array>
#include <cstdlib>
#include <cstdint>
#include <iostream>
#include <sstream>

namespace {

int g_failures = 0;

void check_impl(bool condition, const char* expr, const char* file, int line) {
    if (!condition) {
        std::cerr << "FAIL [" << file << ":" << line << "]: " << expr << "\n";
        ++g_failures;
    }
}

#define CHECK(expr) check_impl((expr), #expr, __FILE__, __LINE__)

constexpr uint64_t bit_at(int x, int y) {
    return 1ULL << (y * 8 + x);
}

void test_bit_helpers_boundary_values() {
    CHECK(reversi::popcnt(0ULL) == 0);
    CHECK(reversi::popcnt(1ULL) == 1);
    CHECK(reversi::popcnt(1ULL << 63) == 1);
    CHECK(reversi::popcnt(~0ULL) == 64);

    CHECK(reversi::ctz(0ULL) == 64);
    CHECK(reversi::ctz(1ULL) == 0);
    CHECK(reversi::ctz(1ULL << 63) == 63);
    CHECK(reversi::ctz(~0ULL) == 0);

    CHECK(reversi::lsb(0ULL) == 0ULL);
    CHECK(reversi::lsb(1ULL) == 1ULL);
    CHECK(reversi::lsb(1ULL << 63) == (1ULL << 63));
    CHECK(reversi::lsb(~0ULL) == 1ULL);
    CHECK(reversi::lsb((1ULL << 12) | (1ULL << 40)) == (1ULL << 12));
}

void test_neighbors() {
    CHECK(reversi::neighbors(0ULL) == 0ULL);

    // Top-left corner (0,0) has 3 neighbors: (1,0), (0,1), (1,1)
    uint64_t expected_corner = bit_at(1, 0) | bit_at(0, 1) | bit_at(1, 1);
    CHECK(reversi::neighbors(bit_at(0, 0)) == expected_corner);

    // Right edge (7,0) must not wrap to (0,1)
    uint64_t expected_h_corner = bit_at(6, 0) | bit_at(6, 1) | bit_at(7, 1);
    CHECK(reversi::neighbors(bit_at(7, 0)) == expected_h_corner);
}

void test_opening_board_moves_and_flips() {
    // White at (3,3)=27, (4,4)=36; Black at (4,3)=28, (3,4)=35
    const uint64_t white = bit_at(3, 3) | bit_at(4, 4);
    const uint64_t black = bit_at(4, 3) | bit_at(3, 4);

    CHECK(white == ((1ULL << 27) | (1ULL << 36)));
    CHECK(black == ((1ULL << 28) | (1ULL << 35)));

    const uint64_t black_moves = reversi::get_moves(black, white);
    const uint64_t expected_moves =
        bit_at(3, 2) | bit_at(2, 3) | bit_at(5, 4) | bit_at(4, 5);

    CHECK(reversi::popcnt(black_moves) == 4);
    CHECK(black_moves == expected_moves);
    CHECK(expected_moves == ((1ULL << 19) | (1ULL << 26) | (1ULL << 37) | (1ULL << 44)));

    // Playing (3,2) = bit 19 flips (3,3) = bit 27
    const uint64_t flips = reversi::get_flips(1ULL << 19, black, white);
    CHECK(flips == (1ULL << 27));

    // Illegal square flips nothing
    CHECK(reversi::get_flips(bit_at(0, 0), black, white) == 0ULL);
}

void test_multidirectional_flips_and_no_wrap() {
    // Place Black at (3,3) flanking White in 4 directions simultaneously:
    //   East:  (4,3) White, (5,3) Black
    //   West:  (2,3) White, (1,3) White, (0,3) Black
    //   South: (3,4) White, (3,5) Black
    //   NE:    (4,2) White, (5,1) White, (6,0) Black
    //   NW:    (2,2) White, (1,1) Empty -> must NOT flip
    const uint64_t me =
        bit_at(5, 3) | bit_at(0, 3) | bit_at(3, 5) | bit_at(6, 0);
    const uint64_t opp =
        bit_at(4, 3) | bit_at(2, 3) | bit_at(1, 3) | bit_at(3, 4) |
        bit_at(4, 2) | bit_at(5, 1) | bit_at(2, 2);

    const uint64_t move = bit_at(3, 3);
    CHECK((reversi::get_moves(me, opp) & move) != 0ULL);

    const uint64_t flips = reversi::get_flips(move, me, opp);
    const uint64_t expected_flips =
        bit_at(4, 3) | bit_at(2, 3) | bit_at(1, 3) | bit_at(3, 4) |
        bit_at(4, 2) | bit_at(5, 1);

    CHECK(flips == expected_flips);

    // Ensure no horizontal wrap-around from H-file (7,0) to A-file (0,1)
    const uint64_t wrap_me = bit_at(6, 0);
    const uint64_t wrap_opp = bit_at(7, 0);
    CHECK((reversi::get_moves(wrap_me, wrap_opp) & bit_at(0, 1)) == 0ULL);
    CHECK(reversi::get_flips(bit_at(0, 1), wrap_me, wrap_opp) == 0ULL);
}

void test_pattern_evaluator() {
    // Stack-allocated to verify heap-backed weight storage (no stack overflow)
    reversi::PatternEvaluator eval;

    // Opening board for Black
    const uint64_t white = bit_at(3, 3) | bit_at(4, 4);
    const uint64_t black = bit_at(4, 3) | bit_at(3, 4);
    const uint64_t black_moves = reversi::get_moves(black, white);
    const int opening_score = eval.evaluate(black, white, black_moves);
    CHECK(std::abs(opening_score) < 5000);

    // Realistic midgame position (36 discs, phase 2):
    // 4x4 center + 4 corners + connecting diagonal/edge discs so corners are in-distribution.
    const uint64_t center_a =
        bit_at(2, 2) | bit_at(3, 2) | bit_at(4, 2) | bit_at(5, 2) |
        bit_at(2, 3) | bit_at(3, 3) | bit_at(4, 3) | bit_at(5, 3) |
        bit_at(1, 1) | bit_at(6, 1) | bit_at(1, 6) | bit_at(6, 6) |
        bit_at(0, 1) | bit_at(1, 0) | bit_at(7, 6) | bit_at(6, 7);
    const uint64_t center_b =
        bit_at(2, 4) | bit_at(3, 4) | bit_at(4, 4) | bit_at(5, 4) |
        bit_at(2, 5) | bit_at(3, 5) | bit_at(4, 5) | bit_at(5, 5) |
        bit_at(0, 2) | bit_at(2, 0) | bit_at(7, 5) | bit_at(5, 7) |
        bit_at(0, 5) | bit_at(5, 0) | bit_at(7, 2) | bit_at(2, 7);

    const uint64_t me_corners = center_a | reversi::CORNERS;
    const uint64_t opp_no_corners = center_b;
    const int score_me_corners =
        eval.evaluate(me_corners, opp_no_corners, reversi::get_moves(me_corners, opp_no_corners));

    const uint64_t me_no_corners = center_b;
    const uint64_t opp_corners = center_a | reversi::CORNERS;
    const int score_opp_corners =
        eval.evaluate(me_no_corners, opp_corners, reversi::get_moves(me_no_corners, opp_corners));

    CHECK(score_me_corners > score_opp_corners);
}

std::array<int, 64> make_opening_board() {
    std::array<int, 64> board{};
    board[3 * 8 + 3] = static_cast<int>(reversi::Cell::White);
    board[4 * 8 + 4] = static_cast<int>(reversi::Cell::White);
    board[3 * 8 + 4] = static_cast<int>(reversi::Cell::Black);
    board[4 * 8 + 3] = static_cast<int>(reversi::Cell::Black);
    return board;
}

uint64_t board_to_bb(const std::array<int, 64>& board, reversi::Cell cell) {
    uint64_t bb = 0;
    for (int i = 0; i < 64; ++i) {
        if (board[static_cast<size_t>(i)] == static_cast<int>(cell)) {
            bb |= (1ULL << i);
        }
    }
    return bb;
}

bool is_legal_move(const std::array<int, 64>& board, reversi::Cell player, reversi::MoveResult move) {
    if (!move.has_move() || move.row < 0 || move.row >= 8 || move.col < 0 || move.col >= 8) {
        return false;
    }
    const reversi::Cell opponent = (player == reversi::Cell::Black) ? reversi::Cell::White : reversi::Cell::Black;
    const uint64_t me = board_to_bb(board, player);
    const uint64_t opp = board_to_bb(board, opponent);
    const uint64_t legal = reversi::get_moves(me, opp);
    const uint64_t bit = 1ULL << (move.row * 8 + move.col);
    return (legal & bit) != 0ULL;
}

void test_opening_moves_all_difficulties() {
    reversi::ReversiAIEngine engine(42u);
    const std::array<int, 64> board = make_opening_board();

    const reversi::Difficulty difficulties[] = {
        reversi::Difficulty::Beginner,
        reversi::Difficulty::Intermediate,
        reversi::Difficulty::Expert,
    };
    const reversi::Cell players[] = {
        reversi::Cell::Black,
        reversi::Cell::White,
    };

    for (reversi::Difficulty diff : difficulties) {
        for (reversi::Cell player : players) {
            const reversi::MoveResult move = engine.compute_move(board, player, diff, 50);
            CHECK(move.has_move());
            CHECK(is_legal_move(board, player, move));
        }
    }
}

void test_no_legal_moves_returns_invalid() {
    reversi::ReversiAIEngine engine(42u);
    // Board with only Black discs and empty squares -> neither player has a legal move
    std::array<int, 64> board{};
    board[3 * 8 + 3] = static_cast<int>(reversi::Cell::Black);
    board[3 * 8 + 4] = static_cast<int>(reversi::Cell::Black);

    for (reversi::Difficulty diff : {
             reversi::Difficulty::Beginner,
             reversi::Difficulty::Intermediate,
             reversi::Difficulty::Expert}) {
        const reversi::MoveResult move = engine.compute_move(board, reversi::Cell::Black, diff, 50);
        CHECK(!move.has_move());
        CHECK(move.row == -1);
        CHECK(move.col == -1);
    }
}

void test_invalid_inputs() {
    reversi::ReversiAIEngine engine(42u);
    const std::array<int, 64> opening = make_opening_board();

    const reversi::MoveResult empty_player =
        engine.compute_move(opening, reversi::Cell::Empty, reversi::Difficulty::Beginner, 50);
    CHECK(!empty_player.has_move());
    CHECK(empty_player.row == -1 && empty_player.col == -1);

    const reversi::MoveResult invalid_player =
        engine.compute_move(opening, static_cast<reversi::Cell>(99), reversi::Difficulty::Intermediate, 50);
    CHECK(!invalid_player.has_move());
    CHECK(invalid_player.row == -1 && invalid_player.col == -1);

    const reversi::MoveResult invalid_diff =
        engine.compute_move(opening, reversi::Cell::Black, static_cast<reversi::Difficulty>(99), 50);
    CHECK(!invalid_diff.has_move());
    CHECK(invalid_diff.row == -1 && invalid_diff.col == -1);

    std::array<int, 64> full_board{};
    full_board.fill(static_cast<int>(reversi::Cell::Black));
    full_board[0] = static_cast<int>(reversi::Cell::White);
    const reversi::MoveResult full_move =
        engine.compute_move(full_board, reversi::Cell::Black, reversi::Difficulty::Expert, 50);
    CHECK(!full_move.has_move());
    CHECK(full_move.row == -1 && full_move.col == -1);

    // Invalid board cell value (not Empty/Black/White)
    std::array<int, 64> corrupt_board = make_opening_board();
    corrupt_board[0] = 99;
    const reversi::MoveResult corrupt_move =
        engine.compute_move(corrupt_board, reversi::Cell::Black, reversi::Difficulty::Beginner, 50);
    CHECK(!corrupt_move.has_move());
    CHECK(corrupt_move.row == -1 && corrupt_move.col == -1);

    // Non-positive time_budget_ms should be clamped cleanly and still return a legal move
    const reversi::MoveResult zero_budget_move =
        engine.compute_move(opening, reversi::Cell::Black, reversi::Difficulty::Expert, 0);
    CHECK(zero_budget_move.has_move());
    CHECK(is_legal_move(opening, reversi::Cell::Black, zero_budget_move));

    const reversi::MoveResult neg_budget_move =
        engine.compute_move(opening, reversi::Cell::White, reversi::Difficulty::Expert, -10);
    CHECK(neg_budget_move.has_move());
    CHECK(is_legal_move(opening, reversi::Cell::White, neg_budget_move));
}

void test_beginner_picks_max_flips() {
    reversi::ReversiAIEngine engine(42u);
    std::array<int, 64> board{};
    // Row 3: (3,0)=B, (3,1)=W, (3,2)=W, (3,3)=W -> playing (3,4) flips 3 discs
    board[3 * 8 + 0] = static_cast<int>(reversi::Cell::Black);
    board[3 * 8 + 1] = static_cast<int>(reversi::Cell::White);
    board[3 * 8 + 2] = static_cast<int>(reversi::Cell::White);
    board[3 * 8 + 3] = static_cast<int>(reversi::Cell::White);
    // Row 5: (5,2)=B, (5,3)=W -> playing (5,4) flips 1 disc
    board[5 * 8 + 2] = static_cast<int>(reversi::Cell::Black);
    board[5 * 8 + 3] = static_cast<int>(reversi::Cell::White);

    const reversi::MoveResult move =
        engine.compute_move(board, reversi::Cell::Black, reversi::Difficulty::Beginner, 50);
    CHECK(move.has_move());
    CHECK(move.row == 3);
    CHECK(move.col == 4);
}

void test_intermediate_takes_open_corner() {
    reversi::ReversiAIEngine engine(42u);
    std::array<int, 64> board = make_opening_board();
    // Enable corner (0,0) for Black by placing (0,1)=White, (0,2)=Black
    board[0 * 8 + 1] = static_cast<int>(reversi::Cell::White);
    board[0 * 8 + 2] = static_cast<int>(reversi::Cell::Black);

    const reversi::MoveResult move =
        engine.compute_move(board, reversi::Cell::Black, reversi::Difficulty::Intermediate, 50);
    CHECK(move.has_move());
    CHECK(move.row == 0);
    CHECK(move.col == 0);
}

void test_expert_endgame_win() {
    reversi::ReversiAIEngine engine(42u);
    // 5 empty squares: (0,0), (7,2), (7,3), (7,4), (7,5).
    // Both players threaten corner (0,0):
    // - Black playing (0,0) flips col 0 ((1,0)..(6,0), 6 discs) and secures the win.
    // - If Black plays elsewhere, White takes (0,0) flipping row 0 (6 discs) + diagonal (3 discs) and wins.
    std::array<int, 64> board{};
    // Row 0: (0,0)=Empty, (0,1..6)=Black, (0,7)=White
    for (int col = 1; col <= 6; ++col) {
        board[0 * 8 + col] = static_cast<int>(reversi::Cell::Black);
    }
    board[0 * 8 + 7] = static_cast<int>(reversi::Cell::White);
    // Col 0: (1..6,0)=White, (7,0)=Black
    for (int row = 1; row <= 6; ++row) {
        board[row * 8 + 0] = static_cast<int>(reversi::Cell::White);
    }
    board[7 * 8 + 0] = static_cast<int>(reversi::Cell::Black);
    // Rows 1..3, cols 1..7 = Black; Rows 4..6, cols 1..7 = White
    for (int row = 1; row <= 3; ++row) {
        for (int col = 1; col < 8; ++col) {
            board[row * 8 + col] = static_cast<int>(reversi::Cell::Black);
        }
    }
    for (int row = 4; row <= 6; ++row) {
        for (int col = 1; col < 8; ++col) {
            board[row * 8 + col] = static_cast<int>(reversi::Cell::White);
        }
    }
    // Row 7: (7,1)=Black, (7,2..5)=Empty, (7,6)=White, (7,7)=Black
    board[7 * 8 + 1] = static_cast<int>(reversi::Cell::Black);
    board[7 * 8 + 6] = static_cast<int>(reversi::Cell::White);
    board[7 * 8 + 7] = static_cast<int>(reversi::Cell::Black);

    const reversi::MoveResult move =
        engine.compute_move(board, reversi::Cell::Black, reversi::Difficulty::Expert, 250);
    CHECK(move.has_move());
    CHECK(move.row == 0);
    CHECK(move.col == 0);
}

void test_expert_endgame_win_4_empty() {
    reversi::ReversiAIEngine engine(42u);
    // 4 empty squares: (0,0), (7,2), (7,3), (7,4).
    // Exercises root move tracking when empty <= 4 (where endgame_solve skips TT).
    std::array<int, 64> board{};
    for (int col = 1; col <= 6; ++col) {
        board[0 * 8 + col] = static_cast<int>(reversi::Cell::Black);
    }
    board[0 * 8 + 7] = static_cast<int>(reversi::Cell::White);
    for (int row = 1; row <= 6; ++row) {
        board[row * 8 + 0] = static_cast<int>(reversi::Cell::White);
    }
    board[7 * 8 + 0] = static_cast<int>(reversi::Cell::Black);
    for (int row = 1; row <= 3; ++row) {
        for (int col = 1; col < 8; ++col) {
            board[row * 8 + col] = static_cast<int>(reversi::Cell::Black);
        }
    }
    for (int row = 4; row <= 6; ++row) {
        for (int col = 1; col < 8; ++col) {
            board[row * 8 + col] = static_cast<int>(reversi::Cell::White);
        }
    }
    board[7 * 8 + 1] = static_cast<int>(reversi::Cell::Black);
    board[7 * 8 + 5] = static_cast<int>(reversi::Cell::White);
    board[7 * 8 + 6] = static_cast<int>(reversi::Cell::White);
    board[7 * 8 + 7] = static_cast<int>(reversi::Cell::Black);

    const reversi::MoveResult move =
        engine.compute_move(board, reversi::Cell::Black, reversi::Difficulty::Expert, 250);
    CHECK(move.has_move());
    CHECK(move.row == 0);
    CHECK(move.col == 0);
}

void test_debug_logging_flag() {
    struct CerrRedirect {
        std::streambuf* prev;
        explicit CerrRedirect(std::ostringstream& oss) : prev(std::cerr.rdbuf(oss.rdbuf())) {}
        ~CerrRedirect() { std::cerr.rdbuf(prev); }
    };

    reversi::ReversiAIEngine engine(42u);
    const std::array<int, 64> opening = make_opening_board();

    CHECK(!engine.is_debug_logging());
    {
        std::ostringstream captured;
        {
            CerrRedirect guard(captured);
            const reversi::MoveResult move =
                engine.compute_move(opening, reversi::Cell::Black, reversi::Difficulty::Expert, 30);
            CHECK(move.has_move());
        }
        CHECK(captured.str().empty());
    }

    engine.set_debug_logging(true);
    CHECK(engine.is_debug_logging());
    {
        std::ostringstream captured;
        {
            CerrRedirect guard(captured);
            const reversi::MoveResult move =
                engine.compute_move(opening, reversi::Cell::Black, reversi::Difficulty::Expert, 30);
            CHECK(move.has_move());
        }
        CHECK(!captured.str().empty());
    }

    engine.set_debug_logging(false);
    CHECK(!engine.is_debug_logging());
}

} // namespace

int main() {
    test_bit_helpers_boundary_values();
    test_neighbors();
    test_opening_board_moves_and_flips();
    test_multidirectional_flips_and_no_wrap();
    test_pattern_evaluator();
    test_opening_moves_all_difficulties();
    test_no_legal_moves_returns_invalid();
    test_invalid_inputs();
    test_beginner_picks_max_flips();
    test_intermediate_takes_open_corner();
    test_expert_endgame_win();
    test_expert_endgame_win_4_empty();
    test_debug_logging_flag();

    if (g_failures == 0) {
        std::cout << "All AI engine tests passed.\n";
        return 0;
    }

    std::cerr << g_failures << " test assertion(s) failed.\n";
    return 1;
}
