extends "res://scripts/ui/MenuScreenBase.gd"

const MUSIC_ICON = preload("res://assets/ui/menu_music.svg")
const SFX_ICON = preload("res://assets/ui/menu_sfx.svg")
const ADS_ICON = preload("res://assets/ui/menu_ads.svg")
const BACK_ICON = preload("res://assets/ui/menu_back.svg")

var music_button: Button
var sfx_button: Button
var remove_ads_button: Button
var restore_button: Button

func screen_title() -> String:
	return ""

func build_content() -> void:
	# Centered Framed Card Container
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(860, 680)
	card.position = Vector2(530, 240)
	var cs := StyleBoxFlat.new()
	cs.bg_color = Color(0.08, 0.16, 0.12, 0.96)
	cs.border_color = Color(0.24, 0.44, 0.32)
	cs.set_border_width_all(4)
	cs.border_width_bottom = 8
	cs.set_corner_radius_all(24)
	cs.content_margin_left = 40
	cs.content_margin_right = 40
	cs.content_margin_top = 40
	cs.content_margin_bottom = 40
	card.add_theme_stylebox_override("panel", cs)
	design.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 24)
	card.add_child(vbox)

	var title_lbl := make_label("SETTINGS", 42, Color("ffd166"))
	title_lbl.add_theme_font_override("font", GameFont.title_font())
	vbox.add_child(title_lbl)

	# 1. Music Toggle
	music_button = _create_setting_button("MUSIC: ON", MUSIC_ICON)
	music_button.pressed.connect(toggle_music)
	vbox.add_child(music_button)

	# 2. SFX Toggle
	sfx_button = _create_setting_button("SFX: ON", SFX_ICON)
	sfx_button.pressed.connect(toggle_sfx)
	vbox.add_child(sfx_button)

	# 3. Remove Ads
	remove_ads_button = _create_setting_button("REMOVE ADS · $4.99", ADS_ICON, Color("27ae60"))
	remove_ads_button.pressed.connect(buy_remove_ads)
	vbox.add_child(remove_ads_button)

	# 4. Restore Purchases
	restore_button = _create_setting_button("RESTORE PURCHASES", null, Color("2980b9"))
	restore_button.pressed.connect(restore_purchases)
	vbox.add_child(restore_button)

	# 5. Privacy Policy
	var privacy_btn := _create_setting_button("PRIVACY POLICY", null, Color(0.22, 0.34, 0.28))
	privacy_btn.pressed.connect(func():
		OS.shell_open("https://github.com/tafaisalkhan/spidergame/blob/main/PRIVACY_POLICY.md")
	)
	vbox.add_child(privacy_btn)

	var hub := get_node_or_null("/root/SignalHub")
	if hub:
		hub.music_changed.connect(update_settings.unbind(1))
		hub.sfx_changed.connect(update_settings.unbind(1))
	update_settings()

	var billing := get_node_or_null("/root/BillingManager")
	if billing:
		billing.price_changed.connect(update_remove_ads_button.unbind(2))
		billing.purchase_changed.connect(update_remove_ads_button.unbind(1))
		billing.billing_failed.connect(show_billing_error)
	update_remove_ads_button()

	# Back Button
	var back_btn := Button.new()
	back_btn.text = "BACK"
	back_btn.position = Vector2(810, 940)
	back_btn.size = Vector2(300, 75)
	back_btn.add_theme_font_override("font", GameFont.title_font())
	back_btn.add_theme_font_size_override("font_size", 32)
	back_btn.add_theme_color_override("font_color", Color.WHITE)
	var bs := StyleBoxFlat.new()
	bs.bg_color = Color(0.18, 0.28, 0.22)
	bs.border_color = Color(0.28, 0.42, 0.32)
	bs.set_border_width_all(3)
	bs.border_width_bottom = 6
	bs.set_corner_radius_all(16)
	var bh := bs.duplicate()
	bh.bg_color = Color(0.24, 0.38, 0.28)
	back_btn.add_theme_stylebox_override("normal", bs)
	back_btn.add_theme_stylebox_override("hover", bh)
	back_btn.add_theme_stylebox_override("pressed", bh)
	back_btn.pressed.connect(open_scene.bind("res://scenes/main_menu.tscn"))
	design.add_child(back_btn)

func _create_setting_button(text: String, icon: Texture2D, color: Color = Color(0.14, 0.26, 0.20)) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.custom_minimum_size = Vector2(760, 80)
	btn.add_theme_font_override("font", GameFont.title_font())
	btn.add_theme_font_size_override("font_size", 28)
	btn.add_theme_color_override("font_color", Color.WHITE)
	if icon:
		btn.icon = icon
		btn.expand_icon = true
		btn.add_theme_constant_override("icon_max_width", 42)

	var st := StyleBoxFlat.new()
	st.bg_color = color
	st.border_color = color.lightened(0.2)
	st.set_border_width_all(3)
	st.border_width_bottom = 6
	st.set_corner_radius_all(16)
	var hv := st.duplicate()
	hv.bg_color = color.lightened(0.12)
	btn.add_theme_stylebox_override("normal", st)
	btn.add_theme_stylebox_override("hover", hv)
	btn.add_theme_stylebox_override("pressed", hv)
	return btn

func toggle_music() -> void:
	var settings := get_node_or_null("/root/AppSettings")
	if settings:
		settings.set_music_enabled(not settings.music_enabled)

func toggle_sfx() -> void:
	var settings := get_node_or_null("/root/AppSettings")
	if settings:
		settings.set_sfx_enabled(not settings.sfx_enabled)

func update_settings() -> void:
	var settings := get_node_or_null("/root/AppSettings")
	if settings:
		music_button.text = "MUSIC: ON" if settings.music_enabled else "MUSIC: OFF"
		sfx_button.text = "SFX: ON" if settings.sfx_enabled else "SFX: OFF"

func update_remove_ads_button() -> void:
	var billing := get_node_or_null("/root/BillingManager")
	if billing:
		remove_ads_button.text = "ADS REMOVED ✓" if billing.remove_ads_owned else "REMOVE ADS · %s" % billing.get_displayed_price("remove_ads")
		remove_ads_button.disabled = billing.remove_ads_owned

func buy_remove_ads() -> void:
	var billing := get_node_or_null("/root/BillingManager")
	if billing and billing.purchase_remove_ads():
		status_label.text = "Opening Google Play purchase..."

func restore_purchases() -> void:
	var billing := get_node_or_null("/root/BillingManager")
	if billing:
		billing.restore_purchases()
		status_label.text = "Restoring purchases from Google Play..."

func show_billing_error(message: String) -> void:
	status_label.text = message
