extends Node

signal purchase_changed(owned: bool)
signal price_changed(sku: String, price: String)
signal billing_failed(message: String)
signal coin_purchase_changed(sku: String, amount: int)

const PRODUCT_ID := "remove_ads"
const COFFEE_PRODUCT_ID := "cofee"
const COIN_PACKS := {
	"coins_1000": {"coins": 1000, "price": "$0.99"},
	"coins_2000": {"coins": 2000, "price": "$1.29"},
	"coins_3000": {"coins": 3000, "price": "$1.99"}
}
const SAVE_PATH := "user://spider_wars_billing.cfg"

var plugin: Object
var remove_ads_owned := false
var displayed_prices := {
	"remove_ads": "$4.99",
	"cofee": "$1.99",
	"coins_1000": "$0.99",
	"coins_2000": "$1.29",
	"coins_3000": "$1.99"
}

func _ready() -> void:
	var save := ConfigFile.new()
	if save.load(SAVE_PATH) == OK:
		remove_ads_owned = bool(save.get_value("purchases", PRODUCT_ID, false))
	if OS.has_feature("android") and Engine.has_singleton("SpiderBilling"):
		plugin = Engine.get_singleton("SpiderBilling")
		if plugin.has_signal("billing_ready"):
			plugin.billing_ready.connect(_on_billing_ready)
		if plugin.has_signal("remove_ads_owned"):
			plugin.remove_ads_owned.connect(_on_remove_ads_owned)
		if plugin.has_signal("item_purchased"):
			plugin.item_purchased.connect(_on_item_purchased)
		if plugin.has_signal("billing_error"):
			plugin.billing_error.connect(_on_billing_error)
		if plugin.has_method("initializeBilling"):
			plugin.initializeBilling()

func purchase_remove_ads() -> bool:
	if remove_ads_owned:
		return false
	if plugin != null and plugin.has_method("purchaseRemoveAds"):
		plugin.purchaseRemoveAds()
		return true
	elif plugin != null and plugin.has_method("purchase"):
		plugin.purchase(PRODUCT_ID)
		return true
	return false

func purchase_coffee() -> bool:
	if plugin != null and plugin.has_method("purchaseCoffee"):
		plugin.purchaseCoffee()
		return true
	elif plugin != null and plugin.has_method("purchase"):
		plugin.purchase(COFFEE_PRODUCT_ID)
		return true
	return false

func purchase_coin_pack(sku: String) -> bool:
	if not COIN_PACKS.has(sku):
		return false
	if plugin != null and plugin.has_method("purchaseCoins"):
		plugin.purchaseCoins(sku)
		return true
	elif plugin != null and plugin.has_method("purchase"):
		plugin.purchase(sku)
		return true
	return false

func restore_purchases() -> void:
	if plugin != null and plugin.has_method("restorePurchases"):
		plugin.restorePurchases()

func get_displayed_price(sku: String) -> String:
	return displayed_prices.get(sku, "$0.99")

func _on_billing_ready(price: String) -> void:
	displayed_prices[PRODUCT_ID] = price
	price_changed.emit(PRODUCT_ID, price)

func _on_remove_ads_owned() -> void:
	if remove_ads_owned:
		return
	remove_ads_owned = true
	var ads := get_node_or_null("/root/AdsManager")
	if ads and ads.has_method("hide_banner"):
		ads.hide_banner()
	var save := ConfigFile.new()
	save.load(SAVE_PATH)
	save.set_value("purchases", PRODUCT_ID, true)
	save.save(SAVE_PATH)
	purchase_changed.emit(true)

func _on_item_purchased(sku: String) -> void:
	if sku == PRODUCT_ID:
		_on_remove_ads_owned()
	elif sku == COFFEE_PRODUCT_ID:
		var settings := get_node_or_null("/root/AppSettings")
		if settings and settings.has_method("mark_coffee_purchased"):
			settings.mark_coffee_purchased()
		coin_purchase_changed.emit(COFFEE_PRODUCT_ID, 0)
	elif COIN_PACKS.has(sku):
		var amount: int = COIN_PACKS[sku]["coins"]
		var gm := get_node_or_null("/root/GameManager")
		if gm and gm.has_method("add_coins"):
			gm.add_coins(amount)
		coin_purchase_changed.emit(sku, amount)

func _on_billing_error(message: String) -> void:
	billing_failed.emit(message)
