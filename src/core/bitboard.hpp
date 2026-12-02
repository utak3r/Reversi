// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Piotr 'utak3r' Borys <piotr.borys@gmail.com>

#pragma once

#include <bit>
#include <cstdint>

namespace reversi {

constexpr uint64_t NOT_A_FILE = 0xfefefefefefefefeULL;
constexpr uint64_t NOT_H_FILE = 0x7f7f7f7f7f7f7f7fULL;
constexpr uint64_t LEFT_COL   = 0x0101010101010101ULL;
constexpr uint64_t CORNERS    = 0x8100000000000081ULL;

inline int popcnt(uint64_t x) {
    return std::popcount(x);
}

inline int ctz(uint64_t x) {
    return std::countr_zero(x);
}

inline uint64_t lsb(uint64_t x) {
    return x & (~x + 1ULL);
}

inline uint64_t neighbors(uint64_t b) {
    uint64_t lr = ((b & NOT_H_FILE) << 1) | ((b & NOT_A_FILE) >> 1);
    uint64_t all = b | lr;
    return lr | (all << 8) | (all >> 8);
}

inline uint64_t get_moves(uint64_t me, uint64_t opp) {
    uint64_t empty = ~(me | opp);
    uint64_t moves = 0, m, t;

    m = opp & NOT_A_FILE;
    t = m & (me << 1);
    t |= m & (t << 1); t |= m & (t << 1); t |= m & (t << 1); t |= m & (t << 1); t |= m & (t << 1);
    moves |= empty & (t << 1) & NOT_A_FILE;

    m = opp & NOT_H_FILE;
    t = m & (me >> 1);
    t |= m & (t >> 1); t |= m & (t >> 1); t |= m & (t >> 1); t |= m & (t >> 1); t |= m & (t >> 1);
    moves |= empty & (t >> 1) & NOT_H_FILE;

    m = opp;
    t = m & (me << 8);
    t |= m & (t << 8); t |= m & (t << 8); t |= m & (t << 8); t |= m & (t << 8); t |= m & (t << 8);
    moves |= empty & (t << 8);

    t = m & (me >> 8);
    t |= m & (t >> 8); t |= m & (t >> 8); t |= m & (t >> 8); t |= m & (t >> 8); t |= m & (t >> 8);
    moves |= empty & (t >> 8);

    m = opp & NOT_A_FILE;
    t = m & (me << 9);
    t |= m & (t << 9); t |= m & (t << 9); t |= m & (t << 9); t |= m & (t << 9); t |= m & (t << 9);
    moves |= empty & (t << 9) & NOT_A_FILE;

    m = opp & NOT_H_FILE;
    t = m & (me >> 9);
    t |= m & (t >> 9); t |= m & (t >> 9); t |= m & (t >> 9); t |= m & (t >> 9); t |= m & (t >> 9);
    moves |= empty & (t >> 9) & NOT_H_FILE;

    m = opp & NOT_H_FILE;
    t = m & (me << 7);
    t |= m & (t << 7); t |= m & (t << 7); t |= m & (t << 7); t |= m & (t << 7); t |= m & (t << 7);
    moves |= empty & (t << 7) & NOT_H_FILE;

    m = opp & NOT_A_FILE;
    t = m & (me >> 7);
    t |= m & (t >> 7); t |= m & (t >> 7); t |= m & (t >> 7); t |= m & (t >> 7); t |= m & (t >> 7);
    moves |= empty & (t >> 7) & NOT_A_FILE;

    return moves;
}

inline uint64_t get_flips(uint64_t pos, uint64_t me, uint64_t opp) {
    uint64_t flips = 0, m, t;

    m = opp & NOT_A_FILE;
    t = m & (pos << 1);
    t |= m & (t << 1); t |= m & (t << 1); t |= m & (t << 1); t |= m & (t << 1); t |= m & (t << 1);
    if ((t << 1) & NOT_A_FILE & me) flips |= t;

    m = opp & NOT_H_FILE;
    t = m & (pos >> 1);
    t |= m & (t >> 1); t |= m & (t >> 1); t |= m & (t >> 1); t |= m & (t >> 1); t |= m & (t >> 1);
    if ((t >> 1) & NOT_H_FILE & me) flips |= t;

    m = opp;
    t = m & (pos << 8);
    t |= m & (t << 8); t |= m & (t << 8); t |= m & (t << 8); t |= m & (t << 8); t |= m & (t << 8);
    if ((t << 8) & me) flips |= t;

    t = m & (pos >> 8);
    t |= m & (t >> 8); t |= m & (t >> 8); t |= m & (t >> 8); t |= m & (t >> 8); t |= m & (t >> 8);
    if ((t >> 8) & me) flips |= t;

    m = opp & NOT_A_FILE;
    t = m & (pos << 9);
    t |= m & (t << 9); t |= m & (t << 9); t |= m & (t << 9); t |= m & (t << 9); t |= m & (t << 9);
    if ((t << 9) & NOT_A_FILE & me) flips |= t;

    m = opp & NOT_H_FILE;
    t = m & (pos >> 9);
    t |= m & (t >> 9); t |= m & (t >> 9); t |= m & (t >> 9); t |= m & (t >> 9); t |= m & (t >> 9);
    if ((t >> 9) & NOT_H_FILE & me) flips |= t;

    m = opp & NOT_H_FILE;
    t = m & (pos << 7);
    t |= m & (t << 7); t |= m & (t << 7); t |= m & (t << 7); t |= m & (t << 7); t |= m & (t << 7);
    if ((t << 7) & NOT_H_FILE & me) flips |= t;

    m = opp & NOT_A_FILE;
    t = m & (pos >> 7);
    t |= m & (t >> 7); t |= m & (t >> 7); t |= m & (t >> 7); t |= m & (t >> 7); t |= m & (t >> 7);
    if ((t >> 7) & NOT_A_FILE & me) flips |= t;

    return flips;
}

} // namespace reversi
