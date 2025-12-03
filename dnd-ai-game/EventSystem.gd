extends Node

signal event_triggered(event_type: String, data: Dictionary)
signal event_handled(event_type: String, handler: String)

var event_handlers: Dictionary = {}
var event_queue: Array[Dictionary] = []
var event_history: Array[Dictionary] = []

var event_types: Array[String] = [
	"item_pickup", "item_use", "item_craft",
	"enemy_kill", "enemy_spawn", "enemy_attack",
	"quest_start", "quest_complete", "quest_fail",
	"skill_learn", "skill_level_up", "skill_use",
	"dialogue_start", "dialogue_choice", "dialogue_end",
	"weather_change", "location_visit", "combat_start", "combat_end",
	"time_period_changed"
]

func _ready() -> void:
	_register_default_handlers()
	
	_process_events()

func _register_default_handlers() -> void:
	event_handlers = {
		"item_pickup": _handle_item_pickup,
		"item_use": _handle_item_use,
		"item_craft": _handle_item_craft,
		"enemy_kill": _handle_enemy_kill,
		"enemy_spawn": _handle_enemy_spawn,
		"enemy_attack": _handle_enemy_attack,
		"quest_start": _handle_quest_start,
		"quest_complete": _handle_quest_complete,
		"quest_fail": _handle_quest_fail,
		"skill_learn": _handle_skill_learn,
		"skill_level_up": _handle_skill_level_up,
		"skill_use": _handle_skill_use,
		"dialogue_start": _handle_dialogue_start,
		"dialogue_choice": _handle_dialogue_choice,
		"dialogue_end": _handle_dialogue_end,
		"weather_change": _handle_weather_change,
		"location_visit": _handle_location_visit,
		"combat_start": _handle_combat_start,
		"combat_end": _handle_combat_end,
		"time_period_changed": _handle_time_period_changed
	}

func _process_events() -> void:
	while not event_queue.is_empty():
		var event = event_queue.pop_front()
		_process_event(event)

func _process_event(event: Dictionary) -> void:
	var event_type = event.get("type", "")
	var data = event.get("data", {})
	
	event_history.append(event)
	if event_history.size() > 1000:
		event_history.pop_front()
	
	emit_signal("event_triggered", event_type, data)
	
	if event_type in event_handlers:
		event_handlers[event_type].call(data)
		emit_signal("event_handled", event_type, event_type)
	else:

func trigger_event(event_type: String, data: Dictionary = {}) -> void:
	var event = {
		"type": event_type,
		"data": data,
		"timestamp": Time.get_unix_time_from_system(),
		"source": "manual"
	}
	
	event_queue.append(event)
	_process_events()

func register_handler(event_type: String, handler: Callable) -> void:
	event_handlers[event_type] = handler

func unregister_handler(event_type: String) -> void:
	if event_type in event_handlers:
		event_handlers.erase(event_type)

func get_event_history(event_type: String = "") -> Array[Dictionary]:
	if event_type == "":
		return event_history.duplicate()
	
	var filtered = []
	for event in event_history:
		if event.get("type", "") == event_type:
			filtered.append(event)
	
	return filtered

func get_event_stats() -> Dictionary:
	var stats = {
		"total_events": event_history.size(),
		"event_types": {},
		"recent_events": event_history.slice(-10)
	}
	
	for event in event_history:
		var event_type = event.get("type", "unknown")
		if not stats.event_types.has(event_type):
			stats.event_types[event_type] = 0
		stats.event_types[event_type] += 1
	
	return stats

func _handle_item_pickup(data: Dictionary) -> void:
	var item_id = data.get("item_id", "")
	var count = data.get("count", 1)
	
	var quest_system = get_node_or_null("/root/QuestSystem")
	if quest_system:
		var active_quests = quest_system.get_active_quests()
		for quest_id in active_quests:
			var quest_data = active_quests[quest_id]
			if quest_data.get("type") == "collect":
				var target_item = quest_data.get("item_name", "")
				if item_id == target_item:
					quest_system.update_quest_progress(quest_id, {
						"item_collected": true,
						"item_name": item_id
					})

func _handle_item_use(data: Dictionary) -> void:
	var item_id = data.get("item_id", "")
	var item_data = data.get("item_data", {})
	
	var quest_system = get_node_or_null("/root/QuestSystem")
	if quest_system:
		pass

func _handle_item_craft(data: Dictionary) -> void:
	var item_id = data.get("item_id", "")
	var recipe_id = data.get("recipe_id", "")
	
	var skill_system = get_node_or_null("/root/SkillSystem")
	if skill_system:
		pass

func _handle_enemy_kill(data: Dictionary) -> void:
	var enemy_id = data.get("enemy_id", "")
	var enemy_type = data.get("enemy_type", "")
	var player_id = data.get("player_id", "")
	
	var quest_system = get_node_or_null("/root/QuestSystem")
	if quest_system:
		var active_quests = quest_system.get_active_quests()
		for quest_id in active_quests:
			var quest_data = active_quests[quest_id]
			if quest_data.get("type") == "kill":
				var target_enemy = quest_data.get("enemy_type", "")
				if enemy_type == target_enemy:
					quest_system.update_quest_progress(quest_id, {
						"enemy_killed": true,
						"enemy_type": enemy_type
					})

func _handle_enemy_spawn(data: Dictionary) -> void:
	var enemy_id = data.get("enemy_id", "")
	var enemy_type = data.get("enemy_type", "")
	var position = data.get("position", Vector2i.ZERO)
	
	pass

func _handle_enemy_attack(data: Dictionary) -> void:
	var enemy_id = data.get("enemy_id", "")
	var player_id = data.get("player_id", "")
	var damage = data.get("damage", 0)
	
	pass

func _handle_quest_start(data: Dictionary) -> void:
	var quest_id = data.get("quest_id", "")
	var quest_data = data.get("quest_data", {})
	
	pass

func _handle_quest_complete(data: Dictionary) -> void:
	var quest_id = data.get("quest_id", "")
	var rewards = data.get("rewards", [])
	
	for reward in rewards:
		var reward_type = reward.get("type", "")
		match reward_type:
			"xp":
				var amount = reward.get("amount", 0)
				var player_system = get_node_or_null("/root/Player")
				if player_system and player_system.has_method("add_experience"):
					player_system.add_experience(amount)
			
			"item":
				var item_id = reward.get("name", "")
				var count = reward.get("count", 1)
				var inventory_system = get_node_or_null("/root/InventorySystem")
				if inventory_system:
					inventory_system.add_item(item_id, count)
			
			"gold":
				var amount = reward.get("amount", 0)
				var player_system = get_node_or_null("/root/Player")
				if player_system and player_system.has_method("add_gold"):
					player_system.add_gold(amount)
			
			"skill":
				var skill_id = reward.get("name", "")
				var skill_system = get_node_or_null("/root/SkillSystem")
				if skill_system:
					skill_system.learn_skill(skill_id)

func _handle_quest_fail(data: Dictionary) -> void:
	var quest_id = data.get("quest_id", "")
	var reason = data.get("reason", "")
	
	pass

func _handle_skill_learn(data: Dictionary) -> void:
	var skill_id = data.get("skill_id", "")
	var skill_data = data.get("skill_data", {})
	
	pass

func _handle_skill_level_up(data: Dictionary) -> void:
	var skill_id = data.get("skill_id", "")
	var new_level = data.get("new_level", 1)
	
	pass

func _handle_skill_use(data: Dictionary) -> void:
	var skill_id = data.get("skill_id", "")
	var success = data.get("success", false)
	
	pass

func _handle_dialogue_start(data: Dictionary) -> void:
	var npc_id = data.get("npc_id", "")
	var dialogue_data = data.get("dialogue_data", {})
	
	pass

func _handle_dialogue_choice(data: Dictionary) -> void:
	var choice_id = data.get("choice_id", "")
	var choice_data = data.get("choice_data", {})
	
	if choice_data.has("quest_effect"):
		var quest_system = get_node_or_null("/root/QuestSystem")
		if quest_system:
			var quest_effect = choice_data.quest_effect
			quest_system.update_quest_progress(quest_effect.quest_id, quest_effect.progress_data)
	
	if choice_data.has("inventory_effect"):
		var inventory_system = get_node_or_null("/root/InventorySystem")
		if inventory_system:
			var inventory_effect = choice_data.inventory_effect
			if inventory_effect.has("add_item"):
				inventory_system.add_item(inventory_effect.add_item.item_id, inventory_effect.add_item.count)

func _handle_dialogue_end(data: Dictionary) -> void:
	var npc_id = data.get("npc_id", "")
	
	pass

func _handle_weather_change(data: Dictionary) -> void:
	var new_weather = data.get("new_weather", "")
	var old_weather = data.get("old_weather", "")
	
	pass

func _handle_location_visit(data: Dictionary) -> void:
	var location = data.get("location", "")
	var player_id = data.get("player_id", "")
	
	var quest_system = get_node_or_null("/root/QuestSystem")
	if quest_system:
		var active_quests = quest_system.get_active_quests()
		for quest_id in active_quests:
			var quest_data = active_quests[quest_id]
			if quest_data.get("type") == "explore":
				var target_location = quest_data.get("target_location", "")
				if location == target_location:
					quest_system.update_quest_progress(quest_id, {
						"location_visited": true,
						"location": location
					})

func _handle_combat_start(data: Dictionary) -> void:
	var player_id = data.get("player_id", "")
	var enemy_id = data.get("enemy_id", "")
	
	pass

func _handle_combat_end(data: Dictionary) -> void:
	var player_id = data.get("player_id", "")
	var enemy_id = data.get("enemy_id", "")
	var result = data.get("result", "")
	
	pass

func _handle_time_period_changed(data: Dictionary) -> void:
	var old_period = data.get("old_period", "")
	var new_period = data.get("new_period", "")
	
	pass