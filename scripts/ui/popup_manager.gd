extends Node

const COIN_ICON = preload("res://assets/ui/reward-coin.png")
const STAR_ICON = preload("res://assets/ui/victory-star.png")
const ADS_ICON = preload("res://assets/ui/menu_ads.svg")
const RIVAL_ICON = preload("res://assets/ui/menu_rival.svg")
const POWER_ICONS = {
	"cut": preload("res://assets/ui/power_cut.svg"),
	"weave": preload("res://assets/ui/power_web.svg"),
	"boost": preload("res://assets/ui/power_speed.svg"),
	"stun": preload("res://assets/ui/power_freeze.svg"),
	"timer": preload("res://assets/ui/hud_clock.svg"),
	"cloak": preload("res://assets/ui/power_cloak.svg")
}
const POWER_TITLES = {
	"cut": "CUT WEB",
	"weave": "CREATE WEB",
	"boost": "SPEED DASH",
	"stun": "FREEZE WEB",
	"timer": "SLOW CLOCK",
	"cloak": "INVISIBILITY"
}
const POWER_DESCS = {
	"cut": "Snip connecting web strands to trap or free paths.",
	"weave": "Spin extra web strands to capture distant prey.",
	"boost": "Sprint across threads with explosive spider speed.",
	"stun": "Freeze nearby garden insects inside the web.",
	"timer": "Slow down time so bugs can never escape.",
	"cloak": "Turn invisible to stealth past rival spiders."
}

const DAILY_REWARDS := [
	{"coins": 20, "label": "20 COINS"},
	{"coins": 30, "label": "30 COINS"},
	{"coins": 40, "label": "40 COINS"},
	{"coins": 50, "label": "50 COINS"},
	{"coins": 60, "label": "60 COINS"},
	{"coins": 80, "label": "80 COINS"},
	{"coins": 150, "label": "150 COINS\n+ 2 WEBS"}
]

const DAILY_SAVE_PATH := "user://spider_wars_daily_streak.cfg"

var support_popup_shown_this_session := false
var GameFont = preload("res://scripts/ui/GameFont.gd")

func _get_autoload(autoload_name: String) -> Node:
	if is_inside_tree():
		return get_node_or_null("/root/" + autoload_name)
	var tree := Engine.get_main_loop() as SceneTree
	if tree and tree.root:
		return tree.root.get_node_or_null(autoload_name)
	return null

func open_popup_animated(popup_root: Control, bg: Control) -> void:
	popup_root.pivot_offset = popup_root.size * 0.5
	popup_root.scale = Vector2.ZERO
	if bg:
		bg.modulate.a = 0.0
	var tw := popup_root.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_parallel(true)
	tw.tween_property(popup_root, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if bg:
		tw.tween_property(bg, "modulate:a", 1.0, 0.22)

func close_popup_animated(popup_root: Control, bg: Control, on_done: Callable = Callable()) -> void:
	popup_root.pivot_offset = popup_root.size * 0.5
	var tw := popup_root.create_tween()
	tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.set_parallel(true)
	tw.tween_property(popup_root, "scale", Vector2.ZERO, 0.20).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if bg:
		tw.tween_property(bg, "modulate:a", 0.0, 0.20)
	tw.chain().tween_callback(func():
		if on_done.is_valid():
			on_done.call()
		if is_instance_valid(popup_root):
			popup_root.queue_free()
		if is_instance_valid(bg):
			bg.queue_free()
	)

func _wire_button_juice(btn: Button) -> void:
	btn.pivot_offset = btn.size * 0.5
	btn.button_down.connect(func():
		btn.pivot_offset = btn.size * 0.5
		var tw := btn.create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_property(btn, "scale", Vector2(0.92, 0.92), 0.06).set_trans(Tween.TRANS_QUAD)
	)
	btn.button_up.connect(func():
		var tw := btn.create_tween()
		tw.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tw.tween_property(btn, "scale", Vector2.ONE, 0.10).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	)

func make_red_close_button(at: Vector2, size := Vector2(60, 60)) -> Button:
	var btn := Button.new()
	btn.text = "✖"
	btn.position = at
	btn.size = size
	btn.custom_minimum_size = size
	btn.add_theme_font_size_override("font_size", 28)
	btn.add_theme_color_override("font_color", Color.WHITE)
	btn.add_theme_color_override("font_outline_color", Color("330000"))
	btn.add_theme_constant_override("outline_size", 4)
	var st := StyleBoxFlat.new()
	st.bg_color = Color("e83b3b")
	st.border_color = Color("ffffff")
	st.set_border_width_all(3)
	st.border_width_bottom = 6
	st.set_corner_radius_all(14)
	var hv := st.duplicate()
	hv.bg_color = Color("ff5252")
	btn.add_theme_stylebox_override("normal", st)
	btn.add_theme_stylebox_override("hover", hv)
	btn.add_theme_stylebox_override("pressed", hv)
	_wire_button_juice(btn)
	return btn

# --- SUPPORT POPUPS (RATE, COFFEE, SHARE, NO ADS TODAY) ---
func show_rate_popup(parent: Node) -> void:
	show_home_support_popup(parent, 0)

func show_share_popup(parent: Node) -> void:
	show_home_support_popup(parent, 1)

func show_coffee_popup(parent: Node) -> void:
	show_home_support_popup(parent, 2)

func show_no_ads_today_popup(parent: Node) -> void:
	show_home_support_popup(parent, 3)

func show_home_support_popup(parent: Node, action_idx: int = -1) -> void:
	if support_popup_shown_this_session:
		return
	var settings := _get_autoload("AppSettings")
	var rated: bool = settings != null and settings.has_method("is_app_rated") and settings.is_app_rated()
	var coffee_done: bool = settings != null and settings.has_method("is_coffee_purchased") and settings.is_coffee_purchased()
	var ads := _get_autoload("AdsManager")
	var is_no_ads: bool = ads != null and (ads.no_fill_this_launch or ads.is_ad_free())

	var pick := action_idx
	if pick < 0 or pick > 3:
		var choices: Array[int] = []
		if not rated:
			choices.append(0)
		choices.append(1)
		if not coffee_done:
			choices.append(2)
		if is_no_ads:
			choices.append(3)
		if choices.is_empty():
			return
		pick = choices[randi() % choices.size()]
	elif (pick == 0 and rated) or (pick == 2 and coffee_done):
		return
	support_popup_shown_this_session = true

	var layer := CanvasLayer.new()
	layer.layer = 150
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	parent.add_child(layer)

	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.01, 0.05, 0.04, 0.78)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(bg)

	var card_size := Vector2(720, 560)
	var root_popup := Control.new()
	root_popup.size = card_size
	root_popup.custom_minimum_size = card_size
	root_popup.position = Vector2((1920 - card_size.x) * 0.5, (1080 - card_size.y) * 0.5)
	layer.add_child(root_popup)

	var border_col: Color
	match pick:
		0: border_col = Color("f39c12") # Rate Gold
		1: border_col = Color("3498db") # Share Blue
		2: border_col = Color("9b59b6") # Coffee Purple
		_: border_col = Color("2ecc71") # No Ads Mint Green

	var card := PanelContainer.new()
	card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var cs := StyleBoxFlat.new()
	cs.bg_color = Color(0.07, 0.15, 0.11, 0.98)
	cs.border_color = border_col
	cs.set_border_width_all(4)
	cs.border_width_bottom = 8
	cs.set_corner_radius_all(24)
	card.add_theme_stylebox_override("panel", cs)
	root_popup.add_child(card)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 36)
	margin.add_theme_constant_override("margin_right", 36)
	margin.add_theme_constant_override("margin_top", 32)
	margin.add_theme_constant_override("margin_bottom", 32)
	card.add_child(margin)

	var content := VBoxContainer.new()
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation", 18)
	margin.add_child(content)

	# If No Ads Today active and this isn't already the dedicated No Ads card, show mint badge
	if is_no_ads and pick != 3:
		var mint_badge := PanelContainer.new()
		mint_badge.custom_minimum_size = Vector2(320, 36)
		mint_badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var mbs := StyleBoxFlat.new()
		mbs.bg_color = Color("2ecc71")
		mbs.set_corner_radius_all(10)
		mint_badge.add_theme_stylebox_override("panel", mbs)
		var mbl := Label.new()
		mbl.text = "★ NO ADS TODAY ACTIVE ★"
		mbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		mbl.add_theme_font_override("font", GameFont.title_font())
		mbl.add_theme_font_size_override("font_size", 18)
		mbl.add_theme_color_override("font_color", Color("0a3517"))
		mint_badge.add_child(mbl)
		content.add_child(mint_badge)

	# Header Title
	var titles := [
		"LOVE SPIDER TERRITORY?",
		"SHARE THE HUNT",
		"A COFFEE FOR THE DEV?",
		"★ NO ADS TODAY ACTIVE ★"
	]
	var title := Label.new()
	title.text = titles[pick]
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", GameFont.title_font())
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", Color("ffd166"))
	title.add_theme_color_override("font_outline_color", Color("0b2b11"))
	title.add_theme_constant_override("outline_size", 6)
	content.add_child(title)

	# Central Visual
	match pick:
		0:
			# 5 Gold Stars Row
			var stars_row := HBoxContainer.new()
			stars_row.alignment = BoxContainer.ALIGNMENT_CENTER
			stars_row.add_theme_constant_override("separation", 12)
			for i in range(5):
				var s := TextureRect.new()
				s.texture = STAR_ICON
				s.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				s.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				s.custom_minimum_size = Vector2(56, 56)
				stars_row.add_child(s)
			content.add_child(stars_row)
		1:
			# Share Spider / Web Icon Badge
			var icon_box := PanelContainer.new()
			icon_box.custom_minimum_size = Vector2(80, 80)
			icon_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			var ibs := StyleBoxFlat.new()
			ibs.bg_color = Color(0.12, 0.28, 0.42, 0.8)
			ibs.border_color = Color("3498db")
			ibs.set_border_width_all(2)
			ibs.set_corner_radius_all(18)
			icon_box.add_theme_stylebox_override("panel", ibs)
			var ic := TextureRect.new()
			ic.texture = RIVAL_ICON
			ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ic.custom_minimum_size = Vector2(56, 56)
			ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			icon_box.add_child(ic)
			content.add_child(icon_box)
		2:
			# Coffee / Gold Coin Icon Badge
			var icon_box := PanelContainer.new()
			icon_box.custom_minimum_size = Vector2(80, 80)
			icon_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			var ibs := StyleBoxFlat.new()
			ibs.bg_color = Color(0.28, 0.16, 0.36, 0.8)
			ibs.border_color = Color("9b59b6")
			ibs.set_border_width_all(2)
			ibs.set_corner_radius_all(18)
			icon_box.add_theme_stylebox_override("panel", ibs)
			var ic := TextureRect.new()
			ic.texture = COIN_ICON
			ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ic.custom_minimum_size = Vector2(56, 56)
			ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			icon_box.add_child(ic)
			content.add_child(icon_box)
		3:
			# No Ads Badge
			var icon_box := PanelContainer.new()
			icon_box.custom_minimum_size = Vector2(80, 80)
			icon_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			var ibs := StyleBoxFlat.new()
			ibs.bg_color = Color(0.10, 0.30, 0.18, 0.8)
			ibs.border_color = Color("2ecc71")
			ibs.set_border_width_all(2)
			ibs.set_corner_radius_all(18)
			icon_box.add_theme_stylebox_override("panel", ibs)
			var ic := TextureRect.new()
			ic.texture = ADS_ICON
			ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ic.custom_minimum_size = Vector2(56, 56)
			ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			icon_box.add_child(ic)
			content.add_child(icon_box)

	# Description Text
	var descs := [
		"Enjoying the spider hunt?\nYour 5-star review helps us grow and weave new levels!",
		"Invite your friends to battle rival spiders\nand master the garden web together!",
		"Support indie development & upcoming spider powers!\nCoffee is a one-time $1.99 consumable.",
		"Enjoy Spider Territory with ZERO interstitial ads this session!\nThanks for being an awesome player."
	]
	var desc := Label.new()
	desc.text = descs[pick]
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_font_size_override("font_size", 22)
	desc.add_theme_color_override("font_color", Color("d8f3dc"))
	content.add_child(desc)

	# Dedicated CTA Action Button
	var cta_btn: Button
	match pick:
		0:
			cta_btn = _action_button("★ RATE 5 STARS ★", Color("f39c12"), Color("d68910"))
			cta_btn.pressed.connect(func():
				var ad := _get_autoload("AdsManager")
				if ad and ad.has_method("request_rate_app"):
					ad.request_rate_app()
				close_popup_animated(root_popup, bg, layer.queue_free)
			)
		1:
			cta_btn = _action_button("SHARE GAME WITH FRIENDS", Color("3498db"), Color("2980b9"))
			cta_btn.pressed.connect(func():
				var ad := _get_autoload("AdsManager")
				if ad and ad.has_method("request_share_game"):
					ad.request_share_game()
				desc.text = "Link copied to clipboard! Share it with friends."
			)
		2:
			cta_btn = _action_button("☕ BUY DEV A COFFEE · $1.99", Color("9b59b6"), Color("8e44ad"))
			cta_btn.pressed.connect(func():
				var billing := _get_autoload("BillingManager")
				if billing and billing.has_method("purchase_coffee"):
					billing.purchase_coffee()
				close_popup_animated(root_popup, bg, layer.queue_free)
			)
		3:
			cta_btn = _action_button("LET'S WEAVE WEBS! 🕸", Color("2ecc71"), Color("27ae60"))
			cta_btn.pressed.connect(func():
				close_popup_animated(root_popup, bg, layer.queue_free)
			)

	cta_btn.custom_minimum_size = Vector2(480, 72)
	cta_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	content.add_child(cta_btn)

	# Close Button (child of root_popup, NOT card!)
	var close_btn := make_red_close_button(Vector2(root_popup.size.x - 24, -20))
	close_btn.pressed.connect(func():
		close_popup_animated(root_popup, bg, layer.queue_free)
	)
	root_popup.add_child(close_btn)

	open_popup_animated(root_popup, bg)

# --- DAILY REWARD POPUP ---
func show_daily_reward_popup(parent: Node) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 150
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	parent.add_child(layer)

	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.01, 0.05, 0.04, 0.78)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(bg)

	var root_popup := Control.new()
	root_popup.size = Vector2(980, 700)
	root_popup.custom_minimum_size = root_popup.size
	root_popup.position = Vector2(470, 190)
	layer.add_child(root_popup)

	var card := PanelContainer.new()
	card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var cs := StyleBoxFlat.new()
	cs.bg_color = Color(0.06, 0.14, 0.10, 0.98)
	cs.border_color = Color("f39c12")
	cs.set_border_width_all(4)
	cs.border_width_bottom = 8
	cs.set_corner_radius_all(24)
	card.add_theme_stylebox_override("panel", cs)
	root_popup.add_child(card)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 36)
	margin.add_theme_constant_override("margin_right", 36)
	margin.add_theme_constant_override("margin_top", 32)
	margin.add_theme_constant_override("margin_bottom", 32)
	card.add_child(margin)

	var content := VBoxContainer.new()
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation", 24)
	margin.add_child(content)

	var title := Label.new()
	title.text = "7-DAY DAILY REWARDS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", GameFont.title_font())
	title.add_theme_font_size_override("font_size", 42)
	title.add_theme_color_override("font_color", Color("ffd166"))
	content.add_child(title)

	var streak_info := _get_streak_info()
	var current_day: int = streak_info["day"]
	var can_claim: bool = streak_info["can_claim"]

	# 7 Cards Grid
	var grid := HBoxContainer.new()
	grid.alignment = BoxContainer.ALIGNMENT_CENTER
	grid.add_theme_constant_override("separation", 14)
	content.add_child(grid)

	for i in range(7):
		var day_idx := i + 1
		var is_past: bool = day_idx < current_day or (day_idx == current_day and not can_claim)
		var is_today: bool = day_idx == current_day and can_claim

		var day_panel := PanelContainer.new()
		day_panel.custom_minimum_size = Vector2(116, 170)
		var ds := StyleBoxFlat.new()
		ds.bg_color = Color(0.12, 0.24, 0.18) if not is_today else Color(0.20, 0.40, 0.25)
		ds.border_color = Color("f39c12") if is_today else Color(0.18, 0.32, 0.24)
		ds.set_border_width_all(3 if is_today else 2)
		ds.border_width_bottom = 6 if is_today else 3
		ds.set_corner_radius_all(14)
		day_panel.add_theme_stylebox_override("panel", ds)

		var d_box := VBoxContainer.new()
		d_box.alignment = BoxContainer.ALIGNMENT_CENTER
		d_box.add_theme_constant_override("separation", 8)
		day_panel.add_child(d_box)

		var d_title := Label.new()
		d_title.text = "DAY %d" % day_idx
		d_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		d_title.add_theme_font_override("font", GameFont.title_font())
		d_title.add_theme_font_size_override("font_size", 18)
		d_title.add_theme_color_override("font_color", Color("ffd166") if is_today else Color.WHITE)
		d_box.add_child(d_title)

		var icon := TextureRect.new()
		icon.texture = COIN_ICON
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size = Vector2(48, 48)
		d_box.add_child(icon)

		var r_label := Label.new()
		r_label.text = "✔" if is_past else DAILY_REWARDS[i]["label"]
		r_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		r_label.add_theme_font_size_override("font_size", 24 if is_past else 14)
		r_label.add_theme_color_override("font_color", Color("2ecc71") if is_past else Color("f1faee"))
		d_box.add_child(r_label)

		grid.add_child(day_panel)

	# Claim / Status Button
	var claim_btn := _action_button("CLAIM TODAY'S REWARD" if can_claim else "COME BACK TOMORROW", Color("2ecc71") if can_claim else Color("7f8c8d"), Color("27ae60"))
	claim_btn.disabled = not can_claim
	var ad_2x_btn: Button = null
	claim_btn.pressed.connect(func():
		if can_claim:
			_claim_daily_reward(current_day)
			claim_btn.disabled = true
			claim_btn.text = "REWARD CLAIMED! ✓"
			if is_instance_valid(ad_2x_btn):
				ad_2x_btn.visible = false
			var gm := _get_autoload("GameManager")
			if gm:
				gm.add_coins(DAILY_REWARDS[current_day - 1]["coins"])
				if current_day == 7:
					gm.power_stock["weave"] += 2
					gm.save_progress()
	)
	content.add_child(claim_btn)

	var ads := _get_autoload("AdsManager")
	if can_claim and ads != null and ads.has_method("is_rewarded_ready") and ads.is_rewarded_ready():
		var base_coins: int = DAILY_REWARDS[current_day - 1]["coins"]
		ad_2x_btn = _action_button("WATCH AD · 2× COINS (%d)" % (base_coins * 2), Color("f39c12"), Color("d35400"))
		ad_2x_btn.pressed.connect(func():
			if ads.has_method("show_rewarded_power"):
				ads.show_rewarded_power(func():
					_claim_daily_reward(current_day)
					claim_btn.disabled = true
					claim_btn.text = "2× REWARD CLAIMED! ✓"
					ad_2x_btn.visible = false
					var gm := _get_autoload("GameManager")
					if gm:
						gm.add_coins(base_coins * 2)
						if current_day == 7:
							gm.power_stock["weave"] += 2
							gm.save_progress()
				)
		)
		content.add_child(ad_2x_btn)

	var close_btn := make_red_close_button(Vector2(root_popup.size.x - 24, -20))
	close_btn.pressed.connect(func():
		close_popup_animated(root_popup, bg, layer.queue_free)
	)
	root_popup.add_child(close_btn)

	open_popup_animated(root_popup, bg)

# --- UPGRADES / TOYS POPUP ---
func show_upgrades_popup(parent: Node) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 150
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	parent.add_child(layer)

	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.01, 0.05, 0.04, 0.78)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(bg)

	var root_popup := Control.new()
	root_popup.size = Vector2(1060, 840)
	root_popup.custom_minimum_size = root_popup.size
	root_popup.position = Vector2(430, 120)
	layer.add_child(root_popup)

	var card := PanelContainer.new()
	card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var cs := StyleBoxFlat.new()
	cs.bg_color = Color(0.06, 0.14, 0.10, 0.98)
	cs.border_color = Color("8e44ad")
	cs.set_border_width_all(4)
	cs.border_width_bottom = 8
	cs.set_corner_radius_all(24)
	card.add_theme_stylebox_override("panel", cs)
	root_popup.add_child(card)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 36)
	margin.add_theme_constant_override("margin_right", 36)
	margin.add_theme_constant_override("margin_top", 30)
	margin.add_theme_constant_override("margin_bottom", 30)
	card.add_child(margin)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 16)
	margin.add_child(content)

	var title := Label.new()
	title.text = "SPIDER POWERS & UPGRADES"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", GameFont.title_font())
	title.add_theme_font_size_override("font_size", 38)
	title.add_theme_color_override("font_color", Color("ffd166"))
	content.add_child(title)

	var gm := _get_autoload("GameManager")
	var power_keys := ["cut", "weave", "boost", "stun", "timer", "cloak"]

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(980, 500)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(scroll)

	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 12)
	scroll.add_child(list)

	for key in power_keys:
		var row := PanelContainer.new()
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var rs := StyleBoxFlat.new()
		rs.bg_color = Color(0.10, 0.20, 0.15)
		rs.border_color = Color(0.18, 0.32, 0.24)
		rs.set_border_width_all(2)
		rs.border_width_bottom = 4
		rs.set_corner_radius_all(14)
		rs.content_margin_left = 16
		rs.content_margin_right = 16
		rs.content_margin_top = 10
		rs.content_margin_bottom = 10
		row.add_theme_stylebox_override("panel", rs)

		var hbox := HBoxContainer.new()
		hbox.alignment = BoxContainer.ALIGNMENT_CENTER
		hbox.add_theme_constant_override("separation", 18)
		row.add_child(hbox)

		# Icon slot box
		var icon_slot := PanelContainer.new()
		icon_slot.custom_minimum_size = Vector2(72, 72)
		var is_style := StyleBoxFlat.new()
		is_style.bg_color = Color(0.05, 0.12, 0.08)
		is_style.border_color = Color("38b000")
		is_style.set_border_width_all(2)
		is_style.set_corner_radius_all(14)
		icon_slot.add_theme_stylebox_override("panel", is_style)
		var ic := TextureRect.new()
		ic.texture = POWER_ICONS.get(key, COIN_ICON)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_slot.add_child(ic)
		hbox.add_child(icon_slot)

		# Text Middle VBox
		var mid_vbox := VBoxContainer.new()
		mid_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mid_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
		hbox.add_child(mid_vbox)

		var p_title := Label.new()
		p_title.text = POWER_TITLES[key]
		p_title.add_theme_font_override("font", GameFont.title_font())
		p_title.add_theme_font_size_override("font_size", 22)
		p_title.add_theme_color_override("font_color", Color("ffd166"))
		mid_vbox.add_child(p_title)

		var p_desc := Label.new()
		p_desc.text = POWER_DESCS[key]
		p_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		p_desc.add_theme_font_size_override("font_size", 16)
		p_desc.add_theme_color_override("font_color", Color("d8f3dc"))
		mid_vbox.add_child(p_desc)

		# Buy button
		var stock: int = gm.power_stock.get(key, 0) if gm else 0
		var buy_btn := Button.new()
		buy_btn.text = "5 COINS\nOWNED: %d" % stock
		buy_btn.custom_minimum_size = Vector2(165, 72)
		buy_btn.add_theme_font_override("font", GameFont.title_font())
		buy_btn.add_theme_font_size_override("font_size", 16)
		buy_btn.add_theme_color_override("font_color", Color.WHITE)
		var b_st := StyleBoxFlat.new()
		b_st.bg_color = Color("2ecc71")
		b_st.border_color = Color("1e824c")
		b_st.set_border_width_all(2)
		b_st.border_width_bottom = 5
		b_st.set_corner_radius_all(12)
		var b_hv := b_st.duplicate()
		b_hv.bg_color = Color("27ae60")
		buy_btn.add_theme_stylebox_override("normal", b_st)
		buy_btn.add_theme_stylebox_override("hover", b_hv)
		buy_btn.add_theme_stylebox_override("pressed", b_hv)
		_wire_button_juice(buy_btn)

		var captured_key: String = key
		buy_btn.pressed.connect(func():
			if gm and gm.purchase_power(captured_key):
				var new_stock: int = gm.power_stock[captured_key]
				buy_btn.text = "5 COINS\nOWNED: %d" % new_stock
		)
		hbox.add_child(buy_btn)
		list.add_child(row)

	# Bulk bundle
	var bundle_btn := _action_button("★ BUY ALL 6 POWERS · 25 COINS (SAVE 5) ★", Color("9b59b6"), Color("8e44ad"))
	bundle_btn.pressed.connect(func():
		if gm and gm.coins >= 25:
			gm.set_coins(gm.coins - 25)
			for pk in power_keys:
				gm.power_stock[pk] += 1
			gm.save_progress()
			bundle_btn.text = "BUNDLE PURCHASED! ✓"
	)
	content.add_child(bundle_btn)

	var close_btn := make_red_close_button(Vector2(root_popup.size.x - 24, -20))
	close_btn.pressed.connect(func():
		close_popup_animated(root_popup, bg, layer.queue_free)
	)
	root_popup.add_child(close_btn)

	open_popup_animated(root_popup, bg)

# --- IN-APP UPDATE POPUP (GOOGLE PLAY STORE) ---
func show_in_app_update_popup(parent: Node, is_downloaded: bool = false) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 150
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	parent.add_child(layer)

	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.01, 0.05, 0.04, 0.78)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(bg)

	var card_size := Vector2(720, 560)
	var root_popup := Control.new()
	root_popup.size = card_size
	root_popup.custom_minimum_size = card_size
	root_popup.position = Vector2((1920 - card_size.x) * 0.5, (1080 - card_size.y) * 0.5)
	layer.add_child(root_popup)

	var card := PanelContainer.new()
	card.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var cs := StyleBoxFlat.new()
	cs.bg_color = Color(0.07, 0.15, 0.11, 0.98)
	cs.border_color = Color("2ecc71") if is_downloaded else Color("2980b9")
	cs.set_border_width_all(4)
	cs.border_width_bottom = 8
	cs.set_corner_radius_all(24)
	card.add_theme_stylebox_override("panel", cs)
	root_popup.add_child(card)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 36)
	margin.add_theme_constant_override("margin_right", 36)
	margin.add_theme_constant_override("margin_top", 32)
	margin.add_theme_constant_override("margin_bottom", 32)
	card.add_child(margin)

	var content := VBoxContainer.new()
	content.alignment = BoxContainer.ALIGNMENT_CENTER
	content.add_theme_constant_override("separation", 18)
	margin.add_child(content)

	# Title
	var title := Label.new()
	title.text = "★ UPDATE READY! ★" if is_downloaded else "NEW UPDATE AVAILABLE!"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", GameFont.title_font())
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", Color("ffd166"))
	title.add_theme_color_override("font_outline_color", Color("0b2b11"))
	title.add_theme_constant_override("outline_size", 6)
	content.add_child(title)

	# Central Visual Badge
	var icon_box := PanelContainer.new()
	icon_box.custom_minimum_size = Vector2(80, 80)
	icon_box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var ibs := StyleBoxFlat.new()
	ibs.bg_color = Color(0.10, 0.26, 0.38, 0.8) if not is_downloaded else Color(0.10, 0.30, 0.18, 0.8)
	ibs.border_color = Color("3498db") if not is_downloaded else Color("2ecc71")
	ibs.set_border_width_all(2)
	ibs.set_corner_radius_all(18)
	icon_box.add_theme_stylebox_override("panel", ibs)
	var ic := TextureRect.new()
	ic.texture = RIVAL_ICON if not is_downloaded else COIN_ICON
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.custom_minimum_size = Vector2(56, 56)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon_box.add_child(ic)
	content.add_child(icon_box)

	# Description
	var desc := Label.new()
	desc.text = "A new version of Spider Territory has finished downloading!\nRestart now to enjoy the latest levels, balance updates & improvements." if is_downloaded else "A fresh version of Spider Territory is available on Google Play!\nUpdate now for brand new levels, bug fixes & smoother gameplay."
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.add_theme_font_size_override("font_size", 22)
	desc.add_theme_color_override("font_color", Color("d8f3dc"))
	content.add_child(desc)

	# Action CTA Button
	var cta_btn: Button
	if is_downloaded:
		cta_btn = _action_button("RESTART APP TO UPDATE", Color("2ecc71"), Color("1e824c"))
		cta_btn.pressed.connect(func():
			var ads := _get_autoload("AdsManager")
			if ads and ads.has_method("complete_in_app_update"):
				ads.complete_in_app_update()
			close_popup_animated(root_popup, bg, layer.queue_free)
		)
	else:
		cta_btn = _action_button("UPDATE NOW ON PLAY STORE", Color("3498db"), Color("2980b9"))
		cta_btn.pressed.connect(func():
			var ads := _get_autoload("AdsManager")
			if ads and ads.has_method("start_in_app_update"):
				ads.start_in_app_update()
			close_popup_animated(root_popup, bg, layer.queue_free)
		)

	cta_btn.custom_minimum_size = Vector2(480, 72)
	cta_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	content.add_child(cta_btn)

	# Red Close Button [✖]
	var close_btn := make_red_close_button(Vector2(root_popup.size.x - 24, -20))
	close_btn.pressed.connect(func():
		close_popup_animated(root_popup, bg, layer.queue_free)
	)
	root_popup.add_child(close_btn)

	open_popup_animated(root_popup, bg)

# --- HELPERS ---
func _action_button(text: String, bg_color: Color, border_color: Color) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = Vector2(700, 72)
	btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	btn.add_theme_font_override("font", GameFont.title_font())
	btn.add_theme_font_size_override("font_size", 24)
	btn.add_theme_color_override("font_color", Color.WHITE)
	btn.add_theme_color_override("font_outline_color", Color("0b2b11"))
	btn.add_theme_constant_override("outline_size", 5)

	var st := StyleBoxFlat.new()
	st.bg_color = bg_color
	st.border_color = border_color
	st.set_border_width_all(3)
	st.border_width_bottom = 6
	st.set_corner_radius_all(16)
	var hv := st.duplicate()
	hv.bg_color = bg_color.lightened(0.12)
	btn.add_theme_stylebox_override("normal", st)
	btn.add_theme_stylebox_override("hover", hv)
	btn.add_theme_stylebox_override("pressed", hv)
	_wire_button_juice(btn)
	return btn

func _get_streak_info() -> Dictionary:
	var save := ConfigFile.new()
	save.load(DAILY_SAVE_PATH)
	var last_claim_unix: int = int(save.get_value("streak", "last_claim", 0))
	var current_day: int = clampi(int(save.get_value("streak", "day", 1)), 1, 7)

	var now_unix: int = int(Time.get_unix_time_from_system())
	var elapsed_sec := now_unix - last_claim_unix

	var can_claim := (last_claim_unix == 0) or (elapsed_sec >= 82800)
	if last_claim_unix > 0 and elapsed_sec > 172800:
		current_day = 1

	return {"day": current_day, "can_claim": can_claim}

func _claim_daily_reward(day: int) -> void:
	var save := ConfigFile.new()
	save.load(DAILY_SAVE_PATH)
	var now_unix: int = int(Time.get_unix_time_from_system())
	save.set_value("streak", "last_claim", now_unix)
	var next_day := 1 if day >= 7 else day + 1
	save.set_value("streak", "day", next_day)
	save.save(DAILY_SAVE_PATH)
