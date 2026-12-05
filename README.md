<div align="center">

<img src="project/assets/icon.png" alt="Reversi icon" width="96" />

# Reversi

**A 3D Reversi (Othello) desktop game built with Godot 4 and a native C++20 GDExtension AI engine.**

![C++20](https://img.shields.io/badge/C++-20-blue)
![Godot 4.7.2](https://img.shields.io/badge/Godot-4.7.2-478CBF)
![CMake 3.22+](https://img.shields.io/badge/CMake-3.22+-064F8C)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)

</div>

---

## Overview

Reversi is a 3D implementation of the classic Othello board game featuring procedural walnut & oak wood shaders, beveled black/white marble stones, wave-staggered flip animations, and a native C++ AI engine.

- **Game modes:** Human vs AI (play as Black or White) and local Human vs Human.
- **Three AI difficulty levels:** Beginner, Intermediate, and Expert (powered by a native C++20 GDExtension).
- **Procedural 3D visuals:** Lathe-turned marble stones with per-stone veining, inlaid wood grain shaders, soft studio reflections, SSAO, and a burn-dissolve victory animation.
- **Audio & display settings:** Looping menu/gameplay music with crossfade, stone placement/flip SFX, native desktop resolution detection, and exclusive fullscreen support.

*#MadeWithGodot*

---

## Screenshots

<p align="center">
  <img src="docs/screenshot06.png" alt="Game in progress" width="90%" />
  <br />
  <sub><em>Gameplay — procedural walnut &amp; oak board, beveled marble stones, and dual-contrast legal move hints</em></sub>
</p>

| Main Menu | Settings |
| :---: | :---: |
| ![Main menu](docs/screenshot01.png) | ![Settings](docs/screenshot02.png) |

| New Game (vs AI) | New Game (vs Human) |
| :---: | :---: |
| ![New game vs AI](docs/screenshot03.png) | ![New game vs Human](docs/screenshot04.png) |

| Initial Board Layout | Game Over |
| :---: | :---: |
| ![Initial board layout](docs/screenshot05.png) | ![Game over](docs/screenshot07.png) |

---

## Video: Winner Celebration Animation

<div align="center">
  <a href="https://youtu.be/f6biX09FnJA">
    <img src="https://img.youtube.com/vi/f6biX09FnJA/maxresdefault.jpg" alt="Watch Winner Celebration Animation on YouTube" width="75%" />
  </a>
  <br />
  <sub><a href="https://youtu.be/f6biX09FnJA">▶ Watch on YouTube — Winner celebration animation (360° double-flip &amp; burn-dissolve)</a></sub>
</div>

---

## AI Implementation

The AI core was originally written for [CodinGame Othello](https://www.codingame.com/multiplayer/bot-programming/othello-1), where it reached **48th place** on the leaderboard. It was then refactored into a standalone C++20 library (`reversi_ai_core`) and exposed to Godot as a `GDExtension` (`ReversiAI`), running asynchronously on `WorkerThreadPool` so gameplay and animations stay smooth.

Internally, the board is represented with 64-bit bitboards and branchless Kogge-Stone shift move/flip generation (`src/core/bitboard.hpp`).

### Difficulty Levels

- **Beginner (Greedy 1-ply):**
  Evaluates all legal moves and picks one maximizing immediate flipped discs, breaking ties uniformly at random via `std::mt19937`.
- **Intermediate (Shallow Alpha-Beta Negamax):**
  Fixed depth-4 alpha-beta negamax search (handling pass turns and terminal disc differentials) using a static 8×8 positional weight matrix (corner bonuses `+100`, X-square `-40` / C-square `-20` penalties, edge bonuses `+10`) plus a mobility term `5 * (my_moves - opp_moves)`.
- **Expert (Pattern-Guided Iterative Deepening + Exact Endgame Solver):**
  - **Midgame (> 20 empty squares):** Iterative deepening with aspiration windows (`±180` centi-discs for depth ≥ 5), Principal Variation Search (PVS), Multi-ProbCut pruning (depth ≥ 7), and a lazily allocated 1,048,576-entry transposition table. Move ordering combines TT moves, opponent-mobility minimization (depth ≥ 7), killer moves, history heuristic, and static square weights.
  - **Endgame (≤ 20 empty squares):** Runs a shallow midgame search to seed TT move ordering, an optional Win/Loss/Draw (`[-1, 1]`) pass when `empty > 14` to tighten bounds, and an exact disc-differential PVS solve with unrolled 1-empty (`solve_1`) and 2-empty (`solve_2`) leaf solvers.

The pattern evaluator weights were trained offline across ~100,000 bootstrapped self-play games (AdaGrad SGD across 9 geometric pattern types, 34 board instances, and 4 game phases), then quantized and RLE-encoded into ~35 KB of printable ASCII (`PATTERN_WEIGHTS_DATA`) decoded into lookup tables on startup.

See [src/core/ai_engine.hpp](src/core/ai_engine.hpp) for full technical documentation.

---

## Project Structure

```text
Reversi/
├── CMakeLists.txt             # Builds reversi_ai_core, GDExtension DLLs, C++ tests, and export_game
├── CMakePresets.json          # debug, release, and test presets
├── cmake/                     # Build-time git version/build stamping
├── godot-cpp/                 # Godot C++ bindings (git submodule)
├── src/
│   ├── core/                  # Pure C++20 AI engine (bitboards, pattern evaluator, searcher)
│   └── gdextension/           # Thin Godot GDExtension wrapper (ReversiAI)
├── tests/cpp/                 # Native C++ unit tests (CTest)
└── project/                   # Godot 4.7.2 project (scenes, scripts, shaders, assets, sounds)
```

---

## Building and Running

### Prerequisites

- **Godot Engine 4.7.2**
- **Git** (with submodules for `godot-cpp`)
- **C++20 compiler** (Visual Studio 2022 on Windows)
- **CMake 3.22+**

### Clone

```powershell
git clone --recurse-submodules https://github.com/utak3r/Reversi
cd Reversi
```

### Build the GDExtension & Run Tests

```powershell
# Configure & build debug GDExtension DLL (for running from Godot)
cmake --preset debug
cmake --build --preset debug --target reversi_ai

# Run C++ unit tests
ctest --preset test

# Run headless GDScript + live GDExtension integration tests
Godot_v4.7.2-stable_win64_console.exe --headless --path project --script res://tests/test_board_state.gd
```

### Run from Godot

Open `project/project.godot` in the Godot Editor, or launch directly from the command line:

```powershell
Godot_v4.7.2-stable_win64.exe --path .\project
```

### Export Full Release Build

```powershell
cmake --preset release
cmake --build --preset release --target export_game
```

This stamps git build metadata into `project/scripts/build_info.gd`, compiles `reversi_ai.release.winx86_64.dll` into `project/bin/`, and exports `game_release_build/Reversi.exe`.

### Packaging an installer with Inno Setup 7

```powershell
cmake --preset release
cmake --build --preset release --target package_installer
```

This runs the full release export (`export_game`) and compiles [installer/reversi.iss](installer/reversi.iss) via `ISCC.exe`, producing `installer_output/Reversi-<version>-build<N>-win64-setup.exe`.


---

## License

This project is licensed under the [MIT License](LICENSE) — Copyright (c) 2026 Piotr 'utak3r' Borys.
