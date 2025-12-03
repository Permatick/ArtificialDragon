extends Node

signal quest_started(quest_id: String, quest_data: Dictionary)
signal quest_updated(quest_id: String, progress: Dictionary)
signal quest_completed(quest_id: String, rewards: Array)
signal quest_failed(quest_id: String, reason: String)

var active_quests: Dictionary = {}
var completed_quests: Array[String] = []
var failed_quests: Array[String] = []
var quest_templates: Dictionary = {}

var quest_progress: Dictionary = {}

var multiplayer_manager: MultiplayerManager = null
var backend: Node = null
var image_manager: Node = null
var shared_asset_manager: Node = null
var audio_manager: Node = null
var inventory_system: Node = null
var skill_system: Node = null
var player_system: Node = null

func _ready() -> void:
	multiplayer_manager = get_node_or_null("/root/MultiplayerManager")
	backend = get_node_or_null("/root/Backend")
	image_manager = get_node_or_null("/root/ImageManager")
	shared_asset_manager = get_node_or_null("/root/SharedAssetManager")
	audio_manager = get_node_or_null("/root/AudioManager")
	
	_load_quest_templates()

func _load_quest_templates() -> void:
	quest_templates = {
		"kill_enemies": {
			"name": "Defeat Monsters",
			"description": "Kill {target_count} {enemy_type}",
			"type": "kill",
			"target_count": 5,
			"enemy_type": "goblin",
			"rewards": [{"type": "xp", "amount": 100}, {"type": "item", "name": "Health Potion"}]
		},
		"collect_items": {
			"name": "Gather Resources",
			"description": "Collect {target_count} {item_name}",
			"type": "collect",
			"target_count": 3,
			"item_name": "Herbs",
			"rewards": [{"type": "xp", "amount": 50}, {"type": "gold", "amount": 25}]
		},
		"explore_area": {
			"name": "Explore the Unknown",
			"description": "Visit {target_location}",
			"type": "explore",
			"target_location": "Ancient Ruins",
			"rewards": [{"type": "xp", "amount": 75}, {"type": "ability", "name": "Map Reading"}]
		},
		"deliver_message": {
			"name": "Message Delivery",
			"description": "Deliver a message to {target_npc}",
			"type": "deliver",
			"target_npc": "Village Elder",
			"rewards": [{"type": "xp", "amount": 30}, {"type": "gold", "amount": 15}]
		}
	}

func create_quest(quest_template_id: String, custom_data: Dictionary = {}) -> String:
	if quest_template_id not in quest_templates:
		return ""
	
	var quest_id = _generate_quest_id()
	var template = quest_templates[quest_template_id]
	
	var quest_data = template.duplicate(true)
	quest_data["id"] = quest_id
	quest_data["status"] = "active"
	quest_data["created_at"] = Time.get_unix_time_from_system()
	quest_data["progress"] = {}
	
	for key in custom_data:
		quest_data[key] = custom_data[key]
	
	_initialize_quest_progress(quest_id, quest_data)
	
	active_quests[quest_id] = quest_data
	
	emit_signal("quest_started", quest_id, quest_data)
	
	_generate_quest_images(quest_id, quest_data)
	
	if multiplayer_manager and not multiplayer_manager.game_session_id.is_empty():
		_sync_quest_to_backend(quest_id, "create", quest_data)
	
	return quest_id

func _initialize_quest_progress(quest_id: String, quest_data: Dictionary) -> void:
	var progress = {}
	
	match quest_data.get("type", ""):
		"kill":
			progress["current_count"] = 0
			progress["target_count"] = quest_data.get("target_count", 1)
			progress["enemy_type"] = quest_data.get("enemy_type", "")
		
		"collect":
			progress["current_count"] = 0
			progress["target_count"] = quest_data.get("target_count", 1)
			progress["item_name"] = quest_data.get("item_name", "")
		
		"explore":
			progress["visited"] = false
			progress["target_location"] = quest_data.get("target_location", "")
		
		"deliver":
			progress["delivered"] = false
			progress["target_npc"] = quest_data.get("target_npc", "")
	
	quest_progress[quest_id] = progress

func update_quest_progress(quest_id: String, progress_data: Dictionary) -> void:
	if quest_id not in active_quests:
		return
	
	var quest_data = active_quests[quest_id]
	var current_progress = quest_progress.get(quest_id, {})
	
	var quest_type = quest_data.get("type", "")
	var updated = false
	
	match quest_type:
		"kill":
			if progress_data.has("enemy_killed"):
				var enemy_type = progress_data.get("enemy_type", "")
				if enemy_type == quest_data.get("enemy_type", ""):
					current_progress["current_count"] = current_progress.get("current_count", 0) + 1
					updated = true
		
		"collect":
			if progress_data.has("item_collected"):
				var item_name = progress_data.get("item_name", "")
				if item_name == quest_data.get("item_name", ""):
					current_progress["current_count"] = current_progress.get("current_count", 0) + 1
					updated = true
		
		"explore":
			if progress_data.has("location_visited"):
				var location = progress_data.get("location", "")
				if location == quest_data.get("target_location", ""):
					current_progress["visited"] = true
					updated = true
		
		"deliver":
			if progress_data.has("message_delivered"):
				var npc = progress_data.get("npc", "")
				if npc == quest_data.get("target_npc", ""):
					current_progress["delivered"] = true
					updated = true
	
	if updated:
		quest_progress[quest_id] = current_progress
		emit_signal("quest_updated", quest_id, current_progress)
		
		if _is_quest_completed(quest_id):
			complete_quest(quest_id)
		
		if multiplayer_manager and not multiplayer_manager.game_session_id.is_empty():
			_sync_quest_to_backend(quest_id, "update", current_progress)

func _is_quest_completed(quest_id: String) -> bool:
	if quest_id not in active_quests:
		return false
	
	var quest_data = active_quests[quest_id]
	var progress = quest_progress.get(quest_id, {})
	var quest_type = quest_data.get("type", "")
	
	match quest_type:
		"kill":
			return progress.get("current_count", 0) >= quest_data.get("target_count", 1)
		
		"collect":
			return progress.get("current_count", 0) >= quest_data.get("target_count", 1)
		
		"explore":
			return progress.get("visited", false)
		
		"deliver":
			return progress.get("delivered", false)
	
	return false

func complete_quest(quest_id: String) -> void:
	if quest_id not in active_quests:
		return
	
	var quest_data = active_quests[quest_id]
	quest_data["status"] = "completed"
	quest_data["completed_at"] = Time.get_unix_time_from_system()
	
	active_quests.erase(quest_id)
	completed_quests.append(quest_id)
	
	var rewards = quest_data.get("rewards", [])
	
	emit_signal("quest_completed", quest_id, rewards)
	
	_apply_quest_rewards(quest_id, rewards)
	
	if multiplayer_manager and not multiplayer_manager.game_session_id.is_empty():
		_sync_quest_to_backend(quest_id, "complete", quest_data)

func fail_quest(quest_id: String, reason: String = "Unknown") -> void:
	if quest_id not in active_quests:
		return
	
	var quest_data = active_quests[quest_id]
	quest_data["status"] = "failed"
	quest_data["failed_at"] = Time.get_unix_time_from_system()
	quest_data["failure_reason"] = reason
	
	active_quests.erase(quest_id)
	failed_quests.append(quest_id)
	
	emit_signal("quest_failed", quest_id, reason)
	
	if multiplayer_manager and not multiplayer_manager.game_session_id.is_empty():
		_sync_quest_to_backend(quest_id, "fail", quest_data)

func _apply_quest_rewards(quest_id: String, rewards: Array) -> void:
	for reward in rewards:
		var reward_type = reward.get("type", "")
		match reward_type:
			"xp":
				var amount = reward.get("amount", 0)
				_give_experience(amount)
			
			"item":
				var item_name = reward.get("name", "")
				_give_item(item_name)
			
			"gold":
				var amount = reward.get("amount", 0)
				_give_gold(amount)
			
			"ability":
				var ability_name = reward.get("name", "")
				_give_ability(ability_name)

func _give_experience(amount: int) -> void:
	var event_system = get_node_or_null("/root/EventSystem")
	if event_system:
		event_system.trigger_event("quest_reward", {
			"type": "xp",
			"amount": amount,
			"source": "quest"
		})
	
	var system_coordinator = get_node_or_null("/root/SystemCoordinator")
	if system_coordinator:
		var player_system = system_coordinator.get_system("player")
		if player_system and player_system.has_method("add_experience"):
			player_system.add_experience(amount)
		else:

func _give_item(item_name: String) -> void:
	var event_system = get_node_or_null("/root/EventSystem")
	if event_system:
		event_system.trigger_event("quest_reward", {
			"type": "item",
			"item_id": item_name,
			"count": 1,
			"source": "quest"
		})
	
	var system_coordinator = get_node_or_null("/root/SystemCoordinator")
	if system_coordinator:
		var inventory_system = system_coordinator.get_system("inventory")
		if inventory_system:
			inventory_system.add_item(item_name, 1)
		else:

func _give_gold(amount: int) -> void:
	var system_coordinator = get_node_or_null("/root/SystemCoordinator")
	if system_coordinator:
		var player_system = system_coordinator.get_system("player")
		if player_system and player_system.has_method("add_gold"):
			player_system.add_gold(amount)
		else:

func _give_ability(ability_name: String) -> void:
	var system_coordinator = get_node_or_null("/root/SystemCoordinator")
	if system_coordinator:
		var skill_system = system_coordinator.get_system("skill")
		if skill_system:
			skill_system.learn_skill(ability_name)
		else:

func get_quest_data(quest_id: String) -> Dictionary:
	if quest_id in active_quests:
		return active_quests[quest_id]
	return {}

func get_quest_progress(quest_id: String) -> Dictionary:
	return quest_progress.get(quest_id, {})

func get_active_quests() -> Dictionary:
	return active_quests.duplicate()

func get_completed_quests() -> Array[String]:
	return completed_quests.duplicate()

func get_failed_quests() -> Array[String]:
	return failed_quests.duplicate()

func _generate_quest_id() -> String:
	var timestamp = str(Time.get_unix_time_from_system())
	var random_part = str(randi() % 10000)
	return "quest_" + timestamp + "_" + random_part

func _sync_quest_to_backend(quest_id: String, action: String, data: Dictionary) -> void:
	if not multiplayer_manager or not multiplayer_manager.backend:
		return
	
	var sync_data = {
		"quest_id": quest_id,
		"action": action,
		"data": data,
		"timestamp": Time.get_unix_time_from_system()
	}
	
	multiplayer_manager.backend.send_turn_action(
		multiplayer_manager.game_session_id,
		multiplayer_manager.my_player_id,
		"quest_update",
		sync_data,
		Callable(self, "_on_quest_sync_response")
	)

func _on_quest_sync_response(result: int, response_code: int, headers: PackedStringArray, body: PackedByteArray) -> void:
	if response_code != 200:

func _generate_quest_images(quest_id: String, quest_data: Dictionary) -> void:
	if not image_manager:
		return
	
	var quest_type = quest_data.get("type", "")
	var quest_name = quest_data.get("name", "")
	
	var existing_assets = _check_existing_quest_assets(quest_data)
	
	match quest_type:
		"kill":
			var enemy_type = quest_data.get("enemy_type", "monster")
			var enemy_tag = "quest_" + quest_id + "_enemy"
			
			var existing_enemy = shared_asset_manager.find_similar_assets(enemy_type, "image")
			if not existing_enemy.is_empty():
				return
			
			var enemy_prompt = "A single " + enemy_type + ", fantasy creature, 2D top-down sprite, game asset"
			var enemy_metadata = {
				"type": "quest_enemy",
				"quest_id": quest_id,
				"enemy_type": enemy_type,
				"style_type": "object"
			}
			image_manager.request_image(enemy_tag, enemy_prompt, enemy_metadata)
		
		"collect":
			var item_name = quest_data.get("item_name", "item")
			var item_tag = "quest_" + quest_id + "_item"
			
			var existing_item = shared_asset_manager.find_similar_assets(item_name, "image")
			if not existing_item.is_empty():
				return
			
			var item_prompt = "A single " + item_name + ", fantasy item, collectible, 2D top-down sprite"
			var item_metadata = {
				"type": "quest_item",
				"quest_id": quest_id,
				"item_name": item_name,
				"style_type": "object"
			}
			image_manager.request_image(item_tag, item_prompt, item_metadata)
		
		"explore":
			var location = quest_data.get("target_location", "mysterious place")
			var location_tag = "quest_" + quest_id + "_location"
			
			var existing_location = shared_asset_manager.find_similar_assets(location, "image")
			if not existing_location.is_empty():
				return
			
			var location_prompt = "A " + location + ", fantasy location, 2D top-down view, game environment"
			var location_metadata = {
				"type": "quest_location",
				"quest_id": quest_id,
				"location": location,
				"style_type": "tile"
			}
			image_manager.request_image(location_tag, location_prompt, location_metadata)
		
		"deliver":
			var npc_name = quest_data.get("target_npc", "NPC")
			var npc_tag = "quest_" + quest_id + "_npc"
			
			var existing_npc = shared_asset_manager.find_similar_assets(npc_name, "image")
			if not existing_npc.is_empty():
				return
			
			var npc_prompt = "A " + npc_name + ", fantasy character, 2D top-down sprite, game NPC"
			var npc_metadata = {
				"type": "quest_npc",
				"quest_id": quest_id,
				"npc_name": npc_name,
				"style_type": "object"
			}
			image_manager.request_image(npc_tag, npc_prompt, npc_metadata)
	
	var quest_icon_prompt = "A quest icon, " + quest_name + ", fantasy quest marker, 2D sprite, game UI"
	var quest_icon_tag = "quest_" + quest_id + "_icon"
	var quest_icon_metadata = {
		"type": "quest_icon",
		"quest_id": quest_id,
		"quest_name": quest_name,
		"style_type": "object"
	}
	image_manager.request_image(quest_icon_tag, quest_icon_prompt, quest_icon_metadata)

func _check_existing_quest_assets(quest_data: Dictionary) -> Dictionary:
	var existing = {}
	
	if shared_asset_manager:
		var quest_type = quest_data.get("type", "")
		
		match quest_type:
			"kill":
				var enemy_type = quest_data.get("enemy_type", "monster")
				existing["enemy"] = shared_asset_manager.find_similar_assets(enemy_type, "image")
			
			"collect":
				var item_name = quest_data.get("item_name", "item")
				existing["item"] = shared_asset_manager.find_similar_assets(item_name, "image")
			
			"explore":
				var location = quest_data.get("target_location", "mysterious place")
				existing["location"] = shared_asset_manager.find_similar_assets(location, "image")
			
			"deliver":
				var npc_name = quest_data.get("target_npc", "NPC")
				existing["npc"] = shared_asset_manager.find_similar_assets(npc_name, "image")
	
	return existing