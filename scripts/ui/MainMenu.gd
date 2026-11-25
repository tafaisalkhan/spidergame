extends "res://scripts/ui/MenuScreenBase.gd"

const PLAY_ICON = preload("res://assets/ui/menu_play.svg")
const RIVAL_ICON = preload("res://assets/ui/menu_rival.svg")
const SETTINGS_ICON = preload("res://assets/ui/menu_settings.svg")
const STORE_ICON = preload("res://assets/ui/reward-coin.png")
const CLOCK_ICON = preload("res://assets/ui/hud_clock.svg")
const POWER_ICONS = {
	"cut": preload("res://assets/ui/power_cut.svg"),
	"weave": preload("res://assets/ui/power_web.svg"),
	"boost": preload("res://assets/ui/power_speed.svg"),
	"stun": preload("res://assets/ui/power_freeze.svg"),
	"timer": preload("res://assets/ui/hud_clock.svg"),
	"cloak": preload("res://assets/ui/power_cloak.svg")
}

var coin_label: Label
var _pulsing_badges: Array = []
var _anim_t := 0.0

func screen_title() -> String:
	return ""

func _process(delta: float) -> void:
	_anim_t += delta * 4.0
	var scale_val := 1.0 + sin(_anim_t) * 0.12
	for badge in _pulsing_badges:
		if is_instance_valid(badge):
			badge.pivot_offset = badge.size * 0.5
			badge.scale = Vector2(scale_val, scale_val)

func build_content() -> void:
	# Show Home Support Popup once per session
	call_deferred("_check_support_popup")

	# Wallet Display at Top Right
	var wallet_panel := PanelContainer.new()
	wallet_panel.position = Vector2(1480, 50)
	wallet_panel.size = Vector2(360, 75)
	var ws := StyleBoxFlat.new()
	ws.bg_color = Color(0.08, 0.18, 0.12, 0.95)
	ws.border_color = Color("ffd166")
	ws.set_border_width_all(3)
	ws.border_width_bottom = 6
	ws.set_corner_radius_all(16)
	wallet_panel.add_theme_stylebox_override("panel", ws)
	design.add_child(wallet_panel)

	var w_hbox := HBoxContainer.new()
	w_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	w_hbox.add_theme_constant_override("separation", 14)
	wallet_panel.add_child(w_hbox)

	var coin_icon := TextureRect.new()
	coin_icon.texture = COIN
	coin_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	coin_icon.custom_minimum_size = Vector2(48, 48)
	w_hbox.add_child(coin_icon)

	coin_label = make_label("0", 34, Color(1.0, 0.92, 0.40))
	coin_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	coin_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	coin_label.custom_minimum_size.x = 120
	w_hbox.add_child(coin_label)
	_refresh_coins()

	var hub := get_node_or_null("/root/SignalHub")
	if hub and hub.has_signal("coins_changed"):
		hub.coins_changed.connect(_refresh_coins.unbind(1))

	# Check Google Play In-App Updates
	var ads := get_node_or_null("/root/AdsManager")
	if ads:
		if ads.has_signal("in_app_update_available") and not ads.in_app_update_available.is_connected(_on_in_app_update_available):
			ads.in_app_update_available.connect(_on_in_app_update_available)
		if ads.has_signal("in_app_update_downloaded") and not ads.in_app_update_downloaded.is_connected(_on_in_app_update_downloaded):
			ads.in_app_update_downloaded.connect(_on_in_app_update_downloaded)
		ads.check_in_app_update()

	# Settings Button (Top Left)
	var settings_btn := Button.new()
	settings_btn.position = Vector2(60, 50)
	settings_btn.size = Vector2(75, 75)
	settings_btn.icon = SETTINGS_ICON
	settings_btn.expand_icon = true
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.12, 0.22, 0.17, 0.95)
	sb.border_color = Color(0.24, 0.38, 0.30)
	sb.set_border_width_all(3)
	sb.border_width_bottom = 6
	sb.set_corner_radius_all(16)
	settings_btn.add_theme_stylebox_override("normal", sb)
	settings_btn.pressed.connect(open_scene.bind("res://scenes/settings.tscn"))
	design.add_child(settings_btn)

	# Main Mode Play Buttons (Center Screen)
	var bugs_btn := _arcade_mode_button("BUGS MODE", "Catch Garden Prey", PLAY_ICON, Color("27ae60"), Vector2(380, 270))
	bugs_btn.name = "BugsModeButton"
	bugs_btn.pressed.connect(get_node("/root/GameManager").start_bugs_mode)
	design.add_child(bugs_btn)

	var rival_btn := _arcade_mode_button("RIVAL MODE", "Battle Enemy Spiders", RIVAL_ICON, Color("c0392b"), Vector2(1000, 270))
	rival_btn.name = "RivalLevelsButton"
	rival_btn.pressed.connect(get_node("/root/GameManager").start_rival_levels)
	design.add_child(rival_btn)

	# Power-ups Inventory Strip above Dock
	var power_tray := PanelContainer.new()
	power_tray.position = Vector2(380, 600)
	power_tray.size = Vector2(1160, 100)
	var pts := StyleBoxFlat.new()
	pts.bg_color = Color(0.06, 0.14, 0.10, 0.95)
	pts.border_color = Color(0.18, 0.34, 0.24)
	pts.set_border_width_all(2)
	pts.border_width_bottom = 5
	pts.set_corner_radius_all(18)
	power_tray.add_theme_stylebox_override("panel", pts)
	design.add_child(power_tray)

	var pt_hbox := HBoxContainer.new()
	pt_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	pt_hbox.add_theme_constant_override("separation", 36)
	power_tray.add_child(pt_hbox)

	var gm := get_node_or_null("/root/GameManager")
	var power_keys := ["cut", "weave", "boost", "stun", "timer", "cloak"]
	for key in power_keys:
		var slot := HBoxContainer.new()
		slot.alignment = BoxContainer.ALIGNMENT_CENTER
		slot.add_theme_constant_override("separation", 8)
		var ic := TextureRect.new()
		ic.texture = POWER_ICONS.get(key, COIN)
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ic.custom_minimum_size = Vector2(42, 42)
		slot.add_child(ic)
		var stock: int = gm.power_stock.get(key, 0) if gm else 0
		var lbl := Label.new()
		lbl.text = "%d" % stock
		lbl.add_theme_font_override("font", GameFont.title_font())
		lbl.add_theme_font_size_override("font_size", 24)
		lbl.add_theme_color_override("font_color", Color("ffd166"))
		slot.add_child(lbl)
		pt_hbox.add_child(slot)

	# 4-Card Dock (Ant Colony Wars Style)
	var dock_container := HBoxContainer.new()
	dock_container.position = Vector2(210, 750)
	dock_container.size = Vector2(1500, 220)
	dock_container.alignment = BoxContainer.ALIGNMENT_CENTER
	dock_container.add_theme_constant_override("separation", 36)
	design.add_child(dock_container)

	# Dock Card 1: Daily Reward
	var card_reward := _dock_card("DAILY REWARD", COIN, Color("2e6b4e"), func():
		var pm := get_node_or_null("/root/PopupManager")
		if pm:
			pm.show_daily_reward_popup(self)
	, true)
	dock_container.add_child(card_reward)

	# Dock Card 2: Upgrades / Toys
	var card_upgrades := _dock_card("UPGRADES", POWER_ICONS["weave"], Color("5c3b7a"), func():
		var pm := get_node_or_null("/root/PopupManager")
		if pm:
			pm.show_upgrades_popup(self)
	, false)
	dock_container.add_child(card_upgrades)

	# Dock Card 3: Daily Challenge
	var card_daily := _dock_card("DAILY JAM", CLOCK_ICON, Color("7a3322"), func():
		open_scene("res://scenes/daily_challenge.tscn")
	, false)
	dock_container.add_child(card_daily)

	# Dock Card 4: Shop
	var card_shop := _dock_card("SHOP", STORE_ICON, Color("6e4f16"), func():
		open_scene("res://scenes/shop.tscn")
	, false)
	dock_container.add_child(card_shop)

func _dock_card(title_txt: String, icon_tex: Texture2D, bg_col: Color, on_press: Callable, show_badge: bool = false) -> Control:
	var root_card := Control.new()
	root_card.custom_minimum_size = Vector2(330, 200)
	root_card.size = root_card.custom_minimum_size

	var btn := Button.new()
	btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var st := StyleBoxFlat.new()
	st.bg_color = bg_col
	st.border_color = Color("12202b")
	st.set_border_width_all(3)
	st.border_width_bottom = 8
	st.set_corner_radius_all(20)
	var hv := st.duplicate()
	hv.bg_color = bg_col.lightened(0.12)
	btn.add_theme_stylebox_override("normal", st)
	btn.add_theme_stylebox_override("hover", hv)
	btn.add_theme_stylebox_override("pressed", hv)
	btn.pressed.connect(on_press)
	root_card.add_child(btn)

	# Dedicated glass backdrop container for crisp visibility of both PNG and SVG icons
	var icon_box := PanelContainer.new()
	icon_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_box.position = Vector2(115, 16)
	icon_box.size = Vector2(100, 94)
	var ibs := StyleBoxFlat.new()
	ibs.bg_color = Color(1.0, 1.0, 1.0, 0.16)
	ibs.border_color = Color(1.0, 1.0, 1.0, 0.35)
	ibs.set_border_width_all(2)
	ibs.set_corner_radius_all(16)
	icon_box.add_theme_stylebox_override("panel", ibs)
	root_card.add_child(icon_box)

	var ic := TextureRect.new()
	ic.texture = icon_tex
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.custom_minimum_size = Vector2(68, 68)
	ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_box.add_child(ic)

	var footer := PanelContainer.new()
	footer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	footer.position = Vector2(8, 130)
	footer.size = Vector2(314, 58)
	var fs := StyleBoxFlat.new()
	fs.bg_color = Color("f2f6fa")
	fs.corner_radius_bottom_left = 16
	fs.corner_radius_bottom_right = 16
	footer.add_theme_stylebox_override("panel", fs)
	root_card.add_child(footer)

	var lbl := Label.new()
	lbl.text = title_txt
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_font_override("font", GameFont.title_font())
	lbl.add_theme_font_size_override("font_size", 24)
	lbl.add_theme_color_override("font_color", Color("142430"))
	footer.add_child(lbl)

	if show_badge:
		var badge := PanelContainer.new()
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.position = Vector2(285, -8)
		badge.size = Vector2(36, 36)
		var bs := StyleBoxFlat.new()
		bs.bg_color = Color("e83b3b")
		bs.border_color = Color.WHITE
		bs.set_border_width_all(2)
		bs.set_corner_radius_all(10)
		badge.add_theme_stylebox_override("panel", bs)
		var bl := Label.new()
		bl.text = "!"
		bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		bl.add_theme_font_override("font", GameFont.title_font())
		bl.add_theme_font_size_override("font_size", 22)
		bl.add_theme_color_override("font_color", Color.WHITE)
		badge.add_child(bl)
		root_card.add_child(badge)
		_pulsing_badges.append(badge)

	return root_card

func _arcade_mode_button(title: String, subtitle: String, icon: Texture2D, color: Color, at: Vector2) -> Button:
	var btn := Button.new()
	btn.position = at
	btn.size = Vector2(540, 260)
	var st := StyleBoxFlat.new()
	st.bg_color = color
	st.border_color = color.darkened(0.25)
	st.set_border_width_all(4)
	st.border_width_bottom = 10
	st.set_corner_radius_all(24)
	st.content_margin_left = 28
	st.content_margin_right = 28
	var hv := st.duplicate()
	hv.bg_color = color.lightened(0.12)
	btn.add_theme_stylebox_override("normal", st)
	btn.add_theme_stylebox_override("hover", hv)
	btn.add_theme_stylebox_override("pressed", hv)

	var vbox := VBoxContainer.new()
	vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_theme_constant_override("separation", 10)
	btn.add_child(vbox)

	var ic := TextureRect.new()
	ic.texture = icon
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.custom_minimum_size = Vector2(90, 80)
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vbox.add_child(ic)

	var t := Label.new()
	t.text = title
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.add_theme_font_override("font", GameFont.title_font())
	t.add_theme_font_size_override("font_size", 38)
	t.add_theme_color_override("font_color", Color.WHITE)
	t.add_theme_color_override("font_outline_color", Color("091a11"))
	t.add_theme_constant_override("outline_size", 6)
	vbox.add_child(t)

	var sub := Label.new()
	sub.text = subtitle
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_font_size_override("font_size", 22)
	sub.add_theme_color_override("font_color", Color("e0f2e9"))
	vbox.add_child(sub)

	return btn

func _refresh_coins() -> void:
	var gm := get_node_or_null("/root/GameManager")
	if gm and coin_label:
		coin_label.text = "%d" % gm.coins

func _check_support_popup() -> void:
	var gm := get_node_or_null("/root/GameManager")
	if gm and not gm.returning_from_gameplay:
		return
	if gm:
		gm.returning_from_gameplay = false
	var pm := get_node_or_null("/root/PopupManager")
	if pm:
		pm.show_home_support_popup(self)

func _on_in_app_update_available(available: bool) -> void:
	if available:
		var pm := get_node_or_null("/root/PopupManager")
		if pm:
			pm.show_in_app_update_popup(self, false)

func _on_in_app_update_downloaded() -> void:
	var pm := get_node_or_null("/root/PopupManager")
	if pm:
		pm.show_in_app_update_popup(self, true)
