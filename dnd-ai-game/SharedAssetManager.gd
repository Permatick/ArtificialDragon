extends Node

signal asset_shared(asset_id: String, asset_type: String, systems: Array[String])
signal asset_reused(asset_id: String, from_system: String, to_system: String)
signal asset_requested(asset_id: String, requesting_system: String, asset_type: String)

var shared_assets: Dictionary = {}
var asset_registry: Dictionary = {}
var system_assets: Dictionary = {}

var asset_types: Array[String] = ["image", "sound", "texture", "audio"]

var systems: Dictionary = {}
var quest_system: Node = null
var inventory_system: Node = null
var weather_system: Node = null
var dialogue_system: Node = null
var crafting_system: Node = null
var skill_system: Node = null
var enemy_system: Node = null
var player_system: Node = null
var world_system: Node = null

func _ready() -> void:
	_register_systems()
	
	_connect_system_signals()

func _register_systems() -> void:
	systems = {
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
		"events": get_node_or_null("/root/EventSystem")
	}

func _connect_system_signals() -> void:
	var image_manager = get_node_or_null("/root/ImageManager")
	if image_manager:
		image_manager.image_ready.connect(_on_image_ready)

func _on_image_ready(texture: Texture2D, tag: String, metadata: Dictionary) -> void:
	var asset_type = metadata.get("type", "image")
	var source_system = _get_source_system_from_metadata(metadata)
	
	_register_asset(tag, "image", source_system, metadata, texture)

func _get_source_system_from_metadata(metadata: Dictionary) -> String:
	var asset_type = metadata.get("type", "")
	
	match asset_type:
		"quest_enemy", "quest_item", "quest_location", "quest_npc", "quest_icon":
			return "quest"
		"inventory_item":
			return "inventory"
		"weather_overlay", "weather_particles", "weather_icon":
			return "weather"
		"npc_portrait", "npc_sprite":
			return "dialogue"
		"crafting_station", "recipe_result", "crafting_animation":
			return "crafting"
		"skill_icon", "ability_icon":
			return "skill"
		"enemy_sprite", "enemy_portrait":
			return "enemy"
		"player_sprite", "player_portrait":
			return "player"
		"tileset_texture", "dynamic_sprite":
			return "world"
		_:
			return "unknown"

func _register_asset(asset_id: String, asset_type: String, source_system: String, metadata: Dictionary, asset_data = null) -> void:
	shared_assets[asset_id] = {
		"type": asset_type,
		"data": asset_data,
		"metadata": metadata,
		"created_at": Time.get_unix_time_from_system()
	}
	
	asset_registry[asset_id] = {
		"systems": [source_system],
		"metadata": metadata,
		"type": asset_type
	}
	
	if not system_assets.has(source_system):
		system_assets[source_system] = []
	system_assets[source_system].append(asset_id)
	
	emit_signal("asset_shared", asset_id, asset_type, [source_system])

func request_asset(asset_id: String, requesting_system: String, asset_type: String = "image") -> Variant:
	emit_signal("asset_requested", asset_id, requesting_system, asset_type)
	
	if asset_id in shared_assets:
		var asset_data = shared_assets[asset_id]
		
		if not asset_registry[asset_id].systems.has(requesting_system):
			asset_registry[asset_id].systems.append(requesting_system)
			system_assets[requesting_system].append(asset_id)
		
		emit_signal("asset_reused", asset_id, asset_registry[asset_id].systems[0], requesting_system)
		
		return asset_data.data
	else:
		return null

func get_available_assets(asset_type: String = "", system: String = "") -> Array[String]:
	var available = []
	
	for asset_id in shared_assets:
		var asset_data = shared_assets[asset_id]
		var matches_type = asset_type == "" or asset_data.type == asset_type
		var matches_system = system == "" or system in asset_registry[asset_id].systems
		
		if matches_type and matches_system:
			available.append(asset_id)
	
	return available

func find_similar_assets(search_term: String, asset_type: String = "") -> Array[String]:
	var similar = []
	search_term = search_term.to_lower()
	
	for asset_id in shared_assets:
		var asset_data = shared_assets[asset_id]
		var matches_type = asset_type == "" or asset_data.type == asset_type
		
		if matches_type:
			if search_term in asset_id.to_lower():
				similar.append(asset_id)
			else:
				var metadata = asset_data.metadata
				for key in metadata:
					if search_term in str(metadata[key]).to_lower():
						similar.append(asset_id)
						break
	
	return similar

func get_asset_usage_stats() -> Dictionary:
	var stats = {
		"total_assets": shared_assets.size(),
		"system_usage": {},
		"type_distribution": {},
		"most_shared": []
	}
	
	for system in system_assets:
		stats.system_usage[system] = system_assets[system].size()
	
	for asset_id in shared_assets:
		var asset_type = shared_assets[asset_id].type
		if not stats.type_distribution.has(asset_type):
			stats.type_distribution[asset_type] = 0
		stats.type_distribution[asset_type] += 1
	
	var most_shared = []
	for asset_id in asset_registry:
		var system_count = asset_registry[asset_id].systems.size()
		most_shared.append({"asset_id": asset_id, "systems": system_count})
	
	most_shared.sort_custom(func(a, b): return a.systems > b.systems)
	stats.most_shared = most_shared.slice(0, 10)
	
	return stats

func cleanup_unused_assets() -> void:
	var unused_assets = []
	
	for asset_id in shared_assets:
		if asset_id not in asset_registry or asset_registry[asset_id].systems.is_empty():
			unused_assets.append(asset_id)
	
	for asset_id in unused_assets:
		shared_assets.erase(asset_id)
		asset_registry.erase(asset_id)
	

func export_asset_registry() -> Dictionary:
	return {
		"shared_assets": shared_assets,
		"asset_registry": asset_registry,
		"system_assets": system_assets,
		"stats": get_asset_usage_stats()
	}