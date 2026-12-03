cmake_minimum_required(VERSION 3.22)
project(ReversiAI LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_CXX_EXTENSIONS OFF)

add_library(reversi_ai_core STATIC
    src/core/pattern_weights.cpp
    src/core/ai_engine.cpp
)
target_compile_features(reversi_ai_core PUBLIC cxx_std_20)
target_include_directories(reversi_ai_core PUBLIC ${CMAKE_CURRENT_SOURCE_DIR}/src)
if(MSVC)
    target_compile_options(reversi_ai_core PRIVATE /W4)
else()
    target_compile_options(reversi_ai_core PRIVATE -Wall -Wextra)
endif()

enable_testing()

add_executable(reversi_ai_tests tests/cpp/test_ai_engine.cpp)
target_link_libraries(reversi_ai_tests PRIVATE reversi_ai_core)
if(MSVC)
    target_compile_options(reversi_ai_tests PRIVATE /W4)
else()
    target_compile_options(reversi_ai_tests PRIVATE -Wall -Wextra)
endif()

add_test(NAME reversi_ai_tests COMMAND reversi_ai_tests)

add_subdirectory(godot-cpp)

add_library(reversi_ai SHARED
    src/gdextension/reversi_ai.cpp
    src/gdextension/reversi_ai.hpp
    src/gdextension/register_types.cpp
    src/gdextension/register_types.hpp
)
target_compile_features(reversi_ai PRIVATE cxx_std_20)
target_link_libraries(reversi_ai PRIVATE reversi_ai_core godot-cpp)
if(MSVC)
    target_compile_options(reversi_ai PRIVATE /W4)
else()
    target_compile_options(reversi_ai PRIVATE -Wall -Wextra)
endif()

if(GODOTCPP_TARGET STREQUAL "template_release")
    set(REVERSI_AI_OUTPUT_NAME "reversi_ai.release.winx86_64")
else()
    set(REVERSI_AI_OUTPUT_NAME "reversi_ai.debug.winx86_64")
endif()

set_target_properties(reversi_ai PROPERTIES
    CXX_STANDARD 20
    CXX_STANDARD_REQUIRED ON
    CXX_EXTENSIONS OFF
    OUTPUT_NAME "${REVERSI_AI_OUTPUT_NAME}"
    LIBRARY_OUTPUT_DIRECTORY "$<1:${CMAKE_CURRENT_SOURCE_DIR}/project/bin>"
    RUNTIME_OUTPUT_DIRECTORY "$<1:${CMAKE_CURRENT_SOURCE_DIR}/project/bin>"
)

# Stamp git-driven build number & commit hash into project/scripts/build_info.gd on every build.
add_custom_target(generate_build_info
    COMMAND "${CMAKE_COMMAND}"
        "-DSOURCE_DIR=${CMAKE_CURRENT_SOURCE_DIR}"
        "-DOUTPUT_FILE=${CMAKE_CURRENT_SOURCE_DIR}/project/scripts/build_info.gd"
        -P "${CMAKE_CURRENT_SOURCE_DIR}/cmake/generate_build_info.cmake"
    COMMENT "Updating project/scripts/build_info.gd from git"
    VERBATIM
)
add_dependencies(reversi_ai generate_build_info)

# Full game export target (builds GDExtension + build_info.cfg, then runs Godot export).
set(GODOT_EXECUTABLE
    "c:/Users/piotr/devel/Godot/Godot_v4.7.2-stable_win64_console.exe"
    CACHE FILEPATH
    "Path to Godot console executable used for exporting the game"
)
set(GODOT_EXPORT_PRESET
    "Windows Desktop"
    CACHE STRING
    "Godot export preset name defined in project/export_presets.cfg"
)

if(GODOTCPP_TARGET STREQUAL "template_release")
    set(_GODOT_EXPORT_FLAG "--export-release")
    set(_GODOT_EXPORT_OUTPUT "${CMAKE_CURRENT_SOURCE_DIR}/game_release_build/Reversi.exe")
else()
    set(_GODOT_EXPORT_FLAG "--export-debug")
    set(_GODOT_EXPORT_OUTPUT "${CMAKE_CURRENT_SOURCE_DIR}/game_release_build/Reversi_debug.exe")
endif()

add_custom_target(export_game
    COMMAND "${CMAKE_COMMAND}" -E make_directory "${CMAKE_CURRENT_SOURCE_DIR}/game_release_build"
    COMMAND "${GODOT_EXECUTABLE}" --headless --path "${CMAKE_CURRENT_SOURCE_DIR}/project" ${_GODOT_EXPORT_FLAG} "${GODOT_EXPORT_PRESET}" "${_GODOT_EXPORT_OUTPUT}"
    DEPENDS reversi_ai generate_build_info
    COMMENT "Exporting Reversi (${GODOTCPP_TARGET}) to ${_GODOT_EXPORT_OUTPUT}"
    VERBATIM
)

# Windows x64 Inno Setup installer target (depends on release export_game).
find_program(INNO_SETUP_COMPILER
    NAMES ISCC iscc
    HINTS
        "C:/Program Files/Inno Setup 7"
        "C:/Program Files (x86)/Inno Setup 6"
        "C:/Program Files/Inno Setup 6"
        "$ENV{LOCALAPPDATA}/Programs/Inno Setup 7"
        "$ENV{LOCALAPPDATA}/Programs/Inno Setup 6"
)

if(INNO_SETUP_COMPILER AND GODOTCPP_TARGET STREQUAL "template_release")
    add_custom_target(package_installer
        COMMAND "${CMAKE_COMMAND}" -E make_directory "${CMAKE_CURRENT_SOURCE_DIR}/installer_output"
        COMMAND "${CMAKE_COMMAND}"
            "-DISCC_EXECUTABLE=${INNO_SETUP_COMPILER}"
            "-DSOURCE_DIR=${CMAKE_CURRENT_SOURCE_DIR}"
            "-DPROJECT_GODOT=${CMAKE_CURRENT_SOURCE_DIR}/project/project.godot"
            "-DBUILD_INFO_GD=${CMAKE_CURRENT_SOURCE_DIR}/project/scripts/build_info.gd"
            "-DISS_FILE=${CMAKE_CURRENT_SOURCE_DIR}/installer/reversi.iss"
            -P "${CMAKE_CURRENT_SOURCE_DIR}/cmake/package_installer.cmake"
        DEPENDS export_game
        COMMENT "Building Windows x64 Inno Setup installer"
        VERBATIM
    )
endif()
