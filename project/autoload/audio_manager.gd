# SPDX-License-Identifier: MIT
# Copyright (c) 2026 Piotr 'utak3r' Borys <piotr.borys@gmail.com>

extends Node

const MENU_MUSIC_PATH := "res://sounds/mainmenu.ogg"
const GAMEPLAY_MUSIC_PATH := "res://sounds/gameplay.ogg"
const PLACE_SFX_PATH := "res://sounds/place.ogg"
const FLIP_SFX_PATH := "res://sounds/flip.ogg"

const CROSSFADE_SEC := 0.6
const SFX_POOL_SIZE := 8
const MUTE_DB := -80.0

var _menu_stream: AudioStream = null
var _gameplay_stream: AudioStream = null
var _place_stream: AudioStream = null
var _flip_stream: AudioStream = null

var _music_players: Array[AudioStreamPlayer] = []
var _active_music_idx: int = 0
var _current_music_path: String = ""
var _fade_tween: Tween = null

var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_cursor: int = 0

var _music_enabled: bool = true
var _music_volume: float = 0.75
var _sfx_volume: float = 0.85


func _ready() -> void:
	_menu_stream = _load_audio(MENU_MUSIC_PATH, true)
	_gameplay_stream = _load_audio(GAMEPLAY_MUSIC_PATH, true)
	_place_stream = _load_audio(PLACE_SFX_PATH, false)
	_flip_stream = _load_audio(FLIP_SFX_PATH, false)

	for i in range(2):
		var player := AudioStreamPlayer.new()
		player.name = "MusicPlayer_%d" % i
		player.volume_db = MUTE_DB
		add_child(player)
		_music_players.append(player)

	for i in range(SFX_POOL_SIZE):
		var sfx := AudioStreamPlayer.new()
		sfx.name = "SfxPlayer_%d" % i
		add_child(sfx)
		_sfx_players.append(sfx)

	apply_settings(
		SettingsManager.music_enabled,
		SettingsManager.music_volume,
		SettingsManager.sfx_volume
	)


func _exit_tree() -> void:
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_tween = null
	for p in _music_players:
		p.stop()
		p.stream = null
	for p in _sfx_players:
		p.stop()
		p.stream = null
	_menu_stream = null
	_gameplay_stream = null
	_place_stream = null
	_flip_stream = null


func apply_settings(music_enabled: bool, music_volume: float, sfx_volume: float) -> void:
	_music_enabled = music_enabled
	_music_volume = clampf(music_volume, 0.0, 1.0)
	_sfx_volume = clampf(sfx_volume, 0.0, 1.0)

	var active := _music_players[_active_music_idx]
	if not _music_enabled or _music_volume <= 0.001:
		if _fade_tween != null and _fade_tween.is_valid():
			_fade_tween.kill()
		for p in _music_players:
			p.volume_db = MUTE_DB
			p.stream_paused = true
	else:
		var target_db := _linear_to_db_safe(_music_volume)
		if active.stream != null:
			if active.playing:
				active.stream_paused = false
			else:
				active.play()
			if _fade_tween == null or not _fade_tween.is_valid():
				active.volume_db = target_db


func play_menu_music() -> void:
	_play_music(MENU_MUSIC_PATH, _menu_stream)


func play_gameplay_music() -> void:
	_play_music(GAMEPLAY_MUSIC_PATH, _gameplay_stream)


func play_place_sfx() -> void:
	_play_sfx(_place_stream, randf_range(0.96, 1.04))


func play_flip_sfx() -> void:
	_play_sfx(_flip_stream, randf_range(0.94, 1.07))


func _play_music(track_path: String, stream: AudioStream) -> void:
	if stream == null:
		return
	if _current_music_path == track_path:
		var cur := _music_players[_active_music_idx]
		if _music_enabled and _music_volume > 0.001:
			cur.stream_paused = false
			if not cur.playing:
				cur.volume_db = _linear_to_db_safe(_music_volume)
				cur.play()
		return

	_current_music_path = track_path
	var old_player := _music_players[_active_music_idx]
	_active_music_idx = 1 - _active_music_idx
	var new_player := _music_players[_active_music_idx]

	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()

	new_player.stream = stream
	new_player.stream_paused = false

	if not _music_enabled or _music_volume <= 0.001:
		old_player.stop()
		new_player.volume_db = MUTE_DB
		new_player.play()
		new_player.stream_paused = true
		return

	var target_db := _linear_to_db_safe(_music_volume)
	new_player.volume_db = MUTE_DB
	new_player.play()

	if old_player.playing and not old_player.stream_paused:
		_fade_tween = create_tween()
		_fade_tween.set_parallel(true)
		_fade_tween.tween_property(new_player, "volume_db", target_db, CROSSFADE_SEC) \
			.set_trans(Tween.TRANS_SINE) \
			.set_ease(Tween.EASE_OUT)
		_fade_tween.tween_property(old_player, "volume_db", MUTE_DB, CROSSFADE_SEC) \
			.set_trans(Tween.TRANS_SINE) \
			.set_ease(Tween.EASE_IN)
		_fade_tween.set_parallel(false)
		_fade_tween.tween_callback(old_player.stop)
	else:
		old_player.stop()
		_fade_tween = create_tween()
		_fade_tween.tween_property(new_player, "volume_db", target_db, CROSSFADE_SEC * 0.6) \
			.set_trans(Tween.TRANS_SINE) \
			.set_ease(Tween.EASE_OUT)


func _play_sfx(stream: AudioStream, pitch: float) -> void:
	if stream == null or _sfx_volume <= 0.001:
		return
	var player := _sfx_players[_sfx_cursor]
	_sfx_cursor = (_sfx_cursor + 1) % _sfx_players.size()
	player.stream = stream
	player.pitch_scale = pitch
	player.volume_db = _linear_to_db_safe(_sfx_volume)
	player.play()


func _load_audio(path: String, should_loop: bool) -> AudioStream:
	if not ResourceLoader.exists(path):
		push_warning("AudioManager: missing audio file '%s'" % path)
		return null
	var stream := load(path) as AudioStream
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = should_loop
	return stream


static func _linear_to_db_safe(linear: float) -> float:
	if linear <= 0.001:
		return MUTE_DB
	return linear_to_db(linear)
