extends Node

# Signals for save events
signal game_saved(save_id: String, save_data: Dictionary)
signal game_loaded(save_id: String, save_data: Dictionary)
signal save_deleted(save_id: String)
signal save_created(save_id: String, save_data: Dictionary)

# Save management
var save_directory: String = "user://saves"
var save_metadata: Dictionary = {}
var current_save_id: String = ""

# Save slots
var max_save_slots: int = 10
var save_slots: Array[String] = []

# References to game systems
var player_system: Node = null
var character_system: Node = null
var inventory_system: InventorySystem = null
var quest_system: QuestSystem = null
var skill_system: SkillSystem = null
var weather_system: WeatherSystem = null
var world_manager: Node = null

func _ready() -> void:
	# Get references to game systems
	player_system = get_node_or_null("/root/Main")
	inventory_system = get_node_or_null("/root/InventorySystem")
	quest_system = get_node_or_null("/root/QuestSystem")
	skill_system = get_node_or_null("/root/SkillSystem")
	weather_system = get_node_or_null("/root/WeatherSystem")
	world_manager = get_node_or_null("/root/WorldManager")
	
	# Ensure save directory exists
	_ensure_save_directory()
	
	# Load save metadata
	_load_save_metadata()

func _ensure_save_directory() -> void:
	"""Ensure the save directory exists"""
	if not DirAccess.dir_exists_absolute(save_directory):
		DirAccess.open("user://").make_dir("saves")

func _load_save_metadata() -> void:
	"""Load save metadata from disk"""
	var metadata_file = save_directory + "/metadata.json"
	
	if FileAccess.file_exists(metadata_file):
		var file = FileAccess.open(metadata_file, FileAccess.READ)
		if file:
			var json_string = file.get_as_text()
			file.close()
			
			var json = JSON.new()
			var parse_result = json.parse(json_string)
			
			if parse_result == OK:
				save_metadata = json.get_data()
			else:
	else:

func _save_metadata() -> void:
	"""Save metadata to disk"""
	var metadata_file = save_directory + "/metadata.json"
	
	var file = FileAccess.open(metadata_file, FileAccess.WRITE)
	if file:
		var json_string = JSON.stringify(save_metadata, "\t")
		file.store_string(json_string)
		file.close()
	else:

func save_game(save_name: String = "", player_id: String = "") -> String:
	"""Save the current game state"""
	var save_id = _generate_save_id()
	var timestamp = Time.get_unix_time_from_system()
	
	# Collect game state from all systems
	var save_data = {
		"save_id": save_id,
		"save_name": save_name if save_name != "" else "Save " + str(save_id),
		"timestamp": timestamp,
		"version": "1.0",
		"player_data": _collect_player_data(player_id),
		"inventory_data": _collect_inventory_data(player_id),
		"quest_data": _collect_quest_data(player_id),
		"skill_data": _collect_skill_data(player_id),
		"weather_data": _collect_weather_data(),
		"world_data": _collect_world_data(),
		"game_settings": _collect_game_settings()
	}
	
	# Save to file
	var save_file = save_directory + "/save_" + save_id + ".json"
	var file = FileAccess.open(save_file, FileAccess.WRITE)
	if file:
		var json_string = JSON.stringify(save_data, "\t")
		file.store_string(json_string)
		file.close()
		
		# Update metadata
		save_metadata[save_id] = {
			"save_name": save_data.save_name,
			"timestamp": timestamp,
			"version": save_data.version,
			"file_path": save_file
		}
		
		_save_metadata()
		current_save_id = save_id
		
		emit_signal("game_saved", save_id, save_data)
		
		return save_id
	else:
		return ""

func load_game(save_id: String, player_id: String = "") -> bool:
	"""Load a saved game"""
	if save_id not in save_metadata:
		return false
	
	var save_file = save_metadata[save_id].file_path
	
	if not FileAccess.file_exists(save_file):
		return false
	
	var file = FileAccess.open(save_file, FileAccess.READ)
	if not file:
		return false
	
	var json_string = file.get_as_text()
	file.close()
	
	var json = JSON.new()
	var parse_result = json.parse(json_string)
	
	if parse_result != OK:
		return false
	
	var save_data = json.get_data()
	
	# Restore game state
	_restore_player_data(save_data.get("player_data", {}), player_id)
	_restore_inventory_data(save_data.get("inventory_data", {}), player_id)
	_restore_quest_data(save_data.get("quest_data", {}), player_id)
	_restore_skill_data(save_data.get("skill_data", {}), player_id)
	_restore_weather_data(save_data.get("weather_data", {}))
	_restore_world_data(save_data.get("world_data", {}))
	_restore_game_settings(save_data.get("game_settings", {}))
	
	current_save_id = save_id
	
	emit_signal("game_loaded", save_id, save_data)
	
	return true

func delete_save(save_id: String) -> bool:
	"""Delete a saved game"""
	if save_id not in save_metadata:
		return false
	
	var save_file = save_metadata[save_id].file_path
	
	# Delete save file
	if FileAccess.file_exists(save_file):
		DirAccess.remove_absolute(save_file)
	
	# Remove from metadata
	save_metadata.erase(save_id)
	_save_metadata()
	
	if current_save_id == save_id:
		current_save_id = ""
	
	emit_signal("save_deleted", save_id)
	
	return true

func get_save_list() -> Array[Dictionary]:
	"""Get list of all available saves"""
	var save_list = []
	
	for save_id in save_metadata:
		var metadata = save_metadata[save_id]
		save_list.append({
			"save_id": save_id,
			"save_name": metadata.save_name,
			"timestamp": metadata.timestamp,
			"version": metadata.version
		})
	
	# Sort by timestamp (newest first)
	save_list.sort_custom(func(a, b): return a.timestamp > b.timestamp)
	
	return save_list

func get_save_info(save_id: String) -> Dictionary:
	"""Get information about a specific save"""
	if save_id in save_metadata:
		return save_metadata[save_id].duplicate()
	return {}

func _collect_player_data(player_id: String) -> Dictionary:
	"""Collect player data for saving"""
	var player_data = {}
	
	if player_system and player_system.has_method("get_player_data"):
		player_data = player_system.get_player_data()
	
	return player_data

func _collect_inventory_data(player_id: String) -> Dictionary:
	"""Collect inventory data for saving"""
	var inventory_data = {}
	
	if inventory_system:
		inventory_data = {
			"inventory": inventory_system.get_inventory_data(),
			"current_weight": inventory_system.get_inventory_weight(),
			"max_weight": inventory_system.get_inventory_capacity()
		}
	
	return inventory_data

func _collect_quest_data(player_id: String) -> Dictionary:
	"""Collect quest data for saving"""
	var quest_data = {}
	
	if quest_system:
		quest_data = {
			"active_quests": quest_system.get_active_quests(),
			"completed_quests": quest_system.get_completed_quests(),
			"failed_quests": quest_system.get_failed_quests()
		}
	
	return quest_data

func _collect_skill_data(player_id: String) -> Dictionary:
	"""Collect skill data for saving"""
	var skill_data = {}
	
	if skill_system:
		skill_data = {
			"learned_skills": skill_system.get_learned_skills(),
			"skill_points": skill_system.get_skill_points()
		}
	
	return skill_data

func _collect_weather_data() -> Dictionary:
	"""Collect weather data for saving"""
	var weather_data = {}
	
	if weather_system:
		weather_data = weather_system.get_weather_data()
	
	return weather_data

func _collect_world_data() -> Dictionary:
	"""Collect world data for saving"""
	var world_data = {}
	
	if world_manager:
		world_data = {
			"current_chunk": world_manager.get_current_chunk() if world_manager.has_method("get_current_chunk") else Vector2i.ZERO,
			"chunks": world_manager._chunks if world_manager.has_method("get_chunks") else {}
		}
	
	return world_data

func _collect_game_settings() -> Dictionary:
	"""Collect game settings for saving"""
	return {
		"volume": AudioServer.get_bus_volume_db(0),
		"fullscreen": DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN,
		"resolution": DisplayServer.window_get_size()
	}

func _restore_player_data(player_data: Dictionary, player_id: String) -> void:
	"""Restore player data from save"""
	if player_system and player_system.has_method("set_player_data"):
		player_system.set_player_data(player_data)

func _restore_inventory_data(inventory_data: Dictionary, player_id: String) -> void:
	"""Restore inventory data from save"""
	if inventory_system:
		# Clear current inventory
		inventory_system.clear_inventory()
		
		# Restore inventory
		var inventory = inventory_data.get("inventory", {})
		for item_id in inventory:
			var item_data = inventory[item_id]
			var count = item_data.get("count", 1)
			inventory_system.add_item(item_id, count, item_data)
		
		# Restore weight settings
		var max_weight = inventory_data.get("max_weight", 100.0)
		inventory_system.set_max_weight(max_weight)

func _restore_quest_data(quest_data: Dictionary, player_id: String) -> void:
	"""Restore quest data from save"""
	if quest_system:
		# This would need to be implemented in QuestSystem
		pass

func _restore_skill_data(skill_data: Dictionary, player_id: String) -> void:
	"""Restore skill data from save"""
	if skill_system:
		# This would need to be implemented in SkillSystem
		pass

func _restore_weather_data(weather_data: Dictionary) -> void:
	"""Restore weather data from save"""
	if weather_system and weather_data.has("current_weather"):
		var weather = weather_data.current_weather
		var duration = weather_data.get("duration", 300.0)
		weather_system.change_weather(weather, duration)

func _restore_world_data(world_data: Dictionary) -> void:
	"""Restore world data from save"""
	if world_manager:
		# This would need to be implemented in WorldManager
		pass

func _restore_game_settings(game_settings: Dictionary) -> void:
	"""Restore game settings from save"""
	# Restore volume
	if game_settings.has("volume"):
		AudioServer.set_bus_volume_db(0, game_settings.volume)
	
	# Restore fullscreen
	if game_settings.has("fullscreen"):
		if game_settings.fullscreen:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		else:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	
	# Restore resolution
	if game_settings.has("resolution"):
		var resolution = game_settings.resolution
		DisplayServer.window_set_size(resolution)

func _generate_save_id() -> String:
	"""Generate a unique save ID"""
	var timestamp = str(Time.get_unix_time_from_system())
	var random_part = str(randi() % 10000)
	return "save_" + timestamp + "_" + random_part

func get_current_save_id() -> String:
	"""Get the current save ID"""
	return current_save_id

func is_game_saved() -> bool:
	"""Check if there is a current save"""
	return current_save_id != ""

func create_quick_save() -> String:
	"""Create a quick save"""
	var save_name = "Quick Save " + str(Time.get_unix_time_from_system())
	return save_game(save_name)

func load_quick_save() -> bool:
	"""Load the most recent quick save"""
	var save_list = get_save_list()
	
	for save in save_list:
		if save.save_name.begins_with("Quick Save"):
			return load_game(save.save_id)
	
	return false

func get_save_size(save_id: String) -> int:
	"""Get the size of a save file in bytes"""
	if save_id in save_metadata:
		var save_file = save_metadata[save_id].file_path
		if FileAccess.file_exists(save_file):
			var file = FileAccess.open(save_file, FileAccess.READ)
			if file:
				var size = file.get_length()
				file.close()
				return size
	
	return 0

func cleanup_old_saves(max_saves: int = 10) -> void:
	"""Clean up old saves, keeping only the most recent ones"""
	var save_list = get_save_list()
	
	if save_list.size() <= max_saves:
		return
	
	# Delete oldest saves
	var saves_to_delete = save_list.slice(max_saves)
	for save in saves_to_delete:
		delete_save(save.save_id)