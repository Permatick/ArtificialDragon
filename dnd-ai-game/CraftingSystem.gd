extends Node

signal item_crafted(item_id: String, item_data: Dictionary)
signal crafting_started(recipe_id: String, duration: float)
signal crafting_completed(recipe_id: String, success: bool)
signal recipe_learned(recipe_id: String, recipe_data: Dictionary)

var recipes: Dictionary = {}
var learned_recipes: Array[String] = []
var crafting_queue: Array[Dictionary] = []
var active_crafting: Dictionary = {}

var crafting_stations: Dictionary = {
	"forge": {
		"name": "Forge",
		"description": "A hot forge for metalworking",
		"required_skills": ["blacksmithing"],
		"crafting_bonus": 1.2
	},
	"alchemy_table": {
		"name": "Alchemy Table",
		"description": "A table for brewing potions",
		"required_skills": ["alchemy"],
		"crafting_bonus": 1.1
	},
	"workbench": {
		"name": "Workbench",
		"description": "A general purpose workbench",
		"required_skills": [],
		"crafting_bonus": 1.0
	}
}

var inventory_system: InventorySystem = null
var skill_system: SkillSystem = null
var multiplayer_manager: MultiplayerManager = null
var backend: Node = null
var image_manager: Node = null

func _ready() -> void:
	inventory_system = get_node_or_null("/root/InventorySystem")
	skill_system = get_node_or_null("/root/SkillSystem")
	multiplayer_manager = get_node_or_null("/root/MultiplayerManager")
	backend = get_node_or_null("/root/Backend")
	image_manager = get_node_or_null("/root/ImageManager")
	
	_load_recipe_templates()

func _load_recipe_templates() -> void:
	recipes = {
		"iron_sword": {
			"name": "Iron Sword",
			"description": "A sturdy iron blade",
			"category": "weapon",
			"required_station": "forge",
			"required_skills": ["blacksmithing"],
			"skill_level_required": 3,
			"materials": [
				{"item_id": "iron_ingot", "count": 2},
				{"item_id": "wood", "count": 1}
			],
			"result": {
				"item_id": "iron_sword",
				"count": 1
			},
			"crafting_time": 300.0,
			"success_chance": 0.8,
			"experience_gain": 50
		},
		"health_potion": {
			"name": "Health Potion",
			"description": "A potion that restores health",
			"category": "consumable",
			"required_station": "alchemy_table",
			"required_skills": ["alchemy"],
			"skill_level_required": 1,
			"materials": [
				{"item_id": "herbs", "count": 3},
				{"item_id": "water", "count": 1}
			],
			"result": {
				"item_id": "health_potion",
				"count": 2
			},
			"crafting_time": 120.0,
			"success_chance": 0.9,
			"experience_gain": 25
		},
		"leather_armor": {
			"name": "Leather Armor",
			"description": "Basic protection made from leather",
			"category": "armor",
			"required_station": "workbench",
			"required_skills": ["leatherworking"],
			"skill_level_required": 2,
			"materials": [
				{"item_id": "leather", "count": 4},
				{"item_id": "thread", "count": 2}
			],
			"result": {
				"item_id": "leather_armor",
				"count": 1
			},
			"crafting_time": 180.0,
			"success_chance": 0.85,
			"experience_gain": 40
		},
		"iron_ingot": {
			"name": "Iron Ingot",
			"description": "A refined iron ingot",
			"category": "material",
			"required_station": "forge",
			"required_skills": ["blacksmithing"],
			"skill_level_required": 1,
			"materials": [
				{"item_id": "iron_ore", "count": 2},
				{"item_id": "coal", "count": 1}
			],
			"result": {
				"item_id": "iron_ingot",
				"count": 1
			},
			"crafting_time": 60.0,
			"success_chance": 0.95,
			"experience_gain": 15
		},
		"magic_sword": {
			"name": "Magic Sword",
			"description": "A sword imbued with magical energy",
			"category": "weapon",
			"required_station": "forge",
			"required_skills": ["blacksmithing", "enchanting"],
			"skill_level_required": 5,
			"materials": [
				{"item_id": "iron_sword", "count": 1},
				{"item_id": "magic_crystal", "count": 1},
				{"item_id": "enchanting_dust", "count": 3}
			],
			"result": {
				"item_id": "magic_sword",
				"count": 1
			},
			"crafting_time": 600.0,
			"success_chance": 0.6,
			"experience_gain": 100
		}
	}

func learn_recipe(recipe_id: String, player_id: String = "") -> bool:
	if recipe_id not in recipes:
		return false
	
	if recipe_id in learned_recipes:
		return false
	
	learned_recipes.append(recipe_id)
	
	var recipe_data = recipes[recipe_id]
	emit_signal("recipe_learned", recipe_id, recipe_data)
	
	if multiplayer_manager and not multiplayer_manager.game_session_id.is_empty():
		_sync_crafting_to_backend("learn_recipe", recipe_id, recipe_data)
	
	return true

func can_craft(recipe_id: String, player_id: String = "") -> bool:
	if recipe_id not in learned_recipes:
		return false
	
	var recipe = recipes[recipe_id]
	
	if not _check_skill_requirements(recipe):
		return false
	
	if not _check_material_requirements(recipe):
		return false
	
	return true

func start_crafting(recipe_id: String, player_id: String = "") -> bool:
	if not can_craft(recipe_id, player_id):
		return false
	
	var recipe = recipes[recipe_id]
	
	if not _consume_materials(recipe):
		return false
	
	var crafting_data = {
		"recipe_id": recipe_id,
		"player_id": player_id,
		"started_at": Time.get_unix_time_from_system(),
		"duration": recipe.crafting_time,
		"station": recipe.get("required_station", "workbench")
	}
	
	active_crafting[player_id] = crafting_data
	
	emit_signal("crafting_started", recipe_id, recipe.crafting_time)
	
	_generate_crafting_visuals(recipe_id, recipe)
	
	_start_crafting_timer(player_id, recipe.crafting_time)
	
	if multiplayer_manager and not multiplayer_manager.game_session_id.is_empty():
		_sync_crafting_to_backend("start_crafting", recipe_id, crafting_data)
	
	return true

func _start_crafting_timer(player_id: String, duration: float) -> void:
	var timer = Timer.new()
	timer.wait_time = duration
	timer.one_shot = true
	timer.timeout.connect(_on_crafting_timer_timeout.bind(player_id))
	add_child(timer)
	timer.start()

func _on_crafting_timer_timeout(player_id: String) -> void:
	if player_id not in active_crafting:
		return
	
	var crafting_data = active_crafting[player_id]
	var recipe_id = crafting_data.recipe_id
	var recipe = recipes[recipe_id]
	
	var success = _calculate_crafting_success(recipe)
	
	if success:
		_give_crafted_item(recipe.result)
		
		_give_crafting_experience(recipe.experience_gain)
		
	else:
	
	active_crafting.erase(player_id)
	
	emit_signal("crafting_completed", recipe_id, success)
	
	if multiplayer_manager and not multiplayer_manager.game_session_id.is_empty():
		_sync_crafting_to_backend("complete_crafting", recipe_id, {"success": success})

func _check_skill_requirements(recipe: Dictionary) -> bool:
	if not skill_system:
		return true
	
	var required_skills = recipe.get("required_skills", [])
	var skill_level_required = recipe.get("skill_level_required", 1)
	
	for skill in required_skills:
		var skill_level = skill_system.get_skill_level(skill)
		if skill_level < skill_level_required:
			return false
	
	return true

func _check_material_requirements(recipe: Dictionary) -> bool:
	if not inventory_system:
		return true
	
	var materials = recipe.get("materials", [])
	
	for material in materials:
		var item_id = material.get("item_id", "")
		var count = material.get("count", 1)
		
		if not inventory_system.has_item(item_id, count):
			return false
	
	return true

func _consume_materials(recipe: Dictionary) -> bool:
	if not inventory_system:
		return true
	
	var materials = recipe.get("materials", [])
	
	for material in materials:
		var item_id = material.get("item_id", "")
		var count = material.get("count", 1)
		
		if not inventory_system.remove_item(item_id, count):
			return false
	
	return true

func _calculate_crafting_success(recipe: Dictionary) -> bool:
	var base_chance = recipe.get("success_chance", 0.8)
	
	if skill_system:
		var required_skills = recipe.get("required_skills", [])
		for skill in required_skills:
			var skill_level = skill_system.get_skill_level(skill)
			base_chance += skill_level * 0.02
	
	var station = recipe.get("required_station", "workbench")
	if station in crafting_stations:
		var station_bonus = crafting_stations[station].get("crafting_bonus", 1.0)
		base_chance *= station_bonus
	
	base_chance = clamp(base_chance, 0.1, 0.95)
	
	return randf() <= base_chance

func _give_crafted_item(result: Dictionary) -> void:
	if not inventory_system:
		var system_coordinator = get_node_or_null("/root/SystemCoordinator")
		if system_coordinator:
			inventory_system = system_coordinator.get_system("inventory")
	
	if inventory_system:
		var item_id = result.get("item_id", "")
		var count = result.get("count", 1)
		
		if inventory_system.add_item(item_id, count):
			emit_signal("item_crafted", item_id, result)
		else:
	else:

func _give_crafting_experience(experience: int) -> void:
	if not skill_system:
		var system_coordinator = get_node_or_null("/root/SystemCoordinator")
		if system_coordinator:
			skill_system = system_coordinator.get_system("skill")
	
	if skill_system:
		var crafting_skills = ["blacksmithing", "alchemy", "leatherworking", "enchanting"]
		for skill in crafting_skills:
			if skill_system.get_skill_level(skill) > 0:
	else:

func get_learned_recipes() -> Array[String]:
	return learned_recipes.duplicate()

func get_recipe_data(recipe_id: String) -> Dictionary:
	if recipe_id in recipes:
		return recipes[recipe_id]
	return {}

func get_available_recipes() -> Array[String]:
	var available = []
	
	for recipe_id in recipes:
		if recipe_id not in learned_recipes:
			available.append(recipe_id)
	
	return available

func get_craftable_recipes() -> Array[String]:
	var craftable = []
	
	for recipe_id in learned_recipes:
		if can_craft(recipe_id):
			craftable.append(recipe_id)
	
	return craftable

func get_crafting_progress(player_id: String) -> Dictionary:
	if player_id in active_crafting:
		var crafting_data = active_crafting[player_id]
		var elapsed = Time.get_unix_time_from_system() - crafting_data.started_at
		var progress = elapsed / crafting_data.duration
		
		return {
			"recipe_id": crafting_data.recipe_id,
			"progress": clamp(progress, 0.0, 1.0),
			"time_remaining": max(0.0, crafting_data.duration - elapsed)
		}
	
	return {}

func is_crafting(player_id: String) -> bool:
	return player_id in active_crafting

func cancel_crafting(player_id: String) -> bool:
	if player_id not in active_crafting:
		return false
	
	var crafting_data = active_crafting[player_id]
	var recipe = recipes[crafting_data.recipe_id]
	
	_refund_materials(recipe)
	
	active_crafting.erase(player_id)
	
	return true

func _refund_materials(recipe: Dictionary) -> void:
	if not inventory_system:
		return
	
	var materials = recipe.get("materials", [])
	
	for material in materials:
		var item_id = material.get("item_id", "")
		var count = material.get("count", 1)
		
		var refund_count = int(count * 0.5)
		if refund_count > 0:
			inventory_system.add_item(item_id, refund_count)

func _sync_crafting_to_backend(action: String, recipe_id: String, data: Dictionary) -> void:
	if not multiplayer_manager or not multiplayer_manager.backend:
		return
	
	var sync_data = {
		"action": action,
		"recipe_id": recipe_id,
		"data": data,
		"timestamp": Time.get_unix_time_from_system()
	}
	
	multiplayer_manager.backend.send_turn_action(
		multiplayer_manager.game_session_id,
		multiplayer_manager.my_player_id,
		"crafting_update",
		sync_data,
		Callable(self, "_on_crafting_sync_response")
	)

func _on_crafting_sync_response(result: int, response_code: int, headers: PackedStringArray, body: PackedByteArray) -> void:
	if response_code != 200:

func _generate_crafting_visuals(recipe_id: String, recipe: Dictionary) -> void:
	if not image_manager:
		return
	
	var recipe_name = recipe.get("name", recipe_id)
	var recipe_category = recipe.get("category", "misc")
	var required_station = recipe.get("required_station", "workbench")
	
	_generate_crafting_station_image(required_station)
	
	_generate_recipe_result_image(recipe_id, recipe)
	
	_generate_crafting_animation_frames(recipe_id, recipe)

func _generate_crafting_station_image(station: String) -> void:
	if not image_manager:
		return
	
	var station_tag = "crafting_station_" + station
	var cached_texture = image_manager.get_cached_texture(station_tag)
	if is_instance_valid(cached_texture):
		return
	
	var station_data = crafting_stations.get(station, {})
	var station_name = station_data.get("name", station)
	var station_description = station_data.get("description", "crafting station")
	
	var prompt = "A " + station_name + ", " + station_description + ", 2D top-down sprite, game crafting station, fantasy workshop"
	
	var metadata = {
		"type": "crafting_station",
		"station": station,
		"station_name": station_name,
		"style_type": "object"
	}
	
	image_manager.request_image(station_tag, prompt, metadata)

func _generate_recipe_result_image(recipe_id: String, recipe: Dictionary) -> void:
	if not image_manager:
		return
	
	var result = recipe.get("result", {})
	var item_id = result.get("item_id", recipe_id)
	var item_name = recipe.get("name", item_id)
	
	var result_tag = "recipe_result_" + recipe_id
	var cached_texture = image_manager.get_cached_texture(result_tag)
	if is_instance_valid(cached_texture):
		return
	
	var prompt = "A crafted " + item_name + ", fantasy item, 2D top-down sprite, game crafted item, high quality"
	
	var metadata = {
		"type": "recipe_result",
		"recipe_id": recipe_id,
		"item_id": item_id,
		"item_name": item_name,
		"style_type": "object"
	}
	
	image_manager.request_image(result_tag, prompt, metadata)

func _generate_crafting_animation_frames(recipe_id: String, recipe: Dictionary) -> void:
	if not image_manager:
		return
	
	var recipe_name = recipe.get("name", recipe_id)
	var recipe_category = recipe.get("category", "misc")
	
	var stages = ["preparation", "work_in_progress", "completion"]
	
	for stage in stages:
		var stage_tag = "crafting_" + recipe_id + "_" + stage
		var cached_texture = image_manager.get_cached_texture(stage_tag)
		if is_instance_valid(cached_texture):
			continue
		
		var prompt = _create_crafting_stage_prompt(stage, recipe_name, recipe_category)
		
		var metadata = {
			"type": "crafting_animation",
			"recipe_id": recipe_id,
			"stage": stage,
			"recipe_name": recipe_name,
			"style_type": "object"
		}
		
		image_manager.request_image(stage_tag, prompt, metadata)

func _create_crafting_stage_prompt(stage: String, recipe_name: String, category: String) -> String:
	match stage:
		"preparation":
			return "Crafting preparation, materials laid out, " + recipe_name + " being prepared, 2D sprite, game crafting animation"
		"work_in_progress":
			return "Crafting in progress, " + recipe_name + " being worked on, sparks and tools, 2D sprite, game crafting animation"
		"completion":
			return "Crafting completion, finished " + recipe_name + ", glowing effect, 2D sprite, game crafting animation"
		_:
			return "Crafting " + recipe_name + ", 2D sprite, game crafting animation"