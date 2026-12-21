extends Node

signal rewarded_ready_changed(ready: bool)
signal reward_granted(amount: int)
signal ad_load_failed(format: String, reason: String)
signal in_app_update_available(available: bool)
signal in_app_update_downloaded()

const TEST_IDS := "res://config/admob_test.cfg"
const SECRET_IDS := "res://admob_secrets.cfg"
const REWARDED_COINS := 50
const PLAY_STORE_URL := "https://play.google.com/store/apps/details?id=com.spidergame.rival"

# --- AdMob Anti-Suspension Policy Constants (Strictly Follows ADMOB_POLICY_STANDARD.md) ---
const INTERSTITIAL_EVERY_N_LEVELS := 3
const MIN_INTERSTITIAL_INTERVAL_SEC := 120.0
const MIN_SESSION_SECONDS_BEFORE_INTERSTITIAL := 60.0
const INTERSTITIAL_COOLDOWN_AFTER_REWARDED_SEC := 90.0
const MAX_INTERSTITIALS_PER_HOUR := 10
const ROLLING_HOUR_SEC := 3600.0

var plugin: Object
var banner_id := ""
var interstitial_id := ""
var rewarded_id := ""
var rewarded_ready := false
var pending_interstitial_action: Callable
var reward_pending := false
var pending_reward_action: Callable
var reward_paused_game := false
var was_paused_before_reward := false
var no_fill_this_launch := false

# --- Runtime Pacing State ---
var levels_since_interstitial := 0
var session_start_unix_sec := 0.0
var last_interstitial_unix_sec := -999999.0
var last_rewarded_unix_sec := -999999.0
var interstitial_timestamps_sec: Array[float] = []
var gameplay_active := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	session_start_unix_sec = Time.get_unix_time_from_system()
	if OS.is_debug_build():
		banner_id = "ca-app-pub-3940256099942544/6300978111"
		interstitial_id = "ca-app-pub-3940256099942544/1033173712"
		rewarded_id = "ca-app-pub-3940256099942544/5224354917"
	elif ResourceLoader.exists("res://admob_secrets.gd"):
		var secrets = load("res://admob_secrets.gd")
		if secrets != null:
			banner_id = str(secrets.BANNER_AD_ID)
			interstitial_id = str(secrets.INTERSTITIAL_AD_ID)
			rewarded_id = str(secrets.REWARDED_AD_ID)
	if banner_id.is_empty() or interstitial_id.is_empty() or rewarded_id.is_empty():
		var ids := ConfigFile.new()
		var cfg_path := SECRET_IDS if ResourceLoader.exists(SECRET_IDS) else TEST_IDS
		if ids.load(cfg_path) == OK:
			banner_id = str(ids.get_value("android", "banner_unit_id", ""))
			interstitial_id = str(ids.get_value("android", "interstitial_unit_id", ""))
			rewarded_id = str(ids.get_value("android", "rewarded_unit_id", ""))
	if banner_id.begins_with("ca-app-pub-3940256099942544") or banner_id.is_empty():
		no_fill_this_launch = true

	if not OS.has_feature("android") or not Engine.has_singleton("SpiderAds"):
		no_fill_this_launch = true
		return

	plugin = Engine.get_singleton("SpiderAds")
	plugin.interstitial_finished.connect(_on_interstitial_finished)
	plugin.rewarded_loaded.connect(_on_rewarded_loaded)
	plugin.reward_earned.connect(_on_reward_earned)
	plugin.rewarded_finished.connect(_on_rewarded_finished)
	if plugin.has_signal("ad_load_failed"):
		plugin.ad_load_failed.connect(_on_ad_load_failed)
	if plugin.has_signal("in_app_update_available"):
		plugin.connect("in_app_update_available", func(avail: bool): in_app_update_available.emit(avail))
	if plugin.has_signal("in_app_update_downloaded"):
		plugin.connect("in_app_update_downloaded", func(): in_app_update_downloaded.emit())
	plugin.initializeAds()
	plugin.loadInterstitial(interstitial_id)
	plugin.loadRewarded(rewarded_id)

func is_ad_free() -> bool:
	if not is_inside_tree():
		return false
	var billing := get_node_or_null("/root/BillingManager")
	if billing != null and billing.remove_ads_owned:
		return true
	var settings := get_node_or_null("/root/AppSettings")
	if settings != null and settings.has_method("is_streak_ad_free_active") and settings.is_streak_ad_free_active():
		return true
	return false

func set_gameplay_active(active: bool) -> void:
	gameplay_active = active
	if gameplay_active:
		hide_banner()

func show_banner() -> void:
	if is_ad_free() or gameplay_active:
		return
	if plugin != null:
		plugin.showBanner(banner_id)

func hide_banner() -> void:
	if plugin != null:
		plugin.hideBanner()

# --- Interstitial Anti-Suspension Pacing & Caps ---
func on_level_completed(completed_level: int) -> bool:
	set_gameplay_active(false)
	if is_ad_free():
		return false
	# Policy Rule: Level 1 completion must never show or count toward an interstitial
	if completed_level <= 1:
		return false
	levels_since_interstitial += 1
	# Policy Rule: Interstitials only every 3 completed levels
	if levels_since_interstitial >= INTERSTITIAL_EVERY_N_LEVELS:
		if can_show_interstitial_now():
			levels_since_interstitial = 0
			show_interstitial_then(Callable())
			return true
	return false

func can_show_interstitial_now() -> bool:
	if is_ad_free() or gameplay_active or not is_interstitial_ready():
		return false
	var now_sec := Time.get_unix_time_from_system()
	if (now_sec - session_start_unix_sec) < MIN_SESSION_SECONDS_BEFORE_INTERSTITIAL:
		return false
	# Policy Rule: Minimum 120 seconds between interstitials
	if (now_sec - last_interstitial_unix_sec) < MIN_INTERSTITIAL_INTERVAL_SEC:
		return false
	if (now_sec - last_rewarded_unix_sec) < INTERSTITIAL_COOLDOWN_AFTER_REWARDED_SEC:
		return false
	# Policy Rule: Maximum 10 interstitials per hour
	_prune_hourly_interstitial_log(now_sec)
	if interstitial_timestamps_sec.size() >= MAX_INTERSTITIALS_PER_HOUR:
		return false
	return true

func _prune_hourly_interstitial_log(now_sec: float) -> void:
	var cutoff := now_sec - ROLLING_HOUR_SEC
	for i in range(interstitial_timestamps_sec.size() - 1, -1, -1):
		if interstitial_timestamps_sec[i] < cutoff:
			interstitial_timestamps_sec.remove_at(i)

func show_interstitial_then(action: Callable) -> void:
	if is_ad_free() or gameplay_active:
		if action.is_valid():
			action.call()
		return
	if plugin == null or not is_interstitial_ready():
		if action.is_valid():
			action.call()
		return
	var now_sec := Time.get_unix_time_from_system()
	last_interstitial_unix_sec = now_sec
	interstitial_timestamps_sec.append(now_sec)
	pending_interstitial_action = action
	plugin.showInterstitial()

func show_result_interstitial() -> void:
	show_interstitial_then(Callable())

func is_interstitial_ready() -> bool:
	return plugin != null and plugin.isInterstitialReady()

func _on_interstitial_finished() -> void:
	if pending_interstitial_action.is_valid():
		var action := pending_interstitial_action
		pending_interstitial_action = Callable()
		action.call()

func is_rewarded_ready() -> bool:
	return rewarded_ready and plugin != null and plugin.isRewardedReady()

func show_rewarded_coins() -> bool:
	return _show_rewarded(_grant_rewarded_coins, false)

func show_rewarded_power(action: Callable) -> bool:
	return _show_rewarded(action, true)

func _show_rewarded(action: Callable, pause_game: bool) -> bool:
	if not is_rewarded_ready() or reward_pending:
		return false
	reward_pending = true
	pending_reward_action = action
	reward_paused_game = pause_game
	was_paused_before_reward = get_tree().paused
	if pause_game:
		get_tree().paused = true
	rewarded_ready = false
	rewarded_ready_changed.emit(false)
	if plugin != null:
		plugin.showRewarded()
	return true

func _on_rewarded_loaded() -> void:
	rewarded_ready = true
	rewarded_ready_changed.emit(true)

func _on_reward_earned() -> void:
	if not reward_pending:
		return
	reward_pending = false
	if pending_reward_action.is_valid():
		pending_reward_action.call()
	pending_reward_action = Callable()

func _grant_rewarded_coins() -> void:
	var gm := get_node_or_null("/root/GameManager")
	if gm and gm.has_method("add_coins"):
		gm.add_coins(REWARDED_COINS)
	reward_granted.emit(REWARDED_COINS)

func _on_rewarded_finished() -> void:
	reward_pending = false
	pending_reward_action = Callable()
	if reward_paused_game:
		get_tree().paused = was_paused_before_reward
	reward_paused_game = false

func _on_ad_load_failed(format: String, reason: String) -> void:
	push_warning("%s ad failed to load: %s" % [format, reason])
	ad_load_failed.emit(format, reason)

func request_rate_app() -> void:
	OS.shell_open(PLAY_STORE_URL)

func request_share_game() -> void:
	var share_text := "Play Spider Territory! Conquer the garden web: %s" % PLAY_STORE_URL
	DisplayServer.clipboard_set(share_text)

func check_in_app_update() -> void:
	if plugin != null and plugin.has_method("check_in_app_update"):
		plugin.call("check_in_app_update")

func start_in_app_update() -> void:
	if plugin != null and plugin.has_method("start_in_app_update"):
		plugin.call("start_in_app_update")
	else:
		OS.shell_open(PLAY_STORE_URL)

func complete_in_app_update() -> void:
	if plugin != null and plugin.has_method("complete_in_app_update"):
		plugin.call("complete_in_app_update")
