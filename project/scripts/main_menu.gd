# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Piotr 'utak3r' Borys <piotr.borys@gmail.com>

class_name MainMenu
extends Control

const MENU_BG_TEXTURE_PATH := "res://assets/mainmenu_bg.png"
const COLOR_BG := Color(0.05, 0.035, 0.025, 1.0)
const COLOR_BG_SCRIM := Color(0.05, 0.035, 0.025, 0.36)
const COLOR_CARD_BG := Color(0.11, 0.08, 0.055, 0.84)
const COLOR_BORDER_GOLD := Color(0.76, 0.60, 0.30, 0.85)
const COLOR_DIVIDER_GOLD := Color(0.76, 0.60, 0.30, 0.55)
const COLOR_TEXT_CREAM := Color(0.96, 0.93, 0.86, 1.0)
const COLOR_TEXT_MUTED := Color(0.80, 0.74, 0.64, 1.0)
const COLOR_TEXT_GOLD := Color(0.95, 0.82, 0.48, 1.0)
const COLOR_BTN_NORMAL := Color(0.22, 0.16, 0.11, 1.0)
const COLOR_BTN_HOVER := Color(0.32, 0.23, 0.15, 1.0)
const COLOR_BTN_PRESSED := Color(0.17, 0.12, 0.08, 1.0)

var _main_panel: PanelContainer
var _new_game_panel: PanelContainer
var _settings_panel: PanelContainer

var _mode_option: OptionButton
var _side_row: VBoxContainer
var _side_option: OptionButton
var _difficulty_info_label: Label

var _resolution_option: OptionButton
var _fullscreen_checkbox: CheckBox
var _difficulty_option: OptionButton
var _music_checkbox: CheckBox
var _music_volume_label: Label
var _music_volume_slider: HSlider
var _sfx_volume_label: Label
var _sfx_volume_slider: HSlider


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	_show_main_panel()
	AudioManager.play_menu_music()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key_event := event as InputEventKey
		if key_event.keycode == KEY_ESCAPE and key_event.pressed and not key_event.is_echo():
			if _settings_panel != null and _settings_panel.visible:
				_on_cancel_settings_pressed()
				get_viewport().set_input_as_handled()
			elif _new_game_panel != null and _new_game_panel.visible:
				_show_main_panel()
				get_viewport().set_input_as_handled()


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.name = "BackgroundFallback"
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = COLOR_BG
	add_child(bg)

	if ResourceLoader.exists(MENU_BG_TEXTURE_PATH):
		var bg_tex := TextureRect.new()
		bg_tex.name = "BackgroundImage"
		bg_tex.set_anchors_preset(Control.PRESET_FULL_RECT)
		bg_tex.texture = load(MENU_BG_TEXTURE_PATH) as Texture2D
		bg_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bg_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(bg_tex)

	var scrim := ColorRect.new()
	scrim.name = "BackgroundScrim"
	scrim.set_anchors_preset(Control.PRESET_FULL_RECT)
	scrim.color = COLOR_BG_SCRIM
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(scrim)

	var center := CenterContainer.new()
	center.name = "CenterContainer"
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	_build_main_panel(center)
	_build_new_game_panel(center)
	_build_settings_panel(center)


func _build_main_panel(parent: Control) -> void:
	_main_panel = _create_card_panel("MainPanel", Vector2(420, 0))
	parent.add_child(_main_panel)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 16)
	_main_panel.add_child(vbox)

	var title := _create_label("REVERSI", 48, COLOR_TEXT_CREAM)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	vbox.add_child(_create_gold_divider())

	var meta_box := VBoxContainer.new()
	meta_box.alignment = BoxContainer.ALIGNMENT_CENTER
	meta_box.add_theme_constant_override("separation", 4)
	vbox.add_child(meta_box)

	var subtitle := _create_label(_get_version_label(), 17, COLOR_TEXT_GOLD)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	meta_box.add_child(subtitle)

	var copyright_label := _create_label("(c) 2026 Piotr 'utak3r' Borys", 14, COLOR_TEXT_MUTED)
	copyright_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	meta_box.add_child(copyright_label)

	vbox.add_child(_create_spacer(14))

	var play_btn := _create_button("Play", Vector2(260, 50), 21)
	play_btn.pressed.connect(_on_play_pressed)
	vbox.add_child(play_btn)

	var settings_btn := _create_button("Settings", Vector2(260, 50), 21)
	settings_btn.pressed.connect(_on_settings_pressed)
	vbox.add_child(settings_btn)

	var exit_btn := _create_button("Exit", Vector2(260, 50), 21)
	exit_btn.pressed.connect(_on_exit_pressed)
	vbox.add_child(exit_btn)


func _get_version_label() -> String:
	var version_str := str(ProjectSettings.get_setting("application/config/version", "0.1.0"))
	if ResourceLoader.exists("res://scripts/build_info.gd"):
		var info: Script = load("res://scripts/build_info.gd") as Script
		if info != null:
			var build_num := int(info.get("BUILD_NUMBER"))
			var commit := str(info.get("GIT_COMMIT"))
			var dirty := bool(info.get("GIT_DIRTY"))
			var suffix := "+" if dirty else ""
			if build_num > 0:
				return "v%s (build %d · %s%s)" % [version_str, build_num, commit, suffix]
			return "v%s (%s%s)" % [version_str, commit, suffix]
	return "v%s (dev)" % version_str


func _build_new_game_panel(parent: Control) -> void:
	_new_game_panel = _create_card_panel("NewGamePanel", Vector2(460, 0))
	_new_game_panel.visible = false
	parent.add_child(_new_game_panel)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 16)
	_new_game_panel.add_child(vbox)

	var header := _create_label("New Game", 34, COLOR_TEXT_GOLD)
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(header)

	vbox.add_child(_create_gold_divider())

	var mode_label := _create_label("Game Mode", 17, COLOR_TEXT_MUTED)
	vbox.add_child(mode_label)

	_mode_option = _create_option_button()
	_mode_option.add_item("Human vs AI", SettingsManager.GameMode.HUMAN_VS_AI)
	_mode_option.add_item("Human vs Human", SettingsManager.GameMode.HUMAN_VS_HUMAN)
	_mode_option.item_selected.connect(_on_mode_selected)
	vbox.add_child(_mode_option)

	_side_row = VBoxContainer.new()
	_side_row.name = "SideRow"
	_side_row.add_theme_constant_override("separation", 10)
	vbox.add_child(_side_row)

	var side_label := _create_label("Your Side", 17, COLOR_TEXT_MUTED)
	_side_row.add_child(side_label)

	_side_option = _create_option_button()
	_side_option.add_item("Play as Black (First)", BoardState.BLACK)
	_side_option.add_item("Play as White (Second)", BoardState.WHITE)
	_side_row.add_child(_side_option)

	_difficulty_info_label = _create_label("AI Difficulty: Intermediate", 16, COLOR_TEXT_GOLD)
	_difficulty_info_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_difficulty_info_label)

	vbox.add_child(_create_spacer(10))

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 16)
	vbox.add_child(btn_row)

	var back_btn := _create_button("Back", Vector2(160, 48), 19)
	back_btn.pressed.connect(_show_main_panel)
	btn_row.add_child(back_btn)

	var start_btn := _create_button("Start Game", Vector2(190, 48), 19)
	start_btn.pressed.connect(_on_start_game_pressed)
	btn_row.add_child(start_btn)


func _build_settings_panel(parent: Control) -> void:
	_settings_panel = _create_card_panel("SettingsPanel", Vector2(460, 0))
	_settings_panel.visible = false
	parent.add_child(_settings_panel)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 16)
	_settings_panel.add_child(vbox)

	var header := _create_label("Settings", 34, COLOR_TEXT_GOLD)
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(header)

	vbox.add_child(_create_gold_divider())

	var res_label := _create_label("Resolution", 17, COLOR_TEXT_MUTED)
	vbox.add_child(res_label)

	_resolution_option = _create_option_button()
	vbox.add_child(_resolution_option)

	_fullscreen_checkbox = CheckBox.new()
	_fullscreen_checkbox.text = "Fullscreen Display"
	_fullscreen_checkbox.add_theme_font_size_override("font_size", 18)
	_fullscreen_checkbox.add_theme_color_override("font_color", COLOR_TEXT_CREAM)
	_fullscreen_checkbox.add_theme_color_override("font_hover_color", COLOR_TEXT_GOLD)
	_fullscreen_checkbox.add_theme_color_override("font_pressed_color", COLOR_TEXT_GOLD)
	_fullscreen_checkbox.add_theme_color_override("font_hover_pressed_color", COLOR_TEXT_GOLD)
	_fullscreen_checkbox.toggled.connect(_on_fullscreen_toggled)
	vbox.add_child(_fullscreen_checkbox)

	var diff_label := _create_label("AI Difficulty", 17, COLOR_TEXT_MUTED)
	vbox.add_child(diff_label)

	_difficulty_option = _create_option_button()
	for i in range(SettingsManager.DIFFICULTY_NAMES.size()):
		_difficulty_option.add_item(SettingsManager.DIFFICULTY_NAMES[i], i)
	vbox.add_child(_difficulty_option)

	vbox.add_child(_create_gold_divider())

	_music_checkbox = CheckBox.new()
	_music_checkbox.text = "Music"
	_music_checkbox.add_theme_font_size_override("font_size", 18)
	_music_checkbox.add_theme_color_override("font_color", COLOR_TEXT_CREAM)
	_music_checkbox.add_theme_color_override("font_hover_color", COLOR_TEXT_GOLD)
	_music_checkbox.add_theme_color_override("font_pressed_color", COLOR_TEXT_GOLD)
	_music_checkbox.add_theme_color_override("font_hover_pressed_color", COLOR_TEXT_GOLD)
	_music_checkbox.toggled.connect(_on_audio_control_changed)
	vbox.add_child(_music_checkbox)

	_music_volume_label = _create_label("Music Volume: 75%", 17, COLOR_TEXT_MUTED)
	vbox.add_child(_music_volume_label)

	_music_volume_slider = _create_volume_slider()
	_music_volume_slider.value_changed.connect(_on_audio_slider_changed)
	vbox.add_child(_music_volume_slider)

	_sfx_volume_label = _create_label("SFX Volume: 85%", 17, COLOR_TEXT_MUTED)
	vbox.add_child(_sfx_volume_label)

	_sfx_volume_slider = _create_volume_slider()
	_sfx_volume_slider.value_changed.connect(_on_audio_slider_changed)
	_sfx_volume_slider.drag_ended.connect(_on_sfx_slider_drag_ended)
	vbox.add_child(_sfx_volume_slider)

	vbox.add_child(_create_spacer(10))

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 16)
	vbox.add_child(btn_row)

	var cancel_btn := _create_button("Cancel", Vector2(160, 48), 19)
	cancel_btn.pressed.connect(_on_cancel_settings_pressed)
	btn_row.add_child(cancel_btn)

	var apply_btn := _create_button("Apply & Back", Vector2(190, 48), 19)
	apply_btn.pressed.connect(_on_apply_settings_pressed)
	btn_row.add_child(apply_btn)


func _show_main_panel() -> void:
	_main_panel.visible = true
	_new_game_panel.visible = false
	_settings_panel.visible = false


func _show_new_game_panel() -> void:
	var mode_idx := _mode_option.get_item_index(SettingsManager.game_mode)
	_mode_option.select(mode_idx if mode_idx >= 0 else 0)

	var side_idx := _side_option.get_item_index(SettingsManager.human_color)
	_side_option.select(side_idx if side_idx >= 0 else 0)

	var diff_idx := clampi(SettingsManager.difficulty, 0, SettingsManager.DIFFICULTY_NAMES.size() - 1)
	_difficulty_info_label.text = "AI Difficulty: %s" % SettingsManager.DIFFICULTY_NAMES[diff_idx]

	_update_new_game_visibility()

	_main_panel.visible = false
	_new_game_panel.visible = true
	_settings_panel.visible = false


func _show_settings_panel() -> void:
	SettingsManager.refresh_available_resolutions()
	_resolution_option.clear()
	for i in range(SettingsManager.available_resolutions.size()):
		_resolution_option.add_item(SettingsManager.get_resolution_label(i), i)

	var res_idx := clampi(SettingsManager.resolution_index, 0, SettingsManager.available_resolutions.size() - 1)
	_resolution_option.select(res_idx)
	_fullscreen_checkbox.button_pressed = SettingsManager.fullscreen
	_resolution_option.disabled = SettingsManager.fullscreen
	var diff_idx := clampi(SettingsManager.difficulty, 0, SettingsManager.DIFFICULTY_NAMES.size() - 1)
	_difficulty_option.select(diff_idx)

	_music_checkbox.set_pressed_no_signal(SettingsManager.music_enabled)
	_music_volume_slider.set_value_no_signal(SettingsManager.music_volume)
	_sfx_volume_slider.set_value_no_signal(SettingsManager.sfx_volume)
	_refresh_audio_ui()

	_main_panel.visible = false
	_new_game_panel.visible = false
	_settings_panel.visible = true


func _on_fullscreen_toggled(toggled_on: bool) -> void:
	_resolution_option.disabled = toggled_on


func _refresh_audio_ui() -> void:
	var music_pct := int(round(_music_volume_slider.value * 100.0))
	var sfx_pct := int(round(_sfx_volume_slider.value * 100.0))
	_music_volume_label.text = "Music Volume: %d%%" % music_pct
	_sfx_volume_label.text = "SFX Volume: %d%%" % sfx_pct
	_music_volume_slider.editable = _music_checkbox.button_pressed
	_music_volume_slider.modulate.a = 1.0 if _music_checkbox.button_pressed else 0.45


func _on_audio_control_changed(_toggled: bool) -> void:
	_refresh_audio_ui()
	AudioManager.apply_settings(
		_music_checkbox.button_pressed,
		_music_volume_slider.value,
		_sfx_volume_slider.value
	)


func _on_audio_slider_changed(_value: float) -> void:
	_refresh_audio_ui()
	AudioManager.apply_settings(
		_music_checkbox.button_pressed,
		_music_volume_slider.value,
		_sfx_volume_slider.value
	)


func _on_sfx_slider_drag_ended(_value_changed: bool) -> void:
	AudioManager.play_place_sfx()


func _on_cancel_settings_pressed() -> void:
	AudioManager.apply_settings(
		SettingsManager.music_enabled,
		SettingsManager.music_volume,
		SettingsManager.sfx_volume
	)
	_show_main_panel()


func _update_new_game_visibility() -> void:
	var is_vs_ai := _mode_option.get_selected_id() == SettingsManager.GameMode.HUMAN_VS_AI
	_side_row.visible = is_vs_ai
	_difficulty_info_label.visible = is_vs_ai


func _on_play_pressed() -> void:
	_show_new_game_panel()


func _on_settings_pressed() -> void:
	_show_settings_panel()


func _on_exit_pressed() -> void:
	get_tree().quit()


func _on_mode_selected(_index: int) -> void:
	_update_new_game_visibility()


func _on_start_game_pressed() -> void:
	SettingsManager.game_mode = _mode_option.get_selected_id()
	SettingsManager.human_color = _side_option.get_selected_id()
	get_tree().change_scene_to_file("res://scenes/Game.tscn")


func _on_apply_settings_pressed() -> void:
	SettingsManager.resolution_index = _resolution_option.get_selected_id()
	SettingsManager.fullscreen = _fullscreen_checkbox.button_pressed
	SettingsManager.difficulty = _difficulty_option.get_selected_id()
	SettingsManager.music_enabled = _music_checkbox.button_pressed
	SettingsManager.music_volume = _music_volume_slider.value
	SettingsManager.sfx_volume = _sfx_volume_slider.value
	AudioManager.apply_settings(
		SettingsManager.music_enabled,
		SettingsManager.music_volume,
		SettingsManager.sfx_volume
	)
	SettingsManager.apply_display_settings()
	SettingsManager.save_settings()
	_show_main_panel()


func _create_volume_slider() -> HSlider:
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.01
	slider.custom_minimum_size = Vector2(0, 28)
	return slider


func _create_card_panel(panel_name: String, min_size: Vector2) -> PanelContainer:
	var card := PanelContainer.new()
	card.name = panel_name
	card.custom_minimum_size = min_size

	var style := StyleBoxFlat.new()
	style.bg_color = COLOR_CARD_BG
	style.border_color = COLOR_BORDER_GOLD
	style.set_border_width_all(2)
	style.set_corner_radius_all(14)
	style.content_margin_left = 40.0
	style.content_margin_right = 40.0
	style.content_margin_top = 34.0
	style.content_margin_bottom = 34.0
	card.add_theme_stylebox_override("panel", style)
	return card


func _create_gold_divider() -> ColorRect:
	var line := ColorRect.new()
	line.color = COLOR_DIVIDER_GOLD
	line.custom_minimum_size = Vector2(0, 2)
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return line


func _create_spacer(height: float) -> Control:
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, height)
	return spacer


func _create_label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return label


func _create_button(text: String, min_size: Vector2, font_size: int) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = min_size
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.add_theme_font_size_override("font_size", font_size)
	btn.add_theme_color_override("font_color", COLOR_TEXT_CREAM)
	btn.add_theme_color_override("font_hover_color", COLOR_TEXT_GOLD)
	btn.add_theme_color_override("font_pressed_color", COLOR_TEXT_GOLD)
	btn.add_theme_color_override("font_focus_color", COLOR_TEXT_GOLD)

	btn.add_theme_stylebox_override("normal", _create_button_style(COLOR_BTN_NORMAL, COLOR_BORDER_GOLD))
	btn.add_theme_stylebox_override("hover", _create_button_style(COLOR_BTN_HOVER, COLOR_TEXT_GOLD))
	btn.add_theme_stylebox_override("pressed", _create_button_style(COLOR_BTN_PRESSED, COLOR_TEXT_GOLD))
	btn.add_theme_stylebox_override("focus", _create_button_style(COLOR_BTN_HOVER, COLOR_TEXT_GOLD))
	return btn


func _create_option_button() -> OptionButton:
	var opt := OptionButton.new()
	opt.custom_minimum_size = Vector2(0, 44)
	opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	opt.add_theme_font_size_override("font_size", 18)
	opt.add_theme_color_override("font_color", COLOR_TEXT_CREAM)
	opt.add_theme_color_override("font_hover_color", COLOR_TEXT_GOLD)
	opt.add_theme_color_override("font_pressed_color", COLOR_TEXT_GOLD)
	opt.add_theme_color_override("font_focus_color", COLOR_TEXT_GOLD)

	opt.add_theme_stylebox_override("normal", _create_button_style(COLOR_BTN_NORMAL, COLOR_BORDER_GOLD))
	opt.add_theme_stylebox_override("hover", _create_button_style(COLOR_BTN_HOVER, COLOR_TEXT_GOLD))
	opt.add_theme_stylebox_override("pressed", _create_button_style(COLOR_BTN_PRESSED, COLOR_TEXT_GOLD))
	opt.add_theme_stylebox_override("focus", _create_button_style(COLOR_BTN_HOVER, COLOR_TEXT_GOLD))
	return opt


func _create_button_style(bg_color: Color, border_color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg_color
	style.border_color = border_color
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.content_margin_left = 16.0
	style.content_margin_right = 16.0
	style.content_margin_top = 8.0
	style.content_margin_bottom = 8.0
	return style
