# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Piotr 'utak3r' Borys <piotr.borys@gmail.com>

class_name GameHUD
extends CanvasLayer

signal restart_requested()
signal main_menu_requested()

const COLOR_PANEL_BG := Color(0.11, 0.08, 0.06, 0.88)
const COLOR_CARD_BG := Color(0.13, 0.095, 0.07, 0.96)
const COLOR_BORDER_GOLD := Color(0.76, 0.60, 0.30, 0.85)
const COLOR_TEXT_CREAM := Color(0.96, 0.93, 0.86, 1.0)
const COLOR_TEXT_GOLD := Color(0.95, 0.82, 0.48, 1.0)
const COLOR_BTN_NORMAL := Color(0.22, 0.16, 0.11, 1.0)
const COLOR_BTN_HOVER := Color(0.32, 0.23, 0.15, 1.0)
const COLOR_BTN_PRESSED := Color(0.17, 0.12, 0.08, 1.0)
const COLOR_BACKDROP := Color(0.05, 0.04, 0.03, 0.65)

var _black_score_label: Label
var _white_score_label: Label
var _turn_label: Label

var _toast_panel: PanelContainer
var _toast_label: Label
var _toast_tween: Tween

var _pause_overlay: ColorRect
var _game_over_overlay: ColorRect
var _winner_label: Label
var _final_score_label: Label


func _ready() -> void:
	layer = 10
	_build_ui()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key_event := event as InputEventKey
		if key_event.keycode == KEY_ESCAPE and key_event.pressed and not key_event.is_echo():
			if _game_over_overlay == null or not _game_over_overlay.visible:
				_toggle_pause()
				get_viewport().set_input_as_handled()


func update_scores(black: int, white: int) -> void:
	if _black_score_label != null:
		_black_score_label.text = "Black: %d" % black
	if _white_score_label != null:
		_white_score_label.text = "White: %d" % white


func set_turn_text(text: String) -> void:
	if _turn_label != null:
		_turn_label.text = text


func show_pass_toast(message: String, duration: float = 1.2) -> void:
	if _toast_panel == null or _toast_label == null:
		return

	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()

	_toast_label.text = message
	_toast_panel.modulate.a = 0.0
	_toast_panel.visible = true

	var fade_in := 0.15
	var fade_out := 0.20
	var hold := maxf(0.1, duration - fade_in - fade_out)

	_toast_tween = create_tween()
	_toast_tween.tween_property(_toast_panel, "modulate:a", 1.0, fade_in)
	_toast_tween.tween_interval(hold)
	_toast_tween.tween_property(_toast_panel, "modulate:a", 0.0, fade_out)
	_toast_tween.tween_callback(func() -> void: _toast_panel.visible = false)


func show_game_over(black: int, white: int) -> void:
	if _pause_overlay != null:
		_pause_overlay.visible = false

	if _winner_label != null:
		if black > white:
			_winner_label.text = "Black Wins!"
		elif white > black:
			_winner_label.text = "White Wins!"
		else:
			_winner_label.text = "It's a Draw!"

	if _final_score_label != null:
		_final_score_label.text = "Black %d — %d White" % [black, white]

	if _game_over_overlay != null:
		_game_over_overlay.visible = true


func hide_overlays() -> void:
	if _pause_overlay != null:
		_pause_overlay.visible = false
	if _game_over_overlay != null:
		_game_over_overlay.visible = false
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	if _toast_panel != null:
		_toast_panel.visible = false
		_toast_panel.modulate.a = 1.0


func is_pause_open() -> bool:
	return _pause_overlay != null and _pause_overlay.visible


func _build_ui() -> void:
	var root := Control.new()
	root.name = "HUDRoot"
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_build_top_bar(root)
	_build_pass_toast(root)
	_build_pause_overlay(root)
	_build_game_over_overlay(root)


func _build_top_bar(parent: Control) -> void:
	var bar_panel := PanelContainer.new()
	bar_panel.name = "TopBar"
	bar_panel.anchor_left = 0.0
	bar_panel.anchor_top = 0.0
	bar_panel.anchor_right = 1.0
	bar_panel.anchor_bottom = 0.0
	bar_panel.offset_bottom = 64.0
	bar_panel.mouse_filter = Control.MOUSE_FILTER_STOP

	var bar_style := StyleBoxFlat.new()
	bar_style.bg_color = COLOR_PANEL_BG
	bar_style.border_color = COLOR_BORDER_GOLD
	bar_style.border_width_bottom = 2
	bar_style.content_margin_left = 24.0
	bar_style.content_margin_right = 24.0
	bar_style.content_margin_top = 10.0
	bar_style.content_margin_bottom = 10.0
	bar_panel.add_theme_stylebox_override("panel", bar_style)
	parent.add_child(bar_panel)

	var hbox := HBoxContainer.new()
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_theme_constant_override("separation", 16)
	bar_panel.add_child(hbox)

	# Left: Black disc indicator + score
	var left_box := HBoxContainer.new()
	left_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	left_box.add_theme_constant_override("separation", 10)
	hbox.add_child(left_box)

	left_box.add_child(_create_disc_indicator(true))
	_black_score_label = _create_label("Black: 2", 22, COLOR_TEXT_CREAM)
	left_box.add_child(_black_score_label)

	# Center: Turn indicator
	var center_box := HBoxContainer.new()
	center_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_box.alignment = BoxContainer.ALIGNMENT_CENTER
	hbox.add_child(center_box)

	_turn_label = _create_label("Black's Turn", 24, COLOR_TEXT_GOLD)
	_turn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center_box.add_child(_turn_label)

	# Right: White disc indicator + score + Menu button
	var right_box := HBoxContainer.new()
	right_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_box.alignment = BoxContainer.ALIGNMENT_END
	right_box.add_theme_constant_override("separation", 12)
	hbox.add_child(right_box)

	right_box.add_child(_create_disc_indicator(false))
	_white_score_label = _create_label("White: 2", 22, COLOR_TEXT_CREAM)
	right_box.add_child(_white_score_label)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(12, 0)
	right_box.add_child(spacer)

	var menu_btn := _create_button("Menu", Vector2(96, 38), 18)
	menu_btn.focus_mode = Control.FOCUS_NONE
	menu_btn.pressed.connect(_on_menu_button_pressed)
	right_box.add_child(menu_btn)


func _build_pass_toast(parent: Control) -> void:
	var center := CenterContainer.new()
	center.name = "PassToastContainer"
	center.anchor_left = 0.0
	center.anchor_top = 0.0
	center.anchor_right = 1.0
	center.anchor_bottom = 0.0
	center.offset_top = 84.0
	center.offset_bottom = 148.0
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(center)

	_toast_panel = PanelContainer.new()
	_toast_panel.name = "PassToast"
	_toast_panel.visible = false
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var pill_style := StyleBoxFlat.new()
	pill_style.bg_color = COLOR_CARD_BG
	pill_style.border_color = COLOR_BORDER_GOLD
	pill_style.set_border_width_all(2)
	pill_style.set_corner_radius_all(24)
	pill_style.content_margin_left = 28.0
	pill_style.content_margin_right = 28.0
	pill_style.content_margin_top = 10.0
	pill_style.content_margin_bottom = 10.0
	_toast_panel.add_theme_stylebox_override("panel", pill_style)
	center.add_child(_toast_panel)

	_toast_label = _create_label("", 20, COLOR_TEXT_GOLD)
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_panel.add_child(_toast_label)


func _build_pause_overlay(parent: Control) -> void:
	_pause_overlay = ColorRect.new()
	_pause_overlay.name = "PauseOverlay"
	_pause_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_overlay.color = COLOR_BACKDROP
	_pause_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_pause_overlay.visible = false
	parent.add_child(_pause_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pause_overlay.add_child(center)

	var card := _create_card_panel(Vector2(340, 0))
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 16)
	card.add_child(vbox)

	var title := _create_label("Paused", 32, COLOR_TEXT_GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	var resume_btn := _create_button("Resume", Vector2(240, 48), 20)
	resume_btn.pressed.connect(func() -> void: _pause_overlay.visible = false)
	vbox.add_child(resume_btn)

	var restart_btn := _create_button("Restart", Vector2(240, 48), 20)
	restart_btn.pressed.connect(_on_restart_pressed)
	vbox.add_child(restart_btn)

	var menu_btn := _create_button("Main Menu", Vector2(240, 48), 20)
	menu_btn.pressed.connect(_on_main_menu_pressed)
	vbox.add_child(menu_btn)


func _build_game_over_overlay(parent: Control) -> void:
	_game_over_overlay = ColorRect.new()
	_game_over_overlay.name = "GameOverOverlay"
	_game_over_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_game_over_overlay.color = COLOR_BACKDROP
	_game_over_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_game_over_overlay.visible = false
	parent.add_child(_game_over_overlay)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_game_over_overlay.add_child(center)

	var card := _create_card_panel(Vector2(380, 0))
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 16)
	card.add_child(vbox)

	_winner_label = _create_label("Black Wins!", 34, COLOR_TEXT_GOLD)
	_winner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_winner_label)

	_final_score_label = _create_label("Black 32 — 32 White", 22, COLOR_TEXT_CREAM)
	_final_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_final_score_label)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 6)
	vbox.add_child(spacer)

	var play_again_btn := _create_button("Play Again", Vector2(240, 48), 20)
	play_again_btn.pressed.connect(_on_restart_pressed)
	vbox.add_child(play_again_btn)

	var menu_btn := _create_button("Main Menu", Vector2(240, 48), 20)
	menu_btn.pressed.connect(_on_main_menu_pressed)
	vbox.add_child(menu_btn)


func _create_disc_indicator(is_black: bool) -> Panel:
	var disc := Panel.new()
	disc.custom_minimum_size = Vector2(22, 22)
	disc.size_flags_vertical = Control.SIZE_SHRINK_CENTER

	var style := StyleBoxFlat.new()
	style.set_corner_radius_all(11)
	style.set_border_width_all(2)
	if is_black:
		style.bg_color = Color(0.08, 0.08, 0.09, 1.0)
		style.border_color = Color(0.55, 0.50, 0.42, 1.0)
	else:
		style.bg_color = Color(0.95, 0.93, 0.88, 1.0)
		style.border_color = Color(0.68, 0.62, 0.50, 1.0)
	disc.add_theme_stylebox_override("panel", style)
	return disc


func _create_card_panel(min_size: Vector2) -> PanelContainer:
	var card := PanelContainer.new()
	card.custom_minimum_size = min_size

	var style := StyleBoxFlat.new()
	style.bg_color = COLOR_CARD_BG
	style.border_color = COLOR_BORDER_GOLD
	style.set_border_width_all(2)
	style.set_corner_radius_all(14)
	style.content_margin_left = 36.0
	style.content_margin_right = 36.0
	style.content_margin_top = 30.0
	style.content_margin_bottom = 30.0
	card.add_theme_stylebox_override("panel", style)
	return card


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

	btn.add_theme_stylebox_override("normal", _create_button_style(COLOR_BTN_NORMAL, COLOR_BORDER_GOLD))
	btn.add_theme_stylebox_override("hover", _create_button_style(COLOR_BTN_HOVER, COLOR_TEXT_GOLD))
	btn.add_theme_stylebox_override("pressed", _create_button_style(COLOR_BTN_PRESSED, COLOR_TEXT_GOLD))
	btn.add_theme_stylebox_override("focus", _create_button_style(COLOR_BTN_HOVER, COLOR_TEXT_GOLD))
	return btn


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


func _toggle_pause() -> void:
	if _pause_overlay != null:
		_pause_overlay.visible = not _pause_overlay.visible


func _on_menu_button_pressed() -> void:
	if _game_over_overlay != null and _game_over_overlay.visible:
		return
	_toggle_pause()


func _on_restart_pressed() -> void:
	hide_overlays()
	restart_requested.emit()


func _on_main_menu_pressed() -> void:
	main_menu_requested.emit()
