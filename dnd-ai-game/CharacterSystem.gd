extends Node

signal level_up(character_id: String, new_level: int)
signal stat_increased(character_id: String, stat: String, new_value: int)
signal ability_learned(character_id: String, ability_id: String)
signal character_created(character_id: String, character_data: Dictionary)
signal experience_gained(character_id: String, amount: int, new_total: int)

var characters: Dictionary = {}  # {character_id: character_data}
var character_classes: Dictionary = {}
var character_races: Dictionary = {}

var attribute_names: Array[String] = ["strength", "dexterity", "constitution", "intelligence", "wisdom", "charisma"]

var player_system: Node = null
var skill_system: Node = null
var inventory_system: Node = null
var event_system: Node = null
var system_coordinator: Node = null

func _ready() -> void:
	system_coordinator = get_node_or_null("/root/SystemCoordinator")
	
	if system_coordinator:
		player_system = system_coordinator.get_system("player")
		skill_system = system_coordinator.get_system("skill")
		inventory_system = system_coordinator.get_system("inventory")
		event_system = system_coordinator.get_system("events")
	else:
		player_system = get_node_or_null("/root/Player")
		skill_system = get_node_or_null("/root/SkillSystem")
		inventory_system = get_node_or_null("/root/InventorySystem")
		event_system = get_node_or_null("/root/EventSystem")
	
	_load_character_templates()

func _load_character_templates() -> void:
	"""Load character class and race templates"""
	character_classes = {
		"fighter": {
			"name": "Fighter",
			"description": "A master of weapons and armor",
			"hit_die": 10,
			"primary_attributes": ["strength", "constitution"],
			"starting_skills": ["athletics", "intimidation"],
			"starting_equipment": ["longsword", "shield", "chain_mail"],
			"class_features": ["fighting_style", "second_wind"]
		},
		"wizard": {
			"name": "Wizard",
			"description": "A master of arcane magic",
			"hit_die": 6,
			"primary_attributes": ["intelligence"],
			"starting_skills": ["arcana", "investigation"],
			"starting_equipment": ["quarterstaff", "component_pouch"],
			"class_features": ["spellcasting", "arcane_recovery"]
		},
		"rogue": {
			"name": "Rogue",
			"description": "A master of stealth and precision",
			"hit_die": 8,
			"primary_attributes": ["dexterity"],
			"starting_skills": ["stealth", "sleight_of_hand"],
			"starting_equipment": ["shortsword", "shortbow", "leather_armor"],
			"class_features": ["sneak_attack", "thieves_cant"]
		},
		"cleric": {
			"name": "Cleric",
			"description": "A divine spellcaster and healer",
			"hit_die": 8,
			"primary_attributes": ["wisdom"],
			"starting_skills": ["medicine", "religion"],
			"starting_equipment": ["mace", "shield", "chain_mail"],
			"class_features": ["spellcasting", "divine_domain"]
		}
	}
	
	character_races = {
		"human": {
			"name": "Human",
			"description": "Versatile and ambitious",
			"ability_bonuses": {"strength": 1, "dexterity": 1, "constitution": 1, "intelligence": 1, "wisdom": 1, "charisma": 1},
			"traits": ["versatile"],
			"languages": ["common"],
			"size": "medium",
			"speed": 30
		},
		"elf": {
			"name": "Elf",
			"description": "Graceful and long-lived",
			"ability_bonuses": {"dexterity": 2},
			"traits": ["darkvision", "fey_ancestry", "trance"],
			"languages": ["common", "elvish"],
			"size": "medium",
			"speed": 30
		},
		"dwarf": {
			"name": "Dwarf",
			"description": "Hardy and traditional",
			"ability_bonuses": {"constitution": 2},
			"traits": ["darkvision", "dwarven_resilience"],
			"languages": ["common", "dwarvish"],
			"size": "medium",
			"speed": 25
		},
		"halfling": {
			"name": "Halfling",
			"description": "Small and brave",
			"ability_bonuses": {"dexterity": 2},
			"traits": ["lucky", "brave", "halfling_nimbleness"],
			"languages": ["common", "halfling"],
			"size": "small",
			"speed": 25
		}
	}

func create_character(character_id: String, character_data: Dictionary) -> bool:
	"""Create a new character"""
	if character_id in characters:
		print("[CharacterSystem] Character already exists: ", character_id)
		return false
	
	if not _validate_character_data(character_data):
		return false
	
	_apply_race_bonuses(character_data)
	
	_apply_class_features(character_data)
	
	_calculate_derived_stats(character_data)
	
	characters[character_id] = character_data
	
	print("[CharacterSystem] Character created: ", character_id)
	emit_signal("character_created", character_id, character_data)
	
	if event_system:
		event_system.trigger_event("character_created", {
			"character_id": character_id,
			"character_data": character_data
		})
	
	return true

func _validate_character_data(character_data: Dictionary) -> bool:
	"""Validate character creation data"""
	var required_fields = ["name", "class", "race", "level"]
	for field in required_fields:
		if field not in character_data:
			print("[CharacterSystem] Missing required field: ", field)
			return false
	
	if character_data.class not in character_classes:
		print("[CharacterSystem] Invalid class: ", character_data.class)
		return false
	
	if character_data.race not in character_races:
		print("[CharacterSystem] Invalid race: ", character_data.race)
		return false
	
	return true

func _apply_race_bonuses(character_data: Dictionary) -> void:
	"""Apply race ability bonuses"""
	var race = character_races[character_data.race]
	var ability_bonuses = race.get("ability_bonuses", {})
	
	if not character_data.has("attributes"):
		character_data.attributes = {}
	
	for attribute in attribute_names:
		var current_value = character_data.attributes.get(attribute, 10)
		var bonus = ability_bonuses.get(attribute, 0)
		character_data.attributes[attribute] = current_value + bonus

func _apply_class_features(character_data: Dictionary) -> void:
	"""Apply class features"""
	var class_data = character_classes[character_data.class]
	
	character_data.max_hp = class_data.hit_die + _get_constitution_modifier(character_data.attributes.constitution)
	character_data.current_hp = character_data.max_hp
	
	character_data.equipment = class_data.starting_equipment.duplicate()
	
	character_data.class_features = class_data.class_features.duplicate()

func _calculate_derived_stats(character_data: Dictionary) -> void:
	"""Calculate derived statistics"""
	var attributes = character_data.attributes
	
	character_data.modifiers = {}
	for attribute in attribute_names:
		character_data.modifiers[attribute] = _get_ability_modifier(attributes[attribute])
	
	character_data.armor_class = 10 + character_data.modifiers.dexterity
	
	character_data.max_hp = character_classes[character_data.class].hit_die + character_data.modifiers.constitution
	character_data.current_hp = character_data.max_hp
	
	character_data.proficiency_bonus = 2 + (character_data.level - 1) / 4

func _get_ability_modifier(ability_score: int) -> int:
	"""Calculate ability modifier from ability score"""
	return (ability_score - 10) / 2

func _get_constitution_modifier(constitution: int) -> int:
	"""Get constitution modifier for hit points"""
	return _get_ability_modifier(constitution)

func add_experience(character_id: String, amount: int) -> void:
	"""Add experience to a character"""
	if character_id not in characters:
		print("[CharacterSystem] Character not found: ", character_id)
		return
	
	var character = characters[character_id]
	var current_xp = character.get("experience", 0)
	var new_xp = current_xp + amount
	
	character.experience = new_xp
	
	print("[CharacterSystem] Character ", character_id, " gained ", amount, " experience")
	emit_signal("experience_gained", character_id, amount, new_xp)
	
	_check_level_up(character_id)
	
	if event_system:
		event_system.trigger_event("experience_gained", {
			"character_id": character_id,
			"amount": amount,
			"new_total": new_xp
		})

func _check_level_up(character_id: String) -> void:
	"""Check if character should level up"""
	var character = characters[character_id]
	var current_level = character.level
	var current_xp = character.experience
	
	var required_xp = _calculate_xp_required(current_level + 1)
	
	if current_xp >= required_xp:
		_level_up_character(character_id)

func _calculate_xp_required(level: int) -> int:
	"""Calculate XP required for a level"""
	var xp_table = {
		1: 0, 2: 300, 3: 900, 4: 2700, 5: 6500,
		6: 14000, 7: 23000, 8: 34000, 9: 48000, 10: 64000,
		11: 85000, 12: 100000, 13: 120000, 14: 140000, 15: 165000,
		16: 195000, 17: 225000, 18: 265000, 19: 305000, 20: 355000
	}
	
	return xp_table.get(level, 355000)

func _level_up_character(character_id: String) -> void:
	"""Level up a character"""
	var character = characters[character_id]
	var new_level = character.level + 1
	
	character.level = new_level
	
	var class_hit_die = character_classes[character.class].hit_die
	var constitution_modifier = character.modifiers.constitution
	var hp_increase = randi_range(1, class_hit_die) + constitution_modifier
	
	character.max_hp += hp_increase
	character.current_hp += hp_increase
	
	character.proficiency_bonus = 2 + (new_level - 1) / 4
	
	_learn_level_abilities(character_id, new_level)
	
	print("[CharacterSystem] Character ", character_id, " leveled up to level ", new_level)
	emit_signal("level_up", character_id, new_level)
	
	if event_system:
		event_system.trigger_event("level_up", {
			"character_id": character_id,
			"new_level": new_level
		})

func _learn_level_abilities(character_id: String, level: int) -> void:
	"""Learn new abilities at certain levels"""
	var character = characters[character_id]
	var class_data = character_classes[character.class]
	

	if skill_system:
		skill_system.add_skill_points(character_id, 1)

func get_character(character_id: String) -> Dictionary:
	"""Get character data"""
	return characters.get(character_id, {})

func update_character_stat(character_id: String, stat: String, value: int) -> bool:
	"""Update a character statistic"""
	if character_id not in characters:
		return false
	
	var character = characters[character_id]
	
	if stat in attribute_names:
		character.attributes[stat] = value
		character.modifiers[stat] = _get_ability_modifier(value)
		
		_calculate_derived_stats(character)
		
		emit_signal("stat_increased", character_id, stat, value)
		return true
	
	return false

func get_character_stats(character_id: String) -> Dictionary:
	"""Get comprehensive character statistics"""
	if character_id not in characters:
		return {}
	
	var character = characters[character_id]
	return {
		"level": character.level,
		"experience": character.experience,
		"attributes": character.attributes,
		"modifiers": character.modifiers,
		"hp": character.current_hp,
		"max_hp": character.max_hp,
		"armor_class": character.armor_class,
		"proficiency_bonus": character.proficiency_bonus
	}

func learn_ability(character_id: String, ability_id: String) -> bool:
	"""Learn a new ability"""
	if character_id not in characters:
		return false
	
	var character = characters[character_id]
	
	if not character.has("abilities"):
		character.abilities = []
	
	if ability_id not in character.abilities:
		character.abilities.append(ability_id)
		
		print("[CharacterSystem] Character ", character_id, " learned ability: ", ability_id)
		emit_signal("ability_learned", character_id, ability_id)
		
		if event_system:
			event_system.trigger_event("ability_learned", {
				"character_id": character_id,
				"ability_id": ability_id
			})
		
		return true
	
	return false

func get_character_list() -> Array[String]:
	"""Get list of all character IDs"""
	return characters.keys()

func delete_character(character_id: String) -> bool:
	"""Delete a character"""
	if character_id not in characters:
		return false
	
	characters.erase(character_id)
	print("[CharacterSystem] Character deleted: ", character_id)
	return true
