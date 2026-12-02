# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Piotr 'utak3r' Borys <piotr.borys@gmail.com>

extends Node

const CONFIG_PATH := "user://settings.cfg"
const BASE_RESOLUTIONS: Array[Vector2i] = [
	Vector2i(1280, 720),
	Vector2i(1600, 900),
	Vector2i(1920, 1080),
]
const DIFFICULTY_NAMES: Array[String] = ["Beginner", "Intermediate", "Expert"]

enum GameMode {
	HUMAN_VS_AI = 0,
	HUMAN_VS_HUMAN = 1,
}

var available_resolutions: Array[Vector2i] = []
var native_resolution: Vector2i = Vector2i.ZERO
var resolution_index: int = 0
var fullscreen: bool = false
var difficulty: int = 1
var music_enabled: bool = true
var music_volume: float = 0.75
var sfx_volume: float = 0.85
var game_mode: int = GameMode.HUMAN_VS_AI
var human_color: int = BoardState.BLACK


func _ready() -> void:
	refresh_available_resolutions()
	load_settings()
	apply_display_settings()


func refresh_available_resolutions() -> void:
	var prev_res := Vector2i.ZERO
	if resolution_index >= 0 and resolution_index < available_resolutions.size():
		prev_res = available_resolutions[resolution_index]

	available_resolutions = BASE_RESOLUTIONS.duplicate()
	native_resolution = Vector2i.ZERO

	if DisplayServer.get_name() != "headless":
		var screen_idx := DisplayServer.window_get_current_screen()
		var screen_size := DisplayServer.screen_get_size(screen_idx)
		if screen_size.x > 0 and screen_size.y > 0:
			native_resolution = screen_size
			if not available_resolutions.has(native_resolution):
				available_resolutions.append(native_resolution)

	available_resolutions.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		if a.x != b.x:
			return a.x < b.x
		return a.y < b.y
	)

	if prev_res != Vector2i.ZERO:
		var found := available_resolutions.find(prev_res)
		if found >= 0:
			resolution_index = found
	resolution_index = clampi(resolution_index, 0, available_resolutions.size() - 1)


func get_resolution_label(index: int) -> String:
	var idx := clampi(index, 0, available_resolutions.size() - 1)
	var res := available_resolutions[idx]
	if native_resolution != Vector2i.ZERO and res == native_resolution:
		return "%d × %d (Native)" % [res.x, res.y]
	return "%d × %d" % [res.x, res.y]


func load_settings() -> void:
	if available_resolutions.is_empty():
		refresh_available_resolutions()

	var config := ConfigFile.new()
	var err := config.load(CONFIG_PATH)
	if err != OK:
		if err != ERR_FILE_NOT_FOUND:
			push_warning("SettingsManager: failed to load '%s' (error %d)" % [CONFIG_PATH, err])
		return

	var saved_w := int(config.get_value("display", "width", 0))
	var saved_h := int(config.get_value("display", "height", 0))
	if saved_w > 0 and saved_h > 0:
		var saved_res := Vector2i(saved_w, saved_h)
		var found := available_resolutions.find(saved_res)
		if found >= 0:
			resolution_index = found
		else:
			resolution_index = clampi(
				int(config.get_value("display", "resolution_index", resolution_index)),
				0,
				available_resolutions.size() - 1
			)
	else:
		resolution_index = clampi(
			int(config.get_value("display", "resolution_index", resolution_index)),
			0,
			available_resolutions.size() - 1
		)

	fullscreen = bool(config.get_value("display", "fullscreen", fullscreen))
	difficulty = clampi(
		int(config.get_value("gameplay", "difficulty", difficulty)),
		0,
		DIFFICULTY_NAMES.size() - 1
	)
	music_enabled = bool(config.get_value("audio", "music_enabled", music_enabled))
	music_volume = clampf(float(config.get_value("audio", "music_volume", music_volume)), 0.0, 1.0)
	sfx_volume = clampf(float(config.get_value("audio", "sfx_volume", sfx_volume)), 0.0, 1.0)


func save_settings() -> void:
	var idx := clampi(resolution_index, 0, available_resolutions.size() - 1)
	var res := available_resolutions[idx]

	var config := ConfigFile.new()
	config.set_value("display", "resolution_index", idx)
	config.set_value("display", "width", res.x)
	config.set_value("display", "height", res.y)
	config.set_value("display", "fullscreen", fullscreen)
	config.set_value("gameplay", "difficulty", difficulty)
	config.set_value("audio", "music_enabled", music_enabled)
	config.set_value("audio", "music_volume", music_volume)
	config.set_value("audio", "sfx_volume", sfx_volume)
	var err := config.save(CONFIG_PATH)
	if err != OK:
		push_error("SettingsManager: failed to save '%s' (error %d)" % [CONFIG_PATH, err])


func apply_display_settings() -> void:
	if DisplayServer.get_name() == "headless":
		return

	if available_resolutions.is_empty():
		refresh_available_resolutions()

	if fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		var idx := clampi(resolution_index, 0, available_resolutions.size() - 1)
		var target_size := available_resolutions[idx]
		var screen_idx := DisplayServer.window_get_current_screen()
		var usable := DisplayServer.screen_get_usable_rect(screen_idx)
		if usable.size.x > 0 and usable.size.y > 0:
			target_size = Vector2i(mini(target_size.x, usable.size.x), mini(target_size.y, usable.size.y))
			DisplayServer.window_set_size(target_size)
			var centered_pos := usable.position + (usable.size - target_size) / 2
			centered_pos.x = maxi(centered_pos.x, usable.position.x)
			centered_pos.y = maxi(centered_pos.y, usable.position.y)
			DisplayServer.window_set_position(centered_pos)
		else:
			DisplayServer.window_set_size(target_size)
