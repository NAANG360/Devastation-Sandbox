extends Node

var username: String = "Guest"
var kills: int = 0
var deaths: int = 0
var is_admin: bool = false
var is_owner: bool = false
var power_level: int = 0
var account_tampered: bool = false
var owner_test_ads_enabled: bool = false

# MULTIPLAYER FAST TRAVEL MEMORY
var target_scene: String = "res://main.tscn"
var auto_reconnect: bool = false
var was_host: bool = false
var last_ip: String = "127.0.0.1"

# TAILED BEAST TRACKING
var has_fragment: bool = false
var current_fragment_id: int = 0
var has_beast: bool = false
var current_beast_id: int = 0

# ADMOB & UNLOCKS
var chakra_ads_watched: int = 0
var has_chakra_unlocked: bool = false

signal show_pickup_notification(text: String, color: Color)
signal reward_ad_completed(code: String)
signal reward_ad_failed(code: String, reason: String)
signal reward_ad_dismissed(code: String, earned_reward: bool)

const SAVE_PATH = "user://player_save.cfg"

# ==========================================
# GLOBAL ADMOB REWARDED AD SYSTEM
# ==========================================
# Live AdMob App & Ad Unit IDs
var admob_app_id: String = "ca-app-pub-5296582589119631~9594868697"
var banner_id: String = "ca-app-pub-5296582589119631/6992791476"
var interstitial_id: String = "ca-app-pub-5296582589119631/2126748960"
var rewarded_id: String = "ca-app-pub-5296582589119631/9330809384"
var rewarded_interstitial_id: String = "ca-app-pub-5296582589119631/4697071980"
var native_advanced_id: String = "ca-app-pub-5296582589119631/6704646048"
var app_open_id: String = "ca-app-pub-5296582589119631/1563642184"
# Add your 32-char Android test device IDs here when ready:
var test_device_ids: Array[String] = []
var _last_action_ad_ms: int = 0
const ACTION_AD_COOLDOWN_MS: int = 16000

var interstitial_ad: InterstitialAd = null
var _interstitial_loader: InterstitialAdLoader = null
var _interstitial_load_cb: InterstitialAdLoadCallback = null
var _interstitial_content_cb: FullScreenContentCallback = null
var is_interstitial_loading: bool = false

var rewarded_interstitial_ad: RewardedInterstitialAd = null
var _rew_int_loader: RewardedInterstitialAdLoader = null
var _rew_int_load_cb: RewardedInterstitialAdLoadCallback = null
var _rew_int_content_cb: FullScreenContentCallback = null
var is_rew_int_loading: bool = false

var banner_view: AdView = null
var is_banner_loaded: bool = false
var rewarded_ad: RewardedAd = null
var _ad_loader: RewardedAdLoader = null
var _init_listener: OnInitializationCompleteListener = null
var load_callback: RewardedAdLoadCallback = null
var content_callback: FullScreenContentCallback = null
var reward_listener: OnUserEarnedRewardListener = null

var is_admob_ready: bool = false
var is_admob_initializing: bool = false
var is_ad_loading: bool = false
var is_ad_showing: bool = false
var pending_code: String = ""
var active_reward_code: String = ""
var phone_car_rotation_index: int = 0
var _reward_earned_for_current_ad: bool = false
var _pending_request_gen: int = 0

func _ready():
	load_data()
	apply_mobile_optimizations()
	if DisplayServer.get_name() != "headless":
		get_tree().create_timer(1.0).timeout.connect(_init_admob)

func is_admob_available() -> bool:
	return Engine.has_singleton("PoingGodotAdMob") and Engine.has_singleton("PoingGodotAdMobRewardedAd")

func _init_admob():
	if is_admob_ready or is_admob_initializing:
		return
	if not is_admob_available():
		print("[AdMob] Native PoingGodotAdMob singleton not found (Desktop/Editor or missing Android AARs).")
		return

	is_admob_initializing = true
	print("[AdMob] Initializing SDK...")
	_init_listener = OnInitializationCompleteListener.new()
	_init_listener.on_initialization_complete = _on_admob_initialized
	if not test_device_ids.is_empty():
		var req_cfg := RequestConfiguration.new()
		req_cfg.test_device_ids = test_device_ids
		MobileAds.set_request_configuration(req_cfg)
	MobileAds.initialize(_init_listener)

	# Fallback in case initialization callback doesn't fire on some devices
	get_tree().create_timer(3.0).timeout.connect(func():
		if not is_admob_ready and is_admob_available():
			print("[AdMob] Init fallback triggered; marking ready and loading ad.")
			is_admob_initializing = false
			is_admob_ready = true
			_load_ad()
			_load_interstitial()
			_load_rewarded_interstitial()
			refresh_banner_visibility()
	)

func _on_admob_initialized(_status: InitializationStatus):
	print("[AdMob] SDK Initialization complete.")
	is_admob_initializing = false
	is_admob_ready = true
	_load_ad()
	_load_interstitial()
	_load_rewarded_interstitial()
	refresh_banner_visibility()

func _load_ad():
	if is_ad_loading or is_ad_showing or not is_admob_ready or rewarded_ad != null:
		return
	if not is_admob_available():
		return

	is_ad_loading = true
	print("[AdMob] Requesting new Rewarded Ad...")

	load_callback = RewardedAdLoadCallback.new()
	load_callback.on_ad_loaded = _on_ad_loaded
	load_callback.on_ad_failed_to_load = _on_ad_failed

	_ad_loader = RewardedAdLoader.new()
	_ad_loader.load(rewarded_id, AdRequest.new(), load_callback)

func _on_ad_loaded(ad: RewardedAd):
	print("[AdMob] Rewarded Ad successfully loaded.")
	is_ad_loading = false
	rewarded_ad = ad

	content_callback = FullScreenContentCallback.new()
	content_callback.on_ad_dismissed_full_screen_content = _on_ad_closed
	content_callback.on_ad_failed_to_show_full_screen_content = _on_ad_show_failed
	content_callback.on_ad_showed_full_screen_content = func(): print("[AdMob] Ad showed full screen.")
	content_callback.on_ad_clicked = func(): print("[AdMob] Ad clicked.")
	content_callback.on_ad_impression = func(): print("[AdMob] Ad impression recorded.")
	rewarded_ad.full_screen_content_callback = content_callback

	if pending_code != "":
		_show_ad()

func _on_ad_failed(error: LoadAdError):
	var err_msg = error.message if error else "Unknown load error"
	print("[AdMob] Ad failed to load: ", err_msg)
	is_ad_loading = false
	if pending_code != "":
		var failed_code = pending_code
		pending_code = ""
		reward_ad_failed.emit(failed_code, err_msg)
	# Retry preloading after 5 seconds
	if is_inside_tree():
		get_tree().create_timer(5.0).timeout.connect(_load_ad)

func _on_ad_show_failed(error: AdError):
	var err_msg = error.message if error else "Failed to show ad"
	print("[AdMob] Ad failed to show: ", err_msg)
	var failed_code = active_reward_code
	is_ad_showing = false
	active_reward_code = ""
	pending_code = ""
	if rewarded_ad != null:
		rewarded_ad.destroy()
		rewarded_ad = null
	if failed_code != "":
		reward_ad_failed.emit(failed_code, err_msg)
	_load_ad()

func _on_ad_closed():
	print("[AdMob] Ad dismissed by user.")
	is_ad_showing = false
	if rewarded_ad != null:
		rewarded_ad.destroy()
		rewarded_ad = null

	var finished_code = active_reward_code
	# Small delay so deferred on_user_earned_reward always resolves before dismiss notification
	get_tree().create_timer(0.35).timeout.connect(func():
		var earned = _reward_earned_for_current_ad
		if active_reward_code == finished_code:
			active_reward_code = ""
		if finished_code != "":
			reward_ad_dismissed.emit(finished_code, earned)
	)
	_load_ad()

# ANY SCRIPT (Gift Button, Phone, or Menu) CAN CALL THIS
func is_owner_account() -> bool:
	return is_owner or username == AccountSecurity.OWNER_USER

func should_show_ads() -> bool:
	if is_owner_account():
		return owner_test_ads_enabled
	return true

func _load_interstitial() -> void:
	if is_interstitial_loading or not is_admob_ready or interstitial_ad != null:
		return
	if not Engine.has_singleton("PoingGodotAdMobInterstitialAd"):
		return
	is_interstitial_loading = true
	_interstitial_load_cb = InterstitialAdLoadCallback.new()
	_interstitial_load_cb.on_ad_loaded = func(ad: InterstitialAd):
		is_interstitial_loading = false
		interstitial_ad = ad
		_interstitial_content_cb = FullScreenContentCallback.new()
		_interstitial_content_cb.on_ad_dismissed_full_screen_content = func():
			is_ad_showing = false
			if interstitial_ad != null:
				interstitial_ad.destroy()
				interstitial_ad = null
			_load_interstitial()
		_interstitial_content_cb.on_ad_failed_to_show_full_screen_content = func(_err: AdError):
			is_ad_showing = false
			if interstitial_ad != null:
				interstitial_ad.destroy()
				interstitial_ad = null
			_load_interstitial()
		interstitial_ad.full_screen_content_callback = _interstitial_content_cb
	_interstitial_load_cb.on_ad_failed_to_load = func(_err: LoadAdError):
		is_interstitial_loading = false
		if is_inside_tree():
			get_tree().create_timer(8.0).timeout.connect(_load_interstitial)
	_interstitial_loader = InterstitialAdLoader.new()
	_interstitial_loader.load(interstitial_id, AdRequest.new(), _interstitial_load_cb)

func _load_rewarded_interstitial() -> void:
	if is_rew_int_loading or not is_admob_ready or rewarded_interstitial_ad != null:
		return
	if not Engine.has_singleton("PoingGodotAdMobRewardedInterstitialAd"):
		return
	is_rew_int_loading = true
	_rew_int_load_cb = RewardedInterstitialAdLoadCallback.new()
	_rew_int_load_cb.on_ad_loaded = func(ad: RewardedInterstitialAd):
		is_rew_int_loading = false
		rewarded_interstitial_ad = ad
		_rew_int_content_cb = FullScreenContentCallback.new()
		_rew_int_content_cb.on_ad_dismissed_full_screen_content = func():
			is_ad_showing = false
			if rewarded_interstitial_ad != null:
				rewarded_interstitial_ad.destroy()
				rewarded_interstitial_ad = null
			_load_rewarded_interstitial()
		_rew_int_content_cb.on_ad_failed_to_show_full_screen_content = func(_err: AdError):
			is_ad_showing = false
			if rewarded_interstitial_ad != null:
				rewarded_interstitial_ad.destroy()
				rewarded_interstitial_ad = null
			_load_rewarded_interstitial()
		rewarded_interstitial_ad.full_screen_content_callback = _rew_int_content_cb
	_rew_int_load_cb.on_ad_failed_to_load = func(_err: LoadAdError):
		is_rew_int_loading = false
		if is_inside_tree():
			get_tree().create_timer(10.0).timeout.connect(_load_rewarded_interstitial)
	_rew_int_loader = RewardedInterstitialAdLoader.new()
	_rew_int_loader.load(rewarded_interstitial_id, AdRequest.new(), _rew_int_load_cb)

func refresh_banner_visibility() -> void:
	if not is_admob_ready or not Engine.has_singleton("PoingGodotAdMobAdView"):
		return
	if not should_show_ads():
		if banner_view != null:
			banner_view.hide()
		return
	if banner_view == null:
		var ad_sz := AdSize.get_current_orientation_anchored_adaptive_banner_ad_size(AdSize.FULL_WIDTH)
		banner_view = AdView.new(banner_id, ad_sz, AdPosition.Values.TOP)
		banner_view.load_ad(AdRequest.new())
		is_banner_loaded = true
	banner_view.show()

func trigger_action_ad(action_tag: String = "action") -> void:
	if not should_show_ads():
		return
	if is_ad_showing or not is_admob_available():
		return
	var now_ms := Time.get_ticks_msec()
	if now_ms - _last_action_ad_ms < ACTION_AD_COOLDOWN_MS:
		return
	_last_action_ad_ms = now_ms
	print("[AdMob] Action ad triggered: ", action_tag)
	if interstitial_ad != null:
		is_ad_showing = true
		interstitial_ad.show()
	elif rewarded_interstitial_ad != null:
		is_ad_showing = true
		rewarded_interstitial_ad.show(OnUserEarnedRewardListener.new())
	elif rewarded_ad != null:
		play_ad_for_code("action_" + action_tag)
	else:
		_load_interstitial()
		_load_rewarded_interstitial()
		_load_ad()

func play_ad_for_code(code: String):
	print("[AdMob] Requested ad playback for code: ", code)
	if not should_show_ads():
		# Owner bypass: grant reward immediately without showing an ad!
		reward_ad_completed.emit(code)
		return
	if is_ad_showing:
		print("[AdMob] An ad is already showing.")
		return

	if not is_admob_available():
		print("[AdMob] AdMob unavailable on this platform.")
		reward_ad_failed.emit(code, "Ads require Android build")
		return

	pending_code = code
	_pending_request_gen += 1
	var req_gen = _pending_request_gen

	if rewarded_ad != null:
		_show_ad()
	else:
		print("[AdMob] Ad not cached yet. Fetching now...")
		if is_admob_ready:
			_load_ad()
		else:
			_init_admob()

		# Safety timeout so UI never stays stuck on "Loading Ad..."
		get_tree().create_timer(12.0).timeout.connect(func():
			if _pending_request_gen == req_gen and pending_code == code and not is_ad_showing:
				pending_code = ""
				is_ad_loading = false
				reward_ad_failed.emit(code, "Ad timed out")
		)

func _show_ad():
	if rewarded_ad == null:
		_load_ad()
		return
	is_ad_showing = true
	_reward_earned_for_current_ad = false
	active_reward_code = pending_code
	pending_code = ""

	reward_listener = OnUserEarnedRewardListener.new()
	reward_listener.on_user_earned_reward = _on_reward_earned
	print("[AdMob] Displaying Rewarded Ad for: ", active_reward_code)
	rewarded_ad.show(reward_listener)

func _on_reward_earned(_rewarded_item):
	if _reward_earned_for_current_ad:
		return
	_reward_earned_for_current_ad = true
	var code = active_reward_code
	print("[AdMob] REWARD VERIFIED! Processing code: ", code)

	var local_player = _get_local_player()

	match code:
		"chakra_gift":
			chakra_ads_watched += 1
			print("[AdMob] Chakra ad watched. Total: ", chakra_ads_watched, "/5")
			if chakra_ads_watched >= 5 and not has_chakra_unlocked:
				has_chakra_unlocked = true
				print("[AdMob] CHAKRA MODE UNLOCKED PERMANENTLY!")
				if local_player and local_player.has_method("live_unlock_chakra"):
					local_player.live_unlock_chakra()
			save_data()

		"9999":
			# Handled by NetworkManager._on_ad_reward_received("9999") for full car rotation;
			# fallback here only if NetworkManager isn't connected.
			if reward_ad_completed.get_connections().is_empty():
				var base_cars: Array[String] = [
					"res://cube_car.tscn",
					"res://Rangerover.tscn",
					"res://landrover.tscn",
					"res://defender.tscn"
				]
				var chosen: String = base_cars[phone_car_rotation_index % base_cars.size()]
				phone_car_rotation_index += 1
				if local_player and local_player.has_method("spawn_specific_car"):
					local_player.spawn_specific_car(chosen)

		"7771", "7772", "7773", "7774":
			# Only fallback-spawn here if NetworkManager isn't listening to reward_ad_completed
			if reward_ad_completed.get_connections().is_empty():
				var car_paths = {
					"7771": "res://cube_car.tscn",
					"7772": "res://Rangerover.tscn",
					"7773": "res://landrover.tscn",
					"7774": "res://defender.tscn"
				}
				var chosen_car = car_paths.get(code, "")
				if local_player and local_player.has_method("spawn_specific_car"):
					local_player.spawn_specific_car(chosen_car)

	# Broadcast AFTER state is updated so NetworkManager / Gift button / PhoneUI read fresh values
	reward_ad_completed.emit(code)

# Comprehensive search to reliably locate the local player node
func _get_local_player() -> Node:
	var uid = str(multiplayer.get_unique_id())

	# 1. Search root by multiplayer ID
	var p = get_tree().root.find_child(uid, true, false)
	if p: return p

	# 2. Search group 'player' or 'players'
	var players = get_tree().get_nodes_in_group("player")
	if players.is_empty():
		players = get_tree().get_nodes_in_group("players")

	for pl in players:
		if pl.is_multiplayer_authority():
			return pl
	if not players.is_empty():
		return players[0]

	# 3. Direct named search
	p = get_tree().root.find_child("Player", true, false)
	if p: return p

	return null

# ==========================================
# EXTREME MOBILE PERFORMANCE BOOSTER
# ==========================================
func apply_mobile_optimizations():
	if DisplayServer.get_name() == "headless":
		return
	var vp = get_viewport()
	if not vp:
		return
	# Cap frames to prevent thermal throttling
	Engine.max_fps = 256

	# Render 3D viewport at 65% resolution
	vp.scaling_3d_scale = 0.90 if (OS.has_feature("mobile") or OS.has_feature("android")) else 1.0
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR

	# Disable heavy anti-aliasing
	vp.msaa_3d = Viewport.MSAA_DISABLED
	vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	vp.use_taa = false

	# Drop physics step to 30 ticks for battery longevity
	Engine.physics_ticks_per_second = 45

	# Strip heavy world environment effects
	var env = vp.world_3d.fallback_environment if vp.world_3d else null
	if env:
		env.glow_enabled = false
		env.ssao_enabled = false
		env.ssil_enabled = false
		env.sdfgi_enabled = false

func save_data():
	var config = ConfigFile.new()
	config.set_value("Player", "username", username)
	config.set_value("Player", "kills", kills)
	config.set_value("Player", "deaths", deaths)
	config.set_value("Player", "has_fragment", has_fragment)
	config.set_value("Player", "current_fragment_id", current_fragment_id)
	config.set_value("Player", "has_beast", has_beast)
	config.set_value("Player", "current_beast_id", current_beast_id)
	config.set_value("Player", "chakra_ads_watched", chakra_ads_watched)
	config.set_value("Player", "has_chakra_unlocked", has_chakra_unlocked)
	config.save(SAVE_PATH)

func load_data() -> bool:
	var acct := AccountSecurity.load_and_verify_account()
	if acct.get("found", false):
		username = str(acct.get("username", "Guest"))
		is_owner = bool(acct.get("is_owner", false))
		is_admin = bool(acct.get("is_admin", false))
		power_level = int(acct.get("power_level", 0))
		account_tampered = bool(acct.get("tampered", false))
	var config = ConfigFile.new()
	var err = config.load(SAVE_PATH)
	if err != OK: return false
	username = config.get_value("Player", "username", "Guest")
	kills = config.get_value("Player", "kills", 0)
	deaths = config.get_value("Player", "deaths", 0)
	has_fragment = config.get_value("Player", "has_fragment", false)
	current_fragment_id = config.get_value("Player", "current_fragment_id", 0)
	has_beast = config.get_value("Player", "has_beast", false)
	current_beast_id = config.get_value("Player", "current_beast_id", 0)
	chakra_ads_watched = config.get_value("Player", "chakra_ads_watched", 0)
	has_chakra_unlocked = config.get_value("Player", "has_chakra_unlocked", false)
	return true
