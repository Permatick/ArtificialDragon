extends Node

signal system_connected(system_name: String, system_node: Node)
signal system_disconnected(system_name: String)
signal cross_system_event(event_type: String, source_system: String, target_system: String, data: Dictionary)

var registered_systems: Dictionary = {}
var system_dependencies: Dictionary = {}
var event_handlers: Dictionary = {}
var initialization_order: Array[String] = [
	"player",
	"character",
	"inventory", 
	"skill",
	"magic",
	"combat",
	"quest",
	"dialogue",
	"crafting",
	"economy",
	"reputation",
	"time",
	"weather",
	"enemy",
	"world",
	"save",
	"audio",
	"assets",
	"events"
]

func _ready() -> void:
	_register_all_systems()
	_initialize_systems()
	_setup_event_handlers()

func _register_all_systems() -> void:
	registered_systems = {
		"player": get_node_or_null("/root/Player"),
		"character": get_node_or_null("/root/CharacterSystem"),
		"inventory": get_node_or_null("/root/InventorySystem"),
		"skill": get_node_or_null("/root/SkillSystem"),
		"magic": get_node_or_null("/root/MagicSystem"),
		"combat": get_node_or_null("/root/CombatSystem"),
		"quest": get_node_or_null("/root/QuestSystem"),
		"dialogue": get_node_or_null("/root/DialogueSystem"),
		"crafting": get_node_or_null("/root/CraftingSystem"),
		"economy": get_node_or_null("/root/EconomySystem"),
		"reputation": get_node_or_null("/root/ReputationSystem"),
		"time": get_node_or_null("/root/TimeSystem"),
		"weather": get_node_or_null("/root/WeatherSystem"),
		"enemy": get_node_or_null("/root/EnemySystem"),
		"world": get_node_or_null("/root/WorldGridInstance"),
		"save": get_node_or_null("/root/SaveSystem"),
		"audio": get_node_or_null("/root/AudioManager"),
		"assets": get_node_or_null("/root/SharedAssetManager"),
		"events": get_node_or_null("/root/EventSystem")
	}
	system_dependencies = {
		"player": [],
		"character": ["player"],
		"inventory": ["player", "character"],
		"skill": ["player", "character"],
		"magic": ["character", "skill"],
		"combat": ["player", "character", "skill", "magic"],
		"quest": ["inventory", "skill", "player", "character"],
		"dialogue": ["quest", "inventory", "reputation"],
		"crafting": ["inventory", "skill", "character"],
		"economy": ["inventory", "character"],
		"reputation": ["character"],
		"time": ["weather", "world"],
		"weather": ["world", "time"],
		"enemy": ["player", "world", "combat"],
		"world": [],
		"save": ["player", "character", "inventory", "quest", "skill"],
		"audio": [],
		"assets": [],
		"events": []
	}

func _initialize_systems() -> void:
	for system_name in initialization_order:
		if system_name in registered_systems:
			var system_node = registered_systems[system_name]
			if system_node:
				_initialize_system(system_name, system_node)
				emit_signal("system_connected", system_name, system_node)

func _initialize_system(system_name: String, system_node: Node) -> void:
	match system_name:
		"character":
			_initialize_character_system(system_node)
		"magic":
			_initialize_magic_system(system_node)
		"combat":
			_initialize_combat_system(system_node)
		"economy":
			_initialize_economy_system(system_node)
		"reputation":
			_initialize_reputation_system(system_node)
		"time":
			_initialize_time_system(system_node)
		"quest":
			_initialize_quest_system(system_node)
		"crafting":
			_initialize_crafting_system(system_node)
		"dialogue":
			_initialize_dialogue_system(system_node)
		"inventory":
			_initialize_inventory_system(system_node)
		"skill":
			_initialize_skill_system(system_node)
		"enemy":
			_initialize_enemy_system(system_node)
		"weather":
			_initialize_weather_system(system_node)
		"save":
			_initialize_save_system(system_node)
		"audio":
			_initialize_audio_system(system_node)
		"assets":
			_initialize_assets_system(system_node)
		"events":
			_initialize_events_system(system_node)

func _initialize_character_system(character_system: Node) -> void:
	var player_system = registered_systems.get("player")
	if player_system:
		character_system.player_system = player_system
	
	var skill_system = registered_systems.get("skill")
	if skill_system:
		character_system.skill_system = skill_system
	
	character_system.level_up.connect(_on_character_level_up)
	character_system.stat_increased.connect(_on_character_stat_increased)

func _initialize_magic_system(magic_system: Node) -> void:
	var character_system = registered_systems.get("character")
	if character_system:
		magic_system.character_system = character_system
	
	var skill_system = registered_systems.get("skill")
	if skill_system:
		magic_system.skill_system = skill_system
	
	var combat_system = registered_systems.get("combat")
	if combat_system:
		magic_system.combat_system = combat_system
	
	magic_system.spell_cast.connect(_on_spell_cast)
	magic_system.spell_learned.connect(_on_spell_learned)

func _initialize_combat_system(combat_system: Node) -> void:
	var player_system = registered_systems.get("player")
	if player_system:
		combat_system.player_system = player_system
	
	var character_system = registered_systems.get("character")
	if character_system:
		combat_system.character_system = character_system
	
	var skill_system = registered_systems.get("skill")
	if skill_system:
		combat_system.skill_system = skill_system
	
	var magic_system = registered_systems.get("magic")
	if magic_system:
		combat_system.magic_system = magic_system
	
	combat_system.combat_started.connect(_on_combat_started)
	combat_system.combat_ended.connect(_on_combat_ended)
	combat_system.damage_dealt.connect(_on_combat_damage_dealt)

func _initialize_economy_system(economy_system: Node) -> void:
	var inventory_system = registered_systems.get("inventory")
	if inventory_system:
		economy_system.inventory_system = inventory_system
	
	var character_system = registered_systems.get("character")
	if character_system:
		economy_system.character_system = character_system
	
	economy_system.item_purchased.connect(_on_item_purchased)
	economy_system.item_sold.connect(_on_item_sold)

func _initialize_reputation_system(reputation_system: Node) -> void:
	var character_system = registered_systems.get("character")
	if character_system:
		reputation_system.character_system = character_system
	
	var quest_system = registered_systems.get("quest")
	if quest_system:
		reputation_system.quest_system = quest_system
	
	reputation_system.reputation_changed.connect(_on_reputation_changed)
	reputation_system.faction_relationship_changed.connect(_on_faction_relationship_changed)

func _initialize_time_system(time_system: Node) -> void:
	var weather_system = registered_systems.get("weather")
	if weather_system:
		time_system.weather_system = weather_system
	
	var world_system = registered_systems.get("world")
	if world_system:
		time_system.world_system = world_system
	
	time_system.time_changed.connect(_on_time_changed)
	time_system.day_changed.connect(_on_day_changed)
	time_system.season_changed.connect(_on_season_changed)

func _initialize_save_system(save_system: Node) -> void:
	save_system.player_system = registered_systems.get("player")
	save_system.character_system = registered_systems.get("character")
	save_system.inventory_system = registered_systems.get("inventory")
	save_system.quest_system = registered_systems.get("quest")
	save_system.skill_system = registered_systems.get("skill")
	
	save_system.game_saved.connect(_on_game_saved)
	save_system.game_loaded.connect(_on_game_loaded)

func _initialize_audio_system(audio_system: Node) -> void:
	audio_system.quest_system = registered_systems.get("quest")
	audio_system.inventory_system = registered_systems.get("inventory")
	audio_system.weather_system = registered_systems.get("weather")
	audio_system.dialogue_system = registered_systems.get("dialogue")
	audio_system.crafting_system = registered_systems.get("crafting")
	audio_system.skill_system = registered_systems.get("skill")
	audio_system.enemy_system = registered_systems.get("enemy")
	audio_system.player_system = registered_systems.get("player")

func _initialize_assets_system(assets_system: Node) -> void:
	assets_system.quest_system = registered_systems.get("quest")
	assets_system.inventory_system = registered_systems.get("inventory")
	assets_system.weather_system = registered_systems.get("weather")
	assets_system.dialogue_system = registered_systems.get("dialogue")
	assets_system.crafting_system = registered_systems.get("crafting")
	assets_system.skill_system = registered_systems.get("skill")
	assets_system.enemy_system = registered_systems.get("enemy")
	assets_system.player_system = registered_systems.get("player")
	assets_system.world_system = registered_systems.get("world")

func _initialize_events_system(events_system: Node) -> void:
	pass

func _initialize_quest_system(quest_system: Node) -> void:
	var inventory_system = registered_systems.get("inventory")
	if inventory_system:
		quest_system.inventory_system = inventory_system
	
	var skill_system = registered_systems.get("skill")
	if skill_system:
		quest_system.skill_system = skill_system
	
	var player_system = registered_systems.get("player")
	if player_system:
		quest_system.player_system = player_system
	
	quest_system.quest_completed.connect(_on_quest_completed)
	quest_system.quest_started.connect(_on_quest_started)

func _initialize_crafting_system(crafting_system: Node) -> void:
	var inventory_system = registered_systems.get("inventory")
	if inventory_system:
		crafting_system.inventory_system = inventory_system
	
	var skill_system = registered_systems.get("skill")
	if skill_system:
		crafting_system.skill_system = skill_system
	
	crafting_system.crafting_completed.connect(_on_crafting_completed)
	crafting_system.item_crafted.connect(_on_item_crafted)

func _initialize_dialogue_system(dialogue_system: Node) -> void:
	var quest_system = registered_systems.get("quest")
	if quest_system:
		dialogue_system.quest_system = quest_system
	
	var inventory_system = registered_systems.get("inventory")
	if inventory_system:
		dialogue_system.inventory_system = inventory_system
	
	dialogue_system.choice_selected.connect(_on_dialogue_choice_selected)

func _initialize_inventory_system(inventory_system: Node) -> void:
	var player_system = registered_systems.get("player")
	if player_system:
		inventory_system.player_system = player_system
	
	inventory_system.item_added.connect(_on_item_added)
	inventory_system.item_used.connect(_on_item_used)

func _initialize_skill_system(skill_system: Node) -> void:
	var player_system = registered_systems.get("player")
	if player_system:
		skill_system.player_system = player_system
	
	skill_system.skill_learned.connect(_on_skill_learned)
	skill_system.skill_leveled_up.connect(_on_skill_leveled_up)

func _initialize_enemy_system(enemy_system: Node) -> void:
	var player_system = registered_systems.get("player")
	if player_system:
		enemy_system.player_system = player_system
	
	var world_system = registered_systems.get("world")
	if world_system:
		enemy_system.world_system = world_system
	
	enemy_system.enemy_attacked.connect(_on_enemy_attacked)
	enemy_system.enemy_died.connect(_on_enemy_defeated)

func _initialize_weather_system(weather_system: Node) -> void:
	var world_system = registered_systems.get("world")
	if world_system:
		weather_system.world_system = world_system
	
	weather_system.weather_changed.connect(_on_weather_changed)

func _setup_event_handlers() -> void:
	event_handlers = {
		"item_pickup": _handle_item_pickup_event,
		"enemy_killed": _handle_enemy_killed_event,
		"location_visited": _handle_location_visited_event,
		"skill_used": _handle_skill_used_event,
		"quest_progress": _handle_quest_progress_event,
		"crafting_success": _handle_crafting_success_event
	}

func _on_quest_completed(quest_id: String, rewards: Array) -> void:
	var quest_system = registered_systems.get("quest")
	var inventory_system = registered_systems.get("inventory")
	var skill_system = registered_systems.get("skill")
	var player_system = registered_systems.get("player")
	
	if not quest_system:
		return
	
	var quest_data = quest_system.get_quest_data(quest_id)
	var quest_rewards = quest_data.get("rewards", [])
	
	for reward in quest_rewards:
		var reward_type = reward.get("type", "")
		match reward_type:
			"xp":
				var amount = reward.get("amount", 0)
				if player_system and player_system.has_method("add_experience"):
					player_system.add_experience(amount)
			
			"item":
				var item_id = reward.get("name", "")
				var count = reward.get("count", 1)
				if inventory_system:
					inventory_system.add_item(item_id, count)
			
			"gold":
				var amount = reward.get("amount", 0)
				if player_system and player_system.has_method("add_gold"):
					player_system.add_gold(amount)
			
			"skill":
				var skill_id = reward.get("name", "")
				if skill_system:
					skill_system.learn_skill(skill_id)
	
	emit_signal("cross_system_event", "quest_completed", "quest", "all", {"quest_id": quest_id, "rewards": rewards})

func _on_quest_started(quest_id: String, quest_data: Dictionary) -> void:
	emit_signal("cross_system_event", "quest_started", "quest", "all", {"quest_id": quest_id, "quest_data": quest_data})

func _on_crafting_completed(recipe_id: String, success: bool) -> void:
	if success:
		emit_signal("cross_system_event", "crafting_success", "crafting", "inventory", {"recipe_id": recipe_id})
	else:
		emit_signal("cross_system_event", "crafting_failed", "crafting", "inventory", {"recipe_id": recipe_id})

func _on_item_crafted(item_id: String, item_data: Dictionary) -> void:
	var inventory_system = registered_systems.get("inventory")
	if inventory_system:
		inventory_system.add_item(item_id, 1, item_data)

func _on_dialogue_choice_selected(choice_id: String, choice_data: Dictionary) -> void:
	if choice_data.has("quest_effect"):
		var quest_system = registered_systems.get("quest")
		if quest_system:
			var quest_effect = choice_data.quest_effect
			quest_system.update_quest_progress(quest_effect.quest_id, quest_effect.progress_data)
	
	if choice_data.has("inventory_effect"):
		var inventory_system = registered_systems.get("inventory")
		if inventory_system:
			var inventory_effect = choice_data.inventory_effect
			if inventory_effect.has("add_item"):
				inventory_system.add_item(inventory_effect.add_item.item_id, inventory_effect.add_item.count)

func _on_item_added(item_id: String, item_data: Dictionary) -> void:
	var quest_system = registered_systems.get("quest")
	if quest_system:
		var active_quests = quest_system.get_active_quests()
		for quest_id in active_quests:
			var quest_data = active_quests[quest_id]
			if quest_data.get("type") == "collect":
				var target_item = quest_data.get("item_name", "")
				if item_id == target_item:
					quest_system.update_quest_progress(quest_id, {"item_collected": true, "item_name": item_id})

func _on_item_used(item_id: String, item_data: Dictionary) -> void:
	emit_signal("cross_system_event", "item_used", "inventory", "all", {"item_id": item_id, "item_data": item_data})

func _on_skill_learned(skill_id: String, skill_data: Dictionary) -> void:
	emit_signal("cross_system_event", "skill_learned", "skill", "all", {"skill_id": skill_id, "skill_data": skill_data})

func _on_skill_leveled_up(skill_id: String, new_level: int) -> void:
	emit_signal("cross_system_event", "skill_leveled_up", "skill", "all", {"skill_id": skill_id, "new_level": new_level})

func _on_enemy_attacked(enemy_id: String, player_id: String, damage: int) -> void:
	emit_signal("cross_system_event", "enemy_attacked", "enemy", "player", {"enemy_id": enemy_id, "player_id": player_id, "damage": damage})

func _on_enemy_defeated(enemy_id: String, player_id: String) -> void:
	var quest_system = registered_systems.get("quest")
	if quest_system:
		var active_quests = quest_system.get_active_quests()
		for quest_id in active_quests:
			var quest_data = active_quests[quest_id]
			if quest_data.get("type") == "kill":
				var target_enemy = quest_data.get("enemy_type", "")
				quest_system.update_quest_progress(quest_id, {"enemy_killed": true, "enemy_type": target_enemy})
	
	emit_signal("cross_system_event", "enemy_defeated", "enemy", "quest", {"enemy_id": enemy_id, "player_id": player_id})

func _on_weather_changed(new_weather: String) -> void:
	emit_signal("cross_system_event", "weather_changed", "weather", "world", {"new_weather": new_weather})

func _handle_item_pickup_event(event_data: Dictionary) -> void:
	pass

func _handle_enemy_killed_event(event_data: Dictionary) -> void:
	pass

func _handle_location_visited_event(event_data: Dictionary) -> void:
	pass

func _handle_skill_used_event(event_data: Dictionary) -> void:
	pass

func _handle_quest_progress_event(event_data: Dictionary) -> void:
	pass

func _handle_crafting_success_event(event_data: Dictionary) -> void:
	pass

func send_event(event_type: String, source_system: String, target_system: String, data: Dictionary) -> void:
	emit_signal("cross_system_event", event_type, source_system, target_system, data)
	
	if event_type in event_handlers:
		event_handlers[event_type].call(data)

func get_system(system_name: String) -> Node:
	return registered_systems.get(system_name, null)

func is_system_available(system_name: String) -> bool:
	return system_name in registered_systems and registered_systems[system_name] != null

func get_system_dependencies(system_name: String) -> Array[String]:
	return system_dependencies.get(system_name, [])

func get_system_status() -> Dictionary:
	var status = {}
	for system_name in registered_systems:
		status[system_name] = {
			"available": is_system_available(system_name),
			"dependencies": get_system_dependencies(system_name)
		}
	return status

func _on_character_level_up(character_id: String, new_level: int) -> void:
	pass

func _on_character_stat_increased(character_id: String, stat_name: String, new_value: int) -> void:
	pass

func _on_spell_cast(spell_id: String, caster_id: String, target_id: String, result: Dictionary) -> void:
	pass

func _on_spell_learned(spell_id: String, caster_id: String) -> void:
	pass

func _on_combat_started(combatants: Array[Dictionary]) -> void:
	pass

func _on_combat_ended(winner: String, combat_data: Dictionary) -> void:
	pass

func _on_combat_damage_dealt(attacker_id: String, target_id: String, damage: int, damage_type: String) -> void:
	pass

func _on_item_purchased(item_id: String, price: int, buyer_id: String) -> void:
	pass

func _on_item_sold(item_id: String, price: int, seller_id: String) -> void:
	pass

func _on_reputation_changed(character_id: String, faction: String, new_reputation: int) -> void:
	pass

func _on_faction_relationship_changed(character_id: String, faction: String, relationship: String) -> void:
	pass

func _on_time_changed(new_time: Dictionary) -> void:
	pass

func _on_day_changed(new_day: int) -> void:
	pass

func _on_season_changed(new_season: String) -> void:
	pass

func _on_game_saved(save_id: String) -> void:
	pass

func _on_game_loaded(save_id: String) -> void:
	pass
