extends Node

signal reputation_changed(player_id: String, faction_id: String, old_reputation: int, new_reputation: int)
signal faction_relationship_changed(faction1: String, faction2: String, relationship: String)
signal reputation_milestone_reached(player_id: String, faction_id: String, milestone: String)
signal faction_war_started(faction1: String, faction2: String)
signal faction_peace_made(faction1: String, faction2: String)

var player_reputations: Dictionary = {}
var faction_relationships: Dictionary = {}
var reputation_milestones: Dictionary = {}

var reputation_levels: Dictionary = {
	"hated": {"min": -1000, "max": -200, "color": Color.RED, "description": "Hated"},
	"disliked": {"min": -199, "max": -50, "color": Color.ORANGE, "description": "Disliked"},
	"neutral": {"min": -49, "max": 49, "color": Color.WHITE, "description": "Neutral"},
	"liked": {"min": 50, "max": 199, "color": Color.GREEN, "description": "Liked"},
	"loved": {"min": 200, "max": 1000, "color": Color.BLUE, "description": "Loved"}
}

var relationship_types: Array[String] = ["allied", "friendly", "neutral", "hostile", "at_war"]

var character_system: Node = null
var quest_system: Node = null
var event_system: Node = null
var system_coordinator: Node = null

func _ready() -> void:
	system_coordinator = get_node_or_null("/root/SystemCoordinator")
	
	if system_coordinator:
		character_system = system_coordinator.get_system("character")
		quest_system = system_coordinator.get_system("quest")
		event_system = system_coordinator.get_system("events")
	else:
		character_system = get_node_or_null("/root/CharacterSystem")
		quest_system = get_node_or_null("/root/QuestSystem")
		event_system = get_node_or_null("/root/EventSystem")
	
	_load_faction_data()

func _load_faction_data() -> void:
	faction_relationships = {
		"town_guard": {
			"thieves_guild": "hostile",
			"merchants_guild": "friendly",
			"adventurers_guild": "neutral"
		},
		"thieves_guild": {
			"town_guard": "hostile",
			"merchants_guild": "hostile",
			"adventurers_guild": "neutral"
		},
		"merchants_guild": {
			"town_guard": "friendly",
			"thieves_guild": "hostile",
			"adventurers_guild": "friendly"
		},
		"adventurers_guild": {
			"town_guard": "neutral",
			"thieves_guild": "neutral",
			"merchants_guild": "friendly"
		}
	}
	
	reputation_milestones = {
		"town_guard": [
			{"level": "hated", "threshold": -200, "title": "Wanted Criminal"},
			{"level": "disliked", "threshold": -50, "title": "Suspicious Individual"},
			{"level": "neutral", "threshold": 0, "title": "Unknown Citizen"},
			{"level": "liked", "threshold": 50, "title": "Trusted Citizen"},
			{"level": "loved", "threshold": 200, "title": "Town Hero"}
		],
		"thieves_guild": [
			{"level": "hated", "threshold": -200, "title": "Guild Enemy"},
			{"level": "disliked", "threshold": -50, "title": "Untrusted"},
			{"level": "neutral", "threshold": 0, "title": "Unknown"},
			{"level": "liked", "threshold": 50, "title": "Associate"},
			{"level": "loved", "threshold": 200, "title": "Guild Member"}
		]
	}

func change_reputation(player_id: String, faction_id: String, amount: int, reason: String = "") -> void:
	if not player_reputations.has(player_id):
		player_reputations[player_id] = {}
	
	var current_reputation = player_reputations[player_id].get(faction_id, 0)
	var old_reputation = current_reputation
	
	var new_reputation = current_reputation + amount
	
	new_reputation = clamp(new_reputation, -1000, 1000)
	
	player_reputations[player_id][faction_id] = new_reputation
	
	emit_signal("reputation_changed", player_id, faction_id, old_reputation, new_reputation)
	
	_check_reputation_milestones(player_id, faction_id, old_reputation, new_reputation)
	
	if event_system:
		event_system.trigger_event("reputation_changed", {
			"player_id": player_id,
			"faction_id": faction_id,
			"old_reputation": old_reputation,
			"new_reputation": new_reputation,
			"change": amount,
			"reason": reason
		})

func _check_reputation_milestones(player_id: String, faction_id: String, old_reputation: int, new_reputation: int) -> void:
	if faction_id not in reputation_milestones:
		return
	
	var milestones = reputation_milestones[faction_id]
	
	for milestone in milestones:
		var threshold = milestone.threshold
		
		if (old_reputation < threshold and new_reputation >= threshold) or (old_reputation > threshold and new_reputation <= threshold):
			emit_signal("reputation_milestone_reached", player_id, faction_id, milestone.title)
			
			if event_system:
				event_system.trigger_event("reputation_milestone_reached", {
					"player_id": player_id,
					"faction_id": faction_id,
					"milestone": milestone.title,
					"level": milestone.level
				})

func get_reputation_level(player_id: String, faction_id: String) -> String:
	var reputation = get_reputation(player_id, faction_id)
	
	for level in reputation_levels:
		var level_data = reputation_levels[level]
		if reputation >= level_data.min and reputation <= level_data.max:
			return level
	
	return "neutral"

func get_reputation(player_id: String, faction_id: String) -> int:
	if not player_reputations.has(player_id):
		return 0
	
	return player_reputations[player_id].get(faction_id, 0)

func get_reputation_info(player_id: String, faction_id: String) -> Dictionary:
	var reputation = get_reputation(player_id, faction_id)
	var level = get_reputation_level(player_id, faction_id)
	var level_data = reputation_levels[level]
	
	return {
		"reputation": reputation,
		"level": level,
		"description": level_data.description,
		"color": level_data.color,
		"min": level_data.min,
		"max": level_data.max
	}

func get_all_reputations(player_id: String) -> Dictionary:
	return player_reputations.get(player_id, {})

func change_faction_relationship(faction1: String, faction2: String, new_relationship: String) -> void:
	if new_relationship not in relationship_types:
		return
	
	if not faction_relationships.has(faction1):
		faction_relationships[faction1] = {}
	
	var old_relationship = faction_relationships[faction1].get(faction2, "neutral")
	faction_relationships[faction1][faction2] = new_relationship
	
	if not faction_relationships.has(faction2):
		faction_relationships[faction2] = {}
	faction_relationships[faction2][faction1] = new_relationship
	
	emit_signal("faction_relationship_changed", faction1, faction2, new_relationship)
	
	if new_relationship == "at_war" and old_relationship != "at_war":
		emit_signal("faction_war_started", faction1, faction2)
	elif new_relationship != "at_war" and old_relationship == "at_war":
		emit_signal("faction_peace_made", faction1, faction2)
	
	if event_system:
		event_system.trigger_event("faction_relationship_changed", {
			"faction1": faction1,
			"faction2": faction2,
			"old_relationship": old_relationship,
			"new_relationship": new_relationship
		})

func get_faction_relationship(faction1: String, faction2: String) -> String:
	if faction1 not in faction_relationships:
		return "neutral"
	
	return faction_relationships[faction1].get(faction2, "neutral")

func get_faction_relationships(faction_id: String) -> Dictionary:
	return faction_relationships.get(faction_id, {})

func get_reputation_effects(player_id: String, faction_id: String) -> Array[String]:
	var level = get_reputation_level(player_id, faction_id)
	var effects = []
	
	match level:
		"hated":
			effects = ["hostile_npcs", "increased_prices", "quest_restrictions"]
		"disliked":
			effects = ["suspicious_npcs", "slightly_increased_prices"]
		"neutral":
			effects = ["normal_interactions"]
		"liked":
			effects = ["friendly_npcs", "slightly_decreased_prices", "special_quests"]
		"loved":
			effects = ["hero_status", "decreased_prices", "exclusive_quests", "faction_benefits"]
	
	return effects

func get_reputation_bonuses(player_id: String, faction_id: String) -> Dictionary:
	var level = get_reputation_level(player_id, faction_id)
	var bonuses = {}
	
	match level:
		"hated":
			bonuses = {"price_modifier": 1.5, "quest_availability": 0.1}
		"disliked":
			bonuses = {"price_modifier": 1.2, "quest_availability": 0.5}
		"neutral":
			bonuses = {"price_modifier": 1.0, "quest_availability": 1.0}
		"liked":
			bonuses = {"price_modifier": 0.9, "quest_availability": 1.2}
		"loved":
			bonuses = {"price_modifier": 0.8, "quest_availability": 1.5, "faction_benefits": true}
	
	return bonuses

func reset_reputation(player_id: String, faction_id: String) -> void:
	if player_reputations.has(player_id) and faction_id in player_reputations[player_id]:
		var old_reputation = player_reputations[player_id][faction_id]
		player_reputations[player_id][faction_id] = 0
		
		emit_signal("reputation_changed", player_id, faction_id, old_reputation, 0)

func get_reputation_stats() -> Dictionary:
	var stats = {
		"total_players": player_reputations.size(),
		"total_factions": faction_relationships.size(),
		"reputation_distribution": {},
		"relationship_distribution": {}
	}
	
	for level in reputation_levels:
		stats.reputation_distribution[level] = 0
	
	for relationship in relationship_types:
		stats.relationship_distribution[relationship] = 0
	
	for player_id in player_reputations:
		for faction_id in player_reputations[player_id]:
			var level = get_reputation_level(player_id, faction_id)
			stats.reputation_distribution[level] += 1
	
	for faction1 in faction_relationships:
		for faction2 in faction_relationships[faction1]:
			var relationship = faction_relationships[faction1][faction2]
			stats.relationship_distribution[relationship] += 1
	
	return stats