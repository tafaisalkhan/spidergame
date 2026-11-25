extends "res://scripts/ui/MenuScreenBase.gd"

const BACK_ICON = preload("res://assets/ui/menu_back.svg")
const COIN_SOUND = preload("res://assets/sound/coin_sound.wav")

var coin_label: Label
var pack_cards: Array[PanelContainer] = []

func screen_title() -> String:
	return ""

func build_content() -> void:
	var hub := get_node_or_null("/root/SignalHub")
	if hub and hub.has_signal("coins_changed"):
		hub.coins_changed.connect(refresh_wallet.unbind(1))

	# Wallet display
	var wallet_panel := PanelContainer.new()
	wallet_panel.position = Vector2(1440, 230)
	wallet_panel.size = Vector2(320, 70)
	var ws := StyleBoxFlat.new()
	ws.bg_color = Color(0.08, 0.18, 0.12, 0.95)
	ws.border_color = Color("ffd166")
	ws.set_border_width_all(2)
	ws.border_width_bottom = 4
	ws.set_corner_radius_all(14)
	wallet_panel.add_theme_stylebox_override("panel", ws)
	design.add_child(wallet_panel)

	var w_hbox := HBoxContainer.new()
	w_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	w_hbox.add_theme_constant_override("separation", 12)
	wallet_panel.add_child(w_hbox)

	var coin_icon := TextureRect.new()
	coin_icon.texture = COIN
	coin_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	coin_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	coin_icon.custom_minimum_size = Vector2(46, 46)
	w_hbox.add_child(coin_icon)

	coin_label = make_label("0", 32, Color(1.0, 0.92, 0.40))
	w_hbox.add_child(coin_label)

	var sub_title := make_label("PURCHASE COIN PACKS TO REFILL POWERUPS & RETRIES", 30, Color(0.86, 1.0, 0.78))
	sub_title.position = Vector2(100, 240)
	sub_title.size = Vector2(1200, 50)
	design.add_child(sub_title)

	# 3 Coin Packs Container
	var packs_container := HBoxContainer.new()
	packs_container.position = Vector2(100, 360)
	packs_container.size = Vector2(1720, 480)
	packs_container.alignment = BoxContainer.ALIGNMENT_CENTER
	packs_container.add_theme_constant_override("separation", 50)
	design.add_child(packs_container)

	var packs := [
		{"sku": "coins_1000", "title": "BAG OF COINS", "coins": "1,000", "price": "$0.99", "color": Color("27ae60")},
		{"sku": "coins_2000", "title": "CHEST OF COINS", "coins": "2,000", "price": "$1.29", "color": Color("2980b9")},
		{"sku": "coins_3000", "title": "VAULT OF COINS", "coins": "3,000", "price": "$1.99", "color": Color("8e44ad")}
	]

	for p in packs:
		var card := _create_pack_card(p)
		packs_container.add_child(card)

	var billing := get_node_or_null("/root/BillingManager")
	if billing:
		billing.coin_purchase_changed.connect(_on_coin_pack_purchased)
		billing.billing_failed.connect(_on_billing_failed)

	refresh_wallet()

	# Bottom Back button
	var back_btn := Button.new()
	back_btn.text = "BACK"
	back_btn.position = Vector2(810, 910)
	back_btn.size = Vector2(300, 80)
	back_btn.add_theme_font_override("font", GameFont.title_font())
	back_btn.add_theme_font_size_override("font_size", 34)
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

func _create_pack_card(pack: Dictionary) -> PanelContainer:
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(480, 480)
	var cs := StyleBoxFlat.new()
	cs.bg_color = Color(0.08, 0.16, 0.12, 0.96)
	cs.border_color = pack["color"]
	cs.set_border_width_all(4)
	cs.border_width_bottom = 8
	cs.set_corner_radius_all(24)
	cs.content_margin_left = 32
	cs.content_margin_right = 32
	cs.content_margin_top = 36
	cs.content_margin_bottom = 36
	card.add_theme_stylebox_override("panel", cs)

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 24)
	card.add_child(vbox)

	var title := Label.new()
	title.text = pack["title"]
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_override("font", GameFont.title_font())
	title.add_theme_font_size_override("font_size", 30)
	title.add_theme_color_override("font_color", Color("ffd166"))
	vbox.add_child(title)

	var icon := TextureRect.new()
	icon.texture = COIN
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(130, 130)
	vbox.add_child(icon)

	var amount := Label.new()
	amount.text = "%s COINS" % pack["coins"]
	amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	amount.add_theme_font_override("font", GameFont.title_font())
	amount.add_theme_font_size_override("font_size", 38)
	amount.add_theme_color_override("font_color", Color.WHITE)
	vbox.add_child(amount)

	var buy_btn := Button.new()
	buy_btn.text = pack["price"]
	buy_btn.custom_minimum_size = Vector2(360, 76)
	buy_btn.add_theme_font_override("font", GameFont.title_font())
	buy_btn.add_theme_font_size_override("font_size", 30)
	buy_btn.add_theme_color_override("font_color", Color.WHITE)
	var bs := StyleBoxFlat.new()
	bs.bg_color = pack["color"]
	bs.border_color = pack["color"].darkened(0.2)
	bs.set_border_width_all(3)
	bs.border_width_bottom = 6
	bs.set_corner_radius_all(18)
	var bh := bs.duplicate()
	bh.bg_color = pack["color"].lightened(0.12)
	buy_btn.add_theme_stylebox_override("normal", bs)
	buy_btn.add_theme_stylebox_override("hover", bh)
	buy_btn.add_theme_stylebox_override("pressed", bh)

	var sku: String = pack["sku"]
	buy_btn.pressed.connect(func():
		var b := get_node_or_null("/root/BillingManager")
		if b and b.has_method("purchase_coin_pack"):
			b.purchase_coin_pack(sku)
	)
	vbox.add_child(buy_btn)

	return card

func refresh_wallet() -> void:
	var gm := get_node_or_null("/root/GameManager")
	if gm and coin_label:
		coin_label.text = "%d" % gm.coins

func _on_coin_pack_purchased(sku: String, amount: int) -> void:
	refresh_wallet()
	status_label.text = "+%d COINS PURCHASED SUCCESSFULLY! ✓" % amount
	var sound := AudioStreamPlayer.new()
	sound.stream = COIN_SOUND
	sound.finished.connect(sound.queue_free)
	add_child(sound)
	sound.play()

func _on_billing_failed(message: String) -> void:
	status_label.text = message
