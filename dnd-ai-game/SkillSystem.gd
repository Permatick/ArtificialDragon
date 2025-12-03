extends Node

signal skill_learned(skill_id: String, skill_data: Dictionary)
signal skill_leveled_up(skill_id: String, new_level: int)
signal skill_used(skill_id: String, success: bool)
signal skill_tree_unlocked(tree_id: String)

var player_skills: Dictionary = {}
var skill_trees: Dictionary = {}
var skill_points: int = 0
var total_skill_points: int = 0

var skill_categories: Dictionary = {
	"combat": {"name": "Combat", "description": "Fighting and weapon skills"},
	"magic": {"name": "Magic", "description": "Spellcasting and magical abilities"},
	"stealth": {"name": "Stealth", "description": "Sneaking and hiding"},
	"crafting": {"name": "Crafting", "description": "Creating items and equipment"},
	"social": {"name": "Social", "description": "Persuasion and leadership"},
	"survival": {"name": "Survival", "description": "Wilderness and survival skills"}
}

var multiplayer_manager: MultiplayerManager = null
var backend: Node = null
var player_system: Node = null

func _ready() -> void:
	multiplayer_manager = get_node_or_null("/root/MultiplayerManager")
	backend = get_node_or_null("/root/Backend")
	
	_load_skill_templates()

func _load_skill_templates() -> void:
	skill_trees = {
		"sword_mastery": {
			"name": "Sword Mastery",
			"description": "Master the art of sword fighting",
			"category": "combat",
			"max_level": 10,
			"cost_per_level": 2,
			"prerequisites": [],
			"effects": [
				{"type": "damage_bonus", "amount": 2, "per_level": true},
				{"type": "accuracy_bonus", "amount": 5, "per_level": true}
			],
			"unlocks": ["sword_techniques"]
		},
		"sword_techniques": {
			"name": "Sword Techniques",
			"description": "Advanced sword fighting techniques",
			"category": "combat",
			"max_level": 5,
			"cost_per_level": 3,
			"prerequisites": ["sword_mastery"],
			"effects": [
				{"type": "special_attacks", "unlocks": ["thrust", "slash", "parry"]}
			],
			"unlocks": []
		},
		"fire_magic": {
			"name": "Fire Magic",
			"description": "Control the element of fire",
			"category": "magic",
			"max_level": 8,
			"cost_per_level": 3,
			"prerequisites": [],
			"effects": [
				{"type": "spell_damage", "amount": 10, "per_level": true},
				{"type": "mana_efficiency", "amount": 5, "per_level": true}
			],
			"unlocks": ["fire_ball", "fire_shield"]
		},
		"fire_ball": {
			"name": "Fire Ball",
			"description": "Launch a ball of fire at enemies",
			"category": "magic",
			"max_level": 5,
			"cost_per_level": 2,
			"prerequisites": ["fire_magic"],
			"effects": [
				{"type": "spell_unlock", "spell": "fire_ball"}
			],
			"unlocks": []
		},
		"stealth": {
			"name": "Stealth",
			"description": "Move silently and remain undetected",
			"category": "stealth",
			"max_level": 10,
			"cost_per_level": 2,
			"prerequisites": [],
			"effects": [
				{"type": "detection_reduction", "amount": 10, "per_level": true},
				{"type": "movement_speed", "amount": 2, "per_level": true}
			],
			"unlocks": ["shadow_step"]
		},
		"shadow_step": {
			"name": "Shadow Step",
			"description": "Teleport short distances through shadows",
			"category": "stealth",
			"max_level": 3,
			"cost_per_level": 4,
			"prerequisites": ["stealth"],
			"effects": [
				{"type": "ability_unlock", "ability": "shadow_step"}
			],
			"unlocks": []
		},
		"blacksmithing": {
			"name": "Blacksmithing",
			"description": "Craft weapons and armor",
			"category": "crafting",
			"max_level": 10,
			"cost_per_level": 2,
			"prerequisites": [],
			"effects": [
				{"type": "crafting_quality", "amount": 5, "per_level": true},
				{"type": "crafting_speed", "amount": 10, "per_level": true}
			],
			"unlocks": ["masterwork_crafting"]
		},
		"masterwork_crafting": {
			"name": "Masterwork Crafting",
			"description": "Create exceptional quality items",
			"category": "crafting",
			"max_level": 5,
			"cost_per_level": 3,
			"prerequisites": ["blacksmithing"],
			"effects": [
				{"type": "masterwork_chance", "amount": 10, "per_level": true}
			],
			"unlocks": []
		},
		"persuasion": {
			"name": "Persuasion",
			"description": "Convince others to see your point of view",
			"category": "social",
			"max_level": 10,
			"cost_per_level": 2,
			"prerequisites": [],
			"effects": [
				{"type": "dialogue_bonus", "amount": 5, "per_level": true},
				{"type": "price_modifier", "amount": 2, "per_level": true}
			],
			"unlocks": ["intimidation"]
		},
		"intimidation": {
			"name": "Intimidation",
			"description": "Use fear to get what you want",
			"category": "social",
			"max_level": 5,
			"cost_per_level": 3,
			"prerequisites": ["persuasion"],
			"effects": [
				{"type": "fear_effect", "amount": 10, "per_level": true}
			],
			"unlocks": []
		},
		"survival": {
			"name": "Survival",
			"description": "Thrive in the wilderness",
			"category": "survival",
			"max_level": 10,
			"cost_per_level": 2,
			"prerequisites": [],
			"effects": [
				{"type": "health_regen", "amount": 1, "per_level": true},
				{"type": "weather_resistance", "amount": 5, "per_level": true}
			],
			"unlocks": ["tracking"]
		},
		"tracking": {
			"name": "Tracking",
			"description": "Follow trails and find hidden things",
			"category": "survival",
			"max_level": 5,
			"cost_per_level": 3,
			"prerequisites": ["survival"],
			"effects": [
				{"type": "detection_bonus", "amount": 15, "per_level": true}
			],
			"unlocks": []
		}
	}

func learn_skill(skill_id: String, player_id: String = "") -> bool:
	if skill_id not in skill_trees:
		return false
	
	var skill_template = skill_trees[skill_id]
	
	if not _check_prerequisites(skill_id):
		return false
	
	if skill_id in player_skills:
		return false
	
	var cost = skill_template.get("cost_per_level", 1)
	if skill_points < cost:
		return false
	
	player_skills[skill_id] = {
		"level": 1,
		"experience": 0,
		"learned_at": Time.get_unix_time_from_system(),
		"total_uses": 0
	}
	
	skill_points -= cost
	total_skill_points += cost
	
	emit_signal("skill_learned", skill_id, player_skills[skill_id])
	
	_check_unlocked_skills()
	
	if multiplayer_manager and not multiplayer_manager.game_session_id.is_empty():
		_sync_skill_to_backend("learn", skill_id, player_skills[skill_id])
	
	return true

func level_up_skill(skill_id: String, player_id: String = "") -> bool:
	if skill_id not in player_skills:
		return false
	
	var skill_data = player_skills[skill_id]
	var skill_template = skill_trees[skill_id]
	var current_level = skill_data.get("level", 1)
	var max_level = skill_template.get("max_level", 10)
	
	if current_level >= max_level:
		return false
	
	var cost = skill_template.get("cost_per_level", 1)
	if skill_points < cost:
		return false
	
	skill_data["level"] += 1
	skill_points -= cost
	total_skill_points += cost
	
	emit_signal("skill_leveled_up", skill_id, skill_data.level)
	
	_apply_skill_effects(skill_id, skill_data.level)
	
	_check_unlocked_skills()
	
	if multiplayer_manager and not multiplayer_manager.game_session_id.is_empty():
		_sync_skill_to_backend("level_up", skill_id, skill_data)
	
	return true

func use_skill(skill_id: String, context: Dictionary = {}) -> bool:
	if skill_id not in player_skills:
		return false
	
	var skill_data = player_skills[skill_id]
	var skill_template = skill_trees[skill_id]
	
	var success_chance = _calculate_success_chance(skill_id, context)
	var success = randf() <= success_chance
	
	skill_data["total_uses"] += 1
	
	var experience_gain = _calculate_experience_gain(skill_id, success, context)
	skill_data["experience"] += experience_gain
	
	_check_skill_level_up(skill_id)
	
	emit_signal("skill_used", skill_id, success)
	
	if multiplayer_manager and not multiplayer_manager.game_session_id.is_empty():
		_sync_skill_to_backend("use", skill_id, skill_data)
	
	return success

func _check_prerequisites(skill_id: String) -> bool:
	var skill_template = skill_trees[skill_id]
	var prerequisites = skill_template.get("prerequisites", [])
	
	for prereq in prerequisites:
		if prereq not in player_skills:
			return false
	
	return true

func _check_unlocked_skills() -> void:
	for skill_id in skill_trees:
		if skill_id not in player_skills:
			var skill_template = skill_trees[skill_id]
			var unlocks = skill_template.get("unlocks", [])
			
			for unlock in unlocks:
				if unlock in player_skills:
					emit_signal("skill_tree_unlocked", skill_id)

func _apply_skill_effects(skill_id: String, level: int) -> void:
	var skill_template = skill_trees[skill_id]
	var effects = skill_template.get("effects", [])
	
	for effect in effects:
		var effect_type = effect.get("type", "")
		match effect_type:
			"damage_bonus":
				var amount = effect.get("amount", 0)
				if effect.get("per_level", false):
					amount *= level
				_apply_damage_bonus(amount)
			
			"accuracy_bonus":
				var amount = effect.get("amount", 0)
				if effect.get("per_level", false):
					amount *= level
				_apply_accuracy_bonus(amount)
			
			"spell_unlock":
				var spell = effect.get("spell", "")
				_unlock_spell(spell)
			
			"ability_unlock":
				var ability = effect.get("ability", "")
				_unlock_ability(ability)

func _apply_damage_bonus(amount: int) -> void:

func _apply_accuracy_bonus(amount: int) -> void:

func _unlock_spell(spell: String) -> void:

func _unlock_ability(ability: String) -> void:

func _calculate_success_chance(skill_id: String, context: Dictionary) -> float:
	var skill_data = player_skills[skill_id]
	var level = skill_data.get("level", 1)
	var base_chance = 0.5 + (level * 0.05)
	
	var difficulty = context.get("difficulty", 1.0)
	base_chance /= difficulty
	
	return clamp(base_chance, 0.1, 0.95)

func _calculate_experience_gain(skill_id: String, success: bool, context: Dictionary) -> int:
	var base_exp = 10
	if success:
		base_exp *= 2
	
	var difficulty = context.get("difficulty", 1.0)
	base_exp = int(base_exp * difficulty)
	
	return base_exp

func _check_skill_level_up(skill_id: String) -> void:
	var skill_data = player_skills[skill_id]
	var experience = skill_data.get("experience", 0)
	var level = skill_data.get("level", 1)
	
	var exp_needed = level * 100
	if experience >= exp_needed:
		level_up_skill(skill_id)

func get_skill_level(skill_id: String) -> int:
	if skill_id in player_skills:
		return player_skills[skill_id].get("level", 0)
	return 0

func get_skill_experience(skill_id: String) -> int:
	if skill_id in player_skills:
		return player_skills[skill_id].get("experience", 0)
	return 0

func get_available_skills() -> Array[String]:
	var available = []
	
	for skill_id in skill_trees:
		if skill_id not in player_skills:
			if _check_prerequisites(skill_id):
				available.append(skill_id)
	
	return available

func get_learned_skills() -> Dictionary:
	return player_skills.duplicate()

func get_skill_points() -> int:
	return skill_points

func add_skill_points(amount: int) -> void:
	skill_points += amount

func get_skills_by_category(category: String) -> Dictionary:
	var category_skills = {}
	
	for skill_id in skill_trees:
		var skill_template = skill_trees[skill_id]
		if skill_template.get("category", "") == category:
			category_skills[skill_id] = skill_template
	
	return category_skills

func _sync_skill_to_backend(action: String, skill_id: String, skill_data: Dictionary) -> void:
	if not multiplayer_manager or not multiplayer_manager.backend:
		return
	
	var sync_data = {
		"action": action,
		"skill_id": skill_id,
		"skill_data": skill_data,
		"skill_points": skill_points,
		"timestamp": Time.get_unix_time_from_system()
	}
	
	multiplayer_manager.backend.send_turn_action(
		multiplayer_manager.game_session_id,
		multiplayer_manager.my_player_id,
		"skill_update",
		sync_data,
		Callable(self, "_on_skill_sync_response")
	)

func _on_skill_sync_response(result: int, response_code: int, headers: PackedStringArray, body: PackedByteArray) -> void:
	if response_code != 200: