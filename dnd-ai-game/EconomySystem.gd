extends Node

signal item_purchased(buyer_id: String, seller_id: String, item_id: String, price: int)
signal item_sold(seller_id: String, buyer_id: String, item_id: String, price: int)
signal shop_updated(shop_id: String, shop_data: Dictionary)
signal price_changed(item_id: String, old_price: int, new_price: int)
signal transaction_completed(transaction_id: String, transaction_data: Dictionary)

var shops: Dictionary = {}
var market_prices: Dictionary = {}
var transactions: Dictionary = {}
var player_gold: Dictionary = {}

var economy_settings: Dictionary = {
	"base_markup": 1.5,
	"player_sell_rate": 0.5,
	"price_volatility": 0.1,
	"demand_factor": 1.0,
	"supply_factor": 1.0
}

var inventory_system: Node = null
var character_system: Node = null
var event_system: Node = null
var system_coordinator: Node = null

func _ready() -> void:
	system_coordinator = get_node_or_null("/root/SystemCoordinator")
	
	if system_coordinator:
		inventory_system = system_coordinator.get_system("inventory")
		character_system = system_coordinator.get_system("character")
		event_system = system_coordinator.get_system("events")
	else:
		inventory_system = get_node_or_null("/root/InventorySystem")
		character_system = get_node_or_null("/root/CharacterSystem")
		event_system = get_node_or_null("/root/EventSystem")
	
	_load_economy_data()

func _load_economy_data() -> void:
	market_prices = {
		"health_potion": 50,
		"mana_potion": 50,
		"iron_sword": 100,
		"leather_armor": 75,
		"chain_mail": 200,
		"magic_scroll": 150,
		"food": 5,
		"water": 2,
		"torch": 1,
		"rope": 10
	}
	
	_create_default_shops()

func _create_default_shops() -> void:
	shops["general_store"] = {
		"name": "General Store",
		"description": "A shop selling basic supplies and equipment",
		"owner": "Merchant Bob",
		"location": "Town Square",
		"inventory": {
			"health_potion": {"stock": 10, "price": 50},
			"food": {"stock": 50, "price": 5},
			"water": {"stock": 100, "price": 2},
			"torch": {"stock": 20, "price": 1},
			"rope": {"stock": 5, "price": 10}
		},
		"gold": 1000,
		"reputation": 0
	}
	
	shops["weapon_shop"] = {
		"name": "Blacksmith's Forge",
		"description": "A forge selling weapons and armor",
		"owner": "Smithy McSmith",
		"location": "Blacksmith District",
		"inventory": {
			"iron_sword": {"stock": 3, "price": 100},
			"leather_armor": {"stock": 2, "price": 75},
			"chain_mail": {"stock": 1, "price": 200}
		},
		"gold": 500,
		"reputation": 0
	}
	
	shops["magic_shop"] = {
		"name": "Arcane Emporium",
		"description": "A shop selling magical items and scrolls",
		"owner": "Wizard Gandalf",
		"location": "Magic Quarter",
		"inventory": {
			"mana_potion": {"stock": 5, "price": 50},
			"magic_scroll": {"stock": 3, "price": 150}
		},
		"gold": 2000,
		"reputation": 0
	}

func buy_item(player_id: String, shop_id: String, item_id: String, quantity: int = 1) -> bool:
	if shop_id not in shops:
		return false
	
	var shop = shops[shop_id]
	
	if item_id not in shop.inventory:
		return false
	
	var item_data = shop.inventory[item_id]
	
	if item_data.stock < quantity:
		return false
	
	var total_price = item_data.price * quantity
	
	if not _check_player_gold(player_id, total_price):
		return false
	
	if _process_purchase(player_id, shop_id, item_id, quantity, total_price):
		item_data.stock -= quantity
		
		shop.gold += total_price
		
		if inventory_system:
			inventory_system.add_item(item_id, quantity)
		
		emit_signal("item_purchased", player_id, shop_id, item_id, total_price)
		
		if event_system:
			event_system.trigger_event("item_purchased", {
				"buyer_id": player_id,
				"seller_id": shop_id,
				"item_id": item_id,
				"quantity": quantity,
				"price": total_price
			})
		
		return true
	
	return false

func sell_item(player_id: String, shop_id: String, item_id: String, quantity: int = 1) -> bool:
	if shop_id not in shops:
		return false
	
	var shop = shops[shop_id]
	
	if inventory_system and not inventory_system.has_item(item_id, quantity):
		return false
	
	var base_price = market_prices.get(item_id, 10)
	var sell_price = int(base_price * economy_settings.player_sell_rate)
	var total_price = sell_price * quantity
	
	if shop.gold < total_price:
		return false
	
	if _process_sale(player_id, shop_id, item_id, quantity, total_price):
		if inventory_system:
			inventory_system.remove_item(item_id, quantity)
		
		if item_id not in shop.inventory:
			shop.inventory[item_id] = {"stock": 0, "price": base_price}
		shop.inventory[item_id].stock += quantity
		
		shop.gold -= total_price
		
		emit_signal("item_sold", player_id, shop_id, item_id, total_price)
		
		if event_system:
			event_system.trigger_event("item_sold", {
				"seller_id": player_id,
				"buyer_id": shop_id,
				"item_id": item_id,
				"quantity": quantity,
				"price": total_price
			})
		
		return true
	
	return false

func _check_player_gold(player_id: String, amount: int) -> bool:
	var player_gold_amount = player_gold.get(player_id, 0)
	return player_gold_amount >= amount

func _process_purchase(player_id: String, shop_id: String, item_id: String, quantity: int, price: int) -> bool:
	player_gold[player_id] = player_gold.get(player_id, 0) - price
	
	var transaction_id = "purchase_" + str(Time.get_unix_time_from_system())
	transactions[transaction_id] = {
		"type": "purchase",
		"buyer_id": player_id,
		"seller_id": shop_id,
		"item_id": item_id,
		"quantity": quantity,
		"price": price,
		"timestamp": Time.get_unix_time_from_system()
	}
	
	emit_signal("transaction_completed", transaction_id, transactions[transaction_id])
	return true

func _process_sale(player_id: String, shop_id: String, item_id: String, quantity: int, price: int) -> bool:
	player_gold[player_id] = player_gold.get(player_id, 0) + price
	
	var transaction_id = "sale_" + str(Time.get_unix_time_from_system())
	transactions[transaction_id] = {
		"type": "sale",
		"seller_id": player_id,
		"buyer_id": shop_id,
		"item_id": item_id,
		"quantity": quantity,
		"price": price,
		"timestamp": Time.get_unix_time_from_system()
	}
	
	emit_signal("transaction_completed", transaction_id, transactions[transaction_id])
	return true

func get_shop_inventory(shop_id: String) -> Dictionary:
	if shop_id not in shops:
		return {}
	
	return shops[shop_id].inventory

func get_player_gold(player_id: String) -> int:
	return player_gold.get(player_id, 0)

func add_player_gold(player_id: String, amount: int) -> void:
	player_gold[player_id] = player_gold.get(player_id, 0) + amount

func remove_player_gold(player_id: String, amount: int) -> bool:
	var current_gold = player_gold.get(player_id, 0)
	if current_gold < amount:
		return false
	
	player_gold[player_id] = current_gold - amount
	return true

func update_market_prices() -> void:
	for item_id in market_prices:
		var base_price = market_prices[item_id]
		var old_price = base_price
		
		var volatility = economy_settings.price_volatility
		var price_change = randf_range(-volatility, volatility)
		var new_price = int(base_price * (1 + price_change))
		
		new_price = int(new_price * economy_settings.demand_factor * economy_settings.supply_factor)
		
		market_prices[item_id] = new_price
		
		if new_price != old_price:
			emit_signal("price_changed", item_id, old_price, new_price)

func get_item_price(item_id: String, shop_id: String = "") -> int:
	if shop_id != "" and shop_id in shops:
		var shop = shops[shop_id]
		if item_id in shop.inventory:
			return shop.inventory[item_id].price
	
	return market_prices.get(item_id, 10)

func create_shop(shop_id: String, shop_data: Dictionary) -> bool:
	if shop_id in shops:
		return false
	
	shops[shop_id] = shop_data
	emit_signal("shop_updated", shop_id, shop_data)
	
	return true

func update_shop_inventory(shop_id: String, item_id: String, stock: int, price: int) -> bool:
	if shop_id not in shops:
		return false
	
	var shop = shops[shop_id]
	shop.inventory[item_id] = {"stock": stock, "price": price}
	
	emit_signal("shop_updated", shop_id, shop)
	return true

func get_shop_list() -> Array[String]:
	return shops.keys()

func get_shop_info(shop_id: String) -> Dictionary:
	return shops.get(shop_id, {})

func get_transaction_history(player_id: String) -> Array[Dictionary]:
	var player_transactions = []
	
	for transaction_id in transactions:
		var transaction = transactions[transaction_id]
		if transaction.buyer_id == player_id or transaction.seller_id == player_id:
			player_transactions.append(transaction)
	
	player_transactions.sort_custom(func(a, b): return a.timestamp > b.timestamp)
	
	return player_transactions

func get_economy_stats() -> Dictionary:
	var stats = {
		"total_shops": shops.size(),
		"total_transactions": transactions.size(),
		"total_players": player_gold.size(),
		"total_gold_in_circulation": 0
	}
	
	for player_id in player_gold:
		stats.total_gold_in_circulation += player_gold[player_id]
	
	for shop_id in shops:
		stats.total_gold_in_circulation += shops[shop_id].gold
	
	return stats