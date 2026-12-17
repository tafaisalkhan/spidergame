extends Node

const SAVE_PATH := "user://spider_wars_progress.cfg"
const BACKGROUND_MUSIC = preload("res://assets/sound/backgroud.mp3")

var music_enabled := true
var sfx_enabled := true
var app_rated := false
var coffee_purchased := false
var open_streak_days := 0
var last_open_date := ""
var ad_free_until_unix := 0
var pending_streak_ad_free_notice := false
var music_player: AudioStreamPlayer

func _ready() -> void:
	if not OS.get_cmdline_args().has("--script"):
		var save := ConfigFile.new()
		if save.load(SAVE_PATH) == OK:
			music_enabled = bool(save.get_value("settings", "music", true))
			sfx_enabled = bool(save.get_value("settings", "sfx", true))
			app_rated = bool(save.get_value("support", "app_rated", false))
			coffee_purchased = bool(save.get_value("support", "coffee_purchased", false))
			open_streak_days = int(save.get_value("streak", "open_streak_days", 0))
			last_open_date = str(save.get_value("streak", "last_open_date", ""))
			ad_free_until_unix = int(save.get_value("streak", "ad_free_until_unix", 0))
			pending_streak_ad_free_notice = bool(save.get_value("streak", "pending_streak_ad_free_notice", false))
		record_app_open_streak()
	music_player = AudioStreamPlayer.new()
	music_player.name = "BackgroundMusic"
	var soundtrack := BACKGROUND_MUSIC.duplicate() as AudioStreamMP3
	soundtrack.loop = true
	music_player.stream = soundtrack
	music_player.volume_db = -21.0
	add_child(music_player)
	if music_enabled:
		music_player.play()

func set_music_enabled(value: bool) -> void:
	music_enabled = value
	if is_instance_valid(music_player):
		if value and not music_player.playing:
			music_player.play()
		music_player.stream_paused = not value
	save_settings()
	get_node("/root/SignalHub").music_changed.emit(music_enabled)

func set_sfx_enabled(value: bool) -> void:
	sfx_enabled = value
	save_settings()
	get_node("/root/SignalHub").sfx_changed.emit(sfx_enabled)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED:
		record_app_open_streak()

func is_app_rated() -> bool:
	return app_rated

func mark_app_rated() -> void:
	if app_rated:
		return
	app_rated = true
	save_settings()

func is_coffee_purchased() -> bool:
	return coffee_purchased

func mark_coffee_purchased() -> void:
	if coffee_purchased:
		return
	coffee_purchased = true
	save_settings()

func is_streak_ad_free_active() -> bool:
	return ad_free_until_unix > int(Time.get_unix_time_from_system())

func consume_streak_ad_free_notice() -> bool:
	if not pending_streak_ad_free_notice:
		return false
	pending_streak_ad_free_notice = false
	save_settings()
	return true

func record_app_open_streak() -> bool:
	if OS.get_cmdline_args().has("--script"):
		return false
	var today := Time.get_date_string_from_system()
	if last_open_date == today:
		return false
	var streak := 1
	if not last_open_date.is_empty():
		var t_unix := Time.get_unix_time_from_datetime_string(today + "T00:00:00")
		var l_unix := Time.get_unix_time_from_datetime_string(last_open_date + "T00:00:00")
		var diff := (t_unix - l_unix) / 86400.0
		if absf(diff - 1.0) < 0.1:
			streak = open_streak_days + 1
	last_open_date = today
	open_streak_days = streak
	if open_streak_days >= 4:
		var now_unix := int(Time.get_unix_time_from_system())
		ad_free_until_unix = maxi(ad_free_until_unix, now_unix) + 86400
		open_streak_days = 0
		pending_streak_ad_free_notice = true
	save_settings()
	return true

func save_settings() -> void:
	if OS.get_cmdline_args().has("--script"):
		return
	var save := ConfigFile.new()
	save.load(SAVE_PATH)
	save.set_value("settings", "music", music_enabled)
	save.set_value("settings", "sfx", sfx_enabled)
	save.set_value("support", "app_rated", app_rated)
	save.set_value("support", "coffee_purchased", coffee_purchased)
	save.set_value("streak", "open_streak_days", open_streak_days)
	save.set_value("streak", "last_open_date", last_open_date)
	save.set_value("streak", "ad_free_until_unix", ad_free_until_unix)
	save.set_value("streak", "pending_streak_ad_free_notice", pending_streak_ad_free_notice)
	save.save(SAVE_PATH)
