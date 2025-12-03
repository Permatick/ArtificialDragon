extends Node

signal item_added(item_id: String, item_data: Dictionary)
signal item_removed(item_id: String)
signal item_used(item_id: String, item_data: Dictionary)
signal inventory_updated(inventory: Dictionary)
signal weight_changed(current_weight: float, max_weight: float)

var inventory: Dictionary = {}
var max_weight: float = 100.0
var current_weight: float = 0.0
var max_slots: int = 50
var used_slots: int = 0

var item_categories: Dictionary = {
	"weapon": {"weight_multiplier": 1.5, "stackable": false},
	"armor": {"weight_multiplier": 2.0, "stackable": false},
	"consumable": {"weight_multiplier": 0.5, "stackable": true},
	"material": {"weight_multiplier": 0.3, "stackable": true},
	"tool": {"weight_multiplier": 1.0, "stackable": false},
	"misc": {"weight_multiplier": 0.2, "stackable": true}
}

var item_templates: Dictionary = {}

var multiplayer_manager: MultiplayerManager = null
var backend: Node = null
var image_manager: Node = null
var player_system: Node = null

func _ready() -> void:
	multiplayer_manager = get_node_or_null("/root/MultiplayerManager")
	backend = get_node_or_null("/root/Backend")
	image_manager = get_node_or_null("/root/ImageManager")
	
	_load_item_templates()

func _load_item_templates() -> void:
	item_templates = {
		"health_potion": {
			"name": "Health Potion",
			"description": "Restores 50 HP when consumed",
			"category": "consumable",
			"weight": 0.5,
			"value": 25,
			"stackable": true,
			"max_stack": 99,
			"effects": [{"type": "heal", "amount": 50}]
		},
		"iron_sword": {
			"name": "Iron Sword",
			"description": "A sturdy iron blade",
			"category": "weapon",
			"weight": 3.0,
			"value": 100,
			"stackable": false,
			"damage": 15,
			"weapon_type": "sword"
		},
		"leather_armor": {
			"name": "Leather Armor",
			"description": "Basic protection",
			"category": "armor",
			"weight": 5.0,
			"value": 75,
			"stackable": false,
			"defense": 5,
			"armor_type": "chest"
		},
		"herbs": {
			"name": "Medicinal Herbs",
			"description": "Used in alchemy",
			"category": "material",
			"weight": 0.1,
			"value": 5,
			"stackable": true,
			"max_stack": 50
		},
		"rope": {
			"name": "Rope",
			"description": "Useful for climbing and binding",
			"category": "tool",
			"weight": 2.0,
			"value": 15,
			"stackable": false
		}
	}

func add_item(item_id: String, count: int = 1, custom_data: Dictionary = {}) -> bool:
	if item_id not in item_templates:
		return false
	
	var template = item_templates[item_id]
	var item_weight = template.get("weight", 1.0) * count
	
	if not _can_carry_weight(item_weight):
		pass
		return false
	
	if template.get("stackable", false) and item_id in inventory:
		var current_count = inventory[item_id]["count"]
		var max_stack = template.get("max_stack", 99)
		
		if current_count + count <= max_stack:
			inventory[item_id]["count"] += count
			current_weight += item_weight
			emit_signal("item_added", item_id, inventory[item_id])
			emit_signal("inventory_updated", inventory)
			emit_signal("weight_changed", current_weight, max_weight)
			return true
		else:
			pass
			return false
	
	if not template.get("stackable", false) and used_slots >= max_slots:
		pass
		return false
	
	var item_data = template.duplicate(true)
	item_data["count"] = count
	item_data["added_at"] = Time.get_unix_time_from_system()
	
	for key in custom_data:
		item_data[key] = custom_data[key]
	
	inventory[item_id] = item_data
	current_weight += item_weight
	used_slots += 1
	
	pass
	emit_signal("item_added", item_id, item_data)
	emit_signal("inventory_updated", inventory)
	emit_signal("weight_changed", current_weight, max_weight)
	
	_generate_item_image(item_id, item_data)
	
	if multiplayer_manager and not multiplayer_manager.game_session_id.is_empty():
		_sync_inventory_to_backend("add", item_id, item_data)
	
	return true

func remove_item(item_id: String, count: int = 1) -> bool:
	if item_id not in inventory:
		pass
		return false
	
	var item_data = inventory[item_id]
	var current_count = item_data.get("count", 1)
	
	if count >= current_count:
		var item_weight = item_data.get("weight", 1.0) * current_count
		current_weight -= item_weight
		used_slots -= 1
		inventory.erase(item_id)
		
		pass
		emit_signal("item_removed", item_id)
	else:
		var item_weight = item_data.get("weight", 1.0) * count
		item_data["count"] -= count
		current_weight -= item_weight
		
		pass
		emit_signal("item_removed", item_id)
	
	emit_signal("inventory_updated", inventory)
	emit_signal("weight_changed", current_weight, max_weight)
	
	if multiplayer_manager and not multiplayer_manager.game_session_id.is_empty():
		_sync_inventory_to_backend("remove", item_id, item_data)
	
	return true

func use_item(item_id: String, count: int = 1) -> bool:
	if item_id not in inventory:
		pass
		return false
	
	var item_data = inventory[item_id]
	var current_count = item_data.get("count", 1)
	
	if current_count < count:
		pass
		return false
	
	var effects = item_data.get("effects", [])
	for effect in effects:
		_apply_item_effect(effect)
	
	remove_item(item_id, count)
	
	emit_signal("item_used", item_id, item_data)
	
	return true

func _apply_item_effect(effect: Dictionary) -> void:
	var effect_type = effect.get("type", "")
	match effect_type:
		"heal":
			var amount = effect.get("amount", 0)
			_heal_player(amount)
		
		"damage":
			var amount = effect.get("amount", 0)
			_damage_player(amount)
		
		"buff":
			var stat = effect.get("stat", "")
			var amount = effect.get("amount", 0)
			_buff_player_stat(stat, amount)
		
		"teleport":
			var location = effect.get("location", "")
			_teleport_player(location)

func _heal_player(amount: int) -> void:

func _damage_player(amount: int) -> void:

func _buff_player_stat(stat: String, amount: int) -> void:

func _teleport_player(location: String) -> void:

func _can_carry_weight(additional_weight: float) -> bool:
	return current_weight + additional_weight <= max_weight

func get_item_count(item_id: String) -> int:
	if item_id in inventory:
		return inventory[item_id].get("count", 0)
	return 0

func has_item(item_id: String, count: int = 1) -> bool:
	return get_item_count(item_id) >= count

func get_inventory_weight() -> float:
	return current_weight

func get_inventory_capacity() -> float:
	return max_weight

func get_used_slots() -> int:
	return used_slots

func get_max_slots() -> int:
	return max_slots

func get_inventory_data() -> Dictionary:
	return inventory.duplicate()

func get_items_by_category(category: String) -> Dictionary:
	var category_items = {}
	for item_id in inventory:
		var item_data = inventory[item_id]
		if item_data.get("category", "") == category:
			category_items[item_id] = item_data
	return category_items

func get_weapons() -> Dictionary:
	return get_items_by_category("weapon")

func get_armor() -> Dictionary:
	return get_items_by_category("armor")

func get_consumables() -> Dictionary:
	return get_items_by_category("consumable")

func get_materials() -> Dictionary:
	return get_items_by_category("material")

func get_tools() -> Dictionary:
	return get_items_by_category("tool")

func get_misc_items() -> Dictionary:
	return get_items_by_category("misc")

func set_max_weight(new_max_weight: float) -> void:
	max_weight = new_max_weight
	emit_signal("weight_changed", current_weight, max_weight)

func set_max_slots(new_max_slots: int) -> void:
	max_slots = new_max_slots

func clear_inventory() -> void:
	inventory.clear()
	current_weight = 0.0
	used_slots = 0
	emit_signal("inventory_updated", inventory)
	emit_signal("weight_changed", current_weight, max_weight)

func _sync_inventory_to_backend(action: String, item_id: String, item_data: Dictionary) -> void:
	if not multiplayer_manager or not multiplayer_manager.backend:
		return
	
	var sync_data = {
		"action": action,
		"item_id": item_id,
		"item_data": item_data,
		"inventory": inventory,
		"timestamp": Time.get_unix_time_from_system()
	}
	
	multiplayer_manager.backend.send_turn_action(
		multiplayer_manager.game_session_id,
		multiplayer_manager.my_player_id,
		"inventory_update",
		sync_data,
		Callable(self, "_on_inventory_sync_response")
	)

func _on_inventory_sync_response(result: int, response_code: int, headers: PackedStringArray, body: PackedByteArray) -> void:
	if response_code != 200:

func _generate_item_image(item_id: String, item_data: Dictionary) -> void:
	if not image_manager:
		return
	
	var item_tag = "item_" + item_id
	var cached_texture = image_manager.get_cached_texture(item_tag)
	if is_instance_valid(cached_texture):
		return
	
	var item_name = item_data.get("name", item_id)
	var item_category = item_data.get("category", "misc")
	
	var prompt = _create_item_prompt(item_name, item_category, item_data)
	
	var metadata = {
		"type": "inventory_item",
		"item_id": item_id,
		"item_name": item_name,
		"item_category": item_category,
		"style_type": "object"
	}
	
	image_manager.request_image(item_tag, prompt, metadata)

func _create_item_prompt(item_name: String, category: String, item_data: Dictionary) -> String:
	var base_prompt = "A single " + item_name + ", fantasy "
	
	match category:
		"weapon":
			var weapon_type = item_data.get("weapon_type", "sword")
			return base_prompt + weapon_type + ", 2D top-down sprite, game weapon, sharp blade"
		
		"armor":
			var armor_type = item_data.get("armor_type", "armor")
			return base_prompt + armor_type + ", 2D top-down sprite, game armor, protective gear"
		
		"consumable":
			return base_prompt + "potion, 2D top-down sprite, game consumable, magical bottle"
		
		"material":
			return base_prompt + "material, 2D top-down sprite, game crafting material, resource"
		
		"tool":
			return base_prompt + "tool, 2D top-down sprite, game utility item, practical equipment"
		
		"misc":
			return base_prompt + "item, 2D top-down sprite, game miscellaneous object"
		
		_:
			return base_prompt + "item, 2D top-down sprite, game object"